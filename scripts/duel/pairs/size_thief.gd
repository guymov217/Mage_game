extends "res://scripts/duel/pairs/amber_pack.gd"
## A confirmed wound leases the victim's current volumes once. Later
## bites spend steps inside that same window, never extend its control.
const Measure := preload("res://scripts/duel/pairs/measure_body.gd")
var leases := {}
var gains := {}
var tokens := []
var next_bite := {}


func initial(pet: Pet) -> float:
	return 0.72 if pet.small else 1.0


func _restore(id: int) -> void:
	if not leases.has(id):
		return
	var q: Dictionary = leases[id]
	leases.erase(id)
	Measure.finish(self,q)
	gains.erase(id)
	_rebuild()
	note("returned_size",id)


func _rebuild() -> void:
	for pet: Pet in pets:
		if not is_instance_valid(pet) or pet.dead:
			continue
		var k := initial(pet)
		for earned: Dictionary in gains.values():
			k *= float(earned.get(pet.get_instance_id(),1.0))
		pet.fit(k)


func diminish(pet: Pet) -> void:
	for key: int in gains.keys():
		if gains[key].has(pet.get_instance_id()):
			_restore(key)


func cleanse(at: Vector3,r: float) -> void:
	for key: int in leases.keys():
		var q: Dictionary = leases[key]
		if not is_instance_valid(q.f) or not is_instance_valid(q.p) or q.p.global_position.distance_to(at)<=r+0.29 or (is_instance_valid(q.f.torso) and q.f.torso.global_position.distance_to(at)<=r+0.56):
			_restore(key)


func _change(q: Dictionary,k: float) -> void:
	for row: Array in q.parts:
		if not is_instance_valid(row[0]):
			continue
		var p: VoxelPart = row[0]
		if p.severed or p.missing or p.fighter!=q.f:
			continue
		var base := maxf(0.001,p.mass-float(row[1]))
		var delta := base*clampf((k-1.0)*0.46,-0.14,0.19)
		if delta<0.0:
			delta = maxf(delta,-0.14*minf(base,p.nominal_mass))
		p.mass = base+delta
		row[1] = delta
		p.set_meta(Measure.BULK,k)
	if is_instance_valid(q.get("skin")):
		var factor := lerpf(1.0,k,0.53)
		q.skin.scale *= factor/float(q.factor)
		q.factor = factor
	q.k = k
	note("measured",k)


func landed(q: Dictionary) -> void:
	var pet: Pet = q.pet
	var f: Fighter = q.f
	if not mobile(f):
		return
	var key := f.get_instance_id()
	var step := Tuning.f("size.payload_step_up" if reverse else "size.payload_step_down")
	var pay := Tuning.f("size.payload_step_down" if reverse else "size.payload_step_up")
	var prev: Dictionary = leases.get(key,{})
	var before := float(prev.get("k",1.0))
	var target := clampf(before*step,Tuning.f("size.min_scale"),Tuning.f("size.max_scale"))
	if is_equal_approx(before,target):
		return
	# Do not charge an enemy for growth that has nowhere to fit.
	var receivers := {}
	var exponent := 1.0/maxi(1,pets.size())
	for ally: Pet in pets:
		var prior := ally.amount
		if ally.fit(prior*pow(pay,exponent)) and not is_equal_approx(prior,ally.amount):
			receivers[ally.get_instance_id()] = ally.amount/prior
	if receivers.is_empty():
		return
	if receivers.size()!=pets.size():
		# An obstruction can refuse one half. Both hunters must be
		# able to take their share before the target gives up a step.
		_rebuild()
		return
	if prev.is_empty():
		var span := float(cfg.step_s)*Tuning.f("combo.payload_share")
		prev = Measure.begin(self,f,q.p,target,span)
		if prev.is_empty():
			_rebuild()
			return
		leases[key] = prev
		gains[key] = {}
	else:
		_change(prev,target)
	for id: int in receivers:
		gains[key][id] = float(gains[key].get(id,1.0))*float(receivers[id])
		for ally: Pet in pets:
			if ally.get_instance_id()==id:
				tokens.append({"from":q.p.global_position,"to":ally.global_position+ally.hull.position,"born":age})
	note("take",pet.amount)
	note("steps",int(told.get("steps",0))+1)
	note("expiry",prev.end)
	cue("hand_open",pet.global_position)


func burst() -> void:
	var d := flat_aim()
	var best := float(cfg.fan_m)
	for f: Fighter in others():
		if not can_bite(f):
			continue
		var delta := (skin_at(f,start_at)-start_at).slide(UP)
		if delta.length()<best and delta.normalized().dot(flat_aim())>0.51 and sees(ev.tip,skin_at(f,start_at)):
			d = delta.normalized()
			best = delta.length()
	introduce(start_at+d*0.68,d,1.48)


func nova() -> void:
	for sign_: float in [-1.0,1.0]:
		var d := flat_aim().rotated(UP,sign_*0.81)
		introduce(start_at+d*0.84,d,float(cfg.pet_s),true)


func raise() -> void:
	introduce(start_at+flat_aim()*0.86,flat_aim(),INF)


