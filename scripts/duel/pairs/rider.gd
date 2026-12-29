extends "res://scripts/duel/pairs/gravity_cast.gd"
## The warning remains at the original world point. A body that paid
## for the fall may carry its rider, never a neighbour who arrived later.
const Runner := preload("res://scripts/duel/pairs/field_runner.gd")
const Line := preload("res://scripts/duel/pairs/wing_etch.gd")
const BACK := &"ord_back_rider"
const SIENNA := Color("c36834")
const COAL := Color("342636")
const PALE := Color("ffdda0")
const GLINT := Color("dcadff")
var pets := []
var pend := []
var riders := []
var ledges := []
var prowls := {}
var quiet := false
var next_perch := 0.0


const Arrival := preload("res://scripts/duel/pairs/forge_contact.gd")


func _trial_section(h: HitEvent,f: Fighter) -> VoxelPart:
	var stamp: Dictionary = h.get_meta(&"forge_arrival",{})
	if trial_id<=0 or stamp.get("trial")!=trial_id or stamp.get("target")!=f.get_instance_id() or int(stamp.get("status",0))<=0:
		return null
	var limb := stamp.get("receiver") as VoxelPart
	if not is_instance_valid(limb) or limb.fighter!=f or limb.severed or limb.missing or not Arrival.other_side(self,f):
		return null
	return limb


func start() -> void:
	quiet = is_instance_valid(court.hud) and court.hud.reduce_motion
	court.hits.landed.connect(_confirmed)
	super()


func release_look() -> Dictionary:
	return {"chunks":[SIENNA,PALE,COAL],"sparks":[GLINT],"light":GLINT,"n":12}


func can_bite(f: Fighter,single := 0) -> bool:
	return is_instance_valid(f) and f.alive and eligible(f,single) and left_for(f)>0.09 and age>=float(prowls.get(f.get_instance_id(),0.0))


func _answer() -> void:
	if coat>0.0 and is_instance_valid(source.grabbed_by) and source.grabbed_by is Wizard:
		_reply = coat_grab(source.grabbed_by.f,source.torso.global_position)
		coat = 0.0
		note("shed")
	super()


func _wait_at(a: Vector3,r: float) -> void:
	if not a.is_finite() or not sees(ev.tip,a+UP*0.41) or not sees(a+UP*0.11,a+UP*float(cfg.drop_m)):
		return
	ledges.append({"at":a,"r":r,"ready":age+float(cfg.arm_s),"end":age+float(cfg.perch_s)})
	note("perched",a)


func wall() -> void:
	for a: Vector3 in row(int(cfg.wall_n),float(cfg.half_m)):
		_wait_at(a,float(cfg.wall_m))


func raise() -> void:
	# Perch on the chosen approach. A short cast guards the caster.
	_wait_at(spot_ahead(),float(cfg.raise_m))


func _watch() -> void:
	if ledges.is_empty() or age<next_perch:
		return
	next_perch = age+float(cfg.read_s)
	for q: Dictionary in ledges.duplicate():
		if age>=float(q.end):
			ledges.erase(q)
			continue
		if age<float(q.ready):
			continue
		for f: Fighter in others():
			if not eligible(f) or f.in_air() or struck.has(f.get_instance_id()) or flat_gap(f,q.at)>float(q.r) or not sees(q.at+UP*0.27,skin_at(f,q.at)):
				continue
			ledges.erase(q)
			_point(q.at,q.r,0.92 if spec.form=="raise" else 0.77)
			note("sprung",f)
			break


func strike(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,j: float,school: String,kind := "blunt",heat := 0.0) -> HitEvent:
	var h := super(f,p,at,d,j,school,kind,heat)
	if h!=null and kind=="blunt" and d.y< -0.96:
		h.set_meta(&"bone_safe",true)
		if f is Creature and trial_id>0:
			h.set_meta(&"gauge_body",true)
			Arrival.ticket(self,h,f,p)
		pend.append({"f":f,"p":p,"h":h,"paid":false,"until":age+0.34,"at":p.to_local(at)})
	return h


