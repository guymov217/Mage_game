class_name RuneTrap
extends Node3D
## A rune in play (docs/DESIGN.md "הרונות: כל רונה אחרת"; data/runes.json; docs/tech/knockback.md 2.10): the Snare form, a
## trap carved into the floor at the crosshair. One node per rune:
##   wait     up to spell.duration_s.rune; visible at every range (its RuneFx, or the placeholder glyph below; bible 10.1).
##            A FOE's foot within the trigger radius and within rune.step_h_m of the floor trips it (DESIGN rule 2: the
##            caster and his side never trip it; a foot over it in a jump does not). Every physics step, fighters by slot.
##   warn     rune.warning_s: the glyph lights from its centre outward (RuneFx.trip; the 0.1 s warning beat, rule 4).
##   burst    every body with a foot in the circle at that moment (rule 3: the caster's side too, at rune.ally_k damage)
##            takes the rune: its blows on the legs through the real hit path (HitQueue -> SpellHits.apply ->
##            Fighter.apply_hit, can_sever false: voxels off the feet and shins, never a part off), what it leaves
##            (statuses: control or mark, rune.ward_status_k as long under a Ward aimed down), and its own push through
##            Knockback.rune_push: the dir spec (vec, lift, at, when) and the rune's own k, P = gain_hit x rune.burst_J[size]
##            x power x k (x perfect_push, x air_k in the air, x rune_ward_k). when = burst: now (push_s > 0 spreads it:
##            straight up as a column that bears his weight and lifts him the rise the model gives); release: held first
##            (ice: the boots frozen to the floor; telekinesis: hung by the ankle, still), pushed when the hold ends.
##   after    the statuses run out; then the node frees itself (keep = true: tests read it first).
## The RuneFx burst plays on the frame the push lands: with a SpellFx the trap trips it and bursts on its on_impact.
## Deterministic: no RNG; fighters by slot, parts in f.parts order. The 7 MVP runes have their mechanics here (fire,
## water, earth, air, ice, telekinesis, blades); the other 21 take their blows, statuses and their push from the dir spec,
## and their own mechanics (portals, glass boots, mirrored control...) are not built yet.

signal tripped(trap: RuneTrap, f: Fighter)
signal burst(trap: RuneTrap, info: Dictionary)          ## {bodies: [{f, P, dv, tier, statuses, ward}]}
signal released(trap: RuneTrap, f: Fighter, info: Dictionary)   ## a hold ended: {why: "time" | "torn" | "struck", plan}

const DATA := "res://data/runes.json"
const MVP := ["fire", "water", "earth", "air", "ice", "telekinesis", "blades"]

static var _data: Dictionary = {}
static var waiting: Array = []    ## every rune still waiting, oldest first (rune.max_waiting per caster)
static var _status := {}          ## fighter instance id -> {status id: until (Knockback clock)}
static var _cc_until := {}        ## fighter instance id -> until when a new control does not take (defense.cc_immunity_s)
static var _clock_own := 0.0

var school := "fire"
var size := 1
var power := 1.0                  ## the grammar's power (charge, standing...): push and damage, never a duration
var perfect := false
var caster: Fighter = null
var aim := Vector3.FORWARD        ## the caster's carve aim in the floor plane (telekinesis throws along it)
var R := 1.0                      ## trigger radius (m)
var row: Dictionary = {}
var spec: Dictionary = {}         ## the dir spec (runes.json dirs)
var state := "wait"               ## wait | warn | hold | after | expired
var age := 0.0
var warn_t := 0.0
var victim: Fighter = null
var fx: Object = null             ## the SpellFx playing its RuneFx (optional)
var foes_fn: Callable             ## -> Array of Fighters that may trip it (default: Combat's fighters not on the caster's side)
var keep := false
var record: Dictionary = {}          ## what happened (tests, film): {trip_t, burst_t, bodies, releases}
var _holds: Array = []            ## {f, kind, t, s, plan, why}
var _drives: Array = []           ## {f, t, T, h, plan}
var _spreads: Array = []          ## {f, t, T, plan}
var _twists: Array = []           ## {f, t, T, w}
var _airborne: Array = []         ## {f, seen_air, t}
var _placeholder: Node3D = null
var _fx_burst := false


# ------------------------------------------------------------------------------------------------ data

static func data() -> Dictionary:
	if _data.is_empty():
		_data = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	return _data


static func row_of(sc: String) -> Dictionary:
	return (data().runes as Dictionary).get(sc, {})


static func dir_of(sc: String) -> Dictionary:
	return (data().dirs as Dictionary).get(String((row_of(sc).knock as Dictionary).dir), {})


## The trigger radius of `sc`'s rune at `size_` (DESIGN rule 6): spell.radius_m.rune x spell.size_radius x radius_scale.
static func radius_of(sc: String, size_: int) -> float:
	return Tuning.f("spell.radius_m.rune") * float(Tuning.arr("spell.size_radius")[clampi(size_, 0, 2)]) * float(row_of(sc).get("radius_scale", 1.0))


