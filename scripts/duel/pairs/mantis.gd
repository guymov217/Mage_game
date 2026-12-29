extends "res://scripts/duel/pairs/amber_pack.gd"
## Aim a cheap shot at the hull to bait one real, swept sidestep.
## Once the insect has committed it cannot dodge again, even on Raise.
const SHELL := Color("347e55")
const LIME := Color("d8fa75")
const BLADE := Color("fff096")
var next_slash := {}
var flurry := {}
var dull_until := 0.0


func initial(pet: Pet) -> float:
	return 0.81 if pet.small else 1.0


func release_look() -> Dictionary:
	return {"chunks":[DASH,SHELL,LIME],"sparks":[PAPER,BLADE],"shape":"shard","light":BLADE,"n":11}


func burst() -> void:
	for s: float in [-1.0,1.0]:
		var d := flat_aim().rotated(UP,0.55*s)
		introduce(start_at+d*0.89,d,1.52,true)


func nova() -> void:
	introduce(start_at+flat_aim()*0.92,flat_aim(),float(cfg.pet_s))


func raise() -> void:
	introduce(start_at+flat_aim()*0.83,flat_aim(),INF)


func _duck(pet: Pet) -> void:
	if pet.cut_back or pet.waiting or not trap.is_empty():
		return
	var a := pet.global_position+pet.hull.position
	for p: SolidPieces.Piece in court.solid.live():
		# A Ward has already caught WAIT_WARD. Ownerless debris and
		# friendly summons cannot bait the only defensive step.
		if p.state!=SolidPieces.FLY or p.form!="bolt" or not is_instance_valid(p.caster) or p.caster==source or p.ward_hit or p.vel.dot(a-p.pos)<=0.0:
			continue
		if friend(p.caster) or (p.caster is Creature and int(p.caster.memory.get("summoner",-1))==source.slot):
			continue
		var b := Geometry3D.get_closest_point_to_segment(a,p.pos,p.pos+p.vel*float(cfg.read_bolt_s))
		if b.distance_to(a)>0.31*pet.amount+p.radius or not pet.clear_line(p.pos,a):
			continue
		var side := p.vel.cross(UP).normalized()
		if side.is_zero_approx():
			side = pet.face.cross(UP)
		if side.dot(a-b)<0.0:
			side = -side
		pet.cut_back = true
		for sign_: float in [1.0,-1.0]:
			var foot := pet.floor_at(pet.global_position+side*sign_*float(cfg.dodge_m))
			if not foot.is_finite() or absf(foot.y-pet.global_position.y)>0.155 or pet.test_move(pet.global_transform,foot-pet.global_position):
				continue
			var from := pet.global_position
			pet.move_and_collide(foot-from)
			pet.ready_at = age+float(cfg.settle_s)
			note("duck",pet.global_position-from)
			splash(from+UP*0.22,side*sign_,6,1.41,0.048,[PAPER,LIME,SHELL])
			cue("blade_air",from)
			return
		note("cornered")
		return


func maintain(_dt: float) -> void:
	for pet: Pet in pets:
		if is_instance_valid(pet) and not pet.dead:
			_duck(pet)


func strike_pet(pet: Pet,q: Dictionary,squeeze := false) -> bool:
	var key: int = q.f.get_instance_id()
	if age<float(next_slash.get(key,0.0)):
		return false
	var blunt := age<dull_until or squeeze
	var kg := pet.mass_kg
	if blunt:
		pet.mass_kg *= float(cfg.dull_k)
	var ok := super(pet,q,blunt)
	pet.mass_kg = kg
	if not ok:
		return false
	var count := int(flurry.get(key,0))+1
	flurry[key] = count
	next_slash[key] = pet.ready_at
	note("blunt" if blunt else "slash",count)
	cue("stone_whistle",q.at)
	return true


