extends Node
## Sounds made on the fly (audio.js does the same with WebAudio): a clang is a few inharmonic
## partials, a cut a burst of filtered noise, a thud a low knock. No sound files to ship.
## Each kind comes in a few takes, played at a varied pitch and level through the "SFX" bus (the
## arena's stone reverb); the crowd murmurs on its own "Crowd" bus, which ducks under the blows
## (a sidechained compressor) and for the big moments (duck()).

const RATE := 22050
var volume := 0.8
var backdrop_mul := 1.0   # 0 while the menu shows the attract fight: the fight behind the menus is silent
var _cache := {}
var _players: Array = []
const TAKES := 3
const MAX_TAKES := 8        # rendered voices: as many takes as there are files (men have six)
var _last_take := {}        # voice key -> the take heard last, never played twice running
var _ambience: AudioStreamPlayer = null
var _crowd_want := 0.3
var _duck := 0.0
# Legacy matches guard their soundtrack calls with this nullable field.
# Leave it empty in every mode, including windowed play and movie capture.
var music: Music = null
## The Hand of Jupiter's hum, a loop (JupiterFx plays it from the held man while the grip lasts).
func hum_stream() -> AudioStream:
	return _make("hum", 1)

var _ui_player: AudioStreamPlayer = null
const LENGTH := {"ward_touch": 0.22, "grunt": 0.3, "pain": 0.45, "scream": 0.9, "growl": 0.7, "hiss": 0.6, "trumpet": 1.0, "screech": 0.6, "roar": 1.1, "clang": 0.5, "whoosh": 0.35, "cheer": 1.4, "boo": 1.2, "honk": 0.45, "slap": 0.12, "pickup": 0.12, "bell": 1.2, "horn": 1.0, "draw": 0.5, "twang": 0.4, "shatter": 0.45, "thump": 0.28, "boing": 0.5, "squeak": 0.18, "freeze": 0.4, "giggle": 0.6, "tick": 0.07, "scrape": 0.32, "chop": 0.22, "crunch": 0.28, "flat": 0.14, "slash": 0.2, "stab": 0.22, "boom": 1.8, "buzz": 0.6, "crack": 0.5, "hum": 1.0, "zap": 0.3, "thunder": 1.5}

func _ready() -> void:
	get_tree().process_frame.connect(settle_mixer)   # (every frame, in a pause too)
	_vary.randomize()
	if DisplayServer.get_name() == "headless":
		return
	_buses()
	_ui_player = AudioStreamPlayer.new()
	_ui_player.bus = "SFX"
	add_child(_ui_player)
	for i in 16:
		var p := AudioStreamPlayer3D.new()
		p.max_distance = 40.0
		p.bus = "SFX"
		add_child(p)
		_players.append(p)
	_bank_thread = Thread.new()
	_bank_thread.start(_fill_bank, Thread.PRIORITY_LOW)

## The engine's own fault, kept from us (docs/tech/engine_crash.md): a voice whose loudness or place changes gets a new block of bus
## details, and the engine frees the old one a frame later, trusting that the sound's thread is long through with it. Where that
## thread is cut into in the middle of copying the block (a busy machine, short frames), it copies freed memory, and the game dies
## then or much later. The driver holds its lock for as long as it mixes: who has had it once since the change knows that no mixing
## begun before the change is still going on. So once a frame, between the change and the freeing; where nothing mixes it costs nothing.
static var settles := true   # (tests/loop_threads.gd --old shows the fault)

func settle_mixer() -> void:
	if settles:
		AudioServer.lock()
		AudioServer.unlock()

## Every sound made before it is first heard (user: the frame rate drops in a fight). Made when
## first played, a blow's sound took the frame the blow landed in: 30 to 80 ms each, at the first
## cut, the first stab, the first bone broken of every session and at each take of each. A
## thread of its own makes them all from the game's start, the blows first; one asked for before
## its turn is made then and there, as it was. (The same sounds: each is made of its kind and
## its take alone.)
const BANK := ["tick", "ward_touch", "murmur", "thud", "slash", "chop", "flat", "stab", "crunch", "scrape", "whoosh", "clang", "slap", "thump", "pickup", "horn", "cheer", "boo", "bell", "draw", "twang", "shatter", "boom", "buzz", "crack", "hum", "zap", "thunder", "boing", "honk", "squeak", "freeze", "giggle", "grunt", "pain", "scream", "growl", "hiss", "trumpet", "screech", "roar"]
var _bank_thread: Thread = null
var _bank_stop := false
var _cache_lock := Mutex.new()   # the sounds made (_cache), read and written from both threads
var _make_lock := Mutex.new()    # one sound made at a time (the making keeps its filters' state here)

func _fill_bank() -> void:
	for kind in BANK:
		for take in (1 if kind == "murmur" else TAKES):
			if _bank_stop:
				return
			_make(kind, take)
	# The rendered voices with them (read from their files when a man first cried out, each was
	# a few files read in the fight).
	for key in _voice_keys():
		if _bank_stop:
			return
		_voice_takes(key)
	for key in POT_SOUNDS:
		if _bank_stop:
			return
		_pot_stream(key)
	for key in ClashSound.KEYS:
		if _bank_stop:
			return
		_clash_takes(key)

## Every rendered voice there is a file of ("<key>_<take>.ogg" in VOICE_DIR; in an exported game
## the files are listed by what they were imported to).
func _voice_keys() -> Array:
	var keys := {}
	for nm in DirAccess.get_files_at(VOICE_DIR):
		var base := String(nm).trim_suffix(".import").trim_suffix(".remap")
		if not base.ends_with(".ogg"):
			continue
		var cut := base.trim_suffix(".ogg").rsplit("_", true, 1)
		if cut.size() == 2 and String(cut[1]).is_valid_int():
			keys[cut[0]] = true
	var out := keys.keys()
	out.sort()
	return out

func _exit_tree() -> void:
	_bank_stop = true
	if _bank_thread != null:
		_bank_thread.wait_to_finish()
		_bank_thread = null

