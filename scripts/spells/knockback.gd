class_name Knockback
extends Node
## Every hit knocks the victim back, by the spell's power and by blasts (Guy's order, CLAUDE.md; docs/tech/knockback.md).
## A spell that hits a wizard pushes his body physically: real impulses on the ragdoll parts of Wrecksmith's Fighter, never a
## teleport or a canned animation. How hard comes from the spell's momentum (HitEvent.momentum(): mass x speed, so size, speed
## and charge are already in it), the school's push (data/schools.json element.push, or the event's own when the executor sets
## it with KnockbackModel.set_push: the payload's push, a reversed glyph's pull, a perfect cast), in the air (x knockback.air_k) and through the Ward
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
## Telekinesis grips and then throws as one piece, never a gust (CLAUDE.md air vs telekinesis): a knockdown or a throw lifts
## him off his feet and holds him still first; a smaller push holds him a moment with his feet on the floor and moves him at
## its own tier, never felling him; a corpse or a severed part is lifted, held and thrown the same way (ammunition). The dead
## and severed parts are otherwise pushed as ragdolls. A wizard knocked down or thrown is followed (one node per courtyard,
## Courtyard.build): what he flies into breaks (Breakable.struck), a wizard he lands on takes a blow and is knocked over, his
## legs trail his trunk and he skids where he lands, and his landing is a blunt blow (Wrecksmith's Social.landing_blow /
## landing_point). No juggling (DESIGN "נעילת יריב", defense.cc_immunity_s): from the moment a push or a grip takes him off
## his feet (or grips him) until 2 s after he stands again, down and rising included, a push moves him but no further than a
## stagger and never fells him again (guarded); a grip cannot take him again until then.
## Deterministic: no RNG, parts in f.parts order, followed wizards in the order they were pushed. Gameplay: the host decides
## it (docs/tech/knockback.md "network": the proposed NetMsg.KNOCK carries {f, P, at, tier, t}).
## Hooks: SpellHits.apply (on_hit, point hits only), HitQueue.push_area
## (on_blast, once per wizard per blast: area events must go through push_area, on_hit pushes nothing for them). Fighter:
## reel, slack_arms, keep_feet_t (a warded push's blow does not fell him); nothing in apply_hit.

const ROCK := KnockbackModel.ROCK
const STAGGER := KnockbackModel.STAGGER
const DOWN := KnockbackModel.DOWN
const FLY := KnockbackModel.FLY
const TIER_NAMES := KnockbackModel.TIER_NAMES
const HEAD_SHARE := 0.45   # what the head takes of the landing blow on the trunk

const PartyThrow := preload("res://scripts/duel/party_throw.gd")
const GripFx := preload("res://scripts/ordan/vfx/grip_fx.gd")
const PartyRise := preload("res://scripts/duel/party_rise.gd")
const CrashWounds := preload("res://scripts/spells/crash_wounds.gd")
const PartySmash := preload("res://scripts/duel/party_smash.gd")   # (the aimed throw of the social rooms, and nothing else)
const MapThings := preload("res://scripts/ordan/maps/map_things.gd")
signal wall_slam(at: Vector3, normal: Vector3, speed: float)
signal saw_stars(slot: int)           ## and it was his head or his shoulders (PartyThrow.on_the_head)
signal slammed(f: Fighter, hit: Dictionary, thrower: int)   ## the same slam for the referee: who met which wall (PartyThrow.contact), thrown by which seat
signal smashed(what: String, at: Vector3, dir: Vector3, mps: float)   # an aimed throw of the social rooms: what PartySmash.show draws here and on every guest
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
## The Ward's one owner (docs/tech/duel_core.md R8): (f: Fighter, cost: float, at: Vector3, school: String) -> float, the
## durability left after a spell met his pane (-1: no Ward up, the spell meets him). Unset: the spell paths keep their own
## (the trials, the VFX lab). DuelWard.install_hooks sets it.
static var ward_take: Callable = Callable()
## The dash (docs/tech/duel_core.md R3): (f: Fighter) -> bool, true while the manually aimed spells (a bolt's sweep, a beam's
## contact) pass through him; areas, blasts, debris and falls never ask. Unset: never. DuelWard.install_hooks sets it.
static var dodge_check: Callable = Callable()
## HitEvents whose push their executor gives itself (a rune's burst: RuneTrap.rune_push): on_hit lands their blow and
## pushes nothing (instance ids; the executor adds and removes them).
static var own_push := {}

var clock := 0.0
var flights := {}     # fighter instance id -> {f, t, peak, v, struck: {}, by_tk}
var downs := {}       # fighter instance id -> the Fighter knocked down by a push (its rise starts the no-juggling guard)
var risers := {}      # fighter instance id -> PartyRise: a man an aimed throw put down, followed until he is up (social rooms)
var guard := {}       # fighter instance id -> clock until which a push is held to a stagger
var grips: Array = [] # {f, t, v (the throw's dv), tier, mode: "lift" | "hold" (feet down) | "dead", parts}
var grip_guard := {}  # fighter instance id -> clock until which he cannot be gripped again (INF: until he stands, then cc_immunity_s)
var skids: Array = [] # landed throws sliding on: {f, t, T, dir, v}
var hats: Array = []  # hats watched after a push: {hat (WizardHat), t, h, up}
var _pvy := {}        # part instance id -> [the physics frame, the upward speed a push gave it then] (not yet in its velocity)
var _ward_st := {}    # fighter instance id -> [his stagger before a warded blow, the frame]: the blow's own stagger is halved
var record: Array = []   # the last pushes (tests): {f, P, dv, tier, dir, blast, tk}
var hits: Array = []  # what thrown wizards struck (tests): {f, what, J}
var _loose_ev: Array = []   # the blasts whose loose pieces were pushed (weak: their ids), once each
var dusts: Array = []       # staggers whose feet slide with dust: {f, t, next}
var puffs := 0              # dust puffs made (tests)
var crash := CrashWounds.new()   # what a wall, a piece of furniture or a prop does to him who flies into it


static func attach(holder: Node) -> Knockback:
	var k := Knockback.new()
	k.name = "Knockback"
	holder.add_child(k)
	RuneTrap.reset()   # (a new stage: what runes left on anyone goes with the old one)
	return k


func _ready() -> void:
	current = self
	process_physics_priority = 11   # (after HitQueue's blows of the step)
	smashed.connect(PartySmash.show)


func _exit_tree() -> void:
	if current == self:
		current = null


# ------------------------------------------------------------------------------------------------ the model (KnockbackModel)

## A live Gravepost is a grip or a coat. The body can still be damaged.
## Look up the provider by its short-lived lease, never by either seat.
static func gravepost_speed(speed: float) -> float:
	return minf(speed*Tuning.f("combo.anchored.knockback_mult"),Tuning.f("combo.anchored.max_shove_m")/Tuning.f("combo.anchored.brake_s"))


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
## `way` (optional, EVERY SPELL IS PHYSICAL: docs/tech/spell_physics.md 2.3, H7): the direction of the contact law's impulse J.
## Given, the push follows it and keeps its vertical part clamped to spell_physics.way_vert_clamp (levitation's lift, a falling
## body, a pillar's angled lift survive); not given, the push is the event's way flattened, as before.
static func on_hit(ev: HitEvent, f: Fighter, part: VoxelPart, J: float, at: Vector3, way := Vector3.ZERO) -> void:
	# (Not a spell: a falling column, rubble, a map trap. Those are bodies that push him by their real contact, as missiles do,
	# with Wrecksmith's own blow nudge in apply_hit: a push here would count them twice.)
	if ev.school == "" or ev.radius_m > 0.0 or f == null or not is_instance_valid(f) or part == null or not is_instance_valid(part) or J <= 0.0:
		return
	if own_push.has(ev.get_instance_id()):
		return   # (a rune's blow: its push is the rune's own, RuneTrap)
	var k := current if current != null and is_instance_valid(current) else null
	_hit(k, ev, f, part, J, at, way)


## A blast (HitQueue.push_area): every part of `f` pushed away from ev.point, falling off with his distance from it; and,
## once per blast, the severed parts and loose rubble in its radius (blast_loose).
static func on_blast(ev: HitEvent, f: Fighter) -> void:
	if ev.radius_m <= 0.0 or f == null or not is_instance_valid(f):
		return
	if f.untouchable and f.has_meta(&"open_match"):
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
		if is_instance_valid(b) and b is RigidBody3D and (b as RigidBody3D).is_inside_tree() and not (b as RigidBody3D).freeze:
			things.append(b)
	if Combat.current != null and is_instance_valid(Combat.current):
		for f in Combat.current.fighters:   # (social rooms: a flown hat is as light as it looks)
			var wz: Node = (f as Fighter).get_parent() if is_instance_valid(f) else null
			if wz is Wizard and is_instance_valid(wz.hat) and wz.hat.airy and is_instance_valid(wz.hat.body_) and wz.hat.body_.is_inside_tree():
				things.append(wz.hat.body_)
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
		if b.has_meta(&"middle"):
			dv = minf(Tuning.f("knockback.part_dv_max"), dv * float(Tuning.value("party.hat_air").blast))
		var away := b.global_transform * (b.get_meta(&"middle", Vector3.ZERO) as Vector3) - ev.point
		away = away.normalized() if away.length() > 0.001 else Vector3.UP
		if P < 0.0:
			away = -away
		var v := (away + Vector3.UP * Tuning.f("knockback.blast_lift")).normalized() * dv
		b.sleeping = false
		b.apply_central_impulse(v * b.mass)
	return near.size()


# ------------------------------------------------------------------------------------------------ pushes

static func _hit(k: Knockback, ev: HitEvent, f: Fighter, part: VoxelPart, J: float, at: Vector3, way_in := Vector3.ZERO) -> void:
	if f is Creature:
		CreatureKnock.on_hit(k, ev, f as Creature, part, J, at, way_in)   # (a creature's own mount, ladder and motion: REACTIONS.md 2.0)
		return
	var dir := SpellHits.dir_of(ev)
	var vert := way_in.length() > 1e-4
	if vert:
		dir = clamp_way(way_in)
	var ek := event_k(ev)
	var motion: String = ev.get_meta(&"mark_motion", ev.school)
	var tk := motion == "telekinesis"
	if motion == "air" and ev.has_meta(&"mark_source") and is_instance_valid(f.torso):
		var away: Vector3 = f.torso.global_position - ev.get_meta(&"mark_source")
		if away.length_squared() > 0.0001:
			dir = clamp_way(away)
			vert = true
	if part.severed:
		# A severed part struck: its own push, as the body would have got it, capped (a ragdoll piece); telekinesis lifts it,
		# holds it and throws it (ammunition: DESIGN "גפיים כרותות וגופות הן משאב").
		var Ps := hit_P(J, ek)
		var dvs := minf(Tuning.f("knockback.part_dv_max"), absf(Ps) / maxf(1.0, body_mass(f) + part.mass))
		if tk:
			_grip_dead(k, f, [part], dir * signf(Ps) * dvs, absf(Ps), dvs, part.global_position)
			return
		part.apply_central_impulse(dir * signf(Ps) * dvs * part.mass)
		return
	var airborne := f.alive and f.in_air()
	var wk := ward_k(f, dir)
	var P := hit_P(J, ek, airborne, wk)
	if ev.get_meta(&"ord_emerald_plug",0)==part.get_instance_id() and P!=0.0:
		var focused := minf(absf(P)*Tuning.f("combo.emerald_lens.focus"),body_mass(f)*Tuning.f("combo.max_push"))
		P = signf(P)*maxf(absf(P),focused)
	if P < 0.0:
		dir = -dir
	var flat := Vector3(dir.x, 0.0, dir.z)
	var way := flat.normalized() if flat.length() > 0.3 else dir
	if vert:
		way = dir   # (the law's own direction, its vertical part clamped: _push keeps it)
	if tk:
		var slot := PartyThrow.source(ev, f) if not ev.has_meta(&"mark_motion") and wk == 1.0 and P > 0.0 and ek > 0.0 else -1
		_grip(k, f, absf(P), way, part, at, slot, ev.get_meta(&"line", []))
		return
	_push(k, f, absf(P), way, Vector3.ZERO, part, at, false, ev, wk < 1.0, vert)


