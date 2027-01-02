class_name RuneTrap
extends Node3D
## A rune in play (docs/DESIGN.md "הרונות: כל רונה אחרת"; data/runes.json; docs/tech/knockback.md 2.10 and 10): the Snare form, a
## trap carved into the floor at the crosshair. One node per rune:
##   carve    the glyph lands where it was aimed, or back along the line to the caster until no floor edge deeper than
##            rune.ledge_drop_m is within rune.ledge_clear_m of it (DESIGN rule 13, the ledge rule).
##   wait     up to spell.duration_s.rune; visible at every range (its RuneFx, or the placeholder glyph below; bible 10.1).
##            A FOE's foot within the trigger radius and within rune.step_h_m of the floor trips it (DESIGN rule 2: the
##            caster and his side never trip it; a foot over it in a jump does not). Every physics step, fighters by slot.
##   warn     rune.warning_s: the glyph lights from its centre outward (RuneFx.trip; the 0.1 s warning beat, rule 4).
##   burst    every body with a foot in the circle AT THAT MOMENT (rule 3: the caster's side too, at rune.ally_k damage; rule 4:
##            the stepper who dashed or jumped out during the warning is not caught, and a rune that catches nobody ends
##            empty) takes the rune: its blows on the legs through the real hit path (HitQueue -> SpellHits.apply ->
##            Fighter.apply_hit, can_sever false: voxels off the feet and shins, never a part off), what it leaves
##            (statuses: control or mark, rune.ward_status_k as long under a Ward aimed down; a status "on": "floor" is the
##            floor's, never stored on him), and its own push through Knockback.rune_push once its blows have landed (a step
##            or two of the hit queue: the cut lands on the leg where it stood, the push after): the dir spec (vec, lift, at,
##            when) and the rune's own k, P = gain_hit x rune.burst_J[size] x power x k (x perfect_push, x air_k in the air,
##            x rune_ward_k). when = burst: now (push_s > 0 spreads it: straight up as a column that bears his weight from
##            its body zone, fire's hem and shins, water's soles, and lifts him the rise the model gives); release: held
##            first (ice: the boots frozen to the floor, his step and dodge taken; telekinesis: hung by the ankle, lifted
##            hang_m and turned slowly), pushed when the hold ends by its time or is torn (ice's crown shatters out either way).
##   after    the statuses run out; every body a rune moved is followed for knockback.flight_s and stopped by the ward's
##            lip rune.ledge_lip_m inside a ledge (no rune throws anyone off the map). Then the node frees itself (keep =
##            true: tests read it first).
## What stays on the floor: water's puddle (params.puddle_s: slick, rune.puddle friction, and it keeps soaking whoever stands
## in it) and earth's crown of spikes (params.spikes Breakables, spike_h_m tall, standing for spikes_stand's time as cover).
## The marks burning, soaked and limp are what the hit path does (Fire spots from the blow's heat, Matter's wet, the cut
## shin's own leg function in Fighter); the trap names them and keeps their clock, the effect is the body's own.
## The RuneFx burst plays on the frame the burst lands: with a SpellFx the trap trips it and bursts on its on_impact.
## Deterministic: no RNG; fighters by slot, parts in f.parts order. The 7 MVP runes have their mechanics here (fire, water,
## earth, air, ice, telekinesis, blades); the other 21 take their blows, statuses and their push from the dir spec, and
## their own mechanics (portals, glass boots, mirrored control...) are not built yet. Earth's spikes are cover, not yet
## ammunition (no pick-up exists).

signal tripped(trap: RuneTrap, f: Fighter)
signal burst(trap: RuneTrap, info: Dictionary)          ## {bodies: [{f, P, dv, tier, statuses, ward}]}
signal released(trap: RuneTrap, f: Fighter, info: Dictionary)   ## a hold ended: {why: "time" | "torn" | "struck", plan}
signal pushed(trap: RuneTrap, f: Fighter, rec: Dictionary)       ## the rune's push landed on him (its blows first)

const DATA := "res://data/runes.json"
const MVP := ["fire", "water", "earth", "air", "ice", "telekinesis", "blades"]
const MID := 0.5                  ## geometry: half way (a spike's middle, where it crumbles from; the puddle between floor and glyph)
const FLICK_W := [0.6, 0.4]       ## fire's idle flicker: the two sines' weights (rune.look.idle.fire flick_hz), summing to 1
const FLICK_PHASE := 1.3          ## and the second's phase (rad), so the two never peak together
const SEED_MOD := 9973            ## a standing spike's seed: its trap's id modulo this prime, plus SEED_STRIDE per spike
const SEED_STRIDE := 131          ## (deterministic: a different look per spike and per rune)
const WOBBLE_FRAMES := 2          ## frost's struggle on his facing goes stale (the hold has ended) this many physics frames after its last step
const GROW_FROM := 0.01           ## a standing spike's look starts this flat and grows to full height (rune.look.spike_grow_s)

static var _data: Dictionary = {}
static var waiting: Array = []    ## every rune still waiting, oldest first (rune.max_waiting per caster)
static var _status := {}          ## fighter instance id -> {status id: until (Knockback clock)}
static var _cc_until := {}        ## fighter instance id -> until when a new control does not take (defense.cc_immunity_s)
static var _clock_own := 0.0
static var _clock_frame := -1     ## the physics frame _clock_own last moved on (once a frame, however many runes live)
static var _reacts := {}          ## fighter instance id -> {reaction: [from, until] (Knockback clock)}: the body's own flinch (reaction)
static var _roots := {}           ## fighter instance id -> [RuneTrap, its hold]: ice's root holding him now (tear_root)
static var _wobble := {}          ## fighter instance id -> [rad, Knockback clock]: frost's struggle turning his facing now (struggle_yaw)

var ordered  # Local School Lab only. Replaces the subject push for an eligible foe.
var coupling  # Other local school pairs turn the original push without a second hit.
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
var foes_fn: Callable             ## -> Array of the Fighters on its stage (default: Combat's fighters, every side: the burst
                                  ## catches the caster's side too, rule 3; _stepper skips them for the trip, rule 2)
var keep := false
var floor_surface := "stone"      ## what the floor under it is made of (rune.earth floor: the spikes are its stone; the academy's slate)
var record: Dictionary = {}          ## what happened (tests, film): {trip_t, burst_t, bodies, releases}
var _holds: Array = []            ## {f, kind, t, s, plan, why}
var _drives: Array = []           ## {f, t, T, h, plan}
var _spreads: Array = []          ## {f, t, T, plan}
var _twists: Array = []           ## {f, t, T, w}
var _airborne: Array = []         ## {f, seen_air, t}
var _pending: Array = []          ## {f, P, hold_s, rec, evs, wait}: pushes waiting for their blows to land
var _landed := {}                 ## HitEvent instance id -> true, the rune's blows the queue has landed
var _lips: Array = []             ## {f, t}: bodies the rune moved, followed for knockback.flight_s at the ledge lip
var _puddle: Dictionary = {}      ## water: {t, T, slick: {fid: Fighter}}
var _spikes: Array = []           ## earth: the standing spikes (Breakables)
var _spikes_t := -1.0
var _placeholder: Node3D = null   ## fallback for an unknown school outside the gallery
var _sigil: RuneSigil = null      ## the carved sigil (docs/style/rune_sigils.md) where no RuneFx draws one (the blades, a trap alone)
var _sigil_beat := "wait"         ## the trap state the sigil last followed
var _crater_at: Variant = null    ## where the blow that put it out cratered the floor (world)
var _look_mat: StandardMaterial3D = null
var _spent := false
var _fresh := {}                  ## fighter instance id -> true: not guarded from juggling when this rune burst (Knockback.rune_push fresh)
var _poses: Array = []            ## {f, t, wait, way, dv, tier, seen, land_t, done}: a body a rune threw, posed in the air and on landing (_run_poses)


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


## The fallback clock (no Knockback in the scene) moves once a physics frame, whichever rune moves it.
static func _tick_clock(dt: float) -> void:
	if Knockback.current != null and is_instance_valid(Knockback.current):
		return
	var fr := Engine.get_physics_frames()
	if fr != _clock_frame:
		_clock_frame = fr
		_clock_own += dt


## A new stage (Knockback.attach, a test's round): what runes left on anyone, the control immunity and the waiting runes go.
static func reset() -> void:
	_status.clear()
	_cc_until.clear()
	waiting = waiting.filter(func(o): return is_instance_valid(o))
	waiting.clear()
	_roots.clear()
	_reacts.clear()
	_wobble.clear()
	_clock_own = 0.0
	_clock_frame = -1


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
	if is_instance_valid(f) and (f.has_meta(&"frost_cocoon") or f.has_meta(&"ord_swoon")):
		out.append_array(["step", "dodge", "draw", "turn"])
	if _status.is_empty() or f == null or not _status.has(f.get_instance_id()):
		return out
	var st: Dictionary = data().statuses
	for id in statuses(f):
		for c in ((st.get(id, {}) as Dictionary).get("takes", []) as Array):
			if not out.has(c):
				out.append(c)
	out.sort()
	return out


## What `f`'s body does itself now because a rune caught him (rune.react, read by Wizard.drive_input through his own
## controls): "cover" (fire: his free hand thrown up before his face), "kneel" (blades: the cut leg buckles him to one knee).
## Never a control: it takes nothing in takes() and no hand he draws with.
static func reaction(f: Fighter) -> Array:
	var out := []
	if is_instance_valid(f) and f.has_meta(&"ord_swoon_kneel"):
		out.append("kneel")
	if _reacts.is_empty() or f == null or not _reacts.has(f.get_instance_id()):
		return out
	var now := clock()
	for k in (_reacts[f.get_instance_id()] as Dictionary):
		var w: Array = _reacts[f.get_instance_id()][k]
		if float(w[0]) <= now and float(w[1]) > now:
			out.append(k)
	out.sort()
	return out


## `f` reacts `kind` for `s` seconds from `after` seconds on (after the push has landed: the flinch never steers the push).
func _react(f: Fighter, kind: String, s: float, after := 0.0, way := Vector3.ZERO) -> void:
	var fid := f.get_instance_id()
	if not _reacts.has(fid):
		_reacts[fid] = {}
	_reacts[fid][kind] = [clock() + after, clock() + after + s, way]
	var rs: Array = record.get("reactions", [])
	if not rs.has(kind):
		rs.append(kind)
	record["reactions"] = rs


## The way a reaction moves him (fire's recoil: away from the pillar, in the floor plane), ZERO where it has none.
static func reaction_way(f: Fighter, kind: String) -> Vector3:
	if f == null or not _reacts.has(f.get_instance_id()):
		return Vector3.ZERO
	var w: Array = (_reacts[f.get_instance_id()] as Dictionary).get(kind, [])
	return w[2] if w.size() > 2 and w[2] is Vector3 else Vector3.ZERO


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
	r.global_position = r.clear_of_ledge(at, caster_)
	r.record["carved_at"] = r.global_position
	if caster_ != null:
		var mine := waiting.filter(func(o): return is_instance_valid(o) and (o as RuneTrap).caster == caster_ and (o as RuneTrap).state == "wait")
		while mine.size() >= Tuning.i("rune.max_waiting"):
			(mine.pop_front() as RuneTrap).put_out()
	waiting.append(r)
	return r


