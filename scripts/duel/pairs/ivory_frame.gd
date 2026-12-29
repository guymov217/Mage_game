extends "res://scripts/duel/pairs/pale_guard.gd"
## One real remnant is the hub. Four glowing load-bearing spans are
## separately destructible. A missing leg slows the hunter, two stop it.
const HUB := Color("54e2c0")
const LEFT_ARM := 0
const RIGHT_ARM := 1
const LEFT_LEG := 2
const RIGHT_LEG := 3
var springs := []
var brace: VoxelPart


func _send(dir: Vector3,part: float) -> void:
	var p := throw_body("arcane",budget*part,_arrive,_picture.bind({}),ev.tip,dir,float(cfg.speed_mps))
	if p==null:
		return
	p.kind = "blunt"
	p.hits = p.bounces+1
	p.g = 0.0
	p.g_after = 0.0
	p.can_sever = false
	p.radius = float(cfg.radius_m)
	p.clash_r = p.radius+0.018
	p.size_m = p.radius*2.0
	p.half = Vector3.ZERO
	note("launched",p.id)


func _picture(t: float,_v: float,_lens: Dictionary) -> Array:
	var out := []
	for i in 3:
		var side := Vector3.RIGHT.rotated(Vector3.FORWARD,PI*i/3.0+(0.0 if quiet else t*3.28))
		for j in 13:
			var angle := j*TAU/13.0
			var at := (side*sin(angle)+Vector3.FORWARD*cos(angle))*0.188
			out.append(VoxelShape.cube(at,0.093,CHALK,0.84))
		_strand(out,side*0.29,Vector3.BACK*0.53,0.059)
	Anatomy.bone(out,Vector3.BACK*0.134,Vector3.FORWARD*0.147,0.118,HUB)
	return out


func _hurt_arm() -> VoxelPart:
	if not is_instance_valid(source) or not source.alive:
		return null
	for side: String in ["L","R"]:
		var p := source.by_name.get("forearm"+side) as VoxelPart
		if not is_instance_valid(p) or p.missing or p.severed:
			continue
		if p.fracture>0 or p.hanging or p.integrity<0.87:
			return p
	return null


func imbue() -> void:
	brace = _hurt_arm()
	super()
	if is_instance_valid(brace):
		note("club",brace)


func _answer_bone(f: Fighter,p: VoxelPart,at: Vector3) -> void:
	if spec.form!="imbue":
		var spot := feet_point() if spec.form=="nova" else at
		if rouse(spot,f)!=null:
			return
	# No remains means no extra actor. A projected splint still straightens
	# from the fired side, turning a clean contact into a lateral rebound.
	if not mobile(f) or not is_instance_valid(p) or p.severed or p.missing:
		return
	var club := spec.form=="imbue" and is_instance_valid(brace) and brace==_hurt_arm()
	var side := flat_aim().cross(UP)
	if (at-f.torso.global_position).dot(side)<0.0:
		side = -side
	springs.append({"f":f,"p":p,"local":p.to_local(at),"side":side,"club":club,
		"begin":age,"end":age+float(cfg.spring_s),"base":f.torso.global_position})
	note("splint",p)


func _maintain(_dt: float) -> void:
	for q: Dictionary in springs.duplicate():
		if not _live_foe(q.f) or not mobile(q.f) or not is_instance_valid(q.p) or q.p.fighter!=q.f or q.p.missing or q.p.severed or q.base.distance_to(q.f.torso.global_position)>float(cfg.escape_m):
			springs.erase(q)
			continue
		if age<float(q.end):
			continue
		springs.erase(q)
		var f: Fighter = q.f
		var club: bool = q.club and is_instance_valid(brace) and brace==_hurt_arm()
		var speed := float(cfg.club_mps if club else cfg.spring_mps)
		var pt: Vector3 = q.p.to_global(q.local)
		var axis: Vector3 = q.side
		if warded(f,axis,pt,"arcane"):
			continue
		var mass := minf(Knockback.body_mass(f),Knockback.body_mass(source))
		var force := minf(left_for(f),speed*mass/maxf(0.1,Tuning.f("knockback.gain_hit")*Knockback.school_k("arcane")))
		if force>0.0:
			Knockback.push_only(f,force,axis,pt,"arcane")
			note("club_rebound" if club else "rebound",f.get_instance_id())
			cue("bone_click",pt)


func extra() -> bool:
	return not springs.is_empty() or super()


func _leave() -> void:
	springs.clear()
	brace = null
	super()


func on_surface(hit: Dictionary,_k: float) -> void:
	if spec.form!="beam" or not jet.is_empty():
		rouse(hit.at+hit.normal*0.07)


func setup_site(q: Dictionary) -> void:
	if spec.form in ["rune","wall","nova"] and not told.has("ward"):
		rouse(q.at)