## The law's push direction with its vertical part held to spell_physics.way_vert_clamp (H7), unit.
static func clamp_way(way: Vector3) -> Vector3:
	var w := way.normalized()
	var c: Array = Tuning.arr("spell_physics.way_vert_clamp")
	var y := clampf(w.y, float(c[0]), float(c[1]))
	var h := Vector3(w.x, 0.0, w.z)
	var hl := sqrt(maxf(0.0, 1.0 - y * y))
	if h.length() < 1e-4:
		h = Vector3.FORWARD
	return h.normalized() * hl + Vector3.UP * y


## A push-only blow (docs/tech/spell_physics.md 2.3, H1, H5): the sound ripple, the psychic echo, the time school's delayed
## beat, the Ward's push on its holder. `J` N s along `way` at `at`, by the school's push (gain_hit x school_k), through the same
## _push (or telekinesis's grip): no Fighter.apply_hit, no chips, no wound. Returns the push P (0: none).
static func push_only(f: Fighter, J: float, way: Vector3, at: Vector3, school := "", warded := false, limb: VoxelPart = null) -> float:
	if f == null or not is_instance_valid(f) or J <= 0.0 or f.torso == null or not is_instance_valid(f.torso):
		return 0.0
	var k := current if current != null and is_instance_valid(current) else null
	var ev := HitEvent.new()
	ev.school = school
	ev.kind = "push"
	ev.point = at
	var w := clamp_way(way if way.length() > 1e-4 else Vector3.FORWARD)
	ev.velocity = w
	ev.mass_kg = J
	var airborne := not (f is Creature) and f.alive and f.in_air()
	var P := hit_P(J, school_k(school) if school != "" else 1.0, airborne)
	if P == 0.0:
		return 0.0
	if P < 0.0:
		w = -w
	if f is Creature:
		# A secondary impulse has no wound or struck part. The creature owns its grip and recovery.
		CreatureKnock.receive(k, ev, f as Creature, null, absf(P), w, at, false, at)
	elif school == "telekinesis" and not warded:
		# A blocked hit passes only the reduced impulse to the defender.
		_grip(k, f, absf(P), w, null, at)
	else:
		_push(k, f, absf(P), w, Vector3.ZERO, limb, at, false, ev, warded, true)
	return absf(P)


## The centre of mass of what is still on him.
static func com(f: Fighter) -> Vector3:
	var p := Vector3.ZERO
	var m := 0.0
	for q: VoxelPart in f.parts:
		if is_instance_valid(q) and not q.severed:
			p += q.global_position * q.mass
			m += q.mass
	return p / m if m > 0.0 else f.torso.global_position


## How near a blast's centre `f` is: the nearest face of a live part turned to it (as SpellHits.area measures a part's
## share), so a ground Nova at his feet that hurts his legs pushes him too.
static func blast_d(ev: HitEvent, f: Fighter) -> float:
	var d := INF
	for q: VoxelPart in f.parts:
		if not is_instance_valid(q) or q.severed or q.missing:
			continue
		var to_p := ev.point - q.global_position
		var dc := to_p.length()
		var face := q.global_position + (to_p.normalized() if dc > 0.0001 else Vector3.UP) * minf(dc, 0.1 * f.S)
		d = minf(d, face.distance_to(ev.point))
	return d


static func _blast(k: Knockback, ev: HitEvent, f: Fighter) -> void:
	if f is Creature:
		CreatureKnock.on_blast(k, ev, f as Creature)
		return
	var tor := f.torso
	if tor == null or not is_instance_valid(tor) or tor.severed:
		return
	var d := blast_d(ev, f)
	if d >= ev.radius_m:
		return
	var ek := event_k(ev)
	# (The way out from the centre to his centre of mass: a blast below it lifts him.)
	var a := com(f) - ev.point
	a = a.normalized() if a.length() > 0.001 else Vector3.UP
	if ek < 0.0:
		a = -a
	var airborne := f.alive and f.in_air()
	var wk := ward_k(f, a)
	var P := absf(blast_P(ev.momentum(), ek, d, ev.radius_m, airborne, wk))
	if P <= 0.0:
		return
	if ev.school == "telekinesis":
		var flat_t := Vector3(a.x, 0.0, a.z)
		var way_t := flat_t.normalized() if flat_t.length() > 0.3 else a
		if f.alive:
			_grip(k, f, P, way_t, null, ev.point)
		else:
			var dv_t := absf(soft_dv(P / maxf(body_mass(f), 0.001)))
			_grip_dead(k, f, [], way_t * dv_t, P, dv_t, ev.point)
		return
	_push(k, f, P, a, ev.point, null, ev.point, true, ev, wk < 1.0)