func _buses() -> void:
	if AudioServer.get_bus_index("SFX") >= 0:
		return
	AudioServer.add_bus()
	var sfx := AudioServer.bus_count - 1
	AudioServer.set_bus_name(sfx, "SFX")
	AudioServer.set_bus_send(sfx, "Master")
	var rv := AudioEffectReverb.new()       # an open stone bowl: a big room, not much of it
	rv.room_size = 0.7
	rv.damping = 0.55
	rv.spread = 0.8
	rv.wet = 0.16
	rv.dry = 1.0
	rv.predelay_msec = 40.0
	AudioServer.add_bus_effect(sfx, rv)
	AudioServer.add_bus()
	var crowd := AudioServer.bus_count - 1
	AudioServer.set_bus_name(crowd, "Crowd")
	AudioServer.set_bus_send(crowd, "Master")
	var lp := AudioEffectLowPassFilter.new()
	lp.cutoff_hz = 2600.0
	AudioServer.add_bus_effect(crowd, lp)
	var cmp := AudioEffectCompressor.new()  # the crowd steps back when steel rings
	cmp.sidechain = "SFX"
	cmp.threshold = -22.0
	cmp.ratio = 5.0
	cmp.attack_us = 2000.0
	cmp.release_ms = 450.0
	AudioServer.add_bus_effect(crowd, cmp)
	var rv2 := AudioEffectReverb.new()
	rv2.room_size = 0.8
	rv2.wet = 0.3
	AudioServer.add_bus_effect(crowd, rv2)
	var lim := AudioEffectHardLimiter.new()
	AudioServer.add_bus_effect(0, lim)

func _process(dt: float) -> void:
	if _ambience == null:
		return
	_duck = maxf(0.0, _duck - dt)
	var want := linear_to_db(clampf((0.08 + 0.55 * _crowd_want) * volume * backdrop_mul * (0.35 if _duck > 0.0 else 1.0), 0.001, 1.0))
	_ambience.volume_db = lerpf(_ambience.volume_db, want, minf(1.0, dt * (6.0 if _duck > 0.0 else 1.5)))
	_ambience.pitch_scale = lerpf(_ambience.pitch_scale, 0.94 + 0.12 * _crowd_want, dt)

## The crowd's murmur while an arena stands; level 0..1 follows its excitement.
func ambience(on: bool) -> void:
	if _players.is_empty():
		return
	if on and _ambience == null:
		_ambience = AudioStreamPlayer.new()
		_ambience.bus = "Crowd"
		_ambience.stream = _make("murmur")
		_ambience.volume_db = -40.0
		add_child(_ambience)
		_ambience.play()
	elif not on and _ambience:
		_ambience.queue_free()
		_ambience = null

func crowd(level: float) -> void:
	_crowd_want = clampf(level, 0.0, 1.0)

## Hush the crowd for a moment (a death, a horn) so the big sound stands alone.
func duck(seconds := 1.2) -> void:
	_duck = maxf(_duck, seconds)

func _murmur() -> AudioStreamWAV:
	# Many voices: band-limited noise with slow swells, a few hundred "talkers" summed as noise
	# through two filters; loops seamlessly (the swells are whole periods of the loop).
	var L := 6.0
	var n := int(RATE * L)
	var data := PackedByteArray()
	data.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var a := 0.0
	var b := 0.0
	for i in n:
		var t := float(i) / RATE
		var w := rng.randf_range(-1, 1)
		a += (w - a) * 0.12
		b += (a - b) * 0.3
		var sw := 0.7 + 0.18 * sin(TAU * t / L * 2.0) + 0.12 * sin(TAU * t / L * 5.0 + 1.3)
		var s := (a - b * 0.6) * sw * 1.6
		# Fade the seam so the loop never clicks.
		var edge := minf(1.0, minf(t, L - t) * 20.0)
		data.encode_s16(i * 2, int(clampf(s * edge, -1.0, 1.0) * 30000))
	var wv := AudioStreamWAV.new()
	wv.format = AudioStreamWAV.FORMAT_16_BITS
	wv.mix_rate = RATE
	wv.data = data
	wv.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wv.loop_end = n
	return wv

func _make(kind: String, take := 0) -> AudioStreamWAV:
	var key := "%s#%d" % [kind, take]
	_cache_lock.lock()
	var got = _cache.get(key)
	_cache_lock.unlock()
	if got != null:
		return got
	_make_lock.lock()
	_cache_lock.lock()
	got = _cache.get(key)
	_cache_lock.unlock()
	if got == null:
		got = _murmur() if kind == "murmur" else _render(kind, take)
		_cache_lock.lock()
		_cache[key] = got
		_cache_lock.unlock()
	_make_lock.unlock()
	return got

## A player from the shared pool has no owner that could stop a loop.
## Keep the looped grip and crowd streams reserved for their dedicated players.
func _one_shot(kind: String, take := 0) -> AudioStreamWAV:
	var sample := _make("ward_touch" if kind == "hum" else kind, take)
	if sample.loop_mode != AudioStreamWAV.LOOP_DISABLED:
		return _make("ward_touch", take)
	return sample


