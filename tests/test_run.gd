extends SceneTree
## Macera (roguelike) modu testleri: ilerleme, ekonomi, tılsımlar, patronlar,
## özel bloklar ve ekran geçişleri.
##   godot --headless --script res://tests/test_run.gd
##
## Not: test betiği autoload'lardan önce derlendiği için Run/SaveData'ya düğüm
## yolundan, oyun sahnesine de tipsiz değişkenle erişiyoruz.

var run: Node
var save: Node
var _failures := 0
var _checks := 0


func _initialize() -> void:
	run = root.get_node("Run")
	save = root.get_node("SaveData")
	await process_frame  # Autoload'ların ağaca girmesini bekle.
	_test_progression()
	_test_economy()
	_test_shop_rolls()
	_test_save_load()
	_test_perk_effects()
	await _test_round_flow()
	await _test_timeout()
	await _test_bomb()
	await _test_heart()
	await _test_rescue()
	await _test_bosses()
	await _test_quit_reverts()
	await _test_screens()
	run.clear_saved_run()
	print("\n%d kontrol, %d hata" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)


# =============================================================================
# Saf mantık
# =============================================================================

func _test_progression() -> void:
	run.start_new_run(1234)
	check(run.mode == "run" and run.active, "yeni macera etkin olmalı")
	check(run.floor_num == 1 and run.round_idx == 0, "kat 1 bölüm 0'dan başlamalı")
	check(run.money == run.START_MONEY, "başlangıç altını")
	check(run.deck.size() == 7, "başlangıç destesi 7 kart")
	check(run.bosses.size() == run.FLOORS, "her katın patronu olmalı")
	var unique := {}
	for b in run.bosses:
		unique[b] = true
	check(unique.size() == run.FLOORS, "patronlar tekrar etmemeli (havuz yeterli)")
	check(run.target_for(1, 0) == 500, "kat 1 küçük hedef 500")
	check(run.target_for(1, 1) == 750, "kat 1 büyük hedef 750")
	for f in range(1, run.FLOORS + 1):
		for r in range(3):
			check(run.target_for(f, r) % 50 == 0, "hedefler 50'ye yuvarlanmalı")
		check(run.target_for(f, 1) > run.target_for(f, 0), "büyük bölüm daha zor")
		if f > 1:
			check(run.target_for(f, 0) > run.target_for(f - 1, 0), "kat ilerledikçe hedef artar")
	check(run.current_boss() == &"", "ilk bölüm patron değil")
	check(run.current_speed_level() == 1.0, "ilk hız seviyesi 1")

	# 18 bölümü kazan: son bölüm zafer döndürmeli.
	var victory := false
	var count := 0
	while not victory and count < 30:
		if run.round_idx == 2:
			check(run.is_boss_round() and run.current_boss() != &"", "3. bölüm patron")
		victory = run.complete_round(1000, 0.0)
		count += 1
	check(victory and count == run.FLOORS * 3, "18 bölümde zafer")
	check(not run.has_saved_run(), "zaferden sonra devam edilecek macera kalmamalı")
	check(save.runs_won >= 1 and save.best_floor == run.FLOORS, "zafer kaydedilmeli")


func _test_economy() -> void:
	run.start_new_run(99)
	var rewards: Array = run.round_rewards(31.0)
	var total := 0
	for r in rewards:
		total += r["amount"]
	check(total == 3 + 2, "küçük bölüm ödülü 3 + kalan süre 2 (faiz yok)")
	run.money = 23
	rewards = run.round_rewards(0.0)
	total = 0
	for r in rewards:
		total += r["amount"]
	check(total == 3 + 4, "23 altına faiz 4")
	run.money = 100
	rewards = run.round_rewards(0.0)
	check(rewards[-1]["amount"] == 5, "faiz tavanı 5")
	run.perks.append(&"tefeci")
	rewards = run.round_rewards(0.0)
	check(rewards[-1]["amount"] == 10, "Tefeci ile tavan 10")
	run.perks.append(&"kumbara")
	rewards = run.round_rewards(0.0)
	check(rewards[-1]["text"] == "Kumbara" and rewards[-1]["amount"] == 3, "Kumbara +3")
	run.perks.clear()

	run.money = 5
	check(not run.spend(6) and run.money == 5, "yetersiz altınla harcama olmaz")
	check(run.spend(5) and run.money == 0, "harcama düşmeli")
	for id in [&"tekci", &"cift", &"uclu", &"dortlu", &"zincir"]:
		check(run.add_perk(id), "tılsım eklenmeli: %s" % id)
	check(not run.add_perk(&"kalp"), "en fazla 5 tılsım")
	run.perks.erase(&"zincir")
	check(not run.add_perk(&"tekci"), "aynı tılsım iki kez alınmaz")
	var value: int = run.sell_perk(&"tekci")
	check(value == PerkDB.sell_price(&"tekci") and run.money == value, "satış altın verir")
	check(not run.perks.has(&"tekci"), "satılan tılsım gider")
	run.perks.clear()

	run.deck = [&"I", &"O", &"T", &"S"] as Array[StringName]
	check(run.remove_card(&"S") and run.deck.size() == 3, "kart silinmeli")
	check(not run.remove_card(&"T"), "deste 3'ün altına inmemeli")
	check(not run.remove_card(&"Z"), "olmayan kart silinmez")


