class_name Scoring
extends RefCounted
## Puan, seviye, satır ve kombo hesabı.
##
## `register_lock` her parça kilitlendiğinde bir "temizleme sonucu" sözlüğü
## döndürür ve `lines_cleared` sinyalini yayar. Roguelike katmanındaki perk'ler
## bu sonucu (özellikle `mult` ve `bonus`) değiştirerek puanı etkileyecek.

signal lines_cleared(result: Dictionary)
signal level_changed(level: int)

const LINE_POINTS := [0, 100, 300, 500, 800]
const COMBO_POINTS := 50
const SOFT_DROP_POINTS := 1
const HARD_DROP_POINTS := 2
const LABELS := ["", "Tek", "Çift!", "Üçlü!", "DÖRTLÜ!"]

var score: int = 0
var lines: int = 0
var level: int = 1
## -1: kombo yok. Art arda satır silen her parça komboyu 1 artırır.
var combo: int = -1
var lines_per_level: int = 10


func reset() -> void:
	score = 0
	lines = 0
	level = 1
	combo = -1


func add_soft_drop(cells: int) -> void:
	score += cells * SOFT_DROP_POINTS


func add_hard_drop(cells: int) -> void:
	score += cells * HARD_DROP_POINTS


## Parça kilitlendiğinde çağrılır. Satır silinmediyse boş sözlük döner.
func register_lock(cleared: int) -> Dictionary:
	if cleared <= 0:
		combo = -1
		return {}
	combo += 1
	var base: int = LINE_POINTS[mini(cleared, LINE_POINTS.size() - 1)] * level
	var combo_bonus: int = COMBO_POINTS * combo * level
	var result := {
		"lines": cleared,
		"base": base,
		"combo": combo,
		"combo_bonus": combo_bonus,
		"bonus": 0,
		"mult": 1.0,
		"label": LABELS[mini(cleared, LABELS.size() - 1)],
		"level_up": false,
	}
	# Perk'ler burada sonucu değiştirebilecek (sinyale bağlanıp result'u düzenleyerek).
	lines_cleared.emit(result)
	var raw: float = (result["base"] + result["combo_bonus"] + result["bonus"]) * result["mult"]
	var total := roundi(raw)
	result["total"] = total
	score += total
	lines += cleared
	var new_level := 1 + floori(float(lines) / lines_per_level)
	if new_level != level:
		level = new_level
		result["level_up"] = true
		level_changed.emit(level)
	return result


## Seviyeye göre bir satır düşme süresi (saniye). Seviye 1'de 1 sn.
func gravity_interval() -> float:
	var base := maxf(0.8 - (level - 1) * 0.007, 0.0)
	return maxf(pow(base, level - 1), 1.0 / 600.0)
