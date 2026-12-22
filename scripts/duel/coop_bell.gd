extends RefCounted
## Co-op adaptation of DESIGN "פעמון חי" and docs/bestiary/living_bell.md.
## A Telekinesis Bolt through the warning can hold the swinging bronze for
## three seconds. One capture per bell, even with four wizards firing.
const ID := "living_bell"
const SCHOOL := "telekinesis"
const HOLD := 3.0
# Even the hard wave-nine tell lasted only 0.608 s. At the full
# eight-metre reach, give a prepared average Bolt time to cross the
# aisle after the player reacts, without slowing the ring cadence.
const HEAD_START := 0.5
const VIOLET := Color("ae6aff")
const LILAC := Color("eed8ff")
const INK := Color("593798")
const BRASS := Color("ffd069")


static func prepare(a: Creature) -> void:
	a.memory.original_tell = a.cfg.windup
	a.cfg.windup = float(a.memory.original_tell) + HEAD_START
	a.next_attack -= HEAD_START


static func window(s: Dictionary, now: float) -> float:
	if s.has("grip_age") or now < float(s.started) or now >= float(s.warn_until):
		return 0.0
	return clampf((float(s.warn_until) - now) / (float(s.warn_until) - float(s.started)), 0.0, 1.0)


## Receipt scope is the host's current round. Keep neither the caster nor
## the missile alive, and cap even shots which disperse without contact.
static func track(shots: Dictionary, ev: CastEvent, fx: SpellFx) -> void:
	var spell := ev.spec
	if spell == null or spell.subject != SCHOOL or spell.form != "bolt" or spell.copies != 1 \
			or spell.backfire or not spell.payload.is_empty() or spell.quality != RecognitionResult.Quality.CLEAN \
			or spell.polarity != RecognitionResult.Polarity.NORMAL or ev.result == null or ev.result.echo \
			or ev.result.glyphs.size() != 1 or ev.mana_before <= ev.mana_after or ev.blood_debt > 0.0 \
			or fx.form != "bolt" or fx.school != SCHOOL or not fx.school2.is_empty() or fx.has_meta("mixed_cast"):
		return
	if shots.size() >= Tuning.i("spell_physics.bodies_max"):
		shots.erase(shots.keys()[0])
	shots[fx.id] = weakref(fx)


static func contact(shots: Dictionary, p: SolidPieces.Piece, hit: Dictionary, m: DuelMatch, now: float) -> Creature:
	if not shots.has(p.cast):
		return null
	var fx := (shots[p.cast] as WeakRef).get_ref() as SpellFx
	if fx != null and fx.piece != p:
		return null
	shots.erase(p.cast)
	if fx == null or p.form != "bolt" or p.school != SCHOOL or p.ward_hit or not hit.get("first", false) \
			or hit.get("curtain", false) or hit.get("ward", false) or float(hit.get("J", 0.0)) <= 0.0 \
			or not is_instance_valid(p.caster) or fx.get_meta(&"caster_fighter", null) != p.caster:
		return null
	var slot := p.caster.slot
	if slot < 0 or slot >= m.score.size() or m.wizard(slot).f != p.caster or m.is_out(slot) \
			or not p.caster.alive or m.protected_until[slot] > now:
		return null
	var a := hit.get("fighter") as Creature
	var part := hit.get("part") as VoxelPart
	if not is_instance_valid(a) or a.cid != ID or not a.alive or not m.coop_rules.beasts.active.has(a) \
			or not is_instance_valid(part) or part.severed or not a.bodies.has("clapper") \
			or part not in [a.bodies.get("shell"), a.bodies.clapper]:
		return null
	var s := a.memory
	if s.launched or window(s, now) <= 0.0:
		return null
	s.grip_age = a.age
	s.warn_until = 0.0
	s.target_slot = -1
	a.telegraph = 0.0
	# The normal rig straightens its clapper when staggered. The same
	# state suppresses the release flash. Resume with a full new tell.
	a.cfg.windup = s.original_tell
	a.stagger = HOLD
	a.next_attack = now + HOLD
	return a


