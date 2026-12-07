extends Node2D
## Ana oyun sahnesi: giriş, zamanlama, kilitlenme ve çizim.
##
## Bu ilk adımda her şey `_draw()` ile çiziliyor; hiç görsel dosyaya ihtiyaç yok.
## Oyun mantığı `scripts/core/` altındaki saf sınıflarda (Board, PieceBag,
## Scoring...). Bu dosya sadece onları birbirine bağlıyor.

enum State { PLAYING, CLEARING, PAUSED, GAME_OVER }

# --- Yerleşim (dikey ekran; gerçek ölçüler `_layout()` ile ekrana göre hesaplanır) ---
const NEXT_COUNT := 3
const TOP_MARGIN := 56.0  ## Durum çubuğu / çentik payı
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

# --- Renkler ---
const COLOR_BG := Color("12121c")
const COLOR_WELL := Color("1b1d2a")
const COLOR_GRID := Color(1, 1, 1, 0.04)
const COLOR_FRAME := Color("c9a227")
const COLOR_TEXT := Color("f4ecd8")
const COLOR_TEXT_DIM := Color("8d8a9e")

const KEYMAP := {
	&"move_left": [KEY_LEFT, KEY_A],
	&"move_right": [KEY_RIGHT, KEY_D],
	&"soft_drop": [KEY_DOWN, KEY_S],
	&"hard_drop": [KEY_SPACE],
	&"rotate_cw": [KEY_UP, KEY_X, KEY_W],
	&"rotate_ccw": [KEY_Z, KEY_Q],
	&"hold": [KEY_C, KEY_SHIFT],
	&"pause": [KEY_ESCAPE, KEY_P],
	&"restart": [KEY_R],
}

# --- Dokunmatik ---
const SWIPE_STEP := 34.0  ## Kaç piksel kaydırma bir kare hareket sayılır
const TAP_MAX_TIME := 0.25
const TAP_MAX_MOVE := 18.0
const FLICK_SPEED := 1400.0  ## Bu hızdan (px/sn) hızlı fırlatma = bırak / tut

## Tut (hold) özelliği. İleride roguelike'ta açılabilir bir perk olabilir.
@export var hold_enabled := true

var board := Board.new()
var bag := PieceBag.new()
var scoring := Scoring.new()
var piece: ActivePiece = null
var hold_id: StringName = &""
var hold_used := false
var state: State = State.PLAYING

var _gravity_timer := 0.0
var _lock_timer := 0.0
var _lock_resets := 0
var _lowest_y := 0
var _das_dir := 0
var _das_timer := 0.0
var _arr_timer := 0.0
var _clearing_rows: Array[int] = []
var _clear_timer := 0.0
var _shake := 0.0
var _popups: Array = []
var _font: Font
var _controls: TouchControls
var _cell := 30.0
var _origin := Vector2.ZERO
var _board_rect := Rect2()
var _hold_rect := Rect2()
var _next_rect := Rect2()
var _stats_pos := Vector2.ZERO
var _side_w := 140.0
var _bottom_rect := Rect2()
var _game_over_ms := 0
var _touch_ui := false
var _touch_index := -1
var _touch_start := Vector2.ZERO
var _touch_start_ms := 0
var _touch_acc := Vector2.ZERO
var _touch_vel := Vector2.ZERO
var _touch_moved := false


func _ready() -> void:
	_font = ThemeDB.fallback_font
	_touch_ui = OS.has_feature("mobile") or DisplayServer.is_touchscreen_available()
	_setup_input()
	_controls = TouchControls.new()
	add_child(_controls)
	get_viewport().size_changed.connect(_layout)
	_layout()
	new_game()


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
	var pause_rect := Rect2(right_x, _next_rect.end.y + 20, _side_w, 64)
	_controls.visible = _touch_ui
	_controls.build(_bottom_rect, pause_rect)


func new_game() -> void:
	board.reset()
	scoring.reset()
	bag.setup(PieceLibrary.starter_deck())
	hold_id = &""
	hold_used = false
	_clearing_rows.clear()
	_popups.clear()
	_das_dir = 0
	state = State.PLAYING
	_spawn_next()