func _test_shop_rolls() -> void:
	run.start_new_run(7)
	run.perks = [&"tekci", &"cift"] as Array[StringName]
	for _i in range(40):
		var offers: Array = run.roll_perk_offers(3)
		check(offers.size() == 3, "3 tılsım teklifi")
		var seen := {}
		for id in offers:
			check(not run.perks.has(id), "sahip olunan tılsım teklif edilmez")
			check(not seen.has(id), "teklifler tekrar etmez")
			seen[id] = true
		var cards: Array = run.roll_card_offers(2)
		check(cards.size() == 2 and cards[0] != cards[1], "2 farklı kart teklifi")
		for c in cards:
			check(PieceLibrary.get_def(c) != null and CardDB.price_of(c) > 0, "kart geçerli")
	run.perks.clear()


func _test_save_load() -> void:
	run.start_new_run(555)
	run.floor_num = 3
	run.round_idx = 1
	run.money = 17
	run.perks = [&"midas", &"kalp"] as Array[StringName]
	run.deck.append(&"T+gold")
	var deck_before: Array = run.deck.duplicate()
	var bosses_before: Array = run.bosses.duplicate()
	var offers_before: Array = run.roll_perk_offers(3)
	run.save_run()
	var after_save_offers_state: int = run.rng.state
	run.floor_num = 1
	run.money = 0
	run.perks.clear()
	run.deck.clear()
	run.load_run()
	check(run.floor_num == 3 and run.round_idx == 1 and run.money == 17, "kayıt: kat/bölüm/altın")
	check(run.perks == ([&"midas", &"kalp"] as Array[StringName]), "kayıt: tılsımlar")
	check(run.deck == deck_before, "kayıt: deste (kaplamalı kart dahil)")
	check(run.bosses == bosses_before, "kayıt: patronlar")
	check(run.rng.state == after_save_offers_state, "kayıt: rastgele durum")
	check(run.has_saved_run(), "kayıtlı macera var")
	check(offers_before.size() == 3, "teklifler üretildi")


