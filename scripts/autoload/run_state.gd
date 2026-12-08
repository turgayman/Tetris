extends Node
## Macera (roguelike koşusu) durumu. "Run" adıyla autoload.
##
## Bir macera 6 kattan oluşur; her katta 3 bölüm var: Küçük, Büyük, Patron.
## Bölümler arasında dükkâna uğranır. Durum her bölüm başında ve dükkândan
## çıkarken `user://run.cfg` dosyasına kaydedilir; uygulama kapansa da devam
## edilebilir.

const SAVE_PATH := "user://run.cfg"
const FLOORS := 6
const ROUND_NAMES := ["Küçük Bölüm", "Kurtarma", "Patron"]
const TARGET_BASE := 500.0
const TARGET_GROWTH := 1.6
const TARGET_ROUND_MULT := [1.0, 1.5, 2.0]
const ROUND_TIME := [90.0, 120.0, 105.0]
const ROUND_REWARD := [3, 4, 6]
const START_MONEY := 4
const MAX_PERKS := 5
const TIME_MONEY_STEP := 15.0  ## Kalan her 15 sn için +1 altın
const INTEREST_STEP := 5  ## Her 5 altın için +1 faiz

## "classic" ya da "run". Oyun sahnesi hangi kuralla oynayacağını buradan okur.
var mode := "classic"
var active := false
var floor_num := 1
var round_idx := 0
var money := START_MONEY
var deck: Array[StringName] = []
var perks: Array[StringName] = []
var bosses: Array[StringName] = []  ## Her katın patronu
var rounds_won := 0
var total_score := 0
var best_clear := 0
var victory := false
var rng := RandomNumberGenerator.new()


func _ready() -> void:
	load_run()


# =============================================================================
# Macera akışı
# =============================================================================

func start_classic() -> void:
	mode = "classic"


func start_new_run(seed_value: int = 0) -> void:
	mode = "run"
	active = true
	victory = false
	floor_num = 1
	round_idx = 0
	money = START_MONEY
	deck = PieceLibrary.starter_deck()
	perks.clear()
	rounds_won = 0
	total_score = 0
	best_clear = 0
	if seed_value == 0:
		rng.randomize()
	else:
		rng.seed = seed_value
	# Her kat için farklı patron (tekrar etmeden, havuz biterse yeniden karıştır).
	bosses.clear()
	var pool := BossDB.all_ids()
	while bosses.size() < FLOORS:
		_shuffle(pool)
		for b in pool:
			if bosses.size() < FLOORS:
				bosses.append(b)
	save_run()


func continue_run() -> void:
	mode = "run"


func has_saved_run() -> bool:
	return active and not victory


func is_boss_round() -> bool:
	return round_idx == 2


func current_boss() -> StringName:
	return bosses[floor_num - 1] if is_boss_round() and bosses.size() >= floor_num else &""


func floor_boss(f: int) -> StringName:
	return bosses[f - 1] if bosses.size() >= f else &""


func target_for(f: int, r: int) -> int:
	var t: float = TARGET_BASE * pow(TARGET_GROWTH, f - 1) * TARGET_ROUND_MULT[r]
	if r == 2 and floor_boss(f) == &"kabuk":
		t *= 1.4
	return int(roundf(t / 50.0)) * 50


func current_target() -> int:
	return target_for(floor_num, round_idx)


## Bölüm türü: 2. bölüm "kurtarma" (kafesteki kuşları kurtar), diğerleri puan hedefli.
func round_kind(r: int) -> String:
	return "rescue" if r == 1 else "score"


func current_kind() -> String:
	return round_kind(round_idx)


## Kurtarma bölümünde kafes sayısı: katlar ilerledikçe artar (2, 2, 3, 3, 4, 4).
func birds_for(f: int) -> int:
	return 2 + floori((f - 1) / 2.0)


## Kurtarma bölümünde tahtanın altına önceden dolan satır sayısı.
func prefill_rows_for(f: int) -> int:
	return 4 + mini(floori((f - 1) / 2.0), 2)


func time_for(r: int) -> float:
	return ROUND_TIME[r] + PerkEffects.round_modifiers(perks)["extra_time"]


func current_time() -> float:
	return time_for(round_idx)


## Düşme hızı seviyesi: her kat biraz daha hızlı.
func current_speed_level() -> float:
	return 1.0 + (floor_num - 1) * 1.0 + round_idx * 0.5


## Bölüm kazanılınca alınacak altının dökümü.
func round_rewards(time_left: float) -> Array[Dictionary]:
	var mods := PerkEffects.round_modifiers(perks)
	var items: Array[Dictionary] = []
	items.append({"text": ROUND_NAMES[round_idx], "amount": ROUND_REWARD[round_idx]})
	var time_money := floori(time_left / TIME_MONEY_STEP)
	if mods["time_money_step"] > 0.0:
		time_money += floori(time_left / mods["time_money_step"])
	if time_money > 0:
		items.append({"text": "Kalan süre", "amount": time_money})
	var interest := mini(floori(float(money) / INTEREST_STEP), mods["interest_cap"])
	if interest > 0:
		items.append({"text": "Faiz", "amount": interest})
	if mods["round_bonus"] > 0:
		items.append({"text": "Kumbara", "amount": mods["round_bonus"]})
	return items


