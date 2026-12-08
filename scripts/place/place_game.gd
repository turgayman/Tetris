extends Node2D
## Yerleştirme modu: 8×8 tahtaya alttaki üç parçayı sürükleyip bırak. Dolan
## satır ve sütunlar kırılarak silinir. Art arda silmek kombo serisi yapar
## (3 hamle silmeden geçerse seri biter). Hiçbir parça sığmazsa oyun biter.

enum State { PLAYING, PAUSED, GAME_OVER }

const MENU_SCENE := "res://scenes/menu.tscn"
const LIFT := 110.0  ## Sürüklenen parça parmağın bu kadar üstünde durur
const TRAY_CELL := 30.0
const STREAK_MOVES := 3  ## Silmeden bu kadar hamle geçerse kombo biter
const PERFECT_BONUS := 1000
const VANISH_STEP := 0.025  ## Dalga etkisi: uzaklık başına gecikme

var board := PlaceBoard.new()
var hand: Array[Dictionary] = []  # {shape, color, used}
var score := 0
var streak := 0
var moves_since_clear := 0
var state: State = State.PLAYING
var rng := RandomNumberGenerator.new()

var _cell := 80.0
var _board_pos := Vector2.ZERO
var _hud_rect := Rect2()
var _pause_rect := Rect2()
var _slots: Array[Rect2] = []
var _drag_slot := -1
var _drag_pos := Vector2.ZERO
var _drag_k := 0.0  # 0: tepsi boyutu, 1: tahta boyutu
var _vanish: Array[Dictionary] = []  # {pos, color, t}
var _score_shown := 0.0
var _time := 0.0
var _shake := 0.0
var _record := false
var _panel_box: StyleBoxTexture
var _well_box: StyleBoxTexture
var _fx: FxLayer
var _overlay: CanvasLayer


func _ready() -> void:
	InputSetup.ensure()
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_panel_box = Art.box(Art.UI_PANEL, 40.0, 0.0)
	_well_box = Art.box(Art.UI_WELL, 30.0, 0.0)
	_fx = FxLayer.new()
	add_child(_fx)
	_overlay = GameOverlay.new()
	add_child(_overlay)
	get_viewport().size_changed.connect(_layout)
	_layout()
	rng.randomize()
	new_game()
	Audio.play_music(&"game")


func new_game() -> void:
	board.reset()
	score = 0
	streak = 0
	moves_since_clear = 0
	_score_shown = 0.0
	_vanish.clear()
	_drag_slot = -1
	_record = false
	state = State.PLAYING
	_overlay.close()
	_deal()


func _layout() -> void:
	var size := get_viewport_rect().size
	var top := 64.0
	_hud_rect = Rect2(24, top, size.x - 48, 132)
	_pause_rect = Rect2(_hud_rect.end.x - 92, _hud_rect.position.y + 30, 72, 72)
	var tray_h := 230.0
	var avail_h := size.y - _hud_rect.end.y - 40 - tray_h - 60
	_cell = floorf(minf((size.x - 72) / PlaceBoard.SIZE, avail_h / PlaceBoard.SIZE))
	var board_size := _cell * PlaceBoard.SIZE
	# Uzun ekranlarda boş kalan yeri tahta ile tepsinin arasına ve üstüne paylaştır.
	var spare := maxf(size.y - (_hud_rect.end.y + 40 + board_size + 44 + tray_h + 40), 0.0)
	_board_pos = Vector2(floorf((size.x - board_size) * 0.5),
			_hud_rect.end.y + 40 + floorf(spare * 0.4))
	var tray_y := _board_pos.y + board_size + 44 + floorf(spare * 0.25)
	var slot_w := (size.x - 48 - 24) / 3.0
	_slots.clear()
	for i in range(3):
		_slots.append(Rect2(24 + i * (slot_w + 12), tray_y, slot_w,
				minf(tray_h, size.y - tray_y - 30)))


func _deal() -> void:
	hand.clear()
	for h in PlaceShapes.deal(rng, board):
		h["used"] = false
		hand.append(h)
	for i in range(hand.size()):
		_fx.sparkle(_slots[i].get_center(), Color("ffe08a"), 6, 140.0, 0.6)
	_check_game_over()