func _confirmed(h: HitEvent,f: Fighter,p: VoxelPart,res: Dictionary) -> void:
	if retired or f is Creature:
		return
	for q: Dictionary in pend:
		if q.h==h and q.f==f and q.p==p:
			q.paid = not res.get("blocked",false) and not res.get("cocoon",false) and float(res.get("dmg",0.0))>0.0
			if not q.paid:
				pend.erase(q)
			return


func _rear(f: Fighter) -> Vector3:
	if f is Creature:
		var d := -f.torso.global_basis.z.slide(UP).normalized()
		return d if not d.is_zero_approx() else -flat_aim()
	return -Vector3(sin(f.yaw),0.0,cos(f.yaw))


func _mount(q: Dictionary) -> void:
	var f: Fighter = q.f
	var rear := _rear(f)
	var back := f.torso
	if not is_instance_valid(back) or back.missing or back.severed:
		return
	var a := back.global_position+rear*float(cfg.back_m)
	var b := ground(a)
	if not b.is_finite() or not sees(q.p.to_global(q.at),b+UP*0.28):
		return
	var body := Runner.new()
	if not body.unfold(self,b,-rear,float(cfg.pet_s),f.get_instance_id(),spec.form=="burst",float(cfg.hp)*Tuning.f("combo.payload_share")):
		body.free()
		return
	body.mode = "ground"
	body.route = {"next":age+float(cfg.claw_s),"swipes":0,"target":f}
	var dest := a+UP*0.21
	if f.has_meta(BACK) or not mobile(f) or not body.clear_line(body.global_position+UP*0.29,dest):
		return
	var move := dest-body.global_position-UP*0.34
	if body.test_move(body.global_transform,move):
		return
	var span := control(f,Tuning.f("combo.rider.hold_s"))
	if span<=0.0:
		return
	body.move_and_collide(move)
	body.mode = "cling"
	var kg := back.mass*(Tuning.f("combo.rider.mass")-1.0)*(0.7 if body.small else 1.0)
	var row := {"f":f,"p":back,"pet":body,"id":body.get_instance_id(),"end":age+span,"kg":kg,"slow":float(cfg.slow_k)}
	riders.append(row)
	body.tree_exiting.connect(_gone.bind(body),CONNECT_ONE_SHOT)
	f.set_meta(BACK,row)
	back.mass += kg
	cue("vine_snap",dest)
	note("riding",back)


func _settle() -> void:
	for q: Dictionary in pend.duplicate():
		if age>=float(q.until) or not is_instance_valid(q.f) or not q.f.alive or not is_instance_valid(q.p) or q.p.fighter!=q.f or q.p.severed or q.p.missing or not eligible(q.f):
			pend.erase(q)
			continue
		if q.f is Creature:
			var limb := _trial_section(q.h,q.f)
			if limb==null:
				continue
			q.p = limb
			q.at = limb.to_local(q.h.point)
			q.paid = true
		if q.paid:
			pend.erase(q)
			_mount(q)


func _gone(body: Runner) -> void:
	for q: Dictionary in riders.duplicate():
		if q.pet==body:
			_release(q,"released")
	pets.erase(body)
	if body.has_meta(&"raised_by"):
		body.remove_meta(&"raised_by")


func _release(q: Dictionary,why: String) -> void:
	if not riders.has(q):
		return
	riders.erase(q)
	if is_instance_valid(q.f) and is_same(q.f.get_meta(BACK,{}),q):
		q.f.remove_meta(BACK)
	if is_instance_valid(q.p):
		q.p.mass = maxf(0.001,float(q.p.mass)-float(q.kg))
	if is_instance_valid(q.pet) and not q.pet.dead:
		var body: Runner = q.pet
		body.mode = "ground"
		body.route.next = age+float(cfg.claw_s)
		body.face = -body.face
		body.ready_at = age+0.19
	note(why,q.id)


