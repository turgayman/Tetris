extends SceneTree
## Uçtan uca test turu: gerçek dokunuşlarla bütün ekranları ve düğmeleri gezer,
## bir bot ile Yerleştir, Klasik ve Macera'yı (18 bölüm) sonuna kadar oynar,
## her adımda ekran görüntüsü alır, motor hatalarını ve yerleşim sorunlarını toplar.
##   xvfb-run godot --rendering-driver opengl3 --resolution 720x1560 \
##       --script res://tools/qa_tour.gd -- /mutlak/klasor

class ErrorLog extends Logger:
	var items: PackedStringArray = []

	func _log_error(function: String, file: String, line: int, code: String,
			rationale: String, _editor_notify: bool, error_type: int,
			_script_backtrace: Array[ScriptBacktrace]) -> void:
		var kind := "UYARI" if error_type == ERROR_TYPE_WARNING else "HATA"
		var text := "%s: %s %s (%s:%d %s)" % [kind, code, rationale, file, line, function]
		# Test ortamında ses kartı olmamasından gelen uyarıları sayma.
		if "ALSA" in text or "audio" in file.to_lower():
			return
		items.append(text)

var _out := ""
var _shot_i := 0
var _bugs: PackedStringArray = []
var _log := ErrorLog.new()
var _notes: PackedStringArray = []
var _save: Node
var _run: Node


func _initialize() -> void:
	OS.add_logger(_log)
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else "/tmp/qa"
	DirAccess.make_dir_recursive_absolute(_out)
	await process_frame
	_save = root.get_node("SaveData")
	_run = root.get_node("Run")
	_save.reset_best()
	_save.runs_won = 0
	_run.active = false
	_run.clear_saved_run()
	var only := args[1] if args.size() > 1 else ""
	change_scene_to_file("res://scenes/menu.tscn")
	await _wait_scene("menu")

	if only == "" or only == "menu":
		await _tour_menu()
	if only == "" or only == "place":
		await _tour_place()
	if only == "" or only == "classic":
		await _tour_classic()
	if only == "" or only == "adventure":
		await _tour_adventure()
	if only == "" or only == "loss":
		await _tour_loss()
	_finish()


# =============================================================================
# Ana menü, nasıl oynanır, ayarlar
# =============================================================================

func _tour_menu() -> void:
	_note("== MENÜ")
	await _frames(20)
	await _shot("menu")
	_audit("ana menü")
	await _tap_text("NASIL OYNANIR")
	await _shot("howto_top")
	_audit("nasıl oynanır")
	var scroll := _find_type(current_scene, "ScrollContainer") as ScrollContainer
	if scroll != null and scroll.is_visible_in_tree():
		scroll.scroll_vertical = 100000
		await _frames(3)
		await _shot("howto_bottom")
	await _tap_text("GERİ")
	_check(current_scene._current == "main", "GERİ ana menüye dönmeli")
	await _tap_text("AYARLAR")
	await _shot("settings")
	_audit("ayarlar")
	for label in ["Müzik", "Ses efektleri", "Hayalet parça", "Ekran sarsıntısı", "Titreşim"]:
		var b := _find_button_prefix(current_scene, label)
		if b == null:
			_bug("ayar düğmesi yok: " + label)
			continue
		var before := b.text
		await _tap(b, label)
		_check(b.text != before, "ayar değişmeli: " + label)
		await _tap(b, label)
		_check(b.text == before, "ayar geri dönmeli: " + label)
	var reset := _find_button_prefix(current_scene, "Rekorları")
	_check(reset != null and reset.disabled, "rekor yokken sıfırla kapalı olmalı")
	# Android geri tuşu alt sayfadan ana menüye döndürür.
	_back()
	await _frames(3)
	_check(current_scene._current == "main", "geri tuşu ana menüye dönmeli")


# =============================================================================
# Yerleştir
# =============================================================================

