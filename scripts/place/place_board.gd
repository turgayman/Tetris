class_name PlaceBoard
extends RefCounted
## Yerleştirme modunun tahtası (8×8): parça sığar mı, yerleştir, dolan satır
## ve sütunları bul/sil, elde sığan parça kaldı mı. Sahneden bağımsız.

const SIZE := 8

## Hücreler: null ya da {"color": Color}
var cells: Array = []


func _init() -> void:
	reset()


func reset() -> void:
	cells.clear()
	for _i in range(SIZE * SIZE):
		cells.append(null)


func get_cell(x: int, y: int) -> Variant:
	if x < 0 or y < 0 or x >= SIZE or y >= SIZE:
		return null
	return cells[y * SIZE + x]


func set_cell(x: int, y: int, value: Variant) -> void:
	cells[y * SIZE + x] = value


func is_empty() -> bool:
	for c in cells:
		if c != null:
			return false
	return true


func filled_count() -> int:
	var n := 0
	for c in cells:
		if c != null:
			n += 1
	return n


func can_place(shape: Array[Vector2i], origin: Vector2i) -> bool:
	for c in shape:
		var p := origin + c
		if p.x < 0 or p.y < 0 or p.x >= SIZE or p.y >= SIZE:
			return false
		if cells[p.y * SIZE + p.x] != null:
			return false
	return true


func place(shape: Array[Vector2i], origin: Vector2i, color: Color) -> void:
	for c in shape:
		var p := origin + c
		cells[p.y * SIZE + p.x] = {"color": color}


## Parça `origin`'e konursa dolacak satır ve sütunlar: {"rows": [...], "cols": [...]}.
## Parça konmadan önce de (önizleme için) çağrılabilir.
func lines_after(shape: Array[Vector2i], origin: Vector2i) -> Dictionary:
	var extra := {}
	for c in shape:
		extra[origin + c] = true
	var rows: Array[int] = []
	var cols: Array[int] = []
	for i in range(SIZE):
		var row_full := true
		var col_full := true
		for j in range(SIZE):
			if cells[i * SIZE + j] == null and not extra.has(Vector2i(j, i)):
				row_full = false
			if cells[j * SIZE + i] == null and not extra.has(Vector2i(i, j)):
				col_full = false
		if row_full:
			rows.append(i)
		if col_full:
			cols.append(i)
	return {"rows": rows, "cols": cols}


## Dolu satır/sütunları siler; silinen hücreleri [{pos, color}] olarak döndürür.
func clear_lines(rows: Array[int], cols: Array[int]) -> Array[Dictionary]:
	var removed: Array[Dictionary] = []
	var seen := {}
	for r in rows:
		for x in range(SIZE):
			seen[Vector2i(x, r)] = true
	for c in cols:
		for y in range(SIZE):
			seen[Vector2i(c, y)] = true
	for p: Vector2i in seen:
		var cell: Variant = get_cell(p.x, p.y)
		if cell != null:
			removed.append({"pos": p, "color": cell["color"]})
			set_cell(p.x, p.y, null)
	return removed


## Parça tahtada herhangi bir yere sığıyor mu?
func fits_anywhere(shape: Array[Vector2i]) -> bool:
	for y in range(SIZE):
		for x in range(SIZE):
			if can_place(shape, Vector2i(x, y)):
				return true
	return false