## The push of `sc`'s rune (N s) before air and Ward: gain_hit x burst_J[size] x power x k (x perfect_push outside ranked).
static func push_of(sc: String, size_: int, power_: float, perfect_ := false) -> float:
	var k := float((row_of(sc).knock as Dictionary).k)
	if perfect_ and not Knockback.ranked:
		k *= Tuning.f("knockback.perfect_push")
	return KnockbackModel.hit_P(float(Tuning.arr("rune.burst_J")[clampi(size_, 0, 2)]) * power_, k)


static func clock() -> float:
	if Knockback.current != null and is_instance_valid(Knockback.current):
		return Knockback.current.clock
	return _clock_own


## What a rune left on `f` now: {status id: seconds left}.
static func statuses(f: Fighter) -> Dictionary:
	var out := {}
	if f == null:
		return out
	var now := clock()
	for id in (_status.get(f.get_instance_id(), {}) as Dictionary):
		var u := float(_status[f.get_instance_id()][id])
		if u > now:
			out[id] = snappedf(u - now, 0.001)
	return out


static func has_status(f: Fighter, id: String) -> bool:
	return statuses(f).has(id)


## What the runes' controls on `f` take from him now (data/runes.json vocab.takes: step, dodge, turn, draw...).
static func takes(f: Fighter) -> Array:
	var out := []
	var st: Dictionary = data().statuses
	for id in statuses(f):
		for c in ((st.get(id, {}) as Dictionary).get("takes", []) as Array):
			if not out.has(c):
				out.append(c)
	out.sort()
	return out


# ------------------------------------------------------------------------------------------------ carving

## Carves `sc`'s rune at `at` (the floor point under the crosshair) for `caster_`, aimed along `aim_`. A caster has at most
## rune.max_waiting runes waiting: a further one puts out his oldest (DESIGN rule 12).
static func carve(holder: Node, sc: String, at: Vector3, size_ := 1, power_ := 1.0, caster_: Fighter = null, aim_ := Vector3.FORWARD, perfect_ := false) -> RuneTrap:
	var r := RuneTrap.new()
	r.name = "Rune_%s" % sc
	r.school = sc
	r.size = clampi(size_, 0, 2)
	r.power = power_
	r.perfect = perfect_
	r.caster = caster_
	var flat := Vector3(aim_.x, 0.0, aim_.z)
	r.aim = flat.normalized() if flat.length() > 0.001 else Vector3.FORWARD
	r.row = row_of(sc)
	r.spec = dir_of(sc)
	r.R = radius_of(sc, r.size)
	holder.add_child(r)
	r.global_position = at
	if caster_ != null:
		var mine := waiting.filter(func(o): return is_instance_valid(o) and (o as RuneTrap).caster == caster_ and (o as RuneTrap).state == "wait")
		while mine.size() >= Tuning.i("rune.max_waiting"):
			(mine.pop_front() as RuneTrap).put_out()
	waiting.append(r)
	return r


## Plays this rune through `spell_fx` (a SpellFx of form "rune": its RuneFx, bible 4.5): the effect stops waiting on its own
## clock (rune_auto false), it trips when the trap trips (the 0.1 s warning beat), and its burst frame lands the trap's
## burst (on_impact), so the picture and the push are the same frame. The holds' looks follow the mechanic: ice's frost
## crown shatters on the frame the root frees him, telekinesis's lens rises as high as the hand lifts him and lets go
## when it throws (RuneFx P.mech, set at the burst from the hold the victim actually got).
func attach_fx(spell_fx: Object) -> void:
	fx = spell_fx
	if fx == null:
		return
	fx.set_meta("rune_auto", false)
	fx.set("on_impact", on_fx_burst)
	if _placeholder != null:
		_placeholder.queue_free()
		_placeholder = null


## The burst's look takes the hold the victim got (ice: the root's frames; telekinesis: the grip's rise, the hang, its height).
func _sync_fx(hold_s: float) -> void:
	if fx == null or not is_instance_valid(fx) or fx.get("rune") == null:
		return
	var r: Object = fx.rune
	var fps := float(RuneFx.FPS)
	var mech := {}
	if school == "ice":
		mech["ice_hold_f"] = int(round(hold_s * fps))
	elif school == "telekinesis" and hold_s > 0.0:
		var T := RuneFx.dict("rune.telekinesis")
		var hang_m := float((row.get("params", {}) as Dictionary).get("hang_m", 0.0))
		var rise_s := minf(Tuning.f("knockback.tk_grip_s"), hang_m / maxf(Tuning.f("knockback.tk_float_mps"), 0.001))
		var rise_f := maxi(1, int(round(rise_s * fps)) - int(T.open))
		mech["tk_rise_f"] = rise_f
		mech["tk_hold_f"] = maxi(0, int(round(hold_s * fps)) - int(T.open) - rise_f)
		mech["tk_lift_m"] = hang_m
	if mech.is_empty():
		return
	(r.P as Dictionary)["mech"] = mech
	if int(r.burst_f) >= 0:
		r.life_f = RuneFx.burst_life(school, r.P, r.grips_possible())


