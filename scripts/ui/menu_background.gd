class_name MenuBackground
extends Control
## Menünün arkasında yavaşça düşen, soluk parçalar.

const PIECE_COUNT := 16

var _pieces: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_rng.randomize()
	# İlk karede ekran boş görünmesin diye parçaları ekrana dağıtarak başla.
	for _i in range(PIECE_COUNT):
		_pieces.append(_new_piece(_rng.randf_range(-0.1, 1.0)))


func _process(delta: float) -> void:
	var h := size.y
	for p in _pieces:
		p["y"] += p["speed"] * delta
		p["angle"] += p["spin"] * delta
		if p["y"] > h + 120.0:
			p.merge(_new_piece(-0.15), true)
	queue_redraw()


func _new_piece(y_ratio: float) -> Dictionary:
	var ids := PieceLibrary.starter_deck()
	var cell := _rng.randf_range(18.0, 40.0)
	return {
		"id": ids[_rng.randi_range(0, ids.size() - 1)],
		"x": _rng.randf_range(0.0, maxf(size.x, 720.0)),
		"y": y_ratio * maxf(size.y, 1280.0),
		"cell": cell,
		# Büyük parçalar daha hızlı: derinlik hissi.
		"speed": cell * _rng.randf_range(1.2, 2.2),
		"rot": _rng.randi_range(0, 3),
		"angle": _rng.randf_range(-0.3, 0.3),
		"spin": _rng.randf_range(-0.15, 0.15),
		"alpha": remap(cell, 18.0, 40.0, 0.35, 0.75),
	}


func _draw() -> void:
	draw_texture_rect(Art.WOOD_DARK, Rect2(Vector2.ZERO, size), true)
	# Kenarlara doğru koyulaşan hafif gölge (vinyet)
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.15))
	for p in _pieces:
		var def := PieceLibrary.get_def(p["id"])
		var pos := Vector2(p["x"], p["y"])
		draw_set_transform(pos, p["angle"])
		var color := Color(def.color, p["alpha"])
		BlockPainter.draw_piece(self, def, p["rot"], Vector2.ZERO, p["cell"], color)
	draw_set_transform(Vector2.ZERO)
