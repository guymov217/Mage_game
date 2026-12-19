class_name Knockback
extends Node
## Every hit knocks the victim back, by the spell's power and by blasts (Guy's order, CLAUDE.md; docs/tech/knockback.md).
## A spell that hits a wizard pushes his body physically: real impulses on the ragdoll parts of Wrecksmith's Fighter, never a
## teleport or a canned animation. How hard comes from the spell's momentum (HitEvent.momentum(): mass x speed, so size, speed
## and charge are already in it), the school's push (data/schools.json element.push, or HitEvent.push when the executor sets
## it: the payload's push, a reversed glyph's pull, a perfect cast), in the air (x knockback.air_k) and through the Ward
## (defense.ward_push). The push's speed of his centre of mass picks the tier (KnockbackModel.tier_for: the school's extra
## push over tier_ref_k and the jump's air_k carry him further and lift the tier at most one step, never a stagger to a
## knockdown; a point hit knocks down from hit_down_dv, a blast from tier_dv[1]):
##   rock      (< tier_dv[0])  his upper body flinches (a large point share, the head's snap, Fighter.reel's lean), feet planted
##   stagger                   + Fighter.reel: his feet go with the push for reel_s, he steps back on his own legs, the trunk
##                             leans back, the arms slack and flare, the feet slide with dust
##   knockdown (< tier_dv[2])  Fighter.fall(down_s[0]) then impulses with lift: he lands, lies, rises on Wrecksmith's own rise
##   fly       (>= tier_dv[2]) the same with down_s[1], followed in flight
## The push folds him at the hit: the higher a part the more of it, the lift on hips and trunk, the trunk pitched back.
## The caps hold on the result (_cap): pushes in one step, or on a man already flying, never add past dv_soft[2] / vy_max.
## A blast (ev.radius_m > 0) pushes every body in its radius away from its centre, falling off with distance (limbs splay).
## Telekinesis grips (lifts him off his feet, still) and then throws him as one piece: never a gust (CLAUDE.md air vs
## telekinesis). The dead and severed parts are pushed as ragdolls. A wizard knocked down or thrown is followed (one node per
## courtyard, Courtyard.build): what he flies into breaks (Breakable.struck), a wizard he lands on takes a blow and is knocked
## over, and his landing is a blunt blow (Wrecksmith's Social.landing_blow / landing_point). For 2 s after he rises from a
## knockdown (defense.cc_immunity_s) a push can move him but no further than a stagger (no juggling).
## Deterministic: no RNG, parts in f.parts order, followed wizards in the order they were pushed. Gameplay: the host decides
## it (docs/tech/knockback.md "network": the proposed NetMsg.KNOCK carries {f, P, at, tier, t}).
## Hooks: SpellHits.apply (on_hit, point hits), HitQueue.push_area (on_blast, once per wizard per blast). Nothing in apply_hit.

const ROCK := KnockbackModel.ROCK
const STAGGER := KnockbackModel.STAGGER
const DOWN := KnockbackModel.DOWN
const FLY := KnockbackModel.FLY
const TIER_NAMES := KnockbackModel.TIER_NAMES

signal pushed(f: Fighter, info: Dictionary)       ## every push of a wizard: {P, dv, tier, dir, at, blast, tk}
signal impact(f: Fighter, what: Object, J: float) ## a thrown wizard struck a prop, a wizard or the floor (what: null)

static var current: Knockback = null
## The Ward's hook (docs/tech/knockback.md 2.5): (f: Fighter, dir: Vector3) -> bool, true when the Ward he holds takes a push
## coming along `dir`. Unset (no Ward on main yet): nothing is warded. The Ward task sets it; tests may.
static var ward_check: Callable = Callable()
## Ranked play (CastContext.ranked): a perfect cast pushes more outside ranked only (push_scale).
static var ranked := false
## The Ward against a rune (docs/tech/knockback.md 2.10): (f: Fighter) -> float, how far below the horizon his view is pitched
## (degrees) while his Ward is raised, or -INF when it is not. Unset (no Ward on main yet): no Ward. The Ward task sets it; tests may.
static var rune_ward_check: Callable = Callable()
## HitEvents whose push their executor gives itself (a rune's burst: RuneTrap.rune_push): on_hit lands their blow and
## pushes nothing (instance ids; the executor adds and removes them).
static var own_push := {}

var clock := 0.0
var flights := {}     # fighter instance id -> {f, t, peak, v, struck: {}, by_tk}
var downs := {}       # fighter instance id -> the Fighter knocked down by a push (its rise starts the no-juggling guard)
var guard := {}       # fighter instance id -> clock until which a push is held to a stagger
var grips: Array = [] # {f, t, v (the throw's dv), dir, tier}
var grip_guard := {}  # fighter instance id -> clock until which he cannot be gripped again
var record: Array = []   # the last pushes (tests): {f, P, dv, tier, dir, blast, tk}
var hits: Array = []  # what thrown wizards struck (tests): {f, what, J}
var _loose_ev: Array = []   # the blasts whose loose pieces were pushed (weak: their ids), once each
var dusts: Array = []       # staggers whose feet slide with dust: {f, t, next}
var puffs := 0              # dust puffs made (tests)


static func attach(holder: Node) -> Knockback:
	var k := Knockback.new()
	k.name = "Knockback"
	holder.add_child(k)
	RuneTrap.reset()   # (a new stage: what runes left on anyone goes with the old one)
	return k


func _ready() -> void:
	current = self
	process_physics_priority = 11   # (after HitQueue's blows of the step)


func _exit_tree() -> void:
	if current == self:
		current = null


# ------------------------------------------------------------------------------------------------ the model (KnockbackModel)

static func school_k(school: String) -> float:
	return KnockbackModel.school_k(school)


static func event_k(ev: HitEvent) -> float:
	return KnockbackModel.event_k(ev)


static func push_scale(spec_push: float, perfect: bool, ranked_ := false) -> float:
	return KnockbackModel.push_scale(spec_push, perfect, ranked_)


static func hit_P(J: float, k: float, airborne := false, ward := 1.0) -> float:
	return KnockbackModel.hit_P(J, k, airborne, ward)


static func blast_P(power: float, k: float, d: float, r: float, airborne := false, ward := 1.0) -> float:
	return KnockbackModel.blast_P(power, k, d, r, airborne, ward)


