class_name CreatureKnock
extends RefCounted
## The creature side of Knockback (docs/bestiary/REACTIONS.md 2.0-2.3): Knockback._hit / _blast / _grip hand a creature here (one
## branch, `f is Creature`) with the push they computed by the wizard's own model (hit_P / blast_P on the event's J and its
## school's factor, event_k: a payload's push, a reversed glyph's pull). Here it becomes impulses on the creature's own bodies:
##   take     only take_k of the push reaches the body (CreatureReactData.take_for: the take rule, x blast_take_x for a blast; a
##            vapour body its energy or solid share)
##   mount    the push turns into the speed of its tier point by how it is held (CreatureReactData.conv: free / hover / liquid /
##            chain as a free body, hung swings about its hook, lever rocks about its base, rooted bends and never travels)
##   tier     its own ladder [a, b, c] in its phase (KnockbackModel.tier_for with its tiers; a point hit knocks down from
##            hit_down_k x b; a stagger held to stagger_dv_k x b), the school's named answer (air on a moth: it flies) and its
##            max tier (a bell never flies), held to a stagger while guarded (no juggling: cc_immunity_s after it stands)
##   motion   rock: a lean on its tier point (the flinch is CreatureReact's); stagger: drive off for reel_s, the body carried;
##            knockdown / fly: drive off, its upright lock let go, pitched over by knockback.pitch_radps, lifted by
##            knockback.tier_lift, down for down_s then its own get-up (getup_s; CreatureReact); telekinesis grips first (held
##            tk_hold_s feet down, or lifted at tk_float_mps for tk_grip_s) then throws as one piece (never a gust)
## Every push is recorded as a wizard's is (Knockback.record, the `pushed` signal, c.last_knock) with "creature": true, and
## answered by CreatureReact.answer (flinch, cry, interrupt, flash) in the same step. Deterministic: no RNG; parts in c.parts order.

const ROCK := KnockbackModel.ROCK
const STAGGER := KnockbackModel.STAGGER
const DOWN := KnockbackModel.DOWN
const FLY := KnockbackModel.FLY


## Knockback._hit for a creature: the point hit's push P (N s, signed: a pull is negative) on `part` at `at`.
static func on_hit(k: Knockback, ev: HitEvent, c: Creature, part: VoxelPart, J: float, at: Vector3, way_in := Vector3.ZERO) -> Dictionary:
	if c == null or not is_instance_valid(c) or part == null or not is_instance_valid(part):
		return {}
	var dir := Knockback.clamp_way(way_in) if way_in.length() > 1e-4 else SpellHits.dir_of(ev)
	var P := Knockback.hit_P(J, Knockback.event_k(ev))
	if ev.get_meta(&"ord_emerald_plug",0)==part.get_instance_id() and P!=0.0:
		var focused := minf(absf(P)*Tuning.f("combo.emerald_lens.focus"),c.react_mass()*Tuning.f("combo.max_push"))
		P = signf(P)*maxf(absf(P),focused)
	if P < 0.0:
		dir = -dir
	return receive(k, ev, c, part, absf(P), dir, at, false, at)


## Knockback._blast for a creature: away from ev.point from its nearest face, falling off with the distance.
static func on_blast(k: Knockback, ev: HitEvent, c: Creature) -> Dictionary:
	if c == null or not is_instance_valid(c) or not is_instance_valid(c.torso):
		return {}
	var d := Knockback.blast_d(ev, c)
	if d >= ev.radius_m:
		return {}
	var ek := Knockback.event_k(ev)
	var a := Knockback.com(c) - ev.point
	a = a.normalized() if a.length() > 0.001 else Vector3.UP
	if ek < 0.0:
		a = -a
	var P := absf(Knockback.blast_P(ev.momentum(), ek, d, ev.radius_m))
	if P <= 0.0:
		return {}
	return receive(k, ev, c, null, P, a, ev.point, true, ev.point, [d, ev.radius_m])


