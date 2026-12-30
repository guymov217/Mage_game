class_name SoundCues
extends Node3D
## Sound cue hooks that fire on the exact beat frame (bible 1.1 "Sound": key frames, release N and impact I, in sync within
## 1 frame; effects bar: within 1-2 frames). An effect schedules a cue for the frame its picture's beat lands on; tick(frame)
## plays everything due on that frame, in the same frame the picture changes (the director ticks cues after it advances
## the effects). Files come from the voxel sound set (vfx.sound.dir: art/audio/sfx, branch sound/sfx-voxel), one of its
## takes picked by the effect's seed (deterministic). A file that is not there is a GAP: logged once, recorded in `gaps`,
## and the cue still counts as fired (silent), so timing tests hold before the sound work lands. No sound is invented here.
## `from_s` starts a file that far in (a stand-in whose swell would peak mid-flight is cut to its peak on the beat frame).
## VFX_SFX_EXTRA (env, lab renders only): a folder outside the project searched after it, so the lab can play the voxel sound
## set's files (branch sound/sfx-voxel, read-only) before that branch is merged. The game never sets it.

var dir := "res://art/audio/sfx"
var cues := {}                     # name -> {file, db}
var takes := 3
var pending: Array = []            # {cue, frame, pos, seed}
var fired: Array = []              # {cue, frame, file, played} (tests; trimmed)
var gaps := {}                     # file -> cue name
var muted := false
var _players: Array = []
var _started := {}                 # player -> frame, also covers deferred 3D play requests
var _cache := {}
var extra_dir := ""
var _streams := {}
var _launches: Array[Dictionary] = []
var _effect_clock := 0.0
const FIRED_KEEP := 512
const PLAYERS := 12
const MAX_COPIES := 2


func _init() -> void:
	name = "SoundCues"
	dir = VfxData.s("vfx.sound.dir")
	cues = VfxData.dict("vfx.sound.cues")
	takes = VfxData.i("vfx.sound.takes")
	extra_dir = OS.get_environment("VFX_SFX_EXTRA")


## Schedule `cue` to fire on rendered frame `frame` at `pos`.
func schedule(cue: String, frame: int, pos: Vector3, seed_ := 0) -> void:
	pending.append({"cue": cue, "frame": frame, "pos": pos, "seed": seed_})


## A paid school warning needs an exact repeatable frequency, independent
## of ordinary cue variation. Keep FX routing, sample takes and mute.
func schedule_tone(cue: String, frame: int, pos: Vector3, seed_: int, pitch: float) -> void:
	pending.append({"cue":cue,"frame":frame,"pos":pos,"seed":seed_,"ord_pitch":clampf(pitch,0.60,1.50)})


## Practice loads the common wand beats and the target's two materials
## before control passes to the player. Resolving a take must not consume
## a seed, schedule a cue, change the gap report or start a voice.
func warm_cast() -> void:
	for cue in ["orb_seat", "charge_hum_rise", "release", "release_earth", "release_ice", "release_blades",
			"perfect", "impact", "impact_stone", "impact_wood", "impact_earth", "impact_ice"]:
		var info: Dictionary = cues.get(cue, {})
		for take in range(1, takes + 1):
			var path := _take_path(info, take)
			if not path.is_empty():
				_one_shot(path)


## Fire everything due at or before `frame` (a cue never fires early; one scheduled for a frame already past fires now and
## is marked late).
func tick(frame: int, dt := 0.0) -> void:
	for voice: AudioStreamPlayer3D in _players:
		if voice.playing and voice.has_meta(&"ord_cue"):
			var saved: Array = voice.get_meta(&"ord_cue")
			preload("res://scripts/duel/pairs/acoustic_lens.gd").route(voice, saved[0], saved[1], saved[2])
	# The launch beat advances in effect time, including hit stop.
	_effect_clock += dt
	var k := 0
	while k < pending.size():
		var p: Dictionary = pending[k]
		if int(p.frame) <= frame:
			_fire(p, frame)
			pending.remove_at(k)
			continue
		k += 1


## The spell layer owns the sound at the wand. A fan has multiple
## pictures and a single release. Keep authored later cues and lab effects.
func own_release(at: Vector3) -> void:
	while not _launches.is_empty() and (float(_launches[0].until) < _effect_clock or _launches.size() >= 24):
		_launches.pop_front()
	_launches.append({"at": at, "until": _effect_clock + 0.05})


func _has_launch(pos: Vector3) -> bool:
	for mark in _launches:
		if _effect_clock <= float(mark.until) and pos.distance_squared_to(mark.at) < 1.0:
			return true
	return false


