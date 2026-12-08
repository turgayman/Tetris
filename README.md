# Blok Destesi

Godot 4.7 ile yapılmış **roguelike, deste kurmalı düşen blok bulmaca** oyunu.

Klasik "satır tamamla" oynanışının üstüne bir deste/roguelike katmanı kurulu:
düşen parçalar senin **desten**; her bölümde süre bitmeden hedef puana ulaşmaya
çalışıyor, bölüm aralarında dükkândan **tılsım** ve **parça kartı** alıp desteni
ve kuralları kendi lehine çeviriyorsun. Her katın sonunda kuralları bozan bir
**patron** bekliyor. Kurtarma bölümlerinde tahtanın dibindeki kafesli kuşları
satır silerek özgür bırakıyorsun. Ayrıca düşmesiz, sürükle-bırak **Yerleştir**
modu ve sonsuz **Klasik** mod var.

Görünüm tamamen kod ile üretilir (`tools/make_art.py`): ahşap dokular, parlak çini
karolar (altın, kristal, cam, taş, bomba, kafes), kuş, kıymık ve kıvılcım
parçacıkları, ahşap düğmeler. Silinen her karo parçacık sistemiyle kırılır;
komboda büyük yazılar, altın uçuşu ve konfeti var.

| Ana menü | Harita | Dükkân | Bölüm |
| --- | --- | --- | --- |
| ![Ana menü](docs/menu.png) | ![Harita](docs/map.png) | ![Dükkân](docs/shop.png) | ![Bölüm](docs/run.png) |

| Kombo + kırılma | Kurtarma: kafesli kuşlar | Patron: Taş Duvar | Bölüm tamam |
| --- | --- | --- | --- |
| ![Silme](docs/runclear.png) | ![Kurtarma](docs/rescue.png) | ![Patron](docs/boss.png) | ![Bölüm tamam](docs/roundwon.png) |

| Yerleştir | Yerleştir: kombo | Klasik mod |
| --- | --- | --- |
| ![Yerleştir](docs/place.png) | ![Yerleştir kombo](docs/placeclear.png) | ![Klasik](docs/gameplay.png) |

## Nasıl oynanır

**Macera:** 6 kat × 3 bölüm (Küçük, Kurtarma, Patron). Her bölümün bir **hedefi**
ve **süresi** var. Süre dolmadan hedefe ulaşırsan bölümü kazanırsın;
ulaşamazsan ya da tahta taşarsa macera biter. 18 bölümün hepsini geçmek zaferdir.
Macera her bölüm başında kaydedilir; ana menüden **Devam Et** ile sürdürülür.

**Kurtarma bölümü:** tahta, altta dağınık bloklar ve 2×2 kafeslerle başlar.
Kafesin bulunduğu bir satırı silince kafes kırılır, kuş uçup kurtulur (+1 altın).
Bomba da kafes kırar. Kuş sayısı katla artar (2, 2, 3, 3, 4, 4); hepsini
kurtarınca bölüm kazanılır.

**Puan = çip × çarpan.** Satır silmek çip verir (1/2/3/4 satır: 100/300/500/800,
art arda silmek kombo bonusu). Tılsımlar ve özel bloklar çipi ve çarpanı büyütür;
"x" çarpanlar en sonda çarpılır. Her silmede hangi tılsımın ne kattığı ekranda yazar.

**Altın:** bölüm ödülü (3/4/6), kalan her 15 saniye için +1, faiz (her 5 altına
+1, en fazla 5) ve altın bloklar.

**Dükkân** (her bölümden sonra):
- 3 tılsım teklifi (en fazla 5 tılsım taşınır; nadirlik: yaygın/nadir/efsane)
- 2 parça kartı teklifi (mini parçalar, bomba, kaplamalı parçalar)
- Kart sil (3 altın, dükkân başına bir kez; deste en az 3 kart kalır)
- Tılsım sat (fiyatının yarısı), yenile (2 altın, her seferinde +1)

**Özel parçalar ve bloklar**

| Kart | Etkisi |
| --- | --- |
| Nokta, İkili, Üçlü Çubuk, Köşe | Boşluk doldurmak için küçük parçalar |
| Bomba | Konduğu yerde 3×3 alanı patlatır, her blok +10 puan |
| Altın kaplama | Silinen her altın blok +1 altın |
| Kristal kaplama | Silinen her kristal blok +0,5 çarpan |
| Cam kaplama | Silinen her cam blok +50 çip |

**Patronlar** (her katın 3. bölümü, haritada önceden görünür)

| Patron | Kural |
| --- | --- |
| Taş Duvar | Bölüm altta 4 sıra taşla başlar |
| Yükselen Zemin | Her 12 saniyede alttan bir taş sırası yükselir |
| Sis | Sıradaki parçalar görünmez |
| Kelepçe | Tut kullanılamaz, sadece saat yönünde dönülür |
| Fırtına | Parçalar iki kat hızlı düşer |
| Dar Kuyu | Sağdaki 2 sütun duvarla kapalı |
| Kalın Kabuk | Hedef puan %40 daha yüksek |

