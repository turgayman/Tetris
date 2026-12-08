extends Control
## Macera haritası: bulunulan kat, üç bölümün hedef/süre/ödül bilgisi, patron
## kuralı, altın, tılsımlar. Buradan bölüm başlatılır ya da deste incelenir.

const GAME_SCENE := "res://scenes/game.tscn"
const MENU_SCENE := "res://scenes/menu.tscn"

var _deck_view: DeckView


func _ready() -> void:
	theme = UiTheme.get_theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := MenuBackground.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	Run.continue_run()
	_build()
	_deck_view = DeckView.new()
	add_child(_deck_view)
	Audio.play_music(&"menu")


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		# Bildirim tüm düğümlere dağıtılırken sahne değişmesin: bir sonraki kareye ertele.
		_to_menu.call_deferred()


func _build() -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 36)
	margin.add_theme_constant_override("margin_top", 60)
	margin.add_theme_constant_override("margin_bottom", 36)
	add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 16)
	margin.add_child(box)

	# Uzun ekranlarda boşluk yalnız ortada toplanmasın: üstte de biraz pay olsun.
	var top_space := Control.new()
	top_space.size_flags_vertical = Control.SIZE_EXPAND_FILL
	top_space.size_flags_stretch_ratio = 0.35
	box.add_child(top_space)
	box.add_child(UiTheme.make_label("MACERA", 22, UiTheme.TEXT_DIM))
	box.add_child(UiTheme.make_label("KAT %d / %d" % [Run.floor_num, Run.FLOORS], 56,
			UiTheme.GOLD, 10))
	box.add_child(_floor_dots())

	for r in range(3):
		box.add_child(_round_card(r))

	var info := HBoxContainer.new()
	info.alignment = BoxContainer.ALIGNMENT_CENTER
	info.add_theme_constant_override("separation", 30)
	info.add_child(UiTheme.make_label("ALTIN: %d" % Run.money, 28, Color("e8b931"), 6))
	info.add_child(UiTheme.make_label("DESTE: %d kart" % Run.deck.size(), 24, UiTheme.TEXT))
	box.add_child(info)
	box.add_child(_perk_row())

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(spacer)

	var start := UiTheme.make_primary_button("BAŞLA")
	start.custom_minimum_size.y = 104
	start.add_theme_font_size_override("font_size", 38)
	start.pressed.connect(_start_round)
	box.add_child(start)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	var deck := UiTheme.make_button("DESTE")
	deck.custom_minimum_size = Vector2(250, 84)
	deck.pressed.connect(func() -> void:
		Audio.play(&"click")
		_deck_view.open(false)
	)
	row.add_child(deck)
	var menu := UiTheme.make_button("MENÜ")
	menu.custom_minimum_size = Vector2(250, 84)
	menu.pressed.connect(_to_menu)
	row.add_child(menu)
	box.add_child(row)
	if not OS.has_feature("mobile"):
		_focus.call_deferred(start)


func _focus(button: Button) -> void:
	if is_instance_valid(button) and button.is_inside_tree():
		button.grab_focus()


## Katları gösteren noktalar: geçilenler dolu, bulunulan çerçeveli.
func _floor_dots() -> Control:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 14)
	for f in range(1, Run.FLOORS + 1):
		var dot := ColorRect.new()
		dot.custom_minimum_size = Vector2(46, 14)
		if f < Run.floor_num:
			dot.color = UiTheme.GOLD
		elif f == Run.floor_num:
			dot.color = UiTheme.GOLD.darkened(0.2).lerp(Color.WHITE, 0.2)
		else:
			dot.color = Color(0, 0, 0, 0.4)
		row.add_child(dot)
	return row


func _round_card(r: int) -> Control:
	var panel := PanelContainer.new()
	var current := r == Run.round_idx
	var done := r < Run.round_idx
	var is_boss := r == 2
	var style := UiTheme.card_box(current, is_boss)
	panel.add_theme_stylebox_override("panel", style)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	panel.add_child(v)

	var head := HBoxContainer.new()
	var title := Label.new()
	title.text = Run.ROUND_NAMES[r].to_upper()
	title.add_theme_font_size_override("font_size", 28)
	var tcol := UiTheme.TEXT if current else UiTheme.TEXT_DIM
	if is_boss:
		tcol = Color("e07a5f") if not done else UiTheme.TEXT_DIM
	title.add_theme_color_override("font_color", tcol)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var status := Label.new()
	status.text = "TAMAM" if done else ("ŞİMDİ" if current else "")
	status.add_theme_color_override("font_color", Color("81b29a") if done else UiTheme.GOLD)
	status.add_theme_font_size_override("font_size", 20)
	head.add_child(status)
	v.add_child(head)

	var details := Label.new()
	var t := Run.time_for(r)
	var goal := "Hedef %d" % Run.target_for(Run.floor_num, r)
	if Run.round_kind(r) == "rescue":
		goal = "%d kuşu kurtar" % Run.birds_for(Run.floor_num)
		var bird := TextureRect.new()
		bird.texture = Art.BIRD_A
		bird.custom_minimum_size = Vector2(44, 44)
		bird.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bird.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		head.add_child(bird)
		head.move_child(bird, 0)
	details.text = "%s   ·   Süre %d:%02d   ·   Ödül %d altın" % [
		goal, floori(t / 60.0), int(t) % 60, Run.ROUND_REWARD[r]]
	details.add_theme_font_size_override("font_size", 20)
	details.add_theme_color_override("font_color", UiTheme.TEXT if current else UiTheme.TEXT_DIM)
	v.add_child(details)
	if is_boss:
		var b := BossDB.get_boss(Run.floor_boss(Run.floor_num))
		var rule := Label.new()
		rule.text = "%s: %s" % [b.get("name", ""), b.get("desc", "")]
		rule.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		rule.add_theme_font_size_override("font_size", 20)
		rule.add_theme_color_override("font_color", Color("e07a5f"))
		v.add_child(rule)
	if done:
		panel.modulate = Color(1, 1, 1, 0.6)
	return panel


func _perk_row() -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	if Run.perks.is_empty():
		v.add_child(UiTheme.make_label("Henüz tılsımın yok. Dükkândan alabilirsin.", 20,
				UiTheme.TEXT_DIM))
		return v
	v.add_child(UiTheme.make_label("TILSIMLAR (%d/%d)" % [Run.perks.size(), Run.MAX_PERKS], 20,
			UiTheme.TEXT_DIM))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 14)
	for id in Run.perks:
		var col := VBoxContainer.new()
		var badge := PerkBadge.create(id, 64)
		badge.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		col.add_child(badge)
		var name_label := UiTheme.make_label(PerkDB.get_perk(id)["name"], 14, UiTheme.TEXT_DIM)
		name_label.custom_minimum_size.x = 110
		name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		col.add_child(name_label)
		row.add_child(col)
	v.add_child(row)
	return v


func _start_round() -> void:
	Audio.play(&"click")
	get_tree().change_scene_to_file(GAME_SCENE)


func _to_menu() -> void:
	Audio.play(&"click")
	get_tree().change_scene_to_file(MENU_SCENE)
