class_name Board
extends RefCounted
## Oyun tahtası: kilitlenmiş blokları tutar, çarpışma ve satır silmeyi yönetir.
##
## Satır 0 en üstte. İlk `HIDDEN_ROWS` satır görünmez doğma alanıdır.
## Her hücre ya `null` (boş) ya da bir Dictionary'dir:
##   { "color": Color, "piece": StringName, "tags": Array[StringName] }
## Böylece ileride hücre bazında özel bloklar (altın, cam...) taşıyabiliriz.

const WIDTH := 10
const VISIBLE_HEIGHT := 20
const HIDDEN_ROWS := 2
const HEIGHT := VISIBLE_HEIGHT + HIDDEN_ROWS

var _rows: Array = []


func _init() -> void:
	reset()


func reset() -> void:
	_rows.clear()
	for _y in range(HEIGHT):
		_rows.append(_empty_row())


func get_cell(x: int, y: int) -> Variant:
	if x < 0 or x >= WIDTH or y < 0 or y >= HEIGHT:
		return null
	return _rows[y][x]


func set_cell(x: int, y: int, data: Variant) -> void:
	if x < 0 or x >= WIDTH or y < 0 or y >= HEIGHT:
		return
	_rows[y][x] = data


## Kare tahtanın dışında değil ve dolu değilse true. Tahtanın üstü (y < 0) serbesttir.
func is_free(p: Vector2i) -> bool:
	if p.x < 0 or p.x >= WIDTH or p.y >= HEIGHT:
		return false
	if p.y < 0:
		return true
	return _rows[p.y][p.x] == null


func can_place(cells: Array[Vector2i], offset: Vector2i) -> bool:
	for c in cells:
		if not is_free(c + offset):
			return false
	return true


func place(cells: Array[Vector2i], offset: Vector2i, data: Dictionary) -> void:
	for c in cells:
		var p := c + offset
		if p.y >= 0:
			# Her hücre kendi kopyasını alır, sonradan tek tek değiştirilebilsin.
			set_cell(p.x, p.y, data.duplicate(true))


func is_row_full(y: int) -> bool:
	for cell in _rows[y]:
		if cell == null:
			return false
	return true


func full_rows() -> Array[int]:
	var result: Array[int] = []
	for y in range(HEIGHT):
		if is_row_full(y):
			result.append(y)
	return result


## Verilen satırları siler, üstteki her şeyi aşağı kaydırır.
func remove_rows(rows: Array[int]) -> void:
	var sorted_rows: Array[int] = rows.duplicate()
	sorted_rows.sort()
	# Büyükten küçüğe silersek indeksler kaymaz.
	for i in range(sorted_rows.size() - 1, -1, -1):
		_rows.remove_at(sorted_rows[i])
	for _i in range(sorted_rows.size()):
		_rows.push_front(_empty_row())


## En alta yeni bir satır ekler, her şeyi bir yukarı iter. En üst satır doluysa
## (taşma) true döner. `row` WIDTH uzunluğunda hücre dizisi olmalı.
func push_bottom_row(row: Array) -> bool:
	var overflow := false
	for cell in _rows[0]:
		if cell != null:
			overflow = true
			break
	_rows.remove_at(0)
	_rows.append(row.duplicate(true))
	return overflow


## Etiketi verilen türde olmayan dolu hücre sayısı (duvarları saymamak için).
func count_cells_except(tag: StringName) -> int:
	var n := 0
	for row in _rows:
		for cell in row:
			if cell != null and not (cell.get("tags", []) as Array).has(tag):
				n += 1
	return n


func is_empty() -> bool:
	for row in _rows:
		for cell in row:
			if cell != null:
				return false
	return true


func _empty_row() -> Array:
	var row := []
	row.resize(WIDTH)
	return row
