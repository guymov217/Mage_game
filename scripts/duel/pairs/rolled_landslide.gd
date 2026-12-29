extends "res://scripts/duel/pairs/pair_forms.gd"
## A low, finite travelling front. Cover blocks each lane separately.
## Standing wizards lose balance. A prone wizard only feels ankle drag.
const LandslideStone := preload("res://scripts/duel/pairs/crater_stone.gd")
const DUST := Color("efbd82")
const ROCK := Color("84533f")
var fronts := []
var rocks := []
var pins := []
var remaining := 0.0
var jet := {}
var next_roll := 0.0


func start() -> void:
	remaining = budget
	super()


func release_look() -> Dictionary:
	return {"chunks":[ROCK,DUST],"light":DUST,"sparks":[DUST],"n":13}


func busy() -> bool:
	return not fronts.is_empty() or not pins.is_empty()


func _roll(at: Vector3,d: Vector3,reach: float,wide := false) -> void:
	if not at.is_finite() or remaining<=0.05:
		return
	var axis := d.slide(UP).normalized()
	if axis.is_zero_approx():
		axis = flat_aim()
	var side := axis.cross(UP)
	var lanes := 2 if wide else 1
	for i in range(-lanes,lanes+1):
		var foot := ground(at+side*float(cfg.interval_m)*i)
		if not foot.is_finite() or absf(foot.y-at.y)>0.37 or not sees(at+UP*0.28,foot+UP*0.28):
			continue
		fronts.append({"at":foot,"d":axis,"left":reach,"seed":i+2})
	note("surge",at)
	cue("stone_burst",at)


func _bank(at: Vector3,axis: Vector3) -> void:
	if not at.is_finite() or not rocks.is_empty():
		return
	for i in 3:
		var height := 0.22+0.19*i
		var foot := at+axis*0.53*i
		LandslideStone.deposit(self,foot,Vector3(1.12,height,0.46),float(cfg.rock_kg)*(1.0+i*0.5),Vector3.ZERO)


func _crash(f: Fighter,p: VoxelPart,at: Vector3,axis: Vector3) -> void:
	if retired or remaining<=0.05 or not is_instance_valid(p) or p.severed or p.missing or f==source or not home.can_hit(f):
		return
	if DuelDodge.passing(f) or struck.has(f.get_instance_id()) or (not f is Creature and friend(f)) or warded(f,axis,at,"earth"):
		return
	var amount := minf(remaining,budget*float(cfg.hit_k))
	var h := blow(f,p,at,(axis+UP*0.16).normalized(),amount,"earth")
	if h==null:
		return
	remaining -= amount
	h.set_meta(&"bone_safe",true)
	h.set_meta(&"school_trial",true)
	pay_off(f,axis,float(cfg.recoil_mps)*sqrt(amount/maxf(0.1,budget)),preload("res://scripts/duel/pairs/ore_art.gd").dust(),"earth")
	note("shins",p)
	if f is Creature or f.in_air() or Knockback.guarded(f):
		return
	var span := float(cfg.stumble_s)
	if f.state=="stand" and RuneTrap.claim_control(f,span):
		f.fall(span)
		note("toppled",f)
	elif f.state=="down" and RuneTrap.claim_control(f,span):
		for shin: VoxelPart in RuneTrap.shins_of(f):
			pins.append({"f":f,"p":shin,"until":age+span})
		note("banked_feet",f)


func _travel(dt: float) -> void:
	for edge: Dictionary in fronts.duplicate():
		var stride := minf(float(edge.left),dt*float(cfg.crest_mps))
		var at: Vector3 = edge.at
		var after := ground(at+edge.d*stride)
		if not after.is_finite() or absf(after.y-at.y)>0.36 or not sees(at+UP*0.29,after+UP*0.29):
			fronts.erase(edge)
			continue
		edge.left -= stride
		edge.at = after
		for f: Fighter in others():
			if struck.has(f.get_instance_id()) or f.in_air() or flat_gap(f,after)>float(cfg.width_m):
				continue
			var p := brushes(f,after+UP*0.37,float(cfg.width_m)) if f is Creature else leg(f)
			if is_instance_valid(p) and p.global_position.y<after.y+1.05 and sees(after+UP*0.37,p.global_position):
				_crash(f,p,p.global_position,edge.d)
		if edge.left<=0.0:
			fronts.erase(edge)
			if int(edge.seed)==2 and spec.form in ["bolt","wall","rune"]:
				_bank(after,edge.d)


func _lump(t: float,_speed: float) -> Array:
	var out := []
	for i in 9:
		var at := Vector3.RIGHT.rotated(UP,i*2.4)*0.1+UP*(i%3-1)*0.062
		out.append(VoxelShape.cube(at.rotated(Vector3.RIGHT,t*5.2),0.132,DUST if i%4==0 else ROCK,0.16))
	return out