func _cling(q: Dictionary) -> void:
	if not is_instance_valid(q.pet) or q.pet.dead or not is_instance_valid(q.f) or not q.f.alive or not is_instance_valid(q.p) or q.p.severed or q.p.missing or q.p.fighter!=q.f or q.p!=q.f.torso or not is_same(q.f.get_meta(BACK,{}),q):
		_release(q,"released")
		return
	var body: Runner = q.pet
	var f: Fighter = q.f
	if DuelDodge.passing(f):
		_release(q,"rolled")
		return
	if age>=float(q.end) or not mobile(f):
		_release(q,"released")
		return
	var rear := _rear(f)
	var chest := f.torso.global_position+UP*0.21
	var destination := chest+rear*float(cfg.back_m)
	body.face = -rear
	var motion := destination-body.global_position-UP*0.34
	if motion.length()>1.41 or not body.clear_line(chest,destination+rear*0.13) or body.move_and_collide(motion)!=null:
		_release(q,"scraped")
		cue("impact_floor",body.global_position)
		return
	if f is Creature:
		f.slow(0.10,float(cfg.slow_k))
	if age>=float(body.route.next):
		var p: VoxelPart = f.head if not f is Creature and is_instance_valid(f.head) and not f.head.missing and not f.head.severed and int(body.route.swipes)==0 else f.torso
		_swipe(body,f,p,true)


func _swipe(body: Runner,f: Fighter,p: VoxelPart,mounted: bool) -> void:
	if not can_bite(f,body.prey) or not is_instance_valid(p) or p.fighter!=f or p.missing or p.severed:
		return
	var jaw := body.global_position+UP*0.37
	var at := p.to_global(p.to_local(jaw).clamp(-p.half_ext,p.half_ext))
	if jaw.distance_to(at)>float(cfg.claw_m) or not body.clear_line(jaw,at):
		return
	var way := jaw.direction_to(at)
	if way.is_zero_approx():
		way = body.face
	if not mounted and warded(f,way,at,"beasts"):
		body.retire("repelled")
		return
	var h := blow(f,p,at,way,budget*float(cfg.claw_k)*(0.63 if p==f.head else 1.0),"gravity","cut")
	if h==null:
		return
	h.set_meta(&"school_trial",true)
	h.set_meta(&"bone_safe",true)
	h.set_meta(&"depth_k",0.33)
	eats(h,float(cfg.claw_depth)*sqrt(clampf(spec.power,0.45,1.26)))
	body.snap = age
	body.route.swipes += 1
	body.route.next = age+float(cfg.claw_s)
	prowls[f.get_instance_id()] = body.route.next
	note("raked" if mounted else "foot_cut",p)
	cue("blade_air",at)


func _foot(body: Runner,dt: float) -> void:
	if age<body.ready_at:
		return
	var foot := body.floor_at(body.global_position,2.76)
	if not foot.is_finite():
		body.retire("lost")
		return
	var h := body.global_position.y-foot.y
	if h>0.11:
		body.move_and_collide(-UP*minf(5.67*dt,h))
		return
	var victim := body.target(float(cfg.seek_m),false)
	if victim.is_empty():
		return
	if victim.gap<float(cfg.claw_m) and age>=float(body.route.next):
		_swipe(body,victim.f,victim.p,false)
		return
	var delta := ((victim.at as Vector3)-body.global_position).slide(UP)
	if delta.length()<0.13:
		return
	body.face = delta.normalized()
	var step := body.floor_at(body.global_position+delta.limit_length(dt*float(cfg.step_mps)))
	if step.is_finite() and absf(step.y-body.global_position.y)<0.16:
		var old := body.global_position
		body.move_and_collide(step-old)
		body.path += old.distance_to(body.global_position)


func after(dt: float) -> void:
	_watch()
	_settle()
	for q: Dictionary in riders.duplicate():
		_cling(q)
	for body: Runner in pets.duplicate():
		if age>=body.until or not is_instance_valid(body.route.target) or not body.route.target.alive:
			body.retire("expired")
		elif body.mode=="ground":
			_foot(body,dt)


func repel(body: Runner) -> void:
	for q: Dictionary in riders.duplicate():
		if q.pet==body:
			_release(q,"released")
	body.retire("scared")


func felt(school: String,at: Vector3,r: float,energy: float,from_: Vector3) -> void:
	super(school,at,r,energy,from_)
	if retired or school!="psychic":
		return
	for body: Runner in pets.duplicate():
		var a := body.global_position+UP*0.34
		if a.distance_to(at)<=r+0.26 and body.clear_line(at,a):
			repel(body)
	for q: Dictionary in ledges.duplicate():
		if (q.at+UP*float(cfg.drop_m)).distance_to(at)<r+0.49:
			ledges.erase(q)