static func soft_dv(dv: float) -> float:
	return KnockbackModel.soft_dv(dv)


static func tier_of(dv: float) -> int:
	return KnockbackModel.tier_of(dv)


## The Ward's share of a push along `dir` (defense.ward_push when ward_check says his Ward takes it).
static func ward_k(f: Fighter, dir: Vector3) -> float:
	if ward_check.is_valid() and bool(ward_check.call(f, dir)):
		return Tuning.f("defense.ward_push")
	return 1.0


## The Ward against a rune: judged by where the burst comes from (the glyph below), not by the way it pushes
## (docs/tech/knockback.md 2.10): defense.ward_push when his Ward is raised with his view pitched at least
## rune.ward_pitch_deg down, else 1. `pitch` NAN: asked of rune_ward_check.
static func rune_ward_k(f: Fighter, pitch := NAN) -> float:
	if is_nan(pitch):
		pitch = float(rune_ward_check.call(f)) if rune_ward_check.is_valid() else -INF
	return Tuning.f("defense.ward_push") if pitch >= Tuning.f("rune.ward_pitch_deg") else 1.0


## The mass of what is still on him (kg).
static func body_mass(f: Fighter) -> float:
	var m := 0.0
	for p: VoxelPart in f.parts:
		if is_instance_valid(p) and not p.severed:
			m += p.mass
	return m


# ------------------------------------------------------------------------------------------------ the hooks

## A point hit (SpellHits.apply, before Fighter.apply_hit): `J` N s on `part` at `at`.
static func on_hit(ev: HitEvent, f: Fighter, part: VoxelPart, J: float, at: Vector3) -> void:
	# (Not a spell: a falling column, rubble, a map trap. Those are bodies that push him by their real contact, as missiles do,
	# with Wrecksmith's own blow nudge in apply_hit: a push here would count them twice.)
	if ev.school == "" or ev.radius_m > 0.0 or f == null or not is_instance_valid(f) or part == null or not is_instance_valid(part) or J <= 0.0:
		return
	if own_push.has(ev.get_instance_id()):
		return   # (a rune's blow: its push is the rune's own, RuneTrap)
	var k := current if current != null and is_instance_valid(current) else null
	_hit(k, ev, f, part, J, at)


## A blast (HitQueue.push_area): every part of `f` pushed away from ev.point, falling off with his distance from it; and,
## once per blast, the severed parts and loose rubble in its radius (blast_loose).
static func on_blast(ev: HitEvent, f: Fighter) -> void:
	if ev.radius_m <= 0.0 or f == null or not is_instance_valid(f):
		return
	var k := current if current != null and is_instance_valid(current) else null
	_blast(k, ev, f)
	if k != null and not k._loose_ev.has(ev.get_instance_id()):
		k._loose_ev.append(ev.get_instance_id())
		if k._loose_ev.size() > 32:
			k._loose_ev.pop_front()
		blast_loose(ev)


## The severed parts (of every wizard in Combat) and loose rubble (Breakable.pieces) in a blast's radius: each by
## knockback.loose_k x the speed a wizard there would get (light things fly further), capped part_dv_max. Fixed order:
## by distance, then by position.
static func blast_loose(ev: HitEvent) -> int:
	var things := []
	if Combat.current != null and is_instance_valid(Combat.current):
		for f in Combat.current.fighters:
			if f == null or not is_instance_valid(f):
				continue
			for p: VoxelPart in (f as Fighter).parts:
				if is_instance_valid(p) and p.severed and not p.missing and p.is_inside_tree() and not p.freeze:
					things.append(p)
	for b in Breakable.pieces:
		if b is RigidBody3D and is_instance_valid(b) and (b as RigidBody3D).is_inside_tree() and not (b as RigidBody3D).freeze:
			things.append(b)
	var near := []
	for b: RigidBody3D in things:
		var d := b.global_position.distance_to(ev.point)
		if d < ev.radius_m:
			near.append([d, b])
	near.sort_custom(func(a, b):
		if a[0] != b[0]:
			return a[0] < b[0]
		var pa: Vector3 = (a[1] as Node3D).global_position
		var pb: Vector3 = (b[1] as Node3D).global_position
		return pa.x < pb.x if pa.x != pb.x else (pa.y < pb.y if pa.y != pb.y else pa.z < pb.z))
	var k := event_k(ev)
	for e: Array in near:
		var b: RigidBody3D = e[1]
		var P := blast_P(ev.momentum(), k, float(e[0]), ev.radius_m)
		var dv := minf(Tuning.f("knockback.part_dv_max"), Tuning.f("knockback.loose_k") * absf(soft_dv(P / Tuning.f("knockback.loose_ref_kg"))))
		var away := b.global_position - ev.point
		away = away.normalized() if away.length() > 0.001 else Vector3.UP
		if P < 0.0:
			away = -away
		var v := (away + Vector3.UP * Tuning.f("knockback.blast_lift")).normalized() * dv
		b.sleeping = false
		b.apply_central_impulse(v * b.mass)
	return near.size()


# ------------------------------------------------------------------------------------------------ pushes

static func _hit(k: Knockback, ev: HitEvent, f: Fighter, part: VoxelPart, J: float, at: Vector3) -> void:
	var dir := SpellHits.dir_of(ev)
	var ek := event_k(ev)
	if part.severed:
		# A severed part struck: its own push, as the body would have got it, capped (a ragdoll piece).
		var Ps := hit_P(J, ek)
		var dvs := minf(Tuning.f("knockback.part_dv_max"), absf(Ps) / maxf(1.0, body_mass(f) + part.mass))
		part.apply_central_impulse(dir * signf(Ps) * dvs * part.mass)
		return
	var airborne := f.alive and f.in_air()
	var P := hit_P(J, ek, airborne, ward_k(f, dir))
	if P < 0.0:
		dir = -dir
	var flat := Vector3(dir.x, 0.0, dir.z)
	var way := flat.normalized() if flat.length() > 0.3 else dir
	if ev.school == "telekinesis" and f.alive:
		_grip(k, f, absf(P), way, part, at)
		return
	_push(k, f, absf(P), way, Vector3.ZERO, part, at, false, ev)


