extends "res://scripts/duel/pairs/amber_pack.gd"
## One hunter and two opportunities, each at a stationary, announced
## angle. A bite must cover the final distance with its actual hull.
const Rim := preload("res://scripts/duel/pairs/portal_lip.gd")
const Path := preload("res://scripts/duel/pairs/open_grave_exit.gd")
var gates := []
var chase := {}
var passes := 0
var stranded := false
var next_gate_at := 0.0


func release_look() -> Dictionary:
	return {"chunks":[TEAL,OCHRE],"sparks":[GOLD,TEAL],"light":Rim.JADE,"n":12}


func burst() -> void:
	introduce(start_at+flat_aim()*0.78,flat_aim(),float(cfg.rush_s))


func nova() -> void:
	introduce(start_at+across*0.81,flat_aim(),float(cfg.pet_s))


func raise() -> void:
	var a := spot_ahead()
	if a.is_finite():
		center = a
		introduce(a+across*0.68,flat_aim(),float(cfg.pet_s))


func _face(f: Fighter) -> Vector3:
	var pane := DuelWard.of_fighter(f)
	return pane.facing() if is_instance_valid(pane) else Vector3(sin(f.yaw),0.0,cos(f.yaw))


func _safe(pet: Pet,at: Vector3,exit: Vector3,dir: Vector3) -> bool:
	var foot := pet.floor_at(Vector3(exit.x,at.y,exit.z))
	if spec.form=="rune" and "--diag-cases-only" in OS.get_cmdline_user_args():
		print("BLINK_SAFE exit=",exit," at=",at," foot=",foot," height_ok=",foot.is_finite() and absf(foot.y-at.y)<=0.18,
			" to_target=",pet.clear_line(exit,at+UP*0.68)," ahead=",pet.clear_line(exit,exit+dir*0.37))
	if not foot.is_finite() or absf(foot.y-at.y)>0.18 or not pet.clear_line(exit,at+UP*0.68):
		return false
	var ward: Variant = court.ward
	if ward!=null and (exit.x<ward.x0+0.32 or exit.x>ward.x1-0.32 or exit.z<ward.z0+0.32 or exit.z>ward.z1-0.32):
		return false
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = pet.hull.shape
	q.collision_mask = Path.SOLID
	q.exclude = pet.ignored()
	q.transform = Transform3D(Basis.IDENTITY,exit)
	if spec.form=="rune" and "--diag-cases-only" in OS.get_cmdline_user_args():
		print("BLINK_HULL ",get_world_3d().direct_space_state.intersect_shape(q,1))
	if not get_world_3d().direct_space_state.intersect_shape(q,1).is_empty():
		return false
	return pet.clear_line(exit,exit+dir*0.37)


func _within(f: Fighter) -> bool:
	var a := f.torso.global_position
	var gap := (a-center).slide(UP)
	match spec.form:
		"wall":
			return absf(gap.dot(flat_aim()))<float(cfg.wall_m) and absf(gap.dot(across))<float(cfg.half_m)+1.82
		"nova","burst":
			return flat_gap(f,center)<float(cfg.ring_m)
		"raise":
			return flat_gap(f,center)<float(cfg.guard_m)
		"beam":
			return not target_point.is_finite() or flat_gap(f,target_point)<float(cfg.lane_m)
		"bolt":
			return flat_gap(f,ev.lock_point)<float(cfg.lane_m)
	return true


# The hunter waiting under a Rune is itself solid world geometry.
# Keep the ordinary ground mask, depth and slope for everything else.
func _target_ground(pet: Pet,point: Vector3) -> Vector3:
	var reach := maxf(3.0,home.room.drop_m())
	var skip: Array[RID] = [pet.get_rid()]
	var query := PhysicsRayQueryParameters3D.create(point+UP*0.25,point-UP*reach,MASK,skip)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return hit.position if not hit.is_empty() and (hit.normal as Vector3).y>0.5 else Vector3.INF


