extends SceneTree
## Dokunmatik kontrol testleri: sahte dokunma olaylarıyla oyunu sürer.
##   godot --headless --script res://tests/test_touch.gd

var game: Node2D
var board_center := Vector2.ZERO
var _failures := 0
var _checks := 0


func _initialize() -> void:
	game = load("res://scenes/game.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.set_process(false)  # Yer çekimi testleri bozmasın.
	game._touch_ui = true
	game._layout()
	board_center = game._board_rect.get_center()

	test_tap_rotates()
	test_drag_moves()
	test_drag_down_soft_drops()
	test_flick_down_hard_drops()
	test_flick_up_holds()
	await test_game_over_panel()
	test_pause_panel()
	await test_buttons_trigger_actions()
	await test_button_press_does_not_rotate()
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
	var right := board_center + Vector2(80, -200)
	var left := board_center + Vector2(-80, -200)
	touch(right, true)
	touch(right, false)
	check(game.piece.rotation_state == 1, "sağ yarıya dokunma saat yönünde döndürmeli")
	touch(left, true)
	touch(left, false)
	check(game.piece.rotation_state == 0, "sol yarıya dokunma ters döndürmeli")


func test_drag_moves() -> void:
	fresh()
	var x0: int = game.piece.position.x
	var start := board_center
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
	var start := board_center + Vector2(0, -200)
	touch(start, true)
	drag(start, start + Vector2(0, 2 * 34 + 5), 4, Vector2(0, 300))
	touch(start + Vector2(0, 2 * 34 + 5), false)
	check(game.piece.position.y == y0 + 2, "yavaş sürükleme 2 satır indirmeli")
	check(game.scoring.score == score0 + 2, "yumuşak düşürme puanı")
	check(game.board.is_empty(), "yavaş sürükleme parçayı bırakmamalı")


func test_flick_down_hard_drops() -> void:
	fresh()
	var start := board_center + Vector2(0, -200)
	touch(start, true)
	drag(start, start + Vector2(0, 120), 3, Vector2(0, 3000))
	touch(start + Vector2(0, 120), false)
	check(not game.board.is_empty(), "aşağı fırlatma parçayı bırakmalı")


func test_flick_up_holds() -> void:
	fresh()
	var id: StringName = game.piece.def.id
	var start := board_center
	touch(start, true)
	drag(start, start + Vector2(0, -120), 3, Vector2(0, -3000))
	touch(start + Vector2(0, -120), false)
	check(game.hold_id == id, "yukarı fırlatma parçayı tutmalı")


func test_game_over_panel() -> void:
	fresh()
	game._game_over()
	var overlay: CanvasLayer = game._overlay
	check(overlay.is_open(), "oyun bitince panel açılmalı")
	check(not game._controls.visible, "panel açıkken ekran düğmeleri gizlenmeli")
	check(not overlay.is_ready_for_input(), "panel ilk anda kilitli olmalı (yanlış basış koruması)")
	touch(board_center, true)
	touch(board_center, false)
	check(game.state == game.State.GAME_OVER, "tahtaya dokunmak yeniden başlatmamalı")
	await create_timer(game._overlay.INPUT_GUARD + 0.1).timeout
	check(overlay.is_ready_for_input(), "kilit süresi sonra kalkmalı")
	overlay.button("TEKRAR OYNA").pressed.emit()
	check(game.state == game.State.PLAYING and game.piece != null, "TEKRAR OYNA yeniden başlatmalı")
	check(not overlay.is_open() and game._controls.visible, "yeni oyunda panel kapanmalı")


func test_pause_panel() -> void:
	fresh()
	game._pause()
	check(game.state == game.State.PAUSED and game._overlay.is_open(), "duraklat paneli açılmalı")
	touch(board_center, true)
	touch(board_center, false)
	check(game.state == game.State.PAUSED, "duraklatılmışken tahtaya dokunmak devam ettirmemeli")
	game._overlay.button("DEVAM").pressed.emit()
	check(game.state == game.State.PLAYING and not game._overlay.is_open(), "DEVAM oyunu sürdürmeli")


## Olayı gerçek bir dokunma gibi tüm düğümlere (TouchScreenButton dahil) gönderir.
func push_touch(pos: Vector2, pressed: bool, index := 0) -> void:
	var e := InputEventScreenTouch.new()
	e.index = index
	# push_input pencere koordinatı bekler; ölçekleme (stretch) dönüşümünü uygula.
	e.position = root.get_final_transform() * pos
	e.pressed = pressed
	root.push_input(e)


func button_center(action: StringName) -> Vector2:
	for b in game._controls._buttons:
		if b["action"] == action:
			return (b["rect"] as Rect2).get_center()
	return Vector2(-1, -1)


func test_buttons_trigger_actions() -> void:
	fresh()
	for action: StringName in [&"move_left", &"move_right", &"soft_drop", &"rotate_cw",
			&"rotate_ccw", &"hold", &"hard_drop", &"pause"]:
		var c := button_center(action)
		check(c.x >= 0, "%s düğmesi olmalı" % action)
		check(game._controls.action_at(c) == action, "%s düğmesi doğru yerde" % action)
		push_touch(c, true)
		await process_frame
		check(Input.is_action_pressed(action), "%s düğmesi eylemi basmalı" % action)
		push_touch(c, false)
		await process_frame
		check(not Input.is_action_pressed(action), "%s bırakınca eylem kalkmalı" % action)
	# Çoklu dokunma: sola basılıyken döndürme düğmesi de çalışmalı.
	push_touch(button_center(&"move_left"), true, 0)
	push_touch(button_center(&"rotate_cw"), true, 1)
	await process_frame
	check(Input.is_action_pressed(&"move_left") and Input.is_action_pressed(&"rotate_cw"),
			"iki düğme aynı anda basılabilmeli")
	push_touch(button_center(&"move_left"), false, 0)
	push_touch(button_center(&"rotate_cw"), false, 1)
	await process_frame


func test_button_press_does_not_rotate() -> void:
	fresh()
	var x0: int = game.piece.position.x
	var c := button_center(&"hard_drop")
	push_touch(c, true)
	push_touch(c, false)
	await process_frame
	check(game.piece.rotation_state == 0, "düğmeye basmak dokunma-döndürme yapmamalı")
	check(game.piece.position.x == x0, "düğmeye basmak kaydırma yapmamalı")