# =============================================================================
# Döngü
# =============================================================================

func _process(delta: float) -> void:
	_update_effects(delta)
	match state:
		State.PLAYING:
			_update_playing(delta)
		State.CLEARING:
			_update_clearing(delta)
		State.PAUSED:
			if Input.is_action_just_pressed(&"pause"):
				state = State.PLAYING
		State.GAME_OVER:
			if Input.is_action_just_pressed(&"restart"):
				new_game()
	queue_redraw()


func _update_playing(delta: float) -> void:
	if Input.is_action_just_pressed(&"pause"):
		state = State.PAUSED
		return
	if Input.is_action_just_pressed(&"restart"):
		new_game()
		return
	if Input.is_action_just_pressed(&"hold"):
		_try_hold()
		if state != State.PLAYING:
			return
	if Input.is_action_just_pressed(&"rotate_cw"):
		_try_rotate(1)
	if Input.is_action_just_pressed(&"rotate_ccw"):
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
	if board.is_empty():
		var center := _board_rect.get_center()
		_add_popup("TAHTA TEMİZ!", center, COLOR_FRAME, 30)
	state = State.PLAYING
	_spawn_next()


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
	_try_move(Vector2i(dir, 0))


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
			return true
	return false


## Yerdeyken hareket/döndürme kilit süresini sıfırlar (sınırlı sayıda).
func _after_player_action() -> void:
	if _is_grounded() and _lock_resets < MAX_LOCK_RESETS:
		_lock_timer = 0.0
		_lock_resets += 1


func _is_grounded() -> bool:
	return piece != null and not board.can_place(piece.local_cells(), piece.position + Vector2i.DOWN)


func _drop_distance() -> int:
	var dist := 0
	while board.can_place(piece.local_cells(), piece.position + Vector2i(0, dist + 1)):
		dist += 1
	return dist


func _hard_drop() -> void:
	var dist := _drop_distance()
	piece.position.y += dist
	scoring.add_hard_drop(dist)
	_shake = maxf(_shake, 4.0)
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


# =============================================================================
# Doğma / kilitlenme
# =============================================================================

func _spawn_next() -> void:
	_spawn(bag.draw())


func _spawn(id: StringName) -> void:
	var def := PieceLibrary.get_def(id)
	if def == null:
		push_error("Bilinmeyen parça: %s" % id)
		_game_over()
		return
	var spawn_x := floori((Board.WIDTH - def.box_size) / 2.0)
	piece = ActivePiece.new(def, Vector2i(spawn_x, Board.HIDDEN_ROWS - 1))
	if not board.can_place(piece.local_cells(), piece.position):
		_game_over()
		return
	_lowest_y = piece.position.y
	# Yer varsa parça hemen bir satır iner ki tamamı görünsün.
	_try_move(Vector2i.DOWN, false)
	_gravity_timer = 0.0
	_lock_timer = 0.0
	_lock_resets = 0


func _lock_piece() -> void:
	var cells := piece.world_cells()
	var data := {"color": piece.def.color, "piece": piece.def.id, "tags": piece.def.tags.duplicate()}
	board.place(piece.local_cells(), piece.position, data)
	hold_used = false

	# Parça tamamen görünmez alanda kilitlendiyse oyun biter.
	var all_hidden := true
	for c in cells:
		if c.y >= Board.HIDDEN_ROWS:
			all_hidden = false
			break
	piece = null
	if all_hidden:
		_game_over()
		return

	var full := board.full_rows()
	var result := scoring.register_lock(full.size())
	if full.is_empty():
		_spawn_next()
		return

	_clearing_rows = full
	_clear_timer = LINE_CLEAR_DELAY
	state = State.CLEARING
	_on_lines_cleared(result, full)