# =============================================================================
# Döngü
# =============================================================================

func _process(delta: float) -> void:
	_time += delta
	_shake = maxf(_shake - delta * 30.0, 0.0)
	_drag_k = move_toward(_drag_k, 1.0 if _drag_slot >= 0 else 0.0, delta * 8.0)
	for v in _vanish:
		v["t"] += delta
	_vanish = _vanish.filter(func(v: Dictionary) -> bool: return v["t"] < 0.18)
	_score_shown = lerpf(_score_shown, score, clampf(delta * 9.0, 0.0, 1.0))
	if absf(score - _score_shown) < 1.0:
		_score_shown = score
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if state == State.PLAYING:
			pause()
		elif state == State.PAUSED:
			resume()
		elif state == State.GAME_OVER:
			go_to_menu.call_deferred()
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT and state == State.PLAYING:
		pause()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"pause"):
		if state == State.PLAYING:
			pause()
		elif state == State.PAUSED:
			resume()
		get_viewport().set_input_as_handled()


func _input(event: InputEvent) -> void:
	if state != State.PLAYING:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			press(event.position)
		else:
			release(event.position)
	elif event is InputEventMouseMotion and _drag_slot >= 0:
		_drag_pos = event.position


## Dokunma başladı: tepsideki bir parçayı al ya da duraklat.
func press(pos: Vector2) -> void:
	if _pause_rect.grow(10).has_point(pos):
		pause()
		return
	for i in range(_slots.size()):
		if i < hand.size() and not hand[i]["used"] and _slots[i].grow(8).has_point(pos):
			_drag_slot = i
			_drag_pos = pos
			_drag_k = 0.0
			Audio.play(&"pick")
			return


## Dokunma bitti: geçerli bir yerdeyse parçayı koy.
func release(pos: Vector2) -> void:
	if _drag_slot < 0:
		return
	_drag_pos = pos
	var slot := _drag_slot
	_drag_slot = -1
	var origin := drop_origin(slot, pos)
	var shape := PlaceShapes.cells_of(hand[slot]["shape"])
	if board.can_place(shape, origin):
		place_piece(slot, origin)
	else:
		Audio.play(&"error")


## Sürüklenen parçanın tahtada oturacağı sol üst kare.
func drop_origin(slot: int, finger: Vector2) -> Vector2i:
	var size := PlaceShapes.size_of(hand[slot]["shape"])
	var top_left := finger - Vector2(size.x * _cell * 0.5, size.y * _cell + LIFT)
	var rel := (top_left - _board_pos) / _cell
	return Vector2i(roundi(rel.x), roundi(rel.y))


## Parçayı tahtaya koyar, puanlar ve silinen çizgileri kırar.
func place_piece(slot: int, origin: Vector2i) -> void:
	var piece: Dictionary = hand[slot]
	var shape := PlaceShapes.cells_of(piece["shape"])
	var color: Color = piece["color"]
	var lines := board.lines_after(shape, origin)
	board.place(shape, origin, color)
	piece["used"] = true
	var gained := shape.size()
	Audio.play(&"place")
	SaveData.vibrate(12)
	var center := Vector2.ZERO
	for c in shape:
		center += _cell_center(origin + c)
		_fx.sparkle(_cell_center(origin + c), Color(1, 1, 1, 0.7), 2, 80.0, 0.4)
	center /= shape.size()

	var rows: Array[int] = lines["rows"]
	var cols: Array[int] = lines["cols"]
	var count := rows.size() + cols.size()
	if count > 0:
		streak += 1
		moves_since_clear = 0
		var mult := 1.0 + 0.5 * (streak - 1)
		var pts := roundi(PlaceShapes.clear_points(count) * mult)
		gained += pts
		_break_lines(rows, cols, center)
		if board.is_empty():
			gained += PERFECT_BONUS
			_fx.banner("TAHTA TEMİZ!", _board_center(), Color("ffd25e"), 62, "+%d" % PERFECT_BONUS)
			_fx.confetti(Rect2(Vector2.ZERO, get_viewport_rect().size), 100)
		elif streak >= 2:
			var col := Color("5fd0c8") if streak < 5 else Color("ff9a3c")
			_fx.banner("KOMBO %d" % streak, _board_center(), col, 58 + mini(streak, 8) * 3,
					_praise_word(count))
			Audio.play(&"combo", 1.0 + 0.05 * mini(streak, 10))
		elif count >= 2:
			_fx.banner(_praise_word(count), _board_center(), Color("ffd25e"), 60)
		_fx.popup("+%d" % pts, center + Vector2(0, -_cell * 0.6), Color("ffd25e"), 40)
	else:
		moves_since_clear += 1
		if moves_since_clear >= STREAK_MOVES:
			streak = 0
		_fx.popup("+%d" % gained, center, Color("fff4dc"), 26)
	score += gained

	var all_used := true
	for h in hand:
		if not h["used"]:
			all_used = false
	if all_used:
		_deal()
	else:
		_check_game_over()


