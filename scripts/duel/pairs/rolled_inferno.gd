extends "res://scripts/duel/pairs/pair_forms.gd"
## Fire doubled is handled by the ordinary caster outside the ordered
## registry. This private version stays in the paid draw and its cap.
const IVORY := Color("fffedb")
const RIND := Color("ff7427")
var vents := []
var stream_now := {}
var next_vent := 0.0



func release_look() -> Dictionary:
	return {"chunks":[IVORY,RIND],"light":IVORY,"sparks":[RIND],"n":15}


func _dry(p: VoxelPart) -> void:
	if is_instance_valid(Matter.current):
		Matter.current.add_part(p,"wet",-float(Matter.current.read(p).wet))


func _brand(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,k := 1.0) -> void:
	if retired or f==source or not home.can_hit(f) or not is_instance_valid(p) or p.severed or p.missing:
		return
	if struck.has(f.get_instance_id()) or DuelDodge.passing(f) or (not f is Creature and friend(f)):
		return
	var way := d.normalized() if not d.is_zero_approx() else flat_aim()
	var foot := ground(f.torso.global_position)
	if warded(f,way,at,"fire") or (foot.is_finite() and home.soaked(foot)):
		return
	var h := blow(f,p,at,way,budget*k,"fire","burn",float(cfg.heat)*k)
	if h==null:
		return
	h.set_meta(&"bone_safe",true)
	_dry(p)
	home.touch("fire","burn",at,h.momentum(),ev.tip,self)
	var push := way.slide(UP).normalized()
	if push.is_zero_approx():
		push = flat_aim()
	pay_off(f,push+UP*0.17,float(cfg.recoil_mps)*sqrt(k),{"kind":"flame","climb_s":0.09,"burn_s":float(cfg.burn_s),"linger_s":1.5},"fire")
	note("white_heat",p)
	splash(at,UP,13,2.1,0.061,[RIND,IVORY],0.44)


func _ball(t: float,_speed: float) -> Array:
	var out := [VoxelShape.cube(Vector3.ZERO,0.176,IVORY,1.4)]
	for i in 8:
		var a := TAU*i/8.0
		var v := Vector3(cos(a),sin(a),0.0)
		out.append(VoxelShape.cube(v*0.107+Vector3.BACK*(0.054+sin(14.0*t+i)*0.028),0.072,RIND,0.83))
	return out


func _shot(d: Vector3) -> void:
	var p := throw_body("fire",budget,_impact,_ball,ev.tip,d)
	if p!=null:
		p.hits = p.bounces+1
		p.can_sever = false


func bolt() -> void:
	_shot(ev.aim_dir)


func burst() -> void:
	for i in range(-1,2):
		_shot(ev.aim_dir.rotated(UP,i*float(cfg.spread)))


