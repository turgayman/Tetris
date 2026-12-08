extends SceneTree
## Oyunu belirli bir sahneye kurup ekran görüntüsü alır.
## Kullanım (ekranlı bir ortamda, ya da Linux'ta xvfb-run ile):
##   godot --script res://tools/screenshot.gd -- <çıktı.png> <sahne> [--touch]
## Sahneler: gameplay, clear, pause, gameover (klasik oyun); menu, howto, settings (menü);
##   map, shop (macera ekranları); run, runclear, boss, roundwon (macera bölümü)


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "user://shot.png"
	var scenario: String = args[1] if args.size() > 1 else "gameplay"
	await process_frame  # Autoload'lar (Run kaydı yükler) önce hazır olsun.

	if scenario in ["menu", "howto", "settings"]:
		# Testlerden kalan istatistikler görünmesin (kaydedilmez).
		var save: Node = root.get_node("SaveData")
		save.best_floor = 0
		save.runs_won = 0
		save.best_score = 0
		root.get_node("Run").active = false
		var menu: Control = load("res://scenes/menu.tscn").instantiate()
		root.add_child(menu)
		await process_frame
		menu.show_page("main" if scenario == "menu" else scenario)
		# Arka plandaki parçalar biraz düşsün.
		for _i in range(30):
			await process_frame
		_save(out)
		return

	if scenario in ["place", "placeclear"]:
		await _shot_place(out, scenario)
		return

	var run: Node = root.get_node("Run")
	if scenario in ["map", "shop"]:
		_setup_run_state(run)
		var screen: Control = load("res://scenes/%s.tscn" % scenario).instantiate()
		root.add_child(screen)
		for _i in range(30):
			await process_frame
		_save(out)
		return

	var run_scenario: bool = scenario in ["run", "runclear", "boss", "roundwon", "rescue"]
	if run_scenario:
		_setup_run_state(run)
		if scenario == "boss":
			run.round_idx = 2
			run.bosses[run.floor_num - 1] = &"tas_duvar"
		if scenario == "rescue":
			run.floor_num = 3
		else:
			run.round_idx = 0 if scenario != "boss" else 2
	else:
		run.start_classic()
	var game: Node2D = load("res://scenes/game.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.set_process(false)
	if "--touch" in args or OS.get_environment("SHOT_TOUCH") == "1":
		game._touch_ui = true
	game._layout()
	if scenario == "rescue":
		_setup_rescue(game)
	elif run_scenario:
		_setup_run(game, scenario)
	else:
		_setup(game, scenario)
	if scenario in ["clear", "runclear", "rescue"]:
		await create_timer(0.32).timeout  # Parçacıklar ve afiş açılsın.
	if scenario in ["pause", "gameover", "roundwon"]:
		# Panel düğmelerinin kilidi açılsın.
		await create_timer(game._overlay.INPUT_GUARD + 0.1).timeout
	for _i in range(5):
		game._view.queue_redraw()
		await process_frame
	_save(out)


func _save(out: String) -> void:
	var img := root.get_texture().get_image()
	var err := img.save_png(out)
	print("Kaydedildi: %s (%s)" % [out, error_string(err)])
	quit()


func _setup(game: Node2D, scenario: String) -> void:
	var board: Board = game.board
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var ids := PieceLibrary.starter_deck()
	board.reset()
	# Rastgele ama inandırıcı bir yığın: her satırda 1-2 boşluk, üstü engebeli.
	var heights := [6, 7, 7, 5, 4, 6, 8, 7, 3, 5]
	for x in range(Board.WIDTH):
		for h in range(heights[x]):
			var y := Board.HEIGHT - 1 - h
			var id: StringName = ids[rng.randi_range(0, ids.size() - 1)]
			board.set_cell(x, y, {"color": PieceLibrary.get_def(id).color, "piece": id, "tags": []})
	# 'I' için açık bir kuyu bırak.
	for h in range(4):
		board.set_cell(8, Board.HEIGHT - 1 - h, null)
	for y in range(Board.HEIGHT - 4, Board.HEIGHT):
		for x in range(Board.WIDTH):
			if x != 8 and board.get_cell(x, y) == null:
				board.set_cell(x, y, {"color": PieceLibrary.get_def(&"J").color, "piece": &"J", "tags": []})

	var scoring: Scoring = game.scoring
	scoring.score = 12450
	scoring.level = 4
	scoring.lines = 37
	scoring.combo = 2
	game.bag.setup(ids, 42)
	game.hold_id = &"S"

	match scenario:
		"gameplay":
			game.piece = ActivePiece.new(PieceLibrary.get_def(&"T"), Vector2i(3, 7))
			game.piece.rotation_state = 2
		"clear":
			var rows: Array[int] = [18, 19, 20, 21]
			for y in rows:
				for x in range(Board.WIDTH):
					if board.get_cell(x, y) == null:
						board.set_cell(x, y, {"color": PieceLibrary.get_def(&"I").color, "piece": &"I", "tags": []})
			game.piece = null
			game.state = game.State.CLEARING
			game._clearing_rows = rows
			game._clear_timer = 0.18
			var center := Vector2(game._board_rect.get_center().x, game._row_to_screen_y(20))
			game._view.burst_rows(rows)
			game._view.add_popup("DÖRTLÜ!  +3200", center, Color("ffd25e"), 34)
			game._view.add_banner("MUHTEŞEM!", center - Vector2(0, 260), Color("ffd25e"), 60)
		"pause":
			game.piece = ActivePiece.new(PieceLibrary.get_def(&"T"), Vector2i(3, 7))
			game._pause()
		"gameover":
			game.piece = null
			game._game_over()


## Örnek bir macera: 2. kat, birkaç tılsım, büyümüş bir deste.
func _setup_run_state(run: Node) -> void:
	run.start_new_run(2026)
	run.floor_num = 2
	run.round_idx = 1
	run.money = 14
	run.perks.assign([&"midas", &"dortlu", &"zincir", &"billur"])
	run.deck.append_array([&"T+gold", &"BOMB", &"L+crystal", &"S+glass", &"I3"])


func _cell(id: StringName) -> Dictionary:
	var def := PieceLibrary.get_def(id)
	return {"color": def.color, "piece": id, "tags": def.tags.duplicate()}


func _setup_run(game: Node2D, scenario: String) -> void:
	var board: Board = game.board
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var ids: Array[StringName] = [&"I", &"O", &"T", &"S", &"Z", &"J", &"L", &"T+gold",
		&"L+crystal", &"S+glass"]
	if scenario != "boss":
		board.reset()
	var heights := [5, 6, 6, 4, 3, 5, 7, 6, 2, 4]
	var base := Board.HEIGHT - (4 if scenario == "boss" else 0)
	for x in range(Board.WIDTH):
		for h in range(heights[x] - (2 if scenario == "boss" else 0)):
			var y := base - 1 - h
			board.set_cell(x, y, _cell(ids[rng.randi_range(0, ids.size() - 1)]))
	for h in range(3):
		board.set_cell(8, base - 1 - h, null)
	for y in range(base - 3, base):
		for x in range(Board.WIDTH):
			if x != 8 and board.get_cell(x, y) == null:
				board.set_cell(x, y, _cell(&"J"))
	game.scoring.score = 860 if scenario != "boss" else 1320
	game.time_left = 47.3
	game.time_elapsed = game.time_total - game.time_left
	game.hold_id = &"BOMB"
	match scenario:
		"run", "boss":
			game.piece = ActivePiece.new(PieceLibrary.get_def(&"T+gold"), Vector2i(3, 6))
			game.piece.rotation_state = 2
		"runclear":
			var rows: Array[int] = [19, 20, 21]
			for y in rows:
				for x in range(Board.WIDTH):
					if board.get_cell(x, y) == null:
						board.set_cell(x, y, _cell(&"I"))
			game.piece = null
			game.state = game.State.CLEARING
			game._clearing_rows = rows
			game._clear_timer = 0.18
			var center := Vector2(game._board_rect.get_center().x, game._row_to_screen_y(20))
			var v: Node = game._view
			v.burst_rows(rows)
			v.add_popup("ÜÇLÜ!  580 × 2", center, Color("fff4dc"), 30)
			v.add_popup("+1160", center + Vector2(0, 36), Color("ffd25e"), 32)
			v.add_popup("Midas +30", center + Vector2(0, 72), Color("8fdcf0"), 20)
			v.add_popup("Billur +1 çarpan", center + Vector2(0, 98), Color("8fdcf0"), 20)
			v.add_banner("KOMBO 3", center - Vector2(0, 280), Color("5fd0c8"), 64, "HARİKA!")
			v.fx.coins(center, v.money_anchor(), 2)
			v.flash_perk(&"midas")
			v.flash_perk(&"billur")
			game.scoring.score = 2020
		"roundwon":
			game.piece = null
			game.scoring.score = game.target + 140
			game._round_won()


## Kurtarma bölümü: kafesler gömülü; birinin kurtuluş anı.
func _setup_rescue(game: Node2D) -> void:
	game.time_left = 84.0
	game.scoring.score = 640
	game.hold_id = &"I"
	game.piece = ActivePiece.new(PieceLibrary.get_def(&"L"), Vector2i(4, 5))
	var v: Node = game._view
	var from := Vector2(game._board_rect.get_center().x, game._row_to_screen_y(14))
	game._free_bird(from)
	v.burst_cell(Vector2i(4, 14), Color("d6aa46"), 10)
	v.burst_cell(Vector2i(5, 14), Color("d6aa46"), 10)


## Yerleştirme modu: dolu bir tahta, sürüklenen parça ve vurgulanan çizgi.
func _shot_place(out: String, scenario: String) -> void:
	var game: Node2D = load("res://scenes/place.tscn").instantiate()
	root.add_child(game)
	await process_frame
	var b: PlaceBoard = game.board
	b.reset()
	var cols := PlaceShapes.COLORS
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	var pattern := [
		"........",
		"........",
		"..##....",
		".###..#.",
		"####.###",
		"##.#####",
		"#######.",
		"###.####",
	]
	for y in range(8):
		for x in range(8):
			if pattern[y][x] == "#":
				b.set_cell(x, y, {"color": cols[rng.randi_range(0, cols.size() - 1)]})
	game.score = 3460
	game._score_shown = 3460
	game.streak = 2
	game.moves_since_clear = 1
	game.hand[0] = {"shape": 1, "color": cols[2], "used": false}
	game.hand[1] = {"shape": 21, "color": cols[4], "used": false}
	game.hand[2] = {"shape": 10, "color": cols[6], "used": false}
	if scenario == "place":
		# Dikey 2'liyi (5,2) yerine sürüklüyor: 7. sütunu ve satırları tamamlıyor.
		game.hand[0] = {"shape": 2, "color": cols[2], "used": false}
		game._drag_slot = 0
		game._drag_k = 1.0
		var size := PlaceShapes.size_of(2)
		var top_left: Vector2 = game._board_pos + Vector2(7, 6) * game._cell
		game._drag_pos = top_left + Vector2(size.x * game._cell * 0.5,
				size.y * game._cell + game.LIFT)
	else:
		game.hand[0] = {"shape": 2, "color": cols[2], "used": false}
		game.place_piece(0, Vector2i(7, 6))
		await create_timer(0.16).timeout
	for _i in range(4):
		await process_frame
	_save(out)
