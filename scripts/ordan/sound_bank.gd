class_name SoundBank
extends RefCounted
## What data/sounds.json says (every sound event: its files, level, bus, space, limits; pending slots and their fallbacks)
## and the buses (default_bus_layout.tres), with no node and no autoload: SoundDirector plays from it, tests and tools
## read it (tests/data/test_sounds.gd, tools/gen_bus_layout.gd).

const SOUNDS := "res://data/sounds.json"
const AUDIO := "res://art/audio/"
const BUSES := ["Voices", "SFX", "Ambience", "Music"]

# VFX and standalone logic tests can use the mute switch without loading a courtyard.
static var enabled := true
static var _cfg: Dictionary = {}
static var _streams: Dictionary = {}      # path -> AudioStream (loaded once per run)


static func config() -> Dictionary:
	if _cfg.is_empty():
		var fa := FileAccess.open(SOUNDS, FileAccess.READ)
		if fa == null:
			push_error("SoundDirector: data/sounds.json missing")
			return {}
		var parsed: Variant = JSON.parse_string(fa.get_as_text())
		if parsed is Dictionary:
			_cfg = parsed
	return _cfg


static func event(ev: String) -> Dictionary:
	var evs: Dictionary = config().get("events", {})
	return evs.get(ev, {})


## The event that actually plays for `ev`: itself when ready, else its fallback (followed), "" for silence.
static func resolve(ev: String) -> String:
	var seen := {}
	var e := ev
	while e != "" and not seen.has(e):
		seen[e] = true
		var d := event(e)
		if d.is_empty():
			return ""
		if String(d.get("status", "ready")) == "ready":
			return e
		var fb: Variant = d.get("fallback")
		e = String(fb) if fb != null else ""
	return ""


## Every file an event may play (all identities' when it has them), as res:// paths.
static func files_of(ev: String, identity := "") -> PackedStringArray:
	var d := event(ev)
	var out := PackedStringArray()
	if d.has("identities"):
		var ids: Dictionary = d.identities
		for k: String in ids:
			if identity == "" or k == identity:
				for f: String in ids[k]:
					out.append(AUDIO + f)
	else:
		for f: String in d.get("files", []):
			out.append(AUDIO + f)
	return out


static func stream(path: String) -> AudioStream:
	if not _streams.has(path):
		_streams[path] = load(path) as AudioStream
	return _streams[path]


## Load once at court entry rather than at the first contact in a fight.
static var _palette_ready := false


static func warm_spells() -> void:
	if _palette_ready:
		return
	for key: String in config().events:
		if key.begins_with("spell.") or key.begins_with("form."):
			for path in files_of(key):
				stream(path)
	_palette_ready = true


## With inverse-distance attenuation a close listener can otherwise undo
## a quiet source trim, including the last part of a fade. Refresh the
## ceiling on every level change and every reuse of a pooled player.
static func spatial_level(player: AudioStreamPlayer3D, db: float) -> void:
	player.max_db = minf(db, Tuning.f("sound.max_db"))
	player.volume_db = db


## Hold the practice player's drawing layers and breaths across repeated
## casts. No player, random selection or change to the live voice mix.
static func warm_cast(identity: String) -> void:
	for ev in ["cast.lock", "cast.draw.core", "cast.draw.shimmer", "cast.draw.air",
			"cast.spark", "cast.release", "voice.breath_in", "voice.release_breath", "voice.mumble"]:
		for path in files_of(resolve(ev), identity):
			stream(path)


## The buses (default_bus_layout.tres holds them; this makes any that are missing and sets every level and effect from
## tuning, so data/tuning.json stays the one place for the numbers): Master with a limiter; Voices and SFX with the
## courtyard's stone (a delay of two bright early slaps, then a medium reverb tail); Ambience; Music.
static func build_buses() -> void:
	for b: String in BUSES:
		if AudioServer.get_bus_index(b) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, b)
		AudioServer.set_bus_send(AudioServer.get_bus_index(b), "Master")
	var lim := _effect(0, "AudioEffectHardLimiter") as AudioEffectHardLimiter
	lim.ceiling_db = Tuning.f("sound.limiter_ceiling_db")
	for pair in [["Voices", "sound.bus_voices_db", "sound.room_wet_voices"], ["SFX", "sound.bus_sfx_db", "sound.room_wet_sfx"]]:
		var i := AudioServer.get_bus_index(String(pair[0]))
		AudioServer.set_bus_volume_db(i, Tuning.f(String(pair[1])))
		var dl := _effect(i, "AudioEffectDelay") as AudioEffectDelay
		var ms := Tuning.arr("sound.room_slap_ms")
		var lv := Tuning.arr("sound.room_slap_db")
		dl.dry = 1.0
		dl.tap1_active = true
		dl.tap1_delay_ms = float(ms[0])
		dl.tap1_level_db = float(lv[0])
		dl.tap1_pan = -0.35
		dl.tap2_active = true
		dl.tap2_delay_ms = float(ms[1])
		dl.tap2_level_db = float(lv[1])
		dl.tap2_pan = 0.35
		dl.feedback_active = false
		var rv := _effect(i, "AudioEffectReverb") as AudioEffectReverb
		rv.room_size = Tuning.f("sound.room_size")
		rv.damping = Tuning.f("sound.room_damping")
		rv.hipass = Tuning.f("sound.room_hipass")
		rv.predelay_msec = Tuning.f("sound.room_predelay_ms")
		rv.predelay_feedback = 0.0
		rv.spread = 0.7
		rv.dry = 1.0
		rv.wet = Tuning.f(String(pair[2]))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Ambience"), Tuning.f("sound.bus_ambience_db"))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Music"), Tuning.f("sound.bus_music_db"))
	preload("res://scripts/ordan/sound_mix.gd").restore()


## Bus `bus`'s effect of class `cls` (added at the end when it has none).
static func _effect(bus: int, cls: String) -> AudioEffect:
	for k in AudioServer.get_bus_effect_count(bus):
		var e := AudioServer.get_bus_effect(bus, k)
		if e.get_class() == cls:
			return e
	var made: AudioEffect = ClassDB.instantiate(cls)
	AudioServer.add_bus_effect(bus, made)
	return made
