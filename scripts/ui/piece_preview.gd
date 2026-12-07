class_name PiecePreview
extends Control
## Bir parça kartının küçük resmi (dükkân ve deste ekranında).

var piece_id: StringName = &""
var dim := false


static func create(id: StringName, box := Vector2(96, 72)) -> PiecePreview:
	var p := PiecePreview.new()
	p.piece_id = id
	p.custom_minimum_size = box
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


func _draw() -> void:
	var def := PieceLibrary.get_def(piece_id)
	if def == null:
		return
	var cells := def.get_cells(0)
	var w := 1
	var h := 1
	for c in cells:
		w = maxi(w, c.x + 1)
		h = maxi(h, c.y + 1)
	var cell := floorf(minf(size.x / maxf(w, 2.0), size.y / maxf(h, 2.0)) * 0.85)
	var color := def.color.darkened(0.5) if dim else def.color
	BlockPainter.draw_piece(self, def, 0, size * 0.5, cell, color, def.tags)
