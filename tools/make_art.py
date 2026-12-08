#!/usr/bin/env python3
"""Blok Destesi görsel üreticisi.

Oyundaki tüm dokular ve sprite'lar burada sıfırdan çizilir (numpy + Pillow):
ahşap zeminler, parlak çini karolar, özel bloklar, kafesli kuş, parçacık
sprite'ları, arayüz panelleri ve düğmeleri, uygulama simgesi.

Kullanım (proje kökünden):
    python3 tools/make_art.py
"""

import math
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ART = os.path.join(ROOT, "art")
SS = 4  # Kenar yumuşatma için süper örnekleme


def out(rel, img):
    path = os.path.join(ART, rel)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    img.save(path, optimize=True)
    return rel


def rgba(arr):
    return Image.fromarray(np.clip(arr * 255, 0, 255).astype(np.uint8), "RGBA")


def down(img, size):
    return img.resize((size, size) if isinstance(size, int) else size, Image.LANCZOS)


def hexc(h):
    h = h.lstrip("#")
    return np.array([int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)])


def periodic_noise(w, h, octaves, seed):
    """Tamsayı frekanslı sinüs toplamı: kenarları birleşen (döşenebilir) gürültü."""
    rng = np.random.default_rng(seed)
    y, x = np.mgrid[0:h, 0:w]
    u, v = x / w * 2 * np.pi, y / h * 2 * np.pi
    n = np.zeros((h, w))
    for fx, fy, amp in octaves:
        for _ in range(3):
            px, py = rng.uniform(0, 2 * np.pi, 2)
            kx = rng.integers(-fx, fx + 1)
            ky = rng.integers(0, fy + 1)
            n += amp * np.sin(kx * u + ky * v + px) * np.cos(ky * v + py)
    return n


# =============================================================================
# Ahşap
# =============================================================================

def fft_noise(w, h, fx, fy, seed):
    """Döşenebilir gürültü: frekans uzayında süzülmüş beyaz gürültü.
    fx/fy: yatay/dikey yumuşaklık (küçük değer = daha pürüzsüz)."""
    rng = np.random.default_rng(seed)
    white = rng.normal(0, 1, (h, w))
    ky = np.fft.fftfreq(h)[:, None] * h
    kx = np.fft.fftfreq(w)[None, :] * w
    filt = np.exp(-(kx / fx) ** 2 - (ky / fy) ** 2)
    n = np.real(np.fft.ifft2(np.fft.fft2(white) * filt))
    return (n - n.mean()) / (n.std() + 1e-9)


