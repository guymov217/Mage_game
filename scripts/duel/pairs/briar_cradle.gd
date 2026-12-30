extends "res://scripts/duel/pairs/root_gate.gd"
## A single trip. The ankle hold is the unused end of the original
## portal claim, even if a knife or fire parts the basket in mid-air.
const Transit := preload("res://scripts/duel/pairs/portal_transit.gd")
const Lip := preload("res://scripts/duel/pairs/portal_lip.gd")
const TEAL := Color("43fee4")
const BLOOM := Color("ffaf64")
var cradles := {}
var rescue := {}


func release_look() -> Dictionary:
	return {"chunks":Leaf.BARK,"sparks":[TEAL,BLOOM],"light":TEAL,"n":16}


func raise() -> void:
	var at := spot_ahead()
	if at.is_finite() and sees(ev.tip,at+UP*0.32):
		posts.append(at)
		next_post = age+float(cfg.arm_s)
		cue("root_creep",at)


func deliver(f: Fighter,p: VoxelPart,from: Vector3,k: float) -> void:
	if spec.form=="imbue":
		_thrust(f,p,flat_aim(),k)
		return
	super(f,p,from,k)


func _lift(q: Dictionary) -> void:
	races.erase(q)
	var at: Vector3 = q.road[-1]
	for f: Fighter in others():
		if q.restrict!=0 and f.get_instance_id()!=int(q.restrict):
			continue
		if struck.has(f.get_instance_id()) or flat_gap(f,at)>float(cfg.burst_m if q.full else cfg.tip_m):
			continue
		var p := _shin(f,at)
		if p!=null and sees(at+UP*0.16,p.global_position) and not warded(f,q.d,p.global_position,"nature"):
			_thrust(f,p,q.d,q.k)


func _tell(f: Fighter,way: Vector3,speed: float) -> void:
	var dust := Hand.print_of()
	dust.colors = [Leaf.BARK[0],Leaf.LEAVES[2],TEAL]
	pay_off(f,way,speed/maxf(0.1,Tuning.f("knockback.gain_hit")),dust,"nature")
	var id := f.get_instance_id()
	note("pressure",id)
	if spec.form=="imbue":
		note("returned",id)
		_escape_grab(f)
		return
	if controlled.has(id) or not Transit.allowed(self,f):
		return
	var a := ground(f.torso.global_position)
	if not a.is_finite():
		return
	controlled[id] = true
	cradles[id] = {"f":f,"at":a,"exit":a+UP*Tuning.f("space.drop_height_m"),"due":age+float(cfg.open_s),"fall":{},"burnt":false}
	note("basket",id)
	cue("charge_hum_rise",a)


func _escape_grab(holder: Fighter) -> void:
	if source.grabbed_by!=holder or not holder.holding is Dictionary:
		return
	var grip: Dictionary = holder.holding
	if not grip.get("target") is Dictionary or grip.target.get("f")!=source or grip.get("limb")!=null or not grip.has("joint") or not grip.has("extra"):
		return
	Social.new(court).let_go(holder)
	note("freed",source.get_instance_id())
	if source.has_meta(Transit.OWNER) or source.has_meta(Transit.DODGE) or source.holding!=null or source.state!="stand":
		return
	var a := feet_point()
	var h := Tuning.f("space.drop_height_m")
	if not a.is_finite() or not Transit.Path.clear(self,source,a,a,h):
		return
	var y := source.torso.global_position.y
	var change := -1.31-source.torso.linear_velocity.y
	for part: RigidBody3D in Transit.Path.limbs(source):
		var v := part.linear_velocity
		var spin := part.angular_velocity
		part.global_position += UP*h
		part.linear_velocity = v+UP*change
		part.angular_velocity = spin
		part.snap_drawing()
	source.jump_t = maxf(source.jump_t,0.11)
	source.set_meta(Transit.OWNER,get_instance_id())
	rescue = {"at":a,"exit":a+UP*h,"f":source,"y":y,"start":age,"cast":get_instance_id(),"done":false,"cfg":Tuning.value("lab.freefall")}
	cue("bubble_out",rescue.exit)
	note("escaped_grip",a)


func _release(id: int,why: String) -> void:
	var q: Dictionary = cradles[id]
	cradles.erase(id)
	Transit.end(self,q.fall)
	if q.has("knot") and is_instance_valid(q.knot) and not q.knot.done:
		q.knot.release(why)
	if not retired:
		note(why,id)


func _landed(id: int,q: Dictionary) -> void:
	var f: Fighter = q.f
	var p := leg(f)
	if not is_instance_valid(p) or p.missing or p.severed or p.freeze or not valid(f):
		_release(id,"miss")
		return
	var raw := Transit.fall_J(self,q.fall,float(cfg.landing_k))
	var j := raw*(1.0 if q.burnt else Tuning.f("combo.nature_space.cushion"))
	var h := blow(f,p,p.global_position,-UP,j,"nature")
	if h==null:
		_release(id,"miss")
		return
	h.set_meta(&"school_trial",true)
	h.set_meta(&"bone_safe",true)
	eats(h,float(cfg.bruise_m)*(1.0 if q.burnt else 0.54))
	note("floor_load",raw)
	note("landing",j)
	splash(q.fall.foot,UP,16,2.38,0.057,[TEAL,BLOOM,Leaf.LEAVES[2]],0.94)
	cue("root_snap",q.fall.foot)
	var lease: Dictionary = q.fall.cfg
	var left := float(lease.limit_s)-(age-float(q.fall.start))
	var span := minf(left,Tuning.f("combo.nature_space.hold_s"))*clampf(float(home.room.dazes(f)),0.0,1.0)
	if q.burnt or span<0.09 or not f.alive or f.state!="stand" or Knockback.guarded(f) or f.has_meta(&"ord_scale_coat") or flat_gap(f,q.at)>float(cfg.stalk_m):
		_release(id,"released")
		return
	for limb: VoxelPart in RuneTrap.shins_of(f):
		if is_instance_valid(limb) and limb.has_meta(&"ord_fish_skin"):
			span *= Tuning.f("combo.fish.grip_mult")
			break
	if span<0.08:
		_release(id,"slipped")
		return
	# Transit.begin already bought this exact period with claim_control.
	var knot := Grip.new()
	knot.setup(self,f,q.at,span,{"colors":[Leaf.BARK[2],Leaf.LEAVES[2],BLOOM],"slow":0.0,"bulk":1.25,"width_m":0.061,"emit":0.57,"turns":2.48})
	add_child(knot)
	q["knot"] = knot
	note("caught",id)


