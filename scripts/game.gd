extends Node2D
## Oyun sahnesi: kurallar, giriş, zamanlama, kilitlenme ve bölüm akışı.
##
## İki modda çalışır (Run.mode):
##   "classic": sonsuz, seviye atlamalı klasik oyun.
##   "run":     macera bölümü — süre, hedef puan, tılsımlar, patron kuralları.
## Çizim `GameView` (scripts/game_view.gd) içinde; oyun mantığının saf kısmı
## `scripts/core/` altında.

enum State { PLAYING, CLEARING, PAUSED, GAME_OVER, ROUND_WON }

# --- Yerleşim (dikey ekran; gerçek ölçüler `_layout()` ile ekrana göre hesaplanır) ---
const NEXT_COUNT := 3
const TOP_MARGIN := 64.0  ## Durum çubuğu / çentik payı + üst bilgi satırı
const BOTTOM_MARGIN := 28.0  ## Android hareket çubuğu payı
const CONTROLS_HEIGHT := 300.0  ## Dokunmatik düğme alanı
const HELP_HEIGHT := 90.0  ## Masaüstünde klavye yardım metni alanı
const SIDE_MIN := 130.0  ## Yan sütunların en küçük genişliği

# --- Oynanış zamanlamaları (saniye) ---
const DAS := 0.17  ## Yana basılı tutunca kaymaya başlama gecikmesi
const ARR := 0.05  ## Kayarken her adım arası süre
const SOFT_DROP_FACTOR := 20.0
const LOCK_DELAY := 0.5
const MAX_LOCK_RESETS := 15
const LINE_CLEAR_DELAY := 0.25
const WIN_DELAY := 1.1  ## Bölüm kazanılınca panelden önce kutlama süresi

const MENU_SCENE := "res://scenes/menu.tscn"
const MAP_SCENE := "res://scenes/map.tscn"
const SHOP_SCENE := "res://scenes/shop.tscn"

# --- Dokunmatik ---
const SWIPE_STEP := 34.0  ## Kaç piksel kaydırma bir kare hareket sayılır
const TAP_MAX_TIME := 0.25
const TAP_MAX_MOVE := 18.0
const FLICK_SPEED := 1400.0  ## Bu hızdan (px/sn) hızlı fırlatma = bırak / tut

var board := Board.new()
var bag := PieceBag.new()
var scoring := Scoring.new()
var piece: ActivePiece = null
var hold_id: StringName = &""
var hold_used := false
var hold_enabled := true
var ccw_enabled := true
var next_count := NEXT_COUNT
var state: State = State.PLAYING

# --- Macera bölümü ---
var run_mode := false
var target := 0
var time_total := 0.0
var time_left := 0.0
var time_elapsed := 0.0
var boss: StringName = &""
var mods: Dictionary = {}
var money_earned := 0  ## Bu bölümde altın bloklardan kazanılan
var round_floor := 1  ## Başlıkta gösterilen kat/bölüm (bölüm bitince Run ilerlese de)
var round_name := ""
var rescue_total := 0  ## Kurtarma bölümünde kurtarılacak kuş sayısı (0: puan bölümü)
var rescued := 0
var _pending_cages: Dictionary = {}  # kafes kimliği -> ekran konumu (satır silinince açılır)
var _win_pending := false
var _pause_queued := false  ## Silme animasyonu sırasında basılan duraklat
var _rise_timer := 0.0
var _target_reached := false
var _last_tick := -1

# --- İç durum ---
var _gravity_timer := 0.0
var _lock_timer := 0.0
var _lock_resets := 0
var _lowest_y := 0
var _das_dir := 0
var _das_timer := 0.0
var _arr_timer := 0.0
var _clearing_rows: Array[int] = []
var _clear_timer := 0.0
var _view: GameView
var _controls: TouchControls
var _overlay: GameOverlay

# --- Yerleşim (GameView ve dokunmatik okur) ---
var _cell := 30.0
var _origin := Vector2.ZERO
var _board_rect := Rect2()
var _hold_rect := Rect2()
var _next_rect := Rect2()
var _pause_rect := Rect2()
var _stats_pos := Vector2.ZERO
var _side_w := 140.0
var _bottom_rect := Rect2()
var _touch_ui := false
var _touch_index := -1
var _touch_start := Vector2.ZERO
var _touch_start_ms := 0
var _touch_acc := Vector2.ZERO
var _touch_vel := Vector2.ZERO
var _touch_moved := false


func _ready() -> void:
	_touch_ui = OS.has_feature("mobile") or DisplayServer.is_touchscreen_available()
	InputSetup.ensure()
	_view = GameView.new()
	_view.game = self
	add_child(_view)
	_controls = TouchControls.new()
	add_child(_controls)
	_overlay = GameOverlay.new()
	add_child(_overlay)
	scoring.lines_cleared.connect(_on_score_hook)
	get_viewport().size_changed.connect(_layout)
	_layout()
	new_game()
	Audio.play_music(&"game")