func advance(pet: Pet,dt: float) -> void:
	var pace := float(cfg.step_mps)
	var lane := spec.form=="wall"
	var orbiting := spec.form=="nova"
	var seek := float(cfg.fan_m) if spec.form=="burst" else float(cfg.seek_m)
	var q := pet.choose(seek,false)
	var home_at := feet_point() if orbiting else center
	if not q.is_empty() and (lane or orbiting):
		var shift: Vector3 = (q.at-home_at).slide(UP)
		if (lane and (absf(shift.dot(flat_aim()))>float(cfg.wall_m) or absf(shift.dot(across))>float(cfg.half_m)+0.69)) or (orbiting and shift.length()>float(cfg.guard_m)):
			q.clear()
	if not q.is_empty() and q.gap<=float(cfg.bite_m)*sqrt(pet.amount):
		var d: Vector3 = (q.at-pet.global_position).slide(UP).normalized()
		if not d.is_zero_approx():
			pet.face = d
		strike_pet(pet,q)
		return
	if not q.is_empty() or target_point.is_finite():
		var at: Vector3 = target_point if target_point.is_finite() else q.at
		var way := (at-pet.global_position).slide(UP)
		var lateral := way.normalized().cross(UP)*sin(pet.path*2.41)*minf(0.69,way.length()*0.16)
		pet.walk(at+lateral,dt,pace)
	elif lane:
		pet.orbit += 3.42*dt
		pet.walk(center-across*float(cfg.half_m)*cos(pet.orbit),dt,pace)
	elif orbiting:
		pet.orbit += 4.84*dt
		pet.walk(home_at+flat_aim().rotated(UP,pet.orbit)*float(cfg.ring_m),dt,pace)
	elif spec.form in ["burst","bolt"]:
		pet.walk(pet.global_position+pet.face,dt,pace)


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	super(school,at,r,energy,from)
	if school!="earth" or retired:
		return
	for pet: Pet in pets:
		if at.distance_to(pet.global_position+pet.hull.position)<=r+0.31*pet.amount:
			dull_until = age+float(cfg.dull_s)
			cue("brand_clang",pet.global_position)
			note("dulled")
			return


func _arm(out: Array,a: Vector3,d: Vector3,x: Vector3,s: float,k: float,strike_: float) -> void:
	var elbow := a+(x*s*0.212+UP*(0.135-strike_*0.15)+d*0.14)*k
	var wrist := elbow+(d*(0.138+strike_*0.19)+UP*(0.22-strike_*0.23))*k
	var tip := wrist+(d*(0.18+strike_*0.18)-UP*0.224-x*s*(0.075+strike_*0.11))*k
	var steel := BLADE if age>=dull_until else OCHRE
	Ink.line(out,a,elbow,0.079*k,SHELL)
	Ink.line(out,elbow,wrist,0.062*k,LIME)
	Ink.line(out,wrist,tip,0.072*k,steel,1.06 if age>=dull_until else 0.19)
	Ink.line(out,wrist-UP*0.069*k,tip,0.046*k,PAPER)
	for i in 3:
		var tooth := wrist.lerp(tip,0.22+i*0.19)
		Ink.line(out,tooth,tooth-(UP+d)*0.078*k,0.037*k,steel,0.89)


func paint(out: Array) -> void:
	super(out)
	var t := 0.0 if quiet else age
	if spec.form=="wall":
		for i in range(-4,5):
			var a := center+across*(i*float(cfg.half_m)*0.25)+UP*0.051
			Ink.line(out,a,a+UP*0.19-flat_aim()*0.084,0.06,LIME)
	if coat>0.0:
		for key: String in ["forearmL","forearmR"]:
			var arm: VoxelPart = source.by_name.get(key)
			if is_instance_valid(arm) and not arm.missing and not arm.severed:
				_arm(out,arm.global_position,flat_aim(),across,-1.0 if key=="forearmL" else 1.0,0.68,0.24)
	for pet: Pet in pets:
		if not is_instance_valid(pet) or pet.dead:
			continue
		var k := pet.amount*(0.72 if pet.waiting or not trap.is_empty() else 1.0)
		var d := pet.face
		var x := d.cross(UP)
		var a := pet.global_position+pet.hull.position
		var step := 0.0 if quiet else pet.path*7.39
		var snap := clampf(1.0-(age-pet.snap)/0.185,0.0,1.0)
		var chin := a+(d*0.099+UP*(0.193+0.025*sin(t*7.0)-snap*0.068))*k
		Ink.line(out,a-d*0.21*k,chin,0.134*k,SHELL)
		Ink.line(out,chin-x*0.107*k,chin+x*0.116*k,0.115*k,LIME)
		for s: float in [-1.0,1.0]:
			var eye := chin+(x*s*0.111+d*0.069)*k
			Ink.line(out,eye,eye+(x*s*0.108+UP*0.18-d*0.078)*k,0.032*k,SHELL)
			out.append(VoxelShape.cube(eye,0.085*k,TEAL if pet.cut_back else GOLD,1.12))
			out.append(VoxelShape.cube(eye+d*0.049*k,0.046*k,DASH,0.0))
			_arm(out,chin-UP*0.094*k,d,x,s,k,snap if (s<0)==(pet.strikes%2==0) else 0.0)
			for i: float in [-1.0,1.0]:
				var hip := a+d*(0.135*i-0.089)*k
				var arch := hip+(x*s*0.169+UP*0.061+d*sin(step)*0.097*s*i)*k
				var toe := arch+(x*s*0.09-UP*(0.309+0.047*cos(step)*s*i))*k
				Ink.line(out,hip,arch,0.058*k,LIME)
				Ink.line(out,arch,toe,0.053*k,SHELL)
				out.append(VoxelShape.cube(toe,0.064*k,DASH,0.0))