func _warn(pet: Pet,f: Fighter) -> void:
	var at := _target_ground(pet,f.torso.global_position)
	if spec.form=="rune" and "--diag-cases-only" in OS.get_cmdline_user_args():
		var point := f.torso.global_position
		var ray := PhysicsRayQueryParameters3D.create(point+UP*0.25,point-UP*maxf(3.0,home.room.drop_m()),MASK)
		var arena := get_world_3d().direct_space_state
		var raw := arena.intersect_ray(ray)
		var ignore_self := pet.ignored()
		ray.exclude = ignore_self
		var floor_hit := arena.intersect_ray(ray)
		print("BLINK_FLOOR fighter=",point," facing=",_face(f)," hunter=",pet.global_position," jaw=",pet.global_position+pet.hull.position,
			" at=",at," self=",raw.get("rid",RID()) in ignore_self," object=",raw.get("collider"),
			" other_at=",floor_hit.get("position")," other=",floor_hit.get("collider"))
	if not at.is_finite() or not pet.clear_line(at+UP*0.81,f.torso.global_position):
		return
	var flank := float(cfg.flank_rad)*(1 if passes==0 else -1)
	var dir := _face(f).rotated(UP,flank)
	var length_ := float(cfg.gate_m) if passes==0 else float(cfg.retry_m)
	var y := 0.67
	var card: Dictionary = ev.get_meta(&"ord_rolled_mouth",{})
	if get_meta(&"rolled_receipt","")=="space+chaos" and card.get("order","")=="space+beasts" and passes==0:
		dir = _face(f)
		match card.get("side","behind"):
			"beside":
				dir = dir.rotated(UP,PI*0.5*float(card.get("flip",1.0)))
			"above":
				y = 2.29
				length_ = 0.0
			"below":
				y = 0.32
				dir = -dir
			"behind":
				y = 1.08
	var exit := at-dir*length_+UP*y
	var way := exit.direction_to(at+UP*0.33)
	if not _safe(pet,at,exit,way):
		note("no_side",exit)
		pet.retire("denied")
		return
	var delay := Tuning.f("combo.space_exit_telegraph_s") if passes==0 else Tuning.f("combo.blink_beast.telegraph_s")
	gates.append({"pet":pet,"f":f,"at":at,"exit":exit,"way":way,"dir":dir,"due":age+delay})
	cue("charge_hum_rise",exit)
	note("exit",exit)
	note("announced",passes+1)


func _emerge(q: Dictionary) -> void:
	gates.erase(q)
	var pet: Pet = q.pet
	if not is_instance_valid(pet) or pet.dead:
		return
	if not is_instance_valid(q.f) or not can_bite(q.f,pet.prey) or not _safe(pet,q.at,q.exit,q.way):
		pet.retire("denied")
		return
	passes += 1
	pet.global_position = q.exit-pet.hull.position
	pet.face = q.dir
	pet.reset_physics_interpolation()
	splash(q.exit,q.way,12,1.83,0.06,[TEAL,GOLD],0.71)
	cue("bubble_out",q.exit)
	q["end"] = age+float(cfg.lunge_s)
	chase = q
	note("blink",passes)


func _stop(pet: Pet) -> void:
	chase = {}
	if passes>=mini(2,int(Tuning.value("lab.freefall").pass_limit)):
		if spec.form=="raise":
			pet.retire("spent")
		else:
			pet.until = minf(pet.until,age+0.49)
			pet.ready_at = pet.until
	else:
		next_gate_at = age+float(cfg.rest_s)
		if spec.form=="nova" or spec.form=="burst":
			pet.prey = 0