## Tüm yerleşimi ekran boyutuna göre hesaplar. Tahta, düğme alanını ve yan
## sütunları sığdıracak en büyük kare boyutunu alır.
func _layout() -> void:
	var size := get_viewport_rect().size
	var bottom_h := CONTROLS_HEIGHT if _touch_ui else HELP_HEIGHT
	var avail_w := size.x - SIDE_MIN * 2.0 - 20.0
	var avail_h := size.y - TOP_MARGIN - bottom_h - BOTTOM_MARGIN - 24.0
	_cell = floorf(minf(avail_w / Board.WIDTH, avail_h / Board.VISIBLE_HEIGHT))
	var board_size := Vector2(Board.WIDTH, Board.VISIBLE_HEIGHT) * _cell
	# Uzun ekranlarda artan boşluğu tahtanın üstüne ve düğmelerin üstüne paylaştır.
	var extra := maxf(avail_h - board_size.y, 0.0)
	_origin = Vector2(floorf((size.x - board_size.x) * 0.5), TOP_MARGIN + floorf(extra * 0.35))
	_board_rect = Rect2(_origin, board_size)

	_side_w = minf(_origin.x - 20.0, 150.0)
	var left_x := (_origin.x - _side_w) * 0.5
	var right_x := _board_rect.end.x + (size.x - _board_rect.end.x - _side_w) * 0.5
	_hold_rect = Rect2(left_x, _origin.y + 26, _side_w, _side_w * 0.75)
	_stats_pos = Vector2(left_x, _hold_rect.end.y + 50)
	_next_rect = Rect2(right_x, _origin.y + 26, _side_w, _side_w * 0.6 * NEXT_COUNT)

	var bottom_y := _board_rect.end.y + 22.0
	_bottom_rect = Rect2(16, bottom_y, size.x - 32, size.y - bottom_y - BOTTOM_MARGIN)
	_pause_rect = Rect2(right_x, _next_rect.end.y + 20, _side_w, 64)
	_controls.build(_bottom_rect, _pause_rect)
	_update_controls_visibility()


func new_game() -> void:
	board.reset()
	scoring.reset()
	run_mode = Run.mode == "run"
	if run_mode:
		_setup_round()
	else:
		_setup_classic()
	hold_id = &""
	hold_used = false
	_clearing_rows.clear()
	_pending_cages.clear()
	_win_pending = false
	_pause_queued = false
	_view.clear_effects()
	_das_dir = 0
	_touch_index = -1
	_target_reached = false
	state = State.PLAYING
	_overlay.close()
	_update_controls_visibility()
	_spawn_next()


func _setup_classic() -> void:
	bag.setup(PieceLibrary.starter_deck())
	mods = {}
	boss = &""
	hold_enabled = true
	ccw_enabled = true
	next_count = NEXT_COUNT
	scoring.leveling = true
	scoring.drop_points = true
	scoring.speed_level = 0.0
	scoring.speed_factor = 1.0
	rescue_total = 0
	rescued = 0


func _setup_round() -> void:
	mods = PerkEffects.round_modifiers(Run.perks)
	bag.setup(Run.deck)
	scoring.leveling = false
	scoring.drop_points = false
	scoring.speed_level = Run.current_speed_level()
	scoring.speed_factor = mods["speed_factor"]
	target = Run.current_target()
	time_total = Run.current_time()
	time_left = time_total
	time_elapsed = 0.0
	money_earned = 0
	_rise_timer = 0.0
	_last_tick = -1
	boss = Run.current_boss()
	round_floor = Run.floor_num
	round_name = Run.ROUND_NAMES[Run.round_idx]
	hold_enabled = boss != &"kelepce"
	ccw_enabled = boss != &"kelepce"
	next_count = NEXT_COUNT
	if boss == &"sis":
		next_count = mods["min_preview"]
	if boss == &"firtina":
		scoring.speed_factor *= 0.5
	if boss == &"dar":
		_fill_walls()
	if boss == &"tas_duvar":
		for _i in range(4):
			_push_stone_row()
	rescue_total = 0
	rescued = 0
	if Run.current_kind() == "rescue":
		rescue_total = Run.birds_for(Run.floor_num)
		target = 0
		_prefill_rescue(Run.prefill_rows_for(Run.floor_num), rescue_total)
	Run.save_run()


## Panel açıkken ekran düğmeleri gizlenir; yoksa panel düğmesine basan parmak
## alttaki ◀ ▶ düğmelerini de tetiklerdi.
func _update_controls_visibility() -> void:
	_controls.visible = _touch_ui and (state == State.PLAYING or state == State.CLEARING)
	_controls.set_disabled(&"hold", not hold_enabled)
	_controls.set_disabled(&"rotate_ccw", not ccw_enabled)


func _pause() -> void:
	if state == State.CLEARING:
		_pause_queued = true  # Satır silme bitince duraklar.
		return
	if state != State.PLAYING:
		return
	state = State.PAUSED
	_touch_index = -1
	var buttons: Array = [["DEVAM", _resume]]
	if not run_mode:
		buttons.append(["YENİDEN BAŞLA", new_game])
	buttons.append(["ANA MENÜ", go_to_menu])
	var note := "Çıkarsan bu bölüm baştan başlar." if run_mode else ""
	_overlay.show_panel("DURAKLATILDI", UiTheme.TEXT, note, "", buttons, 0.0)
	_update_controls_visibility()


func _resume() -> void:
	if state != State.PAUSED:
		return
	state = State.PLAYING
	_das_dir = 0
	_overlay.close()
	_update_controls_visibility()


func go_to_menu() -> void:
	# Bölüm yarıda bırakılırsa bölüm içinde kazanılan altın geri alınır;
	# bölüm, kayıttaki hâliyle yeniden başlar.
	if run_mode and state == State.PAUSED:
		Run.load_run()
	get_tree().change_scene_to_file(MENU_SCENE)


