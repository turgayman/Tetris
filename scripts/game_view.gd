class_name GameView
extends Node2D
## Oyun sahnesinin tüm çizimi: ahşap zemin, tahta, parçalar, yan paneller,
## üst bilgi ve tılsım rozetleri. Parçacıklar ve uçan yazılar `fx` (FxLayer)
## içinde. Durumu `game`'den okur, hiçbir oyun kuralını değiştirmez.

const COLOR_TEXT := UiTheme.TEXT
const COLOR_TEXT_DIM := UiTheme.TEXT_DIM
const COLOR_OUTLINE := UiTheme.OUTLINE
const COLOR_DANGER := Color("ff6b5b")
const COLOR_GOLD := Color("ffd25e")
const NEXT_SLOTS := 3

var game: Node2D  ## scripts/game.gd
var fx: FxLayer
var shake_offset := Vector2.ZERO

var _font: Font
var _shake := 0.0
var _perk_flash: Dictionary = {}  # perk id -> kalan parlama süresi
var _time := 0.0
var _drop_trails: Array = []  # {rect, color, t}
var _panel_box: StyleBoxTexture
var _well_box: StyleBoxTexture
var _money_pulse := 0.0
var _score_shown := 0.0


func _ready() -> void:
	_font = Art.FONT_BOLD
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_panel_box = Art.box(Art.UI_PANEL, 40.0, 0.0)
	_well_box = Art.box(Art.UI_WELL, 30.0, 0.0)
	fx = FxLayer.new()
	add_child(fx)


func clear_effects() -> void:
	_perk_flash.clear()
	_drop_trails.clear()
	for c in fx.get_children():
		c.queue_free()
	_score_shown = 0.0


# =============================================================================
# Efektler (oyun bu yöntemleri çağırır)
# =============================================================================

func add_shake(amount: float) -> void:
	if SaveData.shake_enabled:
		_shake = maxf(_shake, amount)


func add_popup(text: String, pos: Vector2, color: Color, size: int, delay := 0.0) -> void:
	fx.popup(text, pos, color, size, delay)


func add_banner(text: String, pos: Vector2, color: Color, size := 60, sub := "") -> void:
	fx.banner(text, pos, color, size, sub)


func flash_perk(id: StringName) -> void:
	if id != &"":
		_perk_flash[id] = 0.8


func pulse_money() -> void:
	_money_pulse = 1.0


## Silinen satırlardaki her karo kırılıp saçılır.
func burst_rows(rows: Array[int]) -> void:
	for r in rows:
		var rect := Rect2(Vector2(game._origin.x, game._row_to_screen_y(r)),
				Vector2(Board.WIDTH * game._cell, game._cell))
		fx.flash_rect(rect)
		for x in range(Board.WIDTH):
			var cell: Variant = game.board.get_cell(x, r)
			if cell != null and not (cell.get("tags", []) as Array).has(&"wall"):
				burst_cell(Vector2i(x, r), _cell_color(cell), 7)


func burst_cell(p: Vector2i, color: Color, count := 9) -> void:
	var cell: float = game._cell
	var center: Vector2 = game._cell_to_screen(p) + Vector2(cell, cell) * 0.5
	fx.shatter(center, cell, color, count)


## Sert bırakmada parçanın arkasında kalan ışık izi.
func add_drop_trail(cells: Array[Vector2i], dist: int, color: Color) -> void:
	var cell: float = game._cell
	var min_x := 99
	var max_x := -99
	var top := 99
	for c in cells:
		min_x = mini(min_x, c.x)
		max_x = maxi(max_x, c.x)
		top = mini(top, c.y)
	var y0: float = game._row_to_screen_y(maxi(top - dist, Board.HIDDEN_ROWS))
	var y1: float = game._row_to_screen_y(top)
	if y1 <= y0:
		return
	var rect := Rect2(game._origin.x + min_x * cell, y0, (max_x - min_x + 1) * cell, y1 - y0)
	_drop_trails.append({"rect": rect, "color": color, "t": 0.25})


