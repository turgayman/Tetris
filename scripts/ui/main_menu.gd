extends Control
## Ana menü: Devam, Macera, Klasik, Nasıl Oynanır, Ayarlar, Çıkış.
## Tüm arayüz koddan kuruluyor; görünüm `UiTheme`'den geliyor.

const GAME_SCENE := "res://scenes/game.tscn"
const MAP_SCENE := "res://scenes/map.tscn"
const PLACE_SCENE := "res://scenes/place.tscn"

var _pages: Dictionary = {}  # ad -> Control
var _current := ""
var _best_label: Label
var _reset_button: Button
var _reset_armed := false
var _new_run_armed := false
var _continue_button: Button
var _run_button: Button


func _ready() -> void:
	theme = UiTheme.get_theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := MenuBackground.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	_build_main()
	_build_howto()
	_build_settings()
	show_page("main")
	Audio.play_music(&"menu")


func _notification(what: int) -> void:
	# Android geri tuşu: alt sayfadaysa ana menüye dön, ana menüdeyse çık.
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		# Bildirim tüm düğümlere dağıtılırken sahne değişmesin: bir sonraki kareye ertele.
		_go_back.call_deferred()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		_go_back()
		get_viewport().set_input_as_handled()


func show_page(page_name: String) -> void:
	_current = page_name
	for key in _pages:
		_pages[key].visible = key == page_name
	_reset_armed = false
	_new_run_armed = false
	_refresh()
	# Klavye/gamepad ile gezinebilmek için ilk düğmeye odaklan (telefonda gerek yok).
	if not OS.has_feature("mobile"):
		_focus_first.call_deferred(page_name)


func _go_back() -> void:
	if _current == "main":
		get_tree().quit()
	else:
		show_page("main")


# =============================================================================
# Sayfalar
# =============================================================================

func _build_main() -> void:
	var box := _page("main")
	box.add_child(_spacer(1.0))
	# İki satırlık başlık: yazı tipinin geniş satır yüksekliği aralarını açmasın.
	var title_box := VBoxContainer.new()
	title_box.add_theme_constant_override("separation", -46)
	box.add_child(title_box)
	title_box.add_child(UiTheme.make_label("BLOK", 112, UiTheme.GOLD, 14))
	title_box.add_child(UiTheme.make_label("DESTESİ", 72, UiTheme.TEXT, 12))
	box.add_child(UiTheme.make_label("roguelike blok bulmaca", 24, UiTheme.TEXT_DIM))
	box.add_child(_spacer(0.25))
	_best_label = UiTheme.make_label("", 24, UiTheme.GOLD.lightened(0.2), 6)
	box.add_child(_best_label)
	box.add_child(_spacer(0.4))

	_continue_button = UiTheme.make_primary_button("")
	_continue_button.custom_minimum_size.y = 104
	_continue_button.add_theme_font_size_override("font_size", 34)
	_continue_button.pressed.connect(_on_continue)
	box.add_child(_continue_button)
	_run_button = UiTheme.make_primary_button("MACERA")
	_run_button.custom_minimum_size.y = 104
	_run_button.add_theme_font_size_override("font_size", 38)
	_run_button.pressed.connect(_on_new_run)
	box.add_child(_run_button)
	var place := UiTheme.make_teal_button("YERLEŞTİR")
	place.pressed.connect(_on_place)
	box.add_child(place)
	var classic := UiTheme.make_button("KLASİK MOD")
	classic.pressed.connect(_on_classic)
	box.add_child(classic)
	box.add_child(_nav_button("NASIL OYNANIR", "howto"))
	box.add_child(_nav_button("AYARLAR", "settings"))
	if not OS.has_feature("web"):
		var quit := UiTheme.make_button("ÇIKIŞ")
		quit.pressed.connect(get_tree().quit)
		box.add_child(quit)
	box.add_child(_spacer(1.0))
	var version: String = ProjectSettings.get_setting("application/config/version", "")
	box.add_child(UiTheme.make_label("v" + version, 18, UiTheme.TEXT_DIM))


