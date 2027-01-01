class_name SoundDirector
extends Node
## The courtyard's sound (docs/DESIGN.md "סוכני הבנייה" row 15, "סאונד": a drawing sound that rises with the charge, the
## Ward, hits, breaking, the perfect-cast bell, music; "קול": stone halls' echoes and murmured spells). One per Courtyard
## (Courtyard.build attaches it). Every event, its files and how it plays are in data/sounds.json; every number in
## data/tuning.json (sound.*, voice.*).
##
## What it listens to (signals and read-only looks, never a write to anything that moves):
##   CasterInput  stroke_started -> the lock tik, a breath in, the drawing hum and the murmur; while drawing the hum's pitch
##                and level follow the charge (casting.full_charge_s), its air layer the pen's speed, sparks tick at the pen,
##                and the murmur (phrases strung one after another, wordless) follows the intensity (charge and size);
##                stroke_released -> the phrase fades, a soft breath out, the hum fades, the cast (spell.<school>.cast once
##                a Caster tells the school; a neutral release only when the input has no caster);
##                stroke_cancelled -> the phrase and the hum are cut, the fizzle.
##   Caster (build step 3+, duck-typed: a node with a `cast` signal and a `wizard`) cast -> the school's cast, the perfect
##                bell, a misfire.
##   Fighter      hit_taken -> the blow on flesh, a bone, a limb off; his pain (held back) by its damage; died -> his last
##                breath. Footsteps when a foot's swing ends (Fighter.feet), the robe on starting/stopping and fast turns.
##   Breakable    hit -> the crack; broke -> the groan, then the crash when its first falling piece meets the floor, and
##                rubble as the other pieces land (Breakable.pieces' velocities, read only).
##   The courtyard: the night bed, a loop at each torch light on the walls, the fountain at its place, a far owl now and then.
## Buses: Master (limiter), Voices, SFX, Ambience, Music (default_bus_layout.tres; SoundBank.build_buses() sets them from tuning): the
## courtyard's stone (two bright early slaps and a medium tail) on Voices and SFX.
## Deterministic and harmless: it draws only from its own RandomNumberGenerator (sound.rng_seed), keeps its own clock, adds no
## physics object and no physics query (its players' area_mask is 0), and never writes to a body, a fighter or a stroke.
## Wrecksmith's procedural Sfx autoload is hushed while it is attached (Sfx.backdrop_mul), so nothing plays twice.
## `events_log` keeps every event played (time, event, who): the tests read it.

static var current: SoundDirector = null
## Off: Courtyard.build attaches none (the determinism check builds a court without sound to compare). The environment
## variable ORDAN_SOUND=0 turns it off too.
static var enabled: bool:
	get:
		return SoundBank.enabled
	set(on):
		SoundBank.enabled = on

var court: Node3D
var rng := RandomNumberGenerator.new()
var clock := 0.0
var events_log: Array = []                 # [{t, ev, who}]
var silent_hits := 0                       # pending events asked for with no fallback (silence)
var torches := 0                           # torch loops started
var _p3: Array[AudioStreamPlayer3D] = []
var _p2: Array[AudioStreamPlayer] = []
var _info := {}                            # player -> {ev, key, base, live, env, rate, follow: Callable, stop}
var _last := {}                            # "event|who" -> clock of its last play
var _last_take := {}                       # "event|identity" -> the take played last
var _wiz := {}                             # Wizard -> state (Dictionary)
var _known := {}                           # instance id -> true: casters, Casters, props connected
var _pieces := {}                          # piece instance id -> its vertical speed last step
var _falling: Array = []                   # [{at: Vector3, t, crashed}]
var _scan_t := 0.0
var _started := false
var _next_owl := 0.0
# Rooms can overlap during a transfer. Only the last owner restores
# the old procedural player's mix, even if the first room leaves first.
static var _owners: Array[SoundDirector] = []
static var _sfx_mul_was := 1.0


## Ordan's own recorded effects use the effects slider and the SFX bus.
## backdrop_mul silences legacy synths. It is not an effects slider.
static func cue_gain(volume: float) -> float:
	if not enabled or OS.get_environment("ORDAN_SOUND") == "0":
		return 0.0
	return maxf(0.0, volume)


## The sound of `court` (a Courtyard): null when sound is off.
static func attach(c: Node3D) -> SoundDirector:
	if not enabled or OS.get_environment("ORDAN_SOUND") == "0":
		return null
	var d := SoundDirector.new()
	d.name = "SoundDirector"
	d.court = c
	c.add_child(d)
	return d


func _ready() -> void:
	current = self
	_owners.append(self)
	rng.seed = Tuning.i("sound.rng_seed")
	SoundBank.build_buses()
	if court is Courtyard and court.hits != null:
		court.hits.landed.connect(_spell_hit)
	if DisplayServer.get_name() != "headless":
		SoundBank.warm_spells()
	var sfx := get_node_or_null("/root/Sfx")   # (Wrecksmith's autoload, looked up: a --script tool has no autoloads)
	if sfx != null:
		if _owners.size() == 1:
			_sfx_mul_was = float(sfx.get("backdrop_mul"))
		sfx.set("backdrop_mul", 0.0)
	for i in Tuning.i("sound.pool_3d"):
		var p := AudioStreamPlayer3D.new()
		p.name = "S3_%d" % i
		_setup3(p)
		add_child(p)
		_p3.append(p)
	for i in Tuning.i("sound.pool_2d"):
		var p := AudioStreamPlayer.new()
		p.name = "S2_%d" % i
		add_child(p)
		_p2.append(p)
	var first: Array = Tuning.arr("sound.owl_first_s")
	_next_owl = rng.randf_range(float(first[0]), float(first[1]))