**Tılsımlar**

| Tılsım | Etkisi | Fiyat | Nadirlik |
| --- | --- | --- | --- |
| Sabırlı | Tek satır silince +80 çip. | 3 | yaygın |
| Çifte Kavrulmuş | 2 satır silince +2 çarpan. | 4 | yaygın |
| Üç Kuruş | 3 satır silince +3 çarpan. | 5 | yaygın |
| Dört Dörtlük | 4 satır silince çarpan x2. | 6 | nadir |
| Zincirleme | Her kombo adımı için +0.5 çarpan. | 6 | nadir |
| Kum Saati | Her bölüm +20 saniye. | 5 | yaygın |
| Ağır Çekim | Parçalar %30 daha yavaş düşer. | 5 | yaygın |
| Kumbara | Her bölüm sonunda +3 altın. | 5 | yaygın |
| Tefeci | Faiz sınırı 5'ten 10 altına çıkar. | 6 | nadir |
| Midas | Altın bloklar 2 kat altın ve +30 çip verir. | 6 | nadir |
| Billur Köşk | Kristal bloklar +0.5 yerine +1 çarpan verir. | 6 | nadir |
| Temiz Sayfa | Tahta tamamen temizlenince çarpan x4. | 5 | nadir |
| Erken Kuş | Bölümün ilk 30 saniyesinde +1.5 çarpan. | 5 | yaygın |
| Son Dakika | Son 20 saniyede çarpan x2. | 6 | nadir |
| Planlamacı | Tutulmamış parçayla yapılan silmeler +1 çarpan. | 4 | yaygın |
| Koleksiyoncu | Sahip olduğun her tılsım için +0.4 çarpan. | 7 | efsane |
| Sade Deste | Destende 7'den az kart varsa eksik her kart için +0.75 çarpan. | 6 | nadir |
| Kalabalık | Destendeki her kart için her silmede +8 çip. | 5 | yaygın |
| Çubuk Ustası | Çubuk ile yapılan silmeler +2 çarpan. | 5 | yaygın |
| Tepe Ustası | Tepe ile yapılan silmeler +120 çip. | 4 | yaygın |
| Yıkım Ustası | Bombalar 5x5 alanı patlatır, her blok +20 çip. | 6 | nadir |
| Yedek Kalp | Tahta taşınca bir kez kurtarır, sonra kırılır. | 7 | efsane |
| Zaman Hırsızı | Hedefe erken ulaşınca kalan her 10 sn için +1 altın. | 5 | nadir |
| Dürbün | Sisli patronda bile 2 parça görürsün; her silmede +20 çip. | 3 | yaygın |

**Yerleştir modu:** süre ve düşme yok. Alttaki üç parçayı 8×8 tahtaya sürükle;
dolan satır ve sütunlar kırılır. Puan: konan her kare 1 + silme puanı
(1/2/3/4 çizgi: 100/300/600/1000…) × seri çarpanı. Üst üste silmek seriyi büyütür
(her adım +0,5), 3 hamle silmezsen seri biter. Tahtayı tamamen temizlemek +1000.
Elindeki hiçbir parça sığmazsa oyun biter; en iyi skor kaydedilir.

**Klasik mod:** hedef ve dükkân olmadan sonsuz oyun; her 10 satırda seviye ve hız artar,
en iyi skor kaydedilir.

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

- **Ana menü:** Devam Et (kayıtlı macera varsa), Macera / Yeni Macera (eskisinin
  üzerine yazmadan önce onay ister), Yerleştir, Klasik Mod, Nasıl Oynanır, Ayarlar, Çıkış.
  En iyi kat, zafer sayısı, Yerleştir ve Klasik rekorları gösterilir.
- **Ayarlar:** müzik, ses efektleri, hayalet parça, ekran sarsıntısı, titreşim,
  rekorları sıfırla (`user://save.cfg`).
- **Harita:** bulunulan kat, üç bölümün hedef/süre/ödülü, patron kuralı, altın,
  deste ve tılsımlar; Başla, Deste, Menü.
- **Duraklatma:** macerada bölümden çıkarsan bölüm baştan başlar (bölüm içinde
  kazanılan altın geri alınır).

## Ses ve müzik

Tüm sesler ve iki müzik (menü ve oyun) `tools/make_audio.py` ile sıfırdan
sentezlenir; dışarıdan örnek kullanılmaz. Müzikler bu oyun için yazılmış özgün
ezgilerdir (hicaz dizisinde, saz benzeri telli + darbuka benzeri vurmalı).

