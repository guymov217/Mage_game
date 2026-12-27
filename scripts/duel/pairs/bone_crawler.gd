extends Node
## A summon slot animating the original limb or dead trunk. Never moves
## an attached living part. Killing it leaves the spent matter behind.
const Hands := preload("res://scripts/duel/pairs/bone_hands.gd")
const Growth := preload("res://scripts/duel/pairs/growth.gd")
const UP := Vector3.UP
var owner_cast: Node3D
var part: VoxelPart
var age := 0.0
var dir := Vector3.FORWARD
var done := false
var cfg: Dictionary


static func cold(p: VoxelPart) -> bool:
	return (is_instance_valid(p) and p.is_inside_tree() and not p.missing and not p.freeze and p.alive_count > 0
		and (p.severed or (is_instance_valid(p.fighter) and not p.fighter.alive and p == p.fighter.torso))
		and not p.has_meta(&"ossuary_spent") and not p.has_meta(&"carried_bone")
		and Hands.position({"part":p}).is_finite())


static func nearest(c: Node, at: Vector3, limit: float) -> VoxelPart:
	var bodies := Growth.bodies()
	if c.duel == null:
		for dead: Creature in c.home.room.d.fallen:
			if is_instance_valid(dead) and dead not in bodies:
				bodies.append(dead)
	var selected: VoxelPart
	for f: Fighter in bodies:
		for p: VoxelPart in f.parts:
			if not cold(p):
				continue
			var gap := at.distance_to(p.global_position)
			if gap < limit and c.sees(at + UP * 0.04, p.global_position):
				selected = p
				limit = gap
	return selected


static func enough(c: Node) -> bool:
	if c.duel == null:
		return c.home.room.d.projectiles.summon_space()
	var free_slots := Tuning.i("duel.max_summons")
	for node: Node in c.court.get_children():
		if node.get_meta(&"raised_by", -1) == c.source.get_instance_id() and not node.is_queued_for_deletion():
			free_slots -= 1
	return free_slots > 0


func wake(c: Node3D, p: VoxelPart) -> bool:
	if c.retired or not is_instance_valid(c.source) or not c.source.alive or not cold(p) or not enough(c):
		return false
	if not Hands.spend({"part":p, "piece":null}):
		return false
	cfg = Tuning.value("combo.bone_carrier.crawler")
	owner_cast = c
	part = p
	set_meta(&"raised_by", c.source.get_instance_id())
	c.court.add_child(self)
	if c.duel == null:
		c.home.room.d.projectiles.register_summon(self)
	c.note("crawler", p)
	c.cue("bone_click", p.global_position)
	return true


func retire() -> void:
	if done:
		return
	done = true
	remove_meta(&"raised_by")
	queue_free()


func alive() -> bool:
	return (not done and is_instance_valid(part) and part.is_inside_tree() and not part.missing and not part.freeze
		and (part.severed or (is_instance_valid(part.fighter) and not part.fighter.alive))
		and not part.spots.any(func(s): return s.kind == "fire" and s.t > 0.0))


func step(dt: float) -> void:
	age += dt
	var c := owner_cast
	if not alive() or not is_instance_valid(c) or c.retired or not is_instance_valid(c.source) or not c.source.alive or age > float(cfg.life_s):
		retire()
		return
	var origin := part.global_position
	var gap := INF
	var victim: Fighter
	var toe: VoxelPart
	for f: Fighter in c.others():
		if not f.alive or DuelDodge.passing(f) or (not f is Creature and c.friend(f)):
			continue
		var p: VoxelPart = c.leg(f)
		if not is_instance_valid(p) or p.severed or p.missing:
			continue
		var d := origin.distance_to(p.global_position)
		if preload("res://scripts/duel/pairs/scent_hunt.gd").prefer(f, c.source, victim, d, gap) and c.sees(origin, p.global_position):
			gap = d
			victim = f
			toe = p
	if not is_instance_valid(toe):
		return
	var d := (toe.global_position - origin).slide(UP).normalized()
	if not d.is_zero_approx():
		dir = d
	if gap <= float(cfg.reach_m):
		if not c.warded(victim, dir, toe.global_position, "necromancy"):
			var h: HitEvent = c.blow(victim, toe, toe.global_position, dir, float(c.budget) * float(cfg.bite_k), "necromancy")
			if h != null:
				h.set_meta(&"bone_safe", true)
				h.set_meta(&"school_trial", true)
				h.set_meta(&"crush", float(cfg.pit_m))
				c.pay_off(victim, dir, float(cfg.push_mps) / maxf(0.1, Tuning.f("knockback.gain_hit")), {"kind":"plaster", "colors":[Hands.BONE, Hands.IVORY], "fill":0.08, "climb_s":0.16, "burn_s":0.22, "linger_s":0.42}, "necromancy")
				c.note("ankle", toe)
		retire()
		return
	var pace := float(cfg.step_mps) * (0.77 + sin(age * 13.1) * 0.23)
	var dv := (dir * pace - part.linear_velocity.slide(UP)).limit_length(float(cfg.step_mps2) * dt)
	part.apply_central_impulse(dv * part.mass)


func paint(out: Array) -> void:
	if not alive():
		return
	var at := part.global_position
	for side: float in [-1.0,1.0]:
		var phase := age * 13.1 + side * PI * 0.5
		var wrist := at + dir.cross(UP) * side * 0.149 + dir * cos(phase) * 0.125 + UP * maxf(0.0, sin(phase)) * 0.075
		Hands.hand(out, wrist, dir, -UP, 0.48, 0.55 + 0.36 * sin(phase), side)
		out.append(VoxelShape.cube(wrist + UP * 0.061, 0.078, Color("82f5b4"), 1.02))