func update_effects(delta: float) -> void:
	_time += delta
	_shake = maxf(_shake - delta * 30.0, 0.0)
	_money_pulse = maxf(_money_pulse - delta * 3.0, 0.0)
	for id in _perk_flash.keys():
		_perk_flash[id] -= delta
		if _perk_flash[id] <= 0.0:
			_perk_flash.erase(id)
	for t in _drop_trails:
		t["t"] -= delta
	_drop_trails = _drop_trails.filter(func(t: Dictionary) -> bool: return t["t"] > 0.0)
	# Skor sayacı hedefe doğru yuvarlanarak artar.
	var score: float = game.scoring.score
	_score_shown = score if _score_shown > score else lerpf(_score_shown, score,
			clampf(delta * 10.0, 0.0, 1.0))
	if absf(score - _score_shown) < 1.0:
		_score_shown = score


func _cell_color(cell: Dictionary) -> Color:
	var tags: Array = cell.get("tags", [])
	if tags.has(&"stone"):
		return Color("8a8292")
	if tags.has(&"cage"):
		return Color("d6aa46")
	return cell["color"]


# =============================================================================
# Çizim
# =============================================================================

func _draw() -> void:
	var view := get_viewport_rect().size
	draw_texture_rect(Art.WOOD_DARK, Rect2(Vector2.ZERO, view), true)

	shake_offset = Vector2.ZERO
	if _shake > 0.0:
		shake_offset = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * _shake
	fx.position = shake_offset
	draw_set_transform(shake_offset)

	var well: Rect2 = game._board_rect
	if game.run_mode and game.boss != &"":
		# Patron bölümünde nabız gibi atan kırmızı hale
		var a := 0.35 + 0.15 * sin(_time * 4.0)
		draw_style_box(UiTheme._box(Color(0.8, 0.15, 0.1, a), Color(0, 0, 0, 0), 0, 30),
				well.grow(22))
	draw_style_box(_panel_box, well.grow(14))
	draw_style_box(_well_box, well.grow(3))
	_draw_grid(well)
	_draw_locked_cells()
	_draw_clearing_rows()
	_draw_drop_trails()
	if game.piece != null and game.state != game.State.GAME_OVER:
		if SaveData.ghost_enabled:
			_draw_ghost()
		_draw_active_piece()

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


func _draw_grid(well: Rect2) -> void:
	var cell: float = game._cell
	var col := Color(0, 0, 0, 0.22)
	var hi := Color(1, 0.9, 0.7, 0.04)
	for x in range(1, Board.WIDTH):
		var px := well.position.x + x * cell
		draw_line(Vector2(px, well.position.y), Vector2(px, well.end.y), col, 2.0)
		draw_line(Vector2(px + 1.5, well.position.y), Vector2(px + 1.5, well.end.y), hi)
	for y in range(1, Board.VISIBLE_HEIGHT):
		var py := well.position.y + y * cell
		draw_line(Vector2(well.position.x, py), Vector2(well.end.x, py), col, 2.0)
		draw_line(Vector2(well.position.x, py + 1.5), Vector2(well.end.x, py + 1.5), hi)


func _draw_locked_cells() -> void:
	var cell_size: float = game._cell
	for y in range(Board.HIDDEN_ROWS, Board.HEIGHT):
		for x in range(Board.WIDTH):
			var cell: Variant = game.board.get_cell(x, y)
			if cell == null:
				continue
			var pos: Vector2 = game._cell_to_screen(Vector2i(x, y))
			var tags: Array = cell.get("tags", [])
			if tags.has(&"cage"):
				BlockPainter.draw_cage_part(self, pos, cell_size, cell.get("part", 0))
			else:
				BlockPainter.draw_block(self, pos, cell_size, cell["color"], tags)


func _draw_clearing_rows() -> void:
	if game._clearing_rows.is_empty():
		return
	var k: float = game.clear_progress()
	var cell: float = game._cell
	for r in game._clearing_rows:
		var rect := Rect2(Vector2(game._origin.x, game._row_to_screen_y(r)),
				Vector2(Board.WIDTH * cell, cell))
		# Karolar beyazlaşır, sonra ortadan daralarak kaybolur.
		var shrink := (1.0 - k) * rect.size.x * 0.5
		draw_rect(rect.grow_individual(-shrink, 0, -shrink, 0), Color(1, 0.97, 0.85, 0.3 + 0.6 * k))


