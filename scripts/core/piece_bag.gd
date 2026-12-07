class_name PieceBag
extends RefCounted
## Oyuncunun parça "destesi".
##
## `deck`, oyuncunun sahip olduğu kartlardır (parça kimlikleri). Deste bittikçe
## karıştırılıp sıraya eklenir. Başlangıçta 7 parçadan birer tane olduğu için
## bu, bilinen "7'li torba" sistemine denk gelir. Roguelike katmanında dükkândan
## parça ekleyip çıkararak desteyi değiştireceğiz.

signal deck_changed

var deck: Array[StringName] = []
var _queue: Array[StringName] = []
var _rng := RandomNumberGenerator.new()


## `seed_value` 0 ise rastgele tohum kullanılır.
func setup(cards: Array[StringName], seed_value: int = 0) -> void:
	deck = cards.duplicate()
	_queue.clear()
	if seed_value == 0:
		_rng.randomize()
	else:
		_rng.seed = seed_value
	deck_changed.emit()


func draw() -> StringName:
	_ensure(1)
	if _queue.is_empty():
		return &""
	return _queue.pop_front()


## Sıradaki `count` parçayı çekmeden gösterir.
func peek(count: int) -> Array[StringName]:
	_ensure(count)
	var result: Array[StringName] = []
	for i in range(mini(count, _queue.size())):
		result.append(_queue[i])
	return result


## Desteye kart ekler. Değişiklik bir sonraki karıştırmada devreye girer.
func add_card(id: StringName) -> void:
	deck.append(id)
	deck_changed.emit()


## Desteden bir kart çıkarır. Destede en az bir kart kalmalı.
func remove_card(id: StringName) -> bool:
	if deck.size() <= 1:
		return false
	var index := deck.find(id)
	if index == -1:
		return false
	deck.remove_at(index)
	deck_changed.emit()
	return true


func _ensure(count: int) -> void:
	if deck.is_empty():
		push_error("PieceBag: deste boş!")
		return
	while _queue.size() < count:
		var batch: Array[StringName] = deck.duplicate()
		_shuffle(batch)
		_queue.append_array(batch)


## Fisher–Yates; kendi RNG'mizi kullanıyoruz ki tohumla tekrar üretilebilsin.
func _shuffle(arr: Array[StringName]) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := _rng.randi_range(0, i)
		var tmp := arr[i]
		arr[i] = arr[j]
		arr[j] = tmp
