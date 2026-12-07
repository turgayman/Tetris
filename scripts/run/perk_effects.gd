class_name PerkEffects
extends RefCounted
## Tılsımların ve özel blokların puanlamaya etkisi.
##
## `apply_clear` her satır silmede Scoring sonucunu değiştirir. Sıra:
##   1) çip eklemeleri, 2) toplanan çarpan, 3) çarpılan çarpan (xmult)
## Her tetiklenen etki `result.triggers`'a {perk, text} olarak eklenir; oyun
## bunları rozetleri parlatmak ve açıklama yazısı için kullanır.

const GOLD_MONEY := 1
const CRYSTAL_MULT := 0.5
const GLASS_CHIPS := 50


## `perks`: sahip olunan tılsım kimlikleri.
static func apply_clear(result: Dictionary, perks: Array[StringName]) -> void:
	var lines: int = result["lines"]
	var cells: Array = result.get("cells", [])
	var piece: StringName = PieceLibrary.base_of(result.get("piece", &""))
	var combo: int = result.get("combo", 0)
	var elapsed: float = result.get("time_elapsed", 0.0)
	var time_left: float = result.get("time_left", 999.0)
	var deck_size: int = result.get("deck_size", 7)

	# --- Özel bloklar ---
	var gold := 0
	var crystal := 0
	var glass := 0
	for cell in cells:
		var tags: Array = cell.get("tags", [])
		if tags.has(&"gold"):
			gold += 1
		if tags.has(&"crystal"):
			crystal += 1
		if tags.has(&"glass"):
			glass += 1
	if gold > 0:
		var per := GOLD_MONEY * (2 if perks.has(&"midas") else 1)
		result["money"] += gold * per
		if perks.has(&"midas"):
			_chips(result, &"midas", gold * 30)
	if glass > 0:
		_chips(result, &"", glass * GLASS_CHIPS, "Cam")
	if crystal > 0:
		var per_c := 1.0 if perks.has(&"billur") else CRYSTAL_MULT
		_mult(result, &"billur" if perks.has(&"billur") else &"", crystal * per_c, "Kristal")

	# --- Çip veren tılsımlar ---
	for id in perks:
		match id:
			&"tekci":
				if lines == 1:
					_chips(result, id, 80)
			&"tepe":
				if piece == &"T":
					_chips(result, id, 120)
			&"kalabalik":
				_chips(result, id, 8 * deck_size)
			&"durbun":
				_chips(result, id, 20)

	# --- Toplanan çarpanlar ---
	for id in perks:
		match id:
			&"cift":
				if lines == 2:
					_mult(result, id, 2.0)
			&"uclu":
				if lines == 3:
					_mult(result, id, 3.0)
			&"zincir":
				if combo > 0:
					_mult(result, id, 0.5 * combo)
			&"erken":
				if elapsed <= 30.0:
					_mult(result, id, 1.5)
			&"planci":
				if not result.get("held", false):
					_mult(result, id, 1.0)
			&"koleksiyon":
				_mult(result, id, 0.4 * perks.size())
			&"sade":
				if deck_size < 7:
					_mult(result, id, 0.75 * (7 - deck_size))
			&"cubuk":
				if piece == &"I":
					_mult(result, id, 2.0)

	# --- Çarpılan çarpanlar ---
	for id in perks:
		match id:
			&"dortlu":
				if lines >= 4:
					_xmult(result, id, 2.0)
			&"temiz":
				if result.get("perfect", false):
					_xmult(result, id, 4.0)
			&"sondakika":
				if time_left <= 20.0:
					_xmult(result, id, 2.0)


## Bölüm başında uygulanan kural değişiklikleri.
static func round_modifiers(perks: Array[StringName]) -> Dictionary:
	return {
		"extra_time": 20.0 if perks.has(&"kumsaati") else 0.0,
		"speed_factor": 1.3 if perks.has(&"agir") else 1.0,
		"bomb_radius": 2 if perks.has(&"yikim") else 1,
		"bomb_chips": 20 if perks.has(&"yikim") else 10,
		"interest_cap": 10 if perks.has(&"tefeci") else 5,
		"round_bonus": 3 if perks.has(&"kumbara") else 0,
		"time_money_step": 10.0 if perks.has(&"hirsiz") else 0.0,
		"min_preview": 2 if perks.has(&"durbun") else 0,
	}


static func _chips(result: Dictionary, perk: StringName, amount: int, label := "") -> void:
	result["bonus"] += amount
	_trigger(result, perk, "+%d" % amount, label)


static func _mult(result: Dictionary, perk: StringName, amount: float, label := "") -> void:
	result["mult"] += amount
	_trigger(result, perk, "+%s çarpan" % _fmt(amount), label)


static func _xmult(result: Dictionary, perk: StringName, factor: float, label := "") -> void:
	result["xmult"] *= factor
	_trigger(result, perk, "x%s" % _fmt(factor), label)


static func _trigger(result: Dictionary, perk: StringName, text: String, label: String) -> void:
	var name := label if label != "" else String(PerkDB.get_perk(perk).get("name", ""))
	result["triggers"].append({"perk": perk, "text": "%s %s" % [name, text]})


static func _fmt(x: float) -> String:
	return str(int(x)) if is_equal_approx(x, roundf(x)) else "%.1f" % x
