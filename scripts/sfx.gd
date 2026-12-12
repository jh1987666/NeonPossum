extends Node

# Global audio. Registered as the "Sfx" autoload, so any script can call
# Sfx.play("jump"), Sfx.start_music(), etc.

# WAV, not ogg (2026-07-18): ogg has a decode-startup cost per play() that
# reads as pickup lag on Android. Short SFX stay WAV; music stays ogg.
const SOUNDS := {
	"jump":    "res://assets/audio/jump.wav",
	"slide":   "res://assets/audio/slide.wav",
	"gem":     "res://assets/audio/gem.wav",
	"powerup": "res://assets/audio/powerup.wav",
	"hit":     "res://assets/audio/hit.wav",
}

var _players: Dictionary = {}
var _music: AudioStreamPlayer
var _music_tracks: Array = []
var _music_idx: int = 0
var muted: bool = false

# User volume multipliers (0..1, settings sliders 2026-07-19). Applied ON TOP
# of the per-player baseline dB so the tuned mix ratios are preserved.
const MUSIC_BASE_DB := -12.0
const SFX_BASE_DB := -4.0
const VOICE_BASE_DB := -1.0
var music_vol: float = 1.0
var sfx_vol: float = 1.0

static func _user_db(base: float, v: float) -> float:
	return -80.0 if v <= 0.001 else base + linear_to_db(clampf(v, 0.0, 1.0))

func set_music_volume(v: float) -> void:
	music_vol = clampf(v, 0.0, 1.0)
	_music.volume_db = _user_db(MUSIC_BASE_DB, music_vol)

func set_sfx_volume(v: float) -> void:
	sfx_vol = clampf(v, 0.0, 1.0)
	for key in _players:
		_players[key].volume_db = _user_db(SFX_BASE_DB, sfx_vol)
	if _voice_player != null:
		_voice_player.volume_db = _user_db(VOICE_BASE_DB, sfx_vol)

func _ready() -> void:
	for key in SOUNDS:
		var p := AudioStreamPlayer.new()
		p.stream = load(SOUNDS[key])
		p.volume_db = -4.0
		add_child(p)
		_players[key] = p
	_music = AudioStreamPlayer.new()
	_music.volume_db = -12.0
	add_child(_music)
	# Music playlist (John's Suno tracks, 2026-07-11 — the old single loop
	# "makes me wanna rip out my ears"). Cycles every .ogg in audio/music/;
	# falls back to the legacy single loop if the folder is empty.
	for f in _res_files("res://assets/audio/music", [".ogg", ".mp3"]):
		_music_tracks.append(load("res://assets/audio/music/" + f))
	if _music_tracks.is_empty():
		_music_tracks.append(load("res://assets/audio/music.ogg"))
	_music_idx = randi() % _music_tracks.size()
	_music.finished.connect(func():
		_music_idx = (_music_idx + 1) % _music_tracks.size()
		_music.stream = _music_tracks[_music_idx]
		_music.play())
	load_voice("zee")

func play(name: String, pitch: float = 1.0) -> void:
	if muted:
		return
	if _players.has(name):
		_players[name].pitch_scale = pitch
		_players[name].play()

# --- Character voice lines (John's Aerisita session, 2026-07-11) ----------
# Pools live at res://assets/audio/voice/<char>/<category>_NN.mp3.
# PRD §13: "Short, punchy, occasional. Not constant." — enforced by a global
# cooldown + per-call chance + never talking over herself.
const VOICE_DIR := "res://assets/audio/voice/"
const VOICE_COOLDOWN := 7.0

var _voice_player: AudioStreamPlayer
var _voice_pools: Dictionary = {}       # category -> Array[AudioStream]
var _voice_last: Dictionary = {}        # category -> last index (no repeats)
var _voice_ready_at: float = 0.0

# Directory listing that works in EXPORTED builds too: imported resources
# appear as "<file>.import"/".remap" stubs on device — trim, dedupe, verify.
# (Learned 7/11: music+voices silently fell back / went mute on Android.)
func _res_files(dir_path: String, exts: Array) -> Array:
	var found := {}
	var d := DirAccess.open(dir_path)
	if d == null:
		return []
	for f in d.get_files():
		f = f.trim_suffix(".import").trim_suffix(".remap")
		for e in exts:
			if f.ends_with(e) and ResourceLoader.exists(dir_path + "/" + f):
				found[f] = true
				break
	var out := found.keys()
	out.sort()
	return out

func load_voice(char_id: String = "zee") -> void:
	_voice_pools.clear()
	_voice_last.clear()
	for f in _res_files(VOICE_DIR + char_id, [".mp3", ".ogg"]):
		var cat: String = f.get_basename().rsplit("_", true, 1)[0]
		if not _voice_pools.has(cat):
			_voice_pools[cat] = []
		_voice_pools[cat].append(load(VOICE_DIR + char_id + "/" + f))

func has_voice_pool(category: String) -> bool:
	return _voice_pools.has(category)

func play_voice(category: String, chance: float = 1.0, force: bool = false) -> void:
	# force=true: big moments (death/revive/boss down) PREEMPT — they cut off
	# any playing line and ignore the global cooldown. Random quips were
	# swallowing event lines, which read as "timed, not event-triggered"
	# (John 7/16).
	if muted or not _voice_pools.has(category):
		return
	var now := Time.get_ticks_msec() / 1000.0
	if not force and (now < _voice_ready_at or (_voice_player and _voice_player.playing)):
		return
	if randf() > chance:
		return
	if force and _voice_player and _voice_player.playing:
		_voice_player.stop()
	var pool: Array = _voice_pools[category]
	var idx := randi() % pool.size()
	if pool.size() > 1 and idx == int(_voice_last.get(category, -1)):
		idx = (idx + 1) % pool.size()
	_voice_last[category] = idx
	if _voice_player == null:
		_voice_player = AudioStreamPlayer.new()
		_voice_player.volume_db = _user_db(VOICE_BASE_DB, sfx_vol)
		add_child(_voice_player)
	_voice_player.stream = pool[idx]
	_voice_player.play()
	_voice_ready_at = now + VOICE_COOLDOWN

func start_music() -> void:
	if muted:
		return
	if _music and not _music.playing:
		_music.stream = _music_tracks[_music_idx]
		_music.play()

func stop_music() -> void:
	if _music:
		_music.stop()

func set_muted(m: bool) -> void:
	muted = m
	if m:
		stop_music()