func advance(pet: Pet,dt: float) -> void:
	var gate := spec.form=="raise" and pet.amount>initial(pet)
	var seek := float(cfg.guard_m) if gate else float(cfg.seek_m)
	var q := pet.choose(seek,false)
	var home_point := feet_point()+flat_aim()*0.83
	var pace := float(cfg.step_mps)/sqrt(maxf(0.76,pet.amount))
	if not q.is_empty():
		if gate and flat_gap(q.f,home_point)>float(cfg.guard_m):
			pet.walk(home_point,dt,pace)
			return
		var key: int = q.f.get_instance_id()
		if q.gap<=float(cfg.bite_m)*sqrt(pet.amount):
			if age>=float(next_bite.get(key,0.0)) and strike_pet(pet,q):
				next_bite[key] = age+float(cfg.rest_s)
			return
	if target_point.is_finite():
		pet.walk(target_point,dt,pace)
	elif not q.is_empty():
		var goal: Vector3 = q.at
		if pet.small and pets.size()==2 and not reverse:
			# Keep each flank as the two hunters close in. Chasing one
			# ankle on the same line can box in a growing sibling.
			var wing := signf((pet.origin-start_at).dot(across))
			goal += across*wing*minf(float(cfg.bite_m)*0.45,pet.hull.shape.size.x*0.75)
		pet.walk(goal,dt,pace)
	elif spec.form=="raise" and pet.global_position.distance_to(home_point)>float(cfg.guard_home_m):
		pet.walk(home_point,dt,pace)
	elif spec.form=="wall":
		pet.orbit += dt*4.58
		pet.walk(center+across*cos(PI+pet.orbit)*float(cfg.half_m),dt,pace)
	elif spec.form in ["burst","bolt"]:
		pet.walk(pet.global_position+pet.face*0.74,dt,pace)


func maintain(dt: float) -> void:
	tokens = tokens.filter(func(q):return age-float(q.born)<float(cfg.transfer_s))
	for id: int in leases.keys():
		var q: Dictionary = leases[id]
		if age>=float(q.end) or not is_instance_valid(q.f) or not q.f.alive or not is_instance_valid(q.p) or q.p.missing or q.p.severed or q.p.fighter!=q.f:
			_restore(id)
			continue
		if float(q.k)>1.0 and not q.f is Creature:
			q.f.slow(dt*2.0,clampf(1.0/sqrt(float(q.k)),0.71,1.0))
		var carried := false
		for pet: Pet in pets:
			if is_instance_valid(pet) and not pet.dead and gains[id].has(pet.get_instance_id()):
				carried = true
				break
		if not carried:
			_restore(id)


func extra() -> bool:
	return not leases.is_empty() or not tokens.is_empty()


func leave() -> void:
	for id: int in leases.keys():
		_restore(id)
	tokens.clear()


func _ring(out: Array,point: Vector3,axis: Vector3,r: float,phase: float) -> void:
	var side := axis.cross(UP).normalized()
	if side.is_zero_approx():
		side = Vector3.RIGHT
	var up := side.cross(axis).normalized()
	for i in 11:
		var a := phase+TAU*i/11.0
		var d := side*cos(a)+up*sin(a)
		out.append(VoxelShape.cube(point+d*r,r*0.36,GOLD if i%3 else PAPER,1.09))


func _fold(out: Array,pet: Pet,t: float) -> void:
	var a := pet.global_position+pet.hull.position
	var d := pet.face
	var x := d.cross(UP)
	var k := pet.amount
	var stamp := 0.0 if quiet else pet.path*7.36
	var snap := clampf(1.0-(age-pet.snap)/0.25,0.0,1.0)
	for i in range(-3,4):
		var h := 0.24-0.014*i*i
		var root := a+d*i*0.091*k
		out.append(VoxelShape.cube(root,h*1.34*k,OCHRE if i%2 else DASH,0.17))
		Ink.line(out,root,root+(UP*(0.27-0.012*i*i)-d*0.121)*k,0.069*k,GOLD if i%2 else PAPER)
	for sign_: float in [-1.0,1.0]:
		var eye := a+(d*0.223+x*sign_*0.141+UP*0.12)*k
		Ink.line(out,eye,eye+(x*sign_*0.091+UP*0.18-d*0.179)*k,0.087*k,PAPER)
		out.append(VoxelShape.cube(eye,k*0.094,TEAL,1.07))
		out.append(VoxelShape.cube(eye+d*0.048*k,k*0.047,DASH,0.0))
		for j: float in [-1.0,1.0]:
			var hip := a+(x*sign_*0.131+d*j*0.135)*k
			var knee := hip+(x*sign_*0.118+d*0.12*sign_*j*sin(stamp))*k
			var pad := knee+(d*0.076-UP*(0.22+0.046*cos(stamp)*j*sign_))*k
			Ink.line(out,hip,knee,0.081*k,PAPER)
			Ink.line(out,knee,pad,0.079*k,OCHRE)
			out.append(VoxelShape.cube(pad,0.092*k,DASH,0.0))
		var jaw := a+(d*0.281+UP*sign_*(0.05+snap*0.089))*k
		Ink.line(out,jaw,jaw+d*0.149*k,0.121*k,PAPER)
	_ring(out,a+d*0.34*k,d,k*(0.162+snap*0.093),t*5.19)
	_ring(out,a+d*0.428*k,d,k*0.121,-t*6.43)


func paint(out: Array) -> void:
	super(out)
	for pet: Pet in pets:
		_fold(out,pet,0.0 if quiet else age)
	for q: Dictionary in tokens:
		var u := smoothstep(0.0,float(cfg.transfer_s),age-float(q.born))
		var a: Vector3 = q.to if reverse else q.from
		var b: Vector3 = q.from if reverse else q.to
		var point := a.lerp(b,u)+UP*0.31*sin(PI*u)
		var axis := a.direction_to(b)
		_ring(out,point,axis if not axis.is_zero_approx() else flat_aim(),0.13+0.069*sin(PI*u),u*PI)