func _exit_tree() -> void:
	_owners.erase(self)
	if current == self:
		current = null if _owners.is_empty() else _owners[-1]
	var sfx := get_node_or_null("/root/Sfx")
	if sfx != null and _owners.is_empty():
		sfx.set("backdrop_mul", _sfx_mul_was)


func _setup3(p: AudioStreamPlayer3D) -> void:
	p.area_mask = 0                       # (no physics query for reverb areas: the room is on the buses)
	p.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED
	p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	p.attenuation_filter_db = Tuning.f("sound.air_filter_db")
	p.attenuation_filter_cutoff_hz = Tuning.f("sound.air_filter_hz")


# ------------------------------------------------------------------------------------------------ playing

## Play event `ev` at `at` (a Vector3, or a Callable giving the point each frame: it follows), for `who` (cooldowns are
## per who), as `identity` (voices). `db` is added to its level. Returns the player (null: nothing played).
func play(ev: String, at: Variant = null, who := "", db := 0.0, identity := "", on: Node = null) -> Node:
	var real := SoundBank.resolve(ev)
	if real == "":
		silent_hits += 1
		_note(ev + " (silent)", who)
		return null
	var d := SoundBank.event(real)
	var key := real + "|" + who
	var cool := float(d.get("cooldown_s", 0.0))
	if cool > 0.0 and _last.has(key) and clock - float(_last[key]) < cool:
		return null
	var n := 0
	for p: Node in _info:
		if busy(p) and String(_info[p].ev) == real:
			n += 1
	if n >= int(d.get("max_instances", 4)) and on == null:
		return null
	var st := _take(real, identity)
	if st == null:
		return null
	var three := String(d.get("space", "3d")) == "3d"
	var p: Node = on
	if p == null:
		p = _free3() if three else _free2()
	if p == null:
		return null
	_last[key] = clock
	var base := float(d.get("db", 0.0)) + rng.randf_range(-1.0, 1.0) * float(d.get("db_jitter", 0.0))
	var pitch := 1.0 + rng.randf_range(-1.0, 1.0) * float(d.get("pitch_jitter", 0.0))
	p.set("stream", st)
	p.set("bus", String(d.get("bus", "SFX")))
	p.set("pitch_scale", pitch)
	var follow := Callable()
	if p is AudioStreamPlayer3D:
		var p3 := p as AudioStreamPlayer3D
		p3.unit_size = float(d.get("ref_m", 2.0))
		p3.max_distance = float(d.get("max_m", 30.0))
		if at is Callable:
			follow = at
			p3.global_position = (at as Callable).call()
		elif at is Vector3:
			p3.global_position = at
	var len_s := st.get_length() / maxf(pitch, 0.01)
	_info[p] = {"ev": real, "base": base, "live": db, "env": 1.0, "rate": 0.0, "follow": follow,
		"end": INF if bool(d.get("loop", false)) else clock + len_s}
	if p is AudioStreamPlayer3D:
		_info[p]["physical"] = (p as AudioStreamPlayer3D).global_position
		_info[p]["owner_label"] = who
	_apply(p)
	p.call("play")
	_note(real, who)
	if p is AudioStreamPlayer3D and (ev in ["world.step","voice.breath_in","voice.release_breath","cast.lock","cast.release","cast.hold","cast.perfect","cast.spark"] or (ev.begins_with("spell.") and ev.ends_with(".cast"))):
		for actor: Wizard in _wiz:
			if not is_instance_valid(actor) or not is_instance_valid(actor.f) or not actor.f.has_meta(&"ord_reprise"):
				continue
			var tag := String(actor.name)
			if who!=tag and not (ev=="world.step" and who in [tag+"L",tag+"R"]):
				continue
			var mirror: Variant = actor.f.get_meta(&"ord_reprise")
			if is_instance_valid(mirror):
				mirror.listen_to(actor.f,ev,p)
			break
	return p


func _take(ev: String, identity: String) -> AudioStream:
	var list := SoundBank.files_of(ev, identity)
	if list.is_empty():
		return null
	var k := ev + "|" + identity
	var i := rng.randi() % list.size()
	if list.size() > 1 and _last_take.get(k, -1) == i:
		i = (i + 1 + rng.randi() % (list.size() - 1)) % list.size()
	_last_take[k] = i
	return SoundBank.stream(list[i])


func _free3() -> AudioStreamPlayer3D:
	for p in _p3:
		if not busy(p):
			return p
	return null


func _free2() -> AudioStreamPlayer:
	for p in _p2:
		if not busy(p):
			return p
	return null


func _apply(p: Node) -> void:
	var inf: Dictionary = _info[p]
	var db := float(inf.base) + float(inf.live) + linear_to_db(maxf(float(inf.env), 0.0001))
	if p is AudioStreamPlayer3D:
		SoundBank.spatial_level(p as AudioStreamPlayer3D, db)
		if inf.has("physical"):
			preload("res://scripts/duel/pairs/acoustic_lens.gd").route(p, inf.physical, db, inf.ev, inf.owner_label)
	else:
		p.set("volume_db", db)


## Whether player `p` is sounding by the sound's own clock (its start plus its length; a loop until halted). The audio
## thread's own `playing` runs on the wall clock and is never asked: what plays next must not hang on it (headless runs
## faster than real time; the log is the same every run).
func busy(p: Node) -> bool:
	return p != null and _info.has(p) and clock < float(_info[p].end)


## Stop `p` now.
func halt(p: Node) -> void:
	if p == null:
		return
	p.call("stop")
	if _info.has(p):
		_info[p].end = clock


