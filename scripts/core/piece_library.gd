class_name PieceLibrary
extends RefCounted
## Oyundaki tüm parça tiplerinin kayıt yeri.
##
## Renk paleti çini / seramik tonlarından seçildi; klasik oyunların renk
## düzenini kopyalamıyoruz.

## Özel blok türleri (kart geliştirmeleri). Kimlik biçimi: "<parça>+<tür>", ör. "T+gold".
const ENHANCEMENTS := {
	&"gold": {"name": "Altın", "color": Color("e8b931")},
	&"crystal": {"name": "Kristal", "color": Color("8fdcf0")},
	&"glass": {"name": "Cam", "color": Color("d8eef5")},
}
const STONE_COLOR := Color("5b5866")
const WALL_COLOR := Color("34323d")

static var _defs: Dictionary = {}


static func get_def(id: StringName) -> PieceDef:
	_ensure_built()
	if not _defs.has(id) and String(id).contains("+"):
		_make_variant(id)
	return _defs.get(id)


static func has_def(id: StringName) -> bool:
	return get_def(id) != null


## "T+gold" -> &"T"
static func base_of(id: StringName) -> StringName:
	return StringName(String(id).get_slice("+", 0))


## "T+gold" -> &"gold", "T" -> &""
static func enhancement_of(id: StringName) -> StringName:
	var s := String(id)
	return StringName(s.get_slice("+", 1)) if s.contains("+") else &""


static func make_id(base: StringName, enhancement: StringName) -> StringName:
	return base if enhancement == &"" else StringName("%s+%s" % [base, enhancement])


## Standart 7 parça.
static func standard_ids() -> Array[StringName]:
	var ids: Array[StringName] = [&"I", &"O", &"T", &"S", &"Z", &"J", &"L"]
	return ids


## Dükkânda satılabilen küçük/özel parçalar.
static func special_ids() -> Array[StringName]:
	var ids: Array[StringName] = [&"D1", &"D2", &"I3", &"L3", &"BOMB"]
	return ids


## Başlangıç destesi: 7 standart parçadan birer tane.
static func starter_deck() -> Array[StringName]:
	return standard_ids()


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
	# Dükkândan alınabilen küçük parçalar: zor yerleri doldurmak için.
	_add(&"D1", "Nokta", [Vector2i(0, 0)], 1, Color("b8b2a7"), PieceDef.KickType.NONE)
	_add(&"D2", "İkili", [Vector2i(0, 0), Vector2i(1, 0)], 2, Color("a3c4bc"), jlstz)
	_add(&"I3", "Üçlü Çubuk", [Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1)], 3,
			Color("d4a5a5"), jlstz)
	_add(&"L3", "Köşe", [Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1)], 2, Color("b5a8d6"), jlstz)
	_add(&"BOMB", "Bomba", [Vector2i(0, 0)], 1, Color("2b2b33"), PieceDef.KickType.NONE)
	_defs[&"BOMB"].tags.append(&"bomb")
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


static func _make_variant(id: StringName) -> void:
	var base := get_def(base_of(id))
	var enh := enhancement_of(id)
	if base == null or not ENHANCEMENTS.has(enh):
		return
	var info: Dictionary = ENHANCEMENTS[enh]
	var def := PieceDef.new()
	def.id = id
	def.display_name = "%s %s" % [info["name"], base.display_name]
	def.cells = base.cells.duplicate()
	def.box_size = base.box_size
	def.kick_type = base.kick_type
	def.color = info["color"] if enh != &"glass" else base.color.lightened(0.45)
	def.tags = base.tags.duplicate()
	def.tags.append(enh)
	_defs[id] = def
