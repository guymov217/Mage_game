extends "res://scripts/duel/pairs/bone_crawler.gd"
## This is still the severed part. Its own mass, floor collisions,
## momentum and fire spots decide whether a grasp can ever happen.
var victim: Fighter
var line: Node3D
var ankle: VoxelPart


func step(dt: float) -> void:
	age += dt
	var c := owner_cast
	if not alive() or not is_instance_valid(c) or c.retired or not is_instance_valid(c.source) or not c.source.alive or age>float(cfg.life_s):
		retire()
		return
	if not is_instance_valid(victim) or part.fighter!=victim or not part.severed or Hands.buried(c,part.global_position):
		retire()
		return
	if line!=null:
		# Grip applies a slow and deliberately ignores the ordinary
		# rooted-body tear test. This particular leash has two real ends.
		if not is_instance_valid(line) or line.done or not victim.alive or not c.home.can_hit(victim):
			retire()
			return
		if not is_instance_valid(ankle) or ankle.fighter!=victim or ankle.severed or ankle.missing or ankle.is_queued_for_deletion():
			retire()
			return
		var end := ankle.global_position
		if part.global_position.distance_to(end)>float(c.cfg.tear_m) or not c.sees(part.global_position,end):
			retire()
		return
	# A fatal cut can leave a head with no living ankle to hunt.
	# It still twitches, never changes sides and never bites a bystander.
	if not victim.alive:
		if age<0.42 and part.linear_velocity.y<0.42:
			part.apply_central_impulse(UP*part.mass*dt*14.2)
		if age>0.76:
			retire()
		return
	if not c.home.can_hit(victim) or DuelDodge.passing(victim):
		return
	var foot: VoxelPart = c.leg(victim)
	if not is_instance_valid(foot) or foot.severed or foot.missing or not c.sees(part.global_position,foot.global_position):
		return
	var delta := foot.global_position-part.global_position
	var d := delta.slide(UP).normalized()
	if not d.is_zero_approx():
		dir = d
	if delta.length()<=float(cfg.reach_m):
		if not c.warded(victim,dir,foot.global_position,"necromancy"):
			ankle = foot
			line = c.grasp(self,victim,foot)
		if line==null:
			retire()
		return
	var pace := float(cfg.step_mps)*(0.77+sin(age*13.1)*0.23)
	var dv := (dir*pace-part.linear_velocity.slide(UP)).limit_length(float(cfg.step_mps2)*dt)
	if part.part_name.begins_with("shin") or part.part_name.begins_with("thigh"):
		if sin(age*13.1)>0.85 and absf(part.linear_velocity.y)<0.17:
			dv += UP*0.81
	part.apply_central_impulse(dv*part.mass)


func retire() -> void:
	if is_instance_valid(line) and not line.done:
		line.release("still")
	super()


func paint(out: Array) -> void:
	super(out)
	if is_instance_valid(line) and not line.done and is_instance_valid(part):
		var d := part.global_position.direction_to(line.anchor)
		Hands.hand(out,line.anchor-d*0.19,d,dir.cross(UP),0.81,0.89)