## Fade player `p` out over `s` seconds, then stop it.
func fade_out(p: Node, s: float) -> void:
	if p == null or not busy(p):
		return
	_info[p].rate = -1.0 / maxf(s, 0.001)


func _note(ev: String, who: String) -> void:
	events_log.append({"t": snappedf(clock, 0.001), "ev": ev, "who": who})


## The events played so far, in order (tests): names only, `who` "" for all.
func played(who := "") -> PackedStringArray:
	var out := PackedStringArray()
	for e: Dictionary in events_log:
		if who == "" or String(e.who) == who:
			out.append(String(e.ev))
	return out


# ------------------------------------------------------------------------------------------------ the frame

func _process(dt: float) -> void:
	clock += dt
	_spell_frame()
	if not _started:
		_started = true
		_beds()
	for p: Node in _info.keys():
		var inf: Dictionary = _info[p]
		if not busy(p):
			continue
		if float(inf.rate) != 0.0:
			inf.env = float(inf.env) + float(inf.rate) * dt
			if float(inf.rate) > 0.0 and float(inf.env) >= 1.0:
				inf.env = 1.0
				inf.rate = 0.0
			if float(inf.env) <= 0.0:
				inf.rate = 0.0
				inf.env = 1.0
				halt(p)
				continue
		var fw: Callable = inf.follow
		if fw.is_valid():
			var at: Variant = fw.call()
			if at is Vector3:
				(p as Node3D).global_position = at
				inf.physical = at
		_apply(p)
	for w in _wiz.keys():
		if is_instance_valid(w):
			_wizard_frame(_wiz[w], dt)
	_crash_fallback()
	if clock >= _next_owl:
		var every: Array = Tuning.arr("sound.owl_every_s")
		_next_owl = clock + rng.randf_range(float(every[0]), float(every[1]))
		play("amb.owl", null, "court")


func _physics_process(dt: float) -> void:
	_scan_t -= dt
	if _scan_t <= 0.0:
		_scan_t = Tuning.f("sound.scan_every_s")
		_scan()
	for w in _wiz.keys():
		if is_instance_valid(w) and (w as Wizard).f != null:
			_body_step(w, _wiz[w], dt)
	_pieces_step()


# ------------------------------------------------------------------------------------------------ what there is to hear

## New wizards, casters, Casters and props (a look every sound.scan_every_s; connecting is all it does).
func _scan() -> void:
	if court == null or not is_instance_valid(court):
		return
	var ws: Variant = court.get("wizards")
	if ws is Array:
		for w in ws:
			if is_instance_valid(w) and w is Wizard and w.is_inside_tree() and not _wiz.has(w):
				_add_wizard(w)
	for ch in court.get_children():
		# In a duel the caster is a child of the input. Its cast signal
		# marks the actual launch, which may follow the release by seconds.
		if ch is CasterInput and is_instance_valid(ch.caster):
			_watch_caster(ch.caster)
		var id := ch.get_instance_id()
		if _known.has(id):
			continue
		if ch is CasterInput:
			_known[id] = true
			var ci := ch as CasterInput
			ci.stroke_started.connect(_on_started.bind(ci))
			ci.hold_committed.connect(_on_hold_committed.bind(ci))
			ci.stroke_released.connect(_on_released.bind(ci))
			ci.stroke_cancelled.connect(_on_cancelled.bind(ci))
		elif ch.has_signal("cast") and ch.get("wizard") is Wizard:
			_watch_caster(ch)
	for b in Breakable.all:
		if b is Breakable and is_instance_valid(b) and not _known.has(b.get_instance_id()):
			_known[b.get_instance_id()] = true
			(b as Breakable).hit.connect(_on_prop_hit)
			(b as Breakable).broke.connect(_on_prop_broke)


func _watch_caster(source: Node) -> void:
	var id := source.get_instance_id()
	if not _known.has(id):
		_known[id] = true
		# The same caster can launch spells from several successive bodies.
		source.connect("cast", _on_cast.bind(source))
		if source is Caster:
			source.connect("fizzled", _on_fizzled.bind(source))


func _add_wizard(w: Wizard) -> void:
	var mouths: Array[AudioStreamPlayer3D] = []
	var hum: Array[AudioStreamPlayer3D] = []
	for i in 2:
		var p := AudioStreamPlayer3D.new()
		p.name = "Mouth_%s_%d" % [w.name, i]
		_setup3(p)
		add_child(p)
		mouths.append(p)
	for i in 3:
		var p := AudioStreamPlayer3D.new()
		p.name = "Hum_%s_%d" % [w.name, i]
		_setup3(p)
		add_child(p)
		hum.append(p)
	_wiz[w] = {"w": w, "who": String(w.name), "id": String(w.identity), "ci": null, "drawing": false, "t_draw": 0.0,
		"charge": 0.0, "size": 0.0, "speed": 0.0, "intensity": 0.0, "pen": Vector2.ZERO, "box": Rect2(),
		"mouths": mouths, "mi": 0, "mumble": false, "phrase": false, "next_phrase": 0.0, "breath_pending": -1.0,
		"hum": hum, "hum_env": 0.0, "hum_rate": 0.0, "spark_t": 0.0,
		"swing": {}, "walking": false, "yaw": w.face_yaw, "turning": 0, "turn_t": -1.0, "turn_deg": 0.0, "t0": clock, "last_pain": -99.0, "dead": false}
	w.tree_exiting.connect(_remove_wizard.bind(w), CONNECT_ONE_SHOT)
	if w.f != null:
		w.f.hit_taken.connect(_on_hit_taken.bind(w))
		w.f.died.connect(_on_died.bind(w))