def wood(w, h, dark, light, seed, rings=34.0, fiber=0.18, planks=0, warp_amt=1.0):
    y, x = np.mgrid[0:h, 0:w]
    u = x / w
    warp = (fft_noise(w, h, 3, 1.5, seed) * 0.9 + fft_noise(w, h, 8, 2.5, seed + 3) * 0.25) \
        * warp_amt
    g = (np.sin((u * rings + warp) * 2 * np.pi) + 1) * 0.5
    g = g ** 2.2
    fib = fft_noise(w, h, w * 0.4, 6, seed + 1)
    tone = fft_noise(w, h, 3, 2, seed + 7)
    t = 0.45 * g + 0.35 * (tone * 0.18 + 0.5) + fib * fiber * 0.35
    if planks:
        # Dikey tahtalar: her biri biraz farklı ton, aralarında koyu derz.
        pw = w // planks
        idx = (x // pw).astype(int)
        rng = np.random.default_rng(seed + 9)
        shift = rng.uniform(-0.12, 0.12, planks)[idx]
        t = t + shift
        seam = np.minimum(x % pw, pw - 1 - x % pw)
        t = t - np.exp(-seam / 1.2) * 0.5
    t = np.clip(t, 0, 1)
    c0, c1 = hexc(dark), hexc(light)
    col = c0[None, None, :] * (1 - t[..., None]) + c1[None, None, :] * t[..., None]
    return np.concatenate([col, np.ones((h, w, 1))], axis=2)


# =============================================================================
# Karolar
# =============================================================================

def rounded_mask(size, radius, inset=0):
    m = Image.new("L", (size, size), 0)
    ImageDraw.Draw(m).rounded_rectangle([inset, inset, size - 1 - inset, size - 1 - inset],
                                        radius=radius, fill=255)
    return np.array(m) / 255.0


def star_points(cx, cy, r_out, r_in, n=8, rot=0.0):
    pts = []
    for i in range(n * 2):
        r = r_out if i % 2 == 0 else r_in
        a = rot + i * math.pi / n
        pts.append((cx + r * math.cos(a), cy + r * math.sin(a)))
    return pts


def tile_base(size=64):
    """Gri tonlu karo gövdesi: renkle çarpılarak kullanılır (modulate)."""
    S = size * SS
    y, x = np.mgrid[0:S, 0:S] / S
    bevel = 0.13
    d_left, d_top, d_right, d_bot = x, y, 1 - x, 1 - y
    v = 0.9 + 0.08 * (0.5 - y)  # yüzey: üst biraz açık
    m = np.minimum.reduce([d_left, d_top, d_right, d_bot])
    in_bevel = m < bevel
    # Hangi kenara en yakın: üst/sol aydınlık, alt/sağ gölge.
    nearest = np.argmin(np.stack([d_left, d_top, d_right, d_bot]), axis=0)
    shade = np.choose(nearest, [0.98, 1.0, 0.66, 0.52])
    v = np.where(in_bevel, shade, v)
    # Çini deseni: sekiz köşeli yıldız, kabartma.
    motif = Image.new("L", (S, S), 0)
    dr = ImageDraw.Draw(motif)
    c = S / 2
    dr.polygon(star_points(c, c, S * 0.27, S * 0.17), outline=255, width=int(S * 0.035))
    dr.ellipse([c - S * 0.06, c - S * 0.06, c + S * 0.06, c + S * 0.06], fill=255)
    mot = np.array(motif.filter(ImageFilter.GaussianBlur(S * 0.008))) / 255
    emb = np.roll(mot, -SS * 2, axis=(0, 1)) - np.roll(mot, SS * 2, axis=(0, 1))
    v = v + np.where(in_bevel, 0, emb * 0.10 - mot * 0.05)
    mask = rounded_mask(S, int(S * 0.12))
    outline = mask - rounded_mask(S, int(S * 0.11), inset=int(S * 0.025))
    v = v * (1 - outline * 0.5)
    arr = np.dstack([v, v, v, mask])
    return down(rgba(arr), size)


def tile_gloss(size=64):
    """Beyaz parlama katmanı (renk uygulanmaz)."""
    S = size * SS
    img = Image.new("RGBA", (S, S), (255, 255, 255, 0))
    a = np.zeros((S, S))
    y, x = np.mgrid[0:S, 0:S] / S
    # Üst yarıda yumuşak parlak bant
    band = np.exp(-((y - 0.24) / 0.13) ** 2) * np.clip(1 - np.abs(x - 0.5) * 1.9, 0, 1)
    a += band * 0.32
    # Sol üst iç kenar ışığı
    edge = rounded_mask(S, int(S * 0.11), inset=int(S * 0.03)) - \
        rounded_mask(S, int(S * 0.10), inset=int(S * 0.06))
    a += edge * np.clip(1.2 - x - y, 0, 1) * 0.55
    # Küçük parıltı
    a += np.exp(-(((x - 0.24) / 0.05) ** 2 + ((y - 0.2) / 0.035) ** 2)) * 0.7
    a *= rounded_mask(S, int(S * 0.12))
    img.putalpha(Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8)))
    return down(img, size)


def overlay_crystal(size=64):
    S = size * SS
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    c = S / 2
    r = S * 0.24
    top, left, right, bot = (c, c - r * 1.15), (c - r, c), (c + r, c), (c, c + r * 1.15)
    d.polygon([top, right, bot, left], fill=(255, 255, 255, 200))
    d.polygon([top, (c, c), left], fill=(255, 255, 255, 255))
    d.polygon([right, (c, c), bot], fill=(190, 230, 255, 160))
    d.line([top, bot], fill=(255, 255, 255, 120), width=SS)
    return down(img, size)