## Pushes `f` with `P` N s along `way` (unit; for a blast the body's way out from `centre`, limbs splaying from it).
## The push is his centre of mass's speed change `v` (capped as a result, _cap), dealt out over the parts so that it folds him
## at the hit (docs/tech/knockback.md 2.2): the higher a part, the more of it (knockback.height_k: the feet least, the head
## most), the arms less than their height (they trail: knockback.arm_k), the lift on the hips and trunk more than the shins
## (knockback.lift_k), every share renormalised so that the parts' momenta sum to M x v; the struck part takes its point share
## at the point (a rock's is larger: the upper body flinches), the head its snap; the trunk is pitched back about the axis
## square to the push (knockback.pitch_radps) and, standing, Fighter.reel leans it back and brings it upright again.
static func _push(k: Knockback, f: Fighter, P: float, way: Vector3, centre: Vector3, part: VoxelPart, at: Vector3, blast: bool, ev: HitEvent, warded := false, vert := false) -> void:
	var M := body_mass(f)
	if M <= 0.0:
		return
	var fid := f.get_instance_id()
	var airborne := f.alive and f.in_air()
	if k != null and airborne and k.flights.has(fid):
		P *= Tuning.f("knockback.flier_k")   # (already thrown and flying: a further push takes less of him)
	var dv := absf(soft_dv(P / M))
	if f.has_meta(&"ord_iron_lift") and not warded:
		dv *= Tuning.f("combo.iron_lift.knockback_mult")
	var sk := absf(event_k(ev)) if ev != null else Tuning.f("knockback.tier_ref_k")
	var tier := KnockbackModel.tier_for(P / M, sk, airborne, not blast)
	dv = KnockbackModel.tier_cap(dv, tier, airborne)
	if f.alive and (f.has_meta(&"ord_gravepost") or f.has_meta(&"ord_drag_root")):
		dv = gravepost_speed(dv)
		tier = ROCK
	var live := f.alive
	var held := live and guarded(f)
	if tier > STAGGER and held:
		# No juggling (DESIGN "נעילת יריב", defense.cc_immunity_s): down, rising, or risen a moment ago, a push moves him no
		# further than a stagger and never fells him again.
		tier = STAGGER
		dv = minf(dv, KnockbackModel.tier_cap(float(Tuning.arr("knockback.tier_dv")[1]) * Tuning.f("knockback.tier_edge_k"), STAGGER, airborne))
	if live:
		# A man an ice rune roots (DESIGN "פגיעה ביריב שנעוץ בקרח"): a knockdown or more tears him free a tier lower.
		var torn := RuneTrap.tear_root(f, tier, dv, airborne)
		if not torn.is_empty():
			tier = int(torn.tier)
			dv = float(torn.dv)
	var lying := held and (f.state == "down" or f.state == "rising")
	if lying:
		# On the floor or getting up: no more than lying_k x a rock's push, no lift, and no pitch (a man halfway up, pitched, could not stand and
		# fell again: the juggle by other means).
		dv = minf(dv, float(Tuning.arr("knockback.tier_dv")[0]) * Tuning.f("knockback.lying_k"))
	var lifts: Array = Tuning.arr("knockback.tier_lift")
	var lift := float(lifts[tier]) if not lying else 0.0
	var hfrac := 1.0
	var flat := Vector3(way.x, 0.0, way.z)
	if blast:
		lift += Tuning.f("knockback.blast_lift") + maxf(0.0, way.y)   # (a blast below him throws him up)
		hfrac = flat.length()
	var hdir := flat.normalized() if flat.length() > 0.001 else Vector3.ZERO
	if vert and not blast and flat.length() > 0.3:
		# (the contact law's way (H7): its horizontal share and its vertical part, clamped, on top of the tier's lift)
		hfrac = flat.length()
		lift = maxf(0.0, lift + way.y) if not lying else 0.0
	elif not blast and flat.length() <= 0.3:
		hdir = way   # (a hit straight down or up: along it, the floor takes what goes into it)
		hfrac = 1.0
		lift = 0.0
	var v := _cap(f, hdir * dv * hfrac + Vector3.UP * dv * lift)
	if f.has_meta(&"ord_warp_weft"):
		var weave: Variant = f.get_meta(&"ord_warp_weft")
		if is_instance_valid(weave):
			v = _cap(f,weave.stride(f,v))
	var full_stride := v.slide(Vector3.UP)
	if live and f.has_meta(&"hour_grip"):
		v = f.get_meta(&"hour_grip").pace(f, v)
	var down := live and (f.state == "down")
	var standing := live and f.state == "stand"
	if standing and tier >= DOWN:
		f.fall(float(Tuning.arr("knockback.down_s")[0 if tier == DOWN else 1]), true)
	if live and k != null and (tier >= DOWN or f.state == "down" or f.state == "rising"):
		k.downs[fid] = f   # (the no-juggling guard runs from now until cc_immunity_s after he stands: _guards)
	f.push_t = maxf(f.push_t, Tuning.f("knockback.push_hold_s"))   # (Fighter.apply_hit's own trunk nudge stays off: the push is this one)
	if warded and live and tier <= STAGGER:
		# The Ward took it (defense.ward_push): the blow's own stagger (apply_hit's fall past 0.95) does not fell him either,
		# and only ward_stagger_k of the stagger it adds stays (Knockback._wards).
		f.keep_feet_t = maxf(f.keep_feet_t, Tuning.f("knockback.ward_keep_s"))
		if k != null and not k._ward_st.has(fid):
			k._ward_st[fid] = {"f": f, "s": f.stagger, "until": k.clock + Tuning.f("knockback.ward_keep_s")}
	var turn := 0.0
	var on_point := not blast and part != null and is_instance_valid(part) and not part.severed
	var share := 0.0
	if on_point:
		share = Tuning.f("knockback.rock_point_share") if tier == ROCK else Tuning.f("knockback.point_share")
	var snap := Tuning.f("knockback.head_snap") if tier <= STAGGER and live and f.head != null and is_instance_valid(f.head) and not f.head.severed else 0.0
	var spread := Tuning.f("knockback.blast_spread") if blast else 0.0
	if not blast and ev != null and ev.get_meta(&"mark_motion", ev.school) == "air":
		spread = Tuning.f("knockback.blast_spread") * Tuning.f("knockback.air_splay")   # (a gust: his limbs splay from the hit)
		centre = ev.get_meta(&"mark_source", at)
	var pmax := Tuning.f("knockback.part_dv_max")
	var vh := Vector3(v.x, 0.0, v.z)
	var vlen := v.length()
	var thrown := live and tier >= DOWN
	var w := _weights(f, thrown)
	var rest := 1.0 - share - snap
	var vymax := Tuning.f("knockback.vy_max")
	for i in w.size():
		var q: VoxelPart = w[i][0]
		var vq := vh * float(w[i][1]) + Vector3.UP * v.y * float(w[i][2])
		if spread > 0.0:
			var out := q.global_position - centre
			out = out.normalized() if out.length() > 0.001 else Vector3.UP
			vq = vq * (1.0 - spread) + out * vlen * spread
		vq *= rest
		# vy_max holds on each part too (the lift is on his hips and trunk, lift_k: his centre of mass at the cap put his trunk
		# past it)
		# (pushes earlier in this step are not in its velocity yet: _pvy holds them)
		var pe: Array = k._pvy.get(q.get_instance_id(), [-1, 0.0]) if k != null else [-1, 0.0]
		var pend := float(pe[1]) if int(pe[0]) == Engine.get_physics_frames() else 0.0
		vq.y = minf(vq.y, maxf(0.0, vymax - q.linear_velocity.y - pend)) if vq.y > 0.0 else vq.y
		q.apply_central_impulse(vq * q.mass)
		if k != null:
			k._pvy[q.get_instance_id()] = [Engine.get_physics_frames(), pend + vq.y]
	if snap > 0.0:
		f.head.apply_central_impulse(vh * M * snap)   # (the head snaps with the hit)
	if share > 0.0:
		# The share at the hit point turns him (a hit high on the shoulder): the struck part takes it at the point, held to
		# what a part may take.
		# Keep the lever on the actual struck limb. Its joints carry the
		# reaction through the rest of the body. Never reassign it to the chest.
		var on := part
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
	if axis.length() > 0.5 and not lying and f.torso != null and is_instance_valid(f.torso) and not f.torso.severed:
		var pr := float(Tuning.arr("knockback.pitch_radps")[tier]) * minf(1.0, vh.length() / maxf(0.001, dv))
		_spin(f.torso, axis.normalized() * pr)
	var wt := f.torso.angular_velocity
	var wmax := Tuning.f("knockback.turn_max_radps")
	if wt.length() > wmax and tier <= STAGGER:
		f.torso.angular_velocity = wt * (wmax / wt.length())
	if standing and tier <= STAGGER:
		# His stride uses local time. Keep its original speed for an exit at the rim.
		vh = full_stride
		f.jolt_t = f.time
		var tilts: Array = Tuning.arr("knockback.tilt_deg")
		var tilt := axis.normalized() * deg_to_rad(float(tilts[tier])) if axis.length() > 0.5 else Vector3.ZERO
		# (And a roll toward the side the hit landed on, square to his lean: from in front, his head goes over.)
		var side := 1.0
		if on_point and vh.length() > 0.05:
			var lat := (at - f.torso.global_position).dot(axis.normalized())
			side = -1.0 if lat < -0.01 * f.S else 1.0
		if vh.length() > 0.05:
			tilt += vh.normalized() * deg_to_rad(Tuning.f("knockback.roll_deg")) * side
		var turn_s := Tuning.f("knockback.turn_s")
		if absf(turn) > 0.0:
			_spin(f.torso, Vector3.UP * turn * Tuning.f("knockback.turn_kick"))   # (the turn is front-loaded: at once, his balance takes it back)
		if tier == ROCK:
			# A rock: a snap of his upper body, his feet planted: the lean peaks within a tenth of tilt_s (tilt_rise) and
			# comes back; his hips go with it a moment.
			f.reel(vh, Tuning.f("knockback.rock_reel_s"), turn, tilt, Tuning.f("knockback.tilt_s"), Tuning.f("knockback.tilt_rise"), turn_s)
			if not warded and not airborne and f.get_parent() is Wizard and vh.length_squared() > 0.0:
				var strength := minf(1.0, vh.length() / Tuning.f("knockback.rock_draw_full_mps"))
				f.rock_roll = vh.normalized() * side * strength * deg_to_rad(Tuning.f("knockback.rock_draw_deg"))
			_hold_hat(f)
		else:
			# His feet go with the push for reel_s: he steps back on his own legs (Fighter.reel), the planted feet let off; his
			# trunk leans back, his head snaps, his arms go slack and fly forward. The step: stagger_step_m over the stagger's
			# range of pushes.
			var sm: Array = Tuning.arr("knockback.stagger_step_m")
			var t0 := float(Tuning.arr("knockback.tier_dv")[0])
			var u := clampf((dv - t0) / maxf(0.01, Tuning.f("knockback.stagger_dv_max") - t0), 0.0, 1.0)
			var step := lerpf(float(sm[0]), float(sm[1]), u)
			# (His feet go at the push's own speed, easing out, for as long as that step takes: reel_s to reel_max_s. Driven
			# faster than his trunk goes, they ran out from under him and he fell as they stopped.)
			var reel_s := clampf(2.0 * step / maxf(vh.length(), 0.1), Tuning.f("knockback.reel_s"), Tuning.f("knockback.reel_max_s"))
			f.reel(vh, reel_s, turn, tilt, Tuning.f("knockback.tilt_s"), Tuning.f("knockback.tilt_rise_stagger"), turn_s)
			for sd in f.feet:
				if f.feet[sd] != null:
					f.feet[sd].swing = true
			var sl: Array = Tuning.arr("knockback.arm_slack")
			f.slack_arms(reel_s, float(sl[2]), float(sl[0]))
			_flare(f, vh.normalized())
			if k != null:
				k.dusts.append({"f": f, "t": reel_s, "next": 0.0})
	if live and tier >= DOWN:
		var sl2: Array = Tuning.arr("knockback.arm_slack")
		f.slack_arms(float(sl2[1]), float(sl2[2]), float(sl2[0]))
		var ll: Array = Tuning.arr("knockback.legs_loose")
		f.legs_loose_t = maxf(f.legs_loose_t, float(ll[1]))
		f.legs_loose_k = float(ll[0])
		for q: VoxelPart in f.parts:
			if is_instance_valid(q) and not q.severed:
				q.continuous_cd = true   # (thrown, no part of him goes through a wall: the arena's bound stops him)
	if tier >= STAGGER and k != null:
		k._watch_hat(f, vh.length())
	var info := {"P": snappedf(P, 0.01), "dv": snappedf(dv, 0.001), "tier": tier, "dir": v.normalized(), "at": at, "blast": blast, "tk": false, "turn": snappedf(turn, 0.001),
		"school": ev.school if ev != null else "", "v": v, "warded": warded, "held": held}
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
## `fresh`: he was not guarded when this rune burst (RuneTrap._strike): the guard its own blows raised (a blow that felled him,
## the burst's own knockdown) never holds the rune's own push under its tier (DESIGN rule 7: a charged rune pushes more).
static func rune_push(f: Fighter, P: float, way: Vector3, lift: float, zone: Array, share: float, vy_cap: float, school: String, frac := 1.0, splay := 0.0, centre := Vector3.ZERO, reel_way := Vector3.ZERO, fresh := false) -> Dictionary:
	var k := current if current != null and is_instance_valid(current) else null
	var M := body_mass(f)
	if M <= 0.0 or f.torso == null or not is_instance_valid(f.torso):
		return {}
	var dv := absf(soft_dv(absf(P) / M))
	# (a rune's tier is its own push's, k and all: DESIGN asks the runes' tiers of their k, so knockback.tier_ref_k, which holds
	# a school's extra push under a stagger for bolts, does not apply; a stagger is still held to knockback.stagger_dv_max)
	var tier := tier_of(dv)
	dv = KnockbackModel.tier_cap(dv, tier)
	if f.alive and (f.has_meta(&"ord_gravepost") or f.has_meta(&"ord_drag_root")):
		dv = gravepost_speed(dv)
		tier = ROCK
	var fid := f.get_instance_id()
	if tier > STAGGER and not fresh and guarded(f):
		tier = STAGGER
		dv = minf(dv, KnockbackModel.tier_cap(float(Tuning.arr("knockback.tier_dv")[1]) * Tuning.f("knockback.tier_edge_k"), STAGGER))
	if f.alive:
		var torn := RuneTrap.tear_root(f, tier, dv)   # (another rune's push on a rooted man: as _push)
		if not torn.is_empty():
			tier = int(torn.tier)
			dv = float(torn.dv)
	var flat := Vector3(way.x, 0.0, way.z)
	flat = flat.normalized() if flat.length() > 0.001 else Vector3.ZERO
	var l := clampf(lift, -1.0, 1.0)
	var v := flat * dv * sqrt(1.0 - l * l) + Vector3.UP * dv * l
	if v.y > 0.0:
		var now := maxf(0.0, f.torso.linear_velocity.y)
		v.y = clampf(vy_cap - now, 0.0, v.y)
	var live := f.alive
	if live and f.state == "stand" and tier >= DOWN:
		f.fall(float(Tuning.arr("knockback.down_s")[0 if tier == DOWN else 1]), true)
	if live and k != null and (tier >= DOWN or f.state == "down" or f.state == "rising"):
		k.downs[fid] = f   # (the no-juggling guard runs from now until cc_immunity_s after he stands, as _push)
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



## Guarded from juggling (DESIGN "נעילת יריב"): down, rising, gripped, flying, or within defense.cc_immunity_s of standing
## up from a knockdown or a grip. A push on him moves him, no further than a stagger, and never fells him.
static func guarded(f: Fighter) -> bool:
	if f == null or not is_instance_valid(f) or not f.alive:
		return false
	if f.state == "down" or f.state == "rising":
		return true
	var k := current if current != null and is_instance_valid(current) else null
	if k == null:
		return false
	var fid := f.get_instance_id()
	return float(k.guard.get(fid, -1.0)) > k.clock or k.downs.has(fid) or k.gripped(f)


## The parts' shares of a push: [[part, horizontal factor, lift factor]], live parts in f.parts order, each factor
## renormalised so that sum(m x factor) = the live mass (the push's total momentum is kept). By height between his lowest
## and highest part (lying, the same for all). `thrown`: his legs take one flat share (knockback.leg_k), not their height's,
## so they trail and whip behind his trunk's pitch instead of turning with it as one plank.
static func _weights(f: Fighter, thrown := false) -> Array:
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
	var legs := []
	if thrown:
		for nm in ["thighL", "thighR", "shinL", "shinR"]:
			if f.by_name.has(nm):
				legs.append(f.by_name[nm])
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
		elif legs.has(q):
			fh = Tuning.f("knockback.leg_k")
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


