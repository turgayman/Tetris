class_name BlockPainter
extends RefCounted
## Oyundaki tek tip blok çizimi; oyun, menü arka planı, dükkân ve önizlemeler
## aynı görünümü kullansın diye tek yerde. Özel bloklar (altın, kristal, cam,
## bomba, taş, duvar) etiketlerine göre ek süsle çizilir.


## Çini hissi veren blok: koyu kenar, ana renk, üstte parlak şerit, ortada nokta.
static func draw_block(
		ci: CanvasItem, pos: Vector2, size: float, color: Color, tags: Array = []) -> void:
	var outer := Rect2(pos, Vector2(size, size)).grow(-1)
	if tags.has(&"wall"):
		_draw_wall(ci, outer, color)
		return
	if tags.has(&"glass"):
		color = Color(color, color.a * 0.6)
	ci.draw_rect(outer, color.darkened(0.35))
	var inner := outer.grow(-maxf(2.0, size * 0.1))
	ci.draw_rect(inner, color)
	var c := inner.get_center()
	if tags.has(&"stone"):
		# Çatlaklar
		var d := color.darkened(0.45)
		ci.draw_line(inner.position + inner.size * Vector2(0.2, 0.3), c, d, 1.5)
		ci.draw_line(c, inner.position + inner.size * Vector2(0.75, 0.8), d, 1.5)
		ci.draw_line(c, inner.position + inner.size * Vector2(0.8, 0.25), d, 1.5)
		return
	if tags.has(&"bomb"):
		_draw_bomb(ci, inner, size)
		return
	var shine := Rect2(inner.position, Vector2(inner.size.x, inner.size.y * 0.22))
	ci.draw_rect(shine, color.lightened(0.3))
	if tags.has(&"crystal"):
		var r := size * 0.22
		var pts := PackedVector2Array([c + Vector2(0, -r), c + Vector2(r * 0.75, 0),
				c + Vector2(0, r), c + Vector2(-r * 0.75, 0)])
		ci.draw_colored_polygon(pts, Color(1, 1, 1, 0.85))
		ci.draw_polyline(pts + PackedVector2Array([pts[0]]), color.darkened(0.4), 1.2)
	elif tags.has(&"gold"):
		# Parıltı: küçük dört köşeli yıldız
		var s := size * 0.16
		var sc := inner.position + inner.size * Vector2(0.72, 0.38)
		ci.draw_line(sc - Vector2(s, 0), sc + Vector2(s, 0), Color(1, 1, 1, 0.9), 2.0)
		ci.draw_line(sc - Vector2(0, s), sc + Vector2(0, s), Color(1, 1, 1, 0.9), 2.0)
		ci.draw_circle(c + Vector2(-size * 0.1, size * 0.08), size * 0.09, color.darkened(0.25))
	elif tags.has(&"glass"):
		ci.draw_line(inner.position + Vector2(inner.size.x * 0.25, inner.size.y * 0.85),
				inner.position + Vector2(inner.size.x * 0.8, inner.size.y * 0.3),
				Color(1, 1, 1, 0.7), 2.0)
	else:
		ci.draw_circle(c, size * 0.08, color.darkened(0.2))


## Bir parçayı verilen merkeze ortalayarak çizer.
static func draw_piece(
		ci: CanvasItem, def: PieceDef, rotation_state: int, center: Vector2,
		cell_size: float, color: Color, tags: Array = []) -> void:
	var cells := def.get_cells(rotation_state)
	var min_c := Vector2i(99, 99)
	var max_c := Vector2i(-99, -99)
	for c in cells:
		min_c = min_c.min(c)
		max_c = max_c.max(c)
	var size := Vector2(max_c - min_c + Vector2i.ONE) * cell_size
	var origin := center - size * 0.5
	for c in cells:
		draw_block(ci, origin + Vector2(c - min_c) * cell_size, cell_size, color, tags)


static func _draw_bomb(ci: CanvasItem, inner: Rect2, size: float) -> void:
	var c := inner.get_center() + Vector2(0, size * 0.06)
	var r := size * 0.3
	ci.draw_circle(c, r, Color("15151a"))
	ci.draw_circle(c + Vector2(-r * 0.35, -r * 0.35), r * 0.25, Color(1, 1, 1, 0.35))
	var fuse_start := c + Vector2(r * 0.5, -r * 0.8)
	ci.draw_line(fuse_start, fuse_start + Vector2(size * 0.12, -size * 0.12),
			Color("c9a227"), maxf(1.5, size * 0.05))
	ci.draw_circle(fuse_start + Vector2(size * 0.14, -size * 0.14), size * 0.07, Color("ff9f40"))


static func _draw_wall(ci: CanvasItem, rect: Rect2, color: Color) -> void:
	ci.draw_rect(rect, color)
	var step := rect.size.x / 3.0
	var line := color.lightened(0.12)
	for i in range(1, 6):
		var a := rect.position + Vector2(step * i, 0)
		var b := rect.position + Vector2(0, step * i)
		# Çapraz tarama, dikdörtgene kırpılmış
		var start := Vector2(minf(a.x, rect.end.x), a.y + maxf(0.0, a.x - rect.end.x))
		var end := Vector2(b.x + maxf(0.0, b.y - rect.end.y), minf(b.y, rect.end.y))
		ci.draw_line(start, end, line, 1.0)