# =============================================================================
# Döngü
# =============================================================================

func _process(delta: float) -> void:
	_view.update_effects(delta)
	match state:
		State.PLAYING:
			_update_timer(delta)
			if state == State.PLAYING:
				_update_playing(delta)
		State.CLEARING:
			if Input.is_action_just_pressed(&"pause"):
				_pause()
			_update_timer(delta)
			if state == State.CLEARING:
				_update_clearing(delta)
		State.PAUSED:
			if Input.is_action_just_pressed(&"pause"):
				_resume()
		State.GAME_OVER:
			if not run_mode and Input.is_action_just_pressed(&"restart") \
					and _overlay.is_ready_for_input():
				new_game()
	_view.queue_redraw()


## Macera modunda süre sayacı ve "Yükselen Zemin" patronu.
func _update_timer(delta: float) -> void:
	if not run_mode:
		return
	time_left -= delta
	time_elapsed += delta
	var whole := ceili(time_left)
	if whole <= 10 and whole != _last_tick and whole > 0:
		_last_tick = whole
		Audio.play(&"tick")
	if time_left <= 0.0:
		time_left = 0.0
		if not _target_reached:  # Hedef son silmede tuttuysa süre dolması sayılmaz.
			_round_failed("SÜRE DOLDU")
		return
	if boss == &"yukselen" and state == State.PLAYING:
		_rise_timer += delta
		if _rise_timer >= BossDB.RISE_INTERVAL:
			_rise_timer = 0.0
			_push_stone_row()


func _update_playing(delta: float) -> void:
	if Input.is_action_just_pressed(&"pause"):
		_pause()
		return
	if not run_mode and Input.is_action_just_pressed(&"restart"):
		new_game()
		return
	if Input.is_action_just_pressed(&"hold"):
		_try_hold()
		if state != State.PLAYING:
			return
	if Input.is_action_just_pressed(&"rotate_cw"):
		_try_rotate(1)
	if Input.is_action_just_pressed(&"rotate_ccw") and ccw_enabled:
		_try_rotate(-1)
	_handle_horizontal(delta)
	if Input.is_action_just_pressed(&"hard_drop"):
		_hard_drop()
		return
	_apply_gravity(delta)


func _update_clearing(delta: float) -> void:
	_clear_timer -= delta
	if _clear_timer > 0.0:
		return
	board.remove_rows(_clearing_rows)
	_clearing_rows.clear()
	_open_pending_cages()
	if boss == &"dar":
		_fill_walls()
	if _target_reached:
		_celebrate_win()
		return
	state = State.PLAYING
	_spawn_next()
	if _pause_queued:
		_pause_queued = false
		_pause()


# =============================================================================
# Hareket
# =============================================================================

func _handle_horizontal(delta: float) -> void:
	var left := Input.is_action_pressed(&"move_left")
	var right := Input.is_action_pressed(&"move_right")

	# Son basılan yön kazanır.
	if Input.is_action_just_pressed(&"move_left"):
		_start_das(-1)
	elif Input.is_action_just_pressed(&"move_right"):
		_start_das(1)

	# Tutulan yön bırakıldıysa, diğeri hâlâ basılıysa ona geç.
	if (_das_dir == -1 and not left) or (_das_dir == 1 and not right):
		_das_dir = 0
		if left:
			_das_dir = -1
		elif right:
			_das_dir = 1
		_das_timer = 0.0
		_arr_timer = 0.0

	if _das_dir == 0:
		return
	_das_timer += delta
	if _das_timer < DAS:
		return
	_arr_timer += delta
	while _arr_timer >= ARR:
		_arr_timer -= ARR
		if not _try_move(Vector2i(_das_dir, 0)):
			_arr_timer = 0.0
			break


func _start_das(dir: int) -> void:
	_das_dir = dir
	_das_timer = 0.0
	_arr_timer = 0.0
	if _try_move(Vector2i(dir, 0)):
		Audio.play(&"move")


func _apply_gravity(delta: float) -> void:
	if _is_grounded():
		_gravity_timer = 0.0
		_lock_timer += delta
		if _lock_timer >= LOCK_DELAY:
			_lock_piece()
		return

	var soft := Input.is_action_pressed(&"soft_drop")
	var interval := scoring.gravity_interval()
	if soft:
		interval = minf(interval / SOFT_DROP_FACTOR, 0.05)

	_gravity_timer += delta
	var steps := 0
	while _gravity_timer >= interval and steps < Board.HEIGHT:
		_gravity_timer -= interval
		steps += 1
		if _try_move(Vector2i(0, 1), false):
			if soft:
				scoring.add_soft_drop(1)
		else:
			_gravity_timer = 0.0
			break


## Parçayı kaydırmayı dener. `by_player` ise kilit süresini sıfırlayabilir.
func _try_move(offset: Vector2i, by_player := true) -> bool:
	if piece == null:
		return false
	if not board.can_place(piece.local_cells(), piece.position + offset):
		return false
	piece.position += offset
	if piece.position.y > _lowest_y:
		# Yeni bir derinliğe indi: kilit sıfırlama hakları yenilenir.
		_lowest_y = piece.position.y
		_lock_resets = 0
		_lock_timer = 0.0
	if by_player:
		_after_player_action()
	return true


