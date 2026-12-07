extends Node
## Kalıcı veriler: en iyi skor ve ayarlar. `user://save.cfg` dosyasında saklanır.
## Proje ayarlarında "SaveData" adıyla autoload olarak kayıtlı; her sahneden
## `SaveData.best_score` gibi erişilebilir.

const PATH := "user://save.cfg"

var best_score := 0
var games_played := 0
var ghost_enabled := true
var shake_enabled := true
var vibration_enabled := true


func _ready() -> void:
	load_data()


func load_data() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		return
	best_score = cfg.get_value("stats", "best_score", 0)
	games_played = cfg.get_value("stats", "games_played", 0)
	ghost_enabled = cfg.get_value("settings", "ghost", true)
	shake_enabled = cfg.get_value("settings", "shake", true)
	vibration_enabled = cfg.get_value("settings", "vibration", true)


func save_data() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("stats", "best_score", best_score)
	cfg.set_value("stats", "games_played", games_played)
	cfg.set_value("settings", "ghost", ghost_enabled)
	cfg.set_value("settings", "shake", shake_enabled)
	cfg.set_value("settings", "vibration", vibration_enabled)
	cfg.save(PATH)


## Oyun bitince çağrılır. Yeni rekorsa true döner.
func submit_score(score: int) -> bool:
	games_played += 1
	var record := score > best_score
	if record:
		best_score = score
	save_data()
	return record


func reset_best() -> void:
	best_score = 0
	save_data()


## Telefonda kısa titreşim (ayar açıksa).
func vibrate(ms: int) -> void:
	if vibration_enabled and OS.has_feature("mobile"):
		Input.vibrate_handheld(ms)