func _praise_word(lines: int) -> String:
	return ["", "", "GÜZEL!", "HARİKA!", "MUHTEŞEM!", "İNANILMAZ!"][mini(lines, 5)]


## Silinen kareler, konulan parçadan uzaklaştıkça sırayla kırılır (dalga).
func _break_lines(rows: Array[int], cols: Array[int], from: Vector2) -> void:
	var size := _cell * PlaceBoard.SIZE
	for r in rows:
		_fx.flash_rect(Rect2(_board_pos + Vector2(0, r * _cell), Vector2(size, _cell)))
	for c in cols:
		_fx.flash_rect(Rect2(_board_pos + Vector2(c * _cell, 0), Vector2(_cell, size)))
	var removed := board.clear_lines(rows, cols)
	for item in removed:
		var p: Vector2i = item["pos"]
		var pos := _cell_center(p)
		var delay := pos.distance_to(from) / _cell * VANISH_STEP
		_vanish.append({"pos": p, "color": item["color"], "t": -delay})
		var color: Color = item["color"]
		get_tree().create_timer(delay).timeout.connect(func() -> void:
			_fx.shatter(pos, _cell, color, 8)
		)
	_shake = minf(4.0 + (rows.size() + cols.size()) * 3.0, 16.0) if SaveData.shake_enabled \
			else 0.0
	Audio.play(&"shatter", 1.0 + 0.04 * (rows.size() + cols.size()))
	SaveData.vibrate(30 + (rows.size() + cols.size()) * 10)


## Eldeki kullanılmamış parçaların hiçbiri sığmıyorsa oyun biter.
func _check_game_over() -> void:
	for h in hand:
		if not h["used"] and board.fits_anywhere(PlaceShapes.cells_of(h["shape"])):
			return
	state = State.GAME_OVER
	_drag_slot = -1
	_record = SaveData.submit_place_score(score)
	Audio.play(&"gameover")
	var info := "Skor: %d\nEn iyi: %d" % [score, SaveData.place_best]
	_overlay.show_panel("HAMLE KALMADI", Color("ff9a6b"), info,
			"YENİ REKOR!" if _record else "",
			[["TEKRAR OYNA", new_game], ["ANA MENÜ", go_to_menu]])


func pause() -> void:
	if state != State.PLAYING:
		return
	state = State.PAUSED
	_drag_slot = -1
	_overlay.show_panel("DURAKLATILDI", UiTheme.TEXT, "", "",
			[["DEVAM", resume], ["YENİDEN BAŞLA", new_game], ["ANA MENÜ", go_to_menu]], 0.0)


func resume() -> void:
	if state != State.PAUSED:
		return
	state = State.PLAYING
	_overlay.close()


func go_to_menu() -> void:
	get_tree().change_scene_to_file(MENU_SCENE)


# =============================================================================
# Çizim
# =============================================================================

func _cell_center(p: Vector2i) -> Vector2:
	return _board_pos + (Vector2(p) + Vector2(0.5, 0.5)) * _cell


