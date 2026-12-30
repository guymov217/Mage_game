extends "res://scripts/duel/pairs/amber_pack.gd"
## One tongue and one clock across the entire pack. Healing needs an
## attached live wound within reach. Combat needs a confirmed leg bite.
const Stitch := preload("res://scripts/duel/pairs/life_suture.gd")
const LEAF := Color("56cd76")
const SPRING := Color("c1fb83")
const DARK := Color("254957")
const CORAL := Color("f47e7d")
var patient: Fighter
var next_lick := 0.0
var treat_n := 0
var trip := {}
var pins := []
var seen := {}
var doing_rounds := false
var order_up := false


func start() -> void:
	next_lick = 0.0 if spec.form=="imbue" else Tuning.f("combo.mender.lick_s")
	super()


func release_look() -> Dictionary:
	return {"chunks":[PAPER,LEAF,DARK],"sparks":[SPRING,GOLD],"light":SPRING,"n":11}


func _friend(f: Fighter) -> bool:
	if ev.has_meta(&"ord_bloom_patient") and (not is_instance_valid(f) or ev.get_meta(&"ord_bloom_patient")!=f.get_instance_id()):
		return false
	return Stitch.friendly(self,f) and is_instance_valid(f.torso) and not f.torso.missing and not f.is_queued_for_deletion()


func _aim_patient() -> Fighter:
	var mark: Fighter
	var nearest := float(cfg.seek_m)
	for f: Fighter in Growth.bodies():
		if not is_instance_valid(f) or not f.alive or not is_instance_valid(f.torso) or f==source:
			continue
		var a := f.torso.global_position
		var d := a-ev.tip
		var along := d.dot(ev.aim_dir)
		if along<=0.0 or along>=nearest or d.slide(ev.aim_dir).length()>0.63 or not sees(ev.tip,a):
			continue
		nearest = along
		mark = f if _friend(f) else null
	return mark


func bolt() -> void:
	patient = _aim_patient()
	order_up = is_instance_valid(patient)
	super()


func burst() -> void:
	patient = _aim_patient()
	order_up = is_instance_valid(patient)
	introduce(start_at+flat_aim()*0.86,flat_aim(),float(cfg.rush_s))


func nova() -> void:
	doing_rounds = true
	introduce(start_at+flat_aim()*0.89,flat_aim(),float(cfg.pet_s))


func raise() -> void:
	introduce(start_at+flat_aim()*0.82,flat_aim(),INF)


func _worst(f: Fighter,newest := false) -> VoxelPart:
	var cuts := Stitch.wounds(f)
	if cuts.is_empty():
		return null
	var p: VoxelPart = cuts[0]
	if newest:
		for q: VoxelPart in cuts:
			if int(q.get_meta(&"life_cut_order",0))>int(p.get_meta(&"life_cut_order",0)):
				p = q
	return p


func _lick(pet: Pet,f: Fighter,newest := false) -> bool:
	if pet.dead or not _friend(f) or age<next_lick or treat_n>=int(cfg.max_cuts):
		return false
	var p := _worst(f,newest)
	if not is_instance_valid(p) or p.fighter!=f or p.severed or p.missing:
		return false
	var jaw := pet.global_position+pet.hull.position
	var at := p.to_global(p.to_local(jaw).clamp(-p.half_ext,p.half_ext))
	if jaw.distance_to(at)>float(cfg.lick_m) or not pet.clear_line(jaw,at):
		return false
	next_lick = age+Tuning.f("combo.mender.lick_s")
	trip = {"p":p,"local":p.to_local(at),"from":jaw,"born":age}
	pet.snap = age
	if not Stitch.close(p):
		note("refused",p)
		return false
	treat_n += 1
	cue("snow_glint",at)
	splash(at,UP,9,1.63,0.053,[PAPER,LEAF,SPRING],0.73)
	note("lick",p)
	note("healed",treat_n)
	return true


func _patient_near(a: Vector3,r: float,visited := false) -> Fighter:
	var best: Fighter
	for f: Fighter in Growth.bodies():
		if not _friend(f) or (visited and seen.has(f.get_instance_id())) or not Stitch.has_wound(f):
			continue
		var gap := flat_gap(f,a)
		if gap<=r and sees(a+UP*0.27,f.torso.global_position):
			r = gap
			best = f
	return best


func _nurse(pet: Pet,f: Fighter,dt: float) -> void:
	var a := f.torso.global_position
	var d := (a-pet.global_position).slide(UP)
	if d.length()>0.14:
		pet.face = d.normalized()
	if d.length()>0.49:
		pet.walk(a,dt,float(cfg.step_mps))
	if d.length()<0.94 and _lick(pet,f) and doing_rounds:
		seen[f.get_instance_id()] = true
		patient = null