static func _blast(k: Knockback, ev: HitEvent, f: Fighter) -> void:
	var tor := f.torso
	if tor == null or not is_instance_valid(tor) or tor.severed:
		return
	var a := tor.global_position - ev.point
	var d := a.length()
	if d >= ev.radius_m:
		return
	var ek := event_k(ev)
	a = a.normalized() if d > 0.001 else Vector3.UP
	if ek < 0.0:
		a = -a
	var airborne := f.alive and f.in_air()
	var P := absf(blast_P(ev.momentum(), ek, d, ev.radius_m, airborne, ward_k(f, a)))
	if P <= 0.0:
		return
	if ev.school == "telekinesis" and f.alive:
		var flat_t := Vector3(a.x, 0.0, a.z)
		_grip(k, f, P, flat_t.normalized() if flat_t.length() > 0.3 else a, null, ev.point)
		return
	_push(k, f, P, a, ev.point, null, ev.point, true, ev)


## Pushes `f` with `P` N s along `way` (unit; for a blast the body's way out from `centre`, limbs splaying from it).
## The push is his centre of mass's speed change `v` (capped as a result, _cap), dealt out over the parts so that it folds him
## at the hit (docs/tech/knockback.md 2.2): the higher a part, the more of it (knockback.height_k: the feet least, the head
## most), the arms less than their height (they trail: knockback.arm_k), the lift on the hips and trunk more than the shins
## (knockback.lift_k), every share renormalised so that the parts' momenta sum to M x v; the struck part takes its point share
## at the point (a rock's is larger: the upper body flinches), the head its snap; the trunk is pitched back about the axis
## square to the push (knockback.pitch_radps) and, standing, Fighter.reel leans it back and brings it upright again.
static func _push(k: Knockback, f: Fighter, P: float, way: Vector3, centre: Vector3, part: VoxelPart, at: Vector3, blast: bool, ev: HitEvent) -> void:
	var M := body_mass(f)
	if M <= 0.0:
		return
	var fid := f.get_instance_id()
	var airborne := f.alive and f.in_air()
	if k != null and airborne and k.flights.has(fid):
		P *= Tuning.f("knockback.flier_k")   # (already thrown and flying: a further push takes less of him)
	var dv := absf(soft_dv(P / M))
	var sk := absf(event_k(ev)) if ev != null else Tuning.f("knockback.tier_ref_k")
	var tier := KnockbackModel.tier_for(P / M, sk, airborne, not blast)
	dv = KnockbackModel.tier_cap(dv, tier, airborne)
	if k != null and tier > STAGGER and float(k.guard.get(fid, -1.0)) > k.clock:
		# No juggling (DESIGN "נעילת יריב", defense.cc_immunity_s): risen from a knockdown a moment ago, a push moves him, no
		# further than a stagger.
		tier = STAGGER
		dv = minf(dv, KnockbackModel.tier_cap(float(Tuning.arr("knockback.tier_dv")[1]) * Tuning.f("knockback.tier_edge_k"), STAGGER, airborne))
	var lifts: Array = Tuning.arr("knockback.tier_lift")
	var lift := float(lifts[tier])
	var hfrac := 1.0
	var flat := Vector3(way.x, 0.0, way.z)
	if blast:
		lift += Tuning.f("knockback.blast_lift") + maxf(0.0, way.y)   # (a blast below him throws him up)
		hfrac = flat.length()
	var hdir := flat.normalized() if flat.length() > 0.001 else Vector3.ZERO
	if not blast and flat.length() <= 0.3:
		hdir = way   # (a hit straight down or up: along it, the floor takes what goes into it)
		hfrac = 1.0
		lift = 0.0
	var v := _cap(f, hdir * dv * hfrac + Vector3.UP * dv * lift)
	var live := f.alive
	var down := live and (f.state == "down")
	if live and not down and tier >= DOWN:
		f.fall(float(Tuning.arr("knockback.down_s")[0 if tier == DOWN else 1]), true)
	elif live and f.state == "rising" and tier >= DOWN:
		f.fall(float(Tuning.arr("knockback.down_s")[0]), true)
	f.push_t = maxf(f.push_t, Tuning.f("knockback.push_hold_s"))   # (Fighter.apply_hit's own trunk nudge stays off: the push is this one)
	var turn := 0.0
	var on_point := not blast and part != null and is_instance_valid(part) and not part.severed
	var share := 0.0
	if on_point:
		share = Tuning.f("knockback.rock_point_share") if tier == ROCK else Tuning.f("knockback.point_share")
	var snap := Tuning.f("knockback.head_snap") if tier <= STAGGER and live and f.head != null and is_instance_valid(f.head) and not f.head.severed else 0.0
	var spread := Tuning.f("knockback.blast_spread") if blast else 0.0
	if not blast and ev != null and ev.school == "air":
		spread = Tuning.f("knockback.blast_spread") * Tuning.f("knockback.air_splay")   # (a gust: his limbs splay from the hit)
		centre = at
	var pmax := Tuning.f("knockback.part_dv_max")
	var vh := Vector3(v.x, 0.0, v.z)
	var vlen := v.length()
	var w := _weights(f)
	var rest := 1.0 - share - snap
	for i in w.size():
		var q: VoxelPart = w[i][0]
		var vq := vh * float(w[i][1]) + Vector3.UP * v.y * float(w[i][2])
		if spread > 0.0:
			var out := q.global_position - centre
			out = out.normalized() if out.length() > 0.001 else Vector3.UP
			vq = vq * (1.0 - spread) + out * vlen * spread
		q.apply_central_impulse(vq * q.mass * rest)
	if snap > 0.0:
		f.head.apply_central_impulse(vh * M * snap)   # (the head snaps with the hit)
	if share > 0.0:
		# The share at the hit point turns him (a hit high on the shoulder): the struck part takes it at the point, held to
		# what a part may take.
		# (On a limb it goes into the trunk at the point, the lever from the trunk's middle: the shoulder hit turns the man,
		# not only the arm on its joint. The head takes its own: it snaps.)
		var on := part if part == f.head or part == f.torso else f.torso
		var Jp := v * M * share
		var cap := pmax * on.mass
		if Jp.length() > cap:
			Jp = Jp * (cap / Jp.length())
		on.apply_impulse(Jp, at - on.global_position)
		# How far it turns him about the vertical (the trunk's own inertia), for his balance to give and take back (reel).
		var st := PhysicsServer3D.body_get_direct_state(on.get_rid())
		if st != null:
			var dw: Vector3 = st.inverse_inertia_tensor * (at - on.global_position).cross(Jp)
			turn = clampf(dw.y * Tuning.f("knockback.reel_s") * 0.5, -Tuning.f("knockback.turn_max_rad"), Tuning.f("knockback.turn_max_rad"))
	# The trunk pitches back about the axis square to the push (the chest goes with it, the legs are swept under him).
	var axis := Vector3.UP.cross(vh.normalized()) if vh.length() > 0.05 else Vector3.ZERO
	if axis.length() > 0.5 and f.torso != null and is_instance_valid(f.torso) and not f.torso.severed:
		var pr := float(Tuning.arr("knockback.pitch_radps")[tier]) * minf(1.0, vh.length() / maxf(0.001, dv))
		_spin(f.torso, axis.normalized() * pr)
	var wt := f.torso.angular_velocity
	var wmax := Tuning.f("knockback.turn_max_radps")
	if wt.length() > wmax and tier <= STAGGER:
		f.torso.angular_velocity = wt * (wmax / wt.length())
	if live and not down and f.state == "stand" and tier <= STAGGER:
		f.jolt_t = f.time
		var tilts: Array = Tuning.arr("knockback.tilt_deg")
		var tilt := axis.normalized() * deg_to_rad(float(tilts[tier])) if axis.length() > 0.5 else Vector3.ZERO
		if tier == ROCK:
			# A rock: his hips go with it a moment, his feet planted, his upper body flinches back and comes upright again.
			f.reel(vh, Tuning.f("knockback.rock_reel_s"), turn, tilt, Tuning.f("knockback.tilt_s"))
		else:
			# His feet go with the push for reel_s: he steps back on his own legs (Fighter.reel), the planted feet let off; his
			# trunk leans back, his head snaps, his arms go slack and trail.
			f.reel(vh, Tuning.f("knockback.reel_s"), turn, tilt, Tuning.f("knockback.tilt_s"))
			for side in f.feet:
				if f.feet[side] != null:
					f.feet[side].swing = true
			var sl: Array = Tuning.arr("knockback.arm_slack")
			f.slack_arms(Tuning.f("knockback.reel_s"), float(sl[2]), float(sl[0]))
			_flare(f, vh.normalized())
			if k != null:
				k.dusts.append({"f": f, "t": Tuning.f("knockback.reel_s"), "next": 0.0})
	if live and tier >= DOWN:
		var sl2: Array = Tuning.arr("knockback.arm_slack")
		f.slack_arms(float(sl2[1]), float(sl2[2]), float(sl2[0]))
		for q: VoxelPart in f.parts:
			if is_instance_valid(q) and not q.severed:
				q.continuous_cd = true   # (thrown, no part of him goes through a wall: the arena's bound stops him)
	var info := {"P": snappedf(P, 0.01), "dv": snappedf(dv, 0.001), "tier": tier, "dir": v.normalized(), "at": at, "blast": blast, "tk": false, "turn": snappedf(turn, 0.001),
		"school": ev.school if ev != null else "", "v": v}
	_sound(f, tier, at)
	if k != null:
		k._note(f, info, tier >= DOWN and live)
	elif live and tier >= DOWN:
		f.thrown_t = maxf(f.thrown_t, Tuning.f("knockback.flight_s"))


