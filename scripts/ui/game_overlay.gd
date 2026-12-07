class_name GameOverlay
extends CanvasLayer
## Oyun içindeki duraklatma ve oyun bitti panelleri.

signal resume_requested
signal restart_requested
signal menu_requested

## Panel açıldıktan sonra düğmeler bu kadar süre kilitli kalır; böylece oyun
## biterken basılı kalan Space ya da telaşlı bir dokunuş yanlışlıkla seçim yapmaz.
const INPUT_GUARD := 0.5

var _root: Control
var _title: Label
var _info: Label
var _record: Label
var _resume: Button
var _restart: Button
var _menu: Button
var _guard_timer: SceneTreeTimer


func _ready() -> void:
	layer = 10
	_root = Control.new()
	_root.theme = UiTheme.get_theme()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.7)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(560, 0)
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 20)
	panel.add_child(box)

	_title = UiTheme.make_label("", 52, UiTheme.GOLD, 10)
	box.add_child(_title)
	_record = UiTheme.make_label("YENİ REKOR!", 32, Color("81b29a"), 8)
	box.add_child(_record)
	_info = UiTheme.make_label("", 28)
	box.add_child(_info)

	_resume = _button("DEVAM", resume_requested)
	_restart = _button("YENİDEN BAŞLA", restart_requested)
	_menu = _button("ANA MENÜ", menu_requested)
	for b in [_resume, _restart, _menu]:
		box.add_child(b)
	visible = false


func show_pause() -> void:
	_title.text = "DURAKLATILDI"
	_title.add_theme_color_override("font_color", UiTheme.TEXT)
	_info.visible = false
	_record.visible = false
	_resume.visible = true
	_restart.text = "YENİDEN BAŞLA"
	_open(_resume)


func show_game_over(score: int, best: int, is_record: bool) -> void:
	_title.text = "OYUN BİTTİ"
	_title.add_theme_color_override("font_color", UiTheme.GOLD)
	_info.visible = true
	_info.text = "Skor: %d\nEn iyi: %d" % [score, best]
	_record.visible = is_record
	_resume.visible = false
	_restart.text = "TEKRAR OYNA"
	_open(_restart)


func close() -> void:
	visible = false


func is_open() -> bool:
	return visible


## Testler ve kısayollar için: kilit süresi dolmuş mu?
func is_ready_for_input() -> bool:
	return visible and not _restart.disabled


func _open(focus: Button) -> void:
	visible = true
	_set_buttons_disabled(true)
	_guard_timer = get_tree().create_timer(INPUT_GUARD, true, false, true)
	var timer := _guard_timer
	await timer.timeout
	# Bu arada panel kapanıp yeniden açıldıysa eski zamanlayıcıyı yok say.
	if timer != _guard_timer or not visible:
		return
	_set_buttons_disabled(false)
	focus.grab_focus()


func _set_buttons_disabled(disabled: bool) -> void:
	for b in [_resume, _restart, _menu]:
		b.disabled = disabled


func _button(text: String, sig: Signal) -> Button:
	var b := UiTheme.make_button(text)
	b.pressed.connect(sig.emit)
	return b