func _draw_drop_trails() -> void:
	for t in _drop_trails:
		var rect: Rect2 = t["rect"]
		var a: float = t["t"] / 0.25
		var c: Color = t["color"]
		# Yukarı doğru sönen dikey şerit
		var steps := 8
		for i in range(steps):
			var seg := Rect2(rect.position + Vector2(0, rect.size.y * i / steps),
					Vector2(rect.size.x, rect.size.y / steps + 1))
			draw_rect(seg.grow_individual(-4, 0, -4, 0),
					Color(c.lightened(0.4), a * 0.45 * float(i + 1) / steps))


func _draw_ghost() -> void:
	var dist: int = game.drop_distance()
	if dist == 0:
		return
	var color: Color = game.piece.def.color
	for c in game.piece.world_cells():
		var p: Vector2i = c + Vector2i(0, dist)
		if p.y < Board.HIDDEN_ROWS:
			continue
		BlockPainter.draw_ghost(self, game._cell_to_screen(p), game._cell, color)


func _draw_active_piece() -> void:
	# Kilitlenmeye yaklaştıkça parça hafifçe parlar: oyuncuya görsel ipucu.
	var lock_k: float = game.lock_progress() if game.is_grounded() else 0.0
	var def: PieceDef = game.piece.def
	var color := def.color.lerp(Color.WHITE, lock_k * 0.35)
	for c in game.piece.world_cells():
		if c.y >= Board.HIDDEN_ROWS:
			BlockPainter.draw_block(self, game._cell_to_screen(c), game._cell, color, def.tags)


## En üstte: macerada kat/bölüm/patron adı, klasikte mod adı.
func _draw_top_bar() -> void:
	var w := get_viewport_rect().size.x
	var y: float = game._origin.y - 24.0
	if not game.run_mode:
		_text("KLASİK", Vector2(0, y), 24, COLOR_TEXT_DIM, w)
		return
	var title := "KAT %d · %s" % [game.round_floor, game.round_name.to_upper()]
	if game.boss != &"":
		var b := BossDB.get_boss(game.boss)
		title = "KAT %d · PATRON: %s" % [game.round_floor, String(b["name"]).to_upper()]
		_text(title, Vector2(0, y - 24), 24, Color("ff8a6b"), w)
		_text(b["desc"], Vector2(0, y), 17, COLOR_TEXT_DIM, w, 4)
	else:
		_text(title, Vector2(0, y), 26, COLOR_TEXT, w)


func _draw_side_panel(rect: Rect2, title: String) -> Rect2:
	draw_style_box(_panel_box, rect)
	var inner := rect.grow_individual(-10, -36, -10, -10)
	draw_style_box(_well_box, inner)
	_text(title, Vector2(rect.position.x, rect.position.y + 27), 18, COLOR_TEXT, rect.size.x, 5)
	return inner


func _draw_hold_panel() -> void:
	var rect: Rect2 = game._hold_rect
	var inner := _draw_side_panel(rect, "TUT" if game._touch_ui else "TUT  [C]")
	if not game.hold_enabled:
		_text("KİLİTLİ", Vector2(inner.position.x, inner.get_center().y + 8), 20,
				COLOR_DANGER, inner.size.x)
		return
	if game.hold_id != &"":
		_draw_piece_preview(game.hold_id, inner.get_center(), _preview_cell(), game.hold_used)


func _draw_next_panel() -> void:
	var rect: Rect2 = game._next_rect
	var inner := _draw_side_panel(rect, "SIRADAKİ")
	var count: int = game.next_count
	if count <= 0:
		_text("SİS", Vector2(inner.position.x, inner.get_center().y + 10), 30, COLOR_TEXT_DIM,
				inner.size.x)
		return
	var ids: Array[StringName] = game.bag.peek(count)
	var slot := inner.size.y / NEXT_SLOTS
	for i in range(mini(ids.size(), NEXT_SLOTS)):
		var center := Vector2(inner.get_center().x, inner.position.y + slot * (i + 0.5))
		_draw_piece_preview(ids[i], center, _preview_cell() if i == 0 else _preview_cell() * 0.8)