func _render(kind: String, take: int) -> AudioStreamWAV:
	var n := int(RATE * float(LENGTH.get(kind, 0.25)))
	var data := PackedByteArray()
	data.resize(n * 2)
	if BLOWS.has(kind):
		var buf := _blow_sound(kind, take, n)
		_finish(buf)   # (its ends faded after the high-pass, which leaves them off zero)
		for i in n:
			data.encode_s16(i * 2, int(clampf(buf[i], -1.0, 1.0) * 32000))
		var bw := AudioStreamWAV.new()
		bw.format = AudioStreamWAV.FORMAT_16_BITS
		bw.mix_rate = RATE
		bw.data = data
		return bw
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(kind) + take * 7919
	# Takes differ a little in body as well as in the noise.
	var tone := 1.0 + (take - 1) * 0.06
	var lp := 0.0
	var lp2 := 0.0   # a second pole over lp: noise rounded off twice (one pole left a hiss on top)
	var ph := 0.0    # a phase run up sample by sample (a pitch that moves without a jump)
	_vph = 0.0
	_vph2 = 0.0
	# A pot breaking: the shards that fall from it, each at its moment [when, pitch, how fast it dies away, how loud].
	var shards := []
	if kind == "shatter":
		var ts := 0.012
		for j in rng.randi_range(10, 14):
			shards.append([ts, rng.randf_range(1300.0, 3800.0), rng.randf_range(110.0, 240.0), rng.randf_range(0.35, 0.9) * exp(-ts * 7.0)])
			ts += rng.randf_range(0.008, 0.04) * (1.0 + ts * 4.0)
			if ts > 0.36:
				break
	# The hum's crackle: where, in its second, a spark of noise cracks (the same each time round: it loops).
	var pops := []
	if kind == "hum":
		for j in 16:
			pops.append(rng.randf())
	var buf := PackedFloat32Array()
	buf.resize(n)
	for i in n:
		var t := float(i) / RATE
		var s := 0.0
		match kind:
			"clang":
				s = (sin(TAU * 1250.0 * tone * t) + 0.6 * sin(TAU * 2830.0 * tone * t) + 0.35 * sin(TAU * 4410.0 / tone * t)) * exp(-t * 9.0 * tone) * 0.4
			"slap":
				# A palm or a flat on skin: a short dull smack, rounded off (high-passed noise was a
				# crackle of static).
				var k := _lp_k(2000.0)
				lp += (rng.randf_range(-1, 1) - lp) * k
				lp2 += (lp - lp2) * k
				ph += TAU * 220.0 * tone / RATE
				s = lp2 * 2.6 * exp(-t * 280.0) + sin(ph) * 0.4 * exp(-t * 50.0) + sin(ph * 2.1) * 0.15 * exp(-t * 80.0)
			"buzz":
				# A swarm's drone: wings beating, the pitch wavering, swelling and fading.
				var L: float = LENGTH[kind]
				var e := sin(PI * minf(1.0, t / L))
				ph += TAU * (210.0 + 35.0 * sin(TAU * 11.0 * t) + 20.0 * sin(TAU * 3.0 * t)) * tone / RATE
				var bz := 0.0
				for hh in [1, 2, 3, 4, 5]:
					bz += sin(ph * hh) / hh
				s = bz * e * 0.3
			"whoosh":
				# Air parted by a swing: a band of noise that rises and falls, rounded on top.
				var L: float = LENGTH[kind]
				var e := sin(PI * minf(1.0, t / L))
				var k := _lp_k(500.0 + 1300.0 * e)
				lp += (rng.randf_range(-1, 1) - lp) * k
				lp2 += (lp - lp2) * k
				s = lp2 * e * 2.2
			"cheer", "boo":
				var L: float = LENGTH[kind]
				var k := _lp_k(1400.0 if kind == "cheer" else 600.0)
				lp += (rng.randf_range(-1, 1) - lp) * k
				lp2 += (lp - lp2) * k
				var env := sin(PI * t / L) * (0.75 + 0.25 * sin(TAU * (7.0 if kind == "cheer" else 3.0) * t))
				ph += TAU * 120.0 * (1.0 - 0.3 * t / L) / RATE
				s = (lp2 * 2.2 + (0.0 if kind == "cheer" else 0.25 * sin(ph))) * env * 0.9
			"ward_touch":
				# One brief, rounded wand response. No noise impulses and no sustained stream.
				var u := t / float(LENGTH[kind])
				var env := smoothstep(0.0, 0.09, u) * (1.0 - smoothstep(0.10, 1.0, u))
				var phase := TAU * tone * (415.0 * t - 80.0 * t * t)
				s = env * (0.28 * sin(phase) + 0.055 * sin(2.01 * phase))
			"hum":
				# The Hand of Jupiter's grip: a low chord that wavers, whole cycles to the second, so that it loops with no seam.
				var wav := 1.0 + 0.2 * sin(TAU * 4.0 * t)
				s = (0.5 * sin(TAU * 110.0 * t + 0.8 * sin(TAU * 3.0 * t)) + 0.3 * sin(TAU * 165.0 * t) + 0.2 * sin(TAU * 220.0 * t + 0.5 * sin(TAU * 2.0 * t)) + 0.07 * sin(TAU * 1320.0 * t) * (0.5 + 0.5 * sin(TAU * 5.0 * t))) * wav * 0.42
				for pt in pops:
					var u: float = t - float(pt)
					if u >= 0.0 and u < 0.007:
						s += rng.randf_range(-1.0, 1.0) * 0.55 * (1.0 - u / 0.007)
			"zap":
				# An electric snap: noise chopped fast, with a pitch that climbs through it, dying away.
				var kz := _lp_k(7000.0)
				lp += (rng.randf_range(-1, 1) - lp) * kz
				var gate := 1.0 if fmod(t * 140.0, 1.0) < 0.55 else 0.3
				s = (lp * 1.8 * gate + sin(TAU * (900.0 + 3200.0 * t) * t) * 0.25) * exp(-t * 11.0)
			"thunder":
				# Thunder: a crack at the front of it, and a long low rumble that swells and dies.
				var kt := _lp_k(170.0)
				lp += (rng.randf_range(-1, 1) - lp) * kt
				lp2 += (lp - lp2) * kt
				s = lp2 * 11.0 * exp(-t * 2.0) * (0.7 + 0.3 * sin(TAU * 6.0 * t)) + sin(TAU * 52.0 * t) * exp(-t * 3.0) * 0.5 + rng.randf_range(-1.0, 1.0) * exp(-t * 60.0) * 0.9
			"crack":
				# A bolt let go: a sharp crack of noise, a thump falling in pitch under it, a ring of metal after.
				var kc := _lp_k(6000.0)
				lp += (rng.randf_range(-1, 1) - lp) * kc
				s = lp * 2.4 * exp(-t * 55.0) + sin(TAU * (130.0 - 70.0 * minf(1.0, t / 0.18)) * t) * exp(-t * 9.0) * 0.8 + sin(TAU * 1760.0 * tone * t) * exp(-t * 22.0) * 0.25
			"honk":
				# A clown's horn: a square tone, its harmonics stopped below the hiss (a raw square
				# clicked at every edge).
				var sq := 0.0
				for hh in [1, 3, 5, 7, 9]:
					sq += sin(TAU * 233.0 * hh * t) / hh
				s = sq * 0.4 * minf(1.0, t * 40.0) * minf(1.0, (0.45 - t) * 20.0)
			"draw":
				# A bow string creaking back.
				lp += (rng.randf_range(-1, 1) - lp) * 0.08
				s = (lp * 0.6 + 0.25 * sin(TAU * (140.0 + 90.0 * t) * t)) * sin(PI * t / 0.5) * 0.7
			"twang":
				s = (sin(TAU * 196.0 * tone * t) + 0.5 * sin(TAU * 392.0 * tone * t) * exp(-t * 18.0)) * exp(-t * 11.0) * 0.55
			"shatter":
				# Clay giving way: the pot's own knock, a crack in the first few thousandths of a second, and the
				# shards clattering down, each a short ring of clay at its own pitch and moment. (A rattle of noise
				# over it all, a third of a second of it, was a static at every pot that broke: user, three pots.)
				ph += TAU * (200.0 - 70.0 * minf(1.0, t / 0.05)) * tone / RATE
				var knock := sin(ph) * exp(-t * 38.0) * 0.7 + sin(ph * 1.9) * exp(-t * 55.0) * 0.25
				var kk := _lp_k(3000.0)
				lp += (rng.randf_range(-1, 1) - lp) * kk
				lp2 += (lp - lp2) * kk
				var crack := lp2 * 2.2 * exp(-t * 420.0)
				var rings := 0.0
				for sh in shards:
					var u: float = t - float(sh[0])
					if u >= 0.0 and u < 0.06:
						rings += (sin(TAU * float(sh[1]) * tone * u) + 0.4 * sin(TAU * float(sh[1]) * 2.76 * tone * u)) * float(sh[3]) * exp(-u * float(sh[2])) * minf(1.0, u * 2500.0)
				s = knock + crack + rings * 0.5
			"grunt", "pain", "scream", "growl", "hiss", "trumpet", "screech", "roar":
				s = _voice_sample(kind, t, rng, take)
			"thump":
				# A cupped palm on a barrel chest: a deep hollow boom that drops in pitch, the
				# chest ringing a moment, and the smack of the hand on top.
				var f := 82.0 * tone * (1.0 + 0.7 * exp(-t * 35.0))
				var body := sin(TAU * f * t) * exp(-t * 14.0) + 0.35 * sin(TAU * f * 2.1 * t) * exp(-t * 26.0)
				var k := _lp_k(2200.0)
				lp += (rng.randf_range(-1, 1) - lp) * k
				lp2 += (lp - lp2) * k
				s = body * 0.6 * minf(1.0, t * 600.0) + lp2 * exp(-t * 300.0) * 0.6
			"pickup":
				s = sin(TAU * (600.0 + 2500.0 * t) * t) * exp(-t * 25.0) * 0.6
			"tick":
				# A menu press: a small dry knock of wood on stone.
				var k := _lp_k(2400.0)
				lp += (rng.randf_range(-1, 1) - lp) * k
				lp2 += (lp - lp2) * k
				s = sin(TAU * 820.0 * t) * 0.3 * exp(-t * 70.0) + lp2 * 0.75 * exp(-t * 300.0)
			"boing":
				# A spring let go: a low tone that wobbles up and down as it dies away.
				s = sin(TAU * 150.0 * tone * t * (1.0 + 0.35 * sin(TAU * 9.0 * t) * exp(-t * 3.0))) * exp(-t * 5.0) * 0.6
			"squeak":
				s = sin(TAU * (900.0 + 1400.0 * sin(PI * t / 0.18)) * tone * t) * sin(PI * t / 0.18) * 0.4
			"freeze":
				# Ice: a bright crack, then a tinkle of little shards (the tinkle swells and fades
				# smoothly: switched on and off it clicked).
				var k := _lp_k(3500.0)
				lp += (rng.randf_range(-1, 1) - lp) * k
				lp2 += (lp - lp2) * k
				s = lp2 * 2.0 * exp(-t * 40.0) + sin(TAU * 3100.0 * tone * t) * exp(-t * 9.0) * (0.15 + 0.1 * sin(TAU * 23.0 * t))
			"giggle":
				# A run of "hee"s, each a little higher.
				var k := int(t / 0.12)
				var u := fmod(t, 0.12) / 0.12
				s = sin(TAU * (520.0 + 40.0 * k) * tone * t) * sin(PI * u) * (0.5 + 0.3 * sin(TAU * 1040.0 * t)) * exp(-t * 2.0) * 0.4
			"bell":
				s = (sin(TAU * 660.0 * t) + 0.5 * sin(TAU * 1584.0 * t) + 0.25 * sin(TAU * 2310.0 * t)) * exp(-t * 3.0) * 0.35
			"horn":
				var v := sin(TAU * 196.0 * t) + 0.5 * sin(TAU * 392.0 * t) + 0.3 * sin(TAU * 588.0 * t)
				s = v * 0.25 * minf(1.0, t * 8.0) * minf(1.0, (1.0 - t) * 6.0)
			_:
				var k := _lp_k(600.0)
				lp += (rng.randf_range(-1, 1) - lp) * k
				lp2 += (lp - lp2) * k
				ph += TAU * 90.0 * tone * (1.0 - 2.0 * t) / RATE
				s = (sin(ph) + lp2 * 1.5) * exp(-t * 20.0) * 0.9
		buf[i] = s
	if kind != "hum":
		_finish(buf)   # (a loop has no ends to fade)
	for i in n:
		data.encode_s16(i * 2, int(clampf(buf[i], -1.0, 1.0) * 32000))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = data
	if kind == "hum":
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = n
	return w

