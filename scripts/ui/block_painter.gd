class_name BlockPainter
extends RefCounted
## Oyundaki tek tip blok çizimi: parlak, kabartma desenli çini karolar.
## Oyun, menü arka planı, dükkân ve önizlemeler aynı görünümü kullanır.
## Gövde dokusu renkle çarpılır, üstüne renksiz parlama katmanı biner; özel
## bloklar (altın, kristal, cam, bomba, taş, duvar, kafes) kendi süsüyle çizilir.


static func draw_block(
		ci: CanvasItem, pos: Vector2, size: float, color: Color, tags: Array = []) -> void:
	var rect := Rect2(pos, Vector2(size, size))
	if tags.has(&"wall"):
		ci.draw_texture_rect(Art.TILE_WALL, rect, false)
		return
	if tags.has(&"stone"):
		ci.draw_texture_rect(Art.TILE_STONE, rect, false, Color(1, 1, 1, color.a))
		return
	if tags.has(&"bomb"):
		ci.draw_texture_rect(Art.TILE_BASE, rect, false, Color(0.32, 0.3, 0.38, color.a))
		ci.draw_texture_rect(Art.TILE_BOMB, rect.grow(-size * 0.04), false,
				Color(1, 1, 1, color.a))
		return
	if tags.has(&"glass"):
		color = Color(color.lightened(0.25), color.a * 0.6)
	ci.draw_texture_rect(Art.TILE_BASE, rect, false, color)
	var gloss := Color(1, 1, 1, color.a if not tags.has(&"glass") else 0.9)
	ci.draw_texture_rect(Art.TILE_GLOSS, rect, false, gloss)
	if tags.has(&"crystal"):
		ci.draw_texture_rect(Art.TILE_CRYSTAL, rect, false, Color(1, 1, 1, color.a))
	elif tags.has(&"gold"):
		ci.draw_texture_rect(Art.TILE_GOLD, rect, false, Color(1, 1, 1, color.a))
	elif tags.has(&"glass"):
		ci.draw_texture_rect(Art.TILE_GLASS, rect, false)


## Kafesli kuşun bir çeyreği (kafes 2×2 kare kaplar). `part`: 0 sol üst,
## 1 sağ üst, 2 sol alt, 3 sağ alt.
static func draw_cage_part(ci: CanvasItem, pos: Vector2, size: float, part: int,
		alpha := 1.0) -> void:
	var tex_size := Art.TILE_CAGE.get_size()
	var half := tex_size * 0.5
	var src := Rect2(Vector2(part % 2, part / 2) * half, half)
	ci.draw_texture_rect_region(Art.TILE_CAGE, Rect2(pos, Vector2(size, size)), src,
			Color(1, 1, 1, alpha))


## Hayalet parça: yarı saydam, sadece çerçevesi belirgin.
static func draw_ghost(ci: CanvasItem, pos: Vector2, size: float, color: Color) -> void:
	var rect := Rect2(pos, Vector2(size, size))
	ci.draw_texture_rect(Art.TILE_BASE, rect, false, Color(color, 0.22))
	ci.draw_rect(rect.grow(-2), Color(color.lightened(0.3), 0.7), false, 2.0)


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