func _draw_piece_preview(id: StringName, center: Vector2, cell_size: float, dim := false) -> void:
	var def := PieceLibrary.get_def(id)
	if def == null:
		return
	var color := def.color.darkened(0.5) if dim else def.color
	if def.box_size <= 2:
		cell_size *= 1.5  # Mini parçalar ve bomba küçük kalmasın.
	BlockPainter.draw_piece(self, def, 0, center, cell_size, color, def.tags)


func _stats_panel(height: float) -> Rect2:
	var rect := Rect2(game._stats_pos - Vector2(0, 34), Vector2(game._side_w, height))
	draw_style_box(_panel_box, rect)
	return rect


func _draw_classic_stats() -> void:
	var rows := [
		["SKOR", str(roundi(_score_shown))],
		["SEVİYE", str(game.scoring.level)],
		["SATIR", str(game.scoring.lines)],
		["KOMBO", str(maxi(game.scoring.combo, 0))],
	]
	_stats_panel(rows.size() * 80 + 16)
	_draw_stat_rows(rows, game._stats_pos.y)


func _draw_run_stats() -> void:
	var x: float = game._stats_pos.x
	var y: float = game._stats_pos.y
	var w: float = game._side_w
	_stats_panel(300)
	var rescue: bool = game.rescue_total > 0
	if rescue:
		_text("KUŞLAR", Vector2(x, y), 17, COLOR_TEXT_DIM, w, 4)
		_text("%d / %d" % [game.rescued, game.rescue_total], Vector2(x, y + 34), 32,
				UiTheme.GREEN if game.rescued >= game.rescue_total else COLOR_TEXT, w)
		y += 64
		_text("SKOR", Vector2(x, y), 17, COLOR_TEXT_DIM, w, 4)
		_text(str(roundi(_score_shown)), Vector2(x, y + 32), 28, COLOR_TEXT, w)
		y += 72
	else:
		_text("HEDEF", Vector2(x, y), 17, COLOR_TEXT_DIM, w, 4)
		_text(str(game.target), Vector2(x, y + 32), 28, COLOR_TEXT, w)
		y += 62
		_text("SKOR", Vector2(x, y), 17, COLOR_TEXT_DIM, w, 4)
		var reached: bool = game.scoring.score >= game.target
		_text(str(roundi(_score_shown)), Vector2(x, y + 34), 32,
				UiTheme.GREEN if reached else COLOR_TEXT, w)
		# Hedef ilerleme çubuğu
		var bar := Rect2(x + 12, y + 46, w - 24, 14)
		var k := clampf(_score_shown / maxf(game.target, 1), 0.0, 1.0)
		draw_style_box(UiTheme._box(Color(0, 0, 0, 0.45), Color(0, 0, 0, 0), 0, 7), bar)
		if k > 0.02:
			var fill := Rect2(bar.position, Vector2(bar.size.x * k, bar.size.y))
			draw_style_box(UiTheme._box(UiTheme.GREEN if reached else COLOR_GOLD,
					Color(0, 0, 0, 0), 0, 7), fill)
			draw_rect(Rect2(fill.position + Vector2(4, 2), Vector2(fill.size.x - 8, 3)),
					Color(1, 1, 1, 0.45))
		y += 74
	_text("SÜRE", Vector2(x, y), 17, COLOR_TEXT_DIM, w, 4)
	var t: float = game.time_left
	var danger := t <= 10.0
	var tcol := COLOR_DANGER if danger else COLOR_TEXT
	var tsize := 30
	if danger and fmod(_time, 0.5) < 0.25:
		tcol = tcol.lightened(0.4)
		tsize = 34
	_text("%d:%02d" % [floori(t / 60.0), floori(fmod(t, 60.0))], Vector2(x, y + 32), tsize,
			tcol, w)
	y += 62
	_text("ALTIN", Vector2(x, y), 17, COLOR_TEXT_DIM, w, 4)
	var coin := Vector2(x + w * 0.5 - 38, y + 22)
	draw_texture_rect(Art.COIN, Rect2(coin - Vector2(14, 14), Vector2(28, 28)), false)
	_text(str(Run.money), Vector2(x + 14, y + 32), int(28 + _money_pulse * 10), COLOR_GOLD, w)