func _advance_drop(id: int,q: Dictionary,dt: float) -> void:
	if not is_instance_valid(q.f) or not home.can_hit(q.f) or not is_instance_valid(q.f.torso) or not q.f.alive or DuelDodge.passing(q.f) or friend(q.f):
		_release(id,"escaped")
		return
	if q.has("knot"):
		if not is_instance_valid(q.knot) or q.knot.done:
			_release(id,"released")
		return
	if q.fall.is_empty():
		if age<float(q.due):
			return
		q.fall = Transit.begin(self,q.f,q.at,float(cfg.stalk_m))
		if q.fall.is_empty():
			_release(id,"closed")
		return
	var result := Transit.step(self,q.fall,dt)
	if result=="landed":
		_landed(id,q)
	elif not result.is_empty():
		_release(id,"escaped")


func advance(dt: float) -> void:
	super(dt)
	for id: int in cradles.keys():
		_advance_drop(id,cradles[id],dt)
	if rescue.is_empty():
		return
	if source.get_meta(Transit.OWNER,0)!=rescue.cast or not source.alive or age-float(rescue.start)>=float(cfg.fling_s) or source.torso.global_position.y<=float(rescue.y)+0.24:
		Transit.end(self,rescue)
		rescue.clear()
	else:
		Transit._brake(source,3.91)
		source.jump_t = maxf(source.jump_t,dt*2.1)


func _sever(a: Vector3,b: Vector3,r: float,why: String) -> void:
	super(a,b,r,why)
	for id: int in cradles.keys():
		var q: Dictionary = cradles[id]
		var foot: Vector3 = q.at+UP*0.28
		var near_ := a if a==b else Geometry3D.get_closest_point_to_segment(foot,a,b)
		if foot.distance_to(near_)>r+0.58 or not sees(near_,foot):
			continue
		q.burnt = true
		note("parted",id)
		if q.has("knot") or q.fall.is_empty():
			_release(id,why)


func fold_mouths() -> Array:
	var mouths := []
	for q: Dictionary in cradles.values():
		if not q.has("knot"):
			mouths.append(q.at)
			mouths.append(q.exit)
	if not rescue.is_empty():
		mouths.append(rescue.at)
		mouths.append(rescue.exit)
	return mouths


func _visible_cradle(q: Dictionary,at: Vector3,r: float) -> bool:
	for mouth: Vector3 in [q.at+UP*0.061,q.exit]:
		if at.distance_to(mouth)<=r+0.61 and sees(at,mouth):
			return true
	return false


func arcane(at: Vector3,r: float) -> void:
	super(at,r)
	if not rescue.is_empty() and _visible_cradle(rescue,at,r):
		Transit.end(self,rescue)
		rescue.clear()
		note("sealed",source.get_instance_id())
	for id: int in cradles.keys():
		var q: Dictionary = cradles[id]
		if not q.has("knot") and _visible_cradle(q,at,r):
			_release(id,"sealed")


func moving() -> bool:
	return super() or not cradles.is_empty() or not rescue.is_empty()


func release_all() -> void:
	for id: int in cradles.keys():
		_release(id,"spent")
	Transit.end(self,rescue)
	rescue.clear()
	super()


func _exit_tree() -> void:
	if not retired:
		retire()
	super()


func _weave(out: Array,q: Dictionary,t: float) -> void:
	if not q.has("knot"):
		Lip.lip(out,q.at+UP*0.054,UP,0.57,t,1.0)
		Lip.lip(out,q.exit,-UP,0.64,t,1.0)
	if q.get("burnt",false):
		return
	var height := 0.77 if not q.has("knot") else 0.44
	for i in 8:
		var d := flat_aim().rotated(UP,i*TAU/8.0)
		var base: Vector3 = q.at+d*0.18+UP*0.08
		for j in range(1,6):
			var k := j*0.2
			var rib: Vector3 = q.at+d.rotated(UP,k*0.83)*(0.2+0.42*sin(k*1.97))+UP*height*k
			Ink.line(out,base,rib,0.067,Leaf.BARK[(i+j)%4])
			if j%2:
				Ink.line(out,rib,rib-d*0.12+UP*0.137,0.056,BLOOM,0.92)
			base = rib
		Ink.line(out,base,base+d.cross(UP)*0.21,0.077,Leaf.LEAVES[i%4],0.49)
		if i%2==0 and not q.has("knot"):
			var reach: Vector3 = q.exit+d*0.58
			Ink.line(out,base,base.lerp(reach,0.52)+d*0.14,0.037,TEAL,0.49)
			Ink.line(out,base.lerp(reach,0.52)+d*0.14,reach,0.037,Leaf.LEAVES[i%4],0.51)


func paint(out: Array) -> void:
	super(out)
	var t := 0.0 if quiet else age
	for q: Dictionary in cradles.values():
		_weave(out,q,t)
	if not rescue.is_empty():
		_weave(out,rescue,t)
