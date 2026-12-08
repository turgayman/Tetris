#!/usr/bin/env python3
"""Blok Destesi ses üreticisi.

Tüm ses efektlerini ve iki müziği (menü + oyun) sıfırdan sentezler; dışarıdan
hiçbir örnek kullanılmaz. Müzikler bu proje için yazılmış özgün ezgilerdir
(hicaz dizisinde, saz benzeri telli + darbuka benzeri vurmalı).

Kullanım (proje kökünden):
    python3 tools/make_audio.py

Gerekenler: numpy, ffmpeg (libvorbis). Çıktı:
    audio/sfx/<ad>.wav   (16 bit mono)
    audio/music/<ad>.ogg (Vorbis, döngüye uygun)
"""

import os
import subprocess
import tempfile
import wave

import numpy as np

SR = 44100
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SFX_DIR = os.path.join(ROOT, "audio", "sfx")
MUSIC_DIR = os.path.join(ROOT, "audio", "music")
RNG = np.random.default_rng(20261207)


# =============================================================================
# Temel parçalar
# =============================================================================

def midi_hz(m):
    return 440.0 * 2.0 ** ((m - 69) / 12.0)


def t_axis(dur):
    return np.arange(int(dur * SR)) / SR


def env_ad(n, attack=0.005, decay=None, curve=4.0):
    """Hızlı yükselen, üstel sönen zarf."""
    a = max(1, int(attack * SR))
    e = np.ones(n)
    e[:a] = np.linspace(0, 1, a)
    rest = n - a
    if rest > 0:
        k = curve if decay is None else curve * (rest / SR) / decay
        e[a:] = np.exp(-k * np.linspace(0, 1, rest))
    return e


def sine(freq, dur, phase=0.0):
    t = t_axis(dur)
    if np.ndim(freq) == 0:
        return np.sin(2 * np.pi * freq * t + phase)
    return np.sin(2 * np.pi * np.cumsum(freq) / SR + phase)


def sweep(f0, f1, dur, shape="exp"):
    n = int(dur * SR)
    if shape == "exp":
        return f0 * (f1 / f0) ** np.linspace(0, 1, n)
    return np.linspace(f0, f1, n)


def soft_square(freq, dur, bright=4):
    """Bant sınırlı kare dalga (tek harmonikler)."""
    out = np.zeros(int(dur * SR))
    for k in range(1, 2 * bright, 2):
        out += sine(np.asarray(freq) * k, dur) / k
    return out * 0.8


def noise(dur):
    return RNG.uniform(-1, 1, int(dur * SR))


def lowpass(x, cutoff):
    """Tek kutuplu alçak geçiren (cutoff Hz)."""
    a = np.exp(-2 * np.pi * cutoff / SR)
    y = np.empty_like(x)
    acc = 0.0
    for i, v in enumerate(x):
        acc = (1 - a) * v + a * acc
        y[i] = acc
    return y


def highpass(x, cutoff):
    return x - lowpass(x, cutoff)


def pluck(freq, dur, bright=0.5, decay=0.996):
    """Karplus-Strong telli çalgı (saz/ud benzeri)."""
    n = int(dur * SR)
    period = max(2, int(round(SR / freq)))
    buf = RNG.uniform(-1, 1, period)
    # Parlaklık: başlangıç gürültüsünü biraz yumuşat.
    if bright < 1.0:
        buf = lowpass(buf, 1500 + 9000 * bright)
    out = np.zeros(n + period)
    out[:period] = buf
    # Periyot periyot vektörel güncelleme.
    pos = period
    while pos < n + period:
        end = min(pos + period, n + period)
        prev = out[pos - period:end - period]
        prev2 = out[pos - period - 1:end - period - 1] if pos - period - 1 >= 0 else \
            np.concatenate(([0.0], out[pos - period:end - period - 1]))
        out[pos:end] = decay * 0.5 * (prev + prev2)
        pos = end
    out = out[:n]
    return out * env_ad(n, 0.002, curve=1.5)


def fade(x, fin=0.002, fout=0.01):
    x = x.copy()
    a = min(len(x), int(fin * SR))
    b = min(len(x), int(fout * SR))
    if a:
        x[:a] *= np.linspace(0, 1, a)
    if b:
        x[-b:] *= np.linspace(1, 0, b)
    return x


