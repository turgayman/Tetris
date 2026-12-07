extends SceneTree
## Çekirdek mantık testleri. Çalıştırmak için proje klasöründe:
##   godot --headless --import                       (ilk sefer, sınıfları tanıtmak için)
##   godot --headless --script res://tests/test_core.gd

var _failures := 0
var _checks := 0


func _init() -> void:
	test_rotation_cycles()
	test_spawn_shapes()
	test_board_collision()
	test_line_clear()
	test_bag_is_fair()
	test_bag_add_remove()
	test_scoring()
	test_wall_kick()
	print("\n%d kontrol, %d hata" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)


func check(cond: bool, msg: String) -> void:
	_checks += 1
	if not cond:
		_failures += 1
		printerr("HATA: " + msg)


func test_rotation_cycles() -> void:
	for id in PieceLibrary.starter_deck():
		var def := PieceLibrary.get_def(id)
		for r in range(4):
			var cells := def.get_cells(r)
			check(cells.size() == 4, "%s/%d: 4 kare olmalı" % [id, r])
			for c in cells:
				var inside := c.x >= 0 and c.y >= 0 and c.x < def.box_size and c.y < def.box_size
				check(inside, "%s/%d: kare kutu dışında %s" % [id, r, c])
	# T saat yönünde dönünce sağa bakmalı.
	var t := PieceLibrary.get_def(&"T").get_cells(1)
	var expected: Array[Vector2i] = [Vector2i(1, 0), Vector2i(1, 1), Vector2i(2, 1), Vector2i(1, 2)]
	check(_same_cells(t, expected), "T dönüş 1 yanlış: %s" % [t])


func test_spawn_shapes() -> void:
	var board := Board.new()
	for id in PieceLibrary.starter_deck():
		var def := PieceLibrary.get_def(id)
		var x := floori((Board.WIDTH - def.box_size) / 2.0)
		check(board.can_place(def.get_cells(0), Vector2i(x, 1)), "%s boş tahtada doğabilmeli" % id)


func test_board_collision() -> void:
	var board := Board.new()
	var o := PieceLibrary.get_def(&"O").get_cells(0)
	check(not board.can_place(o, Vector2i(-1, 5)), "sol duvar")
	check(not board.can_place(o, Vector2i(Board.WIDTH - 1, 5)), "sağ duvar")
	check(not board.can_place(o, Vector2i(0, Board.HEIGHT - 1)), "zemin")
	check(board.can_place(o, Vector2i(0, Board.HEIGHT - 2)), "zemine oturma")
	board.place(o, Vector2i(0, Board.HEIGHT - 2), {"color": Color.RED})
	check(not board.can_place(o, Vector2i(1, Board.HEIGHT - 2)), "dolu hücre")


func test_line_clear() -> void:
	var board := Board.new()
	var bottom := Board.HEIGHT - 1
	for x in range(Board.WIDTH):
		board.set_cell(x, bottom, {"color": Color.RED})
		if x != 3:
			board.set_cell(x, bottom - 1, {"color": Color.BLUE})
	board.set_cell(5, bottom - 2, {"color": Color.GREEN})
	var full := board.full_rows()
	check(full == ([bottom] as Array[int]), "sadece en alt satır dolu olmalı: %s" % [full])
	board.remove_rows(full)
	check(board.get_cell(3, bottom) == null, "üst satır aşağı kaymalı (boşluk)")
	check(board.get_cell(0, bottom)["color"] == Color.BLUE, "üst satır aşağı kaymalı (renk)")
	check(board.get_cell(5, bottom - 1)["color"] == Color.GREEN, "2 üst satır da kaymalı")
	check(board.get_cell(5, bottom - 2) == null, "en üst boş satır")


func test_bag_is_fair() -> void:
	var bag := PieceBag.new()
	bag.setup(PieceLibrary.starter_deck(), 12345)
	for _round in range(5):
		var seen := {}
		for _i in range(7):
			seen[bag.draw()] = true
		check(seen.size() == 7, "her 7'lik turda 7 farklı parça gelmeli")


func test_bag_add_remove() -> void:
	var bag := PieceBag.new()
	bag.setup(PieceLibrary.starter_deck(), 1)
	bag.add_card(&"T")
	check(bag.deck.size() == 8, "kart eklenmeli")
	check(bag.remove_card(&"S"), "kart çıkarılmalı")
	check(not bag.remove_card(&"S"), "olmayan kart çıkarılamaz")
	var only: Array[StringName] = [&"O"]
	bag.setup(only, 1)
	check(not bag.remove_card(&"O"), "son kart çıkarılamaz")
	check(bag.peek(3) == ([&"O", &"O", &"O"] as Array[StringName]), "tek kartlı deste")


func test_scoring() -> void:
	var s := Scoring.new()
	check(s.register_lock(0).is_empty(), "satırsız kilit boş sonuç")
	var r := s.register_lock(4)
	check(r["total"] == 800, "seviye 1 dörtlü = 800, gelen %s" % r["total"])
	r = s.register_lock(1)
	check(r["combo"] == 1 and r["total"] == 150, "kombo 1: 100 + 50, gelen %s" % r["total"])
	s.register_lock(0)
	check(s.combo == -1, "kombo sıfırlanmalı")
	s.register_lock(4)
	check(s.lines == 9 and s.level == 1, "9 satır, seviye 1")
	r = s.register_lock(1)
	check(s.level == 2 and r["level_up"], "10. satırda seviye 2")
	check(is_equal_approx(Scoring.new().gravity_interval(), 1.0), "seviye 1 hızı 1 sn")
	# Perk kancası: sinyal üzerinden çarpan değiştirilebilmeli.
	var p := Scoring.new()
	p.lines_cleared.connect(func(res: Dictionary) -> void: res["mult"] = 2.0)
	check(p.register_lock(1)["total"] == 200, "perk çarpanı uygulanmalı")


func test_wall_kick() -> void:
	# Sağ duvara yaslanmış dikey I parçası döndürülünce duvardan itilmeli.
	var board := Board.new()
	var i_def := PieceLibrary.get_def(&"I")
	var pos := Vector2i(Board.WIDTH - 3, 5)  # dikey I (durum 1) x = pos.x + 2 = son sütun
	check(board.can_place(i_def.get_cells(1), pos), "dikey I sağ duvarda durabilmeli")
	check(not board.can_place(i_def.get_cells(2), pos), "tekmesiz dönüş sığmamalı")
	var kicked := false
	for k in RotationSystem.get_kicks(i_def.kick_type, 1, 2):
		if board.can_place(i_def.get_cells(2), pos + k):
			kicked = true
			break
	check(kicked, "duvar tekmesi bir yer bulmalı")


func _same_cells(a: Array[Vector2i], b: Array[Vector2i]) -> bool:
	if a.size() != b.size():
		return false
	for c in a:
		if not b.has(c):
			return false
	return true