func _ready() -> void:
	process_physics_priority = 9   # (before HitQueue drains the step's blows and Knockback follows the step's pushes)
	if Knockback.current != null and is_instance_valid(Knockback.current):
		Knockback.current.pushed.connect(_on_pushed)
	if fx == null and DisplayServer.get_name() != "headless":
		_make_placeholder()   # (attach_fx takes it away again when a RuneFx plays this rune)


func _exit_tree() -> void:
	waiting.erase(self)
	for e in record.get("events", []):
		Knockback.own_push.erase(e)


## The glyph goes out without bursting (a third rune, a crater through the glyph, arcane).
func put_out() -> void:
	state = "expired"
	waiting.erase(self)
	if fx != null and is_instance_valid(fx) and fx.get("rune") != null:
		fx.rune._expire()
	_finish()


# ------------------------------------------------------------------------------------------------ the step

func _physics_process(dt: float) -> void:
	if Knockback.current == null or not is_instance_valid(Knockback.current):
		_clock_own += dt
	age += dt
	match state:
		"wait":
			if age >= Tuning.f("spell.duration_s.rune"):
				put_out()
				return
			var f := _stepper()
			if f != null:
				_trip(f)
		"warn":
			warn_t += dt
			# (with its RuneFx the burst lands on the effect's own burst frame; the timer is the fallback)
			var due := Tuning.f("rune.warning_s") + (2.0 / 60.0 if fx != null and is_instance_valid(fx) else 0.0)
			if warn_t >= due - 0.0001:
				_burst()
	_run_drives(dt)
	_run_spreads(dt)
	_run_twists(dt)
	_run_holds(dt)
	_run_airborne()
	if state == "after" and _holds.is_empty() and _drives.is_empty() and _spreads.is_empty() and _twists.is_empty() and statuses_left() <= 0.0:
		_finish()


func statuses_left() -> float:
	var left := 0.0
	for b: Dictionary in record.get("bodies", []):
		if is_instance_valid(b.f):
			for v in statuses(b.f).values():
				left = maxf(left, float(v))
	return left


func _finish() -> void:
	set_physics_process(false)
	if not keep:
		queue_free()


## The parts a foot is: the lower end of each shin (Wrecksmith's shin carries the foot).
static func feet_of(f: Fighter) -> Array:
	var out := []
	if f == null or not is_instance_valid(f):
		return out
	for sd in ["L", "R"]:
		var lg: Variant = f._legs.get(sd)
		if lg == null:
			continue
		var sh: VoxelPart = (lg as Array)[1]
		if sh == null or not is_instance_valid(sh) or sh.severed:
			continue
		out.append(sh.global_transform * Vector3(0.0, -sh.half_ext.y, 0.0))
	return out


static func shins_of(f: Fighter) -> Array:
	var out := []
	for sd in ["L", "R"]:
		var lg: Variant = f._legs.get(sd)
		if lg != null and is_instance_valid((lg as Array)[1]) and not ((lg as Array)[1] as VoxelPart).severed:
			out.append((lg as Array)[1])
	return out


func _in_circle(p: Vector3) -> bool:
	var c := global_position
	return Vector2(p.x - c.x, p.z - c.z).length() <= R and p.y - c.y <= Tuning.f("rune.step_h_m")


func _foot_in(f: Fighter) -> bool:
	return feet_of(f).any(func(p): return _in_circle(p))


func _candidates() -> Array:
	var out := []
	if foes_fn.is_valid():
		out = foes_fn.call()
	elif Combat.current != null and is_instance_valid(Combat.current):
		out = Combat.current.fighters.duplicate()
	out = out.filter(func(f): return f is Fighter and is_instance_valid(f) and (f as Fighter).alive)
	out.sort_custom(func(a, b): return (a as Fighter).slot < (b as Fighter).slot)
	return out


## A foe's foot in the circle (rule 2: never the caster nor his side).
func _stepper() -> Fighter:
	for f: Fighter in _candidates():
		if caster != null and (f == caster or f.team == caster.team):
			continue
		if _foot_in(f):
			return f
	return null


func _trip(f: Fighter) -> void:
	victim = f
	state = "warn"
	warn_t = 0.0
	waiting.erase(self)
	record["trip_t"] = age
	if fx != null and is_instance_valid(fx) and fx.get("rune") != null:
		fx.rune.feet_fn = func() -> Array: return feet_of(victim)
		if school in RuneFx.arr("rune.burst_at_feet"):
			# (the pillar, the geyser and the lens rise under his feet in the circle, not at the glyph's centre)
			var pts := feet_of(f).filter(func(p): return _in_circle(p))
			if not pts.is_empty():
				var m := Vector3.ZERO
				for p: Vector3 in pts:
					m += p
				m /= float(pts.size())
				fx.rune.C = Vector3(m.x, (fx.rune.C as Vector3).y, m.z)
		fx.rune.trip()
	tripped.emit(self, f)