def mix(*parts):
    n = max(len(p) for p in parts)
    out = np.zeros(n)
    for p in parts:
        out[:len(p)] += p
    return out


def place(out, x, start):
    s = int(start * SR)
    if s >= len(out):
        return
    e = min(len(out), s + len(x))
    out[s:e] += x[:e - s]


def seq(notes, step, voice):
    """notes: [(midi | None, adım sayısı)]; voice(freq, süre) -> dizi."""
    total = sum(d for _, d in notes) * step
    out = np.zeros(int(total * SR) + SR)
    t = 0.0
    for m, d in notes:
        if m is not None:
            place(out, voice(midi_hz(m), d * step), t)
        t += d * step
    return out


def normalize(x, peak=0.89):
    m = np.max(np.abs(x))
    return x if m == 0 else x * (peak / m)


def write_wav(path, x):
    x = np.clip(x, -1, 1)
    data = (x * 32767).astype("<i2").tobytes()
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data)


# =============================================================================
# Ses efektleri
# =============================================================================

def blip(f0, f1, dur, bright=3, vol=1.0):
    return soft_square(sweep(f0, f1, dur), dur, bright) * env_ad(int(dur * SR), 0.002) * vol


def chime(m, dur=0.4, vol=1.0):
    f = midi_hz(m)
    x = sine(f, dur) + 0.4 * sine(f * 2.01, dur) + 0.15 * sine(f * 3.98, dur)
    return x * env_ad(int(dur * SR), 0.003, curve=5) * vol


def thump(f0, f1, dur, vol=1.0):
    return sine(sweep(f0, f1, dur), dur) * env_ad(int(dur * SR), 0.002, curve=6) * vol


def arp(notes, step, dur, voice=chime):
    out = np.zeros(int((step * len(notes) + dur) * SR))
    for i, m in enumerate(notes):
        place(out, voice(m, dur), i * step)
    return out


