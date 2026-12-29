extends "res://scripts/duel/pairs/amber_pack.gd"
## Both packs have one animal with a real swept hull. A chase never
## retargets a Biter after a coat has identified its actual attacker.
const LILAC := Color("bc94ff")
const VIOLET := Color("7048af")
const BERRY := Color("371d54")
const RIM := Color("f3e7ff")
const SPOT := Color("ffce67")
const Exposed := preload("res://scripts/duel/pairs/flare_reveal.gd")
var shown := false
var chime := 0.0
var previous_paw := Vector3.INF


func release_look() -> Dictionary:
	return {"chunks":[VIOLET,LILAC,PAPER],"sparks":[SPOT,RIM],"light":LILAC,"n":11}


func burst() -> void:
	introduce(start_at+flat_aim()*0.98,flat_aim(),float(cfg.close_s),true)


func nova() -> void:
	introduce(start_at+flat_aim()*0.82,flat_aim(),float(cfg.pet_s))


func raise() -> void:
	introduce(start_at+flat_aim()*0.84,flat_aim(),INF)


func rune() -> void:
	var goal := spot_ahead()
	if not goal.is_finite() or not sees(ev.tip,goal+UP*0.28):
		return
	if introduce(goal-flat_aim()*0.66,flat_aim(),spec.duration_s+float(cfg.pet_s))!=null:
		set_trap(goal,float(cfg.rune_m))


func maintain(_dt: float) -> void:
	if not shown and Exposed.marked(source):
		unmask()
	if pets.is_empty():
		return
	var pet: Pet = pets[0]
	if pet.dead or pet.waiting or not trap.is_empty():
		return
	if age>=chime and (not previous_paw.is_finite() or previous_paw.distance_to(pet.global_position)>0.47):
		previous_paw = pet.global_position
		chime = age+float(cfg.rustle_s)
		cue("blade_air",previous_paw)
		note("rustle",pet.get_instance_id())


func _lane(pet: Pet) -> Dictionary:
	var ask := float(cfg.fan_m) if spec.form=="burst" else float(cfg.seek_m)
	var q := pet.choose(ask,false)
	if q.is_empty() or pet.prey!=0:
		return q
	var offset: Vector3 = (q.at-center).slide(UP)
	match spec.form:
		"wall":
			if absf(offset.dot(across))>float(cfg.half_m)+0.84 or absf(offset.dot(flat_aim()))>float(cfg.wall_m):
				return {}
		"burst":
			if offset.length()>float(cfg.fan_m) or offset.normalized().dot(flat_aim())<0.15:
				return {}
		"nova":
			if (q.at-feet_point()).slide(UP).length()>float(cfg.guard_m):
				return {}
		"beam":
			if target_point.is_finite() and (q.at as Vector3).distance_to(target_point)>float(cfg.tether_m):
				return {}
	return q


func advance(pet: Pet,dt: float) -> void:
	var q := _lane(pet)
	var pace := float(cfg.step_mps)
	if not q.is_empty():
		if q.gap<=float(cfg.bite_m)*sqrt(pet.amount):
			var way: Vector3 = (q.at-pet.global_position).slide(UP).normalized()
			if not way.is_zero_approx():
				pet.face = way
			strike_pet(pet,q)
			return
		pet.walk(q.at,dt,pace)
	elif target_point.is_finite():
		pet.walk(target_point,dt,pace)
	elif spec.form=="wall":
		pet.orbit += dt*3.7
		pet.walk(center-across*cos(pet.orbit)*float(cfg.half_m),dt,pace)
	elif spec.form=="nova":
		pet.orbit += dt*4.2
		pet.walk(feet_point()+flat_aim().rotated(UP,pet.orbit)*1.24,dt,pace)
	elif spec.form in ["bolt","burst"]:
		pet.walk(pet.global_position+pet.face,dt,pace)


func unmask() -> void:
	if shown:
		return
	shown = true
	note("revealed")


func shine_near(at: Vector3,a: Vector3,b: Vector3,width: float) -> bool:
	return Geometry3D.get_closest_point_to_segment(at,a,b).distance_to(at)<=width+0.32


