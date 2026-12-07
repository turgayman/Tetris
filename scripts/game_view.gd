class_name GameView
extends Node2D
## Oyun sahnesinin tüm çizimi: tahta, parçalar, yan paneller, üst bilgi,
## tılsım rozetleri, puan yazıları ve parçacıklar. Durumu `game`'den okur,
## hiçbir oyun kuralını değiştirmez.

const COLOR_WELL := Color("1b1d2a")
const COLOR_GRID := Color(1, 1, 1, 0.04)
const COLOR_FRAME := Color("c9a227")
const COLOR_TEXT := Color("f4ecd8")
const COLOR_TEXT_DIM := Color("8d8a9e")
const COLOR_DANGER := Color("e05f5f")
const MAX_PARTICLES := 400
const NEXT_SLOTS := 3

var game: Node2D  ## scripts/game.gd

var _font: Font
var _shake := 0.0
var _popups: Array = []
var _particles: Array = []
var _perk_flash: Dictionary = {}  # perk id -> kalan parlama süresi
var _time := 0.0


func _ready() -> void:
	_font = ThemeDB.fallback_font


func clear_effects() -> void:
	_popups.clear()
	_particles.clear()
	_perk_flash.clear()


# =============================================================================
# Efektler
# =============================================================================

func add_shake(amount: float) -> void:
	if SaveData.shake_enabled:
		_shake = maxf(_shake, amount)


func add_popup(text: String, pos: Vector2, color: Color, size: int) -> void:
	_popups.append({"text": text, "pos": pos, "color": color, "size": size, "t": 1.1})


func flash_perk(id: StringName) -> void:
	if id != &"":
		_perk_flash[id] = 0.8


## Silinen satırlardaki her bloktan kırıntılar saçar.
func burst_rows(rows: Array[int]) -> void:
	for r in rows:
		for x in range(Board.WIDTH):
			var cell: Variant = game.board.get_cell(x, r)
			if cell != null:
				burst_cell(Vector2i(x, r), cell["color"], 3)


func burst_cell(p: Vector2i, color: Color, count := 5) -> void:
	var cell: float = game._cell
	var center: Vector2 = game._cell_to_screen(p) + Vector2(cell, cell) * 0.5
	for _i in range(count):
		if _particles.size() >= MAX_PARTICLES:
			return
		_particles.append({
			"pos": center + Vector2(randf_range(-0.3, 0.3), randf_range(-0.3, 0.3)) * cell,
			"vel": Vector2(randf_range(-260, 260), randf_range(-420, -80)),
			"color": color,
			"size": randf_range(0.18, 0.34) * cell,
			"t": randf_range(0.5, 0.9),
			"spin": randf_range(-8, 8),
			"angle": randf_range(0, TAU),
		})


func update_effects(delta: float) -> void:
	_time += delta
	_shake = maxf(_shake - delta * 30.0, 0.0)
	for p in _popups:
		p["t"] -= delta
		p["pos"] += Vector2(0, -40 * delta)
	_popups = _popups.filter(func(p: Dictionary) -> bool: return p["t"] > 0.0)
	for p in _particles:
		p["t"] -= delta
		p["vel"] += Vector2(0, 1400 * delta)
		p["pos"] += p["vel"] * delta
		p["angle"] += p["spin"] * delta
	_particles = _particles.filter(func(p: Dictionary) -> bool: return p["t"] > 0.0)
	for id in _perk_flash.keys():
		_perk_flash[id] -= delta
		if _perk_flash[id] <= 0.0:
			_perk_flash.erase(id)


# =============================================================================
# Çizim
# =============================================================================