## The push `P` (N s, before the take) along `way` (unit) reaches creature `c`. Returns the record {P, dv, tier, dir, at, ...}.
static func receive(k: Knockback, ev: HitEvent, c: Creature, part: VoxelPart, P: float, way: Vector3, at: Vector3, blast: bool, centre: Vector3, blast_dr: Array = []) -> Dictionary:
	if P <= 0.0 or not is_instance_valid(c.torso):
		return {}
	var rx := c.reactor()
	var row := c.react_row()
	var school := ev.school if ev != null else ""
	var sk := absf(Knockback.event_k(ev)) if ev != null else Tuning.f("knockback.tier_ref_k")
	var point := not blast
	var take := CreatureReactData.take_for(row, school, blast)
	var M := c.react_mass()
	var raw := P * take * CreatureReactData.conv(row, point, M)
	var phase := CreatureReactData.phase_of(row, c.memory)
	var res := CreatureReactData.ladder(row, school, raw, sk, point, phase)
	var dv := float(res[0])
	var tier := int(res[1])
	if c.alive and (c.has_meta(&"ord_gravepost") or c.has_meta(&"ord_drag_root")):
		dv = Knockback.gravepost_speed(dv)
		tier = ROCK
	var t := CreatureReactData.tiers(row, phase)
	var live := c.alive
	var held := live and rx.guarded()
	if held and tier > STAGGER:
		tier = STAGGER   # (no juggling: down, rising, or risen a moment ago, a push never fells it again)
		dv = minf(dv, CreatureReactData.f("stagger_dv_k") * float(t[1]))
	var lying := held and rx.lying()
	if lying:
		dv = minf(dv, float(t[0]) * CreatureReactData.f("lying_k"))
	var mount := String((row.mount as Array)[0])
	var flat := Vector3(way.x, 0.0, way.z)
	var hdir := flat.normalized() if flat.length() > 0.001 else Vector3.ZERO
	var lifts: Array = Tuning.arr("knockback.tier_lift")
	var lift := 0.0 if lying else float(lifts[tier])
	var hfrac := 1.0
	if blast:
		lift += Tuning.f("knockback.blast_lift") + maxf(0.0, way.y)
		hfrac = flat.length()
	elif flat.length() <= 0.3:
		hdir = way   # (straight down or up: along it, the floor takes what goes into it)
		lift = 0.0
	var v := hdir * dv * hfrac + Vector3.UP * dv * lift
	v.y = minf(v.y, Tuning.f("knockback.vy_max"))
	if live and c.has_meta(&"hour_grip"):
		v = c.get_meta(&"hour_grip").pace(c, v)
	if c.has_meta(&"ord_warp_weft"):
		var weave: Variant = c.get_meta(&"ord_warp_weft")
		if is_instance_valid(weave):
			v = weave.stride(c,v)
	var tk: bool = live and ev != null and school == "telekinesis" and ev.get_meta(&"mark_motion", school) == school and not c.has_meta(&"ord_gravepost") and not c.has_meta(&"ord_drag_root")
	var info := {"f": c, "P": snappedf(P * take, 0.01), "dv": snappedf(dv, 0.001), "tier": tier, "dir": v.normalized() if v.length() > 0.0001 else way,
		"at": at, "blast": blast, "tk": tk, "school": school, "v": v, "held": held, "creature": true, "mount": mount,
		"take": snappedf(take, 0.001), "phase": phase, "raw": raw, "cut": ev != null and ev.kind == "cut", "part": String(part.part_name) if part != null else ""}
	if not live:
		_carry(c, v, part, at, 0.0)   # (a corpse: its pieces are pushed as loose things)
	elif tk:
		rx.grip(v, tier, info)   # (CreatureReact holds, then throws: _throw)
	else:
		apply_motion(c, v, tier, part, at, mount, way, blast, centre)
		rx.on_push(info)
	c.last_knock = info
	if k != null and is_instance_valid(k):
		k.record.append(info)
		if k.record.size() > 64:
			k.record.pop_front()
		k.pushed.emit(c, info)
	CreatureReact.answer(c, ev, info, part, at)
	return info


## The tier's motion on the bodies (no TK: CreatureReact._throw calls this once the grip lets go).
static func apply_motion(c: Creature, v: Vector3, tier: int, part: VoxelPart, at: Vector3, mount: String, way: Vector3, blast: bool, centre: Vector3) -> void:
	var dv := v.length()
	if mount == "rooted":
		# A rooted body never travels: it bends at the struck parts and springs back (bend_back_s; CreatureReact).
		var axis := Vector3.UP.cross(Vector3(way.x, 0.0, way.z).normalized()) if Vector3(way.x, 0.0, way.z).length() > 0.05 else Vector3.ZERO
		var bend := CreatureReactData.f("rooted_bend_rad_per_mps") * dv
		for q: VoxelPart in c.parts:
			if is_instance_valid(q) and q != c.torso and q.alive_count > 0 and not q.severed:
				q.angular_velocity += axis * bend / maxf(0.05, CreatureReactData.f("bend_back_s")) * 0.5
		return
	var share := 0.0
	if part != null and is_instance_valid(part) and not blast:
		share = Tuning.f("knockback.rock_point_share") if tier == ROCK else Tuning.f("knockback.point_share")
	if tier >= DOWN:
		c.unlock_upright()
	_carry(c, v * (1.0 - share), null, at, 0.0)
	if share > 0.0:
		# The share at the hit point turns it (a hit on one wing turns the moth), held to what a part may take.
		var on: VoxelPart = part
		var Jp := v * c.total_mass() * share
		var cap := Tuning.f("knockback.part_dv_max") * on.mass
		if Jp.length() > cap:
			Jp = Jp * (cap / Jp.length())
		on.apply_impulse(Jp, at - on.global_position)
	if tier >= DOWN:
		var vh := Vector3(v.x, 0.0, v.z)
		if vh.length() > 0.05:
			var axis2 := Vector3.UP.cross(vh.normalized())
			c.torso.angular_velocity += axis2 * float(Tuning.arr("knockback.pitch_radps")[tier])
		for q: VoxelPart in c.parts:
			if is_instance_valid(q):
				q.continuous_cd = true   # (thrown: no body of it goes through a wall)


## The speed `v` on every live body by its mass (the assembly moves as one); `part` alone if given.
static func _carry(c: Creature, v: Vector3, part: VoxelPart, at: Vector3, _unused: float) -> void:
	var pmax := Tuning.f("knockback.part_dv_max")
	var vv := v.limit_length(pmax)
	if part != null and is_instance_valid(part):
		part.apply_impulse(vv * part.mass, at - part.global_position)
		return
	for q: VoxelPart in c.parts:
		if is_instance_valid(q) and q.alive_count > 0:
			q.sleeping = false
			q.apply_central_impulse(vv * q.mass)