## SpellFx.on_impact of its RuneFx: the effect's burst frame (the push lands on it).
func on_fx_burst(_fx: Object, _at: Vector3, _n: Vector3, _J: float) -> void:
	if state == "warn":
		_burst()


# ------------------------------------------------------------------------------------------------ the burst

func _burst() -> void:
	state = "after"
	record["burst_t"] = age
	var bodies := []
	var caught := []
	for f: Fighter in _candidates():
		if f == victim or _foot_in(f):
			caught.append(f)
	if victim != null and is_instance_valid(victim) and not caught.has(victim):
		caught.push_front(victim)
	for f: Fighter in caught:
		bodies.append(_strike(f))
	record["bodies"] = bodies
	if _placeholder != null:
		_placeholder_burst()
	burst.emit(self, {"bodies": bodies})


## One body in the circle takes the rune.
func _strike(f: Fighter) -> Dictionary:
	var kn: Dictionary = row.knock
	var ally := caster != null and (f == caster or f.team == caster.team)
	var ward := Knockback.rune_ward_k(f)
	var warded := ward < 1.0
	var air := f.alive and f.in_air()
	var P := push_of(school, size, power, perfect) * (Tuning.f("knockback.air_k") if air else 1.0) * ward
	var rec := {"f": f, "P": snappedf(P, 0.01), "ward": warded, "airborne": air, "ally": ally, "statuses": [], "blows": 0}
	rec.blows = _blows(f, Tuning.f("rune.ally_k") if ally else 1.0)
	# What it leaves (rule 9: at most one control, inside the control immunity; a Ward aimed down halves it).
	var sk := Tuning.f("rune.ward_status_k") if warded else 1.0
	var hold_s := 0.0
	for st: Dictionary in row.get("statuses", []):
		var id := String(st.id)
		var cls := String(((data().statuses as Dictionary).get(id, {}) as Dictionary).get("class", "mark"))
		var s := float(st.s) * sk
		if cls == "control":
			if float(_cc_until.get(f.get_instance_id(), -1.0)) > clock():
				continue   # (immune: a control a moment ago)
			s = minf(s, Tuning.f("rune.control_max_s"))
			_cc_until[f.get_instance_id()] = clock() + s + Tuning.f("defense.cc_immunity_s")
			hold_s = s
		if id == "airborne":
			_airborne.append({"f": f, "seen": false, "t": 0.0})
			s = Tuning.f("knockback.flight_s")
		_set_status(f, id, s)
		(rec.statuses as Array).append(id)
	# Its push (docs/tech/knockback.md 2.10).
	var when := String(spec.get("when", "burst"))
	var push_s := float(kn.get("push_s", 0.0))
	rec["when"] = when
	if f == victim:
		_sync_fx(hold_s)
	if when == "release" and hold_s > 0.0:
		_hold(f, P, hold_s)
		rec["hold_s"] = hold_s
	elif when == "status":
		var T := maxf(push_s, hold_s)
		_spreads.append({"f": f, "t": 0.0, "T": T, "plan": _plan(f, P, 0.0)})
	elif push_s > 0.0 and String(spec.vec) in ["up", "down"]:
		_drive(f, P, push_s)
	elif push_s > 0.0:
		_spreads.append({"f": f, "t": 0.0, "T": push_s, "plan": _plan(f, P, 0.0)})
	else:
		var plan := _plan(f, P, 1.0)
		rec["dv"] = plan.get("dv", 0.0)
		rec["tier"] = plan.get("tier", -1)
		if school == "blades":
			_twist(f, int(plan.get("tier", 0)))
	if not rec.has("tier"):
		var M := Knockback.body_mass(f)
		var dv := absf(Knockback.soft_dv(P / maxf(M, 0.001)))
		rec["dv"] = snappedf(dv, 0.001)
		rec["tier"] = Knockback.tier_of(dv)
	return rec


func _set_status(f: Fighter, id: String, s: float) -> void:
	var fid := f.get_instance_id()
	if not _status.has(fid):
		_status[fid] = {}
	_status[fid][id] = maxf(float((_status[fid] as Dictionary).get(id, -1.0)), clock() + s)


func _end_status(f: Fighter, id: String) -> void:
	var fid := f.get_instance_id()
	if _status.has(fid):
		(_status[fid] as Dictionary).erase(id)


# ------------------------------------------------------------------------------------------------ the blows (rule 10)

