extends Control
## Dükkân: bölümler arasında tılsım ve parça kartı alınır, kart silinir,
## tılsım satılır. "DEVAM" haritaya döner.

const MAP_SCENE := "res://scenes/map.tscn"
const PERK_OFFERS := 3
const CARD_OFFERS := 2
const REROLL_BASE := 2
const REMOVE_PRICE := 3

var _perk_offers: Array[StringName] = []
var _card_offers: Array[StringName] = []
var _sold: Dictionary = {}  # teklif kimliği -> true (satın alınanlar)
var _reroll_price := REROLL_BASE
var _remove_used := false
var _money_label: Label
var _content: VBoxContainer
var _deck_view: DeckView


func _ready() -> void:
	theme = UiTheme.get_theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := MenuBackground.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	Run.continue_run()
	_perk_offers = Run.roll_perk_offers(PERK_OFFERS)
	_card_offers = Run.roll_card_offers(CARD_OFFERS)
	_build()
	_deck_view = DeckView.new()
	add_child(_deck_view)
	_deck_view.card_removed.connect(func(_id: StringName) -> void:
		Run.spend(REMOVE_PRICE)
		_remove_used = true
		_refresh()
	)
	Audio.play_music(&"menu")


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if _deck_view != null and _deck_view.visible:
			_deck_view.hide()
		else:
			# Bildirim dağıtılırken sahne değişmesin: bir sonraki kareye ertele.
			_continue.call_deferred()


func _build() -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 28)
	margin.add_theme_constant_override("margin_top", 56)
	margin.add_theme_constant_override("margin_bottom", 32)
	add_child(margin)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 12)
	margin.add_child(outer)

	var head := HBoxContainer.new()
	var title := UiTheme.make_label("DÜKKÂN", 50, UiTheme.GOLD, 10)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	head.add_child(title)
	_money_label = UiTheme.make_label("", 32, Color("e8b931"), 8)
	head.add_child(_money_label)
	outer.add_child(head)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	outer.add_child(scroll)
	_content = VBoxContainer.new()
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_theme_constant_override("separation", 12)
	scroll.add_child(_content)

	var bottom := HBoxContainer.new()
	bottom.alignment = BoxContainer.ALIGNMENT_CENTER
	bottom.add_theme_constant_override("separation", 16)
	var reroll := UiTheme.make_button("")
	reroll.name = "Reroll"
	reroll.custom_minimum_size = Vector2(300, 96)
	reroll.pressed.connect(_reroll)
	bottom.add_child(reroll)
	var cont := UiTheme.make_primary_button("DEVAM")
	cont.custom_minimum_size = Vector2(300, 96)
	cont.pressed.connect(_continue)
	bottom.add_child(cont)
	outer.add_child(bottom)
	_refresh()


func _refresh() -> void:
	_money_label.text = "%d altın" % Run.money
	var reroll: Button = find_child("Reroll", true, false)
	reroll.text = "YENİLE (%d)" % _reroll_price
	reroll.disabled = not Run.can_afford(_reroll_price)
	for c in _content.get_children():
		c.queue_free()

	_content.add_child(_section("TILSIMLAR  (%d/%d)" % [Run.perks.size(), Run.MAX_PERKS]))
	for id in _perk_offers:
		_content.add_child(_perk_offer(id))
	_content.add_child(_section("PARÇA KARTLARI"))
	for id in _card_offers:
		_content.add_child(_card_offer(id))
	_content.add_child(_section("HİZMET"))
	_content.add_child(_remove_service())
	if not Run.perks.is_empty():
		_content.add_child(_section("SENİN TILSIMLARIN"))
		for id in Run.perks:
			_content.add_child(_owned_perk(id))


func _section(text: String) -> Label:
	var l := UiTheme.make_label(text, 22, UiTheme.TEXT_DIM)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	return l


