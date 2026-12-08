extends SceneTree
## Yerleştirme modu testleri: tahta mantığı, şekiller, sürükle-bırak, puan,
## kombo serisi, oyun sonu.
##   godot --headless --script res://tests/test_place.gd

var _failures := 0
var _checks := 0


func _initialize() -> void:
	await process_frame
	_test_board()
	_test_shapes()
	await _test_scene()
	print("\n%d kontrol, %d hata" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)


func _shape(cells: Array) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for c in cells:
		out.append(c)
	return out


func _test_board() -> void:
	var b := PlaceBoard.new()
	check(b.is_empty() and b.filled_count() == 0, "boş tahta")
	var bar := _shape([Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0)])
	check(b.can_place(bar, Vector2i(4, 0)), "kenara dayalı sığar")
	check(not b.can_place(bar, Vector2i(5, 0)), "taşan sığmaz")
	check(not b.can_place(bar, Vector2i(-1, 0)), "soldan taşan sığmaz")
	b.place(bar, Vector2i(0, 7), Color.RED)
	check(not b.can_place(bar, Vector2i(2, 7)), "dolu kareye konmaz")
	var lines := b.lines_after(bar, Vector2i(4, 7))
	check(lines["rows"] == ([7] as Array[int]) and lines["cols"].is_empty(),
			"satırı tamamlayacak yer önizlenir")
	b.place(bar, Vector2i(4, 7), Color.BLUE)
	var full := b.lines_after(_shape([]), Vector2i.ZERO)
	check(full["rows"] == ([7] as Array[int]), "satır dolu")
	var removed := b.clear_lines(full["rows"], full["cols"])
	check(removed.size() == 8 and b.is_empty(), "satır silinir")

	# Satır + sütun aynı anda; kesişen kare bir kez sayılır.
	for i in range(7):
		b.set_cell(i, 3, {"color": Color.RED})
		if i != 3:
			b.set_cell(7, i, {"color": Color.RED})
	b.set_cell(7, 7, {"color": Color.RED})
	var dot := _shape([Vector2i(0, 0)])
	var both := b.lines_after(dot, Vector2i(7, 3))
	check(both["rows"] == ([3] as Array[int]) and both["cols"] == ([7] as Array[int]),
			"tek kare hem satır hem sütun tamamlar")
	b.place(dot, Vector2i(7, 3), Color.GREEN)
	removed = b.clear_lines(both["rows"], both["cols"])
	check(removed.size() == 15, "kesişim bir kez silinir (8+8-1)")

	b.reset()
	for y in range(8):
		for x in range(8):
			if (x + y) % 2 == 0:
				b.set_cell(x, y, {"color": Color.RED})
	check(b.fits_anywhere(dot), "tek kare boşluğa sığar")
	check(not b.fits_anywhere(_shape([Vector2i(0, 0), Vector2i(1, 0)])),
			"dama tahtasına ikili sığmaz")


func _test_shapes() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for i in range(PlaceShapes.SHAPES.size()):
		var cells := PlaceShapes.cells_of(i)
		var size := PlaceShapes.size_of(i)
		check(cells.size() >= 1 and size.x <= 5 and size.y <= 5, "şekil geçerli: %d" % i)
		var seen := {}
		for c in cells:
			check(not seen.has(c) and c.x >= 0 and c.y >= 0, "şekil kareleri benzersiz")
			seen[c] = true
	var counts := {}
	for _i in range(2000):
		var idx := PlaceShapes.random_index(rng)
		counts[idx] = counts.get(idx, 0) + 1
	check(counts.size() == PlaceShapes.SHAPES.size(), "tüm şekiller çıkabilir")
	var b := PlaceBoard.new()
	var hand := PlaceShapes.deal(rng, b)
	check(hand.size() == 3, "elde 3 parça")
	check(PlaceShapes.clear_points(1) == 100 and PlaceShapes.clear_points(2) == 300,
			"çizgi puanları")
	check(PlaceShapes.clear_points(4) > PlaceShapes.clear_points(3) * 1.5, "çoklu silme katlanır")
	# Neredeyse dolu tahtada bile, sığan biri varsa el sığanla gelir.
	b.reset()
	for y in range(8):
		for x in range(8):
			if not (x == 0 and y == 0):
				b.set_cell(x, y, {"color": Color.RED})
	var fits := 0
	for _i in range(20):
		for h in PlaceShapes.deal(rng, b):
			if b.fits_anywhere(PlaceShapes.cells_of(h["shape"])):
				fits += 1
				break
	check(fits == 20, "tek boşluk kalsa bile sığan parça verilir")


