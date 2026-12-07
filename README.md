# Blok Destesi

Godot 4.7 ile yapılan roguelike düşen blok bulmaca oyunu (çalışma adı).

Klasik "satır tamamla" mekaniğinin üstüne bir deste/roguelike katmanı kuruyoruz:
düşen parçalar senin **desten**; bölüm aralarında dükkândan parça ve perk alıp
desteni ve kurallarını değiştiriyorsun.

| Ana menü | Oynanış | Satır silme | Oyun bitti |
| --- | --- | --- | --- |
| ![Ana menü](docs/menu.png) | ![Oynanış](docs/gameplay.png) | ![Satır silme](docs/clear.png) | ![Oyun bitti](docs/gameover.png) |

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

**Telefonda:** oyun dikey açılır, ekranın altında düğmeler var.

| Düğme | Eylem |
| --- | --- |
| ◀ ▶ | Sola / sağa (basılı tutunca kayar; parmağı kaydırarak yön değiştirilebilir) |
| ▼ (geniş) | Yumuşak düşürme |
| ↺ ↻ | Ters / saat yönünde döndür |
| TUT | Parçayı tut |
| BIRAK | Sert düşürme |
| ❚❚ | Duraklat |

Birden fazla düğmeye aynı anda basılabilir. Ayrıca tahtanın üstünde kısa dokunma
döndürür, kaydırma hareket ettirir, aşağı fırlatma bırakır, yukarı fırlatma tutar.
Android geri tuşu oyunda duraklatır, panel açıkken ana menüye döner, ana menüde çıkar.

## Menüler

- **Ana menü:** Oyna, Nasıl Oynanır, Ayarlar, Çıkış; en iyi skor gösterilir.
- **Ayarlar:** hayalet parça, ekran sarsıntısı, titreşim, rekoru sıfırla.
  `user://save.cfg` dosyasında saklanır (`SaveData` autoload).
- **Duraklatma paneli:** Devam, Yeniden Başla, Ana Menü.
- **Oyun bitti paneli:** skor, en iyi skor, yeni rekor; Tekrar Oyna, Ana Menü.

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
godot --headless --script res://tests/test_menu.gd
```

Ekran görüntüsü almak için (Linux'ta ekransız ortamda `xvfb-run` ile):

```bash
godot --resolution 720x1280 --script res://tools/screenshot.gd -- docs/gameplay.png gameplay --touch
# sahneler: gameplay, clear, pause, gameover, menu, howto, settings
```

## Klasör yapısı

```
scenes/menu.tscn          Ana menü (açılış sahnesi)
scenes/game.tscn          Oyun sahnesi
scripts/game.gd           Oyun döngüsü, giriş, yerleşim, çizim
scripts/autoload/save_data.gd  En iyi skor ve ayarlar (kalıcı)
scripts/ui/main_menu.gd   Ana menü, Nasıl Oynanır, Ayarlar sayfaları
scripts/ui/game_overlay.gd  Duraklatma ve oyun bitti panelleri
scripts/ui/touch_controls.gd  Ekran düğmeleri (TouchScreenButton)
scripts/ui/menu_background.gd  Menüde düşen parçalar
scripts/ui/ui_theme.gd    Ortak tema (düğme/panel stilleri)
scripts/ui/block_painter.gd  Ortak blok çizimi
scripts/core/             Saf oyun mantığı (sahneden bağımsız, test edilebilir)
  board.gd                Tahta, çarpışma, satır silme
  piece_def.gd            Parça tanımı (Resource)
  piece_library.gd        Parça kayıtları ve başlangıç destesi
  piece_bag.gd            Deste: karıştırma, çekme, kart ekleme/çıkarma
  rotation_system.gd      Döndürme ve duvar tekmesi tabloları
  scoring.gd              Puan, kombo, seviye + perk kancası
tests/test_core.gd        Çekirdek mantık testleri
tests/test_touch.gd       Dokunmatik kontrol ve panel testleri
tests/test_menu.gd        Ana menü testleri
tools/screenshot.gd       Ekran görüntüsü aracı
```

## Yol haritası

- [x] **1. Adım — Temel sistem:** tahta, düşme, döndürme + duvar tekmesi, satır
      silme, puan/kombo/seviye, tut, sıradaki 3 parça, hayalet parça, kilit
      gecikmesi, efektler, dikey ekran + dokunmatik düğmeler, Android APK
- [x] **Menüler:** ana menü, nasıl oynanır, ayarlar, duraklatma ve oyun bitti
      panelleri, en iyi skor kaydı, titreşim
- [ ] **2. Adım — Bölüm sistemi:** hedef puan + süre, kazanma/kaybetme ekranı, para
- [ ] **3. Adım — Dükkân ve perk'ler:** `Resource` tabanlı perk sistemi, deste
      düzenleme, özel parçalar (altın, cam, bomba)
- [ ] **4. Adım — Patronlar ve cila:** patron kuralları, ses/müzik, parçacık efektleri