# ------------------------------------------------------------------------------------------------ runes (2.10)

## A rune's push on `f` (docs/tech/knockback.md 2.10; RuneTrap): `P` N s (rune_ward_k and air_k already in it) along `way`
## (unit, in the floor plane; zero for straight up or down) at `lift` (the sine of its elevation: up dv x lift, along the
## floor dv x sqrt(1 - lift^2); it replaces tier_lift). `zone`: the parts it lands on (the dir's `at`), which take
## `share` of it on top of their own (the rest on every part by mass: a push at the soles sweeps the feet, at the head snaps
## it back); `splay` > 0 sends each part that much out from `centre` (air: the limbs splay). `vy_cap`: the most upward speed
## of his trunk after it (knockback.vy_max; rune.air_vy_max for air alone). `frac` < 1: only that much of the impulses now
## (a push spread over push_s: the plan is made once, with frac 0, then applied tick by tick with rune_push_part).
## Returns the plan {P, dv, tier, v, zone, share, splay, centre, school}: tier effects (fall, reel, followed flight) are
## done here, once, as _push does them; the no-juggling guard holds it to a stagger.
static func rune_push(f: Fighter, P: float, way: Vector3, lift: float, zone: Array, share: float, vy_cap: float, school: String, frac := 1.0, splay := 0.0, centre := Vector3.ZERO, reel_way := Vector3.ZERO) -> Dictionary:
	var k := current if current != null and is_instance_valid(current) else null
	var M := body_mass(f)
	if M <= 0.0 or f.torso == null or not is_instance_valid(f.torso):
		return {}
	var dv := absf(soft_dv(absf(P) / M))
	# (a rune's tier is its own push's, k and all: DESIGN asks the runes' tiers of their k, so knockback.tier_ref_k, which holds
	# a school's extra push under a stagger for bolts, does not apply; a stagger is still held to knockback.stagger_dv_max)
	var tier := tier_of(dv)
	dv = KnockbackModel.tier_cap(dv, tier)
	var fid := f.get_instance_id()
	if k != null and tier > STAGGER and float(k.guard.get(fid, -1.0)) > k.clock:
		tier = STAGGER
		dv = minf(dv, KnockbackModel.tier_cap(float(Tuning.arr("knockback.tier_dv")[1]) * Tuning.f("knockback.tier_edge_k"), STAGGER))
	var flat := Vector3(way.x, 0.0, way.z)
	flat = flat.normalized() if flat.length() > 0.001 else Vector3.ZERO
	var l := clampf(lift, -1.0, 1.0)
	var v := flat * dv * sqrt(1.0 - l * l) + Vector3.UP * dv * l
	if v.y > 0.0:
		var now := maxf(0.0, f.torso.linear_velocity.y)
		v.y = clampf(vy_cap - now, 0.0, v.y)
	var live := f.alive
	if live and f.state != "down" and tier >= DOWN:
		f.fall(float(Tuning.arr("knockback.down_s")[0 if tier == DOWN else 1]), true)
	elif live and f.state == "rising" and tier >= DOWN:
		f.fall(float(Tuning.arr("knockback.down_s")[0]), true)
	f.push_t = maxf(f.push_t, Tuning.f("knockback.push_hold_s"))
	var reel_later := Vector3.ZERO
	if live and f.state == "stand":
		f.jolt_t = f.time
		# (a straight-up or straight-down push has no way across the floor: he steps where the rune gives him, reel_way)
		var rv := Vector3(v.x, 0.0, v.z)
		var later := false
		if rv.length() < 0.001 and reel_way.length() > 0.001:
			rv = Vector3(reel_way.x, 0.0, reel_way.z).normalized() * dv
			later = frac <= 0.0   # (a column spread over push_s: he steps out of it when it has lifted him, RuneTrap)
		if later:
			pass
		elif tier == ROCK:
			f.reel(rv, Tuning.f("knockback.rock_reel_s"))
		elif tier == STAGGER:
			f.reel(rv, Tuning.f("knockback.reel_s"))
			for side in f.feet:
				if f.feet[side] != null:
					f.feet[side].swing = true
		if later and tier <= STAGGER:
			reel_later = rv
	if live and tier >= DOWN:
		f.torso.continuous_cd = true
	var plan := {"P": snappedf(absf(P), 0.01), "dv": snappedf(dv, 0.001), "tier": tier, "v": v, "zone": zone, "share": share, "splay": splay,
		"centre": centre, "school": school, "reel_later": reel_later}
	var info := {"P": plan.P, "dv": plan.dv, "tier": tier, "dir": v.normalized() if v.length() > 0.0001 else Vector3.ZERO, "at": f.torso.global_position,
		"blast": false, "tk": false, "rune": true, "school": school}
	if k != null:
		k._note(f, info, tier >= DOWN and live)
	elif live and tier >= DOWN:
		f.thrown_t = maxf(f.thrown_t, Tuning.f("knockback.flight_s"))
	if frac > 0.0:
		rune_push_part(f, plan, frac)
	return plan


