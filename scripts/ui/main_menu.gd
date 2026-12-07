extends Control
## Ana menü: Oyna, Nasıl Oynanır, Ayarlar, Çıkış.
## Tüm arayüz koddan kuruluyor; görünüm `UiTheme`'den geliyor.

const GAME_SCENE := "res://scenes/game.tscn"

var _pages: Dictionary = {}  # ad -> Control
var _current := ""
var _best_label: Label
var _reset_button: Button
var _reset_armed := false


func _ready() -> void:
	theme = UiTheme.get_theme()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := MenuBackground.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	_build_main()
	_build_howto()
	_build_settings()
	show_page("main")


func _notification(what: int) -> void:
	# Android geri tuşu: alt sayfadaysa ana menüye dön, ana menüdeyse çık.
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_go_back()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		_go_back()
		get_viewport().set_input_as_handled()


func show_page(page_name: String) -> void:
	_current = page_name
	for key in _pages:
		_pages[key].visible = key == page_name
	_reset_armed = false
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
	var title := UiTheme.make_label("BLOK", 112, UiTheme.GOLD, 14)
	box.add_child(title)
	var title2 := UiTheme.make_label("DESTESİ", 72, UiTheme.TEXT, 12)
	title2.add_theme_constant_override("line_spacing", 0)
	box.add_child(title2)
	box.add_child(UiTheme.make_label("roguelike blok bulmaca", 24, UiTheme.TEXT_DIM))
	box.add_child(_spacer(0.25))
	_best_label = UiTheme.make_label("", 28, UiTheme.GOLD.lightened(0.2), 6)
	box.add_child(_best_label)
	box.add_child(_spacer(0.5))

	var play := UiTheme.make_primary_button("OYNA")
	play.custom_minimum_size.y = 110
	play.add_theme_font_size_override("font_size", 40)
	play.pressed.connect(_on_play)
	box.add_child(play)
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
	var text := Label.new()
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.custom_minimum_size = Vector2(600, 0)
	text.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	text.add_theme_font_size_override("font_size", 23)
	text.text = "\n".join([
		"Düşen parçaları yerleştirip yatay satırları tamamla. Dolan satır silinir ve puan "
		+ "kazanırsın. Parçalar yukarı taşarsa oyun biter.",
		"",
		"PUAN  (× seviye)",
		"  1 satır 100  ·  2 satır 300  ·  3 satır 500  ·  4 satır 800",
		"  Art arda satır silmek kombo bonusu verir.",
		"  Her 10 satırda seviye ve hız artar.",
		"",
		"DÜĞMELER",
		"  Sol / sağ oklar: hareket (basılı tut: kayar)",
		"  Geniş aşağı ok: yavaş indir",
		"  Dönen oklar: iki yöne döndür",
		"  TUT: parçayı sonraya sakla",
		"  BIRAK: parçayı anında yere bırak",
		"",
		"KLAVYE",
		"  Oklar · Z/X döndür · Space bırak · C tut · P duraklat",
		"",
		"Yakında: kendi parça desteni kurduğun bölümler, dükkân ve perk'ler!",
	])
	box.add_child(text)
	box.add_child(_spacer(0.2))
	box.add_child(_nav_button("GERİ", "main"))


func _build_settings() -> void:
	var box := _page("settings")
	box.add_child(UiTheme.make_label("AYARLAR", 48, UiTheme.GOLD, 10))
	box.add_child(_spacer(0.2))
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

func _on_play() -> void:
	get_tree().change_scene_to_file(GAME_SCENE)


func _on_reset_best() -> void:
	# Yanlışlıkla silinmesin: ilk basış onay ister.
	if not _reset_armed:
		_reset_armed = true
	else:
		SaveData.reset_best()
		_reset_armed = false
	_refresh()


func _refresh() -> void:
	if SaveData.best_score > 0:
		_best_label.text = "EN İYİ SKOR: %d" % SaveData.best_score
	else:
		_best_label.text = ""
	if _reset_armed:
		_reset_button.text = "Emin misin? Tekrar bas"
	else:
		_reset_button.text = "Rekoru sıfırla"
	_reset_button.disabled = SaveData.best_score == 0 and not _reset_armed


# =============================================================================
# Yardımcılar
# =============================================================================

## Tam ekran, ortalanmış dikey bir sayfa oluşturur ve içerik kutusunu döndürür.
func _page(page_name: String) -> VBoxContainer:
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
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
	b.pressed.connect(show_page.bind(target))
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
