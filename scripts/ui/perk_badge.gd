class_name PerkBadge
extends Control
## Bir tılsımın yuvarlak rozeti (renkli halka + kısa simge).

var perk_id: StringName = &""


static func create(id: StringName, diameter := 64.0) -> PerkBadge:
	var b := PerkBadge.new()
	b.perk_id = id
	b.custom_minimum_size = Vector2(diameter, diameter)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b


func _draw() -> void:
	var info := PerkDB.get_perk(perk_id)
	var c := PerkDB.color_of(perk_id)
	var r := minf(size.x, size.y) * 0.5 - 3.0
	var center := size * 0.5
	draw_circle(center, r, c.darkened(0.55))
	draw_arc(center, r, 0, TAU, 40, c, 3.0, true)
	var font := ThemeDB.fallback_font
	var fs := int(r * 0.8)
	draw_string(font, Vector2(0, center.y + fs * 0.35), info.get("icon", "?"),
			HORIZONTAL_ALIGNMENT_CENTER, size.x, fs, Color.WHITE)
