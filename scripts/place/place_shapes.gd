class_name PlaceShapes
extends RefCounted
## Yerleştirme modundaki parça şekilleri. Parçalar döndürülmez; her yönü ayrı
## şekil olarak listede. Ağırlık: sık çıkanlar küçük/orta parçalar.

const COLORS: Array[Color] = [
	Color("e07a5f"), Color("f2cc8f"), Color("3d9ebd"), Color("81b29a"),
	Color("c94c6d"), Color("5a6fbf"), Color("e9a03b"), Color("8fdcf0"),
]

## [hücreler, ağırlık]
const SHAPES := [
	[[Vector2i(0, 0)], 3],
	[[Vector2i(0, 0), Vector2i(1, 0)], 5],
	[[Vector2i(0, 0), Vector2i(0, 1)], 5],
	[[Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0)], 5],
	[[Vector2i(0, 0), Vector2i(0, 1), Vector2i(0, 2)], 5],
	[[Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0)], 4],
	[[Vector2i(0, 0), Vector2i(0, 1), Vector2i(0, 2), Vector2i(0, 3)], 4],
	[[Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0), Vector2i(4, 0)], 2],
	[[Vector2i(0, 0), Vector2i(0, 1), Vector2i(0, 2), Vector2i(0, 3), Vector2i(0, 4)], 2],
	[[Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)], 6],
	[[Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(0, 1), Vector2i(1, 1),
			Vector2i(2, 1), Vector2i(0, 2), Vector2i(1, 2), Vector2i(2, 2)], 2],
	[[Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(0, 1), Vector2i(1, 1),
			Vector2i(2, 1)], 3],
	[[Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(0, 2),
			Vector2i(1, 2)], 3],
	# Küçük köşeler (3 kare)
	[[Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1)], 4],
	[[Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1)], 4],
	[[Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1)], 4],
	[[Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)], 4],
	# Büyük köşeler (5 kare)
	[[Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(0, 1), Vector2i(0, 2)], 2],
	[[Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(2, 1), Vector2i(2, 2)], 2],
	[[Vector2i(0, 0), Vector2i(0, 1), Vector2i(0, 2), Vector2i(1, 2), Vector2i(2, 2)], 2],
	[[Vector2i(2, 0), Vector2i(2, 1), Vector2i(0, 2), Vector2i(1, 2), Vector2i(2, 2)], 2],
	# L (4 kare)
	[[Vector2i(0, 0), Vector2i(0, 1), Vector2i(0, 2), Vector2i(1, 2)], 3],
	[[Vector2i(1, 0), Vector2i(1, 1), Vector2i(1, 2), Vector2i(0, 2)], 3],
	[[Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(0, 1)], 3],
	[[Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(2, 1)], 3],
	# T
	[[Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(1, 1)], 3],
	[[Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1)], 3],
	[[Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(0, 2)], 2],
	[[Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(1, 2)], 2],
	# S / Z
	[[Vector2i(1, 0), Vector2i(2, 0), Vector2i(0, 1), Vector2i(1, 1)], 2],
	[[Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(2, 1)], 2],
	[[Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(1, 2)], 2],
	[[Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(0, 2)], 2],
]


static func cells_of(index: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for c in SHAPES[index][0]:
		out.append(c)
	return out


static func size_of(index: int) -> Vector2i:
	var m := Vector2i.ZERO
	for c: Vector2i in SHAPES[index][0]:
		m = m.max(c + Vector2i.ONE)
	return m


static func random_index(rng: RandomNumberGenerator) -> int:
	var total := 0
	for s in SHAPES:
		total += s[1]
	var pick := rng.randi_range(0, total - 1)
	for i in range(SHAPES.size()):
		pick -= SHAPES[i][1]
		if pick < 0:
			return i
	return 0


## Yeni el: üç parça. En az biri tahtaya sığsın diye birkaç deneme yapılır;
## yine olmazsa sığan bir şekil zorla eklenir (tahtada hiç yer yoksa oyun biter).
static func deal(rng: RandomNumberGenerator, board: PlaceBoard, count := 3) -> Array[Dictionary]:
	var hand: Array[Dictionary] = []
	var any_fit := false
	for _attempt in range(8):
		hand.clear()
		any_fit = false
		for _i in range(count):
			var idx := random_index(rng)
			hand.append({"shape": idx, "color": COLORS[rng.randi_range(0, COLORS.size() - 1)]})
			if board.fits_anywhere(cells_of(idx)):
				any_fit = true
		if any_fit:
			return hand
	var order: Array = range(SHAPES.size())
	for i in range(order.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp: int = order[i]
		order[i] = order[j]
		order[j] = tmp
	for idx: int in order:
		if board.fits_anywhere(cells_of(idx)):
			hand[rng.randi_range(0, count - 1)]["shape"] = idx
			break
	return hand


## Satır/sütun silme puanı: aynı anda daha çok çizgi katlanarak artar.
static func clear_points(lines: int) -> int:
	return [0, 100, 300, 600, 1000, 1500, 2100][mini(lines, 6)] + maxi(lines - 6, 0) * 700