# ------------------------------------------------------------------------------------------------ the ledge rule (13)

## Is there floor within rune.ledge_drop_m below the floor height `y0` at `p` (x, z)?
func floor_at(p: Vector3, y0: float) -> bool:
	if not is_inside_tree():
		return true
	var space := get_world_3d().direct_space_state
	var top := Vector3(p.x, y0 + Tuning.f("rune.ledge_probe_up_m"), p.z)
	var q := PhysicsRayQueryParameters3D.create(top, Vector3(p.x, y0 - Tuning.f("rune.ledge_drop_m"), p.z), VoxelPart.LAYER_WORLD)
	return not space.intersect_ray(q).is_empty()


## Is a ledge within rune.ledge_clear_m of `p` (rings every rune.ledge_step_m, rune.ledge_probe_dirs ways)?
func near_ledge(p: Vector3) -> bool:
	var step := Tuning.f("rune.ledge_step_m")
	var n := Tuning.i("rune.ledge_probe_dirs")
	var rings := int(ceil(Tuning.f("rune.ledge_clear_m") / step))
	for k in range(0, rings + 1):
		var rr := minf(float(k) * step, Tuning.f("rune.ledge_clear_m"))
		for i in (n if k > 0 else 1):
			var a := TAU * float(i) / float(n)
			if not floor_at(p + Vector3(cos(a), 0.0, sin(a)) * rr, p.y):
				return true
	return false


## Where the glyph may lie: `at`, or the first point back along the line to the caster (or against the aim) with no ledge within
## rune.ledge_clear_m (DESIGN rule 13); never further back than the caster himself.
func clear_of_ledge(at: Vector3, caster_: Fighter) -> Vector3:
	if not near_ledge(at):
		return at
	var back := -aim
	var reach := Tuning.f("rune.ledge_clear_m") * Tuning.f("rune.ledge_back_k")
	if caster_ != null and is_instance_valid(caster_) and caster_.torso != null:
		var to_c := Vector3(caster_.torso.global_position.x - at.x, 0.0, caster_.torso.global_position.z - at.z)
		if to_c.length() > 0.01:
			back = to_c.normalized()
			reach = to_c.length()
	var step := Tuning.f("rune.ledge_step_m")
	var d := step
	while d <= reach + 0.0001:
		var p := at + back * d
		if floor_at(p, at.y) and not near_ledge(p):
			record["ledge_back_m"] = snappedf(d, 0.01)
			return p
		d += step
	record["ledge_back_m"] = snappedf(reach, 0.01)
	return at + back * reach


## The lip: a body the rune moved, while it is followed, never takes his trunk over a ledge: the ward stops him
## rune.ledge_lip_m inside the edge (what carried him out is taken off every part; he drops on the floor side).
func _run_lips(dt: float) -> void:
	if _lips.is_empty():
		return
	var keep_ := []
	var y0 := global_position.y
	for L: Dictionary in _lips:
		var f: Fighter = L.f
		if not is_instance_valid(f) or f.torso == null or not is_instance_valid(f.torso):
			continue
		L.t = float(L.t) + dt
		var v := Knockback.com_velocity(f)
		var vh := Vector3(v.x, 0.0, v.z)
		if vh.length() > 0.0001:
			var way := vh.normalized()
			var ahead := f.torso.global_position + vh * dt + way * Tuning.f("rune.ledge_lip_m")
			if not floor_at(ahead, y0):
				for q: VoxelPart in f.parts:
					if is_instance_valid(q) and not q.severed:
						var out := q.linear_velocity.dot(way)
						if out > 0.0:
							q.linear_velocity -= way * out
				record["lip_stops"] = int(record.get("lip_stops", 0)) + 1
		if float(L.t) < Tuning.f("knockback.flight_s"):
			keep_.append(L)
	_lips = keep_


func _follow(f: Fighter) -> void:
	for L: Dictionary in _lips:
		if L.f == f:
			L.t = 0.0
			return
	_lips.append({"f": f, "t": 0.0})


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
	# A ledge can pull the carved mark back from the reticle. Use the
	# accepted floor point for both the dive and the existing cast replica.
	if fx is SpellFx and fx.rune != null:
		fx.to = global_position
		fx.rune.C = global_position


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
		var rise_s := float((row.get("params", {}) as Dictionary).get("hang_rise_s", 0.0))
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
	if HitQueue.current != null and is_instance_valid(HitQueue.current):
		HitQueue.current.landed.connect(_on_landed)
	if DisplayServer.get_name() != "headless":
		_make_look.call_deferred()   # (after attach_fx: a RuneFx draws its own sigil)


func _exit_tree() -> void:
	waiting.erase(self)
	for k in _roots.keys():
		if (_roots[k] as Array)[0] == self:
			_roots.erase(k)
	_puddle_end()
	for e in record.get("events", []):
		Knockback.own_push.erase(e)


## The glyph goes out without bursting (a third rune, a crater through the glyph: floor_struck, arcane).
func put_out(why := "") -> void:
	if why != "":
		record["put_out"] = why
	state = "expired"
	waiting.erase(self)
	if fx != null and is_instance_valid(fx) and fx.get("rune") != null:
		var sg: Variant = fx.rune.get("sigil")
		if why == "crater" and _crater_at != null and sg != null and is_instance_valid(sg):
			(sg as RuneSigil).hole((sg as RuneSigil).to_local(_crater_at), float(RuneSigil.d("scar").crater_m) * R)
		fx.rune._expire()
	_sigil_follow()
	_finish()


## DESIGN rule 2 (everything in a map breaks): a blow of `J` N s on the floor at `at` that craters it (rune.glyph_break_J and
## more, within rune.glyph_hit_h_m of the glyph's floor height) breaks every waiting glyph whose circle it lands in: those
## runes go out without bursting. Called by the floor's breakables when they are struck (Breakable.struck: a floor tile, a
## slab) and by whatever else craters the floor. Returns how many went out.
static func floor_struck(at: Vector3, J: float) -> int:
	if J < Tuning.f("rune.glyph_break_J") or waiting.is_empty():
		return 0
	var n := 0
	for r in waiting.duplicate():
		if not is_instance_valid(r) or (r as RuneTrap).state != "wait":
			continue
		var tr := r as RuneTrap
		var c := tr.global_position
		if Vector2(at.x - c.x, at.z - c.z).length() <= tr.R and absf(at.y - c.y) <= Tuning.f("rune.glyph_hit_h_m"):
			tr._crater_at = at
			tr.put_out("crater")
			n += 1
	return n


# ------------------------------------------------------------------------------------------------ the step

func _physics_process(dt: float) -> void:
	_tick_clock(dt)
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
			var due := Tuning.f("rune.warning_s") + (Tuning.f("rune.fx_beat_s") if fx != null and is_instance_valid(fx) else 0.0)
			if warn_t >= due - 0.0001:
				_burst()
	_run_pending()
	if ordered != null:
		ordered.tick_rune(dt)
	_run_drives(dt)
	_run_spreads(dt)
	_run_twists(dt)
	_run_holds(dt)
	_run_airborne()
	_run_poses(dt)
	_run_lips(dt)
	_run_puddle(dt)
	_run_spikes(dt)
	if state == "after" and not _spent:
		_spend_look()
	if state == "after" and _pending.is_empty() and _holds.is_empty() and _drives.is_empty() and _spreads.is_empty() and _twists.is_empty() \
			and _lips.is_empty() and _puddle.is_empty() and _spikes.is_empty() and _poses.is_empty() and statuses_left() <= 0.0:
		_finish()


func statuses_left() -> float:
	var left := 0.0
	for b: Dictionary in record.get("bodies", []):
		if is_instance_valid(b.f):
			for v in statuses(b.f).values():
				left = maxf(left, float(v))
	return left


func _finish() -> void:
	_sigil_follow()   # (its scar or groove is handed to the stage before the trap goes)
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
		if caster != null and (f == caster or f.team == caster.team or SpellHits.teammate(caster.slot, f)):
			continue
		if _foot_in(f):
			return f
	return null


# The visual effect may outlive the trap. A method reference becomes
# invalid on free, so RuneFx stops sampling the feet on the next frame.
func _victim_feet() -> Array:
	return feet_of(victim) if is_instance_valid(victim) else []


func _trip(f: Fighter) -> void:
	if f.untouchable and f.has_meta(&"open_match"):
		return
	victim = f
	state = "warn"
	warn_t = 0.0
	waiting.erase(self)
	record["trip_t"] = age
	record["trip_foot"] = foot_point(f)
	if fx != null and is_instance_valid(fx) and fx.get("rune") != null:
		fx.rune.feet_fn = _victim_feet
		var prm: Dictionary = row.get("params", {})
		if prm.has("pillar_h_m"):
			(fx.rune.P as Dictionary)["H"] = float(prm.pillar_h_m)   # (fire: the pillar is the rune's own height, DESIGN's fire row)
		if school in RuneFx.arr("rune.burst_at_feet"):
			# (one rule for every school: the burst rises from the trigger foot's ground point, not the glyph's centre)
			var m: Vector3 = record.trip_foot
			if prm.has("pillar_h_m") and f.torso != null:
				m = f.torso.global_position   # (fire's pillar wraps him: its sheath round his trunk, not one foot: fix round 8)
			var c0: Vector3 = fx.rune.C
			fx.rune.C = Vector3(m.x, (fx.rune.C as Vector3).y, m.z)
			(fx.rune.P as Dictionary)["on_body"] = true
			var go: Vector3 = (fx.rune.basis as Basis).inverse() * (c0 - (fx.rune.C as Vector3))
			(fx.rune.P as Dictionary)["glyph_off"] = Vector2(go.x, go.z)   # (earth: its spikes stay inside the glyph)
		(fx.rune.P as Dictionary)["floor"] = floor_surface   # (earth's spikes are this floor's stone)
		fx.rune.trip()
	tripped.emit(self, f)


## The ground point of `f`'s feet inside the circle (their mean; all his feet if none is in it now), on the glyph's floor.
func foot_point(f: Fighter) -> Vector3:
	var pts := feet_of(f).filter(func(p): return _in_circle(p))
	if pts.is_empty():
		pts = feet_of(f)
	if pts.is_empty():
		return global_position
	var m := Vector3.ZERO
	for p: Vector3 in pts:
		m += p
	m /= float(pts.size())
	return Vector3(m.x, global_position.y, m.z)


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
	# (rule 4: only who has a foot in the circle now; the stepper who dashed or jumped out in the warning beat is let through)
	for f: Fighter in _candidates():
		if _foot_in(f):
			caught.append(f)
	record["empty"] = caught.is_empty()
	for f: Fighter in caught:
		bodies.append(_strike(f))
	record["bodies"] = bodies
	_floor_effects(caught)
	if DisplayServer.get_name() != "headless" and not caught.is_empty():
		# (what it leaves on the body, drawn; the blades' razor ring where no RuneFx plays, round the trigger foot)
		var at: Vector3 = foot_point(victim) if victim != null and is_instance_valid(victim) and caught.has(victim) else record.get("trip_foot", global_position)
		RuneBodyFx.start(self, bodies, at)
	burst.emit(self, {"bodies": bodies})