## Bölüm kazanıldı: ödülleri ver, sonraki bölüme geç. Zafer ise true döner.
func complete_round(score: int, time_left: float) -> bool:
	for item in round_rewards(time_left):
		money += item["amount"]
	rounds_won += 1
	total_score += score
	round_idx += 1
	if round_idx > 2:
		round_idx = 0
		floor_num += 1
	if floor_num > FLOORS:
		victory = true
		active = false
		_record_end(true)
		clear_saved_run()
		return true
	save_run()
	return false


## Bölüm kaybedildi: macera biter.
func fail_run(score: int) -> void:
	total_score += score
	active = false
	_record_end(false)
	clear_saved_run()


func _record_end(won: bool) -> void:
	var save := get_node_or_null("/root/SaveData")
	if save != null:
		save.record_run(floor_num if not won else FLOORS, won)


# =============================================================================
# Dükkân işlemleri
# =============================================================================

func can_afford(price: int) -> bool:
	return money >= price


func spend(price: int) -> bool:
	if money < price:
		return false
	money -= price
	return true


func add_perk(id: StringName) -> bool:
	if perks.size() >= MAX_PERKS or perks.has(id):
		return false
	perks.append(id)
	return true


func sell_perk(id: StringName) -> int:
	if not perks.has(id):
		return 0
	perks.erase(id)
	var value := PerkDB.sell_price(id)
	money += value
	return value


func remove_card(id: StringName) -> bool:
	if deck.size() <= 3:
		return false  # Çok küçük deste oyunu bozar.
	var i := deck.find(id)
	if i == -1:
		return false
	deck.remove_at(i)
	return true


## Yedek Kalp gibi tek kullanımlık tılsımları tüketir.
func consume_perk(id: StringName) -> void:
	perks.erase(id)


## Dükkân teklifleri. Sahip olunan tılsımlar tekrar çıkmaz.
func roll_perk_offers(count: int) -> Array[StringName]:
	var pool: Array[StringName] = []
	for id in PerkDB.all_ids():
		if not perks.has(id):
			# Nadirliğe göre ağırlık: yaygın 6, nadir 3, efsane 1.
			var weight: int = [0, 6, 3, 1][PerkDB.get_perk(id)["rarity"]]
			for _i in range(weight):
				pool.append(id)
	var result: Array[StringName] = []
	while result.size() < count and not pool.is_empty():
		var pick := pool[rng.randi_range(0, pool.size() - 1)]
		result.append(pick)
		var rest: Array[StringName] = []
		for x in pool:
			if x != pick:
				rest.append(x)
		pool = rest
	return result


func roll_card_offers(count: int) -> Array[StringName]:
	var result: Array[StringName] = []
	while result.size() < count:
		var c := CardDB.random_card(rng)
		if not result.has(c):
			result.append(c)
	return result


# =============================================================================
# Kayıt
# =============================================================================

func save_run() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("run", "active", active)
	cfg.set_value("run", "floor", floor_num)
	cfg.set_value("run", "round", round_idx)
	cfg.set_value("run", "money", money)
	cfg.set_value("run", "deck", _to_strings(deck))
	cfg.set_value("run", "perks", _to_strings(perks))
	cfg.set_value("run", "bosses", _to_strings(bosses))
	cfg.set_value("run", "rounds_won", rounds_won)
	cfg.set_value("run", "total_score", total_score)
	cfg.set_value("run", "best_clear", best_clear)
	cfg.set_value("run", "rng_seed", rng.seed)
	cfg.set_value("run", "rng_state", rng.state)
	cfg.save(SAVE_PATH)


func load_run() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	active = cfg.get_value("run", "active", false)
	floor_num = cfg.get_value("run", "floor", 1)
	round_idx = cfg.get_value("run", "round", 0)
	money = cfg.get_value("run", "money", START_MONEY)
	deck = _to_names(cfg.get_value("run", "deck", []))
	perks = _to_names(cfg.get_value("run", "perks", []))
	bosses = _to_names(cfg.get_value("run", "bosses", []))
	rounds_won = cfg.get_value("run", "rounds_won", 0)
	total_score = cfg.get_value("run", "total_score", 0)
	best_clear = cfg.get_value("run", "best_clear", 0)
	rng.seed = cfg.get_value("run", "rng_seed", 0)
	rng.state = cfg.get_value("run", "rng_state", 0)
	# Bozuk kayıt koruması.
	if deck.is_empty() or bosses.size() < FLOORS:
		active = false


func clear_saved_run() -> void:
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))


func _to_strings(arr: Array[StringName]) -> PackedStringArray:
	var out := PackedStringArray()
	for x in arr:
		out.append(String(x))
	return out


func _to_names(arr: Variant) -> Array[StringName]:
	var out: Array[StringName] = []
	for x in arr:
		out.append(StringName(x))
	return out


func _shuffle(arr: Array[StringName]) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp := arr[i]
		arr[i] = arr[j]
		arr[j] = tmp