## The rune's blows on the legs it catches: one per shin with its foot in the circle (telekinesis: the gripped ankle alone),
## of rune.leg_J[size] x power (blades: never past medium's, the blades' depth rule), the school's kind, rising out of the
## glyph (blades: along the ring), through HitQueue with can_sever false. Their push is the rune's (Knockback.own_push).
func _blows(f: Fighter, dmg_k: float) -> int:
	var shins := shins_of(f)
	if shins.is_empty():
		return 0
	var c := global_position
	shins.sort_custom(func(a, b):
		var pa: Vector3 = (a as VoxelPart).global_transform * Vector3(0.0, -(a as VoxelPart).half_ext.y, 0.0)
		var pb: Vector3 = (b as VoxelPart).global_transform * Vector3(0.0, -(b as VoxelPart).half_ext.y, 0.0)
		return Vector2(pa.x - c.x, pa.z - c.z).length() < Vector2(pb.x - c.x, pb.z - c.z).length())
	if school == "telekinesis":
		shins = [shins[0]]
	var sz := size
	if school == "blades":
		sz = mini(size, Tuning.i("blades.rune_max_size"))
	var J := float(Tuning.arr("rune.leg_J")[sz]) * power * dmg_k
	if String(row.get("damage_kind", "")) == "stab":
		J *= Tuning.f("rune.stab_k")   # (a keen blow bites deeper for its N s: surface frost, never the legs from under him)
	var el: Dictionary = Grammar.element(school)
	var n := 0
	for sh: VoxelPart in shins:
		var foot: Vector3 = sh.global_transform * Vector3(0.0, -sh.half_ext.y * 0.6, 0.0)
		var to_c := Vector3(c.x - foot.x, 0.0, c.z - foot.z)
		to_c = to_c.normalized() if to_c.length() > 0.01 else -sh.global_transform.basis.z
		var ev := HitEvent.new()
		ev.school = school
		ev.spell_name = "rune"
		ev.kind = String(row.get("damage_kind", "blunt"))
		var way := Vector3.UP
		if school == "blades":
			way = Vector3.UP.cross(-to_c).normalized()   # (the ring's spin: across the shin, an edge)
		ev.velocity = way * Tuning.f("rune.hit_mps")
		ev.mass_kg = J / Tuning.f("rune.hit_mps")
		ev.point = foot + to_c * maxf(sh.half_ext.x, sh.half_ext.z)
		ev.normal = -way
		ev.heat = float(el.heat)
		if row.get("mechanic", "") == "frost_root":
			# (the boots freeze to the floor, never the shins through: DESIGN's ice rune. A frozen shin works at a fifth,
			# Fighter.leg_func, and takes his legs from under him: the root that holds him standing is the hold, not the cold)
			ev.heat = 0.0
		ev.wet = float(el.wet)
		ev.charge_e = float(el.charge)
		ev.can_sever = false
		ev.caster_id = caster.slot if caster != null else -1
		Knockback.own_push[ev.get_instance_id()] = true
		if not record.has("events"):
			record["events"] = []
		(record.events as Array).append(ev.get_instance_id())
		if not record.has("ev_refs"):
			record["ev_refs"] = []
		(record.ev_refs as Array).append(ev)   # (kept alive until the queue has landed it)
		if HitQueue.current != null and is_instance_valid(HitQueue.current):
			HitQueue.current.push(ev, f, sh, J, ev.point)
		else:
			SpellHits.apply(ev, f, sh, J, ev.point, false)
		n += 1
	return n


# ------------------------------------------------------------------------------------------------ the push (2.10)

## The way the dir's vec points for `f` (in the floor plane; ZERO for straight up/down), its fallback where it has none.
func way_for(f: Fighter) -> Vector3:
	var c := global_position
	var tp := f.torso.global_position
	var out := Vector3(tp.x - c.x, 0.0, tp.z - c.z)
	var at_centre := out.length() < Tuning.f("rune.centre_m")
	out = out.normalized() if not at_centre else Vector3.ZERO
	var heading := Vector3(sin(f.yaw), 0.0, cos(f.yaw))
	var step := Vector3(f.torso.linear_velocity.x, 0.0, f.torso.linear_velocity.z)
	var has_step := step.length() > 0.2
	step = step.normalized() if has_step else heading
	var to_cast := Vector3.ZERO
	if caster != null and is_instance_valid(caster) and caster.torso != null:
		to_cast = Vector3(caster.torso.global_position.x - tp.x, 0.0, caster.torso.global_position.z - tp.z).normalized()
	match String(spec.get("vec", "up")):
		"up", "down":
			return Vector3.ZERO
		"from_centre":
			return out if not at_centre else -heading
		"to_centre":
			return -out if not at_centre else -heading
		"to_caster":
			return to_cast if to_cast != Vector3.ZERO else -heading
		"from_caster":
			return -to_cast if to_cast != Vector3.ZERO else -heading
		"caster_aim":
			return aim
		"own_step":
			return step
		"against_step":
			return -step
		"across_step":
			return Vector3.UP.cross(step).normalized()
		"ring_tangent":
			return Vector3.UP.cross(-out).normalized() if not at_centre else Vector3.UP.cross(heading).normalized()
		"hand_to_glyph":
			var h := f.hand_world("R")
			var d := Vector3(c.x - h.x, 0.0, c.z - h.z)
			return d.normalized() if d.length() > 0.01 else -heading
	return -heading


