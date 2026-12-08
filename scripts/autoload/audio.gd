extends Node
## Ses efektleri ve müzik. "Audio" adıyla autoload.
## Tüm sesler projede `tools/make_audio.py` ile sentezlendi (harici kaynak yok).
## Dosyası olmayan ses sessizce atlanır.

const SFX := [
	&"move", &"rotate", &"lock", &"drop", &"hold", &"clear", &"clear4", &"level",
	&"coin", &"buy", &"error", &"click", &"bomb", &"tick", &"target", &"win",
	&"victory", &"gameover", &"rise", &"heart", &"bird", &"combo", &"shatter", &"place",
	&"pick",
]
const MUSIC := [&"menu", &"game"]
const POOL_SIZE := 10
const SFX_DB := -4.0
const MUSIC_DB := -10.0

var _streams: Dictionary = {}
var _music_streams: Dictionary = {}
var _pool: Array[AudioStreamPlayer] = []
var _next := 0
var _music: AudioStreamPlayer
var _music_name: StringName = &""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for id in SFX:
		var path := "res://audio/sfx/%s.wav" % id
		if ResourceLoader.exists(path):
			_streams[id] = load(path)
	for id in MUSIC:
		var path := "res://audio/music/%s.ogg" % id
		if ResourceLoader.exists(path):
			var s: AudioStream = load(path)
			if s is AudioStreamOggVorbis:
				(s as AudioStreamOggVorbis).loop = true
			_music_streams[id] = s
	for _i in range(POOL_SIZE):
		var p := AudioStreamPlayer.new()
		p.volume_db = SFX_DB
		add_child(p)
		_pool.append(p)
	_music = AudioStreamPlayer.new()
	_music.volume_db = MUSIC_DB
	add_child(_music)


func play(id: StringName, pitch := 1.0) -> void:
	if not SaveData.sfx_enabled or not _streams.has(id):
		return
	var player: AudioStreamPlayer = null
	for p in _pool:
		if not p.playing:
			player = p
			break
	if player == null:
		player = _pool[_next]
		_next = (_next + 1) % _pool.size()
	player.stream = _streams[id]
	player.pitch_scale = pitch
	player.play()


func play_music(id: StringName) -> void:
	_music_name = id
	if not SaveData.music_enabled or not _music_streams.has(id):
		_music.stop()
		return
	if _music.stream == _music_streams[id] and _music.playing:
		return
	_music.stream = _music_streams[id]
	_music.play()


## Ayarlar değişince çağrılır.
func refresh() -> void:
	if SaveData.music_enabled:
		var id := _music_name
		_music_name = &""
		_music.stop()
		play_music(id)
	else:
		_music.stop()
