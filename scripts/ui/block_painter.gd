class_name BlockPainter
extends RefCounted
## Oyundaki tek tip blok çizimi; oyun, menü arka planı ve önizlemeler aynı
## görünümü kullansın diye tek yerde.


## Çini hissi veren blok: koyu kenar, ana renk, üstte parlak şerit, ortada nokta.
static func draw_block(ci: CanvasItem, pos: Vector2, size: float, color: Color) -> void:
	var outer := Rect2(pos, Vector2(size, size)).grow(-1)
	ci.draw_rect(outer, color.darkened(0.35))
	var inner := outer.grow(-maxf(2.0, size * 0.1))
	ci.draw_rect(inner, color)
	var shine := Rect2(inner.position, Vector2(inner.size.x, inner.size.y * 0.22))
	ci.draw_rect(shine, color.lightened(0.3))
	ci.draw_circle(inner.get_center(), size * 0.08, color.darkened(0.2))


## Bir parçayı verilen merkeze ortalayarak çizer.
static func draw_piece(
		ci: CanvasItem, def: PieceDef, rotation_state: int, center: Vector2,
		cell_size: float, color: Color) -> void:
	var cells := def.get_cells(rotation_state)
	var min_c := Vector2i(99, 99)
	var max_c := Vector2i(-99, -99)
	for c in cells:
		min_c = min_c.min(c)
		max_c = max_c.max(c)
	var size := Vector2(max_c - min_c + Vector2i.ONE) * cell_size
	var origin := center - size * 0.5
	for c in cells:
		draw_block(ci, origin + Vector2(c - min_c) * cell_size, cell_size, color)