func busy() -> bool:
	return super() or not ledges.is_empty() or not pend.is_empty() or not pets.is_empty() or not riders.is_empty()


func retire() -> void:
	if retired:
		return
	super()
	for q: Dictionary in riders.duplicate():
		_release(q,"released")
	for body: Runner in pets.duplicate():
		if is_instance_valid(body):
			body.retire()
	ledges.clear()
	pend.clear()


func _beast(out: Array,a: Vector3,d: Vector3,scale_: float,t: float,reach: float,riding: bool) -> void:
	var x := d.cross(UP)
	var nose := a+(d*0.171+UP*0.21)*scale_
	var rump := a-d*0.154*scale_
	for i in 5:
		var at := rump.lerp(nose,i*0.218)
		out.append(VoxelShape.cube(at,(0.225+0.054*sin(i))*scale_,SIENNA if i%2 else COAL,0.0))
	out.append(VoxelShape.cube(nose,0.25*scale_,SIENNA,0.0))
	out.append(VoxelShape.cube(nose+d*0.15*scale_-UP*0.042*scale_,0.133*scale_,PALE,0.0))
	for s: float in [-1.0,1.0]:
		var ear := nose+(x*s*0.121+UP*0.11)*scale_
		Line.line(out,ear,ear+(UP*0.134+x*s*0.063-d*0.059)*scale_,0.092*scale_,COAL)
		out.append(VoxelShape.cube(ear+UP*0.099*scale_,0.053*scale_,GLINT,0.72))
		out.append(VoxelShape.cube(nose+(d*0.126+x*s*0.082+UP*0.028)*scale_,0.054*scale_,GLINT,1.2))
		for j in 2:
			var stride := sin(t*7.42+j*PI)*s
			var base := (a if j else rump)+x*s*0.12*scale_
			var elbow := base+(x*s*0.145-UP*0.094+d*0.066*stride)*scale_
			var paw := elbow+(d*(0.154*j+stride*0.085)-UP*0.14)*scale_
			if riding:
				paw = base+(d*(0.319+j*0.068+reach*0.166)+UP*(j*0.213+reach*0.142-0.087)+x*s*0.055)*scale_
			Line.line(out,base,elbow,0.112*scale_,SIENNA)
			Line.line(out,elbow,paw,0.092*scale_,COAL)
			for i in 3:
				var start := paw+x*(i-1)*0.048*scale_
				Line.line(out,start,start+(d*0.087-UP*0.046)*scale_,0.04*scale_,PALE,0.49)
	var tail := rump-d*0.224*scale_+UP*0.143*scale_
	Line.line(out,rump,tail,0.089*scale_,SIENNA)
	Line.line(out,tail,tail+(x*0.112*sin(t*6.0)+UP*0.133)*scale_,0.082*scale_,PALE)


func details(out: Array) -> void:
	var t := 0.0 if quiet else age
	var d := flat_aim()
	for q: Dictionary in ledges+marks:
		var ratio := 0.0 if not q.has("due") or q.get("lifted",false) else clampf((age-float(q.born))/Tuning.f("combo.gravity_drop_delay_s"),0.0,1.0)
		var a: Vector3 = q.at+UP*(float(cfg.drop_m)-(float(cfg.drop_m)-0.88)*ratio*ratio)
		_beast(out,a,d,0.76 if spec.form=="burst" else 1.0,t,ratio,true)
		for i in range(-1,2):
			var at: Vector3 = q.at+d.cross(UP)*i*0.178+UP*0.049
			Line.line(out,at-d*0.27,at+d*0.196,0.087,COAL)
			Line.line(out,at+d*0.196,at+d*0.39+d.cross(UP)*0.071,0.054,GLINT,1.16)
	for body: Runner in pets:
		var snap := clampf(1.0-(age-body.snap)/0.176,0.0,1.0)
		_beast(out,body.global_position+UP*0.353,body.face,0.78 if body.small else 1.0,t,snap,body.mode=="cling")