## A stagger: both arms fly forward (against the push, toward the man who cast it: it reads from in front) and up a little,
## the forearms flaring out sideways (each away from his middle, square to the push: they cancel), the arms slack behind
## it (Fighter.slack_arms). knockback.arm_flare_mps: [sideways, forward].
static func _flare(f: Fighter, hdir: Vector3) -> void:
	var fl: Array = Tuning.arr("knockback.arm_flare_mps")
	for side in f.arm:
		for key in ["upper", "fore"]:
			var pa: VoxelPart = (f.arm[side] as Dictionary).get(key)
			if pa == null or not is_instance_valid(pa) or pa.severed:
				continue
			var fwd := (-hdir + Vector3.UP * 0.35) * float(fl[1]) * (1.0 if key == "fore" else 0.6)
			var off := pa.global_position - f.torso.global_position
			off = Vector3(off.x, 0.0, off.z)
			off -= hdir * off.dot(hdir)
			var out := off.normalized() * float(fl[0]) if key == "fore" and off.length() > 0.02 else Vector3.ZERO
			pa.apply_central_impulse((fwd + out) * pa.mass)


## The result capped, not each push (several in one step, or more on a man already flying, never add past the caps): his
## centre of mass's speed now (the parts' momenta, plus what pushes have added this physics frame and the step has not yet
## integrated) plus `v` is held to dv_soft[2] across the ground and vy_max up; and what pushes have added to him lately (a
## sum that fades with knockback.cap_window_s, the time constant) leaves only dv_soft[2] less it for the next (bolts every
## few steps on a man pinned to a wall do not drive him through it or up it). Returns what may be added.
static var _added := {}   # fighter instance id -> [physics frame, Vector3 added that frame, |dv| added lately (fading)]
## `most`: the aimed throw of the social rooms has a cap of its own (party.smash).
static func _cap(f: Fighter, v: Vector3, most := -1.0) -> Vector3:
	var fid := f.get_instance_id()
	var frame := Engine.get_physics_frames()
	var rec: Array = _added.get(fid, [frame, Vector3.ZERO, 0.0])
	var added: Vector3 = rec[1] if int(rec[0]) == frame else Vector3.ZERO
	var lately := float(rec[2]) * exp(-float(frame - int(rec[0])) / (Tuning.f("knockback.cap_window_s") * Engine.physics_ticks_per_second))
	var now := com_velocity(f) + added
	var cap_h := float(Tuning.arr("knockback.dv_soft")[2]) if most < 0.0 else most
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


## The push's sound at the hit (Wrecksmith's body blow: Sfx "thump"; a knockdown or a throw "thud" with the "thump" under
## it, a louder peak than one sound can be), louder by tier.
static func _sound(f: Fighter, tier: int, at: Vector3) -> void:
	var g: Array = Tuning.arr("knockback.sound_gain")
	var p := at if at != Vector3.ZERO else f.torso.global_position
	Sfx.play("thud" if tier >= DOWN else "thump", p, float(g[tier]))
	if tier >= DOWN:
		Sfx.play("thump", p, float(g[tier]))


## A rock tilts his hat, it does not knock it off: the hat's jolt test is held off a moment (WizardHat.hold_t).
static func _hold_hat(f: Fighter) -> void:
	var wz := f.get_parent()
	if wz is Wizard and (wz as Wizard).hat != null and is_instance_valid((wz as Wizard).hat):
		(wz as Wizard).hat.hold_t = maxf((wz as Wizard).hat.hold_t, Tuning.f("knockback.hat_hold_s"))


## From a stagger up his hat may come off: watched a moment, it is held to hat_cap (x his push across the ground, and up).
func _watch_hat(f: Fighter, vh: float) -> void:
	var wz := f.get_parent()
	if not (wz is Wizard) or (wz as Wizard).hat == null or not is_instance_valid((wz as Wizard).hat):
		return
	var hc: Array = Tuning.arr("knockback.hat_cap")
	hats.append({"hat": (wz as Wizard).hat, "t": Tuning.f("knockback.flight_s"), "h": maxf(0.5, float(hc[0]) * vh), "up": float(hc[1])})


func _hats(dt: float) -> void:
	if hats.is_empty():
		return
	var keep := []
	for e: Dictionary in hats:
		var ho: Variant = e.hat
		if not is_instance_valid(ho):
			continue
		var hat: WizardHat = ho
		e.t = float(e.t) - dt
		var b := hat.body_
		if hat.flown and b != null and is_instance_valid(b):
			var v := b.linear_velocity
			var h := Vector2(v.x, v.z)
			if h.length() > float(e.h):
				h = h * (float(e.h) / h.length())
			b.linear_velocity = Vector3(h.x, minf(v.y, float(e.up)), h.y)
			continue   # (once, as it leaves his head)
		if float(e.t) > 0.0:
			keep.append(e)
	hats = keep


func _note(f: Fighter, info: Dictionary, follow: bool) -> void:
	var fid := f.get_instance_id()
	record.append(info.merged({"f": f}))
	if record.size() > 64:
		record.pop_front()
	if follow:
		f.thrown_t = maxf(f.thrown_t, Tuning.f("knockback.flight_s"))
		var fl: Dictionary = flights.get(fid, {})
		if fl.is_empty():
			var v0: Vector3 = info.get("v", Vector3.ZERO)
			flights[fid] = {"f": f, "t": Tuning.f("knockback.flight_s"), "peak": 0.0, "v": Vector3.ZERO, "struck": {}, "dv": float(info.dv), "tamed": {}, "age": 0.0, "vy0": v0.y}
		else:
			fl.t = Tuning.f("knockback.flight_s")
			fl.dv = maxf(float(fl.get("dv", 0.0)), float(info.dv))
		flights[fid].tk = info.get("tk", false) or info.get("school", "") == "telekinesis"   # (the last to throw him: AirBody)
		downs[fid] = f
	pushed.emit(f, info)


# ------------------------------------------------------------------------------------------------ telekinesis

## Telekinesis grips, then throws (CLAUDE.md: never like air), each part to one common velocity, as one piece (no point
## share, no splay). At a knockdown or more: every live part is driven up at tk_float_mps for tk_grip_s (lifted off his feet,
## held still, his spin stopped), then the whole of him gets the throw. Below it: held tk_hold_s with his feet on the floor
## (his drift and spin stopped), then moved at that tier (a rock, a stagger's step), never felled (Fighter.fall is not
## called). Gripped since its start, until cc_immunity_s after he stands, he cannot be gripped again (the throw alone) and
## a push on him is held to a stagger (guarded). A corpse: _grip_dead.
static func _grip(k: Knockback, f: Fighter, P: float, way: Vector3, part: VoxelPart, at: Vector3, thrower := -1, line := []) -> void:
	var M := body_mass(f)
	if M <= 0.0:
		return
	var fid := f.get_instance_id()
	var dv := absf(soft_dv(P / M))
	if not f.alive:
		_grip_dead(k, f, [], way * dv, P, dv, at)
		return
	if (f.has_meta(&"ord_gravepost") or f.has_meta(&"ord_drag_root")):
		_push(k,f,P,way,Vector3.ZERO,part,at,false,null,false,true)
		return
	var airborne := f.in_air()
	var tier := KnockbackModel.tier_for(P / M, school_k("telekinesis"), airborne, true)
	dv = KnockbackModel.tier_cap(dv, tier, airborne)
	var held := guarded(f)
	if tier > STAGGER and held:
		tier = STAGGER
		dv = minf(dv, KnockbackModel.tier_cap(float(Tuning.arr("knockback.tier_dv")[1]) * Tuning.f("knockback.tier_edge_k"), STAGGER, airborne))
	var flat := Vector3(way.x, 0.0, way.z)
	# A previous hit of any school protects the recovery. A further grip would
	# stop the rise even at the stagger tier, so apply only the ground nudge.
	var lying := held and (f.state == "down" or f.state == "rising")
	if lying:
		dv = minf(dv, float(Tuning.arr("knockback.tier_dv")[0]) * Tuning.f("knockback.lying_k"))
	var hdir := flat.normalized() if flat.length() > 0.001 else (Vector3.ZERO if lying else way)
	var lift_k := 0.0 if lying else float(Tuning.arr("knockback.tier_lift")[tier])
	var v := hdir * dv + Vector3.UP * dv * lift_k
	f.push_t = maxf(f.push_t, Tuning.f("knockback.push_hold_s"))
	var info := {"P": snappedf(P, 0.01), "dv": snappedf(dv, 0.001), "tier": tier, "dir": v.normalized(), "at": at, "blast": false, "tk": true, "school": "telekinesis", "held": held}
	var can_grip := k != null and not held and float(k.grip_guard.get(fid, -1.0)) <= k.clock
	if can_grip:
		# A deliberate bolt can scoop up a standing rival without requiring
		# a perfect large glyph. A weak graze still gives the short nudge.
		if thrower >= 0 and P / M >= Tuning.f("party.throw_min_dv") and tier < DOWN:
			tier = DOWN
			info.tier = tier
		var lift := tier >= DOWN and f.state == "stand"
		if lift:
			var dn: Array = Tuning.arr("knockback.down_s")
			f.fall(Tuning.f("knockback.tk_grip_s") + float(dn[0 if tier <= DOWN else 1]), true)
		k.grips.append({"f": f, "t": Tuning.f("knockback.tk_grip_s") if lift else Tuning.f("knockback.tk_hold_s"), "v": v, "tier": tier, "mode": "lift" if lift else "hold", "parts": []})
		if lift and thrower >= 0:
			k.grips.back()["thrower"] = thrower
			info.thrower = thrower
			if is_instance_valid(part) and PartyThrow.Rules.gag("held_part"):
				# (_by_part; a little longer than the plain grip: he hangs by it before he flies)
				var more: float = Tuning.value("party.held_part").hold_s
				k.grips.back().merge({"part": aimed_part(f, line, part), "t": k.grips.back().t + more, "held": k.grips.back().t + more}, true)
				f.down_timer += more
		k.grip_guard[fid] = INF   # (until he stands again, then cc_immunity_s: _guards)
		k.downs[fid] = f          # (and the no-juggling guard with it)
		k.record.append(info.merged({"f": f, "grip": true}))
		k.pushed.emit(f, info.merged({"grip": true}))
		return
	_throw(k, f, v, info)


## The part of him in the middle of the bolt's way (`line`: its middle and its velocity as it met him): the one the thrower
## aimed at. A big bolt is an arm wide, and a man holds his wand arm out before him: its corner brushes that arm first
## whatever it was sent at. Nothing right in the middle: the nearest to it. `struck` when there is no line.
static func aimed_part(f: Fighter, line: Array, struck: VoxelPart) -> VoxelPart:
	if line.size() != 2:
		return struck
	var from: Vector3 = line[0]
	var way := (line[1] as Vector3).normalized()
	for wide: float in [0.02, 0.1, 0.2]:
		var best: VoxelPart = null
		var least := INF
		for q: VoxelPart in _held_parts(f, []):
			if q.missing:
				continue
			var inv := q.global_transform.affine_inverse()
			var hit: Variant = AABB(-q.half_ext, q.half_ext * 2.0).grow(wide).intersects_ray(inv * from, inv.basis * way)
			if hit == null:
				continue
			var far := (hit as Vector3).distance_to(inv * from)
			if far < least:
				least = far
				best = q
		if best != null:
			return best
	return struck