func _on_lines_cleared(result: Dictionary, rows: Array[int]) -> void:
	var lines: int = result["lines"]
	_shake = maxf(_shake, 2.0 + lines * 2.0)
	var center_y := 0.0
	for r in rows:
		center_y += _row_to_screen_y(r)
	center_y = center_y / rows.size() + _cell * 0.5
	var pos := Vector2(_origin.x + Board.WIDTH * _cell * 0.5, center_y)
	var col := COLOR_TEXT if lines < 4 else COLOR_FRAME
	_add_popup("%s  +%d" % [result["label"], result["total"]], pos, col, 18 + lines * 4)
	if result["combo"] > 0:
		_add_popup("Kombo x%d" % result["combo"], pos + Vector2(0, 28), Color("81b29a"), 18)
	if result["level_up"]:
		var level_pos := Vector2(pos.x, _origin.y + 120)
		_add_popup("Seviye %d" % scoring.level, level_pos, Color("3d9ebd"), 28)


func _game_over() -> void:
	piece = null
	_game_over_ms = Time.get_ticks_msec()
	state = State.GAME_OVER
	_shake = 8.0


# =============================================================================
# Efektler
# =============================================================================

func _add_popup(text: String, pos: Vector2, color: Color, size: int) -> void:
	_popups.append({"text": text, "pos": pos, "color": color, "size": size, "t": 1.0})


func _update_effects(delta: float) -> void:
	_shake = maxf(_shake - delta * 30.0, 0.0)
	for p in _popups:
		p["t"] -= delta
		p["pos"] += Vector2(0, -40 * delta)
	_popups = _popups.filter(func(p: Dictionary) -> bool: return p["t"] > 0.0)


# =============================================================================
# Çizim
# =============================================================================

func _draw() -> void:
	var shake_offset := Vector2.ZERO
	if _shake > 0.0:
		shake_offset = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * _shake
	draw_set_transform(shake_offset)

	var well := _board_rect
	draw_rect(well.grow(6), COLOR_FRAME.darkened(0.55))
	draw_rect(well.grow(3), COLOR_FRAME, false, 2.0)
	draw_rect(well, COLOR_WELL)
	_draw_grid(well)
	_draw_locked_cells()
	_draw_clearing_rows()
	if piece != null and state != State.GAME_OVER:
		_draw_ghost()
		_draw_active_piece()

	draw_set_transform(Vector2.ZERO)
	_draw_hold_panel()
	_draw_next_panel()
	_draw_stats()
	_draw_popups()
	_draw_overlay()


func _draw_grid(well: Rect2) -> void:
	for x in range(1, Board.WIDTH):
		var px := well.position.x + x * _cell
		draw_line(Vector2(px, well.position.y), Vector2(px, well.end.y), COLOR_GRID)
	for y in range(1, Board.VISIBLE_HEIGHT):
		var py := well.position.y + y * _cell
		draw_line(Vector2(well.position.x, py), Vector2(well.end.x, py), COLOR_GRID)


func _draw_locked_cells() -> void:
	for y in range(Board.HIDDEN_ROWS, Board.HEIGHT):
		for x in range(Board.WIDTH):
			var cell: Variant = board.get_cell(x, y)
			if cell != null:
				_draw_block(_cell_to_screen(Vector2i(x, y)), _cell, cell["color"])


func _draw_clearing_rows() -> void:
	if _clearing_rows.is_empty():
		return
	var k := clampf(_clear_timer / LINE_CLEAR_DELAY, 0.0, 1.0)
	for r in _clearing_rows:
		var rect := Rect2(Vector2(_origin.x, _row_to_screen_y(r)), Vector2(Board.WIDTH * _cell, _cell))
		# Satır önce beyaz parlar, sonra ortadan daralarak kaybolur.
		var shrink := (1.0 - k) * rect.size.x * 0.5
		draw_rect(rect.grow_individual(-shrink, 0, -shrink, 0), Color(1, 1, 1, 0.35 + 0.6 * k))


func _draw_ghost() -> void:
	var dist := _drop_distance()
	if dist == 0:
		return
	var color := piece.def.color
	for c in piece.world_cells():
		var p := c + Vector2i(0, dist)
		if p.y < Board.HIDDEN_ROWS:
			continue
		var rect := Rect2(_cell_to_screen(p), Vector2(_cell, _cell)).grow(-2)
		draw_rect(rect, Color(color, 0.12))
		draw_rect(rect, Color(color, 0.55), false, 2.0)