func _remove_wizard(w: Wizard) -> void:
	var st: Dictionary = _wiz[w]
	_wiz.erase(w)
	for i in range(_answers.size() - 1, -1, -1):
		if _answers[i].who == st.who:
			_answers.remove_at(i)
	for i in range(_streams.size() - 1, -1, -1):
		var ch := _streams[i]
		if ch.who == st.who:
			if is_same(_info.get(ch.player), ch.info):
				fade_out(ch.player, 0.065)
			_streams.remove_at(i)
	if is_instance_valid(w.f):
		w.f.hit_taken.disconnect(_on_hit_taken.bind(w))
		w.f.died.disconnect(_on_died.bind(w))
	# Mouth and hum players belong to this body. Pooled one-shots can
	# finish in place, but must stop following the old wand and torso.
	for group: Array in [st.mouths, st.hum]:
		for p: AudioStreamPlayer3D in group:
			_info.erase(p)
			p.stop()
			p.queue_free()
	for inf: Dictionary in _info.values():
		var follow: Callable = inf.follow
		if not follow.is_null() and follow.get_bound_arguments().has(w):
			inf.follow = Callable()


func _beds() -> void:
	play("amb.night", null, "court")
	var fountain: Variant = court.get("fountain")
	if fountain is Node3D and is_instance_valid(fountain):
		_loop("amb.fountain", (fountain as Node3D).global_position + Vector3(0.0, 0.9, 0.0))
	# A loop at every torch light on the walls (none in a headless build: they are drawing only).
	var walls: Variant = court.get("perimeter")
	if walls is Array:
		for wall in walls:
			if wall is Node3D:
				for l in (wall as Node3D).find_children("*", "OmniLight3D", true, false):
					_loop("amb.torch", (l as Node3D).global_position)
					torches += 1


## A loop of its own (not from the pool), started at a point of its file the sound's RNG picks (no two torches in step).
func _loop(ev: String, at: Vector3) -> void:
	var p := AudioStreamPlayer3D.new()
	p.name = "Loop_" + ev.replace(".", "_")
	_setup3(p)
	add_child(p)
	var played_p := play(ev, at, "court", 0.0, "", p)
	if played_p != null:
		var st: AudioStream = p.stream
		var len_s := st.get_length() if st != null else 0.0
		if len_s > 0.0:
			p.seek(rng.randf_range(0.0, len_s))


# ------------------------------------------------------------------------------------------------ casting

func _state_of(ci: CasterInput) -> Dictionary:
	if ci.wizard == null or not _wiz.has(ci.wizard):
		if ci.wizard != null and is_instance_valid(ci.wizard):
			_add_wizard(ci.wizard)
		else:
			return {}
	var st: Dictionary = _wiz[ci.wizard]
	st.ci = ci
	return st


func _mouth(w: Wizard) -> Vector3:
	if not is_instance_valid(w) or w.f == null or w.f.head == null or not is_instance_valid(w.f.head):
		return w.global_position if is_instance_valid(w) else Vector3.ZERO
	return w.f.head.global_position


func _tip(w: Wizard) -> Vector3:
	return w.tip() if is_instance_valid(w) else Vector3.ZERO


func _on_started(_h: int, _lock: Vector3, ci: CasterInput) -> void:
	var st := _state_of(ci)
	if st.is_empty() or bool(st.dead):
		return
	var w: Wizard = st.w
	st.drawing = true
	st.t_draw = 0.0
	st.charge = 0.0
	st.size = 0.0
	st.speed = 0.0
	st.intensity = 0.0
	st.pen = ci.pen
	st.box = Rect2(ci.pen, Vector2.ZERO)
	play("cast.lock", _tip.bind(w), st.who)
	_voice(st, "voice.breath_in")
	st.mumble = true
	st.phrase = false
	st.next_phrase = clock + Tuning.f("sound.mumble_start_s")
	# The hum: three loops at the wand's tip, faded in.
	var layers := ["cast.draw.core", "cast.draw.shimmer", "cast.draw.air"]
	for k in 3:
		play(layers[k], _tip.bind(w), st.who, -80.0, "", (st.hum as Array)[k])
	st.hum_env = 0.0
	st.hum_rate = 1.0 / maxf(Tuning.f("sound.hum_fade_in_s"), 0.001)
	st.spark_t = clock


## A stroke that gave nothing (Caster.fizzled) sounds like a cancelled one.
func _on_fizzled(_s: Stroke, _at: Vector3, _why: String, source: Node) -> void:
	var st := _state_of(source.get("input"))
	if not st.is_empty() and not bool(st.dead):
		play("cast.cancel", _tip.bind(st.w), st.who)


## The hold ring closed: from now on the release is a Beam.
func _on_hold_committed(ci: CasterInput) -> void:
	var st := _state_of(ci)
	if not st.is_empty() and not bool(st.dead):
		play("cast.hold", _tip.bind(st.w), st.who)


func _on_released(_s: Stroke, _lock: Vector3, ci: CasterInput) -> void:
	var st := _state_of(ci)
	if st.is_empty() or not bool(st.drawing):
		return
	_end_draw(st, false)
	var w: Wizard = st.w
	# The cast: a Caster (once wired) names the school (_on_cast); until then the neutral placeholder.
	if not _has_caster(ci):
		play("cast.release", _tip.bind(w), st.who)


func _on_cancelled(_s: Stroke, _lock: Vector3, ci: CasterInput) -> void:
	var st := _state_of(ci)
	if st.is_empty() or not bool(st.drawing):
		return
	_end_draw(st, true)
	play("cast.cancel", _tip.bind(st.w), st.who)