## Telekinesis on a corpse or on a severed part (`parts`: those; empty: every part still on the corpse): lifted at
## tk_float_mps and held still for tk_grip_s, then thrown at `v` (m/s), all of it at one common velocity: ammunition, as
## the living are gripped (no gust, no splay). Without a Knockback node: the throw at once.
static func _grip_dead(k: Knockback, f: Fighter, parts: Array, v: Vector3, P: float, dv: float, at: Vector3) -> void:
	var info := {"P": snappedf(P, 0.01), "dv": snappedf(dv, 0.001), "tier": tier_of(dv), "dir": v.normalized() if v.length() > 0.0001 else Vector3.ZERO, "at": at, "blast": false, "tk": true, "school": "telekinesis", "dead": true}
	if k != null and not k.grips.any(func(g): return is_same(g.f, f) and (g.parts as Array) == parts):
		k.grips.append({"f": f, "t": Tuning.f("knockback.tk_grip_s"), "v": v, "tier": info.tier, "mode": "dead", "parts": parts})
		k.record.append(info.merged({"f": f, "grip": true}))
		k.pushed.emit(f, info.merged({"grip": true}))
		return
	_throw(k, f, v, info, parts)


## The parts a grip holds and throws: `parts`, or every part still on him.
static func _held_parts(f: Fighter, parts: Array) -> Array:
	if not parts.is_empty():
		return parts.filter(func(q): return is_instance_valid(q))
	return f.parts.filter(func(q): return is_instance_valid(q) and not (q as VoxelPart).severed)


## The throw that ends a grip: every held part's velocity goes to the grip's own plus `v`, the same for all (one piece).
static func _throw(k: Knockback, f: Fighter, v: Vector3, info: Dictionary, parts := []) -> void:
	var tier: int = info.tier
	var live := f.alive and parts.is_empty()
	if live and f.state == "stand" and tier >= DOWN and not guarded(f):
		f.fall(float(Tuning.arr("knockback.down_s")[0 if tier == DOWN else 1]), true)
	var drift := Vector3.ZERO
	if parts.is_empty() and info.has("thrower") and PartySmash.on():
		drift = com_velocity(f).slide(Vector3.UP)   # (drawn back a moment ago: he leaves at the throw's speed all the same)
		v = _cap(f, v - drift, PartySmash.most() + drift.length())
	elif parts.is_empty():
		v = _cap(f, v)   # (on top of the grip's own lift: the caps hold on the result)
	elif v.length() > Tuning.f("knockback.part_dv_max"):
		v = v * (Tuning.f("knockback.part_dv_max") / v.length())
	var held := _held_parts(f, parts)
	if not f.alive or not parts.is_empty():
		# The dead and severed parts go as one piece: every held part takes the grip's common velocity plus `v`, its spin
		# stilled (what the floor and the joints had left on each in the hold is not carried into the throw).
		var mean := Vector3.ZERO
		var m := 0.0
		for q: VoxelPart in held:
			mean += q.linear_velocity * q.mass
			m += q.mass
		mean = mean / m if m > 0.0 else Vector3.ZERO
		for q: VoxelPart in held:
			q.linear_velocity = mean + v
			q.angular_velocity *= 0.2
			q.continuous_cd = true
	else:
		for q: VoxelPart in held:
			q.apply_central_impulse(v * q.mass)
			# Only tracked flights restore normal collision detection on landing.
			if k != null and tier >= DOWN:
				q.continuous_cd = true
	if parts.is_empty():
		f.push_t = maxf(f.push_t, Tuning.f("knockback.push_hold_s"))
	if live and f.state == "stand" and tier <= STAGGER:
		var vh := Vector3(v.x, 0.0, v.z)
		if tier == STAGGER:
			f.reel(vh, Tuning.f("knockback.reel_s"))
			for sd in f.feet:
				if f.feet[sd] != null:
					f.feet[sd].swing = true
		else:
			f.reel(vh, Tuning.f("knockback.rock_reel_s"))
	var at: Vector3 = f.torso.global_position if parts.is_empty() or not is_instance_valid(parts[0]) else (parts[0] as VoxelPart).global_position
	_sound(f, tier, at)
	if k != null:
		k._note(f, info, live and tier >= DOWN)
		if live and tier >= DOWN and info.has("thrower"):
			var flight: Dictionary = k.flights[f.get_instance_id()]
			flight.thrower = info.thrower
			flight.held = info.get("held", 0.0)
			flight.v = v
			flight.launch = v
			if PartySmash.on():
				v += drift
				flight.v = v
				flight.launch = v
				PartySmash.done(flight)   # (thrown again before he was up from the last)
				flight.smash = {"things": 0}
				PartySmash.launch(f, v, info.get("by"))
				k.smashed.emit("snap", at, v.normalized(), v.length())


## During an open-arena return the old wizard leaves the tree immediately.
## Its fighter and debris stay valid until deferred deletion. Only a body
## still in the physics world can take part in another follow-up step.
static func _tracked_body(candidate: Variant) -> bool:
	if not is_instance_valid(candidate):
		return false
	var f := candidate as Fighter
	return f != null and f.is_inside_tree() and not f.is_queued_for_deletion() \
		and is_instance_valid(f.torso) and f.torso.is_inside_tree()


func _grips(dt: float) -> void:
	if grips.is_empty():
		return
	var keep := []
	var up := Vector3.UP * Tuning.f("knockback.tk_float_mps")
	for g: Dictionary in grips:
		var fo: Variant = g.f
		if not _tracked_body(fo):
			continue
		var f: Fighter = fo
		var parts: Array = g.parts
		g.t = float(g.t) - dt
		if g.has("thrown"):
			# Let go over tk_release_s: thrown as one piece, the parts held to their common velocity a moment longer (what
			# the joints and the floor put back into each limb in the first steps is taken out), then free.
			if float(g.t) <= 0.0:
				continue
			var held := _held_parts(f, parts)
			var mean := Vector3.ZERO
			var m := 0.0
			for q: VoxelPart in held:
				mean += q.linear_velocity * q.mass
				m += q.mass
			if m > 0.0:
				mean /= m
				for q: VoxelPart in held:
					q.linear_velocity = q.linear_velocity.lerp(mean, 0.6)
					q.angular_velocity *= 0.6
			keep.append(g)
			continue
		if float(g.t) <= 0.0:
			var at: Vector3 = f.torso.global_position if parts.is_empty() or not is_instance_valid(parts[0]) else (parts[0] as VoxelPart).global_position
			var steer := g.has("thrower") and PartyThrow.eligible(DuelMatch.current, g.thrower, f)
			if steer:
				g.v = PartyThrow.aimed(DuelMatch.current, g.thrower, (g.v as Vector3).length())
			var info := {"P": 0.0, "dv": (g.v as Vector3).length(), "tier": g.tier, "dir": (g.v as Vector3).normalized(), "at": at, "blast": false, "tk": true, "school": "telekinesis"}
			if String(g.mode) == "dead":
				info["dead"] = true
			if steer:
				info.thrower = g.thrower
				info.held = g.get("held", Tuning.f("knockback.tk_grip_s"))
				info.by = g.get("part")
			_throw(self, f, g.v, info, parts)
			if String(g.mode) == "dead":
				g.thrown = true
				g.t = Tuning.f("knockback.tk_release_s")
				keep.append(g)
			continue
		# Held: each part's velocity drawn to the one common lift (impulses: the grip holds his weight and stills him); held
		# with his feet down, only his drift and his spin are stopped (his legs carry him).
		var rate := minf(1.0, dt * 14.0)
		var hold := String(g.mode) == "hold"
		if g.has("thrower") and PartySmash.on() and float(g.t) <= float(PartySmash.cfg().wind_s) and PartyThrow.eligible(DuelMatch.current, g.thrower, f):
			PartySmash.wind(f, PartyThrow.aimed(DuelMatch.current, g.thrower, 1.0), float(g.t), dt)
		elif g.has("thrower") and PartySmash.on() and PartyThrow.eligible(DuelMatch.current, g.thrower, f):
			PartySmash.warm(f, g, PartyThrow.aimed(DuelMatch.current, g.thrower, (g.v as Vector3).length()))
		if g.has("part") and _by_part(g, f, up, rate, dt):
			keep.append(g)
			continue
		for q: VoxelPart in _held_parts(f, parts):
			var fix: Vector3
			if hold:
				fix = Vector3(-q.linear_velocity.x, 0.0, -q.linear_velocity.z) * rate
			else:
				fix = (up - q.linear_velocity) * rate + Vector3.UP * f.gravity * dt
			q.apply_central_impulse(fix * q.mass)
			q.apply_torque_impulse(-q.angular_velocity * rate * 0.02 * q.mass)
		keep.append(g)
	grips = keep