func _test_perk_effects() -> void:
	var s := Scoring.new()
	s.leveling = false
	s.drop_points = false
	var perks: Array[StringName] = []
	s.lines_cleared.connect(func(r: Dictionary) -> void: PerkEffects.apply_clear(r, perks))

	var plain := s.register_lock(1, {"cells": [], "piece": &"O"})
	check(plain["total"] == 100, "tılsımsız tek satır 100")
	s.register_lock(0)

	var gold := {"color": Color.YELLOW, "piece": &"T+gold", "tags": [&"gold"]}
	var crystal := {"color": Color.CYAN, "piece": &"L+crystal", "tags": [&"crystal"]}
	var glass := {"color": Color.WHITE, "piece": &"S+glass", "tags": [&"glass"]}
	var r := s.register_lock(1, {"cells": [gold, gold, crystal, glass], "piece": &"O"})
	check(r["money"] == 2, "2 altın blok 2 altın")
	check(r["chips"] == 150, "cam blok +50 çip")
	check(is_equal_approx(r["total_mult"], 1.5), "kristal +0,5 çarpan")
	check(r["total"] == 225, "150 × 1,5 = 225")
	s.register_lock(0)

	perks.assign([&"midas", &"billur"])
	r = s.register_lock(1, {"cells": [gold, crystal], "piece": &"O"})
	check(r["money"] == 2 and r["chips"] == 130, "Midas: altın ikiye katlanır, +30 çip")
	check(is_equal_approx(r["total_mult"], 2.0), "Billur: kristal +1 çarpan")
	s.register_lock(0)

	perks.assign([&"dortlu", &"cift", &"temiz"])
	r = s.register_lock(4, {"cells": [], "piece": &"I", "perfect": true})
	check(is_equal_approx(r["total_mult"], 8.0), "Dörtlü x2 ve Temiz x4 çarpılır")
	check(r["total"] == 6400, "800 × 8 = 6400")
	s.register_lock(0)
	r = s.register_lock(2, {"cells": [], "piece": &"I"})
	check(is_equal_approx(r["total_mult"], 3.0), "Çift: 2 satırda +2 çarpan")
	check(r["triggers"].size() == 1, "tetiklenen tılsım listelenir")
	s.register_lock(0)

	perks.assign([&"tepe", &"cubuk", &"sade"])
	r = s.register_lock(1, {"cells": [], "piece": &"T+gold", "deck_size": 5})
	check(r["chips"] == 220, "Tepe: kaplamalı T de sayılır (+120)")
	check(is_equal_approx(r["total_mult"], 2.5), "Sade: 5 kartlık destede +1,5 çarpan")
	s.register_lock(0)

	perks.assign([&"zincir"])
	s.register_lock(1, {"cells": [], "piece": &"O"})
	r = s.register_lock(1, {"cells": [], "piece": &"O"})
	check(is_equal_approx(r["total_mult"], 1.5), "Zincir: kombo 1'de +0,5 çarpan")

	var mods := PerkEffects.round_modifiers([&"kumsaati", &"agir", &"yikim"] as Array[StringName])
	check(mods["extra_time"] == 20.0 and mods["speed_factor"] == 1.3, "bölüm değiştiricileri")
	check(mods["bomb_radius"] == 2, "Yıkım bomba yarıçapı 2")
	for id in PerkDB.all_ids():
		var info := PerkDB.get_perk(id)
		check(info.has("name") and info.has("desc") and info["price"] > 0, "tılsım verisi: %s" % id)


# =============================================================================
# Oyun sahnesi
# =============================================================================