func _service(pet: Pet,dt: float) -> bool:
	if order_up:
		if not _friend(patient):
			pet.retire("lost")
		else:
			_nurse(pet,patient,dt)
		return true
	if treat_n>=int(cfg.max_cuts):
		return false
	if spec.form=="raise" and Stitch.has_wound(source):
		_nurse(pet,source,dt)
		return true
	if doing_rounds:
		if not _friend(patient) or not Stitch.has_wound(patient) or flat_gap(patient,start_at)>float(cfg.ring_m):
			patient = _patient_near(start_at,float(cfg.ring_m),true)
		if _friend(patient):
			_nurse(pet,patient,dt)
			return true
	if spec.form=="wall":
		patient = _patient_near(center,float(cfg.wall_m))
		if _friend(patient):
			_nurse(pet,patient,dt)
			return true
	if spec.form=="beam" and target_point.is_finite():
		patient = _patient_near(target_point,float(cfg.beam_pick_m))
		if _friend(patient):
			_nurse(pet,patient,dt)
			return true
	return false


func work(dt: float) -> void:
	if retired:
		return
	# An injured friendly stepper owns the rune before any hostile bite.
	if not trap.is_empty() and age>=float(trap.arm) and not pets.is_empty() and is_instance_valid(source) and source.alive:
		var f := _patient_near(trap.at,float(trap.r))
		if is_instance_valid(f) and not f.in_air():
			patient = f
			order_up = true
			pets[0].until = age+float(cfg.pet_s)
			trap.clear()
			note("sprung",f)
	if coat>0.0 and not pets.is_empty() and is_instance_valid(source) and source.alive:
		_lick(pets[0],source,true)
	super(dt)


func _shed(h: HitEvent,p: VoxelPart) -> void:
	if h.school=="fire":
		flame(p.global_position,1.2)
		return
	if coat>0.0 and not pets.is_empty() and not retired and h.kind!="burn":
		_lick(pets[0],source,true)
	super(h,p)


func _leg(pet: Pet,f: Fighter) -> Dictionary:
	var jaw := pet.global_position+pet.hull.position
	var best := float(cfg.bite_m)*sqrt(pet.amount)
	var result := {}
	var limbs: Array = RuneTrap.shins_of(f) if not f is Creature else [Growth.lowest(f)]
	for p: VoxelPart in limbs:
		if not is_instance_valid(p) or p.severed or p.missing or p.fighter!=f or p.freeze:
			continue
		var at := p.to_global(p.to_local(jaw).clamp(-p.half_ext,p.half_ext))
		var gap := jaw.distance_to(at)
		if gap>best or not pet.clear_line(jaw,at):
			continue
		best = gap
		result = {"f":f,"p":p,"at":at,"gap":gap}
	return result


func advance(pet: Pet,dt: float) -> void:
	if _service(pet,dt):
		return
	var q := pet.choose(float(cfg.seek_m),false)
	var guard := spec.form=="raise"
	var lane := spec.form=="wall"
	var a := feet_point() if guard else center
	if not q.is_empty():
		var shift: Vector3 = (q.at-a).slide(UP)
		if (guard and shift.length()>float(cfg.guard_m)) or (lane and absf(shift.dot(flat_aim()))>float(cfg.wall_m)) or (spec.form=="nova" and shift.length()>float(cfg.ring_m)) or (spec.form=="burst" and shift.normalized().dot(flat_aim())<0.49):
			q.clear()
	if not q.is_empty():
		var bite := _leg(pet,q.f)
		if not bite.is_empty():
			strike_pet(pet,bite)
			return
		if q.gap<=float(cfg.bite_m) and (q.f is Creature or RuneTrap.shins_of(q.f).is_empty()):
			strike_pet(pet,q)
			return
		pet.walk(q.at,dt,float(cfg.step_mps))
	elif guard:
		pet.walk(a+flat_aim()*0.81,dt,float(cfg.step_mps))
	elif lane:
		pet.orbit += dt*3.41
		pet.walk(center-across*float(cfg.half_m)*cos(pet.orbit),dt,float(cfg.step_mps))
	elif target_point.is_finite():
		pet.walk(target_point,dt,float(cfg.step_mps))
	elif spec.form in ["burst","bolt"]:
		pet.walk(pet.global_position+pet.face,dt,float(cfg.step_mps))


func landed(q: Dictionary) -> void:
	var f: Fighter = q.f
	var p: VoxelPart = q.p
	var id := f.get_instance_id()
	if used.has(id) or not mobile(f) or f.in_air() or Tuning.i("combo.summon_control_hits")<1 or p.fighter!=f or p.severed or p.missing or p.freeze:
		return
	if (f is Creature and p!=Growth.lowest(f)) or (not f is Creature and p not in RuneTrap.shins_of(f)):
		return
	var foot: Vector3 = q.pet.floor_at(p.global_position,1.41)
	if not foot.is_finite() or not q.pet.clear_line(p.global_position,foot+UP*0.081):
		return
	var span := float(cfg.vine_s)*Tuning.f("combo.payload_share")*clampf(home.room.dazes(f),0.0,1.0)
	if span<0.08:
		return
	used[id] = true
	var grip := hold(f,foot,span,{"limbs":[p],"colors":[LEAF,PAPER,SPRING],"strands":2,"emit":0.54,"bulk":1.31})
	if grip!=null:
		pins.append({"grip":grip,"p":p,"pet":q.pet,"f":f})
		note("rooted",p)
		cue("vine_snap",foot)