func _board_center() -> Vector2:
	return _board_pos + Vector2.ONE * _cell * PlaceBoard.SIZE * 0.5


func _draw() -> void:
	var view := get_viewport_rect().size
	draw_texture_rect(Art.WOOD_DARK, Rect2(Vector2.ZERO, view), true)
	var shake := Vector2.ZERO
	if _shake > 0.0:
		shake = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * _shake
	_fx.position = shake
	_draw_hud()
	draw_set_transform(shake)
	var size := _cell * PlaceBoard.SIZE
	var board_rect := Rect2(_board_pos, Vector2(size, size))
	draw_style_box(_panel_box, board_rect.grow(16))
	draw_style_box(_well_box, board_rect.grow(4))
	for y in range(PlaceBoard.SIZE):
		for x in range(PlaceBoard.SIZE):
			var r := Rect2(_board_pos + Vector2(x, y) * _cell, Vector2(_cell, _cell))
			draw_rect(r.grow(-3), Color(0, 0, 0, 0.22))
	var preview := _preview()
	var highlight := {}
	for p in preview.get("lines_cells", []):
		highlight[p] = true
	for y in range(PlaceBoard.SIZE):
		for x in range(PlaceBoard.SIZE):
			var cell: Variant = board.get_cell(x, y)
			if cell == null:
				continue
			var color: Color = cell["color"]
			if highlight.has(Vector2i(x, y)):
				color = preview["color"].lightened(0.15 + 0.1 * sin(_time * 12.0))
			BlockPainter.draw_block(self, _board_pos + Vector2(x, y) * _cell, _cell, color)
	for p in preview.get("cells", []):
		BlockPainter.draw_ghost(self, _board_pos + Vector2(p) * _cell, _cell, preview["color"])
	for v in _vanish:
		_draw_vanish(v)
	draw_set_transform(Vector2.ZERO)
	_draw_tray()


## Parça sürüklenirken geçerli yerdeyse gölgesi ve dolacak çizgiler.
func _preview() -> Dictionary:
	if _drag_slot < 0:
		return {}
	var piece: Dictionary = hand[_drag_slot]
	var shape := PlaceShapes.cells_of(piece["shape"])
	var origin := drop_origin(_drag_slot, _drag_pos)
	if not board.can_place(shape, origin):
		return {}
	var cells: Array[Vector2i] = []
	for c in shape:
		cells.append(origin + c)
	var lines := board.lines_after(shape, origin)
	var line_cells: Array[Vector2i] = []
	for r in lines["rows"]:
		for x in range(PlaceBoard.SIZE):
			line_cells.append(Vector2i(x, r))
	for c in lines["cols"]:
		for y in range(PlaceBoard.SIZE):
			line_cells.append(Vector2i(c, y))
	return {"cells": cells, "lines_cells": line_cells, "color": piece["color"]}


func _draw_vanish(v: Dictionary) -> void:
	var t: float = v["t"]
	var pos: Vector2 = _board_pos + Vector2(v["pos"]) * _cell
	if t < 0.0:
		# Sırası gelene kadar beyazlaşarak bekler.
		var glow := clampf(1.0 + t * 4.0, 0.0, 1.0)
		BlockPainter.draw_block(self, pos, _cell, (v["color"] as Color).lerp(Color.WHITE, glow * 0.6))
		return
	var k := 1.0 - t / 0.18
	var s := _cell * (0.6 + 0.4 * k)
	BlockPainter.draw_block(self, pos + Vector2.ONE * (_cell - s) * 0.5, s,
			Color(Color.WHITE, k))