func _tour_place() -> void:
	_note("== YERLEŞTİR")
	await _tap_text("YERLEŞTİR")
	await _wait_scene("place")
	var g: Node = current_scene
	await _frames(10)
	await _shot("place_start")
	# Duraklat düğmesi -> DEVAM
	await _click(g._pause_rect.get_center())
	await _frames(5)
	_check(g.state == g.State.PAUSED, "Yerleştir: duraklat düğmesi çalışmalı")
	await _shot("place_pause")
	await _tap_overlay("DEVAM")
	_check(g.state == g.State.PLAYING, "Yerleştir: DEVAM")
	# Geri tuşu: duraklat / devam
	_back()
	await _frames(2)
	_check(g.state == g.State.PAUSED, "Yerleştir: geri tuşu duraklatmalı")
	_back()
	await _frames(2)
	_check(g.state == g.State.PLAYING, "Yerleştir: geri tuşu devam ettirmeli")

	var moves := 0
	var big_shot := false
	while g.state == g.State.PLAYING and moves < 400:
		var smart := moves < 90
		var mv := _place_choose(g, smart)
		if mv.is_empty():
			_bug("Yerleştir: oyun bitmedi ama hamle yok")
			break
		var before_score: int = g.score
		await _place_drag(g, mv["slot"], mv["origin"], moves == 3)
		moves += 1
		if g.score - before_score >= 300 and not big_shot:
			big_shot = true
			await _frames(6)
			await _shot("place_bigclear")
		if moves == 30:
			await _shot("place_mid")
	_note("Yerleştir: %d hamle, skor %d" % [moves, g.score])
	_check(g.state == g.State.GAME_OVER, "Yerleştir oyunu bitmeli")
	await _frames(40)
	await _shot("place_gameover")
	_audit("yerleştir oyun sonu")
	_check(_save.place_best == g.score, "Yerleştir rekoru kaydedilmeli")
	await _tap_overlay("TEKRAR OYNA")
	_check(g.state == g.State.PLAYING and g.score == 0, "TEKRAR OYNA yeni oyun açmalı")
	await _click(g._pause_rect.get_center())
	await _frames(5)
	await _tap_overlay("ANA MENÜ")
	await _wait_scene("menu")
	await _frames(5)
	_check(current_scene._best_label.text.contains("Yerleştir"), "menü Yerleştir rekorunu göstermeli")


func _place_choose(g: Node, smart: bool) -> Dictionary:
	var best := {}
	var best_score := -INF
	for slot in range(g.hand.size()):
		if g.hand[slot]["used"]:
			continue
		var shape: Array[Vector2i] = PlaceShapes.cells_of(g.hand[slot]["shape"])
		for y in range(PlaceBoard.SIZE):
			for x in range(PlaceBoard.SIZE):
				var o := Vector2i(x, y)
				if not g.board.can_place(shape, o):
					continue
				var lines: Dictionary = g.board.lines_after(shape, o)
				var n: int = lines["rows"].size() + lines["cols"].size()
				var s := float(n) * 100.0
				if smart:
					# Kenarlara ve dolu karelere yaslan.
					for c in shape:
						var p := o + c
						for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
							var q: Vector2i = p + d
							if q.x < 0 or q.y < 0 or q.x >= 8 or q.y >= 8 \
									or g.board.get_cell(q.x, q.y) != null:
								s += 1.0
				else:
					# Kötü oyuncu: ortaya dağınık koy, silme yapma.
					s = -s + randf()
				if s > best_score:
					best_score = s
					best = {"slot": slot, "origin": o}
	return best


func _place_drag(g: Node, slot: int, origin: Vector2i, shot_mid: bool) -> void:
	var size := PlaceShapes.size_of(g.hand[slot]["shape"])
	var top_left: Vector2 = g._board_pos + Vector2(origin) * g._cell
	var finger: Vector2 = top_left + Vector2(size.x * g._cell * 0.5, size.y * g._cell + g.LIFT)
	var start: Vector2 = g._slots[slot].get_center()
	_mouse_button(start, true)
	await _frames(2)
	for i in range(1, 5):
		_mouse_motion(start.lerp(finger, i / 4.0))
		await _frames(1)
	_check(g.drop_origin(slot, finger) == origin, "Yerleştir: parmak konumu hedefe denk gelmeli")
	if shot_mid:
		await _frames(3)
		await _shot("place_dragging")
	_mouse_button(finger, false)
	await _frames(3)
	_check(g.hand.size() == 3, "el her zaman 3 yuva")


# =============================================================================
# Klasik
# =============================================================================