func bolt() -> void:
	var p := throw_body("earth",budget,_meet,_lump)
	if p!=null:
		p.hits = p.bounces+1
		p.can_sever = false


func _meet(p: SolidPieces.Piece,hit: Dictionary) -> void:
	if retired or not hit.get("first",false) or hit.get("curtain",false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit:
		note("ward")
		return
	var direction: Vector3 = hit.dir.slide(UP).normalized()
	if direction.is_zero_approx():
		direction = flat_aim()
	if hit.body:
		_crash(hit.fighter,hit.part,hit.at,direction)
	var foot := ground(hit.at-direction*0.25)
	if foot.is_finite() and sees(hit.at-direction*0.11,foot+UP*0.22):
		_roll(foot,direction,float(cfg.run_m))
	splash(hit.at,hit.normal,12,2.63,0.082,[ROCK,DUST],0.53)


func burst() -> void:
	for i in range(-2,3):
		_roll(feet_point(),flat_aim().rotated(UP,i*0.39),float(cfg.run_m))


func nova() -> void:
	for i in 8:
		_roll(feet_point(),flat_aim().rotated(UP,i*TAU/8.0),spec.radius_m)


func wall() -> void:
	var base := spot_ahead()
	if base.is_finite() and sees(ev.tip,base+UP*0.35):
		_roll(base,flat_aim(),float(cfg.slide_m),true)


func raise() -> void:
	var at := spot_ahead()
	if at.is_finite() and sees(ev.tip,at+UP*0.35):
		_roll(at,flat_aim(),float(cfg.slide_m),true)
		_bank(at,-flat_aim())


func rune() -> void:
	var at := spot_ahead()
	if at.is_finite():
		set_trap(at,spec.radius_m)


func imbue() -> void:
	set_coat(_shed)


func _shed(h: HitEvent,p: VoxelPart) -> void:
	if retired or not is_instance_valid(p):
		return
	coat = 0.0
	var d := -h.velocity.slide(UP).normalized()
	if d.is_zero_approx():
		d = flat_aim()
	_roll(feet_point(),d,float(cfg.slide_m))
	note("shed",p)


func work(dt: float) -> void:
	if retired or not is_instance_valid(source) or not source.alive:
		retire()
		return
	jet = stream(dt)
	if not jet.is_empty() and age>=next_roll:
		next_roll = age+float(cfg.check_s)
		var axis: Vector3 = jet.dir.slide(UP).normalized()
		var at := ground(jet.to-axis*0.32)
		if at.is_finite() and sees(jet.from,at+UP*0.38):
			_roll(at,axis,float(cfg.slide_m))
	var f := sprung()
	if f!=null and sees(trap.at+UP*0.24,f.torso.global_position):
		_roll(trap.at,trap.at.direction_to(f.torso.global_position),float(cfg.run_m),true)
		trap.clear()
	if coat>0.0:
		source.slow(dt*2.0,0.86)
	_travel(dt)
	for q: Dictionary in pins.duplicate():
		if age>=float(q.until) or not is_instance_valid(q.p) or not is_instance_valid(q.f) or q.f.state!="down" or q.p.missing or q.p.severed:
			pins.erase(q)
			continue
		var p: VoxelPart = q.p
		p.apply_central_impulse(-p.linear_velocity.slide(UP).limit_length(4.6*dt)*p.mass)


func gust(at: Vector3,r: float) -> void:
	for edge: Dictionary in fronts.duplicate():
		if at.distance_to(edge.at+UP*0.25)<r+0.32:
			fronts.erase(edge)
			note("scattered",at)


func retire() -> void:
	super()
	fronts.clear()
	pins.clear()
	trap.clear()
	coat = 0.0
	held = -1.0
	jet.clear()
	for p: SolidPieces.Piece in thrown:
		p.state = SolidPieces.GONE


func paint(out: Array) -> void:
	for q: Dictionary in fronts:
		for i in 4:
			var u := float(i)/4.0
			var b: Vector3 = q.at-q.d*u*0.48+UP*(0.11+0.15*absf(sin(age*13.0+q.seed+i)))
			out.append(VoxelShape.cube(b,0.22-u*0.09,ROCK if i%2 else DUST,0.16))
	for q: Dictionary in pins:
		if is_instance_valid(q.p):
			for i in 6:
				out.append(VoxelShape.cube(q.p.global_position+Vector3.RIGHT.rotated(UP,i*1.04)*0.14,0.116,ROCK,0.18))
	if not trap.is_empty():
		for i in range(-4,5):
			var v := flat_aim().cross(UP)
			out.append(VoxelShape.cube(trap.at+v*i*0.14+UP*0.034+flat_aim()*(i%2)*0.055,0.088,DUST,0.7))
