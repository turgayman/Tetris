extends SceneTree
## Oyunu belirli bir sahneye kurup ekran görüntüsü alır.
## Kullanım (ekranlı bir ortamda, ya da Linux'ta xvfb-run ile):
##   godot --script res://tools/screenshot.gd -- <çıktı.png> <sahne> [--touch]
## Sahneler: gameplay, clear, pause, gameover (oyun); menu, howto, settings (menü)


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "user://shot.png"
	var scenario: String = args[1] if args.size() > 1 else "gameplay"

	if scenario in ["menu", "howto", "settings"]:
		var menu: Control = load("res://scenes/menu.tscn").instantiate()
		root.add_child(menu)
		await process_frame
		menu.show_page("main" if scenario == "menu" else scenario)
		# Arka plandaki parçalar biraz düşsün.
		for _i in range(30):
			await process_frame
		_save(out)
		return

	var game: Node2D = load("res://scenes/game.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.set_process(false)
	if "--touch" in args or OS.get_environment("SHOT_TOUCH") == "1":
		game._touch_ui = true
	game._layout()
	_setup(game, scenario)
	if scenario in ["pause", "gameover"]:
		# Panel düğmelerinin kilidi açılsın.
		await create_timer(GameOverlay.INPUT_GUARD + 0.1).timeout
	for _i in range(5):
		game.queue_redraw()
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
			game._add_popup("DÖRTLÜ!  +3200", center, Color("c9a227"), 34)
			game._add_popup("Kombo x3", center + Vector2(0, 30), Color("81b29a"), 18)
			for p in game._popups:
				p["t"] = 0.8
		"pause":
			game.piece = ActivePiece.new(PieceLibrary.get_def(&"T"), Vector2i(3, 7))
			game._pause()
		"gameover":
			game.piece = null
			game.state = game.State.GAME_OVER
			game._overlay.show_game_over(12450, 12450, true)
			game._update_controls_visibility()