## `frac` of a rune push's impulses (rune_push's plan): every live part by mass, its zone `share` more, splayed from the
## centre by `splay`, each part held to knockback.part_dv_max.
static func rune_push_part(f: Fighter, plan: Dictionary, frac: float) -> void:
	if plan.is_empty() or f == null or not is_instance_valid(f):
		return
	var v: Vector3 = plan.v
	var share := float(plan.share)
	var zone: Array = plan.zone
	var M := body_mass(f)
	var mz := 0.0
	for q in zone:
		if is_instance_valid(q) and not (q as VoxelPart).severed:
			mz += (q as VoxelPart).mass
	if mz <= 0.0:
		share = 0.0
	var pmax := Tuning.f("knockback.part_dv_max")
	var splay := float(plan.splay)
	var vlen := v.length()
	for q: VoxelPart in f.parts:
		if not is_instance_valid(q) or q.severed:
			continue
		var vq := v * (1.0 - share)
		if share > 0.0 and zone.has(q):
			vq += v * share * M / mz
		if splay > 0.0:
			var out := q.global_position - (plan.centre as Vector3)
			out.y = maxf(out.y, 0.0)
			out = out.normalized() if out.length() > 0.001 else Vector3.UP
			vq = vq * (1.0 - splay) + out * vlen * splay
		if vq.length() > pmax:
			vq = vq * (pmax / vq.length())
		q.apply_central_impulse(vq * q.mass * frac)


## The parts' shares of a push: [[part, horizontal factor, lift factor]], live parts in f.parts order, each factor
## renormalised so that sum(m x factor) = the live mass (the push's total momentum is kept). By height between his lowest
## and highest part (lying, the same for all).
static func _weights(f: Fighter) -> Array:
	var live := []
	var ylo := INF
	var yhi := -INF
	for q: VoxelPart in f.parts:
		if is_instance_valid(q) and not q.severed:
			live.append(q)
			ylo = minf(ylo, q.global_position.y)
			yhi = maxf(yhi, q.global_position.y)
	var hk: Array = Tuning.arr("knockback.height_k")
	var lk: Array = Tuning.arr("knockback.lift_k")
	var armk := Tuning.f("knockback.arm_k")
	var arms := []
	for side in f.arm:
		var a: Dictionary = f.arm[side]
		arms.append(a.get("upper"))
		arms.append(a.get("fore"))
	var span := yhi - ylo
	var out := []
	var sh := 0.0
	var sv := 0.0
	var m := 0.0
	for q: VoxelPart in live:
		var t := clampf((q.global_position.y - ylo) / span, 0.0, 1.0) if span > 0.6 * f.S else 0.5
		var fh := lerpf(float(hk[0]), float(hk[1]), t)
		if arms.has(q):
			fh *= armk
		var fv := lerpf(float(lk[0]), float(lk[1]), clampf(1.0 - absf(t - 0.55) / 0.45, 0.0, 1.0))
		out.append([q, fh, fv])
		sh += q.mass * fh
		sv += q.mass * fv
		m += q.mass
	for e: Array in out:
		e[1] = float(e[1]) * m / maxf(sh, 1e-6)
		e[2] = float(e[2]) * m / maxf(sv, 1e-6)
	return out


## Adds `dw` (rad/s, world) to `b`'s spin by a torque impulse through its own inertia.
static func _spin(b: RigidBody3D, dw: Vector3) -> void:
	var st := PhysicsServer3D.body_get_direct_state(b.get_rid())
	if st == null:
		return
	var inv: Basis = st.inverse_inertia_tensor
	if absf(inv.determinant()) < 1e-12:
		return
	b.apply_torque_impulse(inv.inverse() * dw)


## A stagger: the forearms flare out sideways from the push a moment (each away from his middle, square to the push: they
## cancel), the arms slack behind it (Fighter.slack_arms).
static func _flare(f: Fighter, hdir: Vector3) -> void:
	var fl := Tuning.f("knockback.arm_flare_mps")
	for side in f.arm:
		var fo: VoxelPart = (f.arm[side] as Dictionary).get("fore")
		if fo == null or not is_instance_valid(fo) or fo.severed:
			continue
		var off := fo.global_position - f.torso.global_position
		off = Vector3(off.x, 0.0, off.z)
		off -= hdir * off.dot(hdir)
		if off.length() > 0.02:
			fo.apply_central_impulse(off.normalized() * fl * fo.mass)