func _impact(p: SolidPieces.Piece,hit: Dictionary) -> void:
	if retired or not hit.get("first",false) or hit.get("curtain",false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit:
		note("ward")
		return
	if hit.body:
		_brand(hit.fighter,hit.part,hit.at,hit.dir,0.63 if spec.form=="burst" else 1.0)
	else:
		_bore(hit.at,hit.get("collider"),hit.dir)
	splash(hit.at,hit.normal,14,3.1,0.055,[IVORY,RIND],0.46)


func _bore(at: Vector3,collider: Variant,d: Vector3) -> void:
	home.touch("fire","burn",at,budget,ev.tip,self)
	if collider is Breakable and is_instance_valid(collider) and not collider.broken:
		collider.struck(at,budget*float(cfg.pit_k),d)
		note("bored",at)


func nova() -> void:
	for q: Array in near(source.torso.global_position,spec.radius_m):
		var p: VoxelPart = q[2]
		_brand(q[0],p,p.global_position,source.torso.global_position.direction_to(p.global_position))


func wall() -> void:
	vents = row(int(cfg.vents),spec.radius_m)


func raise() -> void:
	var at := spot_ahead()
	if at.is_finite() and sees(ev.tip,at+UP*0.36):
		vents = [at]


func rune() -> void:
	var at := spot_ahead()
	if at.is_finite():
		set_trap(at,spec.radius_m)


func imbue() -> void:
	_dry(source.torso)
	set_coat(_reply)


func _reply(h: HitEvent,p: VoxelPart) -> void:
	if retired or not is_instance_valid(p):
		return
	note("shed",p)
	splash(p.global_position,UP,7,1.47,0.049,[IVORY,RIND],0.3)
	for q: Array in near(p.global_position,float(cfg.coat_m)):
		var f: Fighter = q[0]
		if f.slot!=h.caster_id and not (f is Creature and h.has_meta(&"attacking_creature") and h.get_meta(&"attacking_creature")==f):
			continue
		var limb: VoxelPart = q[2]
		_brand(f,limb,limb.global_position,p.global_position.direction_to(limb.global_position))
		coat = 0.0
		return


func work(dt: float) -> void:
	if retired or not is_instance_valid(source) or not source.alive:
		vents.clear()
		stream_now.clear()
		trap.clear()
		held = -1.0
		coat = 0.0
		return
	stream_now = stream(dt)
	var who := sprung()
	if who!=null:
		var limb := leg(who)
		var foot: Vector3 = trap.at
		if is_instance_valid(limb) and sees(foot+UP*0.15,limb.global_position):
			trap.clear()
			_brand(who,limb,limb.global_position,foot.direction_to(limb.global_position))
	if age>spec.duration_s:
		vents.clear()
	if age<next_vent:
		return
	next_vent = age+float(cfg.check_s)
	if not stream_now.is_empty() and not stream_now.hit.is_empty():
		var hit: Dictionary = stream_now.hit
		if is_instance_valid(hit.get("fighter")):
			_brand(hit.fighter,hit.part,hit.at,stream_now.dir)
		else:
			_bore(hit.at,hit.get("collider"),stream_now.dir)
	for foot: Vector3 in vents:
		var width := float(cfg.pillar_m if spec.form=="raise" else cfg.wall_m)
		for f: Fighter in others():
			if struck.has(f.get_instance_id()) or flat_gap(f,foot)>width:
				continue
			var from := foot+UP*0.9
			var part := brushes(f,from,width+0.35)
			if is_instance_valid(part) and sees(from,part.global_position):
				_brand(f,part,part.global_position,from.direction_to(part.global_position))
		home.touch("fire","burn",foot+UP*0.42,0.0,ev.tip,self)


func busy() -> bool:
	return not vents.is_empty()


func water(at: Vector3,r: float) -> void:
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and p.pos.distance_to(at)<r+p.radius:
			p.state = SolidPieces.GONE
			splash(p.pos,UP,9,1.6,0.084,[IVORY,Color("c0ebf9")],0.37)
	for foot: Vector3 in vents.duplicate():
		if Geometry3D.get_closest_point_to_segment(at,foot,foot+2.1*UP).distance_to(at)<r+0.3:
			vents.erase(foot)
	if not trap.is_empty() and at.distance_to(trap.at)<r+0.15:
		trap.clear()
	if coat>0.0 and brushes(source,at,r)!=null:
		coat = 0.0


func retire() -> void:
	super()
	vents.clear()
	trap.clear()
	stream_now.clear()
	coat = 0.0
	held = -1.0
	for p: SolidPieces.Piece in thrown:
		p.state = SolidPieces.GONE


func paint(out: Array) -> void:
	if not stream_now.is_empty():
		preload("res://scripts/duel/pairs/wing_etch.gd").line(out,stream_now.from,stream_now.to,0.076,IVORY,1.3)
	var anchors := vents.duplicate()
	if not trap.is_empty():
		anchors.append(trap.at)
	for base: Vector3 in anchors:
		var h := 0.15 if spec.form=="rune" else (2.7 if spec.form=="raise" else 1.66)
		for j in 4:
			var v := Vector3.RIGHT.rotated(UP,TAU*j/4.0)
			var height := h*(0.79+0.21*cos(8.0*age+j*1.9))
			for i in 9:
				var u := float(i)/9.0
				var at := base+UP*(0.07+u*height)+v.rotated(UP,u*1.74)*(0.09+0.32*u)
				out.append(VoxelShape.cube(at,lerpf(0.18,0.064,u),IVORY if j%2 else RIND,0.97))
