class_name OrdanScore
extends Node
## One score per room. The round controller supplies fight time for a timed
## duel. Open practice rooms and trials run on their own clock. See
## docs/style/music_brief.md sections 2 and 5 and data/music.json.

const BUS := &"Music"
const MANIFEST := "res://data/music.json"
const FOLDER := "res://art/music/ours/"
const MAPS := ["courtyard", "library"]
const PARTS := ["a", "b", "prefinal", "final", "win", "lose"]

static var _book: Dictionary = {}
var map_id := ""
var layer := ""
var elapsed := 0.0
var _bar_s := 0.0
var _exchange_s := INF
var _final_s := INF
var _automatic := false
var _ended := false
var _sting: Tween
var _player: AudioStreamPlayer
var _duck := {}
var _duck_db := 0.0
var _sfx_bus := -1


static func _manifest() -> Dictionary:
	if _book.is_empty() and FileAccess.file_exists(MANIFEST):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST))
		if parsed is Dictionary:
			_book = parsed
	return _book


## A missing, redirected or unknown piece stays silent. The manifest is a
## source of loop settings, never permission to play another directory.
static func metadata(key: String) -> Dictionary:
	if key != "theme_own":
		var pieces := key.split("_")
		if pieces.size() != 3 or pieces[0] not in MAPS or pieces[1] not in PARTS or pieces[2] != "own":
			return {}
	var entry: Dictionary = _manifest().get("files", {}).get(key, {})
	if entry.get("path", "") != FOLDER + key + ".ogg":
		return {}
	return entry.duplicate()


static func track(key: String) -> AudioStreamOggVorbis:
	var info := metadata(key)
	if info.is_empty() or not ResourceLoader.exists(info.path):
		return null
	var base := load(String(info.path)) as AudioStreamOggVorbis
	if base == null:
		return null
	var clip := base.duplicate() as AudioStreamOggVorbis
	clip.bpm = float(info.bpm)
	clip.bar_beats = int(info.bar_beats)
	clip.beat_count = int(info.beat_count)
	clip.loop = bool(info.loop)
	clip.loop_offset = float(info.loop_offset)
	clip.set_meta("ordan_piece", key)
	return clip


static func prepare_bus() -> void:
	if AudioServer.get_bus_index(BUS) < 0:
		SoundBank.build_buses()
	# Ordan's rooms are already in the recordings. Preserve mute and level.
	var bus := AudioServer.get_bus_index(BUS)
	for i in range(AudioServer.get_bus_effect_count(bus) - 1, -1, -1):
		if AudioServer.get_bus_effect(bus, i) is AudioEffectReverb:
			AudioServer.remove_bus_effect(bus, i)


static func attach(room: Node, arena: String, wizards: Array = [], cover: Array = []) -> OrdanScore:
	var score := OrdanScore.new()
	score.name = "OrdanScore"
	score.map_id = arena
	room.add_child(score)
	for w in wizards:
		score.watch(w.f)
	for prop in cover:
		prop.broke.connect(score.exchange.unbind(1), CONNECT_ONE_SHOT)
	return score


func watch(fighter: Fighter) -> void:
	fighter.hit_taken.connect(exchange.unbind(2), CONNECT_ONE_SHOT)


func begin(final_at := INF) -> void:
	var first := metadata(map_id + "_a_own")
	if first.is_empty():
		return
	prepare_bus()
	_sfx_bus = AudioServer.get_bus_index("SFX")
	_duck = _manifest().integration.duck_under_sfx
	_bar_s = 60.0 * float(first.bar_beats) / float(first.bpm)
	_exchange_s = float(first.beat_count) * 60.0 / float(first.bpm)
	_final_s = final_at
	_automatic = is_inf(final_at)
	_play("a")


## The next bar after the first blow or broken cover, from bar 5 at the
## earliest. With no contact, the opening gives way at its first loop.
func exchange() -> void:
	if layer == "a" and not _ended:
		var next := maxf(Tuning.f("music.exchange_min_bars"), floorf(elapsed / _bar_s) + 1.0)
		_exchange_s = minf(_exchange_s, next * _bar_s)


func advance(seconds: float) -> void:
	if _ended or _bar_s <= 0.0:
		return
	elapsed = seconds
	if elapsed >= _final_s - 1e-6:
		_play("final")
	elif elapsed >= _final_s - _bar_s - 1e-6:
		_play("prefinal")
	elif elapsed >= _exchange_s - 1e-6 and layer == "a":
		_play("b")


func finish(winner: int, timed: bool) -> void:
	if _ended:
		return
	_ended = true
	_fade_out(0.0 if timed else Tuning.f("music.end_fade_s"))
	layer = ""
	if winner < 0:
		return
	var sting := "win" if winner == 0 else "lose"
	if timed:
		_play(sting)
	else:
		_sting = create_tween().set_ignore_time_scale(true)
		_sting.tween_interval(Tuning.f("music.sting_delay_s"))
		_sting.tween_callback(_play.bind(sting))


## A result can still be ringing when the exit fade starts. A forfeit
## during pause may also have scheduled a sting that has yet to play.
func leave(seconds: float) -> void:
	_ended = true
	if _sting != null and _sting.is_valid():
		_sting.kill()
	_fade_out(seconds)
	layer = ""


func _fade_out(seconds: float) -> void:
	if _player == null:
		return
	var old := _player
	_player = null
	if seconds <= 0.0:
		old.stop()
		old.queue_free()
		return
	var tw := create_tween().set_ignore_time_scale(true)
	tw.tween_property(old, "volume_linear", 0.0, seconds)
	tw.tween_callback(old.queue_free)


func _play(part: String) -> void:
	if layer == part:
		return
	var key := map_id + "_" + part + "_own"
	var stream := track(key)
	_fade_out(Tuning.f("music.switch_fade_ms") / 1000.0)
	layer = part
	if stream == null:
		return
	_player = AudioStreamPlayer.new()
	_player.bus = BUS
	_player.stream = stream
	_player.volume_db = -_duck_db
	add_child(_player)
	if OS.get_environment("ORDAN_MUSIC_TRACE") == "1":
		print("ORDAN_SCORE ", key, " at ", snappedf(elapsed, 0.001))
	_player.play()


func _process(dt: float) -> void:
	if _automatic and not _ended:
		advance(elapsed + dt)
	if _player == null or _sfx_bus < 0 or not _player.playing:
		return
	var peak := maxf(AudioServer.get_bus_peak_volume_left_db(_sfx_bus, 0),
		AudioServer.get_bus_peak_volume_right_db(_sfx_bus, 0))
	var depth := float(_duck.depth_by_layer.get(layer, _duck.depth_db))
	var target := depth if peak > float(_duck.sfx_threshold_db) else 0.0
	var ms := float(_duck.attack_ms if target > _duck_db else _duck.release_ms)
	_duck_db = move_toward(_duck_db, target, depth * dt * 1000.0 / ms)
	_player.volume_db = -_duck_db