func _try_rotate(dir: int) -> bool:
	if piece == null:
		return false
	var from := piece.rotation_state
	var to := posmod(from + dir, 4)
	var new_cells := piece.def.get_cells(to)
	for kick in RotationSystem.get_kicks(piece.def.kick_type, from, to):
		if board.can_place(new_cells, piece.position + kick):
			piece.rotation_state = to
			piece.position += kick
			if piece.position.y > _lowest_y:
				_lowest_y = piece.position.y
				_lock_resets = 0
			_after_player_action()
			Audio.play(&"rotate")
			return true
	return false


## Yerdeyken hareket/döndürme kilit süresini sıfırlar (sınırlı sayıda).
func _after_player_action() -> void:
	if _is_grounded() and _lock_resets < MAX_LOCK_RESETS:
		_lock_timer = 0.0
		_lock_resets += 1


func _is_grounded() -> bool:
	return piece != null and not board.can_place(piece.local_cells(), piece.position + Vector2i.DOWN)


func drop_distance() -> int:
	var dist := 0
	while board.can_place(piece.local_cells(), piece.position + Vector2i(0, dist + 1)):
		dist += 1
	return dist


func _hard_drop() -> void:
	var dist := drop_distance()
	piece.position.y += dist
	scoring.add_hard_drop(dist)
	_view.add_drop_trail(piece.world_cells(), dist, piece.def.color)
	_view.add_shake(4.0)
	SaveData.vibrate(15)
	Audio.play(&"drop")
	_lock_piece()


func _try_hold() -> void:
	if not hold_enabled or hold_used or piece == null:
		return
	var current := piece.def.id
	if hold_id == &"":
		hold_id = current
		_spawn_next()
	else:
		var swap := hold_id
		hold_id = current
		_spawn(swap)
	hold_used = true
	Audio.play(&"hold")


# =============================================================================
# Doğma / kilitlenme
# =============================================================================

func _spawn_next() -> void:
	_spawn(bag.draw())


func _spawn(id: StringName) -> void:
	var def := PieceLibrary.get_def(id)
	if def == null:
		push_error("Bilinmeyen parça: %s" % id)
		_top_out()
		return
	var spawn_x := floori((Board.WIDTH - def.box_size) / 2.0)
	if boss == &"dar":
		spawn_x = mini(spawn_x, Board.WIDTH - BossDB.WALL_COLUMNS - def.box_size)
	piece = ActivePiece.new(def, Vector2i(spawn_x, Board.HIDDEN_ROWS - 1))
	if not board.can_place(piece.local_cells(), piece.position):
		_top_out()
		return
	_lowest_y = piece.position.y
	# Yer varsa parça hemen bir satır iner ki tamamı görünsün.
	_try_move(Vector2i.DOWN, false)
	_gravity_timer = 0.0
	_lock_timer = 0.0
	_lock_resets = 0


func _lock_piece() -> void:
	var cells := piece.world_cells()
	var def := piece.def
	var data := {"color": def.color, "piece": def.id, "tags": def.tags.duplicate()}
	board.place(piece.local_cells(), piece.position, data)
	_landing_dust(cells)
	var was_held := hold_used
	hold_used = false
	piece = null
	Audio.play(&"lock")

	# Parça tamamen görünmez alanda kilitlendiyse taşma.
	var all_hidden := true
	for c in cells:
		if c.y >= Board.HIDDEN_ROWS:
			all_hidden = false
			break
	if all_hidden:
		_top_out()
		return

	if def.tags.has(&"bomb"):
		_explode(cells)

	var full := board.full_rows()
	if full.is_empty():
		scoring.register_lock(0)
		if _target_reached:
			_celebrate_win()  # Bomba hedefe ulaştırdı ya da son kuşu kurtardı.
			return
		_spawn_next()
		return

	_collect_cages(full)
	var result := scoring.register_lock(full.size(), _clear_context(full, def.id, was_held))
	_clearing_rows = full
	_clear_timer = LINE_CLEAR_DELAY
	state = State.CLEARING
	_on_lines_cleared(result, full)


## Perk'lerin okuyacağı bağlam: silinen hücreler, parça, süre, deste...
func _clear_context(full: Array[int], piece_id: StringName, was_held: bool) -> Dictionary:
	var cells: Array = []
	var cleared_count := 0
	for r in full:
		for x in range(Board.WIDTH):
			var cell: Variant = board.get_cell(x, r)
			if cell != null and not (cell["tags"] as Array).has(&"wall"):
				cells.append(cell)
				cleared_count += 1
	var perfect := board.count_cells_except(&"wall") == cleared_count
	return {
		"cells": cells,
		"piece": piece_id,
		"held": was_held,
		"perfect": perfect,
		"time_left": time_left,
		"time_elapsed": time_elapsed,
		"deck_size": bag.deck.size(),
	}


func _on_score_hook(result: Dictionary) -> void:
	if run_mode:
		PerkEffects.apply_clear(result, Run.perks)