func _test_scene() -> void:
	var save: Node = root.get_node("SaveData")
	var game: Node2D = load("res://scenes/place.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	await process_frame
	check(game.hand.size() == 3 and game.score == 0, "oyun 3 parçayla başlar")
	check(game._slots.size() == 3, "tepside 3 yuva")

	# Elle parça: yatay 4'lü çubuğu satırı tamamlayacak yere sürükle.
	game.board.reset()
	for x in range(4, 8):
		game.board.set_cell(x, 7, {"color": Color.RED})
	game.hand[0] = {"shape": 5, "color": Color("3d9ebd"), "used": false}
	game.hand[1] = {"shape": 0, "color": Color("e07a5f"), "used": false}
	game.hand[2] = {"shape": 0, "color": Color("81b29a"), "used": false}
	var target := Vector2i(0, 7)
	var size := PlaceShapes.size_of(5)
	# Parmağın nereye bırakılması gerektiğini tersinden hesapla.
	var top_left: Vector2 = game._board_pos + Vector2(target) * game._cell
	var finger: Vector2 = top_left + Vector2(size.x * game._cell * 0.5,
			size.y * game._cell + game.LIFT)
	check(game.drop_origin(0, finger) == target, "parmak konumundan hedef kare")
	var slot_center: Vector2 = game._slots[0].get_center()
	_mouse(game, slot_center, true)
	check(game._drag_slot == 0, "dokununca parça alınır")
	_motion(game, finger)
	await process_frame
	check(not game._preview().is_empty(), "geçerli yerde önizleme")
	check(game._preview()["lines_cells"].size() == 8, "dolacak satır vurgulanır")
	_mouse(game, finger, false)
	check(game.hand[0]["used"], "parça yerleşir")
	check(game.board.is_empty(), "satır silinir ve tahta temizlenir")
	check(game.score == 4 + 100 + game.PERFECT_BONUS, "puan: 4 kare + 100 + tahta temiz")
	check(game.streak == 1, "kombo serisi başlar")
	await create_timer(0.3).timeout
	check(game._fx.active_count() > 0, "kırılma efektleri")

	# Geçersiz bırakma: parça tepsiye döner.
	_mouse(game, game._slots[1].get_center(), true)
	_mouse(game, Vector2(5, 5), false)
	check(not game.hand[1]["used"] and game._drag_slot == -1, "geçersiz yerde parça geri döner")

	# Kombo serisi 3 boş hamlede biter.
	game.hand[1]["used"] = false
	game.place_piece(1, Vector2i(0, 0))
	check(game.streak == 1 and game.moves_since_clear == 1, "silmeyen hamle sayılır")
	game.place_piece(2, Vector2i(2, 0))
	check(game.hand.size() == 3 and not game.hand[0]["used"], "üç parça bitince yeni el")
	var next_free := Vector2i(4, 0)
	game.hand[0] = {"shape": 0, "color": Color.RED, "used": false}
	game.place_piece(0, next_free)
	check(game.streak == 0, "3 hamle silmeyince seri biter")

	# Oyun sonu: hiçbir parça sığmaz.
	game.board.reset()
	for y in range(8):
		for x in range(8):
			if (x + y) % 2 == 0:
				game.board.set_cell(x, y, {"color": Color.RED})
	for i in range(3):
		game.hand[i] = {"shape": 1, "color": Color.RED, "used": false}
	var best_before: int = save.place_best
	game.score = best_before + 10
	game._check_game_over()
	check(game.state == game.State.GAME_OVER, "sığan parça yoksa oyun biter")
	check(game._overlay.title_text() == "HAMLE KALMADI", "oyun sonu paneli")
	check(save.place_best == best_before + 10, "rekor kaydedilir")
	save.place_best = best_before
	save.save_data()
	await create_timer(game._overlay.INPUT_GUARD + 0.1).timeout
	game._overlay.button("TEKRAR OYNA").pressed.emit()
	check(game.state == game.State.PLAYING and game.score == 0, "yeniden başlar")

	game.pause()
	check(game.state == game.State.PAUSED and game._overlay.is_open(), "duraklatılır")
	game._overlay.button("DEVAM").pressed.emit()
	check(game.state == game.State.PLAYING, "devam eder")


func _mouse(game: Node, pos: Vector2, pressed: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = pressed
	e.position = pos
	game._input(e)


func _motion(game: Node, pos: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = pos
	game._input(e)


func check(cond: bool, msg: String) -> void:
	_checks += 1
	if not cond:
		_failures += 1
		printerr("HATA: " + msg)