func _build_howto() -> void:
	var box := _page("howto")
	box.add_child(UiTheme.make_label("NASIL OYNANIR", 48, UiTheme.GOLD, 10))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	var text := Label.new()
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.add_theme_font_size_override("font_size", 22)
	text.text = "\n".join([
		"MACERA",
		"Altı kat var, her katta üç bölüm: Küçük, Kurtarma ve Patron. Süre dolmadan "
		+ "bölümün hedefini tamamla. Tamamlayamazsan ya da tahta taşarsa macera biter.",
		"",
		"KURTARMA",
		"Tahtanın dibinde kafesli kuşlar var. Kafesin bulunduğu satırları sil, kafes "
		+ "kırılsın ve kuş uçup kurtulsun. Her kuş +1 altın. Bomba da kafes kırar.",
		"",
		"DESTE",
		"Parçalar senin destenden karıştırılarak gelir. Dükkândan yeni kartlar al "
		+ "(mini parçalar, BOMBA, altın/kristal/cam kaplamalı parçalar) ya da istemediğin "
		+ "kartları sil.",
		"",
		"PUAN = ÇİP × ÇARPAN",
		"Silinen satırlar çip verir (1: 100 · 2: 300 · 3: 500 · 4: 800, art arda "
		+ "silmek kombo). Tılsımlar ve kaplamalar çipi ve çarpanı büyütür.",
		"  Altın blok: silinince +1 altın",
		"  Kristal blok: +0,5 çarpan",
		"  Cam blok: +50 çip",
		"  Bomba: konduğu yerde 3×3 alanı patlatır",
		"",
		"ALTIN VE DÜKKÂN",
		"Bölüm sonunda ödül, kalan süre ve faiz (her 5 altına +1) kazanırsın. "
		+ "Dükkânda en fazla 5 tılsım taşıyabilir, istemediğini satabilirsin.",
		"",
		"PATRONLAR",
		"Her katın sonunda kuralları bozan bir patron var: taş duvarlar, yükselen "
		+ "zemin, sis, kilitli tutma, daralan tahta...",
		"",
		"YERLEŞTİR",
		"Düşme yok, süre yok: alttaki üç parçayı sürükleyip 8×8 tahtaya bırak. "
		+ "Dolan satır ve sütunlar kırılır. Art arda silersen seri çarpanı büyür, "
		+ "tahtayı tamamen temizlersen +1000. Hiçbir parça sığmazsa oyun biter.",
		"",
		"KLASİK MOD",
		"Hedef ve dükkân olmadan sonsuz oyun: her 10 satırda hız artar.",
		"",
		"DÜĞMELER",
		"  Sol / sağ oklar: hareket (basılı tut: kayar)",
		"  Geniş aşağı ok: yavaş indir",
		"  Dönen oklar: iki yöne döndür",
		"  TUT: parçayı sonraya sakla  ·  BIRAK: anında yere bırak",
		"",
		"KLAVYE",
		"  Oklar · Z/X döndür · Space bırak · C tut · P duraklat",
	])
	scroll.add_child(text)
	box.add_child(_nav_button("GERİ", "main"))


func _build_settings() -> void:
	var box := _page("settings")
	box.add_child(UiTheme.make_label("AYARLAR", 48, UiTheme.GOLD, 10))
	box.add_child(_spacer(0.2))
	box.add_child(_toggle_button("Müzik", "music_enabled"))
	box.add_child(_toggle_button("Ses efektleri", "sfx_enabled"))
	box.add_child(_toggle_button("Hayalet parça", "ghost_enabled"))
	box.add_child(_toggle_button("Ekran sarsıntısı", "shake_enabled"))
	box.add_child(_toggle_button("Titreşim", "vibration_enabled"))
	_reset_button = UiTheme.make_button("")
	_reset_button.pressed.connect(_on_reset_best)
	box.add_child(_reset_button)
	box.add_child(_spacer(0.2))
	box.add_child(_nav_button("GERİ", "main"))


# =============================================================================
# Olaylar
# =============================================================================

