class_name UiTheme
extends RefCounted
## Menü ve panellerin ortak görünümü (Theme). Renkler oyundakiyle aynı.

const BG := Color("12121c")
const PANEL := Color("1b1d2a")
const GOLD := Color("c9a227")
const GOLD_DARK := Color("6b5a1f")
const TEXT := Color("f4ecd8")
const TEXT_DIM := Color("8d8a9e")
const BUTTON_SIZE := Vector2(460, 92)

static var _theme: Theme


static func get_theme() -> Theme:
	if _theme != null:
		return _theme
	var t := Theme.new()
	t.default_font_size = 26

	t.set_stylebox("normal", "Button", _box(PANEL, GOLD_DARK))
	t.set_stylebox("hover", "Button", _box(Color("23263a"), Color("a88a2a")))
	t.set_stylebox("pressed", "Button", _box(Color("2c3046"), GOLD))
	t.set_stylebox("hover_pressed", "Button", _box(Color("2c3046"), GOLD))
	t.set_stylebox("disabled", "Button", _box(Color("15161f"), Color("3a3424")))
	var focus := _box(Color(0, 0, 0, 0), GOLD, 4)
	focus.draw_center = false
	t.set_stylebox("focus", "Button", focus)
	t.set_color("font_color", "Button", TEXT)
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_pressed_color", "Button", GOLD.lightened(0.3))
	t.set_color("font_hover_pressed_color", "Button", GOLD.lightened(0.3))
	t.set_color("font_focus_color", "Button", Color.WHITE)
	t.set_color("font_disabled_color", "Button", TEXT_DIM.darkened(0.3))
	t.set_font_size("font_size", "Button", 30)

	t.set_color("font_color", "Label", TEXT)
	t.set_color("font_outline_color", "Label", Color(0, 0, 0, 0.85))
	t.set_font_size("font_size", "Label", 24)

	t.set_stylebox("panel", "PanelContainer", _box(BG, GOLD, 3, 24, 36))
	return t


static func _box(
		bg: Color, border: Color, width := 3, radius := 18, padding := 16) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(width)
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(padding)
	s.anti_aliasing = true
	return s


## Menülerde kullanılan büyük, dokunmaya uygun düğme.
static func make_button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = BUTTON_SIZE
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.focus_mode = Control.FOCUS_ALL
	return b


## Ana eylem düğmesi (OYNA gibi): kalın altın çerçeve.
static func make_primary_button(text: String) -> Button:
	var b := make_button(text)
	b.add_theme_stylebox_override("normal", _box(Color("221f1a"), GOLD, 4))
	b.add_theme_stylebox_override("hover", _box(Color("2c2820"), GOLD.lightened(0.2), 4))
	b.add_theme_color_override("font_color", GOLD.lightened(0.25))
	return b


static func make_label(text: String, size: int, color := TEXT, outline := 0) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if outline > 0:
		l.add_theme_constant_override("outline_size", outline)
	return l