func _tour_classic() -> void:
	_note("== KLASİK")
	await _tap_text("KLASİK MOD")
	await _wait_scene("game")
	var g: Node = current_scene
	_phone(g)
	await _frames(10)
	await _shot("classic_start")
	_audit("klasik")
	await _try_touch_buttons(g)
	await _bot_play(g, 40, true)
	await _shot("classic_mid")
	# Duraklat: dokunmatik düğme
	await _touch_action(g, &"pause")
	_check(g.state == g.State.PAUSED, "Klasik: duraklat düğmesi")
	await _shot("classic_pause")
	await _tap_overlay("YENİDEN BAŞLA")
	_check(g.state == g.State.PLAYING and g.scoring.score == 0, "YENİDEN BAŞLA")
	# Kötü oynayıp tahtayı taşır.
	await _bot_play(g, 200, false)
	_check(g.state == g.State.GAME_OVER, "Klasik: tahta taşınca oyun bitmeli")
	await _frames(30)
	await _shot("classic_gameover")
	await _tap_overlay("TEKRAR OYNA")
	_check(g.state == g.State.PLAYING, "TEKRAR OYNA")
	await _bot_play(g, 200, false)
	await _frames(30)
	await _tap_overlay("ANA MENÜ")
	await _wait_scene("menu")


## Dokunmatik düğmelerin her birine bir kez bas.
func _try_touch_buttons(g: Node) -> void:
	await _wait_piece(g)
	var x0: int = g.piece.position.x
	await _touch_action(g, &"move_left")
	_check(g.piece != null and g.piece.position.x == x0 - 1,
			"◀ düğmesi parçayı sola kaydırmalı (%d -> %s, durum %d)" % [
				x0, str(g.piece.position.x) if g.piece else "-", g.state])
	await _touch_action(g, &"move_right")
	_check(g.piece != null and g.piece.position.x == x0, "▶ düğmesi parçayı sağa kaydırmalı")
	var r0: int = g.piece.rotation_state
	await _touch_action(g, &"rotate_cw")
	_check(g.piece.rotation_state != r0 or g.piece.def.id == &"O", "↻ döndürmeli")
	await _touch_action(g, &"rotate_ccw")
	var y0: int = g.piece.position.y
	await _touch_action(g, &"soft_drop", 8)
	_check(g.piece != null and g.piece.position.y > y0, "▼ yavaş indirmeli")
	var id0: StringName = g.piece.def.id
	await _touch_action(g, &"hold")
	_check(g.hold_id == id0, "TUT parçayı saklamalı")
	var locked_before: int = g.board.count_cells_except(&"__")
	await _touch_action(g, &"hard_drop")
	await _frames(3)
	_check(g.board.count_cells_except(&"__") > locked_before, "BIRAK parçayı yere koymalı")
	# Tahtada kaydırma hareketi
	await _wait_piece(g)
	var bx: int = g.piece.position.x
	var c: Vector2 = g._board_rect.get_center()
	_touch(c, true, 0)
	await _frames(1)
	_drag(c + Vector2(g._cell * 2.2, 0), Vector2(g._cell * 2.2, 0), 0)
	await _frames(1)
	_touch(c + Vector2(g._cell * 2.2, 0), false, 0)
	await _frames(2)
	_check(g.piece != null and g.piece.position.x >= bx + 1, "tahtada sağa kaydırma")


func _touch_action(g: Node, action: StringName, hold_frames := 2) -> void:
	var rect := Rect2()
	for b in g._controls._buttons:
		if b["action"] == action:
			rect = b["rect"]
	if not rect.has_area():
		_bug("dokunmatik düğme yok: %s" % action)
		return
	if not g.get_viewport_rect().encloses(rect):
		_bug("dokunmatik düğme ekran dışında: %s %s" % [action, rect])
	_touch(rect.get_center(), true, 3)
	await _frames(hold_frames)
	_touch(rect.get_center(), false, 3)
	await _frames(2)


# =============================================================================
# Macera
# =============================================================================