## The result capped, not each push (several in one step, or more on a man already flying, never add past the caps): his
## centre of mass's speed now (the parts' momenta, plus what pushes have added this physics frame and the step has not yet
## integrated) plus `v` is held to dv_soft[2] across the ground and vy_max up; and what pushes have added to him lately (a
## sum that fades with knockback.cap_window_s, the time constant) leaves only dv_soft[2] less it for the next (bolts every
## few steps on a man pinned to a wall do not drive him through it or up it). Returns what may be added.
static var _added := {}   # fighter instance id -> [physics frame, Vector3 added that frame, |dv| added lately (fading)]
static func _cap(f: Fighter, v: Vector3) -> Vector3:
	var fid := f.get_instance_id()
	var frame := Engine.get_physics_frames()
	var rec: Array = _added.get(fid, [frame, Vector3.ZERO, 0.0])
	var added: Vector3 = rec[1] if int(rec[0]) == frame else Vector3.ZERO
	var lately := float(rec[2]) * exp(-float(frame - int(rec[0])) / (Tuning.f("knockback.cap_window_s") * Engine.physics_ticks_per_second))
	var now := com_velocity(f) + added
	var cap_h := float(Tuning.arr("knockback.dv_soft")[2])
	var h_now := Vector2(now.x, now.z)
	var h_new := h_now + Vector2(v.x, v.z)
	var lim := maxf(cap_h, h_now.length())
	if h_new.length() > lim:
		h_new = h_new * (lim / h_new.length())
	var dh := h_new - h_now
	var vy := v.y
	if vy > 0.0:
		vy = clampf(Tuning.f("knockback.vy_max") - maxf(0.0, now.y), 0.0, vy)
	var out := Vector3(dh.x, vy, dh.y)
	var room := maxf(0.0, cap_h - lately)
	if out.length() > room:
		out = out * (room / out.length())
	if _added.size() > 64:
		for key in _added.keys():
			if frame - int((_added[key] as Array)[0]) > 1200:
				_added.erase(key)
	_added[fid] = [frame, added + out, lately + out.length()]
	return out


## His centre of mass's velocity (the live parts' momenta over their mass).
static func com_velocity(f: Fighter) -> Vector3:
	var p := Vector3.ZERO
	var m := 0.0
	for q: VoxelPart in f.parts:
		if is_instance_valid(q) and not q.severed:
			p += q.linear_velocity * q.mass
			m += q.mass
	return p / m if m > 0.0 else Vector3.ZERO


## The push's sound at the hit (Wrecksmith's body blow: Sfx "thump"; a throw "thud"), louder by tier.
static func _sound(f: Fighter, tier: int, at: Vector3) -> void:
	var g: Array = Tuning.arr("knockback.sound_gain")
	Sfx.play("thud" if tier >= DOWN else "thump", at if at != Vector3.ZERO else f.torso.global_position, float(g[tier]))


func _note(f: Fighter, info: Dictionary, follow: bool) -> void:
	var fid := f.get_instance_id()
	record.append(info.merged({"f": f}))
	if record.size() > 64:
		record.pop_front()
	if follow:
		f.thrown_t = maxf(f.thrown_t, Tuning.f("knockback.flight_s"))
		var fl: Dictionary = flights.get(fid, {})
		if fl.is_empty():
			flights[fid] = {"f": f, "t": Tuning.f("knockback.flight_s"), "peak": 0.0, "v": Vector3.ZERO, "struck": {}, "dv": float(info.dv), "tamed": {}}
		else:
			fl.t = Tuning.f("knockback.flight_s")
			fl.dv = maxf(float(fl.get("dv", 0.0)), float(info.dv))
		downs[fid] = f
	pushed.emit(f, info)


# ------------------------------------------------------------------------------------------------ telekinesis

## Telekinesis grips, then throws (CLAUDE.md: never like air): every live part is driven to one common velocity up at
## tk_float_mps for tk_grip_s (lifted off his feet, held still, his spin stopped), then the whole of him gets the throw's
## speed along `way`, as one piece (no point share, no splay). Gripped a moment ago (defense.cc_immunity_s): the throw alone.
static func _grip(k: Knockback, f: Fighter, P: float, way: Vector3, part: VoxelPart, at: Vector3) -> void:
	var M := body_mass(f)
	if M <= 0.0:
		return
	var fid := f.get_instance_id()
	var dv := absf(soft_dv(P / M))
	var airborne := f.alive and f.in_air()
	var tier := KnockbackModel.tier_for(P / M, school_k("telekinesis"), airborne, true)
	dv = KnockbackModel.tier_cap(dv, tier, airborne)
	if k != null and tier > STAGGER and float(k.guard.get(fid, -1.0)) > k.clock:
		tier = STAGGER
		dv = minf(dv, KnockbackModel.tier_cap(float(Tuning.arr("knockback.tier_dv")[1]) * Tuning.f("knockback.tier_edge_k"), STAGGER, airborne))
	var flat := Vector3(way.x, 0.0, way.z)
	var hdir := flat.normalized() if flat.length() > 0.001 else way
	var v := hdir * dv + Vector3.UP * dv * float(Tuning.arr("knockback.tier_lift")[tier])
	f.push_t = maxf(f.push_t, Tuning.f("knockback.push_hold_s"))
	var info := {"P": snappedf(P, 0.01), "dv": snappedf(dv, 0.001), "tier": tier, "dir": v.normalized(), "at": at, "blast": false, "tk": true, "school": "telekinesis"}
	var can_grip := k != null and float(k.grip_guard.get(fid, -1.0)) <= k.clock
	if can_grip:
		var dn: Array = Tuning.arr("knockback.down_s")
		f.fall(Tuning.f("knockback.tk_grip_s") + float(dn[0 if tier <= DOWN else 1]), true)
		k.grips.append({"f": f, "t": Tuning.f("knockback.tk_grip_s"), "v": v, "tier": tier})
		k.grip_guard[fid] = k.clock + Tuning.f("knockback.tk_grip_s") + Tuning.f("defense.cc_immunity_s")
		k.record.append(info.merged({"f": f, "grip": true}))
		k.pushed.emit(f, info.merged({"grip": true}))
		return
	_throw(k, f, v, info)