## The blows' own sounds (a cut biting in, the flat of a blade, bone giving, steel skidding off
## a plate, a club's knock): ringing tones with noise only at the instant of contact (raw noise
## was a hiss of static over every blow, filtered noise a deep one), and levelled to a peak well under full
## scale (they come two and three to a blow, and clipped, they crackled).
const BLOWS := {"chop": 0.55, "flat": 0.45, "crunch": 0.5, "scrape": 0.4, "thud": 0.7, "slash": 0.45, "stab": 0.5, "boom": 0.75}   # each one's peak
const PEAK := 0.7   # no other sound made here goes higher (a few at once must not clip)

## Every made sound: a 2 ms onset and a 6 ms close (no click at either end: a sound that starts
## or stops on a full sample clicks), and no peak over PEAK.
static func _finish(buf: PackedFloat32Array) -> void:
	var n := buf.size()
	var a := maxi(1, int(0.002 * RATE))
	var r := maxi(1, int(0.006 * RATE))
	var peak := 0.0
	for i in n:
		var g := 1.0
		if i < a:
			g = float(i) / a
		if i >= n - r:
			g = minf(g, float(n - 1 - i) / r)
		buf[i] *= g
		peak = maxf(peak, absf(buf[i]))
	if peak > PEAK:
		var k := PEAK / peak
		for i in n:
			buf[i] *= k