func _on_lines_cleared(result: Dictionary, rows: Array[int]) -> void:
	var lines: int = result["lines"]
	_view.add_shake(2.0 + lines * 2.0)
	_view.burst_rows(rows)
	SaveData.vibrate(25 + lines * 15)
	Audio.play(&"clear4" if lines >= 4 else &"clear", 1.0 + 0.06 * maxi(result["combo"], 0))

	var center_y := 0.0
	for r in rows:
		center_y += _row_to_screen_y(r)
	center_y = center_y / rows.size() + _cell * 0.5
	var pos := Vector2(_board_rect.get_center().x, center_y)
	var col := UiTheme.TEXT if lines < 4 else UiTheme.GOLD
	if run_mode:
		# Yazı yığını tahtanın altından taşmasın (en alt satırlar silinince).
		var stack_h := 60.0 + (result["triggers"] as Array).size() * 22.0 + 20.0
		pos.y = minf(pos.y, _board_rect.end.y - stack_h)
		var mult: float = result["total_mult"]
		var mult_txt := str(int(mult)) if is_equal_approx(mult, roundf(mult)) else "%.1f" % mult
		_view.add_popup("%s  %d × %s" % [result["label"], result["chips"], mult_txt], pos, col,
				18 + lines * 3)
		_view.add_popup("+%d" % result["total"], pos + Vector2(0, 30), UiTheme.GOLD, 26)
		var y := 60.0
		for t in result["triggers"]:
			_view.add_popup(t["text"], pos + Vector2(0, y), Color("8fdcf0"), 16)
			_view.flash_perk(t["perk"])
			y += 22.0
		var money: int = result["money"]
		if money > 0:
			money_earned += money
			Run.money += money
			_fly_coins(pos, money)
		Run.best_clear = maxi(Run.best_clear, result["total"])
		if rescue_total == 0 and scoring.score >= target and not _target_reached:
			_target_reached = true
			Audio.play(&"target")
	else:
		_view.add_popup("%s  +%d" % [result["label"], result["total"]], pos, col, 18 + lines * 4)
		if result["combo"] > 0:
			_view.add_popup("Kombo x%d" % result["combo"], pos + Vector2(0, 28), Color("81b29a"), 18)
		if result["level_up"]:
			_view.add_popup("Seviye %d" % scoring.level, Vector2(pos.x, _origin.y + 120),
					Color("3d9ebd"), 28)
			Audio.play(&"level")
	_praise(result)


## Bomba: kilitlendiği yerin çevresini patlatır. Duvarlar etkilenmez.
func _explode(bomb_cells: Array[Vector2i]) -> void:
	var radius: int = mods.get("bomb_radius", 1)
	var chips_each: int = mods.get("bomb_chips", 10)
	var destroyed := 0
	var centers: Array[Vector2] = []
	var cage_hits: Dictionary = {}
	for c in bomb_cells:
		centers.append(_cell_to_screen(c) + Vector2(_cell, _cell) * 0.5)
		for dy in range(-radius, radius + 1):
			for dx in range(-radius, radius + 1):
				var p := c + Vector2i(dx, dy)
				var cell: Variant = board.get_cell(p.x, p.y)
				if cell == null or (cell["tags"] as Array).has(&"wall"):
					continue
				if (cell["tags"] as Array).has(&"cage"):
					cage_hits[cell.get("cage", 0)] = _cell_to_screen(p) + Vector2(_cell, _cell) * 0.5
				board.set_cell(p.x, p.y, null)
				_view.burst_cell(p, cell["color"])
				destroyed += 1
	var points := destroyed * chips_each
	scoring.score += points
	_view.add_shake(9.0)
	SaveData.vibrate(60)
	Audio.play(&"bomb")
	for center in centers:
		_view.fx.explosion(center, _cell)
		_view.add_popup("BOM! +%d" % points, center, Color("ff9a6b"), 30)
	for id in cage_hits:
		_remove_cage_cells(id)
		_free_bird(cage_hits[id])
	if run_mode and rescue_total == 0 and scoring.score >= target and not _target_reached:
		_target_reached = true


# =============================================================================
# Patron kuralları
# =============================================================================

func _stone_cell() -> Dictionary:
	return {"color": PieceLibrary.STONE_COLOR, "piece": &"stone", "tags": [&"stone"]}


func _wall_cell() -> Dictionary:
	return {"color": PieceLibrary.WALL_COLOR, "piece": &"wall", "tags": [&"wall"]}


## Alttan bir sıra taş ekler (tek boşluklu). Taşarsa oyun biter.
func _push_stone_row() -> void:
	var usable := Board.WIDTH - (BossDB.WALL_COLUMNS if boss == &"dar" else 0)
	var hole := randi_range(0, usable - 1)
	var row := []
	for x in range(Board.WIDTH):
		if x >= usable:
			row.append(_wall_cell())
		elif x == hole:
			row.append(null)
		else:
			row.append(_stone_cell())
	var overflow := board.push_bottom_row(row)
	_view.add_shake(3.0)
	Audio.play(&"rise")
	if piece != null and not board.can_place(piece.local_cells(), piece.position):
		piece.position.y -= 1
		_lowest_y = piece.position.y
	if overflow or (piece != null and not board.can_place(piece.local_cells(), piece.position)):
		_top_out()


func _fill_walls() -> void:
	for y in range(Board.HEIGHT):
		for x in range(Board.WIDTH - BossDB.WALL_COLUMNS, Board.WIDTH):
			board.set_cell(x, y, _wall_cell())


# =============================================================================
# Bitişler
# =============================================================================