func rouse(at: Vector3,foe_: Fighter = null) -> Guard:
	if spent>0:
		return null
	var body := super(at,foe_)
	if body==null:
		return null
	var sockets := []
	for j in 4:
		var col := CollisionShape3D.new()
		var ball := SphereShape3D.new()
		ball.radius = float(cfg.joint_m)
		col.shape = ball
		col.disabled = true
		body.add_child(col)
		sockets.append(col)
	body.hp = Tuning.f("necromancy.skeleton_J")*Tuning.f("combo.payload_share")
	var hp := Tuning.f("combo.arcane_necro.strut_hp")
	body.lead = {"health":[hp,hp,hp,hp],"sockets":sockets,"warning":INF,"target":0}
	_joints(body)
	note("built",body.get_instance_id())
	return body


func _standing(body: Guard,i: int) -> bool:
	return float(body.lead.health[i])>0.0


func _socket(body: Guard,i: int) -> Vector3:
	var across := body.face.cross(UP)*(-1.0 if i%2==0 else 1.0)
	var t := body.stride
	var force := body.fist if i==RIGHT_ARM or not _standing(body,RIGHT_ARM) else 0.0
	var swing := sin(t)*(1.0 if i%2==0 else -1.0)
	if i<2:
		return UP*(1.07+0.068*force)+across*(0.354-0.127*force)+body.face*(0.157+0.37*force-0.11*swing)
	return UP*(0.359+maxf(0.0,swing)*0.09)+across*0.149+body.face*(0.253+0.13*swing)


func _joints(body: Guard) -> void:
	for i in 4:
		var col: CollisionShape3D = body.lead.sockets[i]
		var made := _standing(body,i) and body.growth>0.27+0.15*(3-i)
		col.position = _socket(body,i)*body.growth
		if col.disabled==made:
			col.set_deferred("disabled",not made)


func _on_guard(p: SolidPieces.Piece,hit: Dictionary) -> void:
	if retired or p.ward_hit or not hit.get("first",false) or hit.get("collider") not in guards:
		return
	var body: Guard = hit.collider
	if p.school=="space":
		body.retire()
		note("unwoven")
		return
	if p.school=="life" or p.kind!="blunt" or not hit.has("at"):
		super(p,hit)
		return
	var best := -1
	var gap := float(cfg.joint_m)+p.radius+0.025
	for i in 4:
		var col: CollisionShape3D = body.lead.sockets[i]
		if col.disabled or not _standing(body,i):
			continue
		var d := col.global_position.distance_to(hit.at)
		if d<gap:
			best = i
			gap = d
	if best<0:
		super(p,hit)
		return
	var force := maxf(float(hit.get("J",0.0)),p.mass_kg*float(hit.get("speed",0.0)))
	body.lead.health[best] -= force
	note("strut_hit",best)
	if not _standing(body,best):
		var joint: CollisionShape3D = body.lead.sockets[best]
		joint.set_deferred("disabled",true)
		splash(joint.global_position,UP,9,2.6,0.068,[GLASS,CHALK,Fingers.BONE],0.23)
		cue("bone_crack",joint.global_position)
		note("dropped_limb",best)
		if not _standing(body,LEFT_ARM) and not _standing(body,RIGHT_ARM):
			body.retire()


func _beat_guard(body: Guard,dt: float) -> void:
	if body.used_hand:
		if age>=body.release_at:
			body.retire()
		return
	if spec.form=="wall" and age-body.born<float(cfg.panel_s):
		return
	if spec.form=="beam" and age-body.born<float(cfg.knit_s):
		return
	var f := choose(body)
	if f==null:
		return
	var at := collar(body,f)
	if not at.is_finite():
		body.quarry = null
		return
	var legs := int(_standing(body,LEFT_LEG))+int(_standing(body,RIGHT_LEG))
	var pace := float(cfg.step_mps)*(0.5*legs)
	if (legs==0 and body.gap(at)>float(cfg.claw_m)) or not body.pursue(at,dt,pace,float(cfg.claw_m)):
		body.lead.warning = INF
		body.lead.target = 0
		return
	if body.lead.target!=f.get_instance_id():
		body.lead.target = f.get_instance_id()
		body.lead.warning = age+float(cfg.wind_s)
		cue("bone_click",at)
		note("drawn_back",f.get_instance_id())
		return
	if age<float(body.lead.warning):
		body.breath = clampf(1.0-(float(body.lead.warning)-age)/float(cfg.wind_s),0.0,1.0)
		return
	body.used_hand = true
	body.release_at = age+float(cfg.follow_s)
	if body.clear_to(at) and rake(body,f,at):
		body.breath = 0.0
		note("knuckled",f.get_instance_id())


func upkeep(dt: float) -> void:
	super(dt)
	for body: Guard in guards.duplicate():
		if spec.form=="beam" and held<0.0 and age-body.born<float(cfg.knit_s):
			body.retire()
			note("unfinished")
		else:
			_joints(body)


func felt(school: String,at: Vector3,r: float,energy: float,from_: Vector3) -> void:
	if retired or school not in ["space","life"]:
		return
	super(school,at,r,energy,from_)
	disperse(at,r)
	_cancel_receipts(at,r)
	for q: Dictionary in springs.duplicate():
		if not is_instance_valid(q.p) or q.p.to_global(q.local).distance_to(at)<=r+0.17:
			springs.erase(q)
			note("cut_spring",school)
	for body: Guard in guards.duplicate():
		if body.gap(at)<=r:
			body.retire()
			note("unwoven" if school=="space" else "dust")