## One body in the circle takes the rune.
## Runes and mixed spells share one control immunity clock.
static func claim_control(f: Fighter, seconds: float) -> bool:
	var fid := f.get_instance_id()
	if seconds <= 0 or float(_cc_until.get(fid, -1.0)) > clock():
		return false
	_cc_until[fid] = clock() + seconds + Tuning.f("defense.cc_immunity_s")
	return true


func _strike(f: Fighter) -> Dictionary:
	var kn: Dictionary = row.knock
	var partner := is_instance_valid(caster) and SpellHits.teammate(caster.slot, f)
	var ally := caster != null and (f == caster or f.team == caster.team or partner)
	var ward := Knockback.rune_ward_k(f)
	var warded := ward < 1.0
	var air := f.alive and f.in_air()
	var P := push_of(school, size, power, perfect) * (Tuning.f("knockback.air_k") if air else 1.0) * ward
	var rec := {"f": f, "P": snappedf(P, 0.01), "ward": warded, "airborne": air, "ally": ally, "statuses": [], "blows": 0}
	# (guarded before its blows land? if not, what its own blows and its own push do to him never holds its push down: _fresh)
	if not Knockback.guarded(f):
		_fresh[f.get_instance_id()] = true
	var evs := []
	var shins0 := {}
	for sh: VoxelPart in shins_of(f):
		shins0[sh.get_instance_id()] = sh.alive_count   # (the blades turn him toward the leg they cut deeper: _twist)
	# SpellHits applies a duel partner's share once, including the burn.
	# Preserve the rune's existing self-hit and non-duel ally rules.
	rec.blows = _blows(f, Tuning.f("rune.ally_k") if ally and not partner else 1.0, evs)
	rec["evs"] = evs
	# What it leaves (rule 9: at most one control, inside the control immunity; a Ward aimed down halves it).
	var sk := Tuning.f("rune.ward_status_k") if warded else 1.0
	var hold_s := 0.0
	for st: Dictionary in row.get("statuses", []):
		var id := String(st.id)
		var sdef: Dictionary = (data().statuses as Dictionary).get(id, {})
		var cls := String(sdef.get("class", "mark"))
		var s := float(st.s) * sk
		if String(sdef.get("on", "")) == "floor":
			continue   # (the floor's: earth's standing spikes, _floor_effects)
		if cls == "control":
			if ordered != null and not ally:
				if warded or not ordered.can_catch(f):
					continue
				s = minf(s, ordered.control_s())
			if coupling != null and id == "floating" and not ally:
				if not coupling.can_float(f):
					continue
				s = minf(s, coupling.float_time())
			s = minf(s, Tuning.f("rune.control_max_s"))
			if not claim_control(f, s):
				continue
			hold_s = s
		if id == "airborne":
			_airborne.append({"f": f, "seen": false, "t": 0.0})
			s = Tuning.f("knockback.flight_s")
		_set_status(f, id, s)
		(rec.statuses as Array).append(id)
		if id == "burning" and f.alive:
			# (the flinch, once the pillar's push has run its push_s: a small push still reads as a hit)
			_react(f, "cover", float(Tuning.value("rune.react").cover_s), float(kn.get("push_s", 0.0)))
		if id == "soaked" and Matter.current != null and is_instance_valid(Matter.current):
			for q: VoxelPart in f.parts:
				if is_instance_valid(q) and not q.severed:
					Matter.current.wet_part(q, 1.0)   # (soaked = wet through: Matter's wet, what lightning and frost read)
	# Its push (docs/tech/knockback.md 2.10), once its blows have landed on the legs where they stood.
	if has_meta("mixed_cast") and is_instance_valid(get_meta("mixed_cast")):
		var legs := shins_of(f)
		if not legs.is_empty():
			get_meta("mixed_cast").note(f, legs[0], foot_point(f), Vector3.UP, absf(P), hold_s == 0.0 and not warded)
	rec["when"] = String(spec.get("when", "burst"))
	if hold_s > 0.0:
		rec["hold_s"] = hold_s
	if f == victim:
		_sync_fx(hold_s)
	var M := Knockback.body_mass(f)
	var dv := absf(Knockback.soft_dv(P / maxf(M, 0.001)))
	rec["dv"] = snappedf(dv, 0.001)
	rec["tier"] = Knockback.tier_of(dv)
	f.push_t = maxf(f.push_t, Tuning.f("knockback.push_hold_s"))   # (Fighter.apply_hit's own trunk nudge stays off)
	_pending.append({"f": f, "P": P, "hold_s": hold_s, "rec": rec, "evs": rec.get("evs", []), "wait": 0, "shins0": shins0})
	rec.erase("evs")
	return rec


## A rune's blow landed (HitQueue.landed).
func _on_landed(ev: HitEvent, _f: Fighter, _part: VoxelPart, _res: Dictionary) -> void:
	if ev != null:
		_landed[ev.get_instance_id()] = true


## The pushes whose blows have all landed (or that waited as long as the queue can make them wait) go now.
func _run_pending() -> void:
	if _pending.is_empty():
		return
	var keep_ := []
	var per := maxi(1, Tuning.i("spell.hit_queue_per_tick"))
	for p: Dictionary in _pending:
		if not is_instance_valid(p.f):
			continue
		var evs: Array = p.evs
		var all_in := evs.all(func(e): return _landed.has(e))
		p.wait = int(p.wait) + 1
		if all_in or int(p.wait) > int(ceil(float(evs.size()) / float(per))) + 1:
			_push_now(p)
		else:
			keep_.append(p)
	_pending = keep_


func _push_now(p: Dictionary) -> void:
	var f: Fighter = p.f
	var P := float(p.P)
	var rec: Dictionary = p.rec
	var hold_s := float(p.hold_s)
	var kn: Dictionary = row.knock
	var when := String(spec.get("when", "burst"))
	var push_s := float(kn.get("push_s", 0.0))
	rec["push_frame"] = Engine.get_physics_frames()
	if ordered != null and not rec.ally:
		# Its own leg hits, contact check, immunity claim and ledge guard
		# still belong to the Rune. Never pay the subject push a second time.
		var applied: bool = hold_s > 0.0 and ordered.catch_rune(f)
		rec["ordered"] = ordered.kind if applied else ""
		rec["dv"] = ordered.first_dv.length() if applied else 0.0
		rec["tier"] = Knockback.tier_of(rec.dv)
	elif coupling != null and school == "levitation" and not rec.ally:
		# One short weight-bearing rise replaces the status spread. The
		# spread alone cannot overcome gravity on a grounded pair of feet.
		if hold_s > 0.0 and coupling.can_float(f):
			_drive(f, P, hold_s)
	elif when == "release" and hold_s > 0.0:
		_hold(f, P, hold_s)
	elif when == "status":
		var T := maxf(push_s, hold_s)
		_spreads.append({"f": f, "t": 0.0, "T": T, "plan": _plan(f, P, 0.0)})
	elif push_s > 0.0 and String(spec.vec) in ["up", "down"]:
		_drive(f, P, push_s)
	elif push_s > 0.0:
		_spreads.append({"f": f, "t": 0.0, "T": push_s, "plan": _plan(f, P, 0.0)})
	else:
		var plan := _plan(f, P, 1.0)
		rec["dv"] = plan.get("dv", rec.get("dv", 0.0))
		rec["tier"] = plan.get("tier", rec.get("tier", -1))
		_pose(f, plan, 0.0)
		if school == "blades":
			_twist(f, int(plan.get("tier", 0)), p.get("shins0", {}))
			var RX: Dictionary = Tuning.value("rune.react")
			if int(plan.get("tier", 0)) >= int(RX.kneel_tier) and f.alive:
				_react(f, "kneel", float(RX.kneel_s))   # (the stagger shown on the cut leg: it buckles him to one knee)
	_follow(f)
	pushed.emit(self, f, rec)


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
func _blows(f: Fighter, dmg_k: float, evs: Array = []) -> int:
	# (one blow per shin with its foot in the circle; the stepper's at least: his foot tripped it)
	var shins := shins_of(f).filter(func(sh): return _in_circle((sh as VoxelPart).global_transform * Vector3(0.0, -(sh as VoxelPart).half_ext.y, 0.0)))
	if shins.is_empty():
		shins = shins_of(f)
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
	var legs: Array = Tuning.arr("rune.leg_J")
	# (charge raises the push, never the legs' harm past a cap (DESIGN rule 7): a charged rune's blow is held to rune.leg_J_max,
	# a great rune's own; the blades to their depth rule's, a medium rune's plain blow, at every size and charge. Unheld, a great
	# rune at x2.5 took 165 voxels and both legs from under him, and the fall it caused cut the rune's own push to a stagger)
	var cap := Tuning.f("rune.leg_J_max")
	var edge_scale := 1.0
	if school == "blades":
		var limit := Tuning.i("blades.rune_max_size")
		sz = mini(size, limit)
		cap = float(legs[limit])
		# The lightest two cuts can both stop at the same voxel layer.
		# Scale the blade's width with the ring up to the same medium cap.
		if sz < limit:
			edge_scale = radius_of(school, sz) / radius_of(school, limit)
	var J_full := minf(float(legs[sz]) * power, cap)
	var J := J_full * dmg_k
	if dmg_k < 1.0:
		# (the caster's side takes its share, never less than a chip: every hit takes voxels, rule 10. At small the share is
		# the chip itself, which is the whole small blow: both sides chip alike there)
		J = maxf(J, minf(Tuning.f("rune.ally_chip_J"), J_full))
	if school == "blades":
		J *= Tuning.f("blades.rune_leg_k")   # (the ring's edge bites to medium depth, never a slab off: docs/tech/knockback.md 11)
	if String(row.get("damage_kind", "")) == "stab":
		J *= Tuning.f("rune.stab_k")   # (a keen blow bites deeper for its N s: surface frost, never the legs from under him)
	var el: Dictionary = Grammar.element(school)
	var n := 0
	for sh: VoxelPart in shins:
		var foot: Vector3 = sh.global_transform * Vector3(0.0, -sh.half_ext.y * Tuning.f("rune.blow_h"), 0.0)
		var to_c := Vector3(c.x - foot.x, 0.0, c.z - foot.z)
		to_c = to_c.normalized() if to_c.length() > 0.01 else -sh.global_transform.basis.z
		var ev := HitEvent.new()
		ev.school = school
		ev.spell_name = "rune"
		ev.kind = String(row.get("damage_kind", "blunt"))
		var way := Vector3.UP
		var side := to_c
		if school == "blades":
			# The spinning ring still meets the shin from outside, in and across it.
			if edge_scale < 1.0:
				ev.set_meta("wsz", f.S * edge_scale)
			way = (to_c + Vector3.UP.cross(-to_c)).normalized()
			side = -to_c
		ev.velocity = way * Tuning.f("rune.hit_mps")
		ev.mass_kg = J / Tuning.f("rune.hit_mps")
		ev.point = foot + side * maxf(sh.half_ext.x, sh.half_ext.z)
		ev.normal = -way
		ev.heat = float(el.heat)
		if row.get("mechanic", "") == "frost_root":
			# (the boots freeze to the floor, never the shins through: DESIGN's ice rune. A frozen shin works at a fifth,
			# Fighter.leg_func, and takes his legs from under him: the root that holds him standing is the hold, not the cold)
			ev.heat = 0.0
		ev.wet = float(el.wet)
		ev.charge_e = float(el.charge)
		if row.get("mechanic", "") == "frost_root":
			ev.set_meta("depth_k", Tuning.f("rune.frost_depth_k"))   # (surface frost: the stab shatters the outer voxels only,
			ev.set_meta("wsz", Tuning.f("rune.frost_wsz"))           # in small chips; ice's alone, keyed on its mechanic)
		if has_meta("mixed_cast") and is_instance_valid(get_meta("mixed_cast")):
			get_meta("mixed_cast").prepare(ev, f, sh, ev.point, way, J)
		# A mixed edge may change the wound, but a rune never takes off a limb.
		ev.can_sever = false
		_vox_style(ev, J)
		ev.caster_id = caster.slot if caster != null else -1
		Knockback.own_push[ev.get_instance_id()] = true
		if not record.has("events"):
			record["events"] = []
		(record.events as Array).append(ev.get_instance_id())
		if not record.has("ev_refs"):
			record["ev_refs"] = []
		(record.ev_refs as Array).append(ev)   # (kept alive until the queue has landed it)
		evs.append(ev.get_instance_id())
		if HitQueue.current != null and is_instance_valid(HitQueue.current):
			HitQueue.current.push(ev, f, sh, J, ev.point)
		else:
			SpellHits.apply(ev, f, sh, J, ev.point, false)
			_landed[ev.get_instance_id()] = true
		n += 1
	return n


