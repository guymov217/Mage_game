extends "res://scripts/duel/pairs/sky_cast.gd"
## Read the actual support, including the second face underneath it.
## A marked through-deck may fail. An ordinary tile needs a hard stop
## immediately below it. Bedrock and unmarked scenery never disappear.
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const WHITE := Color("f7f9ff")
const VIOLET := Color("9578ce")
const HOLD := &"ord_drive_down"
var holds := {}
var spent := {}
var cracked := []


func release_look() -> Dictionary:
	return {"chunks":[WHITE,VIOLET],"sparks":[WHITE,VIOLET],"light":WHITE,"n":12}


func eligible(f: Fighter,single := 0) -> bool:
	if not is_instance_valid(f) or not super(f,single):
		return false
	if f is Creature:
		var summoner_slot := int(f.memory.get("summoner",-1))
		return summoner_slot<0 or (summoner_slot!=source.slot and not SpellHits.teammate(summoner_slot,source))
	return not friend(f)


func _answer() -> void:
	if coat>0.0 and is_instance_valid(source.grabbed_by) and source.grabbed_by is Wizard and eligible(source.grabbed_by.f):
		_reply = coat_grab(source.grabbed_by.f,source.torso.global_position)
		coat = 0.0
		note("shed")
	super()


func _layer(at: Vector3) -> Dictionary:
	var state := get_world_3d().direct_space_state
	var probe := PhysicsRayQueryParameters3D.create(at+UP*0.11,at-UP*0.16,MASK)
	var first := state.intersect_ray(probe)
	if first.is_empty() or first.normal.y<0.79 or not first.collider is Breakable:
		return {}
	var b := first.collider as Breakable
	if b.broken or b.is_queued_for_deletion() or spent.has(b.get_instance_id()):
		return {}
	var through := bool(b.get_meta(&"through",false)) and b.kind in ["ice","wood"]
	if not through and b.family!="tile":
		return {}
	var a: Vector3 = first.position
	var depth := float(cfg.max_drop_m) if through else Tuning.f("floor.crater_depth_m")+0.055
	var below := PhysicsRayQueryParameters3D.create(a+UP*0.012,a-UP*depth,VoxelPart.LAYER_WORLD,[b.get_rid()])
	var next := state.intersect_ray(below)
	if next.is_empty() or next.normal.y<0.79 or next.position.y>=a.y-0.054:
		return {}
	if not through and not next.collider is FloorLayer and not (next.collider is Breakable and next.collider.family=="tile" and not next.collider.get_meta(&"through",false)):
		return {}
	return {"piece":b,"at":a,"lower":next.position,"through":through}


func _open(q: Dictionary) -> void:
	q["targets"] = []
	super(q)
	if not fields.has(q):
		return
	var point: Vector3 = q.at
	if not q.targets.is_empty():
		var f: Fighter = q.targets[0]
		var under := ground(f.torso.global_position,3.0)
		if under.is_finite() and absf(under.y-point.y)<0.13 and (under-point).slide(UP).length()<=float(q.r)+0.15:
			point = under
	var cut := _layer(point)
	home.scar.mark(point,minf(0.81,float(q.r)),"soil")
	if cut.is_empty():
		note("bedrock",point)
		return
	var b: Breakable = cut.piece
	spent[b.get_instance_id()] = true
	var impulse := budget*float(q.k)*Tuning.f("combo.payload_share")*Tuning.f("spell.arcane_payload_power")
	b.collapse(cut.at,Vector3.DOWN,minf(impulse,float(cfg.break_cap)))
	note("through" if cut.through else "crater",cut.lower)
	cracked.append({"at":cut.at,"lower":cut.lower,"born":age,"through":cut.through})
	q["hole"] = true
	if not cut.through:
		for f: Fighter in q.targets:
			if eligible(f) and flat_gap(f,cut.at)<=float(cfg.catch_m):
				_catch(f,cut)


func _crossing(q: Dictionary,late: bool) -> void:
	if not q.get("hole",false):
		super(q,late)


