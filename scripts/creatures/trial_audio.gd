extends Node
## Positional one-shots, baked offline by tools/build_trial_audio.py.
## Mono sources share the arena bus and leave the fight's RNG untouched.
## A voice belongs to the trial so the tail outlives a cut or departing actor.
const BANK = preload("res://art/creatures/trial_audio.res")
const VOICES := 12
const QUIET := ["wing", "hop", "tumble"]
var _pool: Array[AudioStreamPlayer3D] = []
var _last := {}
var _next := 0
var _roll := RandomNumberGenerator.new()


func _ready() -> void:
	_roll.seed = 73351
	for i in VOICES:
		var voice := AudioStreamPlayer3D.new()
		voice.bus = "SFX"
		voice.unit_size = 6.0
		voice.max_distance = 32.0
		add_child(voice)
		_pool.append(voice)


func has(a: Creature, cue: String) -> bool:
	return BANK.has_meta(a.cid + "_" + cue)


func play(a: Creature, cue: String) -> void:
	var gain := SoundDirector.cue_gain(Sfx.volume)
	if _pool.is_empty() or gain <= 0.0:
		return
	var key := a.cid + "_" + cue
	if not BANK.has_meta(key):
		return
	# Suppress same-frame swarm duplicates and sustained beam ticks. Keep
	# discrete crease snaps audible even at the fastest normal fold speed.
	var now := Time.get_ticks_msec()
	if cue == "hit" and now - int(_last.get(a.cid + "_weakness", -1000)) < 85:
		return
	if now - int(_last.get(key, -1000)) < (85 if cue == "hit" else 32):
		return
	_last[key] = now
	var voice := _pool[_next]
	for i in _pool.size():
		var slot := (_next + i) % _pool.size()
		if not _pool[slot].playing:
			_next = slot
			voice = _pool[slot]
			break
	if voice.playing and cue in QUIET:
		return
	_next = (_next + 1) % _pool.size()
	voice.stream = BANK.get_meta(key)
	voice.pitch_scale = _roll.randf_range(0.944, 1.056)
	if cue in ["coil", "dive"] and a.telegraph > 0.0:
		voice.pitch_scale = voice.stream.get_length() / a.telegraph
	var trim := -11.0 if cue in QUIET else (-6.0 if cue in ["windup", "weakness", "death"] else -8.0)
	SoundBank.spatial_level(voice, trim + linear_to_db(gain))
	voice.global_position = a.pos()
	preload("res://scripts/duel/pairs/acoustic_lens.gd").once(voice)
	voice.play()