## Each rune takes its voxels its own way (CLAUDE.md, every hit takes voxels; data/runes.json row "vox"): written on its blow
## for SpellHits.apply and Fighter.apply_hit: wsz (how wide the blow's mouth is: the crater's size), heavy (how deep a blunt
## blow craters), crush (a squeezing crater round the point, telekinesis's grip), and for Chunk.spawn piece_max (the most
## voxels one falling piece holds: grit, chips, a lump) and tint (what the element did to them: fire's char, frost's rime).
## The crush grows with the blow (x J / rune.leg_J[1]: the hand squeezes harder at great). No rune's blow cracks a bone (bone_safe:
## its crater stops at the bone) but at vox.crack_size and over (DESIGN rule 1: a great earth rune alone may crack a shin).
func _vox_style(ev: HitEvent, J: float) -> void:
	var v: Dictionary = row.get("vox", {})
	for k in ["wsz", "heavy", "crush", "piece_max"]:
		if v.has(k):
			ev.set_meta(k, float(v[k]))
	if v.has("crush"):
		ev.set_meta("crush", float(v.crush) * J / float(Tuning.arr("rune.leg_J")[1]))
	if size < int(v.get("crack_size", 99)):
		ev.set_meta("bone_safe", true)
	if v.has("tint"):
		var c: Array = v.tint
		ev.set_meta("tint", Color(float(c[0]), float(c[1]), float(c[2]), float(c[3])))
	if v.has("fling_mps"):
		ev.set_meta("fling_mps", float(v.fling_mps))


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
	var has_step := step.length() > Tuning.f("rune.step_mps")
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
		"soles", "ankles", "shins", "knees":
			return shins_of(f)
		"hem":
			# (the robe's hem hangs at the shins and the pillar climbs the cloth: the shins and the thighs inside it)
			var out := shins_of(f)
			for sd in ["L", "R"]:
				var th: VoxelPart = f.by_name.get("thigh" + sd)
				if th != null and is_instance_valid(th) and not th.severed:
					out.append(th)
			return out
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
	var way := way_for(f)
	if coupling != null:
		var v: Vector3 = coupling.rune_bias(f, way, lift)
		P *= v.length()
		lift = v.normalized().y
		way = v.slide(Vector3.UP)
	return Knockback.rune_push(f, P, way, lift, zone, share, _vy_cap(), school, frac, splay, global_position, reel_way(f), _fresh.has(f.get_instance_id()))


## Where a straight-up or straight-down push lets him step (Fighter.reel at a rock or a stagger): out from the glyph's centre,
## else along his own step, else back from his facing.
func reel_way(f: Fighter) -> Vector3:
	var c := global_position
	var tp := f.torso.global_position
	var out := Vector3(tp.x - c.x, 0.0, tp.z - c.z)
	if out.length() >= Tuning.f("rune.centre_m"):
		return out.normalized()
	var step := Vector3(f.torso.linear_velocity.x, 0.0, f.torso.linear_velocity.z)
	if step.length() > Tuning.f("rune.step_mps"):
		return step.normalized()
	return -Vector3(sin(f.yaw), 0.0, cos(f.yaw))


## A straight-up push spread over push_s (fire's pillar, water's jet): the column bears his weight while it acts and lifts
## him the rise the model gives a push of that dv ((dv x lift, capped)^2 / 2g), never higher than the column's params.lift_m
## (water: the geyser lifts him at most about a metre, a great one; DESIGN's water row), slowing to nothing at the top; then
## he drops.
func _drive(f: Fighter, P: float, T: float) -> void:
	var plan := _plan(f, P, 0.0)
	if plan.is_empty():
		return
	var vy := absf((plan.v as Vector3).y)
	if coupling != null and not (plan.v as Vector3).slide(Vector3.UP).is_zero_approx():
		# A drive owns only the vertical component. Spread the diverted
		# horizontal share over the same window, never replay the vertical.
		var lateral := plan.duplicate()
		lateral.v = (plan.v as Vector3).slide(Vector3.UP)
		_spreads.append({"f": f, "t": 0.0, "T": T, "plan": lateral})
	var prm: Dictionary = row.get("params", {})
	var h := minf(vy * vy / (2.0 * f.gravity), float(prm.get("lift_m", INF)))
	if coupling != null and school == "levitation":
		# The rune's own average float speed caps the entire lift. The
		# outgoing component still depends on gesture power and payload.
		var motion: Vector3 = record.get("payload_motion", Vector3.ZERO)
		var floating := float(prm.float_mps) * T
		h = floating * clampf(motion.y * power, 0.0, 1.0)
		if f.state == "stand" and h > 0.0:
			f.jump_t = maxf(f.jump_t, T)
	if prm.has("updraft_m"):
		# (fire: the hot updraft bears his weight while the pillar burns and lifts the robe and his heels params.updraft_m[size]
		# x power (held to updraft_max_m), whatever little its push is: a lift the column's weight-bearing gives, not its push)
		h = maxf(h, minf(float((prm.updraft_m as Array)[clampi(size, 0, 2)]) * maxf(power, 0.0), float(prm.updraft_max_m)))
		if f.alive and f.state == "stand":
			f.jump_t = maxf(f.jump_t, T)   # (his feet leave the floor in it as in a jump of his own: his legs do not hold him down)
	record["drive_h"] = snappedf(h, 0.001)
	_pose(f, plan, T)
	var share := float(spec.get("share", Tuning.f("rune.at_share")))
	_drives.append({"f": f, "t": 0.0, "T": T, "h": h, "plan": plan, "zone": zone_parts(f), "share": share,
		"sign": signf((plan.v as Vector3).y) if (plan.v as Vector3).y != 0.0 else 1.0})


## The column's work this step: every part's correction toward the column speed (and his weight) is summed, and `share` of it
## lands on the dir's body zone (fire: the hem and shins, water: the soles), the rest on each part's own (DESIGN rule 3: two
## pushes alike land in different body zones): water lifts him by the feet, fire by the legs inside the robe.
func _run_drives(dt: float) -> void:
	if _drives.is_empty():
		return
	var keep_ := []
	for d: Dictionary in _drives:
		var f: Fighter = d.f
		if not is_instance_valid(f) or f.torso == null:
			continue
		if coupling != null and school == "levitation" and not coupling.can_float(f):
			continue
		var T := float(d.T)
		var u := float(d.t) / T
		var target := float(d.sign) * 2.0 * float(d.h) / T * (1.0 - u)
		var rate := minf(1.0, dt * Tuning.f("rune.drive_hz"))
		var zone: Array = (d.zone as Array).filter(func(q): return is_instance_valid(q) and not (q as VoxelPart).severed)
		var mz := 0.0
		for q: VoxelPart in zone:
			mz += q.mass
		var share := float(d.share) if mz > 0.0 else 0.0
		var total := 0.0
		var fixes := []
		for q: VoxelPart in f.parts:
			if not is_instance_valid(q) or q.severed:
				fixes.append(0.0)
				continue
			var fix := (target - q.linear_velocity.y) * rate + f.gravity * dt
			fixes.append(fix)
			total += fix * q.mass
		for i in f.parts.size():
			var q: VoxelPart = f.parts[i]
			if not is_instance_valid(q) or q.severed:
				continue
			var J := float(fixes[i]) * q.mass * (1.0 - share)
			if share > 0.0 and zone.has(q):
				J += total * share * q.mass / mz
			q.apply_central_impulse(Vector3.UP * J)
		d.t = float(d.t) + dt
		if float(d.t) < T:
			keep_.append(d)
		else:
			# (the column has lifted him: a rock or a stagger steps him out of it, away from the glyph)
			var rv: Vector3 = (d.plan as Dictionary).get("reel_later", Vector3.ZERO)
			var RX: Dictionary = Tuning.value("rune.react")
			if school == "fire" and f.alive and f.state == "stand":
				# (the heat drives him back out of the pillar: he backs away from it a few steps, his free hand still up before his
				# face, through his own legs: rune.react recoil_s at recoil_mps, away from where it rose)
				_react(f, "recoil", float(RX.recoil_s), 0.0, reel_way(f))
			if rv.length() > 0.001 and f.alive and f.state == "stand":
				var tier := int((d.plan as Dictionary).tier)
				f.reel(rv, Tuning.f("knockback.reel_s") if tier == Knockback.STAGGER else Tuning.f("knockback.rock_reel_s"))
				if tier == Knockback.STAGGER:
					for side in f.feet:
						if f.feet[side] != null:
							f.feet[side].swing = true
	_drives = keep_


func _run_spreads(dt: float) -> void:
	if _spreads.is_empty():
		return
	var keep_ := []
	for s: Dictionary in _spreads:
		if not is_instance_valid(s.f):
			continue
		if coupling != null and school == "levitation" and s.f != caster and not coupling.can_float(s.f):
			continue
		var T := maxf(float(s.T), dt)
		var a := minf(dt, T - float(s.t))
		Knockback.rune_push_part(s.f, s.plan, a / T)
		s.t = float(s.t) + dt
		if float(s.t) < T - 0.0001:
			keep_.append(s)
	_spreads = keep_