func _fire(p: Dictionary, frame: int) -> void:
	var info: Dictionary = cues.get(String(p.cue), {})
	var file := String(info.get("file", ""))
	var take := 1 + int(p.seed) % maxi(takes, 1)
	var played := false
	var owned: bool = (p.cue == "release" or String(p.cue).begins_with("release_")) and _has_launch(p.pos)
	var path := ""
	if file != "":
		path = _take_path(info, take)
		if path == "":
			if not gaps.has(file):
				gaps[file] = p.cue
		elif not owned and not muted and SoundBank.enabled and OS.get_environment("ORDAN_SOUND") != "0":
			# (a take's natural variation: a little pitch and level either way, from the effect's seed; deterministic)
			var vary := float(info.get("vary", 0.0))
			var h := float(VfxSeed.fnv("cue|%d|%s" % [int(p.seed), p.cue]) % 2001) / 1000.0 - 1.0
			played = _play(path, p.pos, float(info.get("db", 0.0)) + h * vary * 20.0, float(p.get("ord_pitch",float(info.get("pitch", 1.0)) * (1.0 + h * vary))), float(info.get("from_s", 0.0)), String(p.cue))
	fired.append({"cue": p.cue, "frame": frame, "want": int(p.frame), "file": path, "played": played})
	if p.has("ord_pitch"):
		fired.back()["ord_pitch"] = p.ord_pitch
	if fired.size() > FIRED_KEEP:
		fired = fired.slice(fired.size() - FIRED_KEEP / 2)


func _take_path(info: Dictionary, take: int) -> String:
	var file := String(info.get("file", ""))
	if not file.is_empty():
		for cand: String in [file] + (info.get("alt", []) as Array):
			var path := _resolve(cand, take)
			if path != "":
				return path
	return ""


func _resolve(file: String, take: int) -> String:
	var key := "%s_%d" % [file, take]
	if _cache.has(key):
		return _cache[key]
	var found := ""
	for cand: String in ["%s/%s_%d.ogg" % [dir, file, take], "%s/%s_1.ogg" % [dir, file], "%s/%s.wav" % [dir, file], "%s/%s_%d.wav" % [dir, file, take], "%s/%s_1.wav" % [dir, file]]:
		if ResourceLoader.exists(cand):
			found = cand
			break
	if found == "" and extra_dir != "":
		for cand: String in ["%s/%s_%d.wav" % [extra_dir, file, take], "%s/%s_1.wav" % [extra_dir, file], "%s/%s.wav" % [extra_dir, file]]:
			if FileAccess.file_exists(cand):
				found = cand
				break
	_cache[key] = found
	return found


## Keep a reference for the room's lifetime. The resource cache alone
## loses a stream once a pooled player has moved to a different sound.
func _one_shot(path: String) -> AudioStream:
	if _streams.has(path):
		return _streams[path]
	var st: AudioStream = load(path) if path.begins_with("res://") else AudioStreamWAV.load_from_file(path)
	# These cues fire once. A rising hum borrows a looping draw sample.
	# Keep the shared stream looping for the live pen, never for the cue.
	if st is AudioStreamWAV and st.loop_mode != AudioStreamWAV.LOOP_DISABLED:
		var one_shot := st.duplicate() as AudioStreamWAV
		one_shot.loop_mode = AudioStreamWAV.LOOP_DISABLED
		st = one_shot
	if st != null:
		_streams[path] = st
	return st


func _play(path: String, pos: Vector3, db: float, pitch := 1.0, from_s := 0.0, tag := "") -> bool:
	if not is_inside_tree():
		return false
	var st := _one_shot(path)
	if st == null:
		return false
	# Several cue names can share a sample. Simultaneous copies of the
	# same take stack coherently, even when a different prop emitted each.
	var frame := Engine.get_process_frames()
	var pl: AudioStreamPlayer3D = null
	var copies := 0
	for q: AudioStreamPlayer3D in _players:
		var starting: bool = _started.get(q, -1) == frame
		if not starting and not q.playing:
			if pl == null:
				pl = q
		elif q.stream == st:
			copies += 1
			if starting or copies >= MAX_COPIES:
				return false
	if pl == null:
		# Replacing player zero while it is sounding cuts a waveform
		# mid-sample. Keep the live tails and log the skipped beat.
		if _players.size() >= PLAYERS:
			return false
		pl = AudioStreamPlayer3D.new()
		pl.bus = &"SFX"
		pl.unit_size = 6.0
		pl.area_mask = 0
		add_child(pl)
		_players.append(pl)
	_started[pl] = frame
	pl.stream = st
	SoundBank.spatial_level(pl, db)
	pl.pitch_scale = pitch
	pl.global_position = pos
	var category := "cast.cue" if tag.begins_with("release") or tag in ["charge_hum_rise","perfect","orb_seat"] else "cue"
	pl.set_meta(&"ord_cue", [pos,db,category])
	preload("res://scripts/duel/pairs/acoustic_lens.gd").route(pl,pos,db,category)
	pl.play(from_s)
	return true


func clear() -> void:
	_launches.clear()
	pending.clear()