func contact(q: Dictionary,f: Fighter,late: bool) -> void:
	if not eligible(f,q.single) or struck.has(f.get_instance_id()):
		return
	var shoulder: Vector3 = f.torso.global_position+UP*0.21+q.axis.cross(UP)*0.27
	var p := brushes(f,q.at+UP*1.18,float(q.r)+0.92) if f is Creature else brushes(f,shoulder,0.44)
	if not is_instance_valid(p) or p==f.head or p.severed or p.missing:
		p = f.torso
	if not is_instance_valid(p) or p.fighter!=f or p.freeze or p.missing or p.severed:
		return
	var mid: Vector3 = q.at+UP*1.27
	var pt := p.to_global(p.to_local(mid).clamp(-p.half_ext,p.half_ext)) if f is Creature else p.global_position
	if not _clear(q,pt) or (pt-q.at).slide(UP).length()>float(q.r)+0.29:
		return
	var id := f.get_instance_id()
	q.seen[id] = true
	# The native drop comes from overhead, but High Draw sends a
	# Chaos Bolt from the releasing hand before this column opens.
	if spec.form=="bolt" and get_meta(&"rolled_receipt","")=="chaos+arcane" and not ev.has_meta(&"ord_high_lines"):
		if warded(f,ev.aim_dir,pt,"chaos"):
			return
	var strength := float(q.k)*(0.54 if late else 1.0)
	var h := blow(f,p,pt,Vector3.DOWN,budget*float(cfg.hit_k)*strength,"gravity")
	if h==null:
		return
	h.set_meta(&"bone_safe",true)
	h.set_meta(&"school_trial",true)
	eats(h,float(cfg.pit_m)*clampf(sqrt(strength*spec.power),0.62,1.0))
	var gain := float(cfg.push_mps)*clampf(home.room.yields(f),0.0,1.0)*sqrt(strength)
	if mobile(f):
		if f is Creature:
			p.apply_central_impulse(Vector3.DOWN*minf(h.momentum(),p.mass*gain))
		elif not Knockback.guarded(f):
			# The shoulder takes the hit. The weight of the column also
			# drives the trunk down, never in clamp_way's fallback direction.
			# One speed limit even when the torso is the contacted part.
			var cap := minf(gain,minf(1.85,float(home.room.limits().dv_mps)))
			if p!=f.torso:
				p.apply_central_impulse(Vector3.DOWN*minf(h.momentum(),p.mass*cap))
			if is_instance_valid(f.torso) and not f.torso.freeze and not f.torso.missing:
				var crush := minf(cap,maxf(0.0,cap+f.torso.linear_velocity.y))
				f.torso.apply_central_impulse(Vector3.DOWN*f.torso.mass*crush)
	pay_off(f,Vector3.DOWN,0.0,Chart.coating(false,false),"gravity")
	if not late and not f.in_air():
		q.targets.append(f)
	note("pressure",id)
	if spec.form=="imbue":
		note("returned",id)


func _catch(f: Fighter,cut: Dictionary) -> void:
	if f.has_meta(HOLD) or f.holding!=null or RuneTrap.has_status(f,"rooted") or f.in_air():
		return
	var span := control(f,Tuning.f("combo.drive_down.s"))
	if span<=0.0:
		return
	var id := f.get_instance_id()
	var until := RuneTrap.clock()+span
	if not RuneTrap._status.has(id):
		RuneTrap._status[id] = {}
	RuneTrap._status[id]["rooted"] = until
	f.set_meta(HOLD,self)
	holds[id] = {"f":f,"id":id,"at":cut.lower,"end":age+span,"until":until,"grace":age+0.23}
	note("caught",id)


func _release(q: Dictionary) -> void:
	var owned: bool = is_instance_valid(q.f) and q.f.has_meta(HOLD) and q.f.get_meta(HOLD)==self
	if owned:
		if RuneTrap._status.has(q.id) and RuneTrap._status[q.id].get("rooted")==q.until:
			RuneTrap._status[q.id].erase("rooted")
		q.f.remove_meta(HOLD)
	holds.erase(q.id)


func after(dt: float) -> void:
	cracked = cracked.filter(func(q):return age-float(q.born)<0.72)
	for q: Dictionary in holds.values():
		if age>=float(q.end) or not is_instance_valid(q.f) or not eligible(q.f) or not mobile(q.f) or q.f.holding!=null or not q.f.has_meta(HOLD) or q.f.get_meta(HOLD)!=self or not RuneTrap.has_status(q.f,"rooted") or RuneTrap._status.get(q.id,{}).get("rooted")!=q.until:
			_release(q)
			continue
		var f: Fighter = q.f
		var mid := f.torso.global_position
		var floor_ := ground(mid,3.0)
		var offset: Vector3 = (q.at-mid).slide(UP)
		if not floor_.is_finite() or absf(floor_.y-q.at.y)>0.37 or offset.length()>float(cfg.catch_m) or (age>float(q.grace) and f.in_air()):
			_release(q)
			continue
		var correction := (offset*6.5-f.torso.linear_velocity.slide(UP)).limit_length(float(cfg.brace_mps2)*dt)
		for p: VoxelPart in f.parts:
			if is_instance_valid(p) and not p.missing and not p.freeze and not p.severed:
				p.apply_central_impulse(correction*p.mass)