static func _lp_k(hz: float) -> float:
	return 1.0 - exp(-TAU * hz / RATE)

## Two poles of low-pass on `x` at `hz` (state in st[at], st[at + 1]): noise rounded off twice.
static func _lp2(st: Array, at: int, x: float, hz: float) -> float:
	var k := _lp_k(hz)
	st[at] += (x - st[at]) * k
	st[at + 1] += (st[at] - st[at + 1]) * k
	return st[at + 1]

## The band between `lo` and `hi`: two two-pole low-passes, one off the other (four states).
static func _band(st: Array, at: int, x: float, lo: float, hi: float) -> float:
	return _lp2(st, at, x, hi) - _lp2(st, at + 2, x, lo)

func _blow_sound(kind: String, take: int, n: int) -> PackedFloat32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(kind) + take * 7919
	var tone := 1.0 + (take - 1) * 0.06
	var out := PackedFloat32Array()
	out.resize(n)
	var L := float(n) / RATE
	# A blow on a body is two things heard at once: the body taking it (a low knock, falling in
	# pitch, the weight of it) and the skin and flesh at the spot (a burst of noise shaped to a
	# band and gone in a few hundredths of a second: the smack, the thwack, the wet bite). Kept
	# that short, the noise is the impact; drawn out it was a static under every blow (user), and
	# with none at all the blows rang like bells and sounded like nothing real (user, again).
	var nz := [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]   # two-pole low-pass states
	var ph := [0.0, 0.0, 0.0, 0.0]
	# Bone giving way: a few dry cracks, each a short grain of bright noise, at set moments.
	var cracks := []
	if kind == "crunch":
		var tc := 0.004
		for j in rng.randi_range(4, 7):
			cracks.append([tc, rng.randf_range(0.0025, 0.005), rng.randf_range(0.55, 1.0) * exp(-tc * 8.0)])
			tc += rng.randf_range(0.008, 0.03)
	# A wet bite: the flesh parting in a few small tears, not one smooth burst.
	var grain := [rng.randf_range(20.0, 34.0), rng.randf_range(0.0, TAU)]
	for i in n:
		var t := float(i) / RATE
		var w := rng.randf_range(-1.0, 1.0)
		var s := 0.0
		match kind:
			"chop":
				# A blade biting into meat: the thwack of the edge, the wet give of the flesh, and
				# the body knocked under it.
				var thwack := _band(nz, 0, w, 700.0, 2400.0) * exp(-t * 70.0)
				var wet := _band(nz, 4, w, 260.0, 900.0) * exp(-t * 38.0) * (0.55 + 0.45 * sin(TAU * grain[0] * t + grain[1]))
				ph[0] += TAU * (145.0 - 60.0 * minf(1.0, t / 0.06)) * tone / RATE
				s = thwack * 2.4 + wet * 2.0 + sin(ph[0]) * 0.55 * exp(-t * 24.0)
			"flat":
				# The flat of a blade on flesh: a slap, no edge in it.
				var slap := _band(nz, 0, w, 800.0, 2800.0) * exp(-t * 110.0)
				ph[0] += TAU * 200.0 * tone / RATE
				s = slap * 3.0 + sin(ph[0]) * 0.3 * exp(-t * 50.0)
			"crunch":
				# Bone giving: a low knock, the flesh over it, and a run of dry cracks.
				# Each crack a dry snap: a short ring of the bone and a grain of noise under it, both
				# gone in a few milliseconds (bright noise alone hissed).
				var crk := 0.0
				var ring := 0.0
				for c in cracks:
					var u: float = t - float(c[0])
					if u >= 0.0 and u < 0.03:
						ring += sin(TAU * (1100.0 + 900.0 * float(c[1]) / 0.005) * tone * u) * float(c[2]) * exp(-u * 420.0) * minf(1.0, u * 1000.0)
					if u >= 0.0 and u < float(c[1]):
						crk += w * float(c[2]) * sin(PI * u / float(c[1]))
				var cr := _band(nz, 0, crk, 700.0, 2200.0)
				var flesh := _band(nz, 4, w, 180.0, 650.0) * exp(-t * 60.0)
				ph[0] += TAU * 105.0 * tone / RATE
				s = sin(ph[0]) * 0.55 * exp(-t * 24.0) + flesh * 1.0 + cr * 1.4 + ring * 0.45
			"scrape":
				# Steel skidding off a plate: the ring of it sliding down, rough with the plate's
				# grain (the grain a flutter on the ring, not a grind of noise).
				var slide := 1.0 - 0.15 * t / L
				ph[0] += TAU * 1650.0 * tone * slide / RATE
				ph[1] += TAU * 2480.0 * tone * slide / RATE
				ph[2] += TAU * 1130.0 * tone * slide / RATE
				var rough := 0.6 + 0.4 * sin(TAU * 31.0 * t) * sin(TAU * 47.0 * t + 1.3)
				var tick := _band(nz, 0, w, 1500.0, 3200.0) * exp(-t * 250.0)
				s = (sin(ph[0]) * 0.5 + sin(ph[1]) * 0.3 + sin(ph[2]) * 0.3 * rough) * exp(-t * 7.5) * 0.6 + tick * 1.2
			"slash":
				# A cut that only opens the skin: a quick light thwack across it and a little knock.
				var cut := _band(nz, 0, w, 1100.0, 3200.0) * exp(-t * 95.0)
				ph[0] += TAU * 165.0 * tone / RATE
				s = cut * 2.4 + sin(ph[0]) * 0.28 * exp(-t * 45.0)
			"stab":
				# A point driven in: a dull thrust, a wet push into the flesh, the body knocked.
				var push := _band(nz, 0, w, 380.0, 1400.0) * exp(-t * 48.0)
				var wet := _band(nz, 4, w, 180.0, 600.0) * exp(-t * 30.0) * (0.6 + 0.4 * sin(TAU * grain[0] * t + grain[1]))
				ph[0] += TAU * (185.0 - 65.0 * minf(1.0, t / 0.1)) * tone / RATE
				s = push * 2.2 + wet * 1.8 + sin(ph[0]) * 0.55 * exp(-t * 24.0)
			"thud":
				# A club or a fist on a body: a deep knock, the body's ring over it and the dull
				# smack of the flesh taking it.
				var smack := _band(nz, 0, w, 160.0, 900.0) * exp(-t * 42.0)
				ph[0] += TAU * (88.0 - 22.0 * minf(1.0, t / 0.15)) * tone / RATE
				ph[1] += TAU * 176.0 * tone / RATE
				s = sin(ph[0]) * exp(-t * 19.0) + sin(ph[1]) * 0.3 * exp(-t * 36.0) + smack * 2.6
			"boom":
				# A pot of powder going off: the crack of it, the whump of the air thrown out, and
				# the deep roll that follows. The roll is tones, falling and beating against each
				# other, not noise: rumbling noise that low and that long was heard as a static
				# under every blast (user, twice). The whump is a short burst, not a long one.
				var crack := _band(nz, 0, w, 600.0, 3800.0) * exp(-t * 160.0)
				var whump := _band(nz, 4, w, 120.0, 520.0) * exp(-t * 14.0)
				ph[0] += TAU * (62.0 - 20.0 * minf(1.0, t / 0.6)) * tone / RATE
				ph[1] += TAU * (91.0 - 26.0 * minf(1.0, t / 0.5)) * tone / RATE
				ph[2] += TAU * 47.0 * tone / RATE
				var roll := (sin(ph[0]) + 0.6 * sin(ph[1]) + 0.45 * sin(ph[2] + 0.7 * sin(TAU * 3.0 * t))) * exp(-t * 2.6) * minf(1.0, t / 0.02)
				s = crack * 1.1 + whump * 3.2 + roll * 0.85
		s *= minf(1.0, t * 450.0) * minf(1.0, (L - t) * 200.0)   # (a 2 ms onset and a 5 ms close: no click at either end)
		out[i] = s
	# Nothing under 40 Hz (two poles of high-pass): below that a blow or a blast is only a push of
	# the speaker, heard as a rumble of static on small ones and a drone through the reverb.
	var hp := [0.0, 0.0]
	var hk := _lp_k(40.0)
	for i in n:
		hp[0] += (out[i] - hp[0]) * hk
		var x1: float = out[i] - hp[0]
		hp[1] += (x1 - hp[1]) * hk
		out[i] = x1 - hp[1]
	# Levelled: every take to the same peak, well under full scale.
	var peak := 0.0
	for v in out:
		peak = maxf(peak, absf(v))
	if peak > 1e-6:
		var k: float = float(BLOWS[kind]) / peak
		for i in n:
			out[i] *= k
	return out