func _end_draw(st: Dictionary, cancel: bool) -> void:
	st.drawing = false
	st.mumble = false
	var cur: AudioStreamPlayer3D = (st.mouths as Array)[int(st.mi)]
	if busy(cur):
		fade_out(cur, Tuning.f("sound.cancel_cut_s") if cancel else Tuning.f("sound.release_fade_s"))
	st.phrase = false
	if not cancel:
		st.breath_pending = clock + Tuning.f("voice.release_delay_s") + Tuning.f("sound.release_fade_s")
	else:
		st.breath_pending = -1.0
	st.hum_rate = -1.0 / maxf(Tuning.f("sound.hum_cancel_fade_s") if cancel else Tuning.f("sound.hum_release_fade_s"), 0.001)


func _has_caster(ci: CasterInput) -> bool:
	if is_instance_valid(ci.caster) and _known.has(ci.caster.get_instance_id()):
		return true
	for ch in court.get_children():
		if ch.has_signal("cast") and ch.get("wizard") == ci.wizard:
			return true
	return false


## A Caster's cast (duck-typed: build step 3's CastEvent with its SpellSpec).
func _on_cast(ev: Object, source: Node) -> void:
	var w := source.get("wizard") as Wizard
	if not is_instance_valid(w) or not w.is_inside_tree():
		return
	if not _wiz.has(w):
		_add_wizard(w) # A first cast can arrive before the next scan.
	var st: Dictionary = _wiz[w]
	var spec: Variant = ev.get("spec") if ev != null else null
	if spec is SpellSpec:
		var sp := spec as SpellSpec
		if sp.subject=="chaos" and sp.payload=="sound" and sp.has_meta(&"ord_tone_roll") and not sp.backfire and sp.quality!=RecognitionResult.Quality.CRUMBLE:
			return  # Last Crash schedules the first launch sound at the late reveal.
		if sp.backfire or sp.quality == RecognitionResult.Quality.CRUMBLE:
			play("cast.misfire", _tip.bind(w), st.who)
		else:
			spell_release(sp.subject, sp.payload, sp.form, _tip(w), st.who, source, ev as CastEvent)
		if sp.perfect:
			play("cast.perfect", _tip.bind(w), st.who)
	else:
		play("cast.release", _tip.bind(w), st.who)


## A release belongs to a paid cast. The form is the wand movement,
## the subject is the foreground sound and the payload answers a beat later.
## No timers are left behind when the room closes.
var _answers: Array[Dictionary] = []
var _streams: Array[Dictionary] = []


func spell_release(subject: String, payload: String, form: String, at: Vector3, who: String, source: Node = null, ev: CastEvent = null) -> void:
	var lead := "spell.%s.cast" % subject
	if SoundBank.resolve(lead) == "":
		play("cast.release", at, who)
		return
	var pair := payload != "" and SoundBank.resolve("spell.%s.cast" % payload) != ""
	# A held Ray has a separate budget from the brief attack.
	if form == "beam" and is_instance_valid(source):
		_start_ray(subject, who, source, ev, at)
	if play(lead, at, who, -1.5 if pair else 0.0) == null:
		return
	var visuals := court.get_node_or_null("VfxDirector/SoundCues") as SoundCues
	if visuals != null:
		visuals.own_release(at)
	var gesture := "form." + form
	if SoundBank.resolve(gesture) != "":
		play(gesture, at, who)
	if pair:
		_answers.append({"due": clock + 0.072, "ev": "spell.%s.cast" % payload,
			"at": at, "who": who, "db": -4.0 if payload == subject else -2.5})


## Campaign fields have their own lifetime, even when the caster has
## already released the button. Hand off the loop, never repeat the attack.
func attach_beam(spec: SpellSpec, beam: BeamFx, who: String) -> void:
	for ch in _streams:
		if ch.who != who or not is_same(_info.get(ch.player), ch.info) or not busy(ch.player):
			continue
		if is_instance_valid(ch.source) and ch.source == beam:
			return
		if ch.ev != null and ch.ev.spec == spec:
			ch.source = beam
			ch.info.follow = _beam_tip.bind(weakref(beam))
			return
	_start_ray(spec.subject, who, beam, null, beam.tip())


## The fade can outlive the field. Binding a freed BeamFx directly would
## fail argument validation before we could return null and hold position.
func _beam_tip(source: WeakRef) -> Variant:
	var beam := source.get_ref() as BeamFx
	return beam.tip() if is_instance_valid(beam) and not beam.is_queued_for_deletion() else null


func _start_ray(subject: String, who: String, source: Node, ev: CastEvent, at: Vector3) -> void:
	var channel := {"source": source, "ev": ev, "who": who}
	if not _stream_live(channel):
		return
	var anchor: Variant = at
	if source is Caster and is_instance_valid(source.wizard):
		anchor = _tip.bind(source.wizard)
	elif source is BeamFx:
		anchor = _beam_tip.bind(weakref(source))
	var loop := play("spell.%s.ray" % subject, anchor, who)
	if loop != null:
		channel.player = loop
		channel.info = _info[loop]
		_info[loop].env = 0.001
		_info[loop].rate = 1.0 / 0.065
		_apply(loop)
		_streams.append(channel)


func _stream_live(channel: Dictionary) -> bool:
	if not is_instance_valid(channel.source):
		return false
	var source: Node = channel.source
	if not source.is_inside_tree() or source.is_queued_for_deletion():
		return false
	if source is Caster:
		var caster := source as Caster
		var w := caster.wizard
		return is_instance_valid(w) and is_instance_valid(w.f) and w.f.alive and caster.beam_held() \
			and caster.beam_state().get("ev") == channel.ev
	if source is BeamFx:
		var beam := source as BeamFx
		return beam.stop_f < 0 or beam.f < beam.stop_f
	return false


