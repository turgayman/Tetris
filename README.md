# Blok Destesi

Godot 4.7 ile yapılan roguelike düşen blok bulmaca oyunu (çalışma adı).

Klasik "satır tamamla" mekaniğinin üstüne bir deste/roguelike katmanı kuruyoruz:
düşen parçalar senin **desten**; bölüm aralarında dükkândan parça ve perk alıp
desteni ve kurallarını değiştiriyorsun.

![Oynanış](docs/gameplay.png)

| Satır silme | Oyun bitti |
| --- | --- |
| ![Satır silme](docs/clear.png) | ![Oyun bitti](docs/gameover.png) |

## Çalıştırma

1. Godot 4.7'yi aç → **İçe Aktar** → bu klasördeki `project.godot`'u seç.
2. **F5** ile çalıştır.

## Kontroller

| Tuş | Eylem |
| --- | --- |
| ← → / A D | Sola / sağa (basılı tutunca kayar) |
| ↑ / X / W | Saat yönünde döndür |
| Z / Q | Ters yönde döndür |
| ↓ / S | Yumuşak düşürme |
| Space | Sert düşürme |
| C / Shift | Parçayı tut (hold) |
| P / Esc | Duraklat |
| R | Yeniden başla |

**Telefonda (dokunmatik):**

| Hareket | Eylem |
| --- | --- |
| Kısa dokunma | Döndür (ekranın sağ yarısı saat yönü, sol yarısı ters) |
| Sağa / sola kaydır | Hareket (her ~34 px bir kare) |
| Aşağı yavaş sürükle | Yumuşak düşürme |
| Aşağı hızlı fırlat | Sert düşürme |
| Yukarı hızlı fırlat | Parçayı tut |
| Geri tuşu | Duraklat (duraklatılmışken: çık) |

## Android APK

`export_presets.cfg` içinde hazır bir "Android" ön ayarı var (gradle'sız, arm64 + armv7).
Godot'da **Proje → Dışa Aktar → Android** ile ya da komut satırından:

```bash
godot --headless --export-debug "Android" build/BlokDestesi.apk
```

Editör Ayarları'nda Android SDK yolu ve debug keystore tanımlı olmalı.

## Testler

```bash
godot --headless --import                         # ilk sefer
godot --headless --script res://tests/test_core.gd
godot --headless --script res://tests/test_touch.gd
```

Ekran görüntüsü almak için (Linux'ta ekransız ortamda `xvfb-run` ile):

```bash
godot --script res://tools/screenshot.gd -- docs/gameplay.png gameplay   # gameplay | clear | gameover
```

## Klasör yapısı

```
scenes/main.tscn          Ana sahne
scripts/game.gd           Oyun döngüsü, giriş, çizim
scripts/core/             Saf oyun mantığı (sahneden bağımsız, test edilebilir)
  board.gd                Tahta, çarpışma, satır silme
  piece_def.gd            Parça tanımı (Resource)
  piece_library.gd        Parça kayıtları ve başlangıç destesi
  piece_bag.gd            Deste: karıştırma, çekme, kart ekleme/çıkarma
  rotation_system.gd      Döndürme ve duvar tekmesi tabloları
  scoring.gd              Puan, kombo, seviye + perk kancası
tests/test_core.gd        Çekirdek mantık testleri
tests/test_touch.gd       Dokunmatik kontrol testleri
tools/screenshot.gd       Ekran görüntüsü aracı
```

## Yol haritası

- [x] **1. Adım — Temel sistem:** tahta, düşme, döndürme + duvar tekmesi, satır
      silme, puan/kombo/seviye, tut, sıradaki 3 parça, hayalet parça, kilit
      gecikmesi, efektler, dokunmatik kontroller, Android APK
- [ ] **2. Adım — Bölüm sistemi:** hedef puan + süre, kazanma/kaybetme ekranı, para
- [ ] **3. Adım — Dükkân ve perk'ler:** `Resource` tabanlı perk sistemi, deste
      düzenleme, özel parçalar (altın, cam, bomba)
- [ ] **4. Adım — Patronlar ve cila:** patron kuralları, ses/müzik, parçacık efektleri