## The parts of the dir's body zone (vocab.zones of its `at`).
func zone_parts(f: Fighter) -> Array:
	var at := String(spec.get("at", "whole"))
	match at:
		"soles", "ankles", "shins", "hem", "knees":
			return shins_of(f)
		"gripped_ankle":
			var s := shins_of(f)
			return s.slice(0, 1)
		"hips", "trunk", "chest", "shoulders":
			return [f.torso]
		"head":
			return [f.head] if f.head != null and not f.head.severed else [f.torso]
		"wand_hand":
			var a: Variant = f.arm.get("R")
			return [(a as Dictionary).get("fore")] if a is Dictionary and (a as Dictionary).get("fore") != null else [f.torso]
	return []


func _vy_cap() -> float:
	return Tuning.f("rune.air_vy_max") if school == "air" else Tuning.f("knockback.vy_max")


func _plan(f: Fighter, P: float, frac: float) -> Dictionary:
	var zone := zone_parts(f)
	var whole := String(spec.get("at", "")) == "whole"
	var splay := Tuning.f("knockback.blast_spread") if whole else 0.0
	var lift := float(spec.get("lift", 0.0))
	if String(spec.get("vec", "")) == "down":
		lift = -absf(lift)
	# (a dir may land all of it on its zone, data/runes.json dirs.share: the blades carry the shins, never the man)
	var share := 0.0 if whole else float(spec.get("share", Tuning.f("rune.at_share")))
	return Knockback.rune_push(f, P, way_for(f), lift, zone, share, _vy_cap(), school, frac, splay, global_position)


## A straight-up push spread over push_s (fire's pillar, water's jet): the column bears his weight while it acts and lifts
## him the rise the model gives a push of that dv ((dv x lift, capped)^2 / 2g), slowing to nothing at the top; then he drops.
func _drive(f: Fighter, P: float, T: float) -> void:
	var plan := _plan(f, P, 0.0)
	if plan.is_empty():
		return
	var vy := absf((plan.v as Vector3).y)
	var h := vy * vy / (2.0 * f.gravity)
	_drives.append({"f": f, "t": 0.0, "T": T, "h": h, "plan": plan, "sign": signf((plan.v as Vector3).y) if (plan.v as Vector3).y != 0.0 else 1.0})


func _run_drives(dt: float) -> void:
	if _drives.is_empty():
		return
	var keep_ := []
	for d: Dictionary in _drives:
		var f: Fighter = d.f
		if not is_instance_valid(f) or f.torso == null:
			continue
		var T := float(d.T)
		var u := float(d.t) / T
		var target := float(d.sign) * 2.0 * float(d.h) / T * (1.0 - u)
		var rate := minf(1.0, dt * Tuning.f("rune.drive_hz"))
		for q: VoxelPart in f.parts:
			if not is_instance_valid(q) or q.severed:
				continue
			var fix := (target - q.linear_velocity.y) * rate + f.gravity * dt
			q.apply_central_impulse(Vector3.UP * fix * q.mass)
		d.t = float(d.t) + dt
		if float(d.t) < T:
			keep_.append(d)
	_drives = keep_


func _run_spreads(dt: float) -> void:
	if _spreads.is_empty():
		return
	var keep_ := []
	for s: Dictionary in _spreads:
		if not is_instance_valid(s.f):
			continue
		var T := maxf(float(s.T), dt)
		var a := minf(dt, T - float(s.t))
		Knockback.rune_push_part(s.f, s.plan, a / T)
		s.t = float(s.t) + dt
		if float(s.t) < T - 0.0001:
			keep_.append(s)
	_spreads = keep_


## Blades: the spinning ring turns him about himself toward the cut leg, up to twist_deg (a quarter round at a knockdown,
## half that at a stagger, a third at a rock), over rune.twist_s: his own facing goes with it, so his balance turns him.
func _twist(f: Fighter, tier: int) -> void:
	var steps_k: Array = [1.0 / 3.0, 0.5, 1.0, 1.0]
	var deg: float = float((row.get("params", {}) as Dictionary).get("twist_deg", 90.0)) * float(steps_k[clampi(tier, 0, 3)])
	var tp := f.torso.global_position
	var c := global_position
	var out := Vector3(tp.x - c.x, 0.0, tp.z - c.z)
	var tangent := Vector3.UP.cross(-out.normalized()) if out.length() > Tuning.f("rune.centre_m") else Vector3.UP.cross(Vector3(sin(f.yaw), 0.0, cos(f.yaw)))
	# (the ring spins counter-clockwise seen from above: he turns the same way)
	var w := deg_to_rad(deg) / Tuning.f("rune.twist_s")
	_twists.append({"f": f, "t": 0.0, "T": Tuning.f("rune.twist_s"), "w": w, "tangent": tangent})
	record["twist_deg"] = deg