func _draw_tray() -> void:
	for i in range(_slots.size()):
		var rect := _slots[i]
		draw_style_box(_well_box, rect)
		if i >= hand.size() or hand[i]["used"] or i == _drag_slot:
			continue
		var piece: Dictionary = hand[i]
		var shape := PlaceShapes.cells_of(piece["shape"])
		var fits := board.fits_anywhere(shape)
		var color: Color = piece["color"]
		if not fits:
			color = Color(color.darkened(0.45), 0.6)
		_draw_shape(shape, rect.get_center(), _tray_cell(piece["shape"], rect), color)
	if _drag_slot >= 0:
		var piece: Dictionary = hand[_drag_slot]
		var shape := PlaceShapes.cells_of(piece["shape"])
		var size := PlaceShapes.size_of(piece["shape"])
		var cell := lerpf(_tray_cell(piece["shape"], _slots[_drag_slot]), _cell * 0.92, _drag_k)
		var center := _drag_pos - Vector2(0, size.y * _cell * 0.5 + LIFT) * _drag_k
		# Gölge
		_draw_shape(shape, center + Vector2(6, 10), cell, Color(0, 0, 0, 0.35))
		_draw_shape(shape, center, cell, piece["color"])


func _tray_cell(shape_index: int, rect: Rect2) -> float:
	var size := PlaceShapes.size_of(shape_index)
	return minf(TRAY_CELL * 1.25, minf(rect.size.x * 0.85 / size.x, rect.size.y * 0.8 / size.y))


func _draw_shape(shape: Array[Vector2i], center: Vector2, cell: float, color: Color) -> void:
	var m := Vector2i.ZERO
	for c in shape:
		m = m.max(c + Vector2i.ONE)
	var origin := center - Vector2(m) * cell * 0.5
	for c in shape:
		if color.r == 0.0 and color.g == 0.0 and color.b == 0.0:
			draw_rect(Rect2(origin + Vector2(c) * cell, Vector2(cell, cell)).grow(-2), color)
		else:
			BlockPainter.draw_block(self, origin + Vector2(c) * cell, cell, color)


func _draw_hud() -> void:
	draw_style_box(_panel_box, _hud_rect)
	var font := Art.FONT_BOLD
	var outline := UiTheme.OUTLINE
	var w := _hud_rect.size.x
	var x := _hud_rect.position.x
	var y := _hud_rect.position.y
	_text(font, "SKOR", Vector2(x, y + 40), 22, UiTheme.TEXT_DIM, w, outline)
	_text(font, str(roundi(_score_shown)), Vector2(x, y + 98), 58, UiTheme.TEXT, w, outline)
	# Sol: en iyi skor
	draw_texture_rect(Art.STAR, Rect2(x + 22, y + 34, 40, 40), false, Color("ffd25e"))
	_text(font, str(maxi(SaveData.place_best, score)), Vector2(x + 66, y + 66), 26,
			Color("ffd25e"), 120, outline, HORIZONTAL_ALIGNMENT_LEFT)
	_text(font, "EN İYİ", Vector2(x + 24, y + 104), 17, UiTheme.TEXT_DIM, 120, outline,
			HORIZONTAL_ALIGNMENT_LEFT)
	# Kombo serisi: kalan hamle noktaları
	if streak > 0:
		var cx := x + w * 0.5
		var left := STREAK_MOVES - moves_since_clear
		for i in range(STREAK_MOVES):
			var c := Color("5fd0c8") if i < left else Color(0, 0, 0, 0.35)
			draw_circle(Vector2(cx - 24 + i * 24, y + 122), 7, c)
		_text(font, "x%d" % streak, Vector2(cx + 40, y + 129), 20, Color("5fd0c8"), 60, outline,
				HORIZONTAL_ALIGNMENT_LEFT)
	# Sağ: duraklat düğmesi
	var b := Art.button_box(Art.UI_BTN)
	draw_style_box(b, _pause_rect)
	var pc := _pause_rect.get_center() + Vector2(0, -3)
	for dx in [-10.0, 4.0]:
		draw_rect(Rect2(pc + Vector2(dx, -13), Vector2(8, 26)), Color(UiTheme.OUTLINE, 0.7))
		draw_rect(Rect2(pc + Vector2(dx, -15), Vector2(7, 26)), UiTheme.TEXT)


func _text(font: Font, text: String, pos: Vector2, size: int, color: Color, width: float,
		outline: Color, align := HORIZONTAL_ALIGNMENT_CENTER) -> void:
	draw_string_outline(font, pos, text, align, width, size, maxi(4, size / 5), outline)
	draw_string(font, pos, text, align, width, size, color)
