class_name PieceDef
extends Resource
## Bir parça tipinin tanımı.
##
## Roguelike katmanında özel parçalar (bomba, cam, altın...) da bu sınıftan
## türetilecek ya da bu sınıfın `tags` alanıyla işaretlenecek.

enum KickType { NONE, JLSTZ, I }

@export var id: StringName
@export var display_name: String = ""
## Başlangıç (0) dönüş durumundaki kareler, `box_size` x `box_size` kutu içinde.
@export var cells: Array[Vector2i] = []
@export var box_size: int = 3
@export var color: Color = Color.WHITE
@export var kick_type: KickType = KickType.JLSTZ
## İleride perk'lerin okuyacağı etiketler (ör. &"gold", &"glass", &"bomb").
@export var tags: Array[StringName] = []

var _rotation_cache: Array = []


## Verilen dönüş durumundaki (0..3) kareleri döndürür. Saat yönünde döndürme:
## (x, y) -> (n - 1 - y, x)  — y ekseni aşağı doğru.
func get_cells(rotation_state: int) -> Array[Vector2i]:
	if _rotation_cache.is_empty():
		_build_cache()
	return _rotation_cache[posmod(rotation_state, 4)]


func _build_cache() -> void:
	var current: Array[Vector2i] = cells.duplicate()
	for _i in range(4):
		_rotation_cache.append(current)
		var rotated: Array[Vector2i] = []
		for c in current:
			rotated.append(Vector2i(box_size - 1 - c.y, c.x))
		current = rotated