func _run_twists(dt: float) -> void:
	if _twists.is_empty():
		return
	var keep_ := []
	for tw: Dictionary in _twists:
		var f: Fighter = tw.f
		if not is_instance_valid(f) or f.torso == null:
			continue
		var a := minf(dt, float(tw.T) - float(tw.t))
		var w: Node = f.get_parent()
		if w is Wizard:
			(w as Wizard).face_yaw += float(tw.w) * a
		else:
			f.yaw += float(tw.w) * a
		var av := f.torso.angular_velocity
		f.torso.angular_velocity = Vector3(av.x, lerpf(av.y, float(tw.w), 0.5), av.z)
		tw.t = float(tw.t) + dt
		if float(tw.t) < float(tw.T) - 0.0001:
			keep_.append(tw)
	_twists = keep_


# ------------------------------------------------------------------------------------------------ holds (when: release)

## Ice holds the boots to the floor; telekinesis hangs him by the gripped ankle: for `s`, then the push.
func _hold(f: Fighter, P: float, s: float) -> void:
	var kind := "hang" if school == "telekinesis" else "root"
	var h := {"f": f, "kind": kind, "t": 0.0, "s": s, "P": P, "plan": {}, "ended": false}
	if kind == "hang":
		# (his legs let go of the floor: he hangs from the hand, held as one piece, and stays down through the throw)
		f.fall(s + float(Tuning.arr("knockback.down_s")[0]), true)
		f.push_t = maxf(f.push_t, s)
		h["y0"] = f.torso.global_position.y
	else:
		var pins := {}
		for sh: VoxelPart in shins_of(f):
			pins[sh.get_instance_id()] = sh.global_position
		h["pins"] = pins
	_holds.append(h)
	if Knockback.current != null and is_instance_valid(Knockback.current):
		Knockback.current.grip_guard[f.get_instance_id()] = clock() + s


func _run_holds(dt: float) -> void:
	if _holds.is_empty():
		return
	var keep_ := []
	for h: Dictionary in _holds:
		var f: Fighter = h.f
		if not is_instance_valid(f) or f.torso == null or not is_instance_valid(f.torso):
			continue
		if bool(h.ended):
			continue
		h.t = float(h.t) + dt
		if float(h.t) >= float(h.s):
			_release(h, "time")
			continue
		if h.kind == "root":
			# The boots frozen to the floor: each shin held where it stood (no step, no jump); he turns, draws and Wards.
			for sh: VoxelPart in shins_of(f):
				var p0: Variant = (h.pins as Dictionary).get(sh.get_instance_id())
				if p0 == null:
					continue
				var err: Vector3 = (p0 as Vector3) - sh.global_position
				var want := Vector3(err.x, minf(err.y, 0.0), err.z) * Tuning.f("rune.drive_hz")
				var vel := sh.linear_velocity
				var fix := Vector3(want.x - vel.x, minf(0.0, want.y - vel.y) if vel.y > 0.0 else 0.0, want.z - vel.z)
				sh.apply_central_impulse(fix * sh.mass)
		else:
			# Hung by the ankle, still: lifted at tk_float_mps for tk_grip_s (hang_m), then held where he is to the end.
			# (the lift stops at hang_m: params.hang_m = tk_float_mps x tk_grip_s)
			var hang_m := float((row.get("params", {}) as Dictionary).get("hang_m", 0.0))
			var risen := f.torso.global_position.y - float(h.y0)
			var up := Tuning.f("knockback.tk_float_mps") if float(h.t) <= Tuning.f("knockback.tk_grip_s") and risen < hang_m else 0.0
			var rate := minf(1.0, dt * Tuning.f("rune.drive_hz"))
			for q: VoxelPart in f.parts:
				if not is_instance_valid(q) or q.severed:
					continue
				var fix := (Vector3.UP * up - q.linear_velocity) * rate + Vector3.UP * f.gravity * dt
				q.apply_central_impulse(fix * q.mass)
				q.apply_torque_impulse(-q.angular_velocity * rate * 0.02 * q.mass)
		keep_.append(h)
	_holds = keep_.filter(func(h): return not bool(h.ended))


## The hold ends: by its time (the push lands: ice shatters out at the shins, telekinesis throws him in the caster's aim
## as one piece), or torn / struck (an outside knockdown tears the root; a hit on the hung foe drops him): no push.
func _release(h: Dictionary, why: String) -> void:
	if bool(h.ended):
		return
	h.ended = true
	var f: Fighter = h.f
	var id := "hung" if h.kind == "hang" else "rooted"
	_end_status(f, id)
	var plan := {}
	if why == "time" and f.alive:
		if h.kind == "hang":
			plan = _throw(f, float(h.P))
		else:
			plan = _plan(f, float(h.P), 1.0)
	var info := {"why": why, "t": snappedf(float(h.t), 0.001), "plan": plan, "kind": h.kind}
	if not record.has("releases"):
		record["releases"] = []
	(record.releases as Array).append(info)
	released.emit(self, f, info)


