extends Node

## Manages cozy sound effects (pooled players + per-SFX rate limiting) and looping countryside BGM.

const SFX_FILES: Dictionary = {
	"click": "res://assets/audio/sfx_click.wav",
	"plant": "res://assets/audio/sfx_plant.wav",
	"water": "res://assets/audio/sfx_water.wav",
	"weed": "res://assets/audio/sfx_weed.wav",
	"spray": "res://assets/audio/sfx_spray.wav",
	"fert": "res://assets/audio/sfx_fert.wav",
	"shovel": "res://assets/audio/sfx_shovel.wav",
	"harvest": "res://assets/audio/sfx_harvest.wav",
	"coin": "res://assets/audio/sfx_coin.wav",
	"steal": "res://assets/audio/sfx_steal.wav",
	"dog": "res://assets/audio/sfx_dog.wav",
	"levelup": "res://assets/audio/sfx_levelup.wav",
	"error": "res://assets/audio/sfx_error.wav",
}

const BGM_PATH: String = "res://assets/audio/bgm_farm.wav"
const SFX_POOL_SIZE: int = 6
const SFX_COOLDOWN_MS: int = 45

var sfx_enabled: bool = true
var bgm_enabled: bool = true

var _sfx_cache: Dictionary = {}
var _sfx_players: Array[AudioStreamPlayer] = []
var _sfx_cursor: int = 0
var _last_played_ms: Dictionary = {}
var _bgm_player: AudioStreamPlayer = null


func _ready() -> void:
	for i in range(SFX_POOL_SIZE):
		var p := AudioStreamPlayer.new()
		p.bus = "Master"
		p.volume_db = -4.0
		add_child(p)
		_sfx_players.append(p)

	for key in SFX_FILES:
		var path: String = SFX_FILES[key]
		if ResourceLoader.exists(path):
			_sfx_cache[key] = load(path)

	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.bus = "Master"
	_bgm_player.volume_db = -14.0
	add_child(_bgm_player)
	_bgm_player.finished.connect(_on_bgm_finished)

	if ResourceLoader.exists(BGM_PATH):
		_bgm_player.stream = load(BGM_PATH)
		if bgm_enabled and not DisplayServer.get_name().to_lower().contains("headless"):
			_bgm_player.play()


func play_sfx(sfx_name: String) -> void:
	if not sfx_enabled:
		return
	var stream: AudioStream = _sfx_cache.get(sfx_name, null)
	if stream == null:
		return
	var now_ms: int = Time.get_ticks_msec()
	if now_ms - int(_last_played_ms.get(sfx_name, -1000)) < SFX_COOLDOWN_MS:
		return
	_last_played_ms[sfx_name] = now_ms

	var p: AudioStreamPlayer = _sfx_players[_sfx_cursor]
	_sfx_cursor = (_sfx_cursor + 1) % _sfx_players.size()
	p.stream = stream
	p.pitch_scale = randf_range(0.96, 1.04)
	p.play()


func set_bgm_enabled(enabled: bool) -> void:
	bgm_enabled = enabled
	if _bgm_player == null or _bgm_player.stream == null:
		return
	if bgm_enabled:
		if not _bgm_player.playing:
			_bgm_player.play()
	else:
		_bgm_player.stop()


func set_sfx_enabled(enabled: bool) -> void:
	sfx_enabled = enabled


func _on_bgm_finished() -> void:
	if bgm_enabled and _bgm_player.stream != null:
		_bgm_player.play()