func _site_art(out: Array,at: Vector3,_r: float,t: float,primed: bool) -> void:
	var x := flat_aim().cross(UP)
	var y := UP if spec.form=="wall" else flat_aim()
	var a := at+UP*0.053
	var k := 0.63 if primed else 1.0
	for i in 3:
		var left := a-x*0.36+y*(i-1)*0.4*k
		var right := a+x*0.36+y*i*0.4*k
		if spec.form=="wall":
			left += UP*0.44*k
			right += UP*0.44*k
		_strand(out,left,right,0.059)
		_strand(out,left+y*0.4*k,right-y*0.4*k,0.059)
		Anatomy.bone(out,left,left+y*0.4*k,0.083)
		Anatomy.bone(out,right,right-y*0.4*k,0.083)
	Jaw.draw(out,a+y*0.41*k+UP*(0.54 if spec.form=="wall" else 0.16),flat_aim(),0.55,0.72,0.16+0.12*sin(t*3.0),HUB)


func _frame(out: Array,body: Guard,clock: float) -> void:
	var k := body.growth
	var origin := body.global_position
	var d := body.face
	var x := d.cross(UP)
	if k<1.0:
		Anatomy.gather(out,body.from_bone,origin,k,clock)
	var hips := origin+UP*0.68*k
	var chest := origin+(UP*1.19-d*0.097*body.breath)*k
	var jaw := chest+(UP*0.302+d*0.127)*k
	_strand(out,hips,jaw,0.088*k)
	for s: float in [-1.0,1.0]:
		Anatomy.bone(out,hips,hips+x*s*0.145*k,0.093*k)
		Anatomy.bone(out,chest,chest+x*s*0.234*k,0.094*k)
		for j in 4:
			var start := chest-UP*0.088*j*k
			var rib := start+(x*s*(0.213-0.012*j)+d*0.073)*k
			Anatomy.bone(out,start,rib,0.078*k)
			_strand(out,rib,start+d*0.159*k-UP*0.051*k,0.046*k)
	Jaw.draw(out,jaw,d,0.83*k,0.98,body.breath,HUB)
	for i in 4:
		if not _standing(body,i) or k<=0.27+0.15*(3-i):
			continue
		var col: CollisionShape3D = body.lead.sockets[i]
		var joint := col.global_position
		var s := -1.0 if i%2==0 else 1.0
		var arm := i<2
		var root := (chest+x*s*0.234*k) if arm else (hips+x*s*0.145*k)
		_strand(out,root,joint,0.064*k)
		out.append(VoxelShape.cube(joint,0.164*k,CHALK,1.07))
		if arm:
			var hand := joint+(d*(0.314+body.fist*0.17)+UP*(0.19*body.breath+0.07))*k
			_strand(out,joint,hand,0.058*k)
			Fingers.hand(out,hand,d,UP,0.54*k,0.83,s)
		else:
			var heel := origin+(x*0.174*s+UP*0.074+d*(sin(body.stride)*-s*0.23-0.07))*k
			_strand(out,joint,heel,0.073*k)
			Anatomy.bone(out,heel,heel+d*0.181*k,0.084*k)


func paint(out: Array) -> void:
	var clock := 0.0 if quiet else age
	for body: Guard in guards:
		if not body.dead:
			_frame(out,body,clock)
	for q: Dictionary in marks+fields:
		_site_art(out,q.at,q.r,clock,not q.has("end"))
	if not trap.is_empty():
		_site_art(out,trap.at,trap.r,clock,true)
	if not jet.is_empty():
		_strand(out,jet.from,jet.to,0.088)
		for j in 9:
			var at: Vector3 = jet.from.lerp(jet.to,fposmod(j/9.0+clock,1.0))
			Anatomy.bone(out,at-UP*0.091,at+UP*0.091,0.076)
	if coat>0.0 and is_instance_valid(source) and is_instance_valid(source.torso):
		var p := brace if is_instance_valid(brace) and not brace.severed else casting_arm()
		if is_instance_valid(p):
			for sign_: float in [-1.0,1.0]:
				var v := Vector3.RIGHT*sign_*0.133
				_strand(out,p.to_global(v-UP*0.21),p.to_global(v+UP*0.21),0.087)
			Anatomy.bone(out,p.to_global(Vector3.DOWN*0.187),p.to_global(Vector3.DOWN*0.59),0.129)
	for q: Dictionary in springs:
		if is_instance_valid(q.p):
			var at: Vector3 = q.p.to_global(q.local)
			var frac := clampf((age-float(q.begin))/float(cfg.spring_s),0.0,1.0)
			var side: Vector3 = q.side
			var joint := at-side*0.24+UP*(0.39-0.35*frac)
			_strand(out,at,joint,0.076)
			_strand(out,joint,at-side*0.48,0.076)


func glows() -> Array:
	var lights := []
	for body: Guard in guards:
		lights.append({"at":body.global_position+UP*1.07,"c":HUB,"e":0.89,"r":1.43})
	return lights
