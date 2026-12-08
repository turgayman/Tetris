class_name TouchControls
extends Node2D
## Ekran düğmeleri. Her düğme bir `TouchScreenButton`'dır ve klavyedeki eylemin
## aynısını (move_left, hard_drop...) tetikler. Böylece basılı tutunca kayma
## (DAS) gibi tüm davranışlar klavyeyle birebir aynı çalışır ve çoklu dokunma
## (ör. sola basılıyken döndürmek) kendiliğinden desteklenir.
##
## Görünüm: ahşap/şeker düğme dokuları (Art) üstüne `_draw()` ile simgeler.

const COLOR_ICON := Color("fff4dc")
const COLOR_SHADOW := Color(0.16, 0.08, 0.03, 0.75)

var _buttons: Array[Dictionary] = []  # { "action", "icon", "caption", "rect", "node" }
var _styles: Dictionary = {}  # tür -> [normal, basılı]
var _font: Font
var _off_box := _make_off_box()
var _disabled: Dictionary = {}  # eylem -> true (ör. Kelepçe patronunda TUT ve ters döndür)


func _ready() -> void:
	_font = Art.FONT_BOLD
	_styles = {
		"wood": [Art.button_box(Art.UI_BTN), Art.button_box(Art.UI_BTN_PRESSED, true)],
		"orange": [Art.button_box(Art.UI_BTN_PRIMARY),
				Art.button_box(Art.UI_BTN_PRIMARY_PRESSED, true)],
		"teal": [Art.button_box(Art.UI_BTN_TEAL), Art.button_box(Art.UI_BTN_TEAL_PRESSED, true)],
	}


func _process(_delta: float) -> void:
	if visible:
		queue_redraw()


## Düğmeleri verilen alana yerleştirir. `pause_rect` boş değilse duraklat düğmesi de eklenir.
func build(area: Rect2, pause_rect: Rect2) -> void:
	for b in _buttons:
		b["node"].queue_free()
	_buttons.clear()

	var gap := 14.0
	var col_w := (area.size.x - gap * 3) / 4.0
	var row1_h := minf(area.size.y * 0.55, 220.0)
	var row2_h := minf(area.size.y - row1_h - gap, 170.0)
	var x0 := area.position.x
	# Düğmeler alanın altına yaslanır: başparmakların rahat eriştiği yer.
	var y2 := area.end.y - row2_h
	var y1 := y2 - gap - row1_h
	var col := func(i: int) -> float: return x0 + i * (col_w + gap)

	# Sol başparmak: hareket. Sağ başparmak: döndür / tut / bırak.
	_add(&"move_left", "left", "", Rect2(col.call(0), y1, col_w, row1_h))
	_add(&"move_right", "right", "", Rect2(col.call(1), y1, col_w, row1_h))
	_add(&"soft_drop", "down", "", Rect2(col.call(0), y2, col_w * 2 + gap, row2_h))
	_add(&"rotate_ccw", "ccw", "", Rect2(col.call(2), y1, col_w, row1_h))
	_add(&"rotate_cw", "cw", "", Rect2(col.call(3), y1, col_w, row1_h))
	_add(&"hold", "hold", "TUT", Rect2(col.call(2), y2, col_w, row2_h))
	_add(&"hard_drop", "drop", "BIRAK", Rect2(col.call(3), y2, col_w, row2_h))
	if pause_rect.has_area():
		_add(&"pause", "pause", "", pause_rect)


static func _make_off_box() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.04, 0.02, 0.62)
	sb.set_corner_radius_all(26)
	sb.anti_aliasing = true
	return sb


## Bir düğmeyi kapatır/açar: kapalı düğme soluk çizilir ve eylem göndermez.
func set_disabled(action: StringName, value: bool) -> void:
	if value:
		_disabled[action] = true
	else:
		_disabled.erase(action)
	for b in _buttons:
		if b["action"] == action:
			(b["node"] as TouchScreenButton).action = &"" if value else action
	queue_redraw()


## Nokta bir düğmenin üstündeyse o düğmenin eylemini, değilse boş döndürür.
func action_at(point: Vector2) -> StringName:
	if not visible:
		return &""
	for b in _buttons:
		if (b["rect"] as Rect2).has_point(point):
			return b["action"]
	return &""


func _add(action: StringName, icon: String, caption: String, rect: Rect2) -> void:
	var node := TouchScreenButton.new()
	var shape := RectangleShape2D.new()
	shape.size = rect.size
	node.shape = shape
	node.position = rect.get_center()
	node.action = action
	node.passby_press = true  # Parmağı kaydırarak ◀'den ▶'ye geçebilmek için.
	if _disabled.has(action):
		node.action = &""
	add_child(node)
	_buttons.append({"action": action, "icon": icon, "caption": caption, "rect": rect, "node": node})