def overlay_gold(size=64):
    S = size * SS
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    for cx, cy, r in [(0.68, 0.3, 0.13), (0.3, 0.7, 0.08)]:
        d.polygon(star_points(cx * S, cy * S, r * S, r * S * 0.25, 4, -math.pi / 2),
                  fill=(255, 255, 230, 235))
    return down(img, size)


def overlay_glass(size=64):
    S = size * SS
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    w = int(S * 0.07)
    d.line([(S * 0.25, S * 0.8), (S * 0.75, S * 0.2)], fill=(255, 255, 255, 170), width=w)
    d.line([(S * 0.45, S * 0.85), (S * 0.85, S * 0.38)], fill=(255, 255, 255, 110),
           width=w // 2)
    return down(img, size)


def tile_stone(size=64):
    S = size * SS
    rng = np.random.default_rng(5)
    base = tile_base(S).resize((S, S))
    arr = np.array(base).astype(float) / 255
    n = rng.normal(0, 1, (S // 8, S // 8))
    n = np.array(Image.fromarray(((n + 3) / 6 * 255).clip(0, 255).astype(np.uint8))
                 .resize((S, S), Image.BICUBIC)) / 255
    col = hexc("#77707f")[None, None, :] * (0.75 + 0.5 * n[..., None])
    arr[..., :3] = arr[..., :3] * col
    img = rgba(arr)
    d = ImageDraw.Draw(img)
    for pts in [[(0.2, 0.3), (0.4, 0.45), (0.38, 0.62), (0.55, 0.75)],
                [(0.65, 0.18), (0.6, 0.35), (0.78, 0.5)]]:
        d.line([(px * S, py * S) for px, py in pts], fill=(40, 36, 46, 220), width=SS * 2)
    return down(img, size)


def tile_wall(size=64):
    S = size * SS
    arr = wood(S, S, "#2a1a10", "#3d2818", 9, rings=3.0)
    img = rgba(arr)
    d = ImageDraw.Draw(img)
    for i in range(-4, 8):
        o = i * S * 0.22
        d.line([(o, S), (o + S, 0)], fill=(110, 80, 50, 110), width=SS * 3)
    d.rectangle([0, 0, S - 1, S - 1], outline=(15, 10, 6, 255), width=SS * 3)
    return down(img, size)


def bomb(size=64):
    S = size * SS
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    c = S * 0.52
    r = S * 0.33
    d.ellipse([c - r, c - r + S * 0.05, c + r, c + r + S * 0.05], fill=(28, 26, 34, 255))
    d.ellipse([c - r * 0.55, c - r * 0.5, c - r * 0.05, c - r * 0.05 + S * 0.03],
              fill=(110, 110, 130, 255))
    d.rectangle([c + r * 0.25, c - r * 1.05, c + r * 0.75, c - r * 0.6], fill=(70, 66, 80, 255))
    d.line([(c + r * 0.5, c - r * 1.05), (c + r * 0.9, c - r * 1.4)], fill=(200, 160, 90, 255),
           width=SS * 3)
    d.polygon(star_points(c + r * 0.95, c - r * 1.45, S * 0.1, S * 0.04, 6), fill=(255, 190, 60,
                                                                               255))
    return down(img, size)


# =============================================================================
# Kuş ve kafes (kurtarma bölümleri)
# =============================================================================

def bird(size=96, wing_up=False, color="#4fb3d9"):
    S = size * SS
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    body = tuple(int(v * 255) for v in hexc(color)) + (255,)
    belly = (250, 236, 200, 255)
    dark = tuple(int(v * 255 * 0.6) for v in hexc(color)) + (255,)
    cx, cy, r = S * 0.5, S * 0.55, S * 0.3
    # Kuyruk
    d.polygon([(cx - r * 0.8, cy), (cx - r * 1.45, cy - r * 0.35), (cx - r * 1.35, cy + r * 0.3)],
              fill=dark)
    d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=body)
    d.ellipse([cx - r * 0.55, cy - r * 0.1, cx + r * 0.75, cy + r * 0.9], fill=belly)
    # Kanat
    if wing_up:
        d.polygon([(cx - r * 0.3, cy - r * 0.1), (cx - r * 0.1, cy - r * 1.35),
                   (cx + r * 0.45, cy - r * 0.2)], fill=dark)
    else:
        d.ellipse([cx - r * 0.65, cy - r * 0.05, cx + r * 0.25, cy + r * 0.55], fill=dark)
    # Göz ve gaga
    d.ellipse([cx + r * 0.22, cy - r * 0.5, cx + r * 0.52, cy - r * 0.2], fill=(255, 255, 255, 255))
    d.ellipse([cx + r * 0.32, cy - r * 0.42, cx + r * 0.5, cy - r * 0.24], fill=(20, 20, 30, 255))
    d.polygon([(cx + r * 0.85, cy - r * 0.32), (cx + r * 1.3, cy - r * 0.15),
               (cx + r * 0.85, cy + r * 0.02)], fill=(245, 160, 50, 255))
    # Yanak
    d.ellipse([cx + r * 0.25, cy - r * 0.05, cx + r * 0.55, cy + r * 0.15], fill=(240, 130, 140,
                                                                                 200))
    return down(img, size)


def cage(size=128):
    S = size * SS
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    # Ahşap zemin kutusu
    d.rounded_rectangle([S * 0.03, S * 0.03, S * 0.97, S * 0.97], radius=S * 0.08,
                        fill=(58, 36, 22, 255))
    d.rounded_rectangle([S * 0.08, S * 0.08, S * 0.92, S * 0.92], radius=S * 0.06,
                        fill=(92, 60, 36, 255))
    b = bird(int(S * 0.8 / SS))
    b = b.resize((int(S * 0.8), int(S * 0.8)), Image.LANCZOS)
    img.alpha_composite(b, (int(S * 0.1), int(S * 0.12)))
    # Parmaklıklar
    gold = (214, 170, 70, 255)
    for i in range(1, 6):
        x = S * (0.08 + i * 0.84 / 6)
        d.line([(x, S * 0.1), (x, S * 0.9)], fill=gold, width=SS * 3)
    d.rounded_rectangle([S * 0.06, S * 0.06, S * 0.94, S * 0.94], radius=S * 0.07, outline=gold,
                        width=SS * 4)
    d.line([(S * 0.06, S * 0.5), (S * 0.94, S * 0.5)], fill=(180, 140, 55, 255), width=SS * 2)
    return down(img, size)


# =============================================================================
# Parçacık sprite'ları
# =============================================================================

def shard(seed, size=32):
    rng = np.random.default_rng(seed)
    S = size * SS
    n = rng.integers(3, 6)
    angles = np.sort(rng.uniform(0, 2 * np.pi, n))
    radii = rng.uniform(0.34, 0.48, n) * S
    pts = [(S / 2 + r * math.cos(a), S / 2 + r * math.sin(a)) for a, r in zip(angles, radii)]
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.polygon(pts, fill=(235, 235, 235, 255))
    # Bir yüzü açık, bir yüzü koyu: kırık parça hissi.
    d.polygon([pts[0], pts[1], (S / 2, S / 2)], fill=(255, 255, 255, 255))
    d.polygon([pts[-1], pts[-2], (S / 2, S / 2)], fill=(185, 185, 185, 255))
    return down(img, size)


def radial(size, power=2.0, core=0.0):
    y, x = np.mgrid[0:size, 0:size]
    r = np.sqrt((x - size / 2 + 0.5) ** 2 + (y - size / 2 + 0.5) ** 2) / (size / 2)
    a = np.clip(1 - r, 0, 1) ** power
    a = np.maximum(a, (r < core) * 1.0)
    arr = np.dstack([np.ones_like(a)] * 3 + [a])
    return rgba(arr)


def star4(size=48):
    S = size * SS
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.polygon(star_points(S / 2, S / 2, S * 0.48, S * 0.1, 4, -math.pi / 2),
              fill=(255, 255, 255, 255))
    img = down(img, size)
    glow = radial(size, 2.5)
    glow.putalpha(Image.fromarray((np.array(glow)[..., 3] * 0.5).astype(np.uint8)))
    glow.alpha_composite(img)
    return glow


def ring(size=128):
    y, x = np.mgrid[0:size, 0:size]
    r = np.sqrt((x - size / 2) ** 2 + (y - size / 2) ** 2) / (size / 2)
    a = np.exp(-((r - 0.82) / 0.07) ** 2)
    return rgba(np.dstack([np.ones_like(a)] * 3 + [a]))


def coin(size=48):
    S = size * SS
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.ellipse([S * 0.06, S * 0.06, S * 0.94, S * 0.94], fill=(176, 120, 20, 255))
    d.ellipse([S * 0.1, S * 0.08, S * 0.9, S * 0.86], fill=(240, 190, 50, 255))
    d.ellipse([S * 0.24, S * 0.22, S * 0.76, S * 0.72], outline=(200, 140, 30, 255), width=SS * 3)
    d.polygon(star_points(S * 0.5, S * 0.47, S * 0.16, S * 0.07, 5, -math.pi / 2),
              fill=(255, 235, 140, 255))
    return down(img, size)


def confetti():
    img = Image.new("RGBA", (16, 8), (255, 255, 255, 255))
    return img


# =============================================================================
# Arayüz parçaları (9 dilimli)
# =============================================================================

def panel(size=128, dark=False):
    S = size * SS
    tex = wood(S, S, "#8a5530", "#c8894c", 3, rings=3.0) if not dark else \
        wood(S, S, "#22150c", "#3a2617", 4, rings=3.0)
    arr = tex.copy()
    r = int(S * 0.14)
    mask = rounded_mask(S, r)
    y, x = np.mgrid[0:S, 0:S] / S
    d = np.minimum.reduce([x, y, 1 - x, 1 - y])
    top_or_left = np.minimum(x, y) <= np.minimum(1 - x, 1 - y)
    if dark:
        # İçe gömük: üst/sol iç kenarda gölge, alt/sağda ince ışık.
        rim = np.exp(-d / 0.035)
        shade = np.where(top_or_left, 1 - rim * 0.75, 1 + rim * 0.25)
    else:
        rim = (d < 0.045).astype(float)
        shade = np.where(top_or_left, 1 + rim * 0.28, 1 - rim * 0.4)
        shade = shade * (1 - (d < 0.012) * 0.55)
    arr[..., :3] *= shade[..., None]
    arr[..., 3] = mask
    return down(rgba(arr), size)


def button(size=128, top="#ffb347", bottom="#e8762b", lip="#a8481a"):
    S = size * SS
    r = int(S * 0.2)
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    y, x = np.mgrid[0:S, 0:S] / S
    lip_h = 0.1
    body = rounded_mask(S, r)
    face = np.array(Image.fromarray((rounded_mask(S, r)[: int(S * (1 - lip_h))] * 255)
                                    .astype(np.uint8)).resize((S, int(S * (1 - lip_h))))) / 255
    face_full = np.zeros((S, S))
    face_full[: face.shape[0]] = face
    t = np.clip(y / (1 - lip_h), 0, 1)
    c_top, c_bot, c_lip = hexc(top), hexc(bottom), hexc(lip)
    col = c_top[None, None] * (1 - t[..., None]) + c_bot[None, None] * t[..., None]
    col = np.where(face_full[..., None] > 0.5, col, c_lip[None, None])
    # Parlama
    gloss = np.exp(-((y - 0.2) / 0.1) ** 2) * np.clip(1 - np.abs(x - 0.5) * 2.2, 0, 1) * 0.45
    col = col + gloss[..., None] * face_full[..., None]
    edge = body - rounded_mask(S, r, inset=int(S * 0.02))
    col = col * (1 - edge[..., None] * 0.45)
    arr = np.dstack([np.clip(col, 0, 1), body])
    img = rgba(arr)
    return down(img, size)


def icon(size=512):
    S = size
    bg = rgba(wood(S, S, "#3a2416", "#5c3b23", 21, rings=6.0))
    d = ImageDraw.Draw(bg)
    base = tile_base(128)
    gloss = tile_gloss(128)
    colors = ["#e07a5f", "#3d9ebd", "#f2cc8f", "#81b29a", "#c94c6d", "#e9a03b"]
    layout = [(0, 2, 0), (1, 2, 0), (2, 2, 1), (3, 2, 1), (1, 1, 2), (2, 1, 3), (2, 0, 3),
              (0, 3, 4), (1, 3, 4), (2, 3, 5), (3, 3, 5), (3, 1, 2)]
    cell = 104
    ox, oy = (S - cell * 4) // 2, (S - cell * 4) // 2 + 10
    for gx, gy, ci in layout:
        tile = base.resize((cell, cell), Image.LANCZOS)
        arr = np.array(tile).astype(float) / 255
        arr[..., :3] *= hexc(colors[ci])[None, None]
        t = rgba(arr)
        t.alpha_composite(gloss.resize((cell, cell), Image.LANCZOS))
        bg.alpha_composite(t, (ox + gx * cell, oy + gy * cell))
    d.rounded_rectangle([8, 8, S - 9, S - 9], radius=60, outline=(214, 170, 70, 255), width=14)
    return bg


def main():
    made = []
    made.append(out("bg/wood_dark.png", rgba(wood(512, 512, "#2b1a10", "#4e3322", 11, rings=10, planks=4, warp_amt=0.4))))
    made.append(out("bg/wood_light.png", rgba(wood(256, 256, "#a86b3c", "#d9a066", 12, rings=5))))
    made.append(out("tiles/base.png", tile_base()))
    made.append(out("tiles/gloss.png", tile_gloss()))
    made.append(out("tiles/crystal.png", overlay_crystal()))
    made.append(out("tiles/gold.png", overlay_gold()))
    made.append(out("tiles/glass.png", overlay_glass()))
    made.append(out("tiles/stone.png", tile_stone()))
    made.append(out("tiles/wall.png", tile_wall()))
    made.append(out("tiles/bomb.png", bomb()))
    made.append(out("tiles/cage.png", cage()))
    made.append(out("sprites/bird_a.png", bird()))
    made.append(out("sprites/bird_b.png", bird(wing_up=True)))
    for i in range(4):
        made.append(out("fx/shard%d.png" % i, shard(100 + i)))
    made.append(out("fx/spark.png", radial(64, 2.2)))
    made.append(out("fx/smoke.png", radial(64, 1.2)))
    made.append(out("fx/star.png", star4()))
    made.append(out("fx/ring.png", ring()))
    made.append(out("fx/coin.png", coin()))
    made.append(out("fx/confetti.png", confetti()))
    made.append(out("ui/panel.png", panel()))
    made.append(out("ui/well.png", panel(dark=True)))
    made.append(out("ui/btn_primary.png", button()))
    made.append(out("ui/btn_primary_pressed.png", button(top="#e8962f", bottom="#d0661f")))
    made.append(out("ui/btn.png", button(top="#d9a066", bottom="#a86b3c", lip="#5e3a1f")))
    made.append(out("ui/btn_pressed.png", button(top="#c08850", bottom="#90582e", lip="#5e3a1f")))
    made.append(out("ui/btn_disabled.png", button(top="#8a7a6a", bottom="#6a5c50", lip="#3e342c")))
    made.append(out("ui/btn_teal.png", button(top="#5fd0c8", bottom="#2c9c9a", lip="#1c5e5e")))
    made.append(out("ui/btn_teal_pressed.png", button(top="#4cb8b0", bottom="#238682",
                                                      lip="#1c5e5e")))
    icon_img = icon()
    icon_img.save(os.path.join(ROOT, "icon.png"), optimize=True)
    print("%d dosya + icon.png" % len(made))


if __name__ == "__main__":
    main()