func _tour_adventure() -> void:
	_note("== MACERA")
	await _tap_text("MACERA")
	await _wait_scene("map")
	await _frames(10)
	await _shot("map_f1")
	_audit("harita")
	await _tap_text("DESTE")
	await _frames(5)
	await _shot("map_deck")
	_audit("deste")
	_check(current_scene._deck_view.size == current_scene.size, "deste tam ekran")
	await _tap_text("KAPAT")
	_check(not current_scene._deck_view.visible, "KAPAT desteyi kapatmalı")

	var rounds := 0
	var shop_visits := 0
	var paused_once := false
	while rounds < 18:
		_check(current_scene != null and current_scene.scene_file_path.ends_with("map.tscn"),
				"bölüm öncesi harita")
		var floor_num: int = _run.floor_num
		var round_idx: int = _run.round_idx
		if round_idx == 0 and floor_num > 1:
			await _shot("map_f%d" % floor_num)
		await _tap_text("BAŞLA")
		await _wait_scene("game")
		var g: Node = current_scene
		_phone(g)
		await _frames(15)
		var tag := "f%d_r%d" % [floor_num, round_idx + 1]
		await _shot("round_%s_start" % tag)
		_audit("bölüm " + tag)
		if not paused_once and rounds == 1:
			# Bölümü yarıda bırak: menüden DEVAM ET ile geri gel. (Silme yapmayan birkaç
			# hamle: bölüm bu sırada kendiliğinden bitmesin.)
			paused_once = true
			await _bot_play(g, 2, false)
			await _wait_piece(g)
			await _touch_action(g, &"pause")
			_check(g.state == g.State.PAUSED, "macerada duraklat düğmesi")
			await _shot("round_pause")
			await _tap_overlay("ANA MENÜ")
			await _wait_scene("menu")
			await _frames(5)
			await _shot("menu_saved_run")
			# YENİ MACERA onay ister; ikinci basmadan vazgeç.
			var nb := _find_button_prefix(current_scene, "YENİ MACERA")
			_check(nb != null, "kayıtlı maceradayken YENİ MACERA düğmesi")
			if nb != null:
				await _tap(nb, "YENİ MACERA")
				_check(nb.text.begins_with("Silinsin"), "YENİ MACERA onay istemeli")
				await _shot("menu_new_run_confirm")
			await _tap_text_prefix("DEVAM ET")
			await _wait_scene("map")
			_check(_run.floor_num == floor_num and _run.round_idx == round_idx,
					"DEVAM ET aynı bölüme dönmeli")
			continue
		var result: String = await _play_round(g, tag)
		if result != "won":
			_bug("bölüm kazanılamadı: %s (%s)" % [tag, result])
			return
		rounds += 1
		if rounds == 18:
			break
		if rounds == 5:
			_back()  # Android geri tuşu bölüm sonu panelinde dükkâna geçer.
		else:
			await _tap_overlay("DÜKKÂNA GİT")
		await _wait_scene("shop")
		shop_visits += 1
		await _shop_visit(shop_visits)
		await _tap_text("DEVAM")
		await _wait_scene("map")
		await _frames(5)

	# Zafer paneli
	var gz: Node = current_scene
	_check(gz._overlay.title_text() == "ZAFER!", "18 bölüm sonunda ZAFER paneli")
	await _frames(30)
	await _shot("victory")
	_audit("zafer")
	_check(_save.runs_won == 1, "zafer sayısı kaydedilmeli")
	await _tap_overlay("ANA MENÜ")
	await _wait_scene("menu")
	await _frames(5)
	await _shot("menu_after_victory")
	_check(not _run.has_saved_run(), "zaferden sonra kayıtlı macera kalmamalı")


## Bölümü bot ile oynar; süre azalırsa (bot yetişemezse) not düşüp hedefi tamamlar.
func _play_round(g: Node, tag: String) -> String:
	var shot_mid := false
	var pieces := 0
	var cheated := false
	while g.state != g.State.ROUND_WON and g.state != g.State.GAME_OVER:
		if g.state == g.State.PLAYING and g.piece != null:
			_bot_move(g, true)
			pieces += 1
			if pieces == 25 and not shot_mid:
				shot_mid = true
				await _frames(4)
				await _shot("round_%s_mid" % tag)
		await _frames(2)
		if g.time_left < 6.0 and not g._target_reached and not cheated:
			cheated = true
			_note("bot yetişemedi, hedef elle tamamlandı: %s (skor %d/%d, kuş %d/%d)" % [
				tag, g.scoring.score, g.target, g.rescued, g.rescue_total])
			await _force_win(g)
	_note("%s: %d parça, skor %d/%d, kuş %d/%d, kalan süre %.0f" % [
		tag, pieces, g.scoring.score, g.target, g.rescued, g.rescue_total, g.time_left])
	if g.state == g.State.GAME_OVER:
		await _shot("round_%s_failed" % tag)
		return "failed"
	await _frames(20)
	await _wait_overlay(g)
	await _shot("round_%s_won" % tag)
	_audit("bölüm sonu " + tag)
	return "won"