## Blades: the spinning ring turns him about himself toward the cut leg, up to twist_deg (a quarter round at a knockdown,
## half that at a stagger, a third at a rock), over rune.twist_s: his own facing goes with it, so his balance turns him. The cut
## leg is the shin that lost the most voxels to the ring (`shins0`: each shin's voxels before its blows); level, the one deepest
## in the ring. He turns the way that brings his facing round toward that leg's side.
func _twist(f: Fighter, tier: int, shins0: Dictionary = {}) -> void:
	var steps_k: Array = Tuning.arr("rune.twist_tier_k")
	var deg: float = float((row.get("params", {}) as Dictionary).twist_deg) * float(steps_k[clampi(tier, 0, 3)])
	var c := global_position
	var cut: VoxelPart = null
	var most := -1
	var best_d := INF
	for sh: VoxelPart in shins_of(f):
		var lost := int(shins0.get(sh.get_instance_id(), sh.alive_count)) - sh.alive_count
		var foot: Vector3 = sh.global_transform * Vector3(0.0, -sh.half_ext.y, 0.0)
		var d := Vector2(foot.x - c.x, foot.z - c.z).length()
		if lost > most or (lost == most and d < best_d):
			most = lost
			best_d = d
			cut = sh
	var sgn := 1.0
	if cut != null:
		var tp := f.torso.global_position
		var to_leg := Vector3(cut.global_position.x - tp.x, 0.0, cut.global_position.z - tp.z)
		var yaw_now := f.yaw
		var w_: Node = f.get_parent()
		if w_ is Wizard:
			yaw_now = (w_ as Wizard).face_yaw
		# (d(heading)/d(yaw) for heading (sin yaw, 0, cos yaw): a positive turn swings the facing toward this side)
		var turn_way := Vector3(cos(yaw_now), 0.0, -sin(yaw_now))
		sgn = -1.0 if to_leg.dot(turn_way) < 0.0 else 1.0
		record["twist_leg"] = String(cut.name)
	var w := sgn * deg_to_rad(deg) / Tuning.f("rune.twist_s")
	_twists.append({"f": f, "t": 0.0, "T": Tuning.f("rune.twist_s"), "w": w})
	record["twist_deg"] = deg * sgn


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
		f.torso.angular_velocity = Vector3(av.x, lerpf(av.y, float(tw.w), Tuning.f("rune.twist_spin_k")), av.z)
		tw.t = float(tw.t) + dt
		if float(tw.t) < float(tw.T) - 0.0001:
			keep_.append(tw)
	_twists = keep_


# ------------------------------------------------------------------------------------------------ holds (when: release)

## Ice holds the boots to the floor; telekinesis hangs him by the gripped ankle: for `s`, then the push.
func _hold(f: Fighter, P: float, s: float) -> void:
	var kind := "hang" if school == "telekinesis" else "root"
	var M := Knockback.body_mass(f)
	var tier := Knockback.tier_of(absf(Knockback.soft_dv(P / maxf(M, 0.001))))
	var h := {"f": f, "kind": kind, "t": 0.0, "s": s, "P": P, "plan": {}, "ended": false, "tier": tier}
	if kind == "hang":
		# (his legs let go of the floor: he hangs from the hand, held as one piece; a throw of a knockdown or more keeps him
		# down through it, a lesser one sets him back on his feet as it lets go: _release)
		f.fall(s + (float(Tuning.arr("knockback.down_s")[0]) if tier >= Knockback.DOWN else 0.0), true)
		f.push_t = maxf(f.push_t, s)
		h["y0"] = f.torso.global_position.y
	else:
		var pins := {}
		for sh: VoxelPart in shins_of(f):
			pins[sh.get_instance_id()] = sh.global_position
		h["pins"] = pins
		h["at"] = Vector3(f.torso.global_position.x, 0.0, f.torso.global_position.z)
		_roots[f.get_instance_id()] = [self, h]
	_holds.append(h)
	if kind == "hang" and not is_in_group(&"pry_hangs"):
		add_to_group(&"pry_hangs")
	if Knockback.current != null and is_instance_valid(Knockback.current):
		Knockback.current.grip_guard[f.get_instance_id()] = clock() + s


## A rescued hang has no final throw. Never release an ice root.
func pry_hang(f: Fighter) -> bool:
	for h: Dictionary in _holds:
		if h.kind == "hang" and not h.ended and h.f == f:
			_release(h, "rescued")
			var fall := float(Tuning.arr("knockback.down_s")[0]) if h.tier >= Knockback.DOWN else 0.0
			if f.state == "down" and f.down_timer <= float(h.s) - float(h.t) + fall + 0.07:
				f.down_timer = minf(f.down_timer, 0.093)
			return true
	return false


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
		if bool(h.get("tear", false)):
			_release(h, "torn")
			continue
		h.t = float(h.t) + dt
		if float(h.t) >= float(h.s):
			_release(h, "time")
			continue
		var params: Dictionary = row.get("params", {})
		if h.kind == "root" and f.has_meta(&"ord_brace_gap"):
			# Root clocks expire normally. Move only the temporary pins.
			h.at = f.torso.global_position
			for shin: VoxelPart in shins_of(f):
				h.pins[shin.get_instance_id()] = shin.global_position
			keep_.append(h)
			continue
		if h.kind == "root":
			# The boots frozen to the floor: each shin held where it stood, and his hips over them (his step and dodge are
			# taken: RuneTrap.takes, read by Wizard.drive_input); he turns, draws and Wards.
			var k := Tuning.f("rune.drive_hz")
			for sh: VoxelPart in shins_of(f):
				var p0: Variant = (h.pins as Dictionary).get(sh.get_instance_id())
				if p0 == null:
					continue
				var err: Vector3 = (p0 as Vector3) - sh.global_position
				var want := Vector3(err.x, minf(err.y, 0.0), err.z) * k
				var vel := sh.linear_velocity
				var fix := Vector3(want.x - vel.x, minf(0.0, want.y - vel.y) if vel.y > 0.0 else 0.0, want.z - vel.z)
				sh.apply_central_impulse(fix * sh.mass)
			# (the hips: what carries his trunk across the floor is taken back toward where he stood, so a walk into the
			# root bends him over his frozen boots instead of dragging them)
			var at: Vector3 = h.at
			var tp := f.torso.global_position
			var want_h := Vector3(at.x - tp.x, 0.0, at.z - tp.z) * k
			var tv := f.torso.linear_velocity
			f.torso.apply_central_impulse(Vector3(want_h.x - tv.x, 0.0, want_h.z - tv.z) * Tuning.f("rune.root_hip_k") * f.torso.mass)
			_struggle(f, float(h.t), params)
		else:
			# Hung by the ankle: lifted hang_m in hang_rise_s, held there to the end, turning slowly (hang_turn_dps).
			var hang_m := float(params.get("hang_m", 0.0))
			var rise_s := maxf(float(params.get("hang_rise_s", 0.0)), dt)
			var risen := f.torso.global_position.y - float(h.y0)
			var up := hang_m / rise_s if float(h.t) <= rise_s and risen < hang_m else 0.0
			var rate := minf(1.0, dt * Tuning.f("rune.drive_hz"))
			var spin := deg_to_rad(float(params.get("hang_turn_dps", 0.0)))
			for q: VoxelPart in f.parts:
				if not is_instance_valid(q) or q.severed:
					continue
				var fix := (Vector3.UP * up - q.linear_velocity) * rate + Vector3.UP * f.gravity * dt
				q.apply_central_impulse(fix * q.mass)
				var want_w := Vector3(0.0, spin, 0.0)
				q.apply_torque_impulse((want_w - q.angular_velocity) * rate * Tuning.f("rune.hang_spin_damp") * q.mass)
		keep_.append(h)
	_holds = keep_.filter(func(h): return not bool(h.ended))


## Frost's root is fought, not stood in (fix round 8, the film critic: 1.5 s of one frozen pose): his boots stay locked while his
## trunk twists on them (his facing swung params.struggle_deg either way at struggle_hz: struggle_yaw, read by Wizard) and his arms flail for balance (rune.pose flail at
## params.struggle_arm_k of a flight's), the wand hand too (he is fighting the ice, not casting).
func _struggle(f: Fighter, t: float, params: Dictionary) -> void:
	if not f.alive or not params.has("struggle_deg"):
		return
	_wobble[f.get_instance_id()] = [deg_to_rad(float(params.struggle_deg)) * sin(TAU * float(params.struggle_hz) * t), clock()]
	_flail(f, t, float(params.struggle_arm_k), false)


## Frost's struggle on his facing now (rad, added to his own by Wizard: he twists through his own trunk), 0 when none.
static func struggle_yaw(f: Fighter) -> float:
	if f == null or _wobble.is_empty() or not _wobble.has(f.get_instance_id()):
		return 0.0
	var w: Array = _wobble[f.get_instance_id()]
	if clock() - float(w[1]) > float(WOBBLE_FRAMES) / float(Engine.physics_ticks_per_second):
		_wobble.erase(f.get_instance_id())
		return 0.0
	return float(w[0])


# ------------------------------------------------------------------------------------------------ the thrown body's pose

## A body a rune threw a knockdown or more is posed (fix round 8, the film critic: wind flew him "in an upright seated pose, like a
## puppet on a rail", telekinesis landed him "like a plank"), from `wait` s on (when a column has done lifting): his arms go slack
## and flail (rune.pose), air tumbles him backward (params.tumble_dps per tier, his feet passing over his head at a fly),
## telekinesis's throw leaves his limbs trailing behind the way he goes (params.trail_k of the throw's dv taken off them, given to
## his trunk: the momentum is kept), and on landing his limbs settle one after another (legs, trunk, arms, head last: rune.pose
## settle_at_s), each a small drop (settle_mps). Real impulses on the ragdoll's parts, never a canned animation.
func _pose(f: Fighter, plan: Dictionary, wait: float) -> void:
	if plan.is_empty() or not is_instance_valid(f) or int(plan.get("tier", 0)) < Knockback.DOWN:
		return
	var v: Vector3 = plan.get("v", Vector3.ZERO)
	var way := Vector3(v.x, 0.0, v.z)
	way = way.normalized() if way.length() > 0.001 else way_for(f)
	_poses.append({"f": f, "t": 0.0, "wait": wait, "way": way, "dv": float(plan.get("dv", v.length())), "tier": int(plan.tier),
		"started": false, "seen": false, "land_t": -1.0, "settled": 0})


func _run_poses(dt: float) -> void:
	if _poses.is_empty():
		return
	var PO: Dictionary = Tuning.value("rune.pose")
	var params: Dictionary = row.get("params", {})
	var keep_ := []
	for p: Dictionary in _poses:
		var f: Fighter = p.f
		if not is_instance_valid(f) or f.torso == null or not is_instance_valid(f.torso) or f.torso.severed:
			continue
		p.t = float(p.t) + dt
		var t := float(p.t) - float(p.wait)
		if t < 0.0:
			keep_.append(p)
			continue
		if not bool(p.started):
			p.started = true
			f.slack_arms(float(PO.flail_s), float(PO.slack_back_s), float(PO.slack_k))
			_tumble(f, p, params)
			_trail(f, p, params)
		var air := f.in_air()
		if air:
			p.seen = true
		if float(p.land_t) < 0.0:
			if air or t < float(PO.lift_off_s):
				if t <= float(PO.flail_s):
					_flail(f, t, 1.0, true)
			elif bool(p.seen) or t >= float(PO.lift_off_s):
				p.land_t = t
			if t > float(PO.flail_s) + float(PO.lift_off_s) and float(p.land_t) < 0.0:
				p.land_t = t
			keep_.append(p)
			continue
		# landed: the limbs settle in turn
		var at: Array = PO.settle_at_s
		var groups := _settle_groups(f)
		var since := t - float(p.land_t)
		while int(p.settled) < at.size() and since >= float(at[int(p.settled)]):
			for q: VoxelPart in groups[int(p.settled)]:
				if is_instance_valid(q) and not q.severed:
					q.apply_central_impulse(Vector3.DOWN * float(PO.settle_mps) * q.mass)
			p.settled = int(p.settled) + 1
		if int(p.settled) < at.size():
			keep_.append(p)
		else:
			var ls: Array = record.get("landings", [])
			ls.append({"t": snappedf(float(p.land_t), 0.01), "tier": int(p.tier)})
			record["landings"] = ls
	_poses = keep_