## Held by what the bolt took (social rooms, party.fun held_part): that part goes up first, and a little on along the bolt
## (straight up through a man who stands is a pull in balance: nothing turns), and the rest of him hangs after it, his spin
## left alone. What the one part gets beyond the plain grip is taken from all of him by mass, so his middle rises exactly
## as far as it does there, and the throw is the same.
func _by_part(g: Dictionary, f: Fighter, up: Vector3, rate: float, dt: float) -> bool:
	var grabbed: VoxelPart = g.part if is_instance_valid(g.part) else null
	if grabbed == null or grabbed.severed or grabbed.missing:
		return false
	var holder := _wizard_at(int(g.get("thrower", -1)))
	if holder != null:
		GripFx.hold(grabbed, holder)
	var pull: Dictionary = Tuning.value("party.held_part")
	var gone := float(g.held) - float(g.t)
	var by_head := grabbed == f.head
	var rest := float(pull.rest)
	var sway := Vector3.ZERO
	if by_head:
		# By the head he would only stand in the air: he is shaken by it like a rag, side to side, and all under it swings after.
		var shake: Array = pull.head
		rest = float(shake[2])
		if gone > float(shake[3]):
			sway = Vector3(g.v.z, 0.0, -g.v.x).normalized() * float(shake[0]) * sin(TAU * float(shake[1]) * (gone - float(shake[3])))
	if gone > Tuning.f("knockback.tk_grip_s") + (float(pull.head[4]) if by_head else 0.0):
		up = Vector3.ZERO   # (lifted as far as the plain grip lifts him; there he hangs)
	var way := Vector3(g.v.x, 0.0, g.v.z).normalized() * float(pull.on_mps) + Vector3.UP * float(pull.up_mps) + sway
	var held := _held_parts(f, [])
	# By an arm: straight up over his own head it read as a long neck. His hands stay out beside his head, the elbows bent, and he
	# paws with both.
	var paws := {}
	for side: String in ["R", "L"] if _arm_side(f, grabbed) != "" else []:
		var q: VoxelPart = f.arm[side].fore
		if is_instance_valid(q) and not q.severed and not q.missing:
			paws[q] = _paw(f, side, pull.arm, float(g.held) - float(g.t), float(pull.up_mps)) + up
	var fixes := []
	var over := Vector3.ZERO   # (what they got between them beyond the plain grip's)
	var M := 0.0
	for q: VoxelPart in held:
		var plain := ((up - q.linear_velocity) * rate + Vector3.UP * f.gravity * dt) * q.mass
		var fix := (way - q.linear_velocity) * float(pull.stiff) * q.mass if q == grabbed else plain * rest
		if paws.has(q):
			fix = ((paws[q] as Vector3) - q.linear_velocity) * float(pull.stiff) * q.mass
		elif q == grabbed and not paws.is_empty():
			fix = plain * rest   # (by the upper arm: its own hand leads)
		over += fix - plain
		fixes.append(fix)
		M += q.mass
	# His head is swung out from under his hat: it stays up there, and he goes without it.
	var wz := f.get_parent()
	if wz is Wizard and is_instance_valid(wz.hat) and not wz.hat.flown and f.head.global_basis.y.normalized().y < float(pull.hat_up) \
			and PartyThrow.Rules.gag("slow_hat"):
		wz.hat.fly()
		if is_instance_valid(wz.hat.body_):
			var b: RigidBody3D = wz.hat.body_
			b.linear_velocity = f.head.linear_velocity.slide(Vector3.UP) * 0.5 + Vector3.UP * float(pull.hat_mps)
			# (which way it first tips is the moment's own: no two rock down alike)
			var about := fposmod(b.global_position.x * 97.0 + b.global_position.z * 61.0 + f.head.global_basis.x.x * 13.0, TAU)
			b.angular_velocity = b.angular_velocity * float(pull.hat_turn) + Vector3(cos(about), 0.0, sin(about)) * float(pull.hat_tip)
	# By the boot or the wrist, not by the middle of the shin or the forearm.
	var limb := String(grabbed.part_name).begins_with("shin") or String(grabbed.part_name).begins_with("forearm")
	var grasp := grabbed.global_transform.basis * Vector3(0.0, -grabbed.half_ext.y * 0.7, 0.0) if limb else Vector3.ZERO
	for i in held.size():
		var q: VoxelPart = held[i]
		q.apply_impulse(fixes[i] - over * (q.mass / M), grasp if q == grabbed else Vector3.ZERO)
	return true


static func _wizard_at(slot: int) -> Wizard:
	var m := DuelMatch.current
	return m.wizard(slot) if is_instance_valid(m) and is_instance_valid(m.court) and slot >= 0 and slot < m.court.wizards.size() else null


## The part he is held by and the seat that holds him, for the pictures a guest gets (DuelPose "held"): [part index, seat], or [].
func held_by(f: Fighter) -> Array:
	for g: Dictionary in grips:
		if is_same(g.f, f) and g.has("part") and is_instance_valid(g.part):
			return [f.parts.find(g.part), int(g.get("thrower", -1))]
	return []


## The arm that part is of ("": it is none).
static func _arm_side(f: Fighter, q: VoxelPart) -> String:
	for side: String in ["R", "L"]:
		if q == f.arm[side].fore or q == f.arm[side].upper:
			return side
	return ""


## How fast that hand goes (m/s, over the grip's own lift) on its way beside his head: `arm` is party.held_part's.
static func _paw(f: Fighter, side: String, arm: Array, t: float, most: float) -> Vector3:
	var out := (f.torso.global_basis.x * signf((f.shoulder[side] as Vector3).x)).slide(Vector3.UP)
	out = out.normalized() if out.length() > 0.2 else Vector3.ZERO
	var beat := sin(TAU * float(arm[4]) * t + (0.0 if side == "R" else PI))
	var to := f.head.global_position + (out * float(arm[0]) + Vector3.UP * (float(arm[1]) + float(arm[3]) * beat)) * f.S
	return ((to - f.hand_world(side)) * float(arm[2])).limit_length(most)


## Release an unthrown living grip in place. The original recovery
## guard remains in downs, which _guards retires when the victim stands.
func pry_grip(f: Fighter) -> bool:
	for g: Dictionary in grips.duplicate():
		if g.f != f or not g.parts.is_empty() or g.has("thrown") or g.mode == "dead":
			continue
		grips.erase(g)
		if g.mode == "lift" and f.state == "down":
			var fall := float(Tuning.arr("knockback.down_s")[0 if int(g.tier) <= DOWN else 1])
			if f.down_timer <= float(g.t) + fall + 0.08:
				f.down_timer = minf(f.down_timer, 0.093)
		return true
	return false


func gripped(f: Fighter) -> bool:
	return grips.any(func(g): return is_same(g.f, f) and (g.parts as Array).is_empty() and not g.has("thrown"))


# ------------------------------------------------------------------------------------------------ flights

func _physics_process(dt: float) -> void:
	clock += dt
	_wards()
	_grips(dt)
	_flights(dt)
	for fid in risers.keys():
		if not risers[fid].step(dt):
			risers.erase(fid)
	_skids(dt)
	_guards()
	_rises()
	_dusts(dt)
	_hats(dt)
	_pvy.clear()


## A warded push (_push): of the stagger the blow adds (Fighter.apply_hit, landed this step or in the next few by HitQueue)
## only knockback.ward_stagger_k stays.
func _wards() -> void:
	if _ward_st.is_empty():
		return
	for fid in _ward_st.keys():
		var e: Dictionary = _ward_st[fid]
		var fo: Variant = e.f
		if not is_instance_valid(fo) or clock > float(e.until):
			_ward_st.erase(fid)
			continue
		var f: Fighter = fo
		if f.stagger > float(e.s):
			f.stagger = float(e.s) + (f.stagger - float(e.s)) * Tuning.f("knockback.ward_stagger_k")
		e.s = f.stagger


## A stagger's feet slide with dust (bible 6.4: "the feet slide with dust"): a puff at each foot every dust_every_s while
## he reels (Stone.dust_at's floor dust, drawing only: nothing here feeds back into physics).
func _dusts(dt: float) -> void:
	if dusts.is_empty():
		return
	var keep := []
	for d: Dictionary in dusts:
		var fo: Variant = d.f
		if not _tracked_body(fo):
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
	var ch: Array = Tuning.arr("knockback.chip_rgb")
	fx_.burst("debris", p, Tuning.i("knockback.dust_n"), Vector3.UP, 0.4, Color(float(ch[0]), float(ch[1]), float(ch[2]), 1.0))   # (the floor's own stone, grey-blue)


func _stars(f: Fighter, fl: Dictionary) -> void:
	fl.stars = true
	PartyThrow.show_stars(f)
	saw_stars.emit(f.slot)


## A wizard knocked down or thrown, followed for flight_s: what he flies into breaks, a wizard he meets is struck and
## knocked over, his landing is a blow (Social.landing_blow / landing_point, as a man thrown in Wrecksmith).
func _flights(dt: float) -> void:
	if flights.is_empty():
		return
	for fid in flights.keys():
		var fl: Dictionary = flights[fid]
		var fo: Variant = fl.f
		if not _tracked_body(fo) or (fo as Fighter).torso.severed:
			flights.erase(fid)
			continue
		var f: Fighter = fo
		fl.t = float(fl.t) - dt
		fl.age = float(fl.get("age", 0.0)) + dt
		_hip_lift(f, fl)
		PartySmash.stuck(f, fl, dt)
		PartySmash.settle(fl)
		crash.feel(f, fl, dt)
		if PartyThrow.head_follows(f, fl):
			_stars(f, fl)
		crash.step(f, fl, dt)
		var tor := f.torso
		var vel := tor.linear_velocity
		var speed := vel.length()
		var peak := float(fl.peak)
		var before: Vector3 = fl.v
		if fl.has("thrower") and not fl.has("helped") and not gripped(f) and PartyThrow.recover(f, float(fl.age) + float(fl.get("held", 0.0)), fl.has("smash")):
			fl.helped = true
			if not risers.has(fid):
				risers[fid] = PartyRise.new(f)
		elif fl.has("smash") and not gripped(f):
			PartySmash.up(f, fl, dt)
			if f.state == "rising" and not risers.has(fid):
				risers[fid] = PartyRise.new(f)   # (it is PartySmash that got him up, against a wall or on a heap: he is followed all the same)
		var recent := false
		if fl.has("thrower") and not fl.has("landed") and not fl.has("slammed"):
			# A hand often meets the wall a step before the torso. Remember
			# the approaching speed briefly while the joints absorb the blow.
			recent = float(fl.age) - float(fl.get("approach", 0.0)) <= 0.11
			if Vector2(before.x, before.z).length() >= 2.4 and (not recent or before.length() >= (fl.launch as Vector3).length()):
				fl.launch = before
				fl.approach = fl.age
				recent = true
		# The map's special thing before all (map_things.gd): whoever flies into it sets it off, however he was thrown.
		if not gripped(f) and MapThings.meet(self, f, fl, fl.launch if recent else before):
			continue
		# Furniture first: what he breaks is not a wall to bounce off. (And a man come back off a wall may still come down on a table.)
		if not gripped(f) and _meet_furniture(f, fl, fl.launch if recent else before, dt):
			continue
		if recent and not PartyThrow.open_touch(fl.struck):
			var hit := PartyThrow.contact(f, fl.launch)
			if hit.is_empty() and fl.has("smash"):
				hit = PartySmash.stopped(f, fl, vel)
			if not hit.is_empty() and fl.has("smash") and _through(f, fl, hit):
				continue
			if not hit.is_empty():
				hit.incoming = fl.launch
				fl.slammed = true
				fl.landed = true
				if fl.has("smash"):
					PartySmash.stick(fl, hit.normal, hit.speed)
				else:
					PartyThrow.rebound(f, hit.normal, hit.speed)
				hits.append({"f":f,"what":hit.wall,"part":hit.part,"at":hit.body_at,"wall_at":hit.at,"speed":hit.speed,"J":body_mass(f)*float(hit.speed),"slam":true})
				PartyThrow.show_slam(hit.at, hit.normal, hit.speed)
				fl.stone_t = float(fl.age)
				if PartyThrow.on_the_head(f, hit):
					_stars(f, fl)
				if fl.has("smash"):
					smashed.emit("ward" if hit.wall is AcademyWard else String((hit.wall as Object).get_meta("matter", "stone")), hit.at, -(hit.normal as Vector3), hit.speed)
				crash.crash(f, fl, hit.wall, hit.at, before.length())
				wall_slam.emit(hit.at, hit.normal, hit.speed)
				slammed.emit(f, hit, int(fl.thrower))
		if speed > 3.5 and not fl.has("slammed"):
			_strike_props(f, fl, vel, before)
			_strike_wizards(f, fl, vel)
		fl.peak = maxf(peak, speed)
		# A limb may hit first. During aimed throws a sudden drop in
		# midair is not ground contact and must not silence the wall hit.
		var grounded := not fl.has("thrower") or tor.global_position.y - f.ground_level <= 0.8 * f.S
		if grounded and float(fl.peak) >= Tuning.f("knockback.impact_min_mps") and speed < float(fl.peak) * 0.5 and not fl.has("landed") and not fl.has("crash"):
			fl.landed = true
			var padded := false
			for pad in f.get_tree().get_nodes_in_group(&"springstep_mat"):
				if pad.spring_land(f,float(fl.peak)-speed,before):
					padded = true
					break
			if padded:
				fl.land_age = Tuning.f("knockback.land_hold_s")
			else:
				_land(f, PartySmash.charged(fl, float(fl.peak) - speed), before)
				_skid(f, before, fl.has("smash"))
		if fl.has("landed"):
			# A body lands, it does not bounce: for land_hold_s after it, no part of him goes up faster than land_bounce_mps
			# (what came through the floor's contact in a step was thrown back up at 3-4 m/s).
			fl.land_age = float(fl.get("land_age", 0.0)) + dt
			if float(fl.land_age) <= Tuning.f("knockback.land_hold_s"):
				var bmax := Tuning.f("knockback.land_bounce_mps")
				for q: VoxelPart in f.parts:
					if is_instance_valid(q) and not q.severed and q.linear_velocity.y > bmax:
						q.linear_velocity = Vector3(q.linear_velocity.x, bmax, q.linear_velocity.z)
		if speed > 1.0:
			fl.v = vel
		_tame_loose(f, fl)
		if fl.has("smash"):
			PartySmash.fence(f, fl, dt)
		if float(fl.t) <= 0.0:
			PartySmash.done(fl)
			for q: VoxelPart in f.parts:
				if is_instance_valid(q):
					q.continuous_cd = false
			flights.erase(fid)