func _draw() -> void:
	for b in _buttons:
		var rect: Rect2 = b["rect"]
		var pressed: bool = (b["node"] as TouchScreenButton).is_pressed()
		var kind := "wood"
		if b["action"] == &"hard_drop":
			kind = "orange"
		elif b["action"] == &"hold":
			kind = "teal"
		var styles: Array = _styles[kind]
		if _disabled.has(b["action"]):
			pressed = false
		draw_style_box(styles[1] if pressed else styles[0], rect)
		var caption: String = b["caption"]
		var icon_center := rect.get_center() + Vector2(0, -rect.size.y * 0.03)
		if pressed:
			icon_center.y += 4.0
		if caption != "":
			icon_center.y -= rect.size.y * 0.12
			var fs := int(clampf(rect.size.y * 0.17, 16, 26))
			var cpos := Vector2(rect.position.x, rect.end.y - rect.size.y * 0.17 + (4 if pressed
					else 0))
			draw_string_outline(_font, cpos, caption, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, fs,
					6, COLOR_SHADOW)
			draw_string(_font, cpos, caption, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, fs,
					COLOR_ICON)
		var s := minf(rect.size.x, rect.size.y) * 0.22
		_draw_icon(b["icon"], icon_center + Vector2(0, 3), s, COLOR_SHADOW)
		_draw_icon(b["icon"], icon_center, s, COLOR_ICON)
		if _disabled.has(b["action"]):
			# Kapalı düğme: koyu bir örtü ile soluklaştır.
			draw_style_box(_off_box, rect)


func _draw_icon(icon: String, c: Vector2, s: float, color: Color) -> void:
	match icon:
		"left":
			_tri(c, Vector2.LEFT, s, color)
		"right":
			_tri(c, Vector2.RIGHT, s, color)
		"down":
			_tri(c, Vector2.DOWN, s, color)
		"drop":
			_tri(c + Vector2(0, -s * 0.45), Vector2.DOWN, s * 0.7, color)
			_tri(c + Vector2(0, s * 0.35), Vector2.DOWN, s * 0.7, color)
			draw_line(c + Vector2(-s, s * 1.15), c + Vector2(s, s * 1.15), color, maxf(3.0, s * 0.18))
		"cw":
			_rotate_arrow(c, s, color, false)
		"ccw":
			_rotate_arrow(c, s, color, true)
		"hold":
			# Küçük bir kutu içinde parça: "kenara koy".
			var r := Rect2(c - Vector2(s, s * 0.8), Vector2(s * 2, s * 1.6))
			draw_rect(r, color, false, maxf(2.0, s * 0.12))
			var q := s * 0.38
			for p in [Vector2(-1, 0), Vector2(0, 0), Vector2(1, 0), Vector2(0, -1)]:
				var top_left: Vector2 = c + p * q - Vector2(q, q) * 0.45 + Vector2(0, q * 0.5)
				draw_rect(Rect2(top_left, Vector2(q, q) * 0.9), color)
		"pause":
			var w := s * 0.35
			draw_rect(Rect2(c + Vector2(-s * 0.6, -s * 0.8), Vector2(w, s * 1.6)), color)
			draw_rect(Rect2(c + Vector2(s * 0.6 - w, -s * 0.8), Vector2(w, s * 1.6)), color)


## Verilen yöne bakan dolu üçgen.
func _tri(c: Vector2, dir: Vector2, s: float, color: Color) -> void:
	var n := Vector2(-dir.y, dir.x)
	var pts := PackedVector2Array([c + dir * s, c - dir * s * 0.6 + n * s, c - dir * s * 0.6 - n * s])
	draw_colored_polygon(pts, color)


## Dairesel ok. `mirror` true ise saat yönünün tersi.
func _rotate_arrow(c: Vector2, s: float, color: Color, mirror: bool) -> void:
	var r := s * 0.85
	var start := deg_to_rad(150.0)
	var end := deg_to_rad(400.0)
	var pts := PackedVector2Array()
	var steps := 24
	for i in range(steps + 1):
		var t := lerpf(start, end, float(i) / steps)
		pts.append(c + Vector2(cos(t), sin(t)) * r)
	var tip_base := c + Vector2(cos(end), sin(end)) * r
	var tangent := Vector2(-sin(end), cos(end))
	var normal := Vector2(cos(end), sin(end))
	var h := s * 0.55
	var head := PackedVector2Array([
		tip_base + tangent * h,
		tip_base - tangent * h * 0.2 + normal * h * 0.75,
		tip_base - tangent * h * 0.2 - normal * h * 0.75,
	])
	if mirror:
		pts = _mirror_x(pts, c.x)
		head = _mirror_x(head, c.x)
	draw_polyline(pts, color, maxf(3.0, s * 0.2), true)
	draw_colored_polygon(head, color)


func _mirror_x(pts: PackedVector2Array, cx: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in pts:
		out.append(Vector2(2.0 * cx - p.x, p.y))
	return out