## Kurtarma bölümü: alttaki satırlar rastgele dolar, aralarına kafesli kuşlar
## gömülür. Her satırda en az bir boşluk kalır ki hiçbiri kendiliğinden dolu olmasın.
func _prefill_rescue(rows: int, cages: int) -> void:
	var colors: Array[Color] = []
	for id in PieceLibrary.standard_ids():
		colors.append(PieceLibrary.get_def(id).color)
	var top := Board.HEIGHT - rows
	# Delikler çoğu zaman bir üstteki satırın deliğinin altına denk gelir: dikey
	# kuyular oluşur, uzun parçayla birkaç satır birden açılabilir.
	var well := randi_range(0, Board.WIDTH - 1)
	for y in range(top, Board.HEIGHT):
		if randf() < 0.4:
			well = randi_range(0, Board.WIDTH - 1)
		var holes := [well]
		if randf() < 0.25:
			holes.append(randi_range(0, Board.WIDTH - 1))
		for x in range(Board.WIDTH):
			if x in holes:
				board.set_cell(x, y, null)
			else:
				board.set_cell(x, y, {"color": colors[randi() % colors.size()], "piece": &"junk",
						"tags": []})
	# Kafesler: üst üste binmeyen 2×2 yerler, yığının üst kısmında (birkaç silmeyle
	# ulaşılabilsin diye en fazla 3 satır derinde başlar).
	# Her kafes ayrı bir derinlikte durur ki tek silme hepsini birden açmasın;
	# derinlikler üstten alta eşit aralıklı dağıtılır.
	var placed: Array[Rect2i] = []
	for i in range(cages):
		var y := top + roundi(float(i * mini(rows - 2, 3)) / maxf(cages - 1, 1))
		y = clampi(y, top, Board.HEIGHT - 2)
		var r := Rect2i()
		var found := false
		for attempt in range(80):
			r = Rect2i(randi_range(0, Board.WIDTH - 2), y, 2, 2)
			found = true
			for other in placed:
				# Önce arada boşluk bırakmayı dene; olmazsa yalnızca çakışmasın.
				var probe := other.grow(1) if attempt < 60 else other
				if probe.intersects(r):
					found = false
					break
			if found:
				break
		if not found:
			continue
		placed.append(r)
		var id := placed.size()
		for part in range(4):
			var p := r.position + Vector2i(part % 2, part / 2)
			board.set_cell(p.x, p.y, {"color": Color("d6aa46"), "piece": &"cage",
					"tags": [&"cage"], "cage": id, "part": part})
	# Kafes yerleşince dolan satır kalmasın: kafes olmayan bir kareyi boşalt.
	for y in board.full_rows():
		var candidates: Array[int] = []
		for x in range(Board.WIDTH):
			var cell: Variant = board.get_cell(x, y)
			if not (cell["tags"] as Array).has(&"cage"):
				candidates.append(x)
		board.set_cell(candidates[randi() % candidates.size()], y, null)
	rescue_total = placed.size()


## Silinecek satırlardaki kafesleri not eder (satırlar silinince açılırlar).
func _collect_cages(rows: Array[int]) -> void:
	for r in rows:
		for x in range(Board.WIDTH):
			var cell: Variant = board.get_cell(x, r)
			if cell == null or not (cell["tags"] as Array).has(&"cage"):
				continue
			var id: int = cell.get("cage", 0)
			if not _pending_cages.has(id):
				_pending_cages[id] = _cage_center(id)


func _cage_center(id: int) -> Vector2:
	var sum := Vector2.ZERO
	var n := 0
	for y in range(Board.HEIGHT):
		for x in range(Board.WIDTH):
			var cell: Variant = board.get_cell(x, y)
			if cell != null and cell.get("cage", -1) == id:
				sum += _cell_to_screen(Vector2i(x, y)) + Vector2(_cell, _cell) * 0.5
				n += 1
	return sum / maxi(n, 1)


func _open_pending_cages() -> void:
	for id in _pending_cages:
		_remove_cage_cells(id)
		_free_bird(_pending_cages[id])
	_pending_cages.clear()


## Kafesin kalan parçalarını kırar.
func _remove_cage_cells(id: int) -> void:
	for y in range(Board.HEIGHT):
		for x in range(Board.WIDTH):
			var cell: Variant = board.get_cell(x, y)
			if cell != null and cell.get("cage", -1) == id:
				board.set_cell(x, y, null)
				_view.burst_cell(Vector2i(x, y), Color("d6aa46"), 6)


func _free_bird(from: Vector2) -> void:
	rescued += 1
	money_earned += 1
	Run.money += 1
	Audio.play(&"bird")
	SaveData.vibrate(40)
	_view.add_popup("KURTARILDI!", from + Vector2(0, -_cell), Color("8fdcf0"), 30)
	_view.fx.fly_bird(from, _view.rescue_anchor(), _cell * 1.6, func() -> void:
		Audio.play(&"coin")
		_view.pulse_money()
	)
	if rescued >= rescue_total and not _target_reached:
		_target_reached = true
		Audio.play(&"target")


func _fly_coins(from: Vector2, amount: int) -> void:
	_view.add_popup("+%d altın" % amount, from + Vector2(0, -34), Color("ffd25e"), 26)
	_view.fx.coins(from, _view.money_anchor(), amount, func() -> void:
		Audio.play(&"coin")
		_view.pulse_money()
	)