func _on_continue() -> void:
	Audio.play(&"click")
	Run.continue_run()
	get_tree().change_scene_to_file(MAP_SCENE)


func _on_new_run() -> void:
	Audio.play(&"click")
	# Kayıtlı bir macera varsa üzerine yazmadan önce onay iste.
	if Run.has_saved_run() and not _new_run_armed:
		_new_run_armed = true
		_refresh()
		return
	Run.start_new_run()
	get_tree().change_scene_to_file(MAP_SCENE)


func _on_place() -> void:
	Audio.play(&"click")
	get_tree().change_scene_to_file(PLACE_SCENE)


func _on_classic() -> void:
	Audio.play(&"click")
	Run.start_classic()
	get_tree().change_scene_to_file(GAME_SCENE)


func _on_reset_best() -> void:
	Audio.play(&"click")
	# Yanlışlıkla silinmesin: ilk basış onay ister.
	if not _reset_armed:
		_reset_armed = true
	else:
		SaveData.reset_best()
		_reset_armed = false
	_new_run_armed = false
	_refresh()


func _refresh() -> void:
	var stats: PackedStringArray = []
	if SaveData.best_floor > 0:
		stats.append("En iyi kat: %d/%d" % [mini(SaveData.best_floor, Run.FLOORS), Run.FLOORS])
	if SaveData.runs_won > 0:
		stats.append("Zafer: %d" % SaveData.runs_won)
	if SaveData.place_best > 0:
		stats.append("Yerleştir: %d" % SaveData.place_best)
	if SaveData.best_score > 0:
		stats.append("Klasik: %d" % SaveData.best_score)
	_best_label.text = "  ·  ".join(stats)
	var saved := Run.has_saved_run()
	_continue_button.visible = saved
	if saved:
		_continue_button.text = "DEVAM ET  (Kat %d)" % Run.floor_num
	if _new_run_armed:
		_run_button.text = "Silinsin mi? Tekrar bas"
	else:
		_run_button.text = "YENİ MACERA" if saved else "MACERA"
	if _reset_armed:
		_reset_button.text = "Emin misin? Tekrar bas"
	else:
		_reset_button.text = "Rekorları sıfırla"
	var has_record := SaveData.best_score > 0 or SaveData.best_floor > 0 \
			or SaveData.place_best > 0
	_reset_button.disabled = not has_record and not _reset_armed


# =============================================================================
# Yardımcılar
# =============================================================================

## Tam ekran, ortalanmış dikey bir sayfa oluşturur ve içerik kutusunu döndürür.
func _page(page_name: String) -> VBoxContainer:
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 40)
	margin.add_theme_constant_override("margin_top", 70)
	margin.add_theme_constant_override("margin_bottom", 40)
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 18)
	margin.add_child(box)
	add_child(margin)
	_pages[page_name] = margin
	return box


func _nav_button(text: String, target: String) -> Button:
	var b := UiTheme.make_button(text)
	b.pressed.connect(func() -> void:
		Audio.play(&"click")
		show_page(target)
	)
	return b


## SaveData'daki bir bool ayarı açıp kapatan düğme.
func _toggle_button(label: String, setting: String) -> Button:
	var b := UiTheme.make_button("")
	var update := func() -> void:
		b.text = "%s: %s" % [label, "AÇIK" if SaveData.get(setting) else "KAPALI"]
	update.call()
	b.pressed.connect(func() -> void:
		SaveData.set(setting, not SaveData.get(setting))
		SaveData.save_data()
		Audio.refresh()
		Audio.play(&"click")
		update.call()
	)
	return b


func _spacer(ratio: float) -> Control:
	var c := Control.new()
	c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	c.size_flags_stretch_ratio = ratio
	return c


func _focus_first(page_name: String) -> void:
	if not is_inside_tree() or _current != page_name:
		return
	var first := _first_button(_pages[page_name])
	if first != null:
		first.grab_focus()


func _first_button(node: Node) -> Button:
	for child in node.get_children():
		if child is Button and child.visible and not child.disabled:
			return child
		var found := _first_button(child)
		if found != null:
			return found
	return null