func _spell_frame() -> void:
	for i in range(_answers.size() - 1, -1, -1):
		var a := _answers[i]
		if clock >= float(a.due):
			_answers.remove_at(i)
			if clock - float(a.due) < 0.15:
				play(a.ev, a.at, a.who, a.db)
	for i in range(_streams.size() - 1, -1, -1):
		var ch := _streams[i]
		var p: Node = ch.player
		if not busy(p) or not is_same(_info.get(p), ch.info):
			_streams.remove_at(i)
		elif not _stream_live(ch):
			fade_out(p, 0.085)
			_streams.remove_at(i)


## The hit queue also reports deflections and rejected blows. They keep
## their own Ward or armour responses. A throw that misses has no body cue.
func _spell_hit(h: HitEvent, f: Fighter, part: VoxelPart, res: Dictionary, _trial := 0) -> void:
	if res.is_empty() or not is_instance_valid(f) or not is_instance_valid(part):
		return
	for flag in ["blocked", "deflected", "cocoon", "stone", "clot"]:
		if res.get(flag, false):
			return
	var id := String(h.get_meta(&"pair", ""))
	var school := id.get_slice("+", 1) if id.contains("+") else h.school
	_contact(school, f, part.global_position, h.caster_id)


## Some pairs affect movement or equipment without doing damage. Their
## actual body response and the corresponding blow share one cooldown.
func pair_contact(f: Fighter, school: String, caster_id: int) -> void:
	if is_instance_valid(f) and is_instance_valid(f.torso):
		_contact(school, f, f.torso.global_position, caster_id)


func _contact(school: String, f: Fighter, at: Vector3, caster_id: int) -> void:
	var key := "spell.%s.impact" % school
	if SoundBank.resolve(key) != "":
		# Spawned creatures share a fighter slot. Retire their short cooldowns
		# in batches, so a long survival match cannot grow the table forever.
		if _last.size() >= 256:
			for k: String in _last.keys():
				if k.contains("|impact:") and clock - float(_last[k]) > 1.0:
					_last.erase(k)
		var target := f.get_instance_id() if f is Creature else f.slot
		play(key, at, "impact:%d:%d" % [caster_id, target])


## A voice sound from his one mouth: what it was saying fades out fast (sound.voice_swap_fade_s), the new one plays on the
## other of his two mouth players.
func _voice(st: Dictionary, ev: String, db := 0.0) -> Node:
	var w: Wizard = st.w
	var mouths: Array = st.mouths
	var cur: AudioStreamPlayer3D = mouths[int(st.mi)]
	var nxt: AudioStreamPlayer3D = mouths[1 - int(st.mi)]
	if busy(nxt):
		halt(nxt)
	var p := play(ev, _mouth.bind(w), st.who, db, String(st.id), nxt)
	if p != null:
		if busy(cur):
			fade_out(cur, Tuning.f("sound.voice_swap_fade_s"))
		st.mi = 1 - int(st.mi)
	return p


func _wizard_frame(st: Dictionary, dt: float) -> void:
	var w: Wizard = st.w
	var ci: CasterInput = st.ci
	if bool(st.drawing) and ci != null and is_instance_valid(ci) and ci.stroke != null:
		st.t_draw = float(st.t_draw) + dt
		var sh := maxf(ci.stroke.screen_size.y, 1.0)
		var box: Rect2 = st.box
		box = box.expand(ci.pen)
		st.box = box
		var spd := (ci.pen - (st.pen as Vector2)).length() / sh / maxf(dt, 0.0001)
		st.pen = ci.pen
		st.speed = lerpf(float(st.speed), spd, minf(1.0, Tuning.f("sound.pen_speed_rate") * dt))
		st.charge = clampf(float(st.t_draw) / Tuning.f("casting.full_charge_s"), 0.0, 1.0)
		st.size = box.size.length() / sh
		st.intensity = clampf(Tuning.f("sound.intensity_charge_w") * float(st.charge) + Tuning.f("sound.intensity_size_w") * clampf(float(st.size) / Tuning.f("casting.size_medium_max"), 0.0, 1.0), 0.0, 1.0)
		# Sparks at the pen while it moves.
		if float(st.speed) > Tuning.f("casting.pause_speed_px_frac") and clock >= float(st.spark_t):
			play("cast.spark", _tip.bind(w), st.who)
			var iv := Tuning.f("sound.spark_tick_interval_s")
			st.spark_t = clock + iv * rng.randf_range(0.5, 1.5)
	_hum_frame(st, dt)
	_mumble_frame(st)


func _hum_frame(st: Dictionary, dt: float) -> void:
	var hum: Array = st.hum
	if float(st.hum_rate) != 0.0:
		st.hum_env = clampf(float(st.hum_env) + float(st.hum_rate) * dt, 0.0, 1.0)
		if float(st.hum_env) >= 1.0 and float(st.hum_rate) > 0.0:
			st.hum_rate = 0.0
		elif float(st.hum_env) <= 0.0 and float(st.hum_rate) < 0.0:
			st.hum_rate = 0.0
			for p: AudioStreamPlayer3D in hum:
				halt(p)
			return
	if not busy(hum[0]):
		return
	var c := float(st.charge)
	var pitch := lerpf(Tuning.f("sound.draw_pitch_min"), Tuning.f("sound.draw_pitch_max"), c)
	var air_k := clampf(float(st.speed) / Tuning.f("sound.draw_air_speed_full"), 0.0, 1.0)
	var lv := [lerpf(Tuning.f("sound.draw_core_db_min"), Tuning.f("sound.draw_core_db_max"), c),
		lerpf(Tuning.f("sound.draw_shimmer_db_min"), Tuning.f("sound.draw_shimmer_db_max"), c),
		lerpf(Tuning.f("sound.draw_air_db_min"), Tuning.f("sound.draw_air_db_max"), air_k)]
	var env_db := linear_to_db(maxf(float(st.hum_env), 0.0001))
	for k in 3:
		var p: AudioStreamPlayer3D = hum[k]
		if _info.has(p):
			_info[p].live = float(lv[k]) + env_db
			_apply(p)
		p.pitch_scale = pitch