def make_sfx():
    s = {}
    s["move"] = blip(1400, 1300, 0.03, 2, 0.35)
    s["rotate"] = blip(620, 940, 0.06, 3, 0.4)
    s["lock"] = mix(thump(190, 90, 0.09, 0.9), lowpass(noise(0.04), 2500)
                    * env_ad(int(0.04 * SR)) * 0.3)
    s["drop"] = mix(lowpass(noise(0.12), 3000) * np.linspace(0.1, 0.5, int(0.12 * SR)),
                    np.concatenate([np.zeros(int(0.08 * SR)), thump(220, 70, 0.16, 1.0)]))
    s["hold"] = mix(blip(520, 520, 0.06, 2, 0.4),
                    np.concatenate([np.zeros(int(0.06 * SR)), blip(780, 780, 0.08, 2, 0.4)]))
    # Hicaz (re): 62 63 66 67 69 70 72 74
    s["clear"] = arp([74, 78, 81], 0.04, 0.35, lambda m, d: pluck(midi_hz(m), d, 0.8)) * 0.9
    s["clear4"] = mix(arp([62, 66, 69, 74, 78, 81], 0.05, 0.6,
                          lambda m, d: pluck(midi_hz(m), d, 0.9)),
                      np.concatenate([np.zeros(int(0.25 * SR)),
                                      chime(86, 0.6, 0.5) + chime(93, 0.6, 0.3)]))
    s["level"] = arp([67, 71, 74, 79], 0.07, 0.4)
    s["coin"] = mix(blip(988, 988, 0.06, 2, 0.45),
                    np.concatenate([np.zeros(int(0.06 * SR)), blip(1319, 1319, 0.18, 2, 0.45)]))
    s["buy"] = mix(s["coin"], np.concatenate([np.zeros(int(0.12 * SR)), chime(88, 0.4, 0.6)]))
    s["error"] = mix(blip(220, 210, 0.1, 5, 0.4),
                     np.concatenate([np.zeros(int(0.11 * SR)), blip(165, 160, 0.16, 5, 0.4)]))
    s["click"] = mix(blip(900, 700, 0.025, 2, 0.35), highpass(noise(0.01), 2000) * 0.15)
    boom = thump(120, 35, 0.6, 1.0)
    crack = lowpass(noise(0.6), 1800) * env_ad(int(0.6 * SR), 0.001, curve=7) * 0.9
    s["bomb"] = mix(boom, crack)
    s["tick"] = mix(sine(1250, 0.05) * env_ad(int(0.05 * SR), 0.001, curve=9) * 0.5,
                    sine(2500, 0.03) * env_ad(int(0.03 * SR), 0.001, curve=9) * 0.15)
    s["target"] = arp([69, 74, 78], 0.09, 0.45)
    s["win"] = arp([62, 66, 69, 74, 78], 0.08, 0.55,
                   lambda m, d: pluck(midi_hz(m), d, 0.8) + chime(m, d, 0.3))
    s["victory"] = mix(
        arp([62, 66, 69, 74, 78, 81, 86], 0.1, 0.9,
            lambda m, d: pluck(midi_hz(m), d, 0.85) + chime(m, d, 0.35)),
        np.concatenate([np.zeros(int(0.75 * SR)),
                        chime(74, 1.2, 0.5) + chime(78, 1.2, 0.4) + chime(81, 1.2, 0.4)]))
    s["gameover"] = arp([74, 72, 70, 69, 66, 63, 62], 0.14, 0.6,
                        lambda m, d: pluck(midi_hz(m - 12), d, 0.5) * 1.2)
    rumble = lowpass(noise(0.3), 250) * env_ad(int(0.3 * SR), 0.03, curve=3) * 2.5
    s["rise"] = mix(rumble, thump(90, 60, 0.3, 0.6))
    beat = thump(80, 50, 0.12, 1.0)
    s["heart"] = mix(beat, np.concatenate([np.zeros(int(0.18 * SR)), beat * 0.8]),
                     np.concatenate([np.zeros(int(0.35 * SR)), chime(81, 0.6, 0.5)]))
    # Kuş cıvıltısı: iki hızlı yukarı kayan ıslık
    def tweet(f0, f1, dur):
        n = int(dur * SR)
        vib = 1.0 + 0.03 * np.sin(2 * np.pi * 38 * t_axis(dur))
        return sine(sweep(f0, f1, dur) * vib, dur) * env_ad(n, 0.004, curve=3)
    s["bird"] = mix(tweet(2300, 3400, 0.09) * 0.6,
                    np.concatenate([np.zeros(int(0.11 * SR)), tweet(2500, 3900, 0.12) * 0.6]),
                    np.concatenate([np.zeros(int(0.26 * SR)), tweet(3600, 2600, 0.1) * 0.4]))
    # Kombo: parlak iki nota + zil
    s["combo"] = mix(arp([81, 86], 0.05, 0.3, lambda m, d: pluck(midi_hz(m), d, 0.9)),
                     np.concatenate([np.zeros(int(0.08 * SR)), chime(93, 0.45, 0.45)]))
    # Kırılma: cam/çini çatırtısı (yüksek frekanslı gürültü tıkırtıları + çınlama)
    dur = 0.45
    crunch = highpass(noise(dur), 2500) * env_ad(int(dur * SR), 0.001, curve=8)
    rng_c = np.random.default_rng(11)
    ticks = np.zeros(int(dur * SR))
    for _ in range(14):
        at = rng_c.uniform(0.0, 0.25)
        f = rng_c.uniform(3000, 6500)
        place(ticks, sine(f, 0.04) * env_ad(int(0.04 * SR), 0.0005, curve=10)
              * rng_c.uniform(0.2, 0.5), at)
    s["shatter"] = mix(crunch * 0.7, ticks, thump(160, 70, 0.12, 0.5))
    # Ahşap "tok": kısa, rezonanslı
    wood_n = int(0.12 * SR)
    s["place"] = mix(sine(sweep(720, 520, 0.12), 0.12) * env_ad(wood_n, 0.001, curve=9),
                     sine(1340, 0.12) * env_ad(wood_n, 0.001, curve=12) * 0.35,
                     lowpass(noise(0.02), 4000) * env_ad(int(0.02 * SR), 0.0005) * 0.25)
    s["pick"] = mix(blip(700, 1050, 0.05, 2, 0.35),
                    sine(1800, 0.04) * env_ad(int(0.04 * SR), 0.001, curve=8) * 0.2)
    os.makedirs(SFX_DIR, exist_ok=True)
    for name, x in s.items():
        write_wav(os.path.join(SFX_DIR, name + ".wav"), normalize(fade(x), 0.8))
    return sorted(s)


# =============================================================================
# Müzik (özgün; hicaz dizisi)
# =============================================================================