## Satır silmede büyük övgü afişi: kombo, üçlü/dörtlü, tahta temiz.
func _praise(result: Dictionary) -> void:
	var lines: int = result["lines"]
	var combo: int = result["combo"]
	var pos := Vector2(_board_rect.get_center().x, _origin.y + _board_rect.size.y * 0.34)
	var words := ["", "", "GÜZEL!", "HARİKA!", "MUHTEŞEM!"]
	var word: String = words[mini(lines, 4)]
	if result.get("perfect", false):
		_view.add_banner("TAHTA TEMİZ!", pos, Color("ffd25e"), 62, "MÜKEMMEL")
		_view.fx.confetti(Rect2(_board_rect.position, _board_rect.size), 60)
	elif combo >= 2:
		var col := Color("5fd0c8") if combo < 4 else Color("ff9a3c")
		_view.add_banner("KOMBO %d" % combo, pos, col, 58 + mini(combo, 8) * 3, word)
		Audio.play(&"combo", 1.0 + 0.05 * mini(combo, 10))
	elif lines >= 3:
		_view.add_banner(word, pos, Color("ffd25e") if lines >= 4 else Color("ff9a6b"), 60)


## Parça oturunca alt kenarından toz kalkar.
func _landing_dust(cells: Array[Vector2i]) -> void:
	var bottom := -1
	for c in cells:
		bottom = maxi(bottom, c.y)
	var min_x := 99
	var max_x := -99
	for c in cells:
		if c.y == bottom:
			min_x = mini(min_x, c.x)
			max_x = maxi(max_x, c.x)
	if bottom < Board.HIDDEN_ROWS:
		return
	var y := _row_to_screen_y(bottom) + _cell
	var x0 := _origin.x + min_x * _cell
	var w := (max_x - min_x + 1) * _cell
	_view.fx.dust(Vector2(x0 + w * 0.5, y), w)


## Bölüm kazanıldı: konfeti ve afiş, kısa bir süre sonra ödül paneli.
func _celebrate_win() -> void:
	if _win_pending:
		return
	_win_pending = true
	state = State.ROUND_WON
	piece = null
	_touch_index = -1
	_update_controls_visibility()
	var title := "PATRON YENİLDİ!" if Run.is_boss_round() else "BÖLÜM TAMAM!"
	_view.add_banner(title, _board_rect.get_center() - Vector2(0, 60), Color("8fd694"), 58)
	_view.fx.confetti(Rect2(Vector2(0, -10), get_viewport_rect().size), 110)
	Audio.play(&"win")
	await get_tree().create_timer(WIN_DELAY).timeout
	if is_inside_tree() and state == State.ROUND_WON and _win_pending:
		_round_won()


## Tahta taştı. Macerada Yedek Kalp varsa bir kez kurtarır.
func _top_out() -> void:
	if state == State.GAME_OVER or state == State.ROUND_WON:
		return
	if run_mode and Run.perks.has(&"kalp"):
		Run.consume_perk(&"kalp")
		# Alttaki 6 satır kalır, üstü temizlenir.
		for y in range(Board.HEIGHT - 6):
			for x in range(Board.WIDTH):
				var cell: Variant = board.get_cell(x, y)
				if cell != null and not (cell["tags"] as Array).has(&"wall"):
					_view.burst_cell(Vector2i(x, y), cell["color"])
					board.set_cell(x, y, null)
		_view.add_banner("YEDEK KALP!", _board_rect.get_center(), Color("ff7b8b"), 54)
		Audio.play(&"heart")
		piece = null
		state = State.PLAYING
		_spawn_next()
		return
	if run_mode:
		_round_failed("TAHTA TAŞTI")
	else:
		_game_over()


## Klasik mod oyun sonu.
func _game_over() -> void:
	piece = null
	state = State.GAME_OVER
	_touch_index = -1
	_view.add_shake(8.0)
	SaveData.vibrate(150)
	Audio.play(&"gameover")
	var record := SaveData.submit_score(scoring.score)
	var info := "Skor: %d\nEn iyi: %d" % [scoring.score, SaveData.best_score]
	_overlay.show_panel("OYUN BİTTİ", UiTheme.GOLD, info, "YENİ REKOR!" if record else "",
			[["TEKRAR OYNA", new_game], ["ANA MENÜ", go_to_menu]])
	_update_controls_visibility()


func _round_failed(reason: String) -> void:
	piece = null
	state = State.GAME_OVER
	_touch_index = -1
	_view.add_shake(8.0)
	SaveData.vibrate(150)
	Audio.play(&"gameover")
	var reached := Run.floor_num
	var won_rounds := Run.rounds_won
	Run.fail_run(scoring.score)
	var info := "%s\n\nKat %d · %d bölüm kazandın\n%s" % [
		reason, reached, won_rounds, _goal_text()]
	_overlay.show_panel("MACERA BİTTİ", Color("c94c6d"), info, "",
			[["YENİ MACERA", _new_run], ["ANA MENÜ", go_to_menu]])
	_update_controls_visibility()