## A voice: a throat (a pulse train at the pitch, with its vibrato and its break) through two
## formants (a vowel), with breath noise. Men grunt with the effort, cry out when struck and
## scream when a limb comes off; beasts growl, hiss, trumpet, screech or roar. Only the shape
## of each call lives here; who makes it, and how deep, is the caller's (voice()).
func _voice_sample(kind: String, t: float, rng: RandomNumberGenerator, take: int) -> float:
	var L: float = LENGTH[kind]
	var u := t / L
	var f0 := 120.0
	var env := 1.0
	var noise := 0.1
	var f1 := 600.0
	var f2 := 1200.0
	var rasp := 0.0
	match kind:
		"grunt":
			# "Hngh": a short push from the belly, pitch falling.
			f0 = 130.0 * (1.0 - 0.3 * u) * (1.0 + 0.08 * take)
			env = minf(1.0, t * 60.0) * exp(-t * 7.0)
			f1 = 450.0; f2 = 1100.0; noise = 0.25
		"pain":
			# "Agh!": a jump up, a wobble, and a fall away.
			f0 = (170.0 + 60.0 * sin(PI * u) - 40.0 * u) * (1.0 + 0.06 * take) * (1.0 + 0.03 * sin(TAU * 7.0 * t))
			env = minf(1.0, t * 40.0) * (1.0 - u) * (1.0 - u)
			f1 = 750.0; f2 = 1300.0; noise = 0.18
		"scream":
			# A long high cry that breaks on the way down.
			f0 = (260.0 + 120.0 * sin(PI * minf(1.0, u * 1.6)) - 60.0 * u) * (1.0 + 0.05 * take) * (1.0 + 0.05 * sin(TAU * 6.0 * t + take))
			env = minf(1.0, t * 30.0) * (1.0 if u < 0.6 else (1.0 - u) / 0.4)
			f1 = 900.0; f2 = 1700.0; noise = 0.22; rasp = 0.35
		"growl":
			# Low, rough, the throat rattling.
			f0 = 55.0 * (1.0 + 0.1 * take) * (1.0 + 0.1 * sin(TAU * 25.0 * t))
			env = minf(1.0, t * 20.0) * (1.0 - u) * (0.7 + 0.3 * sin(TAU * 14.0 * t))
			f1 = 350.0; f2 = 900.0; noise = 0.3; rasp = 0.8
		"hiss":
			# Breath forced through the fangs: all noise, a narrow bright band.
			f0 = 0.0
			env = sin(PI * u) * (0.85 + 0.15 * sin(TAU * 30.0 * t))
			f1 = 2600.0; f2 = 4200.0; noise = 1.0
		"trumpet":
			# A brass blast that climbs and cracks at the top.
			f0 = (240.0 + 160.0 * minf(1.0, u * 2.5)) * (1.0 + 0.04 * take) * (1.0 + 0.02 * sin(TAU * 9.0 * t))
			env = minf(1.0, t * 12.0) * minf(1.0, (1.0 - u) * 5.0)
			f1 = 700.0; f2 = 1900.0; noise = 0.08; rasp = 0.5
		"screech":
			# High and thin, sliding down.
			f0 = (900.0 - 350.0 * u) * (1.0 + 0.06 * take) * (1.0 + 0.04 * sin(TAU * 18.0 * t))
			env = minf(1.0, t * 50.0) * (1.0 - u)
			f1 = 1800.0; f2 = 3200.0; noise = 0.15; rasp = 0.3
		"roar":
			# Opens with a bark, then a chest-deep bellow that sags away.
			f0 = (90.0 + 50.0 * exp(-t * 6.0) - 20.0 * u) * (1.0 + 0.07 * take) * (1.0 + 0.06 * sin(TAU * 11.0 * t))
			env = minf(1.0, t * 30.0) * (1.0 if u < 0.5 else (1.0 - u) * 2.0) * (0.8 + 0.2 * sin(TAU * 17.0 * t))
			f1 = 500.0; f2 = 1100.0; noise = 0.25; rasp = 0.6
	env *= minf(1.0, (1.0 - u) * 10.0)   # every call closes, none is cut off
	# The throat: a pulse train, its harmonics shaped by the two formants (a resonance each).
	var s := 0.0
	if f0 > 0.0:
		# (The phase run up from the pitch sample by sample: f0 * t jumped as the pitch moved, a
		# click a cycle, a crackle through every growl and roar.)
		_vph = fmod(_vph + f0 / RATE, 1.0)
		var ph := fmod(_vph + 0.2 * rasp * sin(TAU * 33.0 * t) + 1.0, 1.0)
		for h in range(1, 14):
			var fh := f0 * h
			var a := 1.0 / h
			var r1 := fh / f1
			var r2 := fh / f2
			a *= 1.0 / (1.0 + 4.0 * (r1 - 1.0) * (r1 - 1.0)) + 0.6 / (1.0 + 4.0 * (r2 - 1.0) * (r2 - 1.0)) + 0.05
			s += a * sin(TAU * h * ph)
		s *= 0.35
		if rasp > 0.0:
			_vph2 = fmod(_vph2 + 0.5 * f0 / RATE, 1.0)
			s *= 1.0 - rasp * 0.4 * maxf(0.0, sin(TAU * _vph2))   # the fold catching every other beat
	# Breath through the vowel: noise around the first formant.
	# (Rounded off twice: one pole left near white noise on top, a fizz over every call.)
	var kb := clampf(f1 / 3000.0, 0.08, 0.6)
	_vlp += (rng.randf_range(-1.0, 1.0) - _vlp) * kb
	_vlp2 += (_vlp - _vlp2) * kb
	s += _vlp2 * noise * 1.1
	return clampf(s * env * 0.9, -1.0, 1.0)

