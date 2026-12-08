class_name DeckView
extends Control
## Desteyi gösteren tam ekran katman. `remove_mode` açıkken bir karta dokunmak
## onu desteden çıkarır (dükkândaki "Kart sil" hizmeti).

signal card_removed(id: StringName)
signal closed

var remove_mode := false
var _grid: GridContainer
var _title: Label
var _hint: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UiTheme.get_theme()
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.9)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 32)
	margin.add_theme_constant_override("margin_top", 70)
	margin.add_theme_constant_override("margin_bottom", 40)
	add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 18)
	margin.add_child(box)

	_title = UiTheme.make_label("DESTE", 44, UiTheme.GOLD, 10)
	box.add_child(_title)
	_hint = UiTheme.make_label("", 20, UiTheme.TEXT_DIM)
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_hint)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	_grid = GridContainer.new()
	_grid.columns = 3
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", 12)
	_grid.add_theme_constant_override("v_separation", 12)
	scroll.add_child(_grid)

	var close := UiTheme.make_button("KAPAT")
	close.pressed.connect(func() -> void:
		Audio.play(&"click")
		hide()
		closed.emit()
	)
	box.add_child(close)
	hide()


func open(remove := false) -> void:
	remove_mode = remove
	_title.text = "KART SİL" if remove else "DESTEN"
	_refresh()
	show()


func _refresh() -> void:
	for c in _grid.get_children():
		c.queue_free()
	var deck: Array[StringName] = Run.deck
	if remove_mode:
		_hint.text = "Çıkarmak istediğin karta dokun. Deste en az 3 kart kalmalı."
	else:
		_hint.text = "%d kart. Parçalar bu desteden karıştırılarak gelir; az kart, " % deck.size() \
				+ "sevdiğin parçaların daha sık gelmesi demek."
	var sorted := deck.duplicate()
	sorted.sort()
	for id in sorted:
		_grid.add_child(_card(id))


func _card(id: StringName) -> Control:
	var b := Button.new()
	b.custom_minimum_size = Vector2(200, 150)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if not remove_mode:
		# Sadece bakılıyor: düğme gibi değil, koyu kart gibi görünsün.
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.focus_mode = Control.FOCUS_NONE
		var card := UiTheme.card_box()
		card.bg_color.a = 1.0
		for state in ["normal", "hover", "pressed", "disabled", "focus"]:
			b.add_theme_stylebox_override(state, card)
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	var preview := PiecePreview.create(id, Vector2(180, 90))
	preview.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(preview)
	var name_label := UiTheme.make_label(CardDB.name_of(id), 17)
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(name_label)
	b.add_child(v)
	if remove_mode:
		b.pressed.connect(func() -> void:
			if Run.remove_card(id):
				Audio.play(&"buy")
				hide()
				card_removed.emit(id)
			else:
				Audio.play(&"error")
		)
	return b
