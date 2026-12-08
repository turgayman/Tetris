class_name UiTheme
extends RefCounted
## Menü ve panellerin ortak görünümü (Theme): ahşap paneller, şeker gibi parlak
## düğmeler, Baloo 2 yazı tipi. Dokular `Art`'tan gelir.

const BG := Color("2b1a10")
const PANEL := Color("3a2617")
const PANEL_DARK := Color("24160d")
const CARD := Color("4a3020")
const CARD_BORDER := Color("7a5634")
const GOLD := Color("f2c14e")
const GOLD_DARK := Color("8a6a1f")
const TEXT := Color("fff4dc")
const TEXT_DIM := Color("d9bf98")
const OUTLINE := Color("2a160b")
const GREEN := Color("8fd694")
const RED := Color("ff7b6b")
const BUTTON_SIZE := Vector2(460, 96)

static var _theme: Theme


static func get_theme() -> Theme:
	if _theme != null:
		return _theme
	var t := Theme.new()
	t.default_font = Art.FONT
	t.default_font_size = 26

	t.set_stylebox("normal", "Button", Art.button_box(Art.UI_BTN))
	t.set_stylebox("hover", "Button", Art.button_box(Art.UI_BTN))
	t.set_stylebox("pressed", "Button", Art.button_box(Art.UI_BTN_PRESSED, true))
	t.set_stylebox("hover_pressed", "Button", Art.button_box(Art.UI_BTN_PRESSED, true))
	t.set_stylebox("disabled", "Button", Art.button_box(Art.UI_BTN_DISABLED))
	var focus := _box(Color(0, 0, 0, 0), Color("fff0b0"), 4, 26)
	focus.draw_center = false
	t.set_stylebox("focus", "Button", focus)
	t.set_font("font", "Button", Art.FONT_BOLD)
	for key in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color",
			"font_hover_pressed_color"]:
		t.set_color(key, "Button", TEXT)
	t.set_color("font_disabled_color", "Button", Color("c8bcae"))
	t.set_color("font_outline_color", "Button", OUTLINE)
	t.set_constant("outline_size", "Button", 8)
	t.set_font_size("font_size", "Button", 32)

	t.set_color("font_color", "Label", TEXT)
	t.set_color("font_outline_color", "Label", OUTLINE)
	t.set_color("font_shadow_color", "Label", Color(0, 0, 0, 0.35))
	t.set_constant("shadow_offset_y", "Label", 2)
	t.set_font_size("font_size", "Label", 24)

	var panel := Art.box(Art.UI_PANEL, 40.0, 36.0)
	t.set_stylebox("panel", "PanelContainer", panel)
	t.set_stylebox("panel", "Panel", panel)

	var grabber := _box(Color("c8894c"), Color("5e3a1f"), 2, 8)
	t.set_stylebox("grabber", "VScrollBar", grabber)
	t.set_stylebox("grabber_highlight", "VScrollBar", grabber)
	t.set_stylebox("grabber_pressed", "VScrollBar", grabber)
	t.set_stylebox("scroll", "VScrollBar", _box(Color(0, 0, 0, 0.25), Color(0, 0, 0, 0), 0, 8))
	return t


## Düz renkli kutu (kartlar, ilerleme çubukları).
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


## Koyu ahşap içine gömülü kart (dükkân satırları, harita bölümleri).
static func card_box(highlight := false, danger := false) -> StyleBoxFlat:
	var border := CARD_BORDER
	if highlight:
		border = GOLD
	if danger:
		border = RED.darkened(0.15) if highlight else Color("8a3a32")
	var s := _box(Color(0.12, 0.07, 0.04, 0.78), border, 4 if highlight else 3, 22, 18)
	s.shadow_color = Color(0, 0, 0, 0.35)
	s.shadow_size = 6
	s.shadow_offset = Vector2(0, 4)
	return s


## Oyun içi açılır panel (bölüm sonu, duraklatma): koyu ahşap, altın çerçeve.
static func dialog_box() -> StyleBoxFlat:
	var s := _box(Color("2a190e"), GOLD.darkened(0.1), 5, 30, 36)
	s.shadow_color = Color(0, 0, 0, 0.55)
	s.shadow_size = 24
	s.shadow_offset = Vector2(0, 10)
	return s


## Menülerde kullanılan büyük, dokunmaya uygun düğme (açık ahşap).
static func make_button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = BUTTON_SIZE
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.focus_mode = Control.FOCUS_ALL
	return b


## Ana eylem düğmesi (turuncu, parlak).
static func make_primary_button(text: String) -> Button:
	var b := make_button(text)
	b.add_theme_stylebox_override("normal", Art.button_box(Art.UI_BTN_PRIMARY))
	b.add_theme_stylebox_override("hover", Art.button_box(Art.UI_BTN_PRIMARY))
	b.add_theme_stylebox_override("pressed", Art.button_box(Art.UI_BTN_PRIMARY_PRESSED, true))
	b.add_theme_stylebox_override("hover_pressed",
			Art.button_box(Art.UI_BTN_PRIMARY_PRESSED, true))
	return b


## İkincil vurgulu düğme (turkuaz).
static func make_teal_button(text: String) -> Button:
	var b := make_button(text)
	b.add_theme_stylebox_override("normal", Art.button_box(Art.UI_BTN_TEAL))
	b.add_theme_stylebox_override("hover", Art.button_box(Art.UI_BTN_TEAL))
	b.add_theme_stylebox_override("pressed", Art.button_box(Art.UI_BTN_TEAL_PRESSED, true))
	b.add_theme_stylebox_override("hover_pressed", Art.button_box(Art.UI_BTN_TEAL_PRESSED, true))
	return b


static func make_label(text: String, size: int, color := TEXT, outline := 0) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if size >= 34:
		l.add_theme_font_override("font", Art.FONT_BOLD)
	if outline > 0:
		l.add_theme_constant_override("outline_size", outline)
	return l
