class_name GameOverlay
extends CanvasLayer
## Oyun içindeki paneller: duraklatma, oyun bitti, bölüm tamam, macera bitti,
## zafer. Hepsi aynı kalıp: başlık, vurgu satırı, bilgi metni, düğmeler.

## Panel açıldıktan sonra düğmeler bu kadar süre kilitli kalır; böylece oyun
## biterken basılı kalan Space ya da telaşlı bir dokunuş yanlışlıkla seçim yapmaz.
const INPUT_GUARD := 0.5

var _root: Control
var _title: Label
var _info: Label
var _highlight: Label
var _buttons_box: VBoxContainer
var _buttons: Array[Button] = []
var _guard_timer: SceneTreeTimer


func _ready() -> void:
	layer = 10
	_root = Control.new()
	_root.theme = UiTheme.get_theme()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_root)

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.72)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(580, 0)
	panel.add_theme_stylebox_override("panel", UiTheme.dialog_box())
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 18)
	panel.add_child(box)

	_title = UiTheme.make_label("", 50, UiTheme.GOLD, 10)
	box.add_child(_title)
	_highlight = UiTheme.make_label("", 32, Color("81b29a"), 8)
	box.add_child(_highlight)
	_info = UiTheme.make_label("", 24)
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info.custom_minimum_size.x = 500
	box.add_child(_info)
	_buttons_box = VBoxContainer.new()
	_buttons_box.add_theme_constant_override("separation", 16)
	box.add_child(_buttons_box)
	visible = false


## `buttons`: [[metin, Callable], ...]. `guard`: düğmelerin kilitli kalacağı süre.
func show_panel(
		title: String, title_color: Color, info: String, highlight: String,
		buttons: Array, guard := INPUT_GUARD) -> void:
	_title.text = title
	_title.add_theme_color_override("font_color", title_color)
	_info.text = info
	_info.visible = info != ""
	_highlight.text = highlight
	_highlight.visible = highlight != ""
	for b in _buttons:
		b.queue_free()
	_buttons.clear()
	for spec in buttons:
		var b := (UiTheme.make_primary_button(spec[0]) if _buttons.is_empty()
				else UiTheme.make_button(spec[0]))
		var action: Callable = spec[1]
		b.pressed.connect(func() -> void:
			Audio.play(&"click")
			action.call()
		)
		_buttons_box.add_child(b)
		_buttons.append(b)
	if not _buttons.is_empty():
		_open(_buttons[0], guard)


func close() -> void:
	visible = false


func is_open() -> bool:
	return visible


## Testler ve kısayollar için: kilit süresi dolmuş mu?
func is_ready_for_input() -> bool:
	return visible and not _buttons.is_empty() and not _buttons[0].disabled


## Metni verilen düğme (testler için).
func button(text: String) -> Button:
	for b in _buttons:
		if b.text == text:
			return b
	return null


func title_text() -> String:
	return _title.text


func _open(focus: Button, guard: float) -> void:
	visible = true
	if guard <= 0.0:
		_set_buttons_disabled(false)
		_focus.call_deferred(focus)
		return
	_set_buttons_disabled(true)
	_guard_timer = get_tree().create_timer(guard, true, false, true)
	var timer := _guard_timer
	await timer.timeout
	# Bu arada panel kapanıp yeniden açıldıysa eski zamanlayıcıyı yok say.
	if timer != _guard_timer or not visible or not is_instance_valid(focus):
		return
	_set_buttons_disabled(false)
	_focus(focus)


func _focus(button: Button) -> void:
	if is_instance_valid(button) and button.is_inside_tree() and button.visible:
		button.grab_focus()


func _set_buttons_disabled(disabled: bool) -> void:
	for b in _buttons:
		b.disabled = disabled