## ALTIN sayacının ekran konumu (uçan altınların hedefi).
func money_anchor() -> Vector2:
	var y: float = game._stats_pos.y + (64 + 72 if game.rescue_total > 0 else 62 + 74) + 62
	return Vector2(game._stats_pos.x + game._side_w * 0.5, y + 22)


## Kuş sayacının ekran konumu (kurtarılan kuşların hedefi).
func rescue_anchor() -> Vector2:
	return Vector2(game._stats_pos.x + game._side_w * 0.5, game._stats_pos.y + 22)


func _draw_stat_rows(rows: Array, start_y: float) -> void:
	var x: float = game._stats_pos.x
	var y := start_y
	for row in rows:
		_text(row[0], Vector2(x, y), 17, COLOR_TEXT_DIM, game._side_w, 4)
		_text(row[1], Vector2(x, y + 36), 32, COLOR_TEXT, game._side_w)
		y += 80


## Sağ sütunda sahip olunan tılsımlar: renkli rozet + kısa ad. Tetiklenince parlar.
func _draw_perk_badges() -> void:
	var perks: Array[StringName] = Run.perks
	if perks.is_empty():
		return
	var rect: Rect2 = game._pause_rect
	var x := rect.position.x
	var w := rect.size.x
	var y := rect.end.y + 34.0
	_text("TILSIMLAR", Vector2(x, y), 16, COLOR_TEXT_DIM, w, 4)
	y += 12.0
	var r := 22.0
	for id in perks:
		var info := PerkDB.get_perk(id)
		var c := PerkDB.color_of(id)
		var center := Vector2(x + w * 0.5, y + r + 4)
		var flash: float = _perk_flash.get(id, 0.0)
		if flash > 0.0:
			draw_texture_rect(Art.SPARK, Rect2(center - Vector2.ONE * (r * 2.4 + flash * 16),
					Vector2.ONE * (r * 4.8 + flash * 32)), false, Color(c, flash))
		draw_circle(center + Vector2(0, 3), r, Color(0, 0, 0, 0.4))
		draw_circle(center, r, c.darkened(0.45))
		draw_circle(center + Vector2(0, -r * 0.25), r * 0.7, Color(c, 0.35))
		draw_arc(center, r, 0, TAU, 32, c.lightened(0.2), 3.0, true)
		_text(info.get("icon", "?"), center + Vector2(-r, 7), 18, Color.WHITE, r * 2, 4)
		_text(info.get("name", ""), Vector2(x - 8, center.y + r + 17), 13, COLOR_TEXT_DIM,
				w + 16, 4)
		y += r * 2 + 32


func _draw_help() -> void:
	if game._touch_ui:
		return
	var rect: Rect2 = game._bottom_rect
	var help_y := rect.position.y + 26
	_text("←→ hareket    ↑/X döndür    Z ters döndür", Vector2(rect.position.x, help_y), 18,
			COLOR_TEXT_DIM, rect.size.x, 4)
	_text("↓ yumuşak    SPACE bırak    C tut    P duraklat",
			Vector2(rect.position.x, help_y + 30), 18, COLOR_TEXT_DIM, rect.size.x, 4)


## Önizleme (tut / sıradaki) kare boyutu, yan sütun genişliğine göre.
func _preview_cell() -> float:
	return floorf(game._side_w / 6.0)


## Ortalanmış, koyu konturlu metin.
func _text(
		text: String, pos: Vector2, size: int, color: Color, width: float,
		outline := 7) -> void:
	if outline > 0:
		draw_string_outline(_font, pos, text, HORIZONTAL_ALIGNMENT_CENTER, width, size, outline,
				Color(COLOR_OUTLINE, color.a * 0.9))
	draw_string(_font, pos, text, HORIZONTAL_ALIGNMENT_CENTER, width, size, color)