func _open_game() -> Node:
	if current_scene != null:
		current_scene.queue_free()
		await process_frame
	var game: Node = load("res://scenes/game.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	await process_frame
	return game


## Alt satırı soldaki 4 kare hariç doldurur ve yatay I'yı oraya kilitler.
func _clear_bottom_with_i(game: Node) -> void:
	var bottom := Board.HEIGHT - 1
	for x in range(4, Board.WIDTH):
		game.board.set_cell(x, bottom, {"color": Color.RED, "piece": &"Z", "tags": []})
	game.piece = ActivePiece.new(PieceLibrary.get_def(&"I"), Vector2i(0, bottom - 1))
	game._lock_piece()


func _test_round_flow() -> void:
	run.start_new_run(2024)
	var game := await _open_game()
	check(game.run_mode, "macera modunda açılmalı")
	check(game.target == 500 and absf(game.time_left - 90.0) < 0.5, "hedef ve süre")
	check(game.next_count == 3 and game.hold_enabled, "normal bölümde tut ve sıradaki açık")
	game.scoring.score = game.target - 50
	_clear_bottom_with_i(game)
	check(game.state == game.State.CLEARING, "satır silinmeye başlamalı")
	check(game._target_reached, "hedefe ulaşıldı")
	await create_timer(game.LINE_CLEAR_DELAY + 0.15).timeout
	check(game.state == game.State.ROUND_WON, "bölüm kazanılmalı")
	check(not game._overlay.is_open(), "panelden önce kutlama")
	check(game._view.fx.active_count() > 0, "kırılma/konfeti efektleri oluşmalı")
	await create_timer(game.WIN_DELAY + 0.2).timeout
	check(game._overlay.title_text() == "BÖLÜM TAMAM!", "kazanma paneli")
	check(run.round_idx == 1, "sonraki bölüme geçilmeli")
	check(run.money > run.START_MONEY, "ödül altını eklenmeli")
	var shop_button: Button = game._overlay.button("DÜKKÂNA GİT")
	check(shop_button != null, "dükkân düğmesi")
	shop_button.pressed.emit()
	await process_frame
	await process_frame
	check(current_scene != null and current_scene.scene_file_path == "res://scenes/shop.tscn",
			"dükkân sahnesi açılmalı")


func _test_timeout() -> void:
	run.start_new_run(31)
	var game := await _open_game()
	game.time_left = 0.01
	for _i in range(120):  # Başsız modda kareler çok kısa sürebilir.
		await process_frame
		if game.state != game.State.PLAYING:
			break
	check(game.state == game.State.GAME_OVER, "süre dolunca bölüm kaybedilir")
	check(game._overlay.title_text() == "MACERA BİTTİ", "macera bitti paneli")
	check(not run.has_saved_run(), "kaybedince kayıt silinmeli")


func _test_bomb() -> void:
	run.start_new_run(41)
	var game := await _open_game()
	var bottom := Board.HEIGHT - 1
	# Bombanın etrafına 3×2 blok koy (bomba ortadaki boşluğa düşer).
	for y in [bottom - 1, bottom]:
		for x in [3, 4, 5]:
			if not (x == 4 and y == bottom - 1):
				game.board.set_cell(x, y, {"color": Color.RED, "piece": &"Z", "tags": []})
	game.board.set_cell(8, bottom, {"color": Color.RED, "piece": &"Z", "tags": []})
	var before: int = game.scoring.score
	game.piece = ActivePiece.new(PieceLibrary.get_def(&"BOMB"), Vector2i(4, bottom - 1))
	game._lock_piece()
	check(game.board.get_cell(3, bottom) == null and game.board.get_cell(5, bottom - 1) == null,
			"bomba çevresini patlatmalı")
	check(game.board.get_cell(4, bottom - 1) == null, "bomba kendisi de yok olmalı")
	check(game.board.get_cell(8, bottom) != null, "uzaktaki blok kalmalı")
	check(game.scoring.score == before + 6 * 10, "patlayan her blok 10 puan")
	check(game.state == game.State.PLAYING and game.piece != null, "oyun sürmeli")


func _test_heart() -> void:
	run.start_new_run(51)
	run.perks = [&"kalp"] as Array[StringName]
	var game := await _open_game()
	for y in range(Board.HEIGHT):
		for x in range(Board.WIDTH - 1):
			game.board.set_cell(x, y, {"color": Color.RED, "piece": &"Z", "tags": []})
	game._top_out()
	check(game.state == game.State.PLAYING, "Yedek Kalp kurtarmalı")
	check(not run.perks.has(&"kalp"), "Yedek Kalp tükenmeli")
	check(game.board.get_cell(0, 0) == null and game.board.get_cell(0, Board.HEIGHT - 1) != null,
			"üst kısım temizlenip alt satırlar kalmalı")
	game._top_out()
	check(game.state == game.State.GAME_OVER, "ikinci taşmada macera biter")


func _test_rescue() -> void:
	run.start_new_run(91)
	run.round_idx = 1
	check(run.current_kind() == "rescue" and run.birds_for(1) == 2, "2. bölüm kurtarma")
	check(run.birds_for(6) == 4 and run.prefill_rows_for(1) == 4, "kafes ve dolu satır sayıları")
	var game := await _open_game()
	check(game.rescue_total == 2 and game.rescued == 0, "kurtarılacak 2 kuş")
	var cages := {}
	for y in range(Board.HEIGHT):
		for x in range(Board.WIDTH):
			var c: Variant = game.board.get_cell(x, y)
			if c != null and (c["tags"] as Array).has(&"cage"):
				if not cages.has(c["cage"]):
					cages[c["cage"]] = []
				cages[c["cage"]].append(Vector2i(x, y))
	check(cages.size() == 2, "tahtada 2 kafes")
	var top_rows := {}
	for id in cages:
		check(cages[id].size() == 4, "kafes 2×2 kaplar")
		var top_y := Board.HEIGHT
		for p in cages[id]:
			top_y = mini(top_y, p.y)
		top_rows[top_y] = true
		check(top_y >= Board.HEIGHT - run.prefill_rows_for(1), "kafes dolu satırların içinde")
	check(top_rows.size() == cages.size(), "kafesler farklı derinliklerde (tek silme hepsini açmaz)")
	check(game.board.full_rows().is_empty(), "başlangıçta dolu satır olmamalı")
	check(game.board.count_cells_except(&"wall") > Board.WIDTH * 3, "alt satırlar dolu")
	var ids: Array = cages.keys()
	var money_before: int = run.money
	# Birinci kafes: satırı silinince açılır.
	# Yalnızca birinci kafesin geçtiği bir satırı seç (ikisi aynı satırda olabilir).
	var other_rows := {}
	for p in cages[ids[1]]:
		other_rows[p.y] = true
	var row: int = -1
	for p in cages[ids[0]]:
		if not other_rows.has(p.y):
			row = p.y
	if row == -1:  # Aynı satırlardalar: ikincisini elle kaldırıp sayaçtan düş.
		game._remove_cage_cells(ids[1])
		game.rescue_total = 1
		row = cages[ids[0]][0].y
	game._collect_cages([row] as Array[int])
	check(game._pending_cages.size() == 1, "silinen satırdaki kafes not edilir")
	game._open_pending_cages()
	check(game.rescued == 1 and run.money == money_before + 1, "kuş kurtarılır, +1 altın")
	for p in cages[ids[0]]:
		check(game.board.get_cell(p.x, p.y) == null, "kafesin tüm parçaları kırılır")
	if game.rescue_total == 2:
		check(not game._target_reached, "tek kuşla bölüm bitmez")
		# İkinci kafes: bomba ile.
		game._explode([cages[ids[1]][0]] as Array[Vector2i])
	check(game.rescued == game.rescue_total and game._target_reached,
			"son kuş kurtarılınca hedef tamam")
	check(game._goal_text().begins_with("Kurtarılan kuş: %d / %d" % [game.rescued,
			game.rescue_total]), "panel metni kuş sayısı")
	game._celebrate_win()
	await create_timer(game.WIN_DELAY + 0.2).timeout
	check(game._overlay.title_text() == "BÖLÜM TAMAM!", "kurtarma bölümü kazanılır")


func _test_bosses() -> void:
	var expectations := {
		&"tas_duvar": func(g: Node) -> bool:
			var stones := 0
			for y in range(Board.HEIGHT):
				for x in range(Board.WIDTH):
					var c: Variant = g.board.get_cell(x, y)
					if c != null and (c["tags"] as Array).has(&"stone"):
						stones += 1
			return stones == 4 * (Board.WIDTH - 1),
		&"dar": func(g: Node) -> bool:
			var c: Variant = g.board.get_cell(Board.WIDTH - 1, Board.HEIGHT - 1)
			return c != null and (c["tags"] as Array).has(&"wall") \
					and g.piece.position.x + g.piece.def.box_size <= Board.WIDTH - 2,
		&"kelepce": func(g: Node) -> bool:
			return not g.hold_enabled and not g.ccw_enabled,
		&"sis": func(g: Node) -> bool:
			return g.next_count == 0,
		&"firtina": func(g: Node) -> bool:
			return is_equal_approx(g.scoring.speed_factor, 0.5),
		&"kabuk": func(g: Node) -> bool:
			return g.target == roundi(run.target_for(1, 2)) and g.target > 1000,
		&"yukselen": func(g: Node) -> bool:
			g._rise_timer = BossDB.RISE_INTERVAL - 0.001
			g._update_timer(0.01)
			return g.board.count_cells_except(&"wall") == Board.WIDTH - 1,
	}
	for boss_id: StringName in expectations:
		run.start_new_run(61)
		run.round_idx = 2
		run.bosses[0] = boss_id
		var game := await _open_game()
		check(game.boss == boss_id, "patron kuralı yüklenmeli: %s" % boss_id)
		check(expectations[boss_id].call(game), "patron etkisi: %s" % boss_id)
	check(BossDB.all_ids().size() == expectations.size(), "tüm patronlar test edildi")


func _test_quit_reverts() -> void:
	run.start_new_run(71)
	var saved_money: int = run.money
	var game := await _open_game()
	run.money += 10  # Bölüm içinde altın blok kazanıldığını varsay.
	game._pause()
	check(game.state == game.State.PAUSED, "duraklatılmalı")
	game.go_to_menu()
	await process_frame
	await process_frame
	check(run.money == saved_money, "yarıda bırakılan bölümün altını geri alınmalı")
	check(current_scene != null and current_scene.scene_file_path == "res://scenes/menu.tscn",
			"ana menüye dönülmeli")


# =============================================================================
# Harita, dükkân, menü
# =============================================================================

func _test_screens() -> void:
	run.start_new_run(81)
	run.money = 40
	if current_scene != null:
		current_scene.queue_free()
		await process_frame
	var shop: Node = load("res://scenes/shop.tscn").instantiate()
	root.add_child(shop)
	current_scene = shop
	await process_frame
	check(shop._perk_offers.size() == 3 and shop._card_offers.size() == 2, "dükkân teklifleri")
	var perk: StringName = shop._perk_offers[0]
	var price: int = PerkDB.get_perk(perk)["price"]
	shop._buy_perk(perk, price)
	check(run.perks.has(perk) and run.money == 40 - price, "tılsım satın alınmalı")
	var money_now: int = run.money
	shop._buy_perk(perk, price)
	check(run.money == money_now, "aynı teklif iki kez alınmamalı")
	var card: StringName = shop._card_offers[0]
	var deck_size: int = run.deck.size()
	shop._buy_card(card, CardDB.price_of(card))
	check(run.deck.size() == deck_size + 1 and run.deck.has(card), "kart desteye eklenmeli")
	money_now = run.money
	shop._reroll()
	check(run.money == money_now - 2 and shop._reroll_price == 3, "yenileme 2, sonra 3 altın")
	shop._deck_view.open(true)
	check(shop._deck_view.visible, "kart silme ekranı açılmalı")
	await process_frame
	check(shop._deck_view.size == shop.size and shop.size.y > 0,
			"kart silme ekranı tüm ekranı kaplamalı")
	var card_buttons: Array = shop._deck_view._grid.get_children()
	check(card_buttons.size() == run.deck.size(), "destedeki her kart gösterilmeli")
	money_now = run.money
	deck_size = run.deck.size()
	(card_buttons[0] as Button).pressed.emit()
	await process_frame
	check(run.deck.size() == deck_size - 1 and run.money == money_now - shop.REMOVE_PRICE,
			"kart silinip ücret alınmalı")
	check(shop._remove_used and not shop._deck_view.visible, "silme bir kez kullanılır")
	shop._continue()
	await process_frame
	await process_frame
	check(current_scene != null and current_scene.scene_file_path == "res://scenes/map.tscn",
			"DEVAM haritaya dönmeli")
	var map: Node = current_scene
	var deck_button := _find_button(map, "DESTE")
	check(deck_button != null, "DESTE düğmesi")
	deck_button.pressed.emit()
	await process_frame
	check(map._deck_view.visible and map._deck_view.size == map.size and map.size.y > 0,
			"deste ekranı tüm ekranı kaplamalı")
	check(map._deck_view._grid.get_child_count() == run.deck.size(), "deste kartları görünmeli")
	map._deck_view.hide()
	var start := _find_button(map, "BAŞLA")
	check(start != null, "BAŞLA düğmesi")
	start.pressed.emit()
	await process_frame
	await process_frame
	check(current_scene != null and current_scene.scene_file_path == "res://scenes/game.tscn",
			"BAŞLA bölümü açmalı")
	check(current_scene.run_mode, "bölüm macera modunda")

	# Menü: kayıtlı macera varken DEVAM ET görünür.
	current_scene.queue_free()
	await process_frame
	var menu: Node = load("res://scenes/menu.tscn").instantiate()
	root.add_child(menu)
	current_scene = menu
	await process_frame
	check(menu._continue_button.visible, "kayıtlı macerada DEVAM ET görünmeli")
	check(menu._run_button.text == "YENİ MACERA", "yeni macera düğmesi")
	var old_seed: int = run.rng.seed
	menu._on_new_run()
	check(menu._new_run_armed and current_scene == menu, "üzerine yazmadan önce onay istenmeli")
	check(run.rng.seed == old_seed, "onaysız yeni macera başlamamalı")


func check(cond: bool, msg: String) -> void:
	_checks += 1
	if not cond:
		_failures += 1
		printerr("HATA: " + msg)


func _find_button(node: Node, prefix: String) -> Button:
	for child in node.get_children():
		if child is Button and (child as Button).text.begins_with(prefix):
			return child
		var found := _find_button(child, prefix)
		if found != null:
			return found
	return null