var _vlp := 0.0
var _vlp2 := 0.0
var _vph := 0.0
var _vph2 := 0.0

## The rendered voices (art/audio/voices, built by tools/build_voices.py from CC0 recordings, see
## art/CREDITS.md): "<species>_<call>", "man_<throat>_<call>" (light, mid, heavy; six takes) or "<giant>_<call>", three takes each. Loaded once; a missing one plays the on-the-fly voice instead.
const VOICE_DIR := "res://art/audio/voices/"
var _voices := {}
## The sounds' own dice: a take, a pitch, a level. Never the game's (randf), which the fight
## rolls from: a sound plays or not by the wall clock and the audio thread, and the fight drawing
## from the same dice would go a different way each time it is run (the trailer's two passes).
var _vary := RandomNumberGenerator.new()

## A take of a rendered voice, never the one heard last (a man struck twice cried the one cry).
func _pick_take(key: String) -> AudioStream:
	var takes: Array = _voice_takes(key)
	if takes.is_empty():
		return null
	var i := _vary.randi() % takes.size()
	if takes.size() > 1 and i == int(_last_take.get(key, -1)):
		i = (i + 1 + _vary.randi() % (takes.size() - 1)) % takes.size()
	_last_take[key] = i
	return takes[i]

func _voice_stream(key: String) -> AudioStream:
	return _pick_take(key)

## A rendered voice's takes, loaded once: by the bank's thread before they are first cried
## (_fill_bank), or here when asked for before its turn.
var _voices_lock := Mutex.new()
func _voice_takes(key: String) -> Array:
	_voices_lock.lock()
	var got = _voices.get(key)
	_voices_lock.unlock()
	if got != null:
		return got
	var takes := []
	for i in range(1, MAX_TAKES + 1):
		var path := VOICE_DIR + "%s_%d.ogg" % [key, i]
		var st: AudioStream = null
		if ResourceLoader.exists(path):
			st = load(path)
		elif FileAccess.file_exists(path):
			st = AudioStreamOggVorbis.load_from_file(path)
		if st:
			takes.append(st)
	_voices_lock.lock()
	# (Loaded by the other thread meanwhile: its takes are the ones.)
	if _voices.has(key):
		takes = _voices[key]
	else:
		_voices[key] = takes
	_voices_lock.unlock()
	return takes

## The sound of a pot bursting, one for each kind of pot (art/audio/pots/<kind>.wav, made for the game from nothing but
## synthesis, see art/CREDITS.md): the clay giving way, then what was in it (the fire catching and crackling, the poison
## bubbling, the bees, the bleat of the goat, the chime of the mystery pot...); the thunder pot's is the blast too, with the
## pot bursting in it (user, from three: the soft boom and the pot loud over it). "pot_clay" is the clay alone, for a kind of
## pot that has no sound of its own yet.
const POT_DIR := "res://art/audio/pots/"
const POT_SOUNDS := ["pot_clay", "pot_thunder", "pot_fire", "pot_acid", "pot_oil", "pot_honey", "pot_garum", "pot_smoke", "pot_bees", "pot_mystery", "pot_nail", "pot_caltrops", "pot_chickens", "pot_goat", "pot_confetti", "pot_grape"]
var _pots := {}   # sound -> its stream (null: no such file in this build), loaded once

## Which of POT_SOUNDS a pot of this kind is heard as.
static func pot_key(type: String) -> String:
	return type if POT_SOUNDS.has(type) else "pot_clay"

## A pot's stream, loaded once: by the bank's thread before the first pot bursts (_fill_bank), or here when asked for first.
func _pot_stream(key: String) -> AudioStream:
	_voices_lock.lock()
	var known := _pots.has(key)
	var got: AudioStream = _pots.get(key)
	_voices_lock.unlock()
	if known:
		return got
	var path := POT_DIR + key + ".wav"
	var st: AudioStream = load(path) if ResourceLoader.exists(path) else null
	_voices_lock.lock()
	_pots[key] = st
	_voices_lock.unlock()
	return st