func _round_won() -> void:
	state = State.ROUND_WON
	piece = null
	_touch_index = -1
	SaveData.vibrate(80)
	var was_boss := Run.is_boss_round()
	var rewards := Run.round_rewards(time_left)
	var lines: PackedStringArray = [_goal_text(), ""]
	var total := 0
	for r in rewards:
		lines.append("+%d altın  %s" % [r["amount"], r["text"]])
		total += r["amount"]
	if money_earned > 0:
		lines.append("(+%d altın bloklardan)" % money_earned)
	var victory := Run.complete_round(scoring.score, time_left)
	if victory:
		Audio.play(&"victory")
		var info := "Altı katı da aştın!\n\nToplam skor: %d\nEn iyi silme: %d" % [
			Run.total_score, Run.best_clear]
		_overlay.show_panel("ZAFER!", UiTheme.GOLD, info, "MACERA TAMAMLANDI",
				[["YENİ MACERA", _new_run], ["ANA MENÜ", go_to_menu]])
	else:
		if not _win_pending:
			Audio.play(&"win")
		lines.append("")
		lines.append("Toplam: %d altın" % Run.money)
		var title := "PATRON YENİLDİ!" if was_boss else "BÖLÜM TAMAM!"
		_overlay.show_panel(title, Color("81b29a"), "\n".join(lines), "+%d altın" % total,
				[["DÜKKÂNA GİT", _go_to_shop]])
	_update_controls_visibility()


func _goal_text() -> String:
	if rescue_total > 0:
		return "Kurtarılan kuş: %d / %d" % [rescued, rescue_total]
	return "Skor: %d / %d" % [scoring.score, target]


func _new_run() -> void:
	Run.start_new_run()
	get_tree().change_scene_to_file(MAP_SCENE)


func _go_to_shop() -> void:
	get_tree().change_scene_to_file(SHOP_SCENE)


# =============================================================================
# Yardımcılar (GameView ve testler de kullanır)
# =============================================================================

func _cell_to_screen(p: Vector2i) -> Vector2:
	return Vector2(_origin.x + p.x * _cell, _row_to_screen_y(p.y))


func _row_to_screen_y(row: int) -> float:
	return _origin.y + (row - Board.HIDDEN_ROWS) * _cell


func is_grounded() -> bool:
	return _is_grounded()


func lock_progress() -> float:
	return clampf(_lock_timer / LOCK_DELAY, 0.0, 1.0)


func clear_progress() -> float:
	return clampf(_clear_timer / LINE_CLEAR_DELAY, 0.0, 1.0)


# =============================================================================
# Dokunmatik ve sistem olayları
# =============================================================================

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_pause()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		# Bildirim tüm düğümlere dağıtılırken sahne değişmesin: bir sonraki kareye ertele.
		_on_back.call_deferred()


## Android geri tuşu: oyunda duraklatır, panel açıkken ana menüye döner.
func _on_back() -> void:
	if state == State.PAUSED or state == State.GAME_OVER:
		go_to_menu()
	elif state == State.PLAYING or state == State.CLEARING:
		_pause()
	elif state == State.ROUND_WON and _overlay.is_open():
		# Bölüm sonu panelinde tek yol dükkân; zaferde ana menü.
		if Run.victory:
			go_to_menu()
		else:
			_go_to_shop()


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if not _touch_ui:
			_touch_ui = true
			_layout()
		_on_touch(event)
	elif event is InputEventScreenDrag:
		_on_drag(event)


func _on_touch(e: InputEventScreenTouch) -> void:
	if e.pressed:
		if _touch_index != -1:
			return  # Kaydırma için tek parmak yeterli; diğerleri düğmelere ait.
		if _controls.action_at(e.position) == &"pause":
			return  # Duraklat düğmesi kendi işini yapar.
		# Kaydırma hareketleri sadece oyun sırasında ve tahtanın üstünde geçerli;
		# böylece düğmelere basmak yanlışlıkla döndürme yapmaz.
		if state != State.PLAYING or not _board_rect.grow(_cell).has_point(e.position):
			return
		_touch_index = e.index
		_touch_start = e.position
		_touch_start_ms = Time.get_ticks_msec()
		_touch_acc = Vector2.ZERO
		_touch_vel = Vector2.ZERO
		_touch_moved = false
		return
	if e.index == _touch_index:
		_touch_index = -1
		_on_touch_released(e)


func _on_touch_released(e: InputEventScreenTouch) -> void:
	var total := e.position - _touch_start
	var held := (Time.get_ticks_msec() - _touch_start_ms) / 1000.0
	var is_tap := not _touch_moved and total.length() < TAP_MAX_MOVE and held < TAP_MAX_TIME
	if state != State.PLAYING or piece == null:
		return
	if is_tap:
		var right_half := e.position.x >= get_viewport_rect().size.x * 0.5
		_try_rotate(1 if right_half or not ccw_enabled else -1)
	elif _touch_vel.y > FLICK_SPEED and total.y > absf(total.x) * 1.5:
		_hard_drop()
	elif _touch_vel.y < -FLICK_SPEED and -total.y > absf(total.x) * 1.5:
		_try_hold()


func _on_drag(e: InputEventScreenDrag) -> void:
	if e.index != _touch_index or state != State.PLAYING or piece == null:
		return
	_touch_vel = e.velocity
	_touch_acc += e.relative
	while absf(_touch_acc.x) >= SWIPE_STEP:
		var dir := 1 if _touch_acc.x > 0.0 else -1
		_try_move(Vector2i(dir, 0))
		_touch_acc.x -= dir * SWIPE_STEP
		_touch_moved = true
	while _touch_acc.y >= SWIPE_STEP:
		if _try_move(Vector2i.DOWN, false):
			scoring.add_soft_drop(1)
		_touch_acc.y -= SWIPE_STEP
		_touch_moved = true
	# Yukarı sürüklemeyi biriktirme; sadece fırlatma hızına bakıyoruz.
	_touch_acc.y = maxf(_touch_acc.y, 0.0)