func _lunge(pet: Pet,dt: float) -> void:
	var q := chase
	if not is_instance_valid(q.f) or not can_bite(q.f,pet.prey) or age>=float(q.end):
		_stop(pet)
		return
	var jaw := pet.global_position+pet.hull.position
	var f: Fighter = q.f
	var p := brushes(f,jaw,float(cfg.bite_m))
	if is_instance_valid(p) and p.fighter==f and not p.severed and not p.missing:
		var pt := p.to_global(p.to_local(jaw).clamp(-p.half_ext,p.half_ext))
		if pet.clear_line(jaw,pt) and pet.clear_line(q.exit,pt):
			# A Ward answers the advertised angle, including an overhead
			# lucky exit, before the short physical tackle.
			if warded(f,q.way,pt,"space"):
				pet.retire("repelled")
				chase = {}
				return
			if strike_pet(pet,{"p":p,"at":pt,"f":f}):
				note("angle",q.exit)
			_stop(pet)
			return
	var goal: Vector3 = q.at+UP*0.33
	var move := (goal-jaw).limit_length(dt*float(cfg.step_mps))
	if move.length()<0.028 or pet.move_and_collide(move)!=null:
		_stop(pet)


func _return_to_sender(pet: Pet,dt: float) -> void:
	if pet.prey!=0:
		advance(pet,dt)


func advance(pet: Pet,dt: float) -> void:
	if stranded or not gates.is_empty() or age<next_gate_at:
		return
	if not chase.is_empty():
		_lunge(pet,dt)
		return
	if passes>=2:
		return
	var q := pet.choose(float(cfg.seek_m),false)
	if not q.is_empty() and _within(q.f):
		_warn(pet,q.f)


func maintain(_dt: float) -> void:
	if gates.is_empty():
		return
	var q: Dictionary = gates[0]
	if not is_instance_valid(q.pet) or q.pet.dead:
		gates.clear()
	elif age>=float(q.due):
		_emerge(q)


func arcane(at: Vector3,r: float) -> void:
	for q: Dictionary in gates.duplicate():
		if q.exit.distance_to(at)<=r+0.48 and sees(at,q.exit):
			gates.clear()
			stranded = true
			if is_instance_valid(q.pet) and not q.pet.dead:
				q.pet.until = minf(q.pet.until,age+0.41)
			note("sealed",at)


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	super(school,at,r,energy,from)
	if school!="psychic":
		return
	for q: Dictionary in gates.duplicate():
		if is_instance_valid(q.pet) and not q.pet.dead and q.exit.distance_to(at)<r+0.54 and sees(at,q.exit):
			q.pet.retire("scared")
	if pets.is_empty():
		gates.clear()
		chase = {}


func leave() -> void:
	gates.clear()
	chase.clear()


func paint(out: Array) -> void:
	super(out)
	var t := 0.0 if quiet else age
	for q: Dictionary in gates:
		Rim.lip(out,q.exit,q.way,0.48,t,1.0)
		for i in 7:
			var n := UP if absf(q.way.y)<0.8 else across
			var tooth := n.rotated(q.way,i*TAU/7.0)
			Ink.line(out,q.exit+tooth*0.47,q.exit+tooth*0.31+q.way*0.11,0.072,PAPER,0.56)
	for pet: Pet in pets:
		if not is_instance_valid(pet) or pet.dead:
			continue
		var nose := pet.global_position+pet.hull.position
		var x := pet.face.cross(UP)
		var jaw := 0.13+0.19*clampf(1.0-(age-pet.snap)*5.6,0.0,1.0)
		Ink.line(out,nose-pet.face*0.48,nose+pet.face*0.13,0.36,OCHRE)
		for i: int in [-1,1]:
			var tip: Vector3 = nose+pet.face*0.31+UP*i*jaw
			Ink.line(out,nose,tip,0.131,OCHRE)
			Ink.line(out,tip,tip-UP*i*0.086,0.069,PAPER)
			var eye: Vector3 = nose+x*i*0.14+UP*0.13
			Ink.line(out,eye,eye+UP*0.21+x*i*0.13-pet.face*0.11,0.116,DASH)
			out.append(VoxelShape.cube(eye+pet.face*0.12,0.077,TEAL,1.13))