func _draw() -> void:
	var shake_offset := Vector2.ZERO
	if _shake > 0.0:
		shake_offset = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * _shake
	draw_set_transform(shake_offset)

	var well: Rect2 = game._board_rect
	var frame_color := COLOR_FRAME
	if game.run_mode and game.boss != &"":
		frame_color = Color("c94c6d")  # Patron bölümünde kırmızı çerçeve
	draw_rect(well.grow(6), frame_color.darkened(0.55))
	draw_rect(well.grow(3), frame_color, false, 2.0)
	draw_rect(well, COLOR_WELL)
	_draw_grid(well)
	_draw_locked_cells()
	_draw_clearing_rows()
	if game.piece != null and game.state != game.State.GAME_OVER:
		if SaveData.ghost_enabled:
			_draw_ghost()
		_draw_active_piece()
	_draw_particles()

	draw_set_transform(Vector2.ZERO)
	_draw_top_bar()
	_draw_hold_panel()
	_draw_next_panel()
	if game.run_mode:
		_draw_run_stats()
		_draw_perk_badges()
	else:
		_draw_classic_stats()
	_draw_help()
	_draw_popups()


func _draw_grid(well: Rect2) -> void:
	var cell: float = game._cell
	for x in range(1, Board.WIDTH):
		var px := well.position.x + x * cell
		draw_line(Vector2(px, well.position.y), Vector2(px, well.end.y), COLOR_GRID)
	for y in range(1, Board.VISIBLE_HEIGHT):
		var py := well.position.y + y * cell
		draw_line(Vector2(well.position.x, py), Vector2(well.end.x, py), COLOR_GRID)


func _draw_locked_cells() -> void:
	for y in range(Board.HIDDEN_ROWS, Board.HEIGHT):
		for x in range(Board.WIDTH):
			var cell: Variant = game.board.get_cell(x, y)
			if cell != null:
				BlockPainter.draw_block(self, game._cell_to_screen(Vector2i(x, y)), game._cell,
						cell["color"], cell.get("tags", []))


func _draw_clearing_rows() -> void:
	if game._clearing_rows.is_empty():
		return
	var k: float = game.clear_progress()
	var cell: float = game._cell
	for r in game._clearing_rows:
		var rect := Rect2(Vector2(game._origin.x, game._row_to_screen_y(r)),
				Vector2(Board.WIDTH * cell, cell))
		# Satır önce beyaz parlar, sonra ortadan daralarak kaybolur.
		var shrink := (1.0 - k) * rect.size.x * 0.5
		draw_rect(rect.grow_individual(-shrink, 0, -shrink, 0), Color(1, 1, 1, 0.35 + 0.6 * k))


func _draw_ghost() -> void:
	var dist: int = game.drop_distance()
	if dist == 0:
		return
	var color: Color = game.piece.def.color
	for c in game.piece.world_cells():
		var p: Vector2i = c + Vector2i(0, dist)
		if p.y < Board.HIDDEN_ROWS:
			continue
		var rect := Rect2(game._cell_to_screen(p), Vector2(game._cell, game._cell)).grow(-2)
		draw_rect(rect, Color(color, 0.12))
		draw_rect(rect, Color(color, 0.55), false, 2.0)


func _draw_active_piece() -> void:
	# Kilitlenmeye yaklaştıkça parça hafifçe solar: oyuncuya görsel ipucu.
	var lock_k: float = game.lock_progress() if game.is_grounded() else 0.0
	var def: PieceDef = game.piece.def
	var color := def.color.lerp(Color.WHITE, lock_k * 0.35)
	for c in game.piece.world_cells():
		if c.y >= Board.HIDDEN_ROWS:
			BlockPainter.draw_block(self, game._cell_to_screen(c), game._cell, color, def.tags)


func _draw_particles() -> void:
	for p in _particles:
		var a := clampf(p["t"] / 0.4, 0.0, 1.0)
		var s: float = p["size"]
		draw_set_transform(p["pos"], p["angle"])
		draw_rect(Rect2(-s * 0.5, -s * 0.5, s, s), Color(p["color"], a))
	draw_set_transform(Vector2.ZERO)


