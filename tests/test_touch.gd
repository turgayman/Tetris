extends SceneTree
## Dokunmatik kontrol testleri: sahte dokunma olaylarıyla oyunu sürer.
##   godot --headless --script res://tests/test_touch.gd

var game: Node2D
var _failures := 0
var _checks := 0


func _initialize() -> void:
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.set_process(false)  # Yer çekimi testleri bozmasın.

	test_tap_rotates()
	test_drag_moves()
	test_drag_down_soft_drops()
	test_flick_down_hard_drops()
	test_flick_up_holds()
	test_tap_restarts_after_game_over()
	print("\n%d kontrol, %d hata" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)


func check(cond: bool, msg: String) -> void:
	_checks += 1
	if not cond:
		_failures += 1
		printerr("HATA: " + msg)


func touch(pos: Vector2, pressed: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = 0
	e.position = pos
	e.pressed = pressed
	game._input(e)


func drag(from: Vector2, to: Vector2, steps: int, velocity: Vector2) -> void:
	var prev := from
	for i in range(1, steps + 1):
		var p := from.lerp(to, float(i) / steps)
		var e := InputEventScreenDrag.new()
		e.index = 0
		e.position = p
		e.relative = p - prev
		e.velocity = velocity
		game._input(e)
		prev = p


func fresh() -> void:
	game.new_game()


func test_tap_rotates() -> void:
	fresh()
	touch(Vector2(1000, 300), true)
	touch(Vector2(1000, 300), false)
	check(game.piece.rotation_state == 1, "sağ yarıya dokunma saat yönünde döndürmeli")
	touch(Vector2(200, 300), true)
	touch(Vector2(200, 300), false)
	check(game.piece.rotation_state == 0, "sol yarıya dokunma ters döndürmeli")


func test_drag_moves() -> void:
	fresh()
	var x0: int = game.piece.position.x
	var start := Vector2(640, 300)
	touch(start, true)
	drag(start, start + Vector2(3 * 34 + 5, 0), 6, Vector2(200, 0))
	touch(start + Vector2(3 * 34 + 5, 0), false)
	var moved: int = game.piece.position.x - x0
	check(moved == 3, "3 kare sağa kaymalı (gelen %d)" % moved)
	check(game.piece.rotation_state == 0, "kaydırma döndürmemeli")


func test_drag_down_soft_drops() -> void:
	fresh()
	var y0: int = game.piece.position.y
	var score0: int = game.scoring.score
	var start := Vector2(640, 200)
	touch(start, true)
	drag(start, start + Vector2(0, 2 * 34 + 5), 4, Vector2(0, 300))
	touch(start + Vector2(0, 2 * 34 + 5), false)
	check(game.piece.position.y == y0 + 2, "yavaş sürükleme 2 satır indirmeli")
	check(game.scoring.score == score0 + 2, "yumuşak düşürme puanı")
	check(game.board.is_empty(), "yavaş sürükleme parçayı bırakmamalı")


func test_flick_down_hard_drops() -> void:
	fresh()
	var start := Vector2(640, 200)
	touch(start, true)
	drag(start, start + Vector2(0, 120), 3, Vector2(0, 3000))
	touch(start + Vector2(0, 120), false)
	check(not game.board.is_empty(), "aşağı fırlatma parçayı bırakmalı")


func test_flick_up_holds() -> void:
	fresh()
	var id: StringName = game.piece.def.id
	var start := Vector2(640, 400)
	touch(start, true)
	drag(start, start + Vector2(0, -120), 3, Vector2(0, -3000))
	touch(start + Vector2(0, -120), false)
	check(game.hold_id == id, "yukarı fırlatma parçayı tutmalı")


func test_tap_restarts_after_game_over() -> void:
	fresh()
	game._game_over()
	touch(Vector2(640, 360), true)
	touch(Vector2(640, 360), false)
	check(game.state == game.State.PLAYING and game.piece != null, "dokunma yeniden başlatmalı")