func _force_win(g: Node) -> void:
	while g.state == g.State.CLEARING:
		await _frames(1)
	if g.rescue_total > 0:
		var ids := {}
		for y in range(Board.HEIGHT):
			for x in range(Board.WIDTH):
				var cell: Variant = g.board.get_cell(x, y)
				if cell != null and cell.has("cage"):
					ids[cell["cage"]] = g._cage_center(cell["cage"])
		for id in ids:
			g._remove_cage_cells(id)
			g._free_bird(ids[id])
	else:
		g.scoring.score = maxi(g.scoring.score, g.target)
		g._target_reached = true
	g._celebrate_win()


func _shop_visit(n: int) -> void:
	var shop: Node = current_scene
	await _frames(8)
	if n <= 2 or n % 5 == 0:
		await _shot("shop_%d" % n)
	_audit("dükkân %d" % n)
	# Tılsım ve kart al (alınabilenlerin ilki).
	for i in range(2):
		var b := _first_buy_button(shop)
		if b == null:
			break
		var money: int = _run.money
		await _tap(b, "satın al " + b.text)
		_check(_run.money < money, "satın alınca altın düşmeli")
	# Her 3 ziyarette bir kart sil.
	if n % 3 == 1 and _run.money >= shop.REMOVE_PRICE and _run.deck.size() > 3:
		var rm := _find_kart_sil(shop)
		if rm != null and not rm.disabled:
			await _tap(rm, "Kart Sil")
			await _frames(4)
			if n == 1:
				await _shot("shop_remove_card")
			_audit("kart sil")
			var deck_n: int = _run.deck.size()
			var cards: Array = shop._deck_view._grid.get_children()
			if not cards.is_empty():
				await _tap(cards[0], "silinecek kart")
				_check(_run.deck.size() == deck_n - 1, "kart silinmeli")
	# Tılsım sat (5 doluysa).
	if _run.perks.size() >= 5:
		var sell := _find_button_prefix(shop, "SAT")
		if sell != null:
			await _tap(sell, "tılsım sat")
	# Geri tuşu: deste açıkken kapatır.
	if n == 2:
		shop._deck_view.open(false)
		_back()
		await _frames(2)
		_check(not shop._deck_view.visible, "dükkânda geri tuşu desteyi kapatmalı")
	# Yenile
	var rr := _find_button_prefix(shop, "YENİLE")
	if rr != null and not rr.disabled and _run.money >= shop._reroll_price + 6:
		await _tap(rr, "YENİLE")
	if n == 1:
		await _shot("shop_after_buy")


func _first_buy_button(shop: Node) -> Button:
	for b in _all_buttons(shop._content):
		if b.text.ends_with("altın") and not b.disabled and b.is_visible_in_tree() \
				and not _is_kart_sil(b):
			var price := int(b.text.split(" ")[0])
			if price <= _run.money:
				return b
	return null


func _find_kart_sil(shop: Node) -> Button:
	for b in _all_buttons(shop._content):
		if _is_kart_sil(b):
			return b
	return null


func _is_kart_sil(b: Button) -> bool:
	var row := b.get_parent()
	return row != null and _find_label_text(row, "Kart Sil")


func _find_label_text(n: Node, text: String) -> bool:
	if n is Label and (n as Label).text == text:
		return true
	for c in n.get_children():
		if _find_label_text(c, text):
			return true
	return false


# =============================================================================
# Kaybetme yolu
# =============================================================================