```bash
python3 tools/make_audio.py   # numpy + ffmpeg (libvorbis) gerekir
```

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
godot --headless --script res://tests/test_core.gd   # tahta, döndürme, puan, deste
godot --headless --script res://tests/test_touch.gd  # dokunmatik düğmeler, paneller
godot --headless --script res://tests/test_menu.gd   # ana menü
godot --headless --script res://tests/test_run.gd    # macera: ekonomi, tılsımlar, patronlar, kurtarma, ekranlar
godot --headless --script res://tests/test_place.gd  # Yerleştir: tahta, şekiller, sürükle-bırak, seri
```

Uçtan uca tur: bir bot gerçek dokunuşlarla bütün düğmelere basar, Yerleştir'i,
Klasik'i ve Macera'nın 18 bölümünü sonuna kadar oynar, her ekranın görüntüsünü alır;
ekrandan taşan/üst üste binen düğmeleri ve motor hatalarını listeler:

```bash
xvfb-run godot --rendering-driver opengl3 --resolution 720x1560 \
    --script res://tools/qa_tour.gd -- /tmp/qa      # ya da: ... /tmp/qa place
```

Ekran görüntüsü almak için (Linux'ta ekransız ortamda `xvfb-run` ile):

```bash
godot --resolution 720x1280 --script res://tools/screenshot.gd -- $PWD/docs/run.png run --touch
# sahneler: menu, howto, settings, map, shop, run, runclear, rescue, boss, roundwon,
#           place, placeclear, gameplay, clear, pause, gameover
```

## Klasör yapısı

```
scenes/menu.tscn               Ana menü (açılış sahnesi)
scenes/map.tscn                Macera haritası
scenes/shop.tscn               Dükkân
scenes/game.tscn               Oyun sahnesi (macera bölümü ya da klasik)
scenes/place.tscn              Yerleştir modu
scripts/game.gd                Oyun döngüsü, giriş, bölüm/patron kuralları
scripts/game_view.gd           Tahta, paneller, efektler ve parçacık çizimi
scripts/autoload/save_data.gd  Rekorlar ve ayarlar (kalıcı)
scripts/autoload/run_state.gd  Macera durumu: kat, altın, deste, tılsımlar, kayıt
scripts/autoload/audio.gd      Ses efektleri ve müzik
scripts/run/perk_db.gd         Tılsım listesi
scripts/run/perk_effects.gd    Tılsım ve özel blok etkileri (puan kancası)
scripts/run/boss_db.gd         Patron listesi
scripts/run/card_db.gd         Dükkân kartları ve fiyatları
scripts/place/                 Yerleştir: 8×8 tahta, şekiller, sürükle-bırak sahnesi
scripts/fx/fx_layer.gd         Parçacık efektleri (kırılma, kıvılcım, patlama, konfeti,
                               altın/kuş uçuşu, kombo yazıları)
scripts/ui/art.gd              Üretilmiş görsellerin tek listesi
scripts/ui/block_painter.gd    Çini karo, kafes ve hayalet çizimi
scripts/ui/                    Menü, harita, dükkân, deste, paneller, düğmeler, tema
scripts/core/                  Saf oyun mantığı (sahneden bağımsız, test edilebilir)
  board.gd                     Tahta, çarpışma, satır silme, taş sırası
  piece_def.gd                 Parça tanımı (Resource)
  piece_library.gd             Parçalar, mini parçalar, kaplamalı türevler
  piece_bag.gd                 Deste: karıştırma, çekme, kart ekleme/çıkarma
  rotation_system.gd           Döndürme ve duvar tekmesi tabloları
  scoring.gd                   Çip × çarpan puanı, kombo, seviye
art/                           Üretilmiş görseller (ahşap, karolar, efektler, arayüz)
                               ve Baloo 2 yazı tipi (OFL)
audio/                         Üretilmiş sesler (sfx/*.wav, music/*.ogg)
tests/                         Otomatik testler
tools/screenshot.gd            Ekran görüntüsü aracı
tools/qa_tour.gd               Uçtan uca test turu (bot oyuncu + ekran denetimi)
tools/make_audio.py            Ses ve müzik üreticisi
tools/make_art.py              Görsel üreticisi (numpy + Pillow)
```

## Yol haritası

- [x] **1. Adım — Temel sistem:** tahta, döndürme + duvar tekmesi, puan/kombo,
      tut, sıradaki parçalar, hayalet parça, dikey ekran + dokunmatik düğmeler
- [x] **Menüler:** ana menü, nasıl oynanır, ayarlar, paneller, rekor kaydı
- [x] **2. Adım — Bölüm sistemi:** 6 kat × 3 bölüm, hedef puan + süre, altın ve faiz
- [x] **3. Adım — Dükkân ve tılsımlar:** 24 tılsım, deste düzenleme, mini parçalar,
      bomba, altın/kristal/cam bloklar
- [x] **4. Adım — Patronlar ve cila:** 7 patron, özgün müzik ve ses efektleri,
      parçacıklar, ekran sarsıntısı
- [x] **2.0 — Yeni görünüm:** ahşap ve çini karolar, CPUParticles2D ile kırılma
      efektleri, kombo yazıları, altın uçuşu, konfeti; kafesli kuş kurtarma
      bölümleri; sürükle-bırak Yerleştir modu