## En üstte: macerada kat/bölüm/patron adı, klasikte mod adı.
func _draw_top_bar() -> void:
	var w := get_viewport_rect().size.x
	var y: float = game._origin.y - 14.0
	if not game.run_mode:
		_text("KLASİK", Vector2(0, y), 20, COLOR_TEXT_DIM, w)
		return
	var title := "KAT %d · %s" % [game.round_floor, game.round_name.to_upper()]
	if game.boss != &"":
		var b := BossDB.get_boss(game.boss)
		title = "KAT %d · PATRON: %s" % [game.round_floor, String(b["name"]).to_upper()]
		_text(title, Vector2(0, y - 22), 20, Color("e07a5f"), w, true)
		_text(b["desc"], Vector2(0, y), 15, COLOR_TEXT_DIM, w)
	else:
		_text(title, Vector2(0, y), 20, COLOR_TEXT, w, true)


func _draw_panel(rect: Rect2, title: String) -> void:
	draw_rect(rect, COLOR_WELL)
	draw_rect(rect, COLOR_FRAME.darkened(0.3), false, 2.0)
	_text(title, rect.position + Vector2(0, -8), 16, COLOR_TEXT_DIM, rect.size.x)


func _draw_hold_panel() -> void:
	var rect: Rect2 = game._hold_rect
	_draw_panel(rect, "TUT" if game._touch_ui else "TUT  [C]")
	if not game.hold_enabled:
		_text("KİLİTLİ", Vector2(rect.position.x, rect.get_center().y + 6), 18,
				Color("c94c6d"), rect.size.x)
		return
	if game.hold_id != &"":
		_draw_piece_preview(game.hold_id, rect.get_center(), _preview_cell(), game.hold_used)


func _draw_next_panel() -> void:
	var rect: Rect2 = game._next_rect
	_draw_panel(rect, "SIRADAKİ")
	var count: int = game.next_count
	if count <= 0:
		_text("SİS", Vector2(rect.position.x, rect.get_center().y + 8), 26, COLOR_TEXT_DIM,
				rect.size.x)
		return
	var ids: Array[StringName] = game.bag.peek(count)
	var slot := rect.size.y / NEXT_SLOTS
	for i in range(mini(ids.size(), NEXT_SLOTS)):
		var center := Vector2(rect.get_center().x, rect.position.y + slot * (i + 0.5))
		_draw_piece_preview(ids[i], center, _preview_cell() if i == 0 else _preview_cell() * 0.8)


func _draw_piece_preview(id: StringName, center: Vector2, cell_size: float, dim := false) -> void:
	var def := PieceLibrary.get_def(id)
	if def == null:
		return
	var color := def.color.darkened(0.5) if dim else def.color
	if def.box_size <= 2:
		cell_size *= 1.5  # Mini parçalar ve bomba küçük kalmasın.
	BlockPainter.draw_piece(self, def, 0, center, cell_size, color, def.tags)


func _draw_classic_stats() -> void:
	var rows := [
		["SKOR", str(game.scoring.score)],
		["SEVİYE", str(game.scoring.level)],
		["SATIR", str(game.scoring.lines)],
		["KOMBO", str(maxi(game.scoring.combo, 0))],
	]
	_draw_stat_rows(rows, game._stats_pos.y)


func _draw_run_stats() -> void:
	var x: float = game._stats_pos.x
	var y: float = game._stats_pos.y
	var w: float = game._side_w
	_text("HEDEF", Vector2(x, y), 16, COLOR_TEXT_DIM, w)
	_text(str(game.target), Vector2(x, y + 32), 28, COLOR_TEXT, w)
	y += 64
	_text("SKOR", Vector2(x, y), 16, COLOR_TEXT_DIM, w)
	var reached: bool = game.scoring.score >= game.target
	_text(str(game.scoring.score), Vector2(x, y + 32), 28,
			Color("81b29a") if reached else COLOR_TEXT, w)
	# Hedef ilerleme çubuğu
	var bar := Rect2(x + 8, y + 44, w - 16, 12)
	var k := clampf(float(game.scoring.score) / maxf(game.target, 1), 0.0, 1.0)
	draw_rect(bar, COLOR_WELL)
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * k, bar.size.y)),
			Color("81b29a") if reached else COLOR_FRAME)
	draw_rect(bar, COLOR_FRAME.darkened(0.4), false, 1.5)
	y += 84
	_text("SÜRE", Vector2(x, y), 16, COLOR_TEXT_DIM, w)
	var t: float = game.time_left
	var danger := t <= 10.0
	var tcol := COLOR_DANGER if danger else COLOR_TEXT
	if danger and fmod(_time, 0.5) < 0.25:
		tcol = tcol.lightened(0.4)
	_text("%d:%02d" % [floori(t / 60.0), floori(fmod(t, 60.0))], Vector2(x, y + 32), 28, tcol, w)
	y += 64
	_text("ALTIN", Vector2(x, y), 16, COLOR_TEXT_DIM, w)
	_text(str(Run.money), Vector2(x, y + 32), 28, Color("e8b931"), w)


