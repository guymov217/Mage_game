extends "res://scripts/duel/pairs/door_cast.gd"
## The direction belongs to a particular listener. Each frame starts at
## the physical source. Visual warnings and other players are unchanged.
const Hearing := preload("res://scripts/duel/pairs/acoustic_lens.gd")
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const MINT := Color("76ffe3")
const SKY := Color("5bbbee")
var listeners := {}
var shards := {}
var reports := []


func start() -> void:
	add_to_group(Hearing.GROUP)
	super()


func release_look() -> Dictionary:
	return {"chunks":[SKY,Lip.JADE],"sparks":[MINT,Lip.JADE],"light":MINT,"n":11}


func exit_vector(_at: Vector3) -> Vector3:
	var y := 0.39 if spec.form=="rune" else float(cfg.height_m)
	return -flat_aim().rotated(UP,float(cfg.angle_rad))*float(cfg.offset_m)+UP*y


func burst() -> void:
	var foot := feet_point()
	var target := ground(ev.lock_point)
	if not target.is_finite() or not foot.is_finite():
		return
	var p := ground(foot+(target-foot).slide(UP).limit_length(float(cfg.blast_m))+UP*0.37)
	if p.is_finite() and sees(ev.tip,p+UP*0.71):
		_point(p,float(cfg.burst_m),0.78)


func _shatter(a: Vector3) -> void:
	for b: Breakable in Breakable.all.duplicate():
		if shards.size()>=int(cfg.shatter_n):
			return
		if not is_instance_valid(b) or b.broken or b.kind not in ["glass","ice","crystal"] or not b.is_inside_tree() or b.is_queued_for_deletion() or not court.is_ancestor_of(b) or shards.has(b.get_instance_id()):
			continue
		var box := Growth.box_of(b)
		if box.size[box.size.min_axis_index()]>0.35 or a.clamp(box.position,box.end).distance_to(a)>1.0:
			continue
		var ray := PhysicsRayQueryParameters3D.create(a,box.get_center(),MASK)
		var h := get_world_3d().direct_space_state.intersect_ray(ray)
		if h.is_empty() or SolidPieces.breakable_of(h.collider)!=b or a.distance_to(h.position)>1.0:
			continue
		shards[b.get_instance_id()] = true
		b.burst_now(h.position,a.direction_to(h.position),budget*0.073)
		note("glass",h.position)
	for c: Node in home._alive():
		if c==self or c.retired:
			continue
		for p: Vector3 in c.ice_points():
			if shards.size()>=int(cfg.shatter_n):
				return
			if not shards.has(p) and a.distance_to(p)<1.0 and sees(a,p-a.direction_to(p)*minf(0.11,a.distance_to(p))):
				shards[p] = true
				c.shatter(p,0.41)
				note("ice",p)


func unfold(q: Dictionary) -> void:
	q.end = age+(float(cfg.post_s) if spec.form in ["wall","raise"] else float(cfg.puff_s))
	_shatter(q.exit)
	note("opened",q.exit)


func _padded(f: Fighter,ear: Vector3) -> bool:
	if not is_instance_valid(f.head):
		return false
	var at := f.head.to_local(ear)
	for row: Array in f._armor_near(f.head,at,float(cfg.pad_m)*f.S):
		if not Fighter._cosmetic(row[0].id) and row[0].on[int(row[1])]:
			return true
	var hood := ClothLayer.hat_surface(f)
	if hood==null or not is_instance_valid(hood.hat) or hood.hat.flown or not is_instance_valid(hood.hat.mi):
		return false
	var local := hood.hat.mi.to_local(ear)
	for i: int in hood.lay.near(local,float(cfg.cloth_m)*f.S):
		if not hood.opened(i):
			return true
	return false


func _ring(f: Fighter,p: VoxelPart,at: Vector3,origin: Vector3) -> void:
	if not mobile(f):
		return
	var id := f.get_instance_id()
	var k := clampf(float(home.room.dazes(f)),0.0,1.0)
	var mute := spec.form=="nova" and not f is Creature
	if mute and RuneTrap.has_status(f,"silenced"):
		return
	var beat := k*Tuning.f("combo.payload_share")*(Tuning.f("sound.nova_silence_s") if mute else float(cfg.beat_s))
	if beat<0.05 or not RuneTrap.claim_control(f,beat):
		return
	if f is Creature:
		f.stagger = maxf(f.stagger,beat)
		note("staggered",id)
		return
	var expiry := 0.0
	if mute:
		expiry = RuneTrap.clock()+beat
		if not RuneTrap._status.has(id):
			RuneTrap._status[id] = {}
		RuneTrap._status[id]["silenced"] = expiry
		note("silenced",id)
	else:
		f.stagger = maxf(f.stagger,beat)
		note("staggered",id)
	var right := Vector3(sin(f.yaw),0.0,cos(f.yaw)).cross(UP)
	var side := -1 if (origin-at).dot(right)>0.0 else 1
	var padded := _padded(f,at)
	var span := Tuning.f("combo.ear_boom.deaf_s")*k*Tuning.f("combo.payload_share")
	if spec.form=="burst":
		side = 2
		span = minf(span,float(cfg.both_s))
	if padded:
		span *= 0.5
		note("padded",id)
	listeners[id] = {"f":f,"p":p,"lp":p.to_local(at),"side":side,"expiry":expiry,"end":age+span}
	note("ear",side)
	note("span",span)