func _tour_loss() -> void:
	_note("== KAYIP")
	if not current_scene.scene_file_path.ends_with("menu.tscn"):
		change_scene_to_file("res://scenes/menu.tscn")
		await _wait_scene("menu")
	await _tap_text("MACERA")
	await _wait_scene("map")
	await _tap_text("BAŞLA")
	await _wait_scene("game")
	var g: Node = current_scene
	_phone(g)
	await _bot_play(g, 5, true)
	g.time_left = 1.5
	var t := 0
	while g.state != g.State.GAME_OVER and t < 300:
		await _frames(1)
		t += 1
	_check(g.state == g.State.GAME_OVER, "süre dolunca macera bitmeli")
	await _frames(40)
	await _shot("adventure_lost")
	_audit("macera bitti")
	_check(not _run.has_saved_run(), "kaybedince kayıt silinmeli")
	await _tap_overlay("YENİ MACERA")
	await _wait_scene("map")
	_check(_run.floor_num == 1 and _run.round_idx == 0, "YENİ MACERA kat 1'den başlar")
	_back()
	await _wait_scene("menu")
	await _frames(5)
	await _shot("menu_final")
	# Rekorları sıfırla: ilk basış onay ister, ikincisi siler.
	await _tap_text("AYARLAR")
	var reset := _find_button_prefix(current_scene, "Rekorları")
	_check(reset != null and not reset.disabled, "rekor varken sıfırla açık olmalı")
	if reset != null:
		await _tap(reset, "Rekorları sıfırla")
		_check(reset.text.begins_with("Emin"), "sıfırlama onay istemeli")
		await _shot("settings_reset_confirm")
		await _tap(reset, "Emin misin")
		_check(_save.place_best == 0 and _save.best_score == 0 and _save.best_floor == 0,
				"rekorlar sıfırlanmalı")
	await _tap_text("GERİ")
	var quit := _find_button(current_scene, "ÇIKIŞ")
	_check(quit != null, "ÇIKIŞ düğmesi")


# =============================================================================
# Düşen blok botu
# =============================================================================

func _bot_play(g: Node, pieces: int, smart: bool) -> void:
	var n := 0
	var guard := 0
	while n < pieces and guard < pieces * 60 + 200:
		guard += 1
		if g.state == g.State.GAME_OVER or g.state == g.State.ROUND_WON:
			return
		if g.state == g.State.PLAYING and g.piece != null:
			if smart:
				_bot_move(g, true)
			else:
				g._hard_drop()
			n += 1
		await _frames(2)


## Telefondaki gibi dokunmatik düğmeler açık olsun.
func _phone(g: Node) -> void:
	if not g._touch_ui:
		g._touch_ui = true
		g._layout()


func _wait_piece(g: Node) -> void:
	for _i in range(120):
		if g.state == g.State.PLAYING and g.piece != null:
			return
		await _frames(1)


## En iyi yeri seçip parçayı oraya götürür ve bırakır (oyuncunun yapabildiği
## hamlelerle: döndür, kaydır, bırak).
func _bot_move(g: Node, smart: bool) -> void:
	var def: PieceDef = g.piece.def
	var best_rot := 0
	var best_x: int = g.piece.position.x
	var best := -INF
	var rots := 4 if smart else 1
	for rot in range(rots):
		var cells := def.get_cells(rot)
		for x in range(-3, Board.WIDTH + 1):
			var pos := Vector2i(x, g.piece.position.y)
			if not g.board.can_place(cells, pos):
				continue
			while g.board.can_place(cells, pos + Vector2i.DOWN):
				pos.y += 1
			var s := _eval(g.board, cells, pos)
			if s > best:
				best = s
				best_rot = rot
				best_x = x
	var guard := 0
	while g.piece != null and g.piece.rotation_state != best_rot and guard < 4:
		if not g._try_rotate(1):
			break
		guard += 1
	guard = 0
	while g.piece != null and g.piece.position.x != best_x and guard < 12:
		if not g._try_move(Vector2i(signi(best_x - g.piece.position.x), 0)):
			break
		guard += 1
	if g.piece != null:
		g._hard_drop()


func _eval(board: Board, cells: Array[Vector2i], pos: Vector2i) -> float:
	var filled := {}
	for y in range(Board.HEIGHT):
		for x in range(Board.WIDTH):
			if board.get_cell(x, y) != null:
				filled[Vector2i(x, y)] = true
	for c in cells:
		filled[c + pos] = true
	var lines := 0
	var rows_full: Array[int] = []
	for y in range(Board.HEIGHT):
		var full := true
		for x in range(Board.WIDTH):
			if not filled.has(Vector2i(x, y)):
				full = false
				break
		if full:
			lines += 1
			rows_full.append(y)
	var heights: Array[int] = []
	var holes := 0
	for x in range(Board.WIDTH):
		var h := 0
		var seen := false
		for y in range(Board.HEIGHT):
			if rows_full.has(y):
				continue
			var f := filled.has(Vector2i(x, y))
			if f and not seen:
				seen = true
				h = Board.HEIGHT - y
			elif seen and not f:
				holes += 1
		heights.append(maxi(h - lines, 0))
	var agg := 0
	var bump := 0
	for i in range(Board.WIDTH):
		agg += heights[i]
		if i > 0:
			bump += absi(heights[i] - heights[i - 1])
	return lines * 0.76 - agg * 0.51 - holes * 0.36 - bump * 0.18