## The parts that settle together, in order: legs, trunk, arms, head (rune.pose settle_at_s).
static func _settle_groups(f: Fighter) -> Array:
	var g := [[], [], [], []]
	for nm in ["thighL", "thighR", "shinL", "shinR"]:
		if f.by_name.has(nm):
			g[0].append(f.by_name[nm])
	g[1].append(f.torso)
	for side in f.arm:
		g[2].append((f.arm[side] as Dictionary).get("upper"))
		g[2].append((f.arm[side] as Dictionary).get("fore"))
	if f.by_name.has("head"):
		g[3].append(f.by_name["head"])
	return g


## His arms (and, flying, his legs) windmill: each limb's spin is drawn toward a sine about his side axis (rune.pose flail_dps
## [arms, legs] at flail_hz [arms, legs]), left and right half a turn apart, at `k` of it.
func _flail(f: Fighter, t: float, k: float, legs: bool) -> void:
	flail(f, t, k, legs, get_physics_process_delta_time())


static func flail(f: Fighter, t: float, k: float, legs: bool, dt: float) -> void:
	var PO: Dictionary = Tuning.value("rune.pose")
	var amp: Array = PO.flail_dps
	var hz: Array = PO.flail_hz
	var side_ax := (f.torso.global_transform.basis * Vector3.RIGHT).normalized()
	var fwd_ax := (f.torso.global_transform.basis * Vector3.BACK).normalized()
	var rate := minf(1.0, dt * Tuning.f("rune.drive_hz"))
	var i := 0
	for side in f.arm:
		var ph := PI * float(i)
		for key in ["upper", "fore"]:
			var q: VoxelPart = (f.arm[side] as Dictionary).get(key)
			if q == null or not is_instance_valid(q) or q.severed:
				continue
			var s := sin(TAU * float(hz[0]) * t + ph + (float(PO.fore_lag) if key == "fore" else 0.0))
			var c := cos(TAU * float(hz[0]) * t * float(PO.cross_k) + ph)
			var a := deg_to_rad(float(amp[0])) * k
			var w := q.angular_velocity
			# (only about his side and front axes: what else turns the limb, a tumble, is left to it)
			Knockback._spin(q, (side_ax * (a * s - w.dot(side_ax)) + fwd_ax * (a * c * float(PO.cross_w) - w.dot(fwd_ax))) * rate)
		i += 1
	if not legs:
		return
	var j := 0
	for nm in ["thighL", "thighR"]:
		var q: VoxelPart = f.by_name.get(nm)
		if q == null or not is_instance_valid(q) or q.severed:
			j += 1
			continue
		var want := sin(TAU * float(hz[1]) * t + PI * float(j)) * deg_to_rad(float(amp[1])) * k
		Knockback._spin(q, side_ax * (want - q.angular_velocity.dot(side_ax)) * rate)
		j += 1


## Air's backward tumble: his whole body is set turning about the axis square to the way he flies (the head going with the gust,
## the feet coming up and over), at params.tumble_dps[tier - DOWN]: each part's velocity gains w x (its place - his centre).
func _tumble(f: Fighter, p: Dictionary, params: Dictionary) -> void:
	if not params.has("tumble_dps"):
		return
	var td: Array = params.tumble_dps
	var dps := float(td[clampi(int(p.tier) - Knockback.DOWN, 0, td.size() - 1)]) * minf(power, float(params.get("tumble_power_max", 1.0)))
	var w: Vector3 = Vector3.UP.cross(p.way as Vector3).normalized() * deg_to_rad(dps)
	var c := Knockback.com(f)
	for q: VoxelPart in f.parts:
		if is_instance_valid(q) and not q.severed:
			q.apply_central_impulse(w.cross(q.global_position - c) * q.mass)
			Knockback._spin(q, w)
	record["tumble_dps"] = snappedf(dps, 0.1)


## Telekinesis's throw: his limbs trail behind the way he goes (params.trail_k of the throw's speed taken from the arms and the
## legs and given to his trunk and head, so the whole of him carries the same momentum).
func _trail(f: Fighter, p: Dictionary, params: Dictionary) -> void:
	if not params.has("trail_k"):
		return
	var dv := float(p.dv) * float(params.trail_k)
	var limbs := []
	for nm in ["shinL", "shinR", "thighL", "thighR"]:
		if f.by_name.has(nm):
			limbs.append(f.by_name[nm])
	for side in f.arm:
		limbs.append((f.arm[side] as Dictionary).get("upper"))
		limbs.append((f.arm[side] as Dictionary).get("fore"))
	var taken := 0.0
	for q in limbs:
		if q != null and is_instance_valid(q) and not (q as VoxelPart).severed:
			(q as VoxelPart).apply_central_impulse(-(p.way as Vector3) * dv * (q as VoxelPart).mass)
			taken += (q as VoxelPart).mass * dv
	var core := []
	var mc := 0.0
	for q: VoxelPart in [f.torso, f.by_name.get("head")]:
		if q != null and is_instance_valid(q) and not q.severed:
			core.append(q)
			mc += q.mass
	for q: VoxelPart in core:
		q.apply_central_impulse((p.way as Vector3) * taken / maxf(mc, 0.001) * q.mass)
	record["trail_mps"] = snappedf(dv, 0.01)


## The hold ends: by its time (ice: the crown shatters out at the shins with its stored push; telekinesis: it throws him in the
## caster's aim as one piece), torn (ice: an outside knockdown or more tore him free, tear_root; the crown shatters with no push
## of its own), or struck (a hit on the hung foe drops him: the throw is lost).
func _release(h: Dictionary, why: String) -> void:
	if bool(h.ended):
		return
	h.ended = true
	var f: Fighter = h.f
	var id := "hung" if h.kind == "hang" else "rooted"
	_end_status(f, id)
	if h.kind == "root" and is_instance_valid(f) and _roots.has(f.get_instance_id()) and (_roots[f.get_instance_id()] as Array)[0] == self:
		_roots.erase(f.get_instance_id())
	var plan := {}
	# (torn: the outside push that tore him free has landed a tier lower (tear_root); the crown only shatters, its stored
	# push is lost: DESIGN "פגיעה ביריב שנעוץ בקרח")
	if f.alive and why == "time":
		if h.kind == "hang":
			if int(h.tier) < Knockback.DOWN and f.state != "stand":
				f.set_standing(true)   # (a lesser throw: he is let go on his feet and staggers, never a knockdown)
			plan = _throw(f, float(h.P))
			_pose(f, plan, 0.0)
		else:
			plan = _plan(f, float(h.P), 1.0)
		_follow(f)
	if why == "torn":
		_shatter_now(float(h.t))
	var info := {"why": why, "t": snappedf(float(h.t), 0.001), "plan": plan, "kind": h.kind}
	if h.has("torn_from"):
		info["torn_from"] = int(h.torn_from)
		info["torn_to"] = int(h.torn_to)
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
	dv = KnockbackModel.tier_cap(dv, tier)
	var l := float(spec.get("lift", 0.0))
	var v := way_for(f) * dv * sqrt(1.0 - l * l) + Vector3.UP * dv * l
	v.y = minf(v.y, _vy_cap())
	for q: VoxelPart in f.parts:
		if is_instance_valid(q) and not q.severed:
			q.linear_velocity = Vector3.ZERO
	var info := {"P": snappedf(P, 0.01), "dv": snappedf(dv, 0.001), "tier": tier, "dir": v.normalized(), "at": f.torso.global_position, "blast": false, "tk": true, "rune": true, "school": school}
	Knockback._throw(k, f, v, info)
	return {"P": info.P, "dv": info.dv, "tier": tier, "v": v}


## Another push on a held body: a hit on the hung foe drops him and the throw is lost. (Ice's root is torn inside the push
## itself, before it lands: tear_root.)
func _on_pushed(f: Fighter, info: Dictionary) -> void:
	if bool(info.get("rune", false)) and String(info.get("school", "")) == school:
		return
	for h: Dictionary in _holds:
		if h.f != f or bool(h.ended):
			continue
		if h.kind == "hang":
			_release(h, "struck")


## Knockback._push on a man an ice rune holds, before it lands (DESIGN "פגיעה ביריב שנעוץ בקרח"): a push of params.tear_free_tier
## or more tears him free (the ice shatters, not his legs) and lands params.tear_tier_drop tiers lower, its speed held under
## the top of that tier (the ice ate part of it); the crown's stored push is lost (_release "torn"). A lesser push leaves the
## root holding (he only turns on his frozen boots). Returns {tier, dv} to land instead, or {} (not rooted, or it holds).
static func tear_root(f: Fighter, tier: int, dv: float, airborne := false) -> Dictionary:
	if is_instance_valid(f) and f.has_meta(&"ord_brace_gap"):
		return {}
	if f == null or _roots.is_empty() or not _roots.has(f.get_instance_id()):
		return {}
	var e: Array = _roots[f.get_instance_id()]
	var tr: RuneTrap = e[0] if is_instance_valid(e[0]) else null
	var h: Dictionary = e[1]
	if tr == null or bool(h.ended) or bool(h.get("tear", false)):
		return {}
	var params: Dictionary = tr.row.get("params", {})
	if tier < int(params.get("tear_free_tier", Knockback.DOWN)):
		return {}
	var t := maxi(Knockback.ROCK, tier - int(params.get("tear_tier_drop", 1)))
	var top := float(Tuning.arr("knockback.tier_dv")[mini(t, Knockback.DOWN)]) * Tuning.f("knockback.tier_edge_k")
	var dv2 := KnockbackModel.tier_cap(minf(dv, top), t, airborne)
	h["tear"] = true
	h["torn_from"] = tier
	h["torn_to"] = t
	_roots.erase(f.get_instance_id())
	return {"tier": t, "dv": dv2}


## Ice torn early: its RuneFx crown shatters now (the frame the root broke), not at the hold's end.
func _shatter_now(held_s: float) -> void:
	if school != "ice" or fx == null or not is_instance_valid(fx) or fx.get("rune") == null:
		return
	var r: Object = fx.rune
	var m: Dictionary = (r.P as Dictionary).get("mech", {})
	m["ice_hold_f"] = int(round(held_s * float(RuneFx.FPS)))
	(r.P as Dictionary)["mech"] = m
	if int(r.burst_f) >= 0:
		r.life_f = RuneFx.burst_life(school, r.P, r.grips_possible())