func felt(school: String,at: Vector3,r: float,energy: float,origin: Vector3) -> void:
	if retired or school not in ["space","levitation"]:
		return
	super(school,at,r,energy,origin)
	if school=="space":
		for row: Dictionary in marks.duplicate()+fields.duplicate():
			if row.at.distance_to(at)<r+float(row.r) and sees(at,row.at+UP*0.13):
				marks.erase(row)
				fields.erase(row)
				note("dispersed",row.at)
	for q: Dictionary in holds.values():
		if is_instance_valid(q.f) and q.f.torso.global_position.distance_to(at)<=r+0.68 and sees(at,q.f.torso.global_position):
			_release(q)


func retire() -> void:
	for q: Dictionary in holds.values():
		_release(q)
	cracked.clear()
	super()


func busy() -> bool:
	return super() or not holds.is_empty() or not cracked.is_empty()


func details(out: Array) -> void:
	for q: Dictionary in marks:
		for i in 8:
			var d := Vector3.RIGHT.rotated(UP,i*TAU/8.0)
			var at: Vector3 = q.at+d*float(q.r)*0.86+UP*0.064
			Ink.line(out,at,at-d*0.21,0.074,WHITE,1.13)
			Ink.line(out,at,at+UP*0.19,0.048,VIOLET,0.83)
	for q: Dictionary in fields:
		var foot: Vector3 = q.at+UP*0.059
		var weight := clampf(1.0-(age-float(q.t))/0.29,0.0,1.0)
		# The descending forks converge on the fixed warning. The bright
		# column stays narrow enough to see the target and their response.
		var elapsed := maxf(0.0,age-float(q.t))
		if weight>0.0:
			var crown := foot+UP*float(cfg.drop_m)
			Ink.line(out,foot,crown,weight*0.29+0.045,WHITE,1.15)
			var front := foot.lerp(crown,pow(maxf(0.0,1.0-elapsed*7.0),2.0))
			for i in 3:
				var slash := Vector3.RIGHT.rotated(UP,TAU*i/3.0+0.55)
				var knee := front+slash*(0.24+weight*0.22)+UP*0.46
				Ink.line(out,knee,front+slash*0.08,0.082*weight+0.028,VIOLET,1.0)
		for i in 6:
			var d := Vector3.RIGHT.rotated(UP,TAU*i/6.0+0.12*sin(i*7.0))
			var reach := (0.71+0.105*float(i%3))*clampf(elapsed*9.0,0.1,1.0)
			var bend := foot+(d*0.48+d.cross(UP)*0.19)*reach
			Ink.line(out,foot,bend,0.069,VIOLET,0.79)
			Ink.line(out,bend,foot+d*reach,0.046,WHITE,0.91)
	for q: Dictionary in cracked:
		# Only a real collapse emits this fan. These are fading sparks.
		# The physical tile or deck and its debris belong to Breakable.
		var t := maxf(0.0,age-float(q.born))
		if t<0.46:
			var fade := 1.0-t/0.46
			for i in 11:
				var spoke := Vector3.RIGHT.rotated(UP,i*2.39996)
				var speed := 1.45+float((i*7)%5)*0.37
				var rise := 2.9+float((i*3)%7)*0.52
				var height := t*(rise-10.8*t)
				if height<0.0:
					continue
				var tip: Vector3 = q.at+spoke*(0.16+speed*t)+UP*(0.07+height)
				var trail := (spoke*speed+UP*(rise-21.6*t))*0.054
				var hue := Color("ffc36c") if i%3==0 else VIOLET
				Ink.line(out,tip,tip-trail,0.035+0.065*fade,hue,0.75+0.42*fade)
				out.append(VoxelShape.cube(tip,0.041+0.079*fade,WHITE,1.19))
		if q.through:
			continue
		for i in 6:
			var d := Vector3.RIGHT.rotated(UP,TAU*i/6.0)
			var a: Vector3 = q.lower+d*0.37
			Ink.line(out,a,a+d*0.25+UP*0.22,0.143,VIOLET,0.66)