## The first hip_lift_s of a throw: his hips and trunk carry the lift (his centre of mass's upward speed held to the push's
## own, less gravity, by impulses on the trunk and the thighs alone, at most hip_lift_max in all): the hips rise first, the arc has its apex and then
## its drop (no puppet sliding at one height; the legs' first contact with the floor and their joints ate it in a step).
func _hip_lift(f: Fighter, fl: Dictionary) -> void:
	var age := float(fl.age)
	if age > Tuning.f("knockback.hip_lift_s") or float(fl.get("vy0", 0.0)) <= 0.0:
		return

	var want := float(fl.vy0) - f.gravity * age
	var now := com_velocity(f).y
	if now >= want:
		return
	var subs := []
	var ms := 0.0
	for nm in ["torso", "thighL", "thighR"]:
		var q: VoxelPart = f.by_name.get(nm)
		if q != null and is_instance_valid(q) and not q.severed:
			subs.append(q)
			ms += q.mass
	if ms <= 0.0:
		return
	var add := minf(want - now, Tuning.f("knockback.hip_lift_max") - float(fl.get("lifted", 0.0)))
	if add <= 0.0:
		return
	fl.lifted = float(fl.get("lifted", 0.0)) + add
	var dvy := add * body_mass(f) / ms
	var top := Tuning.f("knockback.vy_max")
	for q: VoxelPart in subs:
		# the caps hold here too: no part the lift carries goes up faster than vy_max
		# (a push this step is not in the part's velocity until the step is solved: _pvy holds what it gave)
		var e: Array = _pvy.get(q.get_instance_id(), [-1, 0.0])
		var pend := float(e[1]) if int(e[0]) == Engine.get_physics_frames() else 0.0
		var d := minf(dvy, maxf(0.0, top - q.linear_velocity.y - pend))
		q.apply_central_impulse(Vector3.UP * d * q.mass)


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
		if not is_instance_valid(ch) or not (ch is RigidBody3D):
			continue
		var b := ch as RigidBody3D
		# Chunk.all unregisters at PREDELETE, after a parent's remove_child.
		if tamed.has(b.get_instance_id()) or not b.is_inside_tree() or b.is_queued_for_deletion():
			continue
		if b.global_position.distance_to(c0) > 1.5 * f.S:
			continue
		tamed[b.get_instance_id()] = true
		var v := b.linear_velocity
		var h := Vector2(v.x, v.z)
		if h.length() > hmax:
			h = h * (hmax / h.length())
		b.linear_velocity = Vector3(h.x, minf(v.y, float(lc[1])), h.y)


# Query the other surface with the flying body's actual torso and head
# volumes. An overlap alone does not identify a limb or a damage point.
# get_rest_info supplies both the contact on the other shape and its index.
func _flight_contacts(f: Fighter, vel: Vector3, mask: int) -> Array:
	var space := f.torso.get_world_3d().direct_space_state
	var ignore: Array[RID] = []
	if mask & VoxelPart.LAYER_BODY:
		for own: VoxelPart in f.parts:
			if is_instance_valid(own):
				ignore.append(own.get_rid())
	var found := []
	# Prefer the paired surfaces reported by the solver. A wrist or shin
	# can lead a tumbling wizard into the target before his head or torso.
	for own: VoxelPart in f.parts:
		if not is_instance_valid(own) or own.severed or own.missing or not own.is_inside_tree():
			continue
		var state := PhysicsServer3D.body_get_direct_state(own.get_rid())
		if state == null:
			continue
		for i in state.get_contact_count():
			var other := state.get_contact_collider_object(i) as CollisionObject3D
			if not is_instance_valid(other) or not (other.collision_layer & mask) or other.get_rid() in ignore:
				continue
			var on := own.host_part(state.get_contact_local_shape(i))
			if not is_instance_valid(on) or on.severed or on.missing:
				continue
			ignore.append(other.get_rid())
			found.append({"collider":other,"shape":state.get_contact_collider_shape(i),
				"at":state.get_contact_collider_position(i),"source":on})
	# At high speed the solver may not have supplied a contact yet. Check
	# the leading volumes through the next tick with the same exclusions.
	var ahead := vel / float(Engine.physics_ticks_per_second)
	var q := PhysicsShapeQueryParameters3D.new()
	q.collision_mask = mask
	q.margin = 0.003
	for p: VoxelPart in [f.torso,f.head]:
		if not is_instance_valid(p) or p.severed or p.missing:
			continue
		var box := BoxShape3D.new()
		box.size = p.half_ext * 2.0
		q.shape = box
		for offset: Vector3 in [Vector3.ZERO,ahead]:
			q.transform = p.global_transform.translated(offset)
			for _overlap in 8:
				q.exclude = ignore
				var r := space.get_rest_info(q)
				if r.is_empty():
					break
				ignore.append(r.rid)
				var b := instance_from_id(r.collider_id)
				if not is_instance_valid(b) or not (r.point as Vector3).is_finite():
					continue
				found.append({"collider":b,"shape":r.shape,"at":r.point,"source":p})
	return found


## A table or a cabinet of the social courts, once a flight each. True when it
## gave way: he flies on through it, slower, and lands (or meets a wall) after.
func _meet_furniture(f: Fighter, fl: Dictionary, incoming: Vector3, dt: float) -> bool:
	var hit := PartyThrow.meet_furniture(f, incoming, fl.struck, dt)
	if hit.is_empty():
		return false
	hits.append({"f":f, "what":hit.wall, "id":(hit.wall as Object).get_instance_id(), "part":hit.part, "source_part":hit.part, "body_at":hit.body_at,
		"at":hit.at, "normal":hit.normal, "speed":hit.speed, "J":hit.J, "furniture":true, "broken":hit.smashed, "prop":true})
	Sfx.play("thud", hit.at, clampf(float(hit.J) / Tuning.f("knockback.prop_sound_J"), 0.5, 1.0))
	impact.emit(f, hit.wall, hit.J)
	crash.crash(f, fl, hit.wall, hit.at, (hit.incoming as Vector3).length())
	if fl.has("smash"):
		fl.smash.things += 1
		smashed.emit("wood", hit.at, (hit.incoming as Vector3).normalized(), hit.speed)
		PartySmash.whip(f, hit.part, hit.incoming)
	if not hit.smashed:
		return false
	var way := PartyThrow.carry_on(f, hit.incoming, hit.normal, float(PartySmash.cfg().carry) if fl.has("smash") else Tuning.f("party.furniture_carry"))
	fl.v = way
	fl.peak = way.length()
	if fl.has("launch"):
		fl.launch = way
		fl.approach = fl.age
	return true


## (party.smash) He is on stone at the speed of a smash. The stone takes the blow it can stand (PartySmash.blow) and its
## neighbours chip. True when it went: he flies on through it, slower, into what is behind.
func _through(f: Fighter, fl: Dictionary, hit: Dictionary) -> bool:
	var wall: Object = hit.wall
	var came: Vector3 = fl.launch
	fl.smash.things += 1
	PartySmash.whip(f, hit.part, came)
	if not wall is Breakable:
		return false
	var b := wall as Breakable
	var J := Tuning.f("knockback.impact_J_k") * body_mass(f) * float(hit.speed)
	var id := b.get_instance_id()
	if not b.broken and not (fl.struck as Dictionary).has(id):
		fl.struck[id] = true
		b.struck(hit.at, PartySmash.blow(b, J), -(hit.normal as Vector3))
	if not b.broken:
		PartySmash.answer(f, fl, b, hit.at, hit.normal, J, hit.speed)
		return false
	hits.append({"f": f, "what": b, "id": id, "part": hit.part, "source_part": hit.part, "at": hit.at, "speed": hit.speed, "J": J, "prop": true, "broken": true})
	crash.crash(f, fl, b, hit.at, came.length())
	smashed.emit("stone", hit.at, -(hit.normal as Vector3), hit.speed)
	impact.emit(f, b, J)
	fl.launch = PartyThrow.carry_on(f, came, hit.normal, float(PartySmash.cfg().stone_carry))
	fl.approach = fl.age
	fl.v = fl.launch
	fl.peak = (fl.launch as Vector3).length()
	return true


func _strike_props(f: Fighter, fl: Dictionary, vel: Vector3, before: Vector3) -> void:
	var found := _flight_contacts(f,vel,VoxelPart.LAYER_WORLD)
	var M := body_mass(f)
	var sp := maxf(vel.length(), before.length())
	for r: Dictionary in found:
		var b = r.get("collider")
		if not (b is Breakable) or (b as Breakable).broken or (fl.struck as Dictionary).has((b as Breakable).get_instance_id()) \
				or (b as Breakable).is_in_group(PartyThrow.FURNITURE) \
				or (b as Breakable).has_meta(&"map_thing"):   # (their own contact rules: _meet_furniture, MapThings.meet)
			continue
		(fl.struck as Dictionary)[(b as Breakable).get_instance_id()] = true
		if fl.has("smash") and (b as Breakable).family != "tile":
			fl.smash.met = {"wall": b, "part": r.source, "at": r.at, "came": before if before.length() > vel.length() else vel, "age": fl.age}
		var J := Tuning.f("knockback.impact_J_k") * M * sp
		var at: Vector3 = r.at
		if fl.has("smash") and (b as Breakable).masonry:
			PartySmash.due(fl, b, at, J, vel.normalized())
		else:
			(b as Breakable).struck(at, J, vel.normalized())
		crash.crash(f, fl, b, at, sp)
		# (A body into a prop: the loudest thing of its moment, the prop's own break or blow on top of its own sound.)
		var info_b: Dictionary = Breakable.KINDS.get((b as Breakable).kind, {})
		var snd: Array = info_b.get("snd", [])
		if snd.size() > 1:
			Sfx.play(String(snd[1] if (b as Breakable).broken else snd[0]), at, clampf(J / Tuning.f("knockback.prop_sound_J"), 0.5, 1.0))
		Sfx.play("thud", at, clampf(J / Tuning.f("knockback.prop_sound_J"), 0.5, 1.0))
		hits.append({"f": f, "what": b, "J": J, "id": (b as Breakable).get_instance_id(), "prop": true, "at":at, "source_part":r.source})
		impact.emit(f, b, J)