## Ortak satır kalıbı: solda resim, ortada ad + açıklama, sağda düğme.
func _row(icon: Control, title: String, desc: String, button: Button) -> Control:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiTheme.card_box())
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	panel.add_child(h)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(icon)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var t := Label.new()
	t.text = title
	t.add_theme_font_size_override("font_size", 24)
	v.add_child(t)
	var d := Label.new()
	d.text = desc
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d.add_theme_font_size_override("font_size", 18)
	d.add_theme_color_override("font_color", UiTheme.TEXT_DIM)
	v.add_child(d)
	h.add_child(v)
	button.custom_minimum_size = Vector2(150, 80)
	button.size_flags_horizontal = Control.SIZE_SHRINK_END
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.add_theme_font_size_override("font_size", 26)
	button.add_theme_constant_override("outline_size", 5)
	h.add_child(button)
	return panel


func _perk_offer(id: StringName) -> Control:
	var info := PerkDB.get_perk(id)
	var price: int = info["price"]
	var b := Button.new()
	var rarity: String = ["", "", "  · nadir", "  · efsane"][info["rarity"]]
	if _sold.has(id):
		b.text = "ALINDI"
		b.disabled = true
	elif Run.perks.size() >= Run.MAX_PERKS:
		b.text = "DOLU"
		b.disabled = true
	else:
		b.text = "%d altın" % price
		b.disabled = not Run.can_afford(price)
		b.pressed.connect(_buy_perk.bind(id, price))
	return _row(PerkBadge.create(id, 72), info["name"] + rarity, info["desc"], b)


func _card_offer(id: StringName) -> Control:
	var price := CardDB.price_of(id)
	var b := Button.new()
	if _sold.has(id):
		b.text = "ALINDI"
		b.disabled = true
	else:
		b.text = "%d altın" % price
		b.disabled = not Run.can_afford(price)
		b.pressed.connect(_buy_card.bind(id, price))
	return _row(PiecePreview.create(id, Vector2(90, 72)), CardDB.name_of(id),
			CardDB.describe(id), b)


func _remove_service() -> Control:
	var b := Button.new()
	if _remove_used:
		b.text = "KULLANILDI"
		b.disabled = true
	else:
		b.text = "%d altın" % REMOVE_PRICE
		b.disabled = not Run.can_afford(REMOVE_PRICE) or Run.deck.size() <= 3
		b.pressed.connect(func() -> void:
			Audio.play(&"click")
			_deck_view.open(true)
		)
	var icon := Label.new()
	icon.text = "X"
	icon.custom_minimum_size = Vector2(72, 72)
	icon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	icon.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	icon.add_theme_font_size_override("font_size", 40)
	icon.add_theme_color_override("font_color", Color("c94c6d"))
	var desc := "Desteden bir kart çıkar (dükkân başına bir kez). Şu an %d kart." % Run.deck.size()
	return _row(icon, "Kart Sil", desc, b)


func _owned_perk(id: StringName) -> Control:
	var info := PerkDB.get_perk(id)
	var value := PerkDB.sell_price(id)
	var b := Button.new()
	b.text = "SAT +%d" % value
	b.pressed.connect(func() -> void:
		Run.sell_perk(id)
		Audio.play(&"coin")
		_refresh()
	)
	return _row(PerkBadge.create(id, 56), info["name"], info["desc"], b)


func _buy_perk(id: StringName, price: int) -> void:
	if _sold.has(id) or Run.perks.has(id) or Run.perks.size() >= Run.MAX_PERKS \
			or not Run.spend(price):
		Audio.play(&"error")
		return
	Run.add_perk(id)
	_sold[id] = true
	Audio.play(&"buy")
	_refresh()


func _buy_card(id: StringName, price: int) -> void:
	if _sold.has(id) or not Run.spend(price):
		Audio.play(&"error")
		return
	Run.deck.append(id)
	_sold[id] = true
	Audio.play(&"buy")
	_refresh()


func _reroll() -> void:
	if not Run.spend(_reroll_price):
		Audio.play(&"error")
		return
	_reroll_price += 1
	_sold.clear()
	_perk_offers = Run.roll_perk_offers(PERK_OFFERS)
	_card_offers = Run.roll_card_offers(CARD_OFFERS)
	Audio.play(&"buy")
	_refresh()


func _continue() -> void:
	Audio.play(&"click")
	Run.save_run()
	get_tree().change_scene_to_file(MAP_SCENE)