## The throw that ends a grip: every live part's velocity goes to the grip's own plus `v`, the same for all (one piece).
static func _throw(k: Knockback, f: Fighter, v: Vector3, info: Dictionary) -> void:
	var tier: int = info.tier
	if f.alive and f.state == "stand" and tier >= DOWN:
		f.fall(float(Tuning.arr("knockback.down_s")[0 if tier == DOWN else 1]), true)
	v = _cap(f, v)   # (on top of the grip's own lift: the caps hold on the result)
	for q: VoxelPart in f.parts:
		if is_instance_valid(q) and not q.severed:
			q.apply_central_impulse(v * q.mass)
			q.continuous_cd = true
	f.push_t = maxf(f.push_t, Tuning.f("knockback.push_hold_s"))
	if f.alive and f.state == "stand" and tier == STAGGER:
		f.reel(Vector3(v.x, 0.0, v.z), Tuning.f("knockback.reel_s"))
	_sound(f, tier, f.torso.global_position)
	if k != null:
		k._note(f, info, f.alive and (tier >= DOWN or f.state == "down"))


func _grips(dt: float) -> void:
	if grips.is_empty():
		return
	var keep := []
	var up := Vector3.UP * Tuning.f("knockback.tk_float_mps")
	for g: Dictionary in grips:
		var fo: Variant = g.f
		if not is_instance_valid(fo) or (fo as Fighter).torso == null or not is_instance_valid((fo as Fighter).torso):
			continue
		var f: Fighter = fo
		g.t = float(g.t) - dt
		if float(g.t) <= 0.0:
			_throw(self, f, g.v, {"P": 0.0, "dv": (g.v as Vector3).length(), "tier": g.tier, "dir": (g.v as Vector3).normalized(), "at": f.torso.global_position, "blast": false, "tk": true, "school": "telekinesis"})
			continue
		# Held: each part's velocity drawn to the one common lift (impulses: the grip holds his weight and stills him).
		var rate := minf(1.0, dt * 14.0)
		for q: VoxelPart in f.parts:
			if not is_instance_valid(q) or q.severed:
				continue
			var fix := (up - q.linear_velocity) * rate + Vector3.UP * f.gravity * dt
			q.apply_central_impulse(fix * q.mass)
			q.apply_torque_impulse(-q.angular_velocity * rate * 0.02 * q.mass)
		keep.append(g)
	grips = keep


func gripped(f: Fighter) -> bool:
	return grips.any(func(g): return is_same(g.f, f))


# ------------------------------------------------------------------------------------------------ flights

func _physics_process(dt: float) -> void:
	clock += dt
	_grips(dt)
	_flights(dt)
	_guards()
	_dusts(dt)


## A stagger's feet slide with dust (bible 6.4: "the feet slide with dust"): a puff at each foot every dust_every_s while
## he reels (Stone.dust_at's floor dust, drawing only: nothing here feeds back into physics).
func _dusts(dt: float) -> void:
	if dusts.is_empty():
		return
	var keep := []
	for d: Dictionary in dusts:
		var fo: Variant = d.f
		if not is_instance_valid(fo):
			continue
		var f: Fighter = fo
		d.t = float(d.t) - dt
		d.next = float(d.next) - dt
		if float(d.next) <= 0.0:
			d.next = Tuning.f("knockback.dust_every_s")
			for nm in ["shinL", "shinR"]:
				var sh: VoxelPart = f.by_name.get(nm)
				if sh != null and is_instance_valid(sh) and not sh.severed and sh.global_position.y < 0.6 * f.S:
					puffs += 1
					_puff(Vector3(sh.global_position.x, 0.03, sh.global_position.z))
		if float(d.t) > 0.0:
			keep.append(d)
	dusts = keep


static func _puff(p: Vector3) -> void:
	var fx_ = Fx.current
	if fx_ == null or fx_.headless:
		return
	var c: Array = Tuning.arr("knockback.dust_rgba")
	fx_.burst("dust", p, Tuning.i("knockback.dust_n"), Vector3.UP, 0.35, Color(float(c[0]), float(c[1]), float(c[2]), float(c[3])))


## A wizard knocked down or thrown, followed for flight_s: what he flies into breaks, a wizard he meets is struck and
## knocked over, his landing is a blow (Social.landing_blow / landing_point, as a man thrown in Wrecksmith).
func _flights(dt: float) -> void:
	if flights.is_empty():
		return
	for fid in flights.keys():
		var fl: Dictionary = flights[fid]
		var fo: Variant = fl.f
		if not is_instance_valid(fo) or (fo as Fighter).torso == null or not is_instance_valid((fo as Fighter).torso) or (fo as Fighter).torso.severed:
			flights.erase(fid)
			continue
		var f: Fighter = fo
		fl.t = float(fl.t) - dt
		var tor := f.torso
		var vel := tor.linear_velocity
		var speed := vel.length()
		var peak := float(fl.peak)
		var before: Vector3 = fl.v
		if speed > 3.5:
			_strike_props(f, fl, vel, before)
			_strike_wizards(f, fl, vel)
		fl.peak = maxf(peak, speed)
		if float(fl.peak) >= Tuning.f("knockback.impact_min_mps") and speed < float(fl.peak) * 0.5 and not fl.has("landed"):
			fl.landed = true
			_land(f, float(fl.peak) - speed, before)
		if speed > 1.0:
			fl.v = vel
		_tame_loose(f, fl)
		if float(fl.t) <= 0.0:
			for q: VoxelPart in f.parts:
				if is_instance_valid(q):
					q.continuous_cd = false
			flights.erase(fid)