# Re hicaz dizisi: derece -> midi (4. oktav)
HICAZ = [62, 63, 66, 67, 69, 70, 72, 74, 75, 78, 79, 81]


def deg(d, octave=0):
    return None if d is None else HICAZ[d] + 12 * octave


def dum(dur=0.25):
    return thump(110, 55, dur, 1.0)


def tek(dur=0.08):
    return highpass(noise(dur), 3000) * env_ad(int(dur * SR), 0.001, curve=10) * 0.5 \
        + sine(sweep(900, 600, dur), dur) * env_ad(int(dur * SR), 0.001, curve=12) * 0.25


def ka(dur=0.06):
    return highpass(noise(dur), 5000) * env_ad(int(dur * SR), 0.001, curve=12) * 0.25


def bass_voice(f, d):
    x = sine(f, d) + 0.35 * sine(f * 2, d) + 0.1 * soft_square(f, d, 3)
    return x * env_ad(len(x), 0.005, curve=2.5)


def pad_voice(f, d):
    x = (sine(f, d) + sine(f * 1.004, d) + 0.5 * sine(f * 2.002, d)) / 2.5
    n = len(x)
    e = np.minimum(1, np.linspace(0, 1, n) * (d / 0.4)) * np.minimum(
        1, np.linspace(1, 0, n) * (d / 0.5))
    return x * e


def loop_wrap(x, length):
    """Uzunluğu aşan kuyruğu başa katar: döngü dikişsiz olur."""
    out = x[:length].copy()
    tail = x[length:]
    out[:len(tail)] += tail[:length]
    return out


def delay(x, time, fb=0.35, wet=0.3):
    d = int(time * SR)
    y = x.copy()
    for k in range(1, 5):
        g = wet * fb ** (k - 1)
        y[d * k:] += x[:len(x) - d * k] * g
    return y


def game_music():
    bpm = 126
    beat = 60.0 / bpm
    e8 = beat / 2
    bars = 16
    bar_len = beat * 4
    length = int(bars * bar_len * SR)
    out = np.zeros(length + 4 * SR)

    # Ezgi: 8'lik adımlar, her ölçü 8 adım (elle yazıldı).
    phrase = [
        [(4, 2), (4, 1), (5, 1), (4, 2), (3, 1), (2, 1)],
        [(3, 2), (2, 1), (1, 1), (0, 4)],
        [(3, 2), (4, 1), (5, 1), (6, 2), (5, 1), (4, 1)],
        [(5, 2), (4, 1), (3, 1), (4, 4)],
        [(7, 2), (6, 1), (5, 1), (6, 2), (5, 1), (4, 1)],
        [(5, 1), (4, 1), (3, 1), (2, 1), (3, 4)],
        [(2, 1), (3, 1), (4, 1), (5, 1), (4, 2), (2, 1), (1, 1)],
        [(0, 6), (None, 2)],
    ]
    answer = [
        [(7, 1), (8, 1), (9, 1), (8, 1), (7, 2), (6, 2)],
        [(5, 1), (6, 1), (7, 2), (4, 4)],
        [(7, 1), (8, 1), (9, 1), (10, 1), (9, 2), (8, 1), (7, 1)],
        [(8, 2), (7, 1), (6, 1), (7, 4)],
        [(4, 1), (5, 1), (6, 1), (7, 1), (6, 1), (5, 1), (4, 1), (3, 1)],
        [(2, 2), (3, 1), (4, 1), (2, 4)],
        [(3, 1), (2, 1), (1, 1), (2, 1), (3, 2), (2, 1), (1, 1)],
        [(0, 6), (None, 2)],
    ]
    lead = []
    for bar in phrase + answer:
        assert sum(d for _, d in bar) == 8, bar
        lead += [(deg(d), n) for d, n in bar]

    def lead_voice(f, d):
        return mix(pluck(f, d + 0.25, 0.75, 0.997) * 0.55, pad_voice(f, d) * 0.08)

    place(out, seq(lead, e8, lead_voice), 0)

    # Akorlar ve bas (ölçü başına kök).
    roots = [50, 50, 55, 55, 48, 46, 51, 50] * 2  # Re Re Sol Sol Do Si♭ Mi♭ Re
    thirds = {50: 54, 55: 58, 48: 51, 46: 50, 51: 55}
    for i, r in enumerate(roots):
        t0 = i * bar_len
        # Bas: dum-dum-tek ritmine eşlik eden sekizlikler.
        pattern = [(0, 2), (12, 1), (0, 1), (7, 2), (12, 1), (7, 1)]
        t = t0
        for off, n in pattern:
            place(out, bass_voice(midi_hz(r - 12 + off), n * e8 * 0.9) * 0.55, t)
            t += n * e8
        # Arka akor yastığı.
        for m in (r + 12, thirds[r] + 12, r + 19):
            place(out, pad_voice(midi_hz(m), bar_len) * 0.07, t0)

    # Darbuka: D . T . D D T .   (maksum benzeri)
    hits = ["D", None, "T", "k", "D", "D", "T", "k"]
    for b in range(bars):
        for i, h in enumerate(hits):
            t = b * bar_len + i * e8
            if h == "D":
                place(out, dum() * 0.7, t)
            elif h == "T":
                place(out, tek() * 0.8, t)
            elif h == "k":
                place(out, ka(), t)
        if b % 4 == 3:  # Dördüncü ölçülerde süsleme.
            for i in range(4):
                place(out, tek(0.05) * 0.45, b * bar_len + 3 * beat + i * e8 / 2)

    return normalize(loop_wrap(out, length), 0.85)