func _mumble_frame(st: Dictionary) -> void:
	var mouths: Array = st.mouths
	var cur: AudioStreamPlayer3D = mouths[int(st.mi)]
	if float(st.breath_pending) >= 0.0 and clock >= float(st.breath_pending):
		st.breath_pending = -1.0
		_voice(st, "voice.release_breath")
	if not bool(st.mumble) or bool(st.dead):
		return
	var lo := Tuning.f("sound.mumble_db_min")
	var hi := Tuning.f("sound.mumble_db_max")
	var want := lerpf(lo, hi, float(st.intensity))
	if bool(st.phrase) and busy(cur):
		# The phrase being murmured follows the intensity.
		var inf: Dictionary = _info[cur]
		inf.live = lerpf(float(inf.live), want, minf(1.0, Tuning.f("sound.mumble_follow_rate") * get_process_delta_time()))
		return
	if bool(st.phrase) and not busy(cur):
		# A phrase ended: a short pause (shorter as he presses on), sometimes a breath, then the next.
		st.phrase = false
		var gap := lerpf(Tuning.f("voice.mumble_gap_max_s"), Tuning.f("voice.mumble_gap_min_s"), float(st.intensity)) * rng.randf_range(0.8, 1.2)
		st.next_phrase = clock + gap
		if rng.randf() < Tuning.f("voice.mumble_breath_chance"):
			var b := _voice(st, "voice.breath_in")
			if b != null:
				st.next_phrase = clock + gap + (b as AudioStreamPlayer3D).stream.get_length() * 0.8
		return
	if busy(cur) and not String(_info[cur].ev).begins_with("voice.mumble"):
		return   # (a breath, a pain: the murmur waits for it)
	if clock >= float(st.next_phrase):
		var ev := "voice.mumble_charged" if float(st.intensity) >= Tuning.f("voice.mumble_charged_from") else "voice.mumble"
		if _voice(st, ev, want + Tuning.f("voice.mumble_trim_db")) != null:
			st.phrase = true


# ------------------------------------------------------------------------------------------------ the body

## Footsteps (a foot's swing ends: it is down), the robe as he starts and stops walking and on fast turns. Read only.
func _body_step(w: Wizard, st: Dictionary, dt: float) -> void:
	var f := w.f
	var settled := clock - float(st.t0) > Tuning.f("sound.step_settle_s")
	var sw: Dictionary = st.swing
	for side in ["L", "R"]:
		var ft: Variant = f.feet.get(side)
		if not (ft is Dictionary):
			continue
		var now_sw := bool((ft as Dictionary).get("swing", false))
		if bool(sw.get(side, false)) and not now_sw and settled and not bool(st.dead):
			var at: Variant = (ft as Dictionary).get("anchor")
			play("world.step", at if at is Vector3 else w.global_position, st.who + side, Tuning.f("sound.step_draw_db") if bool(st.drawing) else 0.0)
		sw[side] = now_sw
	if bool(st.dead):
		return
	var walking := w.move_world.length() > Tuning.f("sound.walk_on")
	if walking != bool(st.walking) and settled:
		play("world.robe_move", _torso.bind(w), st.who, 0.0 if walking else -4.0)
	st.walking = walking
	var rate := absf(rad_to_deg(angle_difference(float(st.yaw), w.face_yaw))) / maxf(dt, 0.0001)
	st.yaw = w.face_yaw
	# A turn (his facing moving faster than sound.robe_turn_deg_s) swings the robe once, judged by how far he turns in its
	# first sound.robe_judge_s: past sound.robe_turn_min_deg a swing, past sound.robe_sudden_deg a whip; a small re-facing,
	# nothing. Again only once the turn has slowed below half that speed.
	var turned := rate * dt
	if int(st.turning) == 0 and float(st.turn_t) < 0.0 and rate > Tuning.f("sound.robe_turn_deg_s") and settled:
		st.turn_t = 0.0
		st.turn_deg = 0.0
	if float(st.turn_t) >= 0.0:
		st.turn_deg = float(st.turn_deg) + turned
		st.turn_t = float(st.turn_t) + dt
		if float(st.turn_t) >= Tuning.f("sound.robe_judge_s"):
			if float(st.turn_deg) >= Tuning.f("sound.robe_turn_min_deg"):
				play("world.robe_sudden" if float(st.turn_deg) >= Tuning.f("sound.robe_sudden_deg") else "world.robe_turn", _torso.bind(w), st.who)
			st.turn_t = -1.0
			st.turning = 1
	elif int(st.turning) == 1 and rate < Tuning.f("sound.robe_turn_deg_s") * 0.5:
		st.turning = 0


func _torso(w: Wizard) -> Vector3:
	if is_instance_valid(w) and w.f != null and w.f.torso != null and is_instance_valid(w.f.torso):
		return w.f.torso.global_position
	return w.global_position if is_instance_valid(w) else Vector3.ZERO


