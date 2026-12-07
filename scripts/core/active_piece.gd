class_name ActivePiece
extends RefCounted
## Şu anda düşmekte olan parça: tip + dönüş durumu + tahtadaki konum.

var def: PieceDef
var rotation_state: int = 0
var position: Vector2i = Vector2i.ZERO


func _init(piece_def: PieceDef, spawn_position: Vector2i) -> void:
	def = piece_def
	position = spawn_position


## Parçanın kendi kutusundaki kareleri (konumsuz).
func local_cells() -> Array[Vector2i]:
	return def.get_cells(rotation_state)


## Tahtadaki gerçek kare koordinatları.
func world_cells() -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for c in local_cells():
		result.append(c + position)
	return result