static func valid(row: Dictionary) -> bool:
	if not row.has("grip_age"):
		return true
	return row.cid == ID and row.grip_age is float and is_finite(row.grip_age) \
		and row.grip_age >= 0.0 and row.grip_age <= row.age \
		and (row.age - row.grip_age >= HOLD - 0.00001 or row.warn_until == 0.0)


static func restore(a: Creature, row: Dictionary) -> void:
	if row.has("grip_age"):
		a.memory.grip_age = row.grip_age
		a.cfg.windup = a.memory.original_tell
		a.stagger = clampf(HOLD - (a.age - float(row.grip_age)), 0.0, HOLD)
	else:
		a.memory.erase("grip_age")
		a.cfg.windup = float(a.memory.original_tell) + HEAD_START
		a.stagger = 0.0


## The body origin is the yoke, offset from the vulnerable bronze.
## Follow the actual shell and frame its upper waist above the pennant.
static func waist(a: Creature) -> Vector3:
	var shell := a.bodies.get("shell") as VoxelPart
	if not is_instance_valid(shell):
		return (a.bodies.clapper as VoxelPart).global_position
	return shell.global_position + Vector3.UP * minf(0.18, shell.half_ext.y * 0.3)


## A pair of open hands flanks the swinging bell. On contact the fingers
## close on the pendulum. The three brass studs go out one per second.
## No extra meshes, unoccluded markers, flashing lights or camera motion.
static func draw(cubes: Array, a: Creature, eye: Vector3, now: float) -> void:
	var s := a.memory
	var held := s.has("grip_age")
	var left := window(s, now)
	var age := a.age - float(s.get("grip_age", a.age))
	if (held and age >= HOLD) or (not held and left <= 0.0) or not a.bodies.has("clapper"):
		return
	var face := (eye - a.pos()).slide(Vector3.UP).normalized()
	if face.is_zero_approx():
		face = Vector3.BACK
	var side := Vector3.UP.cross(face)
	var clamp_k := smoothstep(0.0, 0.14, age) if held else 0.0
	var clapper := a.bodies.clapper as VoxelPart
	var ball := clapper.global_position - Vector3.UP * maxf(0.0, float(clapper.half_ext.y) - 0.12)
	var at := waist(a).lerp(ball + face * 0.3, clamp_k)
	var gap := lerpf(1.28 + left * 0.18, 0.36, clamp_k)
	for sign_: int in [-1, 1]:
		var out := side * sign_
		var palm := at + out * gap
		for x in 2:
			for y in 3:
				cubes.append(VoxelShape.cube(palm + out * (x * 0.14) + Vector3.UP * ((y - 1) * 0.14), 0.15, VIOLET, 1.15))
		for y in 3:
			var p := palm + Vector3.UP * (0.16 * (y - 1)) - out * 0.12
			var reach := 0.23 + 0.04 * float(y == 1)
			for j in 3:
				var t := j * 0.5
				var hook := p - out * (reach * t) + face * (0.12 * t * t)
				hook.y += (0.05 + y * 0.05) * t * (1.0 - clamp_k)
				cubes.append(VoxelShape.cube(hook, 0.12, LILAC if j == 2 else VIOLET, 1.17))
		for j in 3:
			var thumb := palm + face * 0.14 - Vector3.UP * 0.23 - out * (0.1 * j)
			thumb.y += clamp_k * 0.06 * j
			cubes.append(VoxelShape.cube(thumb, 0.14, LILAC, 1.06))
			var cuff := palm + out * 0.32 + Vector3.UP * (0.18 * (j - 1))
			cubes.append(VoxelShape.cube(cuff, 0.18, INK, 0.9))
			if not held or age < HOLD - j:
				cubes.append(VoxelShape.cube(cuff + face * 0.1, 0.095, BRASS, 1.32))