# ------------------------------------------------------------------------------------------------ what stays on the floor

func _floor_effects(caught: Array) -> void:
	var params: Dictionary = row.get("params", {})
	if params.has("puddle_s"):
		_puddle = {"t": 0.0, "T": float(params.puddle_s), "slick": {}}
		preload("res://scripts/duel/pairs/salt_ground.gd").fresh(self, global_position, R)
		_puddle_look()
	if params.has("spikes"):
		_raise_spikes(caught)


## Water's puddle: for puddle_s, whoever has a foot in the circle slips (his feet's grip x puddle_friction: Fighter mods.accel)
## and keeps soaking (soaked refreshed, Matter's wet on his shins at puddle_wet_per_s).
func _run_puddle(dt: float) -> void:
	if _puddle.is_empty():
		return
	_puddle.t = float(_puddle.t) + dt
	var params: Dictionary = row.get("params", {})
	var fr := float(params.get("puddle_friction", 1.0))
	var live := float(_puddle.t) < float(_puddle.T)
	var slick: Dictionary = _puddle.slick
	var soak_s := 0.0
	for st: Dictionary in row.get("statuses", []):
		if String(st.id) == "soaked":
			soak_s = float(st.s)
	for f: Fighter in _candidates():
		var fid := f.get_instance_id()
		var inside := live and _foot_in(f) and not preload("res://scripts/duel/pairs/salt_ground.gd").boots(self, f)
		if inside:
			if not slick.has(fid):
				f.mods["accel"] = float(f.mods.get("accel", 1.0)) * fr
				slick[fid] = f
			if soak_s > 0.0:
				_set_status(f, "soaked", soak_s)
			if Matter.current != null and is_instance_valid(Matter.current):
				for sh: VoxelPart in shins_of(f):
					Matter.current.wet_part(sh, float(params.get("puddle_wet_per_s", 0.0)) * dt)
		elif slick.has(fid):
			f.mods["accel"] = float(f.mods.get("accel", 1.0)) / fr
			slick.erase(fid)
	if not live:
		_puddle_end()


func _puddle_end() -> void:
	if _puddle.is_empty():
		return
	var fr := float((row.get("params", {}) as Dictionary).get("puddle_friction", 1.0))
	for f in (_puddle.slick as Dictionary).values():
		if is_instance_valid(f):
			(f as Fighter).mods["accel"] = float((f as Fighter).mods.get("accel", 1.0)) / fr
	_puddle = {}
	var look := get_node_or_null("Puddle")
	if look != null:
		look.queue_free()


func in_puddle(f: Fighter) -> bool:
	return not _puddle.is_empty() and (_puddle.slick as Dictionary).has(f.get_instance_id())


## Earth's crown: params.spikes stone spikes (Breakables: cover, they break) on a ring round the glyph, tilted out, standing for
## spikes_stand's time, then they crumble. None where a body stands, none across the way the heave throws the man it caught.
func _raise_spikes(caught: Array) -> void:
	var params: Dictionary = row.get("params", {})
	var n := int(params.spikes)
	var slots := int(params.spike_slots)
	var h := float(params.spike_h_m)
	var base := float(params.spike_base_m)
	var ring := float(params.spike_ring_m)
	var clear := float(params.spike_clear_m)
	var tilt := deg_to_rad(float(params.spike_tilt_deg))
	var c := global_position
	# (fix round 8, the critic: a row of towers 2-3 m out, round the glyph's far rim: at most `spikes` of them stand, round the
	# trigger foot spike_ring_m out, tilted out from it, none past the glyph's rim plus spike_out_m)
	var foot: Vector3 = record.get("trip_foot", c)
	var throws := []
	for f: Fighter in caught:
		var w := way_for(f)
		if w.length() > 0.01:
			throws.append(w.normalized())
	var holder := get_parent()
	var stand_s := 0.0
	for st: Dictionary in row.get("statuses", []):
		if String(st.id) == "spikes_stand":
			stand_s = float(st.s)
	for i in slots:
		if _spikes.size() >= n:
			break
		var a := TAU * float(i) / float(slots) + atan2(aim.x, aim.z)
		var out := Vector3(sin(a), 0.0, cos(a))
		var p := Vector3(foot.x, c.y, foot.z) + out * ring
		if Vector2(p.x - c.x, p.z - c.z).length() > R + float(params.spike_out_m):
			continue
		if throws.any(func(w): return (w as Vector3).angle_to(out) < PI / float(slots) + atan2(clear, ring)):
			continue
		var blocked := false
		for f: Fighter in _candidates():
			for q: VoxelPart in f.parts:
				if is_instance_valid(q) and not q.severed and Vector2(q.global_position.x - p.x, q.global_position.z - p.z).length() < base + clear and q.global_position.y - c.y < h:
					blocked = true
					break
			if blocked:
				break
		if blocked:
			continue
		var tip := Vector3(0.0, h * cos(tilt), h * sin(tilt))
		var pts := PackedVector3Array([Vector3(-base, 0, -base), Vector3(base, 0, -base), Vector3(base, 0, base), Vector3(-base, 0, base), tip])
		var shape := ConvexPolygonShape3D.new()
		shape.points = pts
		var b := Breakable.make(holder, "rune_spike", "stone", p, a, shape, Vector3.ZERO, [], {}, false, float(params.spike_hp_mul))
		b.name = "RuneSpike%d" % i
		b.has_chunk_model = false   # Generated in _spike_look, with no chunk scene.
		if DisplayServer.get_name() != "headless":
			b.visual = _spike_look(base, h, tilt, params)
			b.add_child(b.visual)
		_spikes.append(b)
	_spikes_t = stand_s
	record["spikes"] = _spikes.size()


func _run_spikes(dt: float) -> void:
	if _spikes.is_empty():
		return
	_spikes = _spikes.filter(func(b): return is_instance_valid(b) and not (b as Breakable).broken)
	_spikes_t -= dt
	if _spikes_t <= 0.0:
		for b: Breakable in _spikes:
			b.collapse(b.global_position + Vector3.UP * float((row.get("params", {}) as Dictionary).spike_h_m) * MID, Vector3.UP, Breakable.J_MIN)
		_spikes.clear()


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


# ------------------------------------------------------------------------------------------------ the glyph's look

## The lit glyph every waiting rune wears on top of its RuneFx (bible 10.1, Guy: a waiting rune is visible at every range): a ring
## of the school's colour (air: open dashed arcs, never a closed ring) and a cross, raised rune.look.lift_m over the floor and its
## carve debris, pulsing slowly (rune.look.pulse_s) so it reads as armed; full within rune.look.near_m of the camera, fading to
## rune.look.far_floor (never to nothing) by rune.look.far_m. On the trip (the warning beat) it flashes white-hot and closes in;
## once it has fired it goes out within rune.look.spent_s (every school alike). Where no RuneFx plays the rune (the blades and
## the academy's schools) it also raises the placeholder burst: a ring of pale blades (blades) or of the colour.
static func look() -> Dictionary:
	return Tuning.value("rune.look")


## Standalone traps use the same carved plate and relief as a RuneFx.
func _make_look() -> void:
	if not is_inside_tree() or state == "expired":
		return
	var fx_sigil := fx != null and is_instance_valid(fx) and fx.get("rune") != null
	if fx_sigil:
		return
	if school not in RuneSigil.Ground.COLORS:
		_make_placeholder()
		return
	_sigil = RuneSigil.new()
	var p := global_position
	# (deterministic: its look's seed from the school and where it was carved, never an RNG)
	var sd := absi(hash(school) ^ (int(round(p.x * 100.0)) * 73856093) ^ (int(round(p.z * 100.0)) * 19349663))
	var low := false
	if VfxDirector.current != null and is_instance_valid(VfxDirector.current):
		low = VfxDirector.current.low_graphics
	_sigil.setup(school, size, sd, R, perfect, power, low)
	_sigil.wait_life = Tuning.f("spell.duration_s.rune")
	add_child(_sigil)
	_sigil.global_basis = SpellFx._basis_fwd(aim)
	_sigil.start_carve()
	_sigil_beat = state


## The trap's own sigil follows its state: warn -> the tell toward the trip foot; after -> the seal breaks, then its scar;
## expired -> the inlay goes out (a crater holes it). Once it bursts or goes out it is handed to the stage (its scar
## outlives the trap) and frees itself.
func _sigil_follow() -> void:
	if _sigil == null or not is_instance_valid(_sigil) or state == _sigil_beat:
		return
	_sigil_beat = state
	match state:
		"warn":
			_sigil.trip(_sigil.to_local(record.get("trip_foot", global_position)))
		"after", "hold":
			_sigil.burst(RuneFx.f("rune.aftermath_s"), float((RuneFx.dict("rune.aftermath_glow_s") as Dictionary).get(school, 0.0)))
			_hand_sigil()
		"expired":
			if record.get("put_out", "") == "crater" and _crater_at != null:
				_sigil.hole(_sigil.to_local(_crater_at), float(RuneSigil.d("scar").crater_m) * R)
			_sigil.expire()
			_hand_sigil()


func _hand_sigil() -> void:
	var host := get_parent()
	if host != null:
		_sigil.reparent(host, true)
	_sigil.release()
	_sigil = null