func _strike_wizards(f: Fighter, fl: Dictionary, vel: Vector3) -> void:
	var met := []
	var contacts := {}
	for r: Dictionary in _flight_contacts(f,vel,VoxelPart.LAYER_BODY):
		var p: Object = r.collider
		if not (p is VoxelPart) or not is_instance_valid((p as VoxelPart).fighter) or (p as VoxelPart).fighter == f:
			continue
		var of = (p as VoxelPart).fighter
		if not (of is Fighter) or not (of as Fighter).alive or (fl.struck as Dictionary).has(of.get_instance_id()) or met.has(of):
			continue
		if fl.has("thrower") and ((of as Fighter).untouchable or guarded(of)):
			continue
		var receiver := (p as VoxelPart).host_part(int(r.shape))
		if not is_instance_valid(receiver) or receiver.fighter != of or receiver.missing or receiver.severed:
			continue
		contacts[of] = {"part":receiver,"at":r.at,"source":r.source}
		met.append(of)
	met.sort_custom(func(a, b): return (a as Fighter).slot < (b as Fighter).slot)
	var sp := vel.length()
	for of: Fighter in met:
		var receiver: VoxelPart = contacts[of].part
		var at: Vector3 = contacts[of].at
		(fl.struck as Dictionary)[of.get_instance_id()] = true
		var bh: Array = Tuning.arr("knockback.body_hit")
		var J := minf(float(bh[1]), float(bh[0]) * sp)
		var dir := vel.normalized()
		var hurt := J * SpellHits.damage_scale(f.slot, of)
		var momentum := 0.5 * body_mass(f) * sp
		if of is Creature:
			# Visitors share LAYER_BODY but have their own rig and recovery. Chip without a second kick.
			var c := of as Creature
			if not c.untouchable:
				c.chip(at, dir, hurt, "", "", Vector3.ZERO, false, false, false)
			CreatureKnock.receive(self, null, c, receiver, momentum, dir, at, false, at)
		else:
			var blow := {"impulse": hurt, "type": "blunt", "hardness": 0.5, "sharpness": 0.0, "point": at, "dir": dir, "nosever": true}
			if fl.has("smash") and not PartySmash.thrown(of):
				PartySmash.new_toll(of)
			var kept := PartySmash.mark(of, receiver, blow) if fl.has("smash") else []
			of.apply_hit(receiver, blow)
			if fl.has("smash"):
				PartySmash.spare(of, kept)   # (whoever he is thrown against gets up again too)
			# A man flying into another takes him off his feet (Wrecksmith's flying_hits).
			if (of.state == "stand" or of.state == "rising") and not guarded(of):
				of.fall(float(Tuning.arr("knockback.down_s")[0]), true)
			if of.state == "down" or of.state == "rising":
				downs[of.get_instance_id()] = of
			_push(self, of, momentum, dir, Vector3.ZERO, receiver, at, false, null)
		hits.append({"f": f, "what": of, "J": J, "part":receiver, "at":at, "source_part":contacts[of].source})
		Sfx.play("thud", at, clampf(J / 40.0, 0.3, 1.0))   # (two bodies meet)
		impact.emit(f, of, J)


## Landed on the floor from a throw: he does not stop dead. For skid[1] s each part on him keeps at least its share of
## skid[0] x the horizontal speed he landed with (along it, fading to nothing), so he slides on 0.5-1 m; a puff of the
## floor's dust where his trunk, his hips and his head strike. Not into a wall or a prop: only a landing on the floor
## (his trunk low, coming down).
## `smash`: he ploughs (party.smash skid), and the floor shows it.
func _skid(f: Fighter, pv: Vector3, smash := false) -> void:
	var h := Vector3(pv.x, 0.0, pv.z)
	if h.length() < 1.0 or pv.y > 0.5 or f.torso.global_position.y > 0.45 * f.S:
		return
	var sk: Array = PartySmash.cfg().skid if smash else Tuning.arr("knockback.skid")
	var dir := h.normalized()
	var space := f.torso.get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.create(f.torso.global_position, f.torso.global_position + dir * 0.6 * f.S, VoxelPart.LAYER_WORLD)
	if not space.intersect_ray(ray).is_empty():
		return   # (against a wall or a prop: he stops there)
	if smash:
		smashed.emit("floor", Vector3(f.torso.global_position.x, f.ground_level + 0.03, f.torso.global_position.z), dir, h.length())
	skids.append({"f": f, "t": float(sk[1]), "T": float(sk[1]), "dir": dir, "v": h.length() * float(sk[0])})
	for nm in ["torso", "thighL", "head"]:
		var q: VoxelPart = f.by_name.get(nm)
		if q != null and is_instance_valid(q) and not q.severed:
			puffs += 1
			_puff(Vector3(q.global_position.x, 0.03, q.global_position.z))


func _skids(dt: float) -> void:
	if skids.is_empty():
		return
	var keep := []
	for e: Dictionary in skids:
		var fo: Variant = e.f
		if not _tracked_body(fo):
			continue
		var f: Fighter = fo
		e.t = float(e.t) - dt
		if float(e.t) <= 0.0 or f.state != "down":
			continue
		var dir: Vector3 = e.dir
		var want := float(e.v) * float(e.t) / float(e.T)
		for q: VoxelPart in f.parts:
			if not is_instance_valid(q) or q.severed or q.global_position.y > 0.5 * f.S:
				continue   # (only what lies on the floor slides: nothing is carried through the air)
			var along := q.linear_velocity.dot(dir)
			if along < want:
				q.apply_central_impulse(dir * (want - along) * q.mass * minf(1.0, dt * 30.0))
		keep.append(e)
	skids = keep


func _land(f: Fighter, drop: float, pv: Vector3) -> void:
	if not f.alive:
		return
	var J := Social.landing_blow(drop) * CrashWounds.floor_share(flights.get(f.get_instance_id(), {}))   # (the crash before it and this are one fall)
	if f.has_meta(&"ord_drop_mass"):
		var ballast: Variant = f.get_meta(&"ord_drop_mass")
		if is_instance_valid(ballast):
			J *= float(ballast.landing_factor(f,drop))
	var dir: Vector3 = -pv.normalized() if pv.length_squared() > 1e-4 else Vector3.DOWN
	var smash: bool = flights.get(f.get_instance_id(), {}).has("smash")
	for pk in [[f.torso, 1.0], [f.head, HEAD_SHARE]]:
		var part: VoxelPart = pk[0]
		if part == null or not is_instance_valid(part) or part.severed or not f.alive:
			continue
		var point := Social.landing_point(part, dir)
		var blow := {"impulse": J * float(pk[1]), "type": "blunt", "hardness": 0.6, "sharpness": 0.0, "point": point, "dir": dir, "nosever": true}
		var kept := PartySmash.mark(f, part, blow) if smash else []
		f.apply_hit(part, blow)
		if smash:
			PartySmash.spare(f, kept)   # (on a back hollowed by earlier throws the floor cut his spine, and he lay there for good)
	hits.append({"f": f, "what": null, "J": J})
	Sfx.play("thud", f.torso.global_position, clampf(J / 40.0, 0.3, 1.0))   # (the landing)
	impact.emit(f, null, J)


## The no-juggling guard (DESIGN "נעילת יריב": "מי שקם מנפילה לא נזרק שוב ושוב", defense.cc_immunity_s): a wizard a push
## took off his feet, or a grip took, is guarded (downs) while he is down, rising, gripped or flying, and for cc_immunity_s
## after he stands again (guard); so is his grip guard (INF until then).
func _guards() -> void:
	if downs.is_empty():
		return
	for fid in downs.keys():
		var fo: Variant = downs[fid]
		if not _tracked_body(fo) or not (fo as Fighter).alive:
			downs.erase(fid)
			grip_guard.erase(fid)
			continue
		var f: Fighter = fo
		if f.state == "stand" and not flights.has(fid) and not gripped(f):
			guard[fid] = clock + Tuning.f("defense.cc_immunity_s")
			if float(grip_guard.get(fid, -1.0)) > clock:
				grip_guard[fid] = clock + Tuning.f("defense.cc_immunity_s")
			downs.erase(fid)


var rise_waits := 0   # (tests) rises put off because he lay in another wizard


## Whether an aimed telekinetic throw of the social rooms has him still: in its flight, or getting up from it.
static func thrown_hard(f: Fighter) -> bool:
	var k := Knockback.current
	if k == null or not is_instance_valid(k):
		return false
	var fid := f.get_instance_id()
	return k.flights.get(fid, {}).has("smash") or k.risers.has(fid)


## Two thrown wizards do not get up through each other: a man about to rise (down_timer nearly out) whose trunk or hips
## lie in another wizard's parts waits rise_wait_s more, and the two are eased apart along the line between their trunks
## (rise_part_mps each, along the floor).
func _rises() -> void:
	if downs.is_empty():
		return
	var dt := 1.0 / float(Engine.physics_ticks_per_second)
	for fid in downs.keys():
		var fo: Variant = downs[fid]
		if not is_instance_valid(fo):
			continue
		var f: Fighter = fo
		if f.state != "down" or f.down_timer > 2.0 * dt or f.torso == null or not is_instance_valid(f.torso):
			continue
		var other := _lying_in(f)
		if other == null:
			continue
		f.down_timer += Tuning.f("knockback.rise_wait_s")
		var d := f.torso.global_position - other.torso.global_position
		d.y = 0.0
		d = d.normalized() if d.length() > 0.01 else Vector3(1, 0, 0)
		var mps := Tuning.f("knockback.rise_part_mps")
		for pr in [[f, d], [other, -d]]:
			var who: Fighter = pr[0]
			for q: VoxelPart in who.parts:
				if is_instance_valid(q) and not q.severed:
					q.apply_central_impulse((pr[1] as Vector3) * mps * q.mass)
		rise_waits += 1


## Another live wizard whose parts his trunk or hips lie in (a sphere about each, LAYER_BODY), or null.
func _lying_in(f: Fighter) -> Fighter:
	var space := f.torso.get_world_3d().direct_space_state
	for pr in [[f.torso, 0.3], [f.by_name.get("thighL"), 0.22], [f.by_name.get("thighR"), 0.22]]:
		var pt = pr[0]
		if pt == null or not is_instance_valid(pt) or (pt as VoxelPart).severed:
			continue
		var sph := SphereShape3D.new()
		sph.radius = float(pr[1]) * f.S
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = sph
		q.collision_mask = VoxelPart.LAYER_BODY
		q.transform = Transform3D(Basis.IDENTITY, (pt as VoxelPart).global_position)
		for r: Dictionary in space.intersect_shape(q, 16):
			var c = r.get("collider")
			if c is VoxelPart and is_instance_valid((c as VoxelPart).fighter) and (c as VoxelPart).fighter != f and (c as VoxelPart).fighter is Fighter and ((c as VoxelPart).fighter as Fighter).alive:
				return (c as VoxelPart).fighter
	return null