## What comes off a thrown wizard as he goes (his hat, plates, chips: Wrecksmith's plate rule, Chunk.spawn, which gives a
## piece its part's speed and more) is held to loose_cap[0] x his push across the ground and loose_cap[1] up: it falls near
## him, it does not sail off over the torches. Pieces within 1.5 m of his trunk, each once.
func _tame_loose(f: Fighter, fl: Dictionary) -> void:
	if Chunk.all.is_empty():
		return
	var lc: Array = Tuning.arr("knockback.loose_cap")
	var hmax := maxf(1.0, float(lc[0]) * float(fl.get("dv", 0.0)))
	var tamed: Dictionary = fl.tamed
	var c0 := f.torso.global_position
	for ch in Chunk.all:
		if not (ch is RigidBody3D) or not is_instance_valid(ch) or tamed.has((ch as Object).get_instance_id()):
			continue
		var b := ch as RigidBody3D
		if b.global_position.distance_to(c0) > 1.5 * f.S:
			continue
		tamed[b.get_instance_id()] = true
		var v := b.linear_velocity
		var h := Vector2(v.x, v.z)
		if h.length() > hmax:
			h = h * (hmax / h.length())
		b.linear_velocity = Vector3(h.x, minf(v.y, float(lc[1])), h.y)


func _strike_props(f: Fighter, fl: Dictionary, vel: Vector3, before: Vector3) -> void:
	# (About his trunk and his head, ahead along his flight: pitched back, his head and shoulders lead into what he meets.)
	var space := f.torso.get_world_3d().direct_space_state
	var ahead := vel * (1.0 / float(Engine.physics_ticks_per_second)) * 2.0
	var found := []
	for pr in [[f.torso, 0.45], [f.head, 0.3]]:
		var pt: VoxelPart = pr[0]
		if pt == null or not is_instance_valid(pt) or pt.severed:
			continue
		var sph := SphereShape3D.new()
		sph.radius = float(pr[1]) * f.S
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = sph
		q.collision_mask = VoxelPart.LAYER_WORLD
		q.transform = Transform3D(Basis.IDENTITY, pt.global_position + ahead)
		found.append_array(space.intersect_shape(q, 8))
	var M := body_mass(f)
	var sp := maxf(vel.length(), before.length())
	for r: Dictionary in found:
		var b = r.get("collider")
		if not (b is Breakable) or (b as Breakable).broken or (fl.struck as Dictionary).has((b as Breakable).get_instance_id()):
			continue
		(fl.struck as Dictionary)[(b as Breakable).get_instance_id()] = true
		var J := Tuning.f("knockback.impact_J_k") * M * sp
		var at := f.torso.global_position + vel.normalized() * 0.3 * f.S
		(b as Breakable).struck(at, J, vel.normalized())
		hits.append({"f": f, "what": b, "J": J, "id": (b as Breakable).get_instance_id(), "prop": true})
		impact.emit(f, b, J)


func _strike_wizards(f: Fighter, fl: Dictionary, vel: Vector3) -> void:
	# (What of another man his trunk meets this step or the next: a sphere about it, ahead along his flight.)
	var space := f.torso.get_world_3d().direct_space_state
	var sph := SphereShape3D.new()
	sph.radius = 0.4 * f.S
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = sph
	q.collision_mask = VoxelPart.LAYER_BODY
	q.transform = Transform3D(Basis.IDENTITY, f.torso.global_position + vel * (2.0 / float(Engine.physics_ticks_per_second)))
	var met := []
	for r: Dictionary in space.intersect_shape(q, 16):
		var p = r.get("collider")
		if not (p is VoxelPart) or not is_instance_valid((p as VoxelPart).fighter) or (p as VoxelPart).fighter == f:
			continue
		var of = (p as VoxelPart).fighter
		if not (of is Fighter) or not (of as Fighter).alive or (fl.struck as Dictionary).has(of.get_instance_id()) or met.has(of):
			continue
		met.append(of)
	met.sort_custom(func(a, b): return (a as Fighter).slot < (b as Fighter).slot)
	var sp := vel.length()
	for of: Fighter in met:
		(fl.struck as Dictionary)[of.get_instance_id()] = true
		var bh: Array = Tuning.arr("knockback.body_hit")
		var J := minf(float(bh[1]), float(bh[0]) * sp)
		var dir := vel.normalized()
		of.apply_hit(of.torso, {"impulse": J, "type": "blunt", "hardness": 0.5, "sharpness": 0.0, "point": of.torso.global_position, "dir": dir, "nosever": true})
		# The bodies meet: a man flying into another takes him off his feet (Wrecksmith's flying_hits), and half his momentum
		# goes into him (an inelastic meeting of two men), through the same push.
		if of.state == "stand" or of.state == "rising":
			of.fall(float(Tuning.arr("knockback.down_s")[0]), true)
			downs[of.get_instance_id()] = of
		_push(self, of, 0.5 * body_mass(f) * sp, dir, Vector3.ZERO, null, of.torso.global_position, false, null)
		hits.append({"f": f, "what": of, "J": J})
		Sfx.play("thud", of.torso.global_position, clampf(J / 40.0, 0.3, 1.0))   # (two bodies meet)
		impact.emit(f, of, J)


func _land(f: Fighter, drop: float, pv: Vector3) -> void:
	if not f.alive:
		return
	var J := Social.landing_blow(drop)
	var dir: Vector3 = -pv.normalized() if pv.length_squared() > 1e-4 else Vector3.DOWN
	for pk in [[f.torso, 1.0], [f.head, 0.45]]:
		var part: VoxelPart = pk[0]
		if part == null or not is_instance_valid(part) or part.severed or not f.alive:
			continue
		var point := Social.landing_point(part, dir)
		f.apply_hit(part, {"impulse": J * float(pk[1]), "type": "blunt", "hardness": 0.6, "sharpness": 0.0, "point": point, "dir": dir, "nosever": true})
	hits.append({"f": f, "what": null, "J": J})
	Sfx.play("thud", f.torso.global_position, clampf(J / 40.0, 0.3, 1.0))   # (the landing)
	impact.emit(f, null, J)


## The no-juggling guard: a wizard knocked down by a push and up again is held to a stagger for defense.cc_immunity_s.
func _guards() -> void:
	if downs.is_empty():
		return
	for fid in downs.keys():
		var fo: Variant = downs[fid]
		if not is_instance_valid(fo) or not (fo as Fighter).alive:
			downs.erase(fid)
			continue
		var f: Fighter = fo
		if f.state == "stand" and not flights.has(fid) and not gripped(f):
			guard[fid] = clock + Tuning.f("defense.cc_immunity_s")
			downs.erase(fid)
