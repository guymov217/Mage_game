extends Node
## A summon slot animating the original limb or dead trunk. Never moves
## an attached living part. Killing it leaves the spent matter behind.
const Hands := preload("res://scripts/duel/pairs/bone_hands.gd")
const Growth := preload("res://scripts/duel/pairs/growth.gd")
const Touch := preload("res://scripts/duel/pairs/bone_touch.gd")
const Rib := preload("res://scripts/duel/pairs/rib_walker_art.gd")
const SNAP_S := 0.16
const UP := Vector3.UP
var owner_cast: Node3D
var part: VoxelPart
var age := 0.0
var dir := Vector3.FORWARD
var done := false
var cfg: Dictionary
var _probe: Touch
var _wind := 0.0
var _jaw := Vector3.INF
var _aim := Vector3.INF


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
			if not cold(p) or not c.court.is_ancestor_of(p) or Hands.buried(c, p.global_position):
				continue
			var gap := at.distance_to(p.global_position)
			if gap < limit and c.sees(at + UP * 0.04, p.global_position):
				selected = p
				limit = gap
	return selected


static func enough(c: Node) -> bool:
	if c.has_meta(&"direct_fang"):
		return false
	if c.get_meta(&"rolled_receipt","")=="chaos+beasts" and c.spec.form=="burst":
		for live: Node in c.court.get_children():
			if not live.is_queued_for_deletion() and "pair" in live and live.get("pair")==c:
				return false
	if c.duel == null:
		return c.home.room.d.projectiles.summon_space()
	var free_slots := Tuning.i("duel.max_summons")
	for node: Node in c.court.get_children():
		if node.get_meta(&"raised_by", -1) == c.source.get_instance_id() and not node.is_queued_for_deletion():
			free_slots -= 1
	return free_slots > 0


func wake(c: Node3D, p: VoxelPart) -> bool:
	if c.retired or not is_instance_valid(c.source) or not c.source.alive or not cold(p) or not c.court.is_ancestor_of(p) or Hands.buried(c, p.global_position) or not enough(c):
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


func _bite(hit: Dictionary) -> void:
	var c := owner_cast
	var p: VoxelPart = hit.part
	var f: Fighter = p.fighter
	if f not in c.others() or not f.alive or DuelDodge.passing(f) or (not f is Creature and c.friend(f)):
		return
	if not c.sees(part.global_position + UP * 0.1, hit.at) or c.warded(f, dir, hit.at, "necromancy"):
		return
	var h: HitEvent = c.blow(f, p, hit.at, dir, float(c.budget) * float(cfg.bite_k), "necromancy")
	if h == null:
		return
	h.set_meta(&"bone_safe", true)
	h.set_meta(&"school_trial", true)
	h.set_meta(&"crush", float(cfg.pit_m))
	c.pay_off(f, dir, float(cfg.push_mps) / maxf(0.1, Tuning.f("knockback.gain_hit")), {"kind":"plaster", "colors":[Hands.BONE, Hands.IVORY], "fill":0.08, "climb_s":0.16, "burn_s":0.22, "linger_s":0.42}, "necromancy")
	c.note("ankle", p)


func _snap() -> void:
	# The jaw rides the physical limb but cannot track a dodging ankle.
	var u := clampf((age - _wind) / SNAP_S, 0.0, 1.0)
	var a := part.global_position + UP * 0.1
	var reach := (_aim - a).limit_length(float(cfg.reach_m))
	var tip := a + reach * smoothstep(0.25, 1.0, u)
	var hit := _probe.first(_jaw, tip)
	_jaw = tip
	if hit.get("blocked", false):
		owner_cast.note("bite_blocked")
	elif not hit.is_empty():
		_bite(hit)
	elif u < 1.0:
		return
	else:
		owner_cast.note("bite_missed")
	retire()



func step(dt: float) -> void:
	age += dt
	var c := owner_cast
	if not alive() or not is_instance_valid(c) or c.retired or not is_instance_valid(c.source) or not c.source.alive or age > float(cfg.life_s):
		retire()
		return
	if _probe != null:
		_snap()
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
		_probe = Touch.new()
		_probe.mount(self, part, 0.084)
		_wind = age
		_aim = toe.global_position
		_jaw = origin + UP * 0.1
		c.note("bite_aim", _aim)
		return
	var pace := float(cfg.step_mps) * (0.77 + sin(age * 13.1) * 0.23)
	var dv := (dir * pace - part.linear_velocity.slide(UP)).limit_length(float(cfg.step_mps2) * dt)
	part.apply_central_impulse(dv * part.mass)


func paint(out: Array) -> void:
	if not alive():
		return
	var at := part.global_position
	if _jaw.is_finite():
		var fold := smoothstep(0.35, 1.0, (age - _wind) / SNAP_S)
		var hinge := _jaw - dir * 0.086
		Rib.bone(out, at, hinge, 0.071, Hands.BONE)
		for sign_y: float in [-1.0, 1.0]:
			var tip := _jaw + UP * sign_y * lerpf(0.069, 0.02, fold)
			Rib.bone(out, hinge, tip, 0.043)
			out.append(VoxelShape.cube(tip, 0.051, Rib.MINT, 1.04))
	for side: float in [-1.0,1.0]:
		var phase := age * 13.1 + side * PI * 0.5
		var wrist := at + dir.cross(UP) * side * 0.149 + dir * cos(phase) * 0.125 + UP * maxf(0.0, sin(phase)) * 0.075
		Hands.hand(out, wrist, dir, -UP, 0.48, 0.55 + 0.36 * sin(phase), side)
		out.append(VoxelShape.cube(wrist + UP * 0.061, 0.078, Color("82f5b4"), 1.02))