# =============================================================================
# Giriş yardımcıları
# =============================================================================

func _frames(n: int) -> void:
	for _i in range(n):
		await process_frame


func _wait_scene(name: String) -> void:
	for _i in range(240):
		await process_frame
		if current_scene != null and current_scene.scene_file_path.ends_with(name + ".tscn") \
				and current_scene.is_node_ready():
			await _frames(2)
			return
	_bug("sahne açılmadı: " + name)


func _wait_overlay(g: Node) -> void:
	for _i in range(200):
		if g._overlay.is_open() and g._overlay.is_ready_for_input():
			return
		await process_frame


func _mouse_button(pos: Vector2, pressed: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = pressed
	e.position = pos
	e.global_position = pos
	if pressed:
		e.button_mask = MOUSE_BUTTON_MASK_LEFT
	Input.parse_input_event(e)


func _mouse_motion(pos: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = pos
	e.global_position = pos
	e.button_mask = MOUSE_BUTTON_MASK_LEFT
	Input.parse_input_event(e)


func _click(pos: Vector2) -> void:
	_mouse_motion(pos)
	_mouse_button(pos, true)
	await _frames(2)
	_mouse_button(pos, false)
	await _frames(2)


func _touch(pos: Vector2, pressed: bool, index: int) -> void:
	var e := InputEventScreenTouch.new()
	e.index = index
	e.position = pos
	e.pressed = pressed
	Input.parse_input_event(e)


func _drag(pos: Vector2, rel: Vector2, index: int) -> void:
	var e := InputEventScreenDrag.new()
	e.index = index
	e.position = pos
	e.relative = rel
	e.velocity = rel * 10.0
	Input.parse_input_event(e)


func _back() -> void:
	root.propagate_notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)


## Bir Control'e gerçek dokunuşla basar; basış ulaşmazsa (üstü kapalıysa) hata yazar.
func _tap(ctrl: Control, label: String) -> bool:
	await _frames(2)
	if ctrl == null or not is_instance_valid(ctrl) or not ctrl.is_visible_in_tree():
		_bug("dokunulacak düğme görünmüyor: " + label)
		return false
	var p := ctrl.get_parent()
	while p != null:
		if p is ScrollContainer:
			(p as ScrollContainer).ensure_control_visible(ctrl)
			await _frames(3)
			break
		p = p.get_parent()
	var r := ctrl.get_global_rect()
	if not ctrl.get_viewport_rect().grow(1).encloses(r):
		_bug("düğme ekrandan taşıyor: %s %s" % [label, r])
	var fired := [false]
	var cb := func() -> void: fired[0] = true
	var is_button := ctrl is BaseButton
	if is_button:
		(ctrl as BaseButton).pressed.connect(cb, CONNECT_ONE_SHOT)
	await _click(r.get_center())
	if is_button and not fired[0]:
		_bug("dokunuş düğmeye ulaşmadı: " + label)
		if is_instance_valid(ctrl) and (ctrl as BaseButton).pressed.is_connected(cb):
			(ctrl as BaseButton).pressed.disconnect(cb)
	return fired[0]


func _tap_text(text: String) -> void:
	var b := _find_button(current_scene, text)
	if b == null:
		_bug("düğme bulunamadı: " + text)
		return
	await _tap(b, text)


func _tap_text_prefix(text: String) -> void:
	var b := _find_button_prefix(current_scene, text)
	if b == null:
		_bug("düğme bulunamadı: " + text)
		return
	await _tap(b, text)


func _tap_overlay(text: String) -> void:
	var g: Node = current_scene
	await _wait_overlay(g)
	await _frames(2)
	var b: Button = g._overlay.button(text)
	if b == null:
		_bug("panel düğmesi yok: " + text)
		return
	await _tap(b, text)
	await _frames(3)


func _all_buttons(n: Node) -> Array[Button]:
	var out: Array[Button] = []
	if n is Button:
		out.append(n)
	for c in n.get_children():
		out.append_array(_all_buttons(c))
	return out


func _find_button(n: Node, text: String) -> Button:
	for b in _all_buttons(n):
		if b.text == text and b.is_visible_in_tree():
			return b
	return null


func _find_button_prefix(n: Node, text: String) -> Button:
	for b in _all_buttons(n):
		if b.text.begins_with(text) and b.is_visible_in_tree():
			return b
	return null


func _find_type(n: Node, type_name: String) -> Node:
	if n.is_class(type_name) and (n as CanvasItem).is_visible_in_tree():
		return n
	for c in n.get_children():
		var f := _find_type(c, type_name)
		if f != null:
			return f
	return null


# =============================================================================
# Denetim ve çıktı
# =============================================================================

## Görünen düğmeler ekranın içinde mi, birbirinin üstüne biniyor mu, yazılar sığıyor mu?
func _audit(where: String) -> void:
	var vp := root.get_visible_rect()
	var scope: Node = current_scene
	# Tam ekran deste katmanı açıksa yalnızca onun düğmeleri dokunulabilir.
	if "_deck_view" in current_scene and current_scene._deck_view.visible:
		scope = current_scene._deck_view
	var buttons: Array[Button] = []
	for b in _all_buttons(scope):
		if b.is_visible_in_tree() and not _inside_scroll(b):
			buttons.append(b)
	for i in range(buttons.size()):
		var a := buttons[i]
		var ra := a.get_global_rect()
		if not vp.grow(1).encloses(ra):
			_bug("[%s] düğme ekran dışında: '%s' %s" % [where, a.text, ra])
		var font := a.get_theme_font("font")
		var fs := a.get_theme_font_size("font_size")
		if a.text != "" and font != null:
			var w := font.get_string_size(a.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			if w > ra.size.x - 16:
				_bug("[%s] düğme yazısı sığmıyor: '%s' (%d > %d)" % [where, a.text, w, ra.size.x])
		for j in range(i + 1, buttons.size()):
			var rb := buttons[j].get_global_rect()
			if ra.grow(-2).intersects(rb.grow(-2)) and _same_layer(a, buttons[j]):
				_bug("[%s] düğmeler üst üste: '%s' / '%s'" % [where, a.text, buttons[j].text])
	_audit_labels(scope, where, vp)


func _audit_labels(n: Node, where: String, vp: Rect2) -> void:
	if n is FxLayer:
		return  # Uçuşan efekt yazıları kasıtlı olarak hareket eder.
	if n is Label and (n as Label).is_visible_in_tree() and (n as Label).text != "" \
			and not _inside_scroll(n):
		var r := (n as Label).get_global_rect()
		if not vp.grow(2).encloses(r):
			_bug("[%s] yazı ekran dışında: '%s' %s" % [where, (n as Label).text.left(30), r])
	for c in n.get_children():
		_audit_labels(c, where, vp)


func _same_layer(a: Node, b: Node) -> bool:
	return _layer_of(a) == _layer_of(b)


func _layer_of(n: Node) -> Node:
	var p := n.get_parent()
	while p != null:
		if p is CanvasLayer:
			return p
		p = p.get_parent()
	return null


func _inside_scroll(n: Node) -> bool:
	var p := n.get_parent()
	while p != null:
		if p is ScrollContainer:
			return true
		p = p.get_parent()
	return false


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	_shot_i += 1
	var path := "%s/%03d_%s.png" % [_out, _shot_i, name]
	root.get_texture().get_image().save_png(path)


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_bug(msg)


func _bug(msg: String) -> void:
	_bugs.append(msg)
	print("BUG: ", msg)


func _note(msg: String) -> void:
	_notes.append(msg)
	print(msg)


func _finish() -> void:
	print("\n===== NOTLAR =====")
	for n in _notes:
		print(n)
	print("\n===== SORUNLAR (%d) =====" % _bugs.size())
	for b in _bugs:
		print(b)
	print("\n===== MOTOR HATALARI (%d) =====" % _log.items.size())
	var seen := {}
	for e in _log.items:
		if not seen.has(e):
			seen[e] = 0
		seen[e] += 1
	for e in seen:
		print("%dx %s" % [seen[e], e])
	print("QA_DONE")
	quit(0)
