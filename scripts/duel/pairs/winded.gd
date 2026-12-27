extends "res://scripts/duel/pairs/psychic_gaze.gd"
## Psychic → Air. The eye reaches the brow first. A pressure wave then
## travels over the upper body. Sprint and takeoff alone need breath.
const Art := preload("res://scripts/duel/pairs/winded_art.gd")
const KEY := &"winded_gasp"
var lungs := []
var mist := []
var braces := []
var _press := {}


func core() -> Color:
	return Art.WHITE


func flight(t: float, speed: float) -> Array:
	var out := super(t, speed)
	Art.flight(out, t, speed)
	return out


func busy() -> bool:
	return super() or not lungs.is_empty() or not mist.is_empty()


func _gasp(f: Fighter, at: Vector3, inhale: bool) -> void:
	if f is Creature:
		cue("snow_wind", at)
		return
	# Reuse an existing one-shot from this wizard's own voice set.
	# No new loop, playback channel, volume or persistent sound state.
	var w := ClothLayer.wizard_of(f) as Wizard
	if is_instance_valid(w) and is_instance_valid(SoundDirector.current):
		var effort := clampf(1.0 - f.lungs(), 0.0, 1.0)
		SoundDirector.current.play("voice.breath_in" if inhale else "voice.release_breath", at, String(w.name),
			1.0 + 1.2 * effort if inhale else -2.0, w.identity)


func _wind(f: Fighter, at: Vector3) -> void:
	if f.has_meta(KEY) or Knockback.guarded(f) or (not f is Creature and f.state != "stand"):
		return
	var reserve := 1.0 if f is Creature else clampf(f.lungs(), 0.0, 1.0)
	var span := Tuning.f("combo.winded.s") * clampf(sqrt(spec.power), 0.68, 1.0) * float(home.room.dazes(f))
	var seconds := minf(span * lerpf(1.04, 1.0, reserve), float(cfg.cap_s))
	if seconds <= 0.0 or not RuneTrap.claim_control(f, seconds):
		note("immune", f)
		return
	var pace := float(cfg.pace_mps)
	if f is Creature and f.brain != null:
		pace = maxf(0.1, float(f.brain.speed))
	var token := {"cast": cast_id, "pace": pace}
	f.set_meta(KEY, token)
	lungs.append({"f": f, "token": token, "born": age, "end": age + seconds, "reserve": reserve})
	_gasp(f, at, true)
	note("winded", f)


func _free(q: Dictionary, recovered := false) -> void:
	if is_instance_valid(q.f) and q.f.has_meta(KEY) and is_same(q.token, q.f.get_meta(KEY)):
		q.f.remove_meta(KEY)
		if recovered and q.f.alive:
			_gasp(q.f, q.f.torso.global_position, false)
			note("breath", q.f)
	lungs.erase(q)


func _braced(f: Fighter, at: Vector3) -> bool:
	for b: Dictionary in braces:
		if age <= float(b.end) and (at.distance_to(b.at) <= float(b.r) or brushes(f, b.at, float(b.r)) != null) and sees(at, b.at):
			return true
	return false


func _pressure(f: Fighter, brow: VoxelPart, at: Vector3, first: bool, state: Dictionary) -> void:
	var dir := Sight.point(source).direction_to(at).slide(UP).normalized()
	if dir.is_zero_approx():
		dir = flat_aim()
	# A nearby Earth contact prevents extra pressure. The paid shared
	# lens has already landed, so it cannot undo the loss of breath.
	if _braced(f, at):
		note("braced", f)
		splash(at, -dir, 7, 1.42, 0.066, [Art.TEAL, Art.WHITE], 0.72)
		return
	if not first:
		var h := blow(f, f.torso, f.torso.global_position, dir, budget * float(cfg.press_k), "air")
		if h == null:
			return
		h.set_meta(&"bone_safe", true)
		h.set_meta(&"school_trial", true)
		h.set_meta(&"mind_cast", cast_id)
		eats(h, float(cfg.pit_m))
	var k := Tuning.f("combo.payload_share") * clampf(sqrt(spec.power), 0.62, 1.12) * float(home.room.yields(f))
	var dv := minf(float(cfg.max_dv_mps) - float(state.given), float(cfg.breath_mps if first else cfg.press_mps) * k)
	if dv <= 0.01:
		return
	state.given += dv
	# One impulse per attached upper part. The head and shoulders lead,
	# the ribs follow, the feet keep their contact. Never change gravity.
	for p: VoxelPart in f.parts:
		if not is_instance_valid(p) or p.freeze or p.missing or p.severed:
			continue
		if not f is Creature and p != brow and p != f.torso and not p.part_name.begins_with("upperArm"):
			continue
		var gain := 1.0 if p == brow else (0.78 if p == f.torso else 0.63)
		if f is Creature and p != brow and p != f.torso:
			gain = 0.34
		var v := minf(dv * gain, float(cfg.top_mps))
		p.apply_central_impulse((dir + UP * 0.095).normalized() * v * p.mass)
	var chest := f.torso.global_position
	mist.append({"f": f, "born": age, "at": at, "centre": chest, "dir": dir, "big": first})
	splash(at, -dir, 10 if first else 4, 2.53, 0.063, [Art.WHITE, Art.TEAL], 0.89)
	note("chest", int(told.get("chest", 0)) + 1)
	if first:
		cue("snow_wind", chest)


func gazed(f: Fighter, brow: VoxelPart, at: Vector3, first: bool) -> void:
	var id := f.get_instance_id()
	if first:
		_press[id] = {"next": age + float(cfg.press_s), "count": 0, "given": 0.0}
		_wind(f, at)
	elif _press.has(id):
		var q: Dictionary = _press[id]
		if age < float(q.next) or int(q.count) >= int(cfg.press_n):
			return
		q.next = age + float(cfg.press_s)
		q.count += 1
	else:
		return
	_pressure(f, brow, at, first, _press[id])


func work(dt: float) -> void:
	super(dt)
	mist = mist.filter(func(p): return age - float(p.born) < float(cfg.mist_s))
	braces = braces.filter(func(b): return age < float(b.end))
	for q: Dictionary in lungs.duplicate():
		if retired or not is_instance_valid(q.f) or not home.can_hit(q.f):
			_free(q)
		elif age >= float(q.end):
			_free(q, true)


func felt(school: String, at: Vector3, r: float, energy: float, from: Vector3) -> void:
	super(school, at, r, energy, from)
	if not retired and school == "earth":
		if braces.size() >= 8:
			braces.pop_front()
		braces.append({"at": at, "r": minf(r + 0.16, float(cfg.brace_m)), "end": age + float(cfg.brace_s)})


func retire() -> void:
	super()
	for q: Dictionary in lungs.duplicate():
		_free(q)
	mist.clear()
	braces.clear()


func _exit_tree() -> void:
	for q: Dictionary in lungs.duplicate():
		_free(q)
	super()


func paint(out: Array) -> void:
	super(out)
	Art.paint(self, out)


func glows() -> Array:
	var out := []
	for q: Dictionary in lungs:
		if is_instance_valid(q.f) and out.size() < 3:
			out.append({"at": q.f.torso.global_position, "c": Art.TEAL, "r": 1.58, "e": 1.26})
	return out