func _draw_active_piece() -> void:
	# Kilitlenmeye yaklaştıkça parça hafifçe solar: oyuncuya görsel ipucu.
	var lock_k := 0.0
	if _is_grounded():
		lock_k = clampf(_lock_timer / LOCK_DELAY, 0.0, 1.0)
	var color := piece.def.color.lerp(Color.WHITE, lock_k * 0.35)
	for c in piece.world_cells():
		if c.y >= Board.HIDDEN_ROWS:
			_draw_block(_cell_to_screen(c), _cell, color)


## Çini hissi veren basit bir blok: koyu kenar, ana renk, üstte parlak şerit.
func _draw_block(pos: Vector2, size: float, color: Color) -> void:
	var outer := Rect2(pos, Vector2(size, size)).grow(-1)
	draw_rect(outer, color.darkened(0.35))
	var inner := outer.grow(-maxf(2.0, size * 0.1))
	draw_rect(inner, color)
	var shine := Rect2(inner.position, Vector2(inner.size.x, inner.size.y * 0.22))
	draw_rect(shine, color.lightened(0.3))
	var dot := inner.get_center()
	draw_circle(dot, size * 0.08, color.darkened(0.2))


func _draw_piece_preview(id: StringName, center: Vector2, cell_size: float, dim := false) -> void:
	var def := PieceLibrary.get_def(id)
	if def == null:
		return
	var cells := def.get_cells(0)
	var min_c := Vector2i(99, 99)
	var max_c := Vector2i(-99, -99)
	for c in cells:
		min_c = min_c.min(c)
		max_c = max_c.max(c)
	var size := Vector2(max_c - min_c + Vector2i.ONE) * cell_size
	var origin := center - size * 0.5
	var color := def.color.darkened(0.5) if dim else def.color
	for c in cells:
		_draw_block(origin + Vector2(c - min_c) * cell_size, cell_size, color)


func _draw_panel(rect: Rect2, title: String) -> void:
	draw_rect(rect, COLOR_WELL)
	draw_rect(rect, COLOR_FRAME.darkened(0.3), false, 2.0)
	_text(title, rect.position + Vector2(0, -8), 16, COLOR_TEXT_DIM, rect.size.x)


func _draw_hold_panel() -> void:
	if not hold_enabled:
		return
	var rect := _hold_rect
	_draw_panel(rect, "TUT" if _touch_ui else "TUT  [C]")
	if hold_id != &"":
		_draw_piece_preview(hold_id, rect.get_center(), _preview_cell(), hold_used)


func _draw_next_panel() -> void:
	var rect := _next_rect
	_draw_panel(rect, "SIRADAKİ")
	var ids := bag.peek(NEXT_COUNT)
	var slot := rect.size.y / NEXT_COUNT
	for i in range(ids.size()):
		var center := Vector2(rect.get_center().x, rect.position.y + slot * (i + 0.5))
		_draw_piece_preview(ids[i], center, _preview_cell() if i == 0 else _preview_cell() * 0.8)


func _draw_stats() -> void:
	var x := _stats_pos.x
	var y := _stats_pos.y
	var rows := [
		["SKOR", str(scoring.score)],
		["SEVİYE", str(scoring.level)],
		["SATIR", str(scoring.lines)],
		["KOMBO", str(maxi(scoring.combo, 0))],
	]
	for row in rows:
		_text(row[0], Vector2(x, y), 16, COLOR_TEXT_DIM, _side_w)
		_text(row[1], Vector2(x, y + 34), 30, COLOR_TEXT, _side_w)
		y += 80

	if _touch_ui:
		return
	var help_y := _bottom_rect.position.y + 26
	var w := _bottom_rect.size.x
	var bx := _bottom_rect.position.x
	_text("←→ hareket    ↑/X döndür    Z ters döndür", Vector2(bx, help_y), 18, COLOR_TEXT_DIM, w)
	_text("↓ yumuşak    SPACE bırak    C tut    P duraklat", Vector2(bx, help_y + 30), 18,
			COLOR_TEXT_DIM, w)