func maintain(_dt: float) -> void:
	if not trip.is_empty() and (age-float(trip.born)>0.34 or not is_instance_valid(trip.p) or trip.p.severed or trip.p.missing):
		trip.clear()
	for q: Dictionary in pins.duplicate():
		if not is_instance_valid(q.grip) or q.grip.done:
			pins.erase(q)
		elif not is_instance_valid(q.p) or q.p.severed or q.p.missing or q.p.fighter!=q.f or not is_instance_valid(q.pet) or q.pet.dead:
			q.grip.release("lost")
			pins.erase(q)


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	super(school,at,r,energy,from)
	if retired or school not in ["fire","psychic"]:
		return
	for q: Dictionary in pins.duplicate():
		if not is_instance_valid(q.grip) or q.grip.done:
			continue
		if not is_instance_valid(q.pet) or q.pet.dead or (school=="fire" and q.grip.anchor.distance_to(at)<r+0.49):
			q.grip.release("burnt" if school=="fire" else "scared")
			if school=="fire" and is_instance_valid(q.pet) and not q.pet.dead:
				q.pet.retire("scared")
	if school=="fire":
		for pet: Pet in pets.duplicate():
			if (pet.global_position+pet.hull.position).distance_to(at)<=r+0.25:
				pet.retire("scared")
		if pets.is_empty():
			trap.clear()
			coat = 0.0


func flame(at: Vector3,r: float) -> void:
	felt("fire",at,r,0.0,Vector3.INF)


func extra() -> bool:
	return not trip.is_empty() or not pins.is_empty()


func leave() -> void:
	for q: Dictionary in pins:
		if is_instance_valid(q.grip) and not q.grip.done:
			q.grip.release("ended")
	pins.clear()
	trip.clear()
	patient = null


func _ears(out: Array,a: Vector3,d: Vector3,x: Vector3,k: float,step: float,snap: float) -> void:
	for side: float in [-1.0,1.0]:
		var eye := a+(x*side*0.127+d*0.183+UP*0.117)*k
		var ear := eye+(x*side*(0.124+0.048*sin(step))+UP*0.173-d*0.109)*k
		Ink.line(out,eye,ear,0.092*k,LEAF)
		Ink.line(out,ear,ear+(UP*0.064-d*0.139)*k,0.071*k,SPRING,0.71)
		out.append(VoxelShape.cube(eye+d*0.048*k,0.076*k,DARK,0.0))
		out.append(VoxelShape.cube(eye+d*0.083*k+UP*0.019*k,0.028*k,PAPER,0.0))
		for j: float in [-1.0,1.0]:
			var hip := a+(x*side*0.124+d*j*0.157)*k
			var paw := hip+(d*side*j*0.102*sin(step)-UP*(0.236+0.04*side*j*cos(step)))*k
			Ink.line(out,hip,paw,0.089*k,LEAF)
			out.append(VoxelShape.cube(paw,0.112*k,SPRING,0.0))
	var muzzle := a+(d*0.27+UP*(0.043+snap*0.049))*k
	out.append(VoxelShape.cube(muzzle,0.164*k,PAPER,0.0))
	out.append(VoxelShape.cube(muzzle+d*0.074*k,0.084*k,DARK,0.0))
	Ink.line(out,muzzle-UP*0.067*k,muzzle+(d*0.098-UP*(0.129+snap*0.069))*k,0.059*k,CORAL)


func paint(out: Array) -> void:
	super(out)
	if not trip.is_empty() and is_instance_valid(trip.p) and not trip.p.severed and not trip.p.missing:
		var end: Vector3 = trip.p.to_global(trip.local)
		var start: Vector3 = trip.from
		var bend := start.lerp(end,0.5)-UP*0.185
		var t := clampf((age-float(trip.born))/0.34,0.0,1.0)
		Ink.line(out,start,bend,0.061,CORAL)
		Ink.line(out,bend,end,0.058,CORAL)
		for i in 6:
			var d := Vector3.RIGHT.rotated(UP,i*TAU/6.0+t)
			Ink.line(out,end+d*0.091,end+d*0.207+UP*t*0.23,0.057,SPRING,1.08)
	for pet: Pet in pets:
		if not is_instance_valid(pet) or pet.dead:
			continue
		var a := pet.global_position+pet.hull.position
		var d := pet.face
		var x := d.cross(UP)
		var k := pet.amount
		var step := pet.path*7.69 if not quiet else 0.0
		var snap := clampf(1.0-(age-pet.snap)/0.28,0.0,1.0)
		Ink.line(out,a-d*0.243*k,a+d*0.183*k,0.236*k,PAPER)
		Ink.line(out,a-d*0.221*k,a+(-d*0.366+x*sin(step)*0.057+UP*0.214)*k,0.085*k,LEAF)
		out.append(VoxelShape.cube(a+UP*0.127*k,0.158*k,SPRING,0.69))
		_ears(out,a,d,x,k,step,snap)