func _on_hit_taken(_f: Fighter, res: Dictionary, w: Wizard) -> void:
	if not _wiz.has(w):
		return
	var st: Dictionary = _wiz[w]
	var dmg := float(res.get("dmg", 0.0))
	var sev: Array = res.get("severed", [])
	var at := _torso(w)
	if not sev.is_empty():
		play("body.sever", at, st.who)
	elif dmg >= Tuning.f("sound.pain_min_dmg"):
		play("body.flesh_hit", at, st.who, 0.0 if dmg >= Tuning.f("sound.pain_heavy_dmg") else -4.0)
	if int(res.get("bone_bits", 0)) > 0:
		play("body.bone_crack", at, st.who)
	if bool(st.dead) or not w.f.alive:
		return
	var ev := ""
	if not sev.is_empty():
		ev = "voice.limb_lost"
	elif dmg >= Tuning.f("sound.pain_heavy_dmg"):
		ev = "voice.pain_heavy"
	elif dmg >= Tuning.f("sound.pain_min_dmg"):
		ev = "voice.pain_light"
	if ev != "" and clock - float(st.last_pain) >= Tuning.f("voice.pain_min_interval_s"):
		st.last_pain = clock
		# The murmur breaks off; it picks up again after the pain if he is still drawing.
		st.phrase = false
		st.next_phrase = clock + Tuning.f("voice.pain_min_interval_s")
		_voice(st, ev, Tuning.f("voice.effort_trim_db"))
		if dmg >= Tuning.f("sound.pain_heavy_dmg"):
			play("world.robe_sudden", at, st.who)


func _on_died(_f: Fighter, _cause: String, w: Wizard) -> void:
	if not _wiz.has(w):
		return
	var st: Dictionary = _wiz[w]
	if bool(st.drawing):
		_end_draw(st, true)
	st.mumble = false
	st.breath_pending = -1.0
	_voice(st, "voice.death")
	st.dead = true


## The hooks for what has no signal yet (spells of build step 5 call these): burnt, frozen, a Beam held.
func burnt(w: Wizard) -> void:
	if _wiz.has(w) and not bool(_wiz[w].dead):
		_voice(_wiz[w], "voice.burn", Tuning.f("voice.effort_trim_db"))


func frozen(w: Wizard) -> void:
	if _wiz.has(w) and not bool(_wiz[w].dead):
		_voice(_wiz[w], "voice.cold", Tuning.f("voice.effort_trim_db"))


# ------------------------------------------------------------------------------------------------ breaking

func _on_prop_hit(prop: Breakable, at: Vector3, J: float, _dir: Vector3) -> void:
	var lv := clampf(linear_to_db(maxf(J, 0.001) / Tuning.f("cover.strong_hit_J")), -12.0, 0.0)
	var ev := "world.wood_hit" if prop.kind == "wood" else "world.column_crack"
	play(ev, at, "prop%d" % prop.pid, lv)


func _on_prop_broke(prop: Breakable) -> void:
	# A retiring spell can free its own child panels after those panels
	# have already left the tree. There is no world position or crash.
	if not is_inside_tree() or not prop.is_inside_tree():
		return
	if not prop.masonry and prop.kind in ["wood", "straw", "clay", "glass", "ice"]:
		return   # (a table has no column's groan and no column's crash: its own are Smash's)
	var at := prop.global_position
	play("world.column_groan", at + Vector3(0.0, 1.5, 0.0), "prop%d" % prop.pid)
	_falling.append({"at": at, "t": clock, "crashed": false, "pid": prop.pid})


## Every falling piece is watched (its velocity read): one that was falling and has stopped has landed. The first heavy
## landing near a prop that broke is its crash; the others, rubble.
func _pieces_step() -> void:
	if Breakable.pieces.is_empty():
		if not _pieces.is_empty():
			_pieces.clear()
		return
	var seen := {}
	for pc in Breakable.pieces:
		if not is_instance_valid(pc) or not (pc is RigidBody3D):
			continue
		var rb := pc as RigidBody3D
		var id := rb.get_instance_id()
		seen[id] = true
		if rb.freeze:
			continue
		var vy := rb.linear_velocity.y
		var prev := float(_pieces.get(id, 0.0))
		_pieces[id] = vy
		if prev < -Tuning.f("sound.piece_land_vy") and vy > prev * 0.35:
			var at := rb.global_position
			var crash := -1
			if -prev >= Tuning.f("sound.crash_vy"):
				for k in _falling.size():
					var fl: Dictionary = _falling[k]
					if not bool(fl.crashed) and Vector2(at.x - (fl.at as Vector3).x, at.z - (fl.at as Vector3).z).length() < Tuning.f("sound.crash_radius_m"):
						crash = k
						break
			if crash >= 0:
				_falling[crash].crashed = true
				play("world.column_crash", at, "prop%d" % int(_falling[crash].pid))
			else:
				play("world.wood_hit" if rb.has_meta(&"smash_wood") else "world.rubble", at, "pieces", clampf(linear_to_db(-prev / Tuning.f("sound.crash_vy")), -12.0, 0.0))
	for id in _pieces.keys():
		if not seen.has(id):
			_pieces.erase(id)


func _crash_fallback() -> void:
	for fl: Dictionary in _falling:
		if not bool(fl.crashed) and clock - float(fl.t) >= Tuning.f("sound.crash_fallback_s"):
			fl.crashed = true
			play("world.column_crash", fl.at, "prop%d" % int(fl.pid))
	if _falling.size() > 8:
		_falling = _falling.filter(func(x): return not bool(x.crashed))