func _draw_stat_rows(rows: Array, start_y: float) -> void:
	var x: float = game._stats_pos.x
	var y := start_y
	for row in rows:
		_text(row[0], Vector2(x, y), 16, COLOR_TEXT_DIM, game._side_w)
		_text(row[1], Vector2(x, y + 34), 30, COLOR_TEXT, game._side_w)
		y += 80


## Sağ sütunda sahip olunan tılsımlar: renkli rozet + kısa ad. Tetiklenince parlar.
func _draw_perk_badges() -> void:
	var perks: Array[StringName] = Run.perks
	if perks.is_empty():
		return
	var rect: Rect2 = game._pause_rect
	var x := rect.position.x
	var w := rect.size.x
	var y := rect.end.y + 30.0
	_text("TILSIMLAR", Vector2(x, y), 14, COLOR_TEXT_DIM, w)
	y += 12.0
	var r := 20.0
	for id in perks:
		var info := PerkDB.get_perk(id)
		var c := PerkDB.color_of(id)
		var center := Vector2(x + w * 0.5, y + r + 4)
		var flash: float = _perk_flash.get(id, 0.0)
		if flash > 0.0:
			draw_circle(center, r + 6 + flash * 8, Color(c, flash * 0.6))
		draw_circle(center, r, c.darkened(0.55))
		draw_arc(center, r, 0, TAU, 32, c, 2.5, true)
		_text(info.get("icon", "?"), center + Vector2(-r, 6), 16, Color.WHITE, r * 2)
		_text(info.get("name", ""), Vector2(x - 6, center.y + r + 16), 12, COLOR_TEXT_DIM, w + 12)
		y += r * 2 + 30


func _draw_help() -> void:
	if game._touch_ui:
		return
	var rect: Rect2 = game._bottom_rect
	var help_y := rect.position.y + 26
	_text("←→ hareket    ↑/X döndür    Z ters döndür", Vector2(rect.position.x, help_y), 18,
			COLOR_TEXT_DIM, rect.size.x)
	_text("↓ yumuşak    SPACE bırak    C tut    P duraklat",
			Vector2(rect.position.x, help_y + 30), 18, COLOR_TEXT_DIM, rect.size.x)


## Önizleme (tut / sıradaki) kare boyutu, yan sütun genişliğine göre.
func _preview_cell() -> float:
	return floorf(game._side_w / 6.0)


func _draw_popups() -> void:
	var w: float = game._board_rect.size.x + 100.0
	for p in _popups:
		var alpha := clampf(p["t"] / 0.4, 0.0, 1.0)
		var c: Color = p["color"]
		var pos: Vector2 = p["pos"]
		_text(p["text"], pos - Vector2(w * 0.5, 0), p["size"], Color(c, alpha), w, true)


## Ortalanmış metin. `outline` true ise okunurluk için koyu kontur çizilir.
func _text(
		text: String, pos: Vector2, size: int, color: Color, width: float,
		outline := false) -> void:
	if outline:
		draw_string_outline(_font, pos, text, HORIZONTAL_ALIGNMENT_CENTER, width, size, 6,
				Color(0, 0, 0, color.a * 0.8))
	draw_string(_font, pos, text, HORIZONTAL_ALIGNMENT_CENTER, width, size, color)