func _make_placeholder() -> void:
	var L := look()
	_placeholder = Node3D.new()
	_placeholder.name = "RuneLook"
	add_child(_placeholder)
	var col := Wizard.school_color(school)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = col
	if school != "air":   # (air carries no glow or light: CLAUDE.md, air never like telekinesis)
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = float(L.energy)
	m.render_priority = int(L.render_priority)
	_look_mat = m
	var w := float(L.line_m)
	var ring := Node3D.new()
	ring.name = "Ring"
	_placeholder.add_child(ring)
	var n := int(L.ring_segments)
	var dash := float(L.air_dash) if school == "air" else 1.0
	for i in n:
		if school == "air" and float(i % int(L.air_dash_every)) >= dash * float(L.air_dash_every):
			continue
		var a0 := TAU * float(i) / float(n)
		var a1 := TAU * float(i + 1) / float(n)
		var seg := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(2.0 * R * sin((a1 - a0) * MID) + w * MID, float(L.thick_m), w)
		seg.mesh = bm
		seg.material_override = m
		var mid := (a0 + a1) * MID
		seg.position = Vector3(cos(mid) * (R - w * MID), float(L.lift_m), sin(mid) * (R - w * MID))
		seg.rotation.y = -mid + PI * MID
		ring.add_child(seg)
	# The inner mark: the school's own symbol (RuneFx.template, the canonical drawing), so the runes are told apart without
	# their colour; the old three bars (rune.look.bars) only where a school has no symbol.
	var sigil := Node3D.new()
	sigil.name = "Sigil"
	_placeholder.add_child(sigil)
	var pts := RuneFx.template(school)
	if pts.size() >= 2:
		var lo := Vector2(INF, INF)
		var hi := Vector2(-INF, -INF)
		for q: Vector2 in pts:
			lo = Vector2(minf(lo.x, q.x), minf(lo.y, q.y))
			hi = Vector2(maxf(hi.x, q.x), maxf(hi.y, q.y))
		var k := 2.0 * R * float(L.sigil_k) / maxf(maxf(hi.x - lo.x, hi.y - lo.y), 0.001)
		var c2 := (lo + hi) * MID
		for i in range(1, pts.size()):
			var a: Vector2 = ((pts[i - 1] as Vector2) - c2) * k
			var b: Vector2 = ((pts[i] as Vector2) - c2) * k
			var d := b - a
			if d.length() < 0.001:
				continue
			var seg := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(d.length() + w * MID, float(L.thick_m), w)
			seg.mesh = bm
			seg.material_override = m
			var mid := (a + b) * MID
			seg.position = Vector3(mid.x, float(L.lift_m), mid.y)
			seg.rotation.y = -atan2(d.y, d.x)
			sigil.add_child(seg)
	else:
		for i in int(L.bars):
			var bar := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(R * float(L.bar_k), float(L.thick_m), w)
			bar.mesh = bm
			bar.material_override = m
			bar.position.y = float(L.lift_m)
			bar.rotation.y = PI * float(i) / float(L.bars)
			sigil.add_child(bar)
	# Its own idle: telekinesis's small closed lens and the blades' bright notch run round the ring.
	var I: Dictionary = (L.idle as Dictionary).get(school, {})
	if school == "telekinesis":
		var lens := MeshInstance3D.new()
		lens.name = "Idle"
		var tm := TorusMesh.new()
		tm.inner_radius = float(I.lens_r_m) - float(I.lens_w_m) * MID
		tm.outer_radius = float(I.lens_r_m) + float(I.lens_w_m) * MID
		lens.mesh = tm
		lens.material_override = m
		_placeholder.add_child(lens)
	elif school == "blades":
		var notch := MeshInstance3D.new()
		notch.name = "Idle"
		var bm := BoxMesh.new()
		var nm: Array = I.notch_m
		bm.size = Vector3(float(nm[0]), float(nm[1]), float(nm[2]))
		notch.mesh = bm
		var hot := StandardMaterial3D.new()
		hot.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		hot.albedo_color = Color(1, 1, 1)
		hot.emission_enabled = true
		hot.emission = Color(1, 1, 1)
		hot.emission_energy_multiplier = float(I.notch_energy)
		notch.material_override = hot
		_placeholder.add_child(notch)


func _process(dt: float) -> void:
	if _sigil != null and is_instance_valid(_sigil):
		_sigil_follow()
		if _sigil != null:
			var cam := get_viewport().get_camera_3d()
			_sigil.tick(dt, cam.global_position if cam != null else global_position + Vector3(0, 2, 6))
	if _placeholder == null or not is_instance_valid(_placeholder) or _look_mat == null:
		return
	var L := look()
	var a := 1.0
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam != null:
		var d := cam.global_position.distance_to(global_position)
		a = lerpf(1.0, float(L.far_floor), clampf((d - float(L.near_m)) / maxf(float(L.far_m) - float(L.near_m), 0.001), 0.0, 1.0))
	var col := Wizard.school_color(school)
	var e := float(L.energy)
	var ring: Node3D = _placeholder.get_node_or_null("Ring")
	var sigil: Node3D = _placeholder.get_node_or_null("Sigil")
	var idle: Node3D = _placeholder.get_node_or_null("Idle")
	if state == "wait":
		# Armed, with its own life: a pulse (quicker and dimmer over its last last_s: the countdown) and the school's idle.
		var life := Tuning.f("spell.duration_s.rune")
		var last := clampf((age - (life - float(L.last_s))) / maxf(float(L.last_s), 0.001), 0.0, 1.0)
		var period := float(L.pulse_s) / lerpf(1.0, float(L.last_pulse_k), last)
		var ph := MID + MID * sin(TAU * age / period)
		e *= lerpf(float(L.pulse_low), 1.0, ph) * lerpf(1.0, float(L.last_dim), last)
		a *= (lerpf(float(L.pulse_low), 1.0, ph) if school == "air" else 1.0) * lerpf(1.0, float(L.last_dim), last if school == "air" else 0.0)
		var I: Dictionary = (L.idle as Dictionary).get(school, {})
		match school:
			"fire":
				var hz: Array = I.flick_hz
				e *= 1.0 + float(I.flick_amp) * (FLICK_W[0] * sin(TAU * float(hz[0]) * age) + FLICK_W[1] * sin(TAU * float(hz[1]) * age + FLICK_PHASE))
			"water":
				var rs := 1.0 + float(I.ripple_amp) * sin(TAU * float(I.ripple_hz) * age)
				if ring != null:
					ring.scale = Vector3(rs, 1.0, rs)
				if sigil != null:
					sigil.scale = Vector3(2.0 - rs, 1.0, 2.0 - rs)
			"earth":
				if sigil != null:
					sigil.rotation.y = TAU * float(I.drift_rps) * age
			"air":
				if ring != null:
					ring.rotation.y = TAU * float(I.spin_rps) * age
			"ice":
				var u := fmod(age, float(I.creep_s)) / float(I.creep_s)
				e *= lerpf(float(I.creep_low), 1.0, u)
			"telekinesis", "blades":
				if idle != null:
					var ang := TAU * float(I.get("orbit_rps", I.get("spin_rps", 0.0))) * age
					idle.position = Vector3(cos(ang) * (R - float(L.line_m) * MID), float(L.lift_m) * 2.0, sin(ang) * (R - float(L.line_m) * MID))
					idle.rotation.y = -ang
		_placeholder.scale = Vector3.ONE
		_placeholder.position = Vector3.ZERO
	elif state == "warn":
		# (the tell: white-hot, collapsing toward the trigger foot over the warning beat: the burst rises from there)
		var u := clampf(warn_t / maxf(Tuning.f("rune.warning_s"), 0.001), 0.0, 1.0)
		col = col.lerp(Color(1, 1, 1), float(L.tell_white))
		e *= float(L.tell_energy_k)
		var sc := lerpf(1.0, float(L.tell_shrink), u)
		_placeholder.scale = Vector3.ONE * sc
		var foot: Vector3 = to_local(record.get("trip_foot", global_position))
		_placeholder.position = Vector3(foot.x, 0.0, foot.z) * (1.0 - sc)
	else:
		var u2 := clampf(float(record.get("spent_t", 0.0)) / float(L.spent_s), 0.0, 1.0)
		a *= 1.0 - u2
		e *= 1.0 - u2
	_look_mat.albedo_color = Color(col.r, col.g, col.b, a)
	if _look_mat.emission_enabled:
		_look_mat.emission = col
		_look_mat.emission_energy_multiplier = e * a


## Once it has fired the glyph goes out (rune.look.spent_s): its clock, read by _process.
func _spend_look() -> void:
	record["spent_t"] = float(record.get("spent_t", 0.0)) + get_physics_process_delta_time()
	if float(record.spent_t) >= float(look().spent_s):
		_spent = true
		if _placeholder != null and is_instance_valid(_placeholder):
			_placeholder.visible = false


## Water's puddle on the floor (the wet ring of the soaked state): a dark wet disc a hair over the floor for puddle_s.
func _puddle_look() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var L := look()
	var disc := MeshInstance3D.new()
	disc.name = "Puddle"
	var cm := CylinderMesh.new()
	cm.top_radius = R
	cm.bottom_radius = R
	cm.height = float(L.thick_m)
	disc.mesh = cm
	var m := StandardMaterial3D.new()
	var pc: Array = L.puddle_rgba
	m.albedo_color = Color(pc[0], pc[1], pc[2], pc[3])
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = float(L.puddle_roughness)
	m.metallic_specular = 1.0
	disc.material_override = m
	disc.position.y = float(L.lift_m) * MID   # (between the floor and the lit glyph)
	add_child(disc)


## One standing spike, built as the burst's own spikes are (RuneFx rune.earth): small stone blocks in the earth palette, 3 cells
## wide low, 2, then 1 (wide_at), each block its own seeded shade and a little smaller than its cell (block_fill, jitter) so the
## seams show, the foot row darker, the top lighter, tilted out. Fix round 7 (the critic: the standing spikes still read as
## smooth tan props next to the burst's blocky stone): one MultiMesh of blocks, never a stack of smooth slabs.
func _spike_look(base: float, h: float, tilt: float, _params: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.rotation.x = tilt
	var E := RuneFx.dict("rune.earth")
	var shades := []
	for ref: Array in E.albedo:
		shades.append(RuneFx.pcol("earth", ref))
	var foot := RuneFx.pcol("earth", E.base)
	var fl := RuneFx.floor_cols(floor_surface)
	if not fl.is_empty():
		foot = fl[0]   # (the floor's own stone torn up, as the burst's: rune.earth floor)
		shades = fl.slice(1)
	var wa: Array = E.wide_at
	var cell := 2.0 * base / float(look().spike_cells)   # (the widest row: spike_cells blocks across the spike's foot)
	var rows := maxi(2, int(round(h / cell)))
	var sd := get_instance_id() % SEED_MOD + _spikes.size() * SEED_STRIDE
	var xf := []
	var cols := []
	for j in rows:
		var hf := float(j) / float(rows)
		var w := int(look().spike_cells) if hf < float(wa[0]) else (int(look().spike_cells) - 1 if hf < float(wa[1]) else 1)
		for bx in w:
			for bz in w:
				var hh := RuneFx._h(sd + j, bx * 4 + bz, 7)
				var sz := cell * float(E.block_fill) * (1.0 - float(E.jitter) * hh)
				if w == 1:
					sz *= lerpf(1.0, float(E.tip_k), clampf((hf - float(wa[1])) / maxf(1.0 - float(wa[1]), 0.001), 0.0, 1.0))   # (a point)
				var c: Color = foot if j == 0 else shades[int(hh * (float(shades.size()) - 0.001))]
				if j == rows - 1:
					c = Color(minf(c.r * float(E.top_k), 1.0), minf(c.g * float(E.top_k), 1.0), minf(c.b * float(E.top_k), 1.0))
				var off := Vector3((float(bx) - float(w - 1) * MID) * cell, (float(j) + MID) * cell, (float(bz) - float(w - 1) * MID) * cell)
				xf.append(Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * sz), off))
				cols.append(c)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var bm := BoxMesh.new()
	bm.size = Vector3.ONE
	mm.mesh = bm
	mm.instance_count = xf.size()
	for i in xf.size():
		mm.set_instance_transform(i, xf[i])
		mm.set_instance_color(i, cols[i])
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true   # (the palette's colours are sRGB: read as linear they wash out to pale cream)
	m.roughness = 1.0
	# (a share of the stone's mid colour as light, so the faces turned from the moon read as stone, not black placeholders)
	m.emission_enabled = true
	m.emission = shades[0]
	m.emission_energy_multiplier = float(look().spike_fill)
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = m
	root.add_child(mi)
	# (it bursts up out of the floor over spike_grow_s: the look only, the stone's body stands at once)
	root.scale = Vector3(1.0, GROW_FROM, 1.0)
	root.ready.connect(func(): root.create_tween().tween_property(root, "scale", Vector3.ONE, float(look().spike_grow_s)).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK))
	return root