## A pot bursting at `at`: its sound (pitch and level vary a little with each pot, as the blows' do). Without the file, the shatter made here.
func pot(type: String, at: Vector3, gain := 1.0) -> void:
	if _players.is_empty() or gain < 0.05 or backdrop_mul <= 0.0:
		return
	var st := _pot_stream(pot_key(type))
	if st == null:
		play("shatter", at, gain * 0.6)
		return
	for p in _players:
		if not p.playing:
			p.stream = st
			p.global_position = at
			p.volume_db = linear_to_db(clampf(gain * volume * backdrop_mul, 0.01, 1.0)) + _vary.randf_range(-1.0, 1.0)
			p.pitch_scale = _vary.randf_range(0.96, 1.04)
			preload("res://scripts/duel/pairs/acoustic_lens.gd").once(p)
			p.play()
			return

## The metal sounds (art/audio/clash/<key>_<take>.ogg, three takes of each, made by tools/make_clashes.py; which of them a touch is, is ClashSound's to say), loaded once like the voices' are and played
## as the kind "clash_<key>" by `play`. A key with no file in this build plays the clang made here.
const CLASH_DIR := "res://art/audio/clash/"
var _clashes := {}   # key -> its takes

func _clash_takes(key: String) -> Array:
	_voices_lock.lock()
	var got = _clashes.get(key)
	_voices_lock.unlock()
	if got != null:
		return got
	var takes := []
	for i in range(1, MAX_TAKES + 1):
		var path := CLASH_DIR + "%s_%d.ogg" % [key, i]
		var st: AudioStream = null
		if ResourceLoader.exists(path):
			st = load(path)
		elif FileAccess.file_exists(path):
			st = AudioStreamOggVorbis.load_from_file(path)
		if st:
			takes.append(st)
	_voices_lock.lock()
	# (Loaded by the other thread meanwhile: its takes are the ones.)
	if _clashes.has(key):
		takes = _clashes[key]
	else:
		_clashes[key] = takes
	_voices_lock.unlock()
	return takes

func _play_clash(key: String, at: Vector3, gain: float) -> void:
	# (One touch of two weapons came as a run of contacts a few ms apart: one sound, whichever key each was.)
	var now := Time.get_ticks_msec()
	var lp = _last_play.get("clash")
	if lp != null and now - int(lp[0]) < int(REPEAT_S * 1000.0) and (lp[1] as Vector3).distance_to(at) < 1.5:
		return
	_last_play["clash"] = [now, at]
	var takes := _clash_takes(key)
	if takes.is_empty():
		play("clang", at, gain)
		return
	var i := _vary.randi() % takes.size()
	if takes.size() > 1 and i == int(_last_take.get("clash:" + key, -1)):
		i = (i + 1 + _vary.randi() % (takes.size() - 1)) % takes.size()
	_last_take["clash:" + key] = i
	for p in _players:
		if not p.playing:
			p.stream = takes[i]
			p.global_position = at
			p.volume_db = linear_to_db(clampf(gain * volume * backdrop_mul, 0.01, 1.0)) + _vary.randf_range(-1.0, 1.0)
			p.pitch_scale = _vary.randf_range(0.96, 1.04)
			preload("res://scripts/duel/pairs/acoustic_lens.gd").once(p)
			p.play()
			return

## A character's voice: `pitch` 1.0 for a man, lower for the big (a giant at 0.6, an elephant at
## 0.5), higher for the small. `file` names a rendered voice ("lion_call"); without one, or
## without the file, the voice is made on the fly from `kind`.
func voice(kind: String, at: Vector3, gain := 1.0, pitch := 1.0, file := "") -> void:
	if _players.is_empty() or gain < 0.05 or backdrop_mul <= 0.0:
		return
	for p in _players:
		if not p.playing:
			var st: AudioStream = _voice_stream(file) if file != "" else null
			p.stream = st if st else _one_shot(kind, _vary.randi() % TAKES)
			p.global_position = at
			p.volume_db = linear_to_db(clampf(gain * volume * backdrop_mul, 0.01, 1.0)) + _vary.randf_range(-1.5, 1.5)
			p.pitch_scale = clampf(pitch * _vary.randf_range(0.92, 1.08), 0.3, 3.0)
			preload("res://scripts/duel/pairs/acoustic_lens.gd").once(p)
			p.play()
			return

## A sound of the menus, heard the same everywhere (not placed in the arena).
func ui(kind: String, gain := 0.5) -> void:
	if _ui_player == null:
		return
	_ui_player.stream = _one_shot(kind)
	_ui_player.volume_db = linear_to_db(clampf(gain * volume, 0.01, 1.0))
	_ui_player.pitch_scale = _vary.randf_range(0.94, 1.06)
	_ui_player.play()

## The one sound in the one place again within REPEAT_S is the same sound: one blow came as a run
## of contacts a few milliseconds apart, each starting the blow's sound over the last, a crackle
## like static on every hit (user: a sword on a gladiator).
const REPEAT_S := 0.08
var _last_play := {}   # kind -> [msec, position]
func play(kind: String, at: Vector3, gain := 1.0) -> void:
	if _players.is_empty() or gain < 0.05 or backdrop_mul <= 0.0:
		return
	if ClashSound.is_kind(kind):
		_play_clash(kind.substr(ClashSound.PREFIX.length()), at, gain)
		return
	var now := Time.get_ticks_msec()
	var lp = _last_play.get(kind)
	if lp != null and now - int(lp[0]) < int(REPEAT_S * 1000.0) and (lp[1] as Vector3).distance_to(at) < 1.5:
		return
	_last_play[kind] = [now, at]
	for p in _players:
		if not p.playing:
			p.stream = _one_shot(kind, _vary.randi() % TAKES)
			p.global_position = at
			p.volume_db = linear_to_db(clampf(gain * volume * backdrop_mul, 0.01, 1.0)) + _vary.randf_range(-1.5, 1.5)
			p.pitch_scale = _vary.randf_range(0.88, 1.12)
			if kind == "horn" or kind == "bell":
				duck(1.4)
			preload("res://scripts/duel/pairs/acoustic_lens.gd").once(p)
			p.play()
			return