## Önizleme (tut / sıradaki) kare boyutu, yan sütun genişliğine göre.
func _preview_cell() -> float:
	return floorf(_side_w / 6.0)


func _draw_popups() -> void:
	for p in _popups:
		var alpha := clampf(p["t"] / 0.4, 0.0, 1.0)
		var c: Color = p["color"]
		var w := _board_rect.size.x + 80.0
		var pos: Vector2 = p["pos"]
		_text(p["text"], pos - Vector2(w * 0.5, 0), p["size"], Color(c, alpha), w, true)


func _draw_overlay() -> void:
	if state != State.PAUSED and state != State.GAME_OVER:
		return
	var screen := get_viewport_rect()
	draw_rect(screen, Color(0, 0, 0, 0.6))
	var cy := screen.size.y * 0.5
	if state == State.PAUSED:
		_text("DURAKLATILDI", Vector2(0, cy), 40, COLOR_TEXT, screen.size.x, true)
		var resume := "Devam için dokun" if _touch_ui else "Devam için P / ESC"
		_text(resume, Vector2(0, cy + 40), 18, COLOR_TEXT_DIM, screen.size.x)
	else:
		_text("OYUN BİTTİ", Vector2(0, cy - 20), 48, COLOR_FRAME, screen.size.x, true)
		_text("Skor: %d" % scoring.score, Vector2(0, cy + 25), 26, COLOR_TEXT, screen.size.x)
		var again := "Yeniden başlamak için dokun" if _touch_ui else "Yeniden başlamak için R"
		_text(again, Vector2(0, cy + 65), 18, COLOR_TEXT_DIM, screen.size.x)


## Ortalanmış metin. `outline` true ise okunurluk için koyu kontur çizilir.
func _text(
		text: String, pos: Vector2, size: int, color: Color, width: float,
		outline := false) -> void:
	if outline:
		draw_string_outline(_font, pos, text, HORIZONTAL_ALIGNMENT_CENTER, width, size, 6,
				Color(0, 0, 0, color.a * 0.8))
	draw_string(_font, pos, text, HORIZONTAL_ALIGNMENT_CENTER, width, size, color)


func _cell_to_screen(p: Vector2i) -> Vector2:
	return Vector2(_origin.x + p.x * _cell, _row_to_screen_y(p.y))


func _row_to_screen_y(row: int) -> float:
	return _origin.y + (row - Board.HIDDEN_ROWS) * _cell


# =============================================================================
# Dokunmatik ve sistem olayları
# =============================================================================

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if state == State.PLAYING:
			state = State.PAUSED
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		# Android geri tuşu: önce duraklat, duraklatılmışken çık.
		if state == State.PAUSED:
			get_tree().quit()
		elif state == State.PLAYING:
			state = State.PAUSED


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
		# Oyun sırasında kaydırma hareketleri sadece tahtanın üstünde geçerli;
		# böylece düğmelere basmak yanlışlıkla döndürme yapmaz.
		if state == State.PLAYING and not _board_rect.grow(_cell).has_point(e.position):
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
	match state:
		State.GAME_OVER:
			# Oyun biter bitmez gelen panik dokunuşları yeniden başlatmasın.
			if is_tap and Time.get_ticks_msec() - _game_over_ms > 600:
				new_game()
			return
		State.PAUSED:
			if is_tap:
				state = State.PLAYING
			return
		State.CLEARING:
			return
	if piece == null:
		return
	if is_tap:
		var right_half := e.position.x >= get_viewport_rect().size.x * 0.5
		_try_rotate(1 if right_half else -1)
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


# =============================================================================
# Giriş
# =============================================================================

## Tuş atamalarını koddan kuruyoruz; project.godot'yu elle düzenlemeye gerek yok.
## Editörde Proje Ayarları > Giriş Haritası'ndan aynı isimle eylem tanımlarsan
## o öncelikli olur.
func _setup_input() -> void:
	for action: StringName in KEYMAP:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		for key: Key in KEYMAP[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = key
			InputMap.action_add_event(action, ev)
