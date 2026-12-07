class_name PieceLibrary
extends RefCounted
## Oyundaki tüm parça tiplerinin kayıt yeri.
##
## Renk paleti çini / seramik tonlarından seçildi; klasik oyunların renk
## düzenini kopyalamıyoruz.

static var _defs: Dictionary = {}


static func get_def(id: StringName) -> PieceDef:
	_ensure_built()
	return _defs.get(id)


static func has_def(id: StringName) -> bool:
	_ensure_built()
	return _defs.has(id)


## Başlangıç destesi: 7 standart parçadan birer tane.
static func starter_deck() -> Array[StringName]:
	var ids: Array[StringName] = [&"I", &"O", &"T", &"S", &"Z", &"J", &"L"]
	return ids


static func _ensure_built() -> void:
	if not _defs.is_empty():
		return
	var jlstz := PieceDef.KickType.JLSTZ
	_add(&"I", "Çubuk", [Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1), Vector2i(3, 1)], 4,
			Color("e07a5f"), PieceDef.KickType.I)
	_add(&"O", "Kare", [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)], 2,
			Color("f2cc8f"), PieceDef.KickType.NONE)
	_add(&"T", "Tepe", [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1)], 3,
			Color("3d9ebd"), jlstz)
	_add(&"S", "Yılan", [Vector2i(1, 0), Vector2i(2, 0), Vector2i(0, 1), Vector2i(1, 1)], 3,
			Color("81b29a"), jlstz)
	_add(&"Z", "Şimşek", [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(2, 1)], 3,
			Color("c94c6d"), jlstz)
	_add(&"J", "Kanca", [Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1)], 3,
			Color("5a6fbf"), jlstz)
	_add(&"L", "Bayrak", [Vector2i(2, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1)], 3,
			Color("e9a03b"), jlstz)


static func _add(
		id: StringName, display_name: String, cells: Array, box_size: int,
		color: Color, kick_type: PieceDef.KickType) -> void:
	var def := PieceDef.new()
	def.id = id
	def.display_name = display_name
	for c in cells:
		def.cells.append(c)
	def.box_size = box_size
	def.color = color
	def.kick_type = kick_type
	_defs[id] = def