func lit_segment(a: Vector3,b: Vector3,width: float,skin: Fighter) -> void:
	if retired or shown:
		return
	if skin==source:
		unmask()
		return
	for pet: Pet in pets:
		if is_instance_valid(pet) and shine_near(pet.global_position+pet.hull.position,a,b,width):
			unmask()


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	if retired:
		return
	if school=="light":
		lit_segment(at,at+UP*0.76,r,null)
		return
	super(school,at,r,energy,from)


func _den(out: Array,a: Vector3,d: Vector3,k: float) -> void:
	var x := d.cross(UP)
	for s: float in [-1.0,1.0]:
		var toe := a+s*x*0.38*k+UP*0.065
		var fang := toe+(d*0.22+UP*0.26-x*s*0.082)*k
		Ink.line(out,toe,fang,0.079*k,VIOLET)
		Ink.line(out,fang,fang+(UP*0.076-x*s*0.116)*k,0.047*k,RIM,0.81)
		Ink.line(out,toe,a-d*0.37*k+UP*0.053,0.07*k,LILAC,0.61)


func fox(out: Array,a: Vector3,d: Vector3,k: float,stride: float,snap: float,dim := false) -> void:
	var x := d.cross(UP).normalized()
	var fur := BERRY if dim else LILAC
	var ear := VIOLET if dim else RIM
	var sun := VIOLET if dim else SPOT
	var bounce := absf(sin(stride))*0.063
	var chest := a+(d*0.075+UP*bounce)*k
	var hind := a-d*0.135*k
	var head := chest+(d*(0.137+0.118*snap)+UP*(0.118-0.053*snap))*k
	if not dim:
		Ink.line(out,hind,chest,0.211*k,fur)
		out.append(VoxelShape.cube(head,0.207*k,fur,0.0))
		Ink.line(out,chest,head,0.168*k,ear)
	Ink.line(out,head,head+(d*0.16-UP*0.046)*k,0.084*k,ear)
	out.append(VoxelShape.cube(head+(d*0.18-UP*0.05)*k,0.058*k,BERRY,0.0))
	for s: float in [-1.0,1.0]:
		var lid := head+(x*s*0.086+d*0.106)*k
		var tip := head+(x*s*0.121+UP*0.246-d*0.095)*k
		Ink.line(out,head+UP*0.047*k,tip,0.064*k,ear)
		Ink.line(out,lid,tip,0.034*k,fur)
		out.append(VoxelShape.cube(lid,0.059*k,sun,0.73 if dim else 1.21))
		for h: float in [-1.0,1.0]:
			var hip := (hind if h<0.0 else chest)+x*s*0.077*k
			var step := sin(stride)*h*s
			var pad := a+(d*(0.16*h+0.134*step)+x*s*0.11-UP*(0.252-0.089*maxf(cos(stride)*s*h,0.0)))*k
			var bend := hip.lerp(pad,0.49)-d*h*0.068*k
			Ink.line(out,hip,bend,0.073*k,fur)
			Ink.line(out,bend,pad,0.052*k,BERRY if not dim else VIOLET)
	var tails := spec.subject=="beasts"
	for s: float in [-1.0,1.0]:
		var p := hind
		for j in 4:
			var w := 0.042*s if tails else 0.0
			var end := p+(-d*0.085+UP*(0.04+j*0.018)+x*(w+0.023*sin(stride+j)))*k
			Ink.line(out,p,end,(0.061 if dim else 0.1)*k,ear if j==3 else fur)
			p = end
		if not tails:
			break


func paint(out: Array) -> void:
	if not jet.is_empty() and held>=0.0:
		Ink.line(out,jet.from,jet.to,0.068,LILAC,0.91)
	if not trap.is_empty():
		_den(out,trap.at,flat_aim(),1.24)
	if spec.form=="wall":
		for j in 5:
			_den(out,center+across*float(cfg.half_m)*(j-2)*0.5,flat_aim(),0.77)
	if coat>0.0 and is_instance_valid(source):
		var arm := casting_arm()
		if is_instance_valid(arm):
			_den(out,arm.global_position,flat_aim(),0.65)