def menu_music():
    bpm = 80
    beat = 60.0 / bpm
    e8 = beat / 2
    bars = 16
    bar_len = beat * 4
    length = int(bars * bar_len * SR)
    out = np.zeros(length + 6 * SR)

    chords = [  # (kök, üçlü, beşli)
        (50, 54, 57), (50, 54, 57), (48, 51, 55), (48, 51, 55),
        (46, 50, 53), (46, 50, 53), (51, 55, 58), (50, 54, 57),
    ] * 2
    for i, (r, th, fi) in enumerate(chords):
        t0 = i * bar_len
        arp_notes = [r, fi, r + 12, th + 12, fi + 12, th + 12, r + 12, fi]
        for k, m in enumerate(arp_notes):
            place(out, pluck(midi_hz(m), e8 * 3, 0.45, 0.998) * 0.32, t0 + k * e8)
        place(out, bass_voice(midi_hz(r - 12), bar_len * 0.95) * 0.35, t0)
        for m in (r + 12, th + 12, fi + 12):
            place(out, pad_voice(midi_hz(m), bar_len) * 0.06, t0)

    # Seyrek ezgi: yarım ve çeyrek notalar (dörtlük adım).
    melody = [
        [(7, 2), (6, 1), (5, 1)], [(4, 4)],
        [(5, 2), (4, 1), (3, 1)], [(2, 3), (1, 1)],
        [(3, 2), (4, 2)], [(5, 2), (6, 1), (5, 1)],
        [(4, 2), (3, 1), (2, 1)], [(0, 4)],
        [(4, 1), (5, 1), (6, 2)], [(7, 4)],
        [(8, 2), (7, 1), (6, 1)], [(7, 3), (None, 1)],
        [(9, 2), (8, 1), (7, 1)], [(6, 2), (5, 2)],
        [(4, 1), (3, 1), (2, 1), (1, 1)], [(0, 4)],
    ]
    notes = []
    for bar in melody:
        assert sum(d for _, d in bar) == 4, bar
        notes += [(deg(d), n) for d, n in bar]

    def voice(f, d):
        return mix(pluck(f, d + 0.6, 0.6, 0.998) * 0.5, pad_voice(f, d) * 0.12)

    place(out, seq(notes, beat, voice), 0)
    out = delay(out, beat * 0.75, 0.35, 0.22)
    return normalize(loop_wrap(out, length), 0.8)


def write_ogg(path, x):
    with tempfile.NamedTemporaryFile(suffix=".wav", delete=False) as tmp:
        tmp_path = tmp.name
    try:
        write_wav(tmp_path, x)
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", tmp_path,
                        "-c:a", "libvorbis", "-q:a", "4", path], check=True)
    finally:
        os.remove(tmp_path)


def main():
    names = make_sfx()
    print("efektler:", ", ".join(names))
    os.makedirs(MUSIC_DIR, exist_ok=True)
    write_ogg(os.path.join(MUSIC_DIR, "game.ogg"), game_music())
    write_ogg(os.path.join(MUSIC_DIR, "menu.ogg"), menu_music())
    print("müzik: game.ogg, menu.ogg")


if __name__ == "__main__":
    main()
