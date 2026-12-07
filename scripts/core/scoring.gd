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
## Macera modunda kapalı: seviye atlama yok, puan seviye ile çarpılmaz,
## düşürme puanı yok. Puan sadece satır silmekten (çip × çarpan) gelir.
var leveling := true
var drop_points := true
## Düşme hızı için kullanılan seviye (0 ise `level`). Ondalıklı olabilir.
var speed_level := 0.0
## Düşme süresi çarpanı: >1 yavaş, <1 hızlı.
var speed_factor := 1.0


func reset() -> void:
	score = 0
	lines = 0
	level = 1
	combo = -1


func add_soft_drop(cells: int) -> void:
	if drop_points:
		score += cells * SOFT_DROP_POINTS


func add_hard_drop(cells: int) -> void:
	if drop_points:
		score += cells * HARD_DROP_POINTS


## Parça kilitlendiğinde çağrılır. Satır silinmediyse boş sözlük döner.
## `context` sonuca eklenir (silinen hücreler, parça, süre...) ve perk'ler okur.
##
## Puan = (taban + kombo + bonus çip) × mult × xmult
##   mult: toplanan çarpan (1'den başlar), xmult: çarpılan çarpan.
func register_lock(cleared: int, context: Dictionary = {}) -> Dictionary:
	if cleared <= 0:
		combo = -1
		return {}
	combo += 1
	var lvl := level if leveling else 1
	var base: int = LINE_POINTS[mini(cleared, LINE_POINTS.size() - 1)] * lvl
	var combo_bonus: int = COMBO_POINTS * combo * lvl
	var result := {
		"lines": cleared,
		"base": base,
		"combo": combo,
		"combo_bonus": combo_bonus,
		"bonus": 0,
		"mult": 1.0,
		"xmult": 1.0,
		"triggers": [],
		"money": 0,
		"label": LABELS[mini(cleared, LABELS.size() - 1)],
		"level_up": false,
	}
	result.merge(context)
	# Perk'ler burada sonucu değiştirir (sinyale bağlanıp result'u düzenleyerek).
	lines_cleared.emit(result)
	var chips: int = result["base"] + result["combo_bonus"] + result["bonus"]
	var mult: float = result["mult"] * result["xmult"]
	result["chips"] = chips
	result["total_mult"] = mult
	var total := roundi(chips * mult)
	result["total"] = total
	score += total
	lines += cleared
	if not leveling:
		return result
	var new_level := 1 + floori(float(lines) / lines_per_level)
	if new_level != level:
		level = new_level
		result["level_up"] = true
		level_changed.emit(level)
	return result


## Seviyeye göre bir satır düşme süresi (saniye). Seviye 1'de 1 sn.
func gravity_interval() -> float:
	var lvl: float = speed_level if speed_level > 0.0 else float(level)
	var base := maxf(0.8 - (lvl - 1.0) * 0.007, 0.0)
	return maxf(pow(base, lvl - 1.0) * speed_factor, 1.0 / 600.0)