## Telekinesis's throw at the end of the hang: as one piece (no zone share, no splay), along the caster's carve aim.
func _throw(f: Fighter, P: float) -> Dictionary:
	var k := Knockback.current if Knockback.current != null and is_instance_valid(Knockback.current) else null
	var M := Knockback.body_mass(f)
	var dv := absf(Knockback.soft_dv(P / maxf(M, 0.001)))
	var tier := Knockback.tier_of(dv)
	var l := float(spec.get("lift", 0.0))
	var v := way_for(f) * dv * sqrt(1.0 - l * l) + Vector3.UP * dv * l
	v.y = minf(v.y, _vy_cap())
	for q: VoxelPart in f.parts:
		if is_instance_valid(q) and not q.severed:
			q.linear_velocity = Vector3.ZERO
	var info := {"P": snappedf(P, 0.01), "dv": snappedf(dv, 0.001), "tier": tier, "dir": v.normalized(), "at": f.torso.global_position, "blast": false, "tk": true, "rune": true, "school": school}
	Knockback._throw(k, f, v, info)
	return {"P": info.P, "dv": info.dv, "tier": tier, "v": v}


## Another push on a held body: a hit on the hung foe drops him and the throw is lost; an outside knockdown or more
## (ice params.tear_free_tier) tears the root and the stored push is lost.
func _on_pushed(f: Fighter, info: Dictionary) -> void:
	if bool(info.get("rune", false)) and String(info.get("school", "")) == school:
		return
	for h: Dictionary in _holds:
		if h.f != f or bool(h.ended):
			continue
		if h.kind == "hang":
			_release(h, "struck")
		elif int(info.get("tier", 0)) >= int((row.get("params", {}) as Dictionary).get("tear_free_tier", 2)):
			_release(h, "torn")


func _run_airborne() -> void:
	if _airborne.is_empty():
		return
	var keep_ := []
	for a: Dictionary in _airborne:
		var f: Fighter = a.f
		if not is_instance_valid(f):
			continue
		if f.in_air():
			a.seen = true
		elif bool(a.seen):
			_end_status(f, "airborne")   # (until he lands)
			continue
		keep_.append(a)
	_airborne = keep_


# ------------------------------------------------------------------------------------------------ the placeholder look

## Where no RuneFx plays it (the blades and the academy's schools have none yet; bible 4.5's TODO): an unshaded ring and
## a cross of the school's colour, flat on the floor and seen at every range (bible 10.1), and at the burst a ring of
## pale blades (blades) or a ring of the colour rising.
func _make_placeholder() -> void:
	_placeholder = Node3D.new()
	_placeholder.name = "RuneLook"
	add_child(_placeholder)
	var col := Wizard.school_color(school)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = col
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = 1.5
	var tor := TorusMesh.new()
	tor.inner_radius = R - 0.05
	tor.outer_radius = R
	tor.rings = 48
	var ring := MeshInstance3D.new()
	ring.mesh = tor
	ring.material_override = m
	ring.scale = Vector3(1.0, 0.05, 1.0)
	ring.position.y = 0.02
	_placeholder.add_child(ring)
	for i in 3:
		var bar := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(R * 1.4, 0.01, 0.05)
		bar.mesh = bm
		bar.material_override = m
		bar.position.y = 0.02
		bar.rotation.y = PI * float(i) / 3.0
		_placeholder.add_child(bar)


func _placeholder_burst() -> void:
	var col := Wizard.school_color(school)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.85, 0.88, 0.92) if school == "blades" else col
	m.metallic = 0.8 if school == "blades" else 0.0
	m.roughness = 0.25
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = 0.6
	var ringn := Node3D.new()
	ringn.name = "RuneBurstLook"
	_placeholder.add_child(ringn)
	var n := 14
	for i in n:
		var a := TAU * float(i) / float(n)
		var blade := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.03, 0.45, 0.16)
		blade.mesh = bm
		blade.material_override = m
		blade.position = Vector3(cos(a) * R, 0.0, sin(a) * R)
		blade.rotation = Vector3(0.0, -a, 0.5)
		ringn.add_child(blade)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(ringn, "position:y", 0.35, 0.12)
	tw.tween_property(ringn, "scale", Vector3(0.35, 1.0, 0.35), 0.25)
	tw.tween_property(ringn, "rotation:y", PI * 0.9, 0.3)
	tw.chain().tween_property(ringn, "position:y", -0.4, 0.4)
	tw.chain().tween_callback(ringn.queue_free)