func hearing_side(f: Fighter) -> int:
	if retired or not is_instance_valid(f) or not f.alive:
		return 0
	var q: Dictionary = listeners.get(f.get_instance_id(),{})
	if q.is_empty() or q.f!=f or age>=float(q.end) or not is_instance_valid(q.p) or q.p.missing or q.p.severed:
		return 0
	return int(q.side)


func _boom(q: Dictionary,f: Fighter) -> void:
	if struck.has(f.get_instance_id()) or not eligible(f,q.single) or flat_gap(f,q.at)>float(q.r):
		return
	var p := brushes(f,q.exit,float(cfg.range_m)) if f is Creature else f.head
	if not is_instance_valid(p) or p.missing or p.freeze or p.severed or p.fighter!=f:
		return
	var side := p.to_local(q.exit).clamp(-p.half_ext,p.half_ext)
	if not f is Creature:
		side.x = p.half_ext.x*(1.0 if side.x>0.0 else -1.0)
		side.y = 0.0
		side.z *= 0.26
	var at := p.to_global(side)
	if at.distance_to(q.exit)>float(cfg.range_m) or not sees(q.exit,at) or Mouth.guarded(self,f,q.gate,at,"space"):
		return
	var d: Vector3 = q.exit.direction_to(at)
	var h := blow(f,p,at,d,budget*float(q.k)*float(cfg.hit_k)*(1.0 if f is Creature else 0.57),"sound")
	if h==null:
		return
	h.set_meta(&"school_trial",true)
	h.set_meta(&"bone_safe",true)
	h.set_meta(&"exit_point",q.exit)
	eats(h,float(cfg.pit_m)*clampf(sqrt(float(q.k)*spec.power),0.56,1.03))
	pay_off(f,d.slide(UP).normalized(),float(cfg.push_mps)*clampf(spec.power,0.58,1.0),Lip.mark(false),"sound")
	cue("splinter_burst",at)
	note("pressure",f.get_instance_id())
	if spec.form=="imbue":
		note("returned",f.get_instance_id())
	reports.append({"at":at,"exit":q.exit,"born":age})
	_ring(f,p,at,q.exit)


func refresh(q: Dictionary,_dt: float,read: bool) -> void:
	if read:
		for f: Fighter in others():
			_boom(q,f)


func _release(id: int) -> void:
	var q: Dictionary = listeners[id]
	if q.expiry>0.0:
		var flags: Dictionary = RuneTrap._status.get(id,{})
		if flags.get("silenced",-1.0)==q.expiry:
			flags.erase("silenced")
	listeners.erase(id)
	note("heard",id)


func after(_dt: float) -> void:
	reports = reports.filter(func(q):return age-float(q.born)<0.31)
	for id: int in listeners.keys():
		var q: Dictionary = listeners[id]
		if not is_instance_valid(q.f) or not q.f.alive or not is_instance_valid(q.p) or q.p.missing or q.p.severed or (age>=float(q.end) and RuneTrap.clock()>=float(q.expiry)):
			_release(id)


func gust(a: Vector3,r: float) -> void:
	for q: Dictionary in marks+fields:
		if q.exit.distance_to(a)>r+0.72 or not sees(a,q.exit):
			continue
		if q in marks:
			marks.erase(q)
		else:
			finish(q)
		note("muffled",a)
	for id: int in listeners.keys():
		var q: Dictionary = listeners[id]
		if is_instance_valid(q.p) and a.distance_to(q.p.global_position)<r+0.43 and sees(a,q.p.global_position):
			_release(id)


func busy() -> bool:
	return super() or not listeners.is_empty() or not reports.is_empty()


func retire() -> void:
	for id: int in listeners.keys():
		_release(id)
	reports.clear()
	super()


func details(out: Array) -> void:
	const FineInk := preload("res://scripts/duel/pairs/wing_etch.gd")
	if held>=0.0 and not retired and not jet.is_empty():
		var ray_from: Vector3 = jet.from
		var ray_to: Vector3 = jet.to
		for segment in 10:
			FineInk.line(out,ray_from.lerp(ray_to,segment/10.0),ray_from.lerp(ray_to,(segment+1)/10.0),0.074,Color("75fbff"),1.02)
	var t := 0.0 if is_instance_valid(court.hud) and court.hud.reduce_motion else age*4.0
	for q: Dictionary in fields:
		Lip.lip(out,q.exit,q.dir,0.39,t,0.95)
		for i in 9:
			var d: Vector3 = UP.rotated(q.dir,TAU*i/9.0)
			Ink.line(out,q.exit+d*0.37,q.exit+d*(0.56+0.08*sin(t*2.4+i)),0.072,SKY,0.94)
	for q: Dictionary in reports:
		var axis: Vector3 = q.exit.direction_to(q.at)
		var x := axis.cross(UP).normalized()
		var u := clampf((age-float(q.born))/0.31,0.0,1.0)
		for i in 3:
			var at: Vector3 = q.exit.lerp(q.at,clampf(u*1.46-i*0.16,0.0,1.0))
			var last := at+x*0.27
			for j in range(1,12):
				var tip := at+x.rotated(axis,j*TAU/11.0)*0.27
				Ink.line(out,last,tip,0.046,SKY if i%2 else MINT,0.92)
				last = tip
	for q: Dictionary in listeners.values():
		if is_instance_valid(q.p) and age<float(q.end):
			var a: Vector3 = q.p.to_global(q.lp)
			for i in 3:
				var d := Vector3.RIGHT.rotated(UP,t+i*TAU/3.0)
				Ink.line(out,a+d*0.16+UP*0.06,a+d*0.28+UP*0.13,0.049,MINT,0.84)
