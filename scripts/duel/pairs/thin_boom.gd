extends "res://scripts/duel/pairs/resonant_ember.gd"
## The wind keeps only a faint voice. Thin ice loses its support.
## Nothing here borrows Fire, thermal contact or a second body hit.
const PALE := Color("edfff7")
var strokes := []
var earth := false


func release_look() -> Dictionary:
	return {"chunks":[MINT,SKY,PALE],"sparks":[MINT,PALE],"light":SKY,"n":11}


func bolt() -> void:
	_cone(ev.tip,ev.aim_dir,float(cfg.cone_m),float(cfg.cone_deg),1.0)


func burst() -> void:
	_cone(ev.tip,ev.aim_dir,float(cfg.burst_m),float(cfg.fan_deg),0.92)


func nova() -> void:
	_pulse(source.torso.global_position,float(cfg.nova_m),0.91)


func _lane(dt: float) -> void:
	jet = stream(dt)
	if not jet.is_empty() and age>=beat_at:
		beat_at = age+0.18
		_cone(jet.from,jet.dir,float(cfg.beam_m),0.0,0.82)


func place(at: Vector3,radius: float,k: float,single := 0,along := Vector3.ZERO) -> void:
	if spec.form in ["wall","raise"]:
		_new_site(at,radius,k)
	else:
		_pulse(at+UP*0.67,radius,k,single,along)


func _ring(q: Dictionary) -> void:
	var a: Vector3 = q.at+UP*0.73
	for f: Fighter in others():
		if eligible(f) and not struck.has(f.get_instance_id()) and is_instance_valid(brushes(f,a,float(q.r))):
			_pulse(a,float(q.r),float(q.k))
			q.beat = age+0.32
			break


func _open(a: Vector3,b: Vector3) -> bool:
	var ignore: Array[RID] = []
	for i: int in int(cfg.shatter_n)+1:
		var ray := PhysicsRayQueryParameters3D.create(a,b,MASK,ignore)
		var h := get_world_3d().direct_space_state.intersect_ray(ray)
		if h.is_empty():
			return true
		var prop := SolidPieces.breakable_of(h.collider)
		if not is_instance_valid(prop) or not glass.has(prop.get_instance_id()) or not prop.broken:
			return false
		ignore.append(h.rid)
	return false


func _pane(a: Vector3,d: Vector3,reach: float,angle: float) -> void:
	if muted or earth or glass.size()>=int(cfg.shatter_n):
		return
	var offer := []
	for b: Breakable in Breakable.all:
		if not is_instance_valid(b) or not b.is_inside_tree() or not court.is_ancestor_of(b) or b.broken or b.is_queued_for_deletion() or b.kind not in ["glass","ice","crystal"]:
			continue
		var box := Growth.box_of(b)
		if box.size[box.size.min_axis_index()]>float(cfg.thin_m):
			continue
		var pt := box.get_center()
		if not _inside_fan(a,d,pt,reach,angle):
			continue
		offer.append({"b":b,"at":pt,"gap":pt.distance_to(a)})
	offer.sort_custom(func(x,y):return x.gap<y.gap)
	for row_: Dictionary in offer:
		var b: Breakable = row_.b
		if not is_instance_valid(b) or b.broken:
			continue
		var q := PhysicsRayQueryParameters3D.create(a,row_.at,MASK,[b.get_rid()])
		var block := get_world_3d().direct_space_state.intersect_ray(q)
		if not block.is_empty():
			var prior := SolidPieces.breakable_of(block.collider)
			if not is_instance_valid(prior) or not glass.has(prior.get_instance_id()):
				continue
			q.exclude = [b.get_rid(),block.rid]
			if not get_world_3d().direct_space_state.intersect_ray(q).is_empty():
				continue
		glass[b.get_instance_id()] = true
		b.burst_now(row_.at,a.direction_to(row_.at),budget*0.081)
		note("pane",glass.size())
		if glass.size()>=int(cfg.shatter_n):
			return


func _inside_fan(a: Vector3,d: Vector3,pt: Vector3,reach: float,angle: float) -> bool:
	var delta := pt-a
	if d.is_zero_approx():
		return delta.length()<=reach
	var along := delta.dot(d)
	if along<0.0 or along>reach:
		return false
	var width := float(cfg.lane_m) if angle<=0.0 else 0.36+along*tan(deg_to_rad(angle))
	return delta.slide(d).length()<=width


func _strip(f: Fighter,d: Vector3) -> void:
	if muted:
		return
	if f.has_meta(&"frost_cocoon"):
		var shell: Variant = f.get_meta(&"frost_cocoon")
		if is_instance_valid(shell) and shell.layers==1:
			shell.open_shell("cracked")
			note("frost",f.get_instance_id())
	for other: Node in home._alive():
		if other.retired or not ("rimes" in other):
			continue
		for ice_: Rime in other.rimes.duplicate():
			if ice_.f==f and not ice_.done and ice_.thick<=1.0:
				other.rimes.erase(ice_)
				ice_.crack(d)
				other.thawed(ice_)
				note("frost",f.get_instance_id())


func _control(f: Fighter,_k: float) -> void:
	if muted or spec.form!="nova" or f is Creature or Knockback.guarded(f) or RuneTrap.has_status(f,"silenced"):
		return
	var span := Tuning.f("sound.nova_silence_s")*pow(Tuning.f("combo.payload_share"),2.0)*clampf(home.room.dazes(f),0.0,1.0)
	if span<=0.04 or not RuneTrap.claim_control(f,span):
		return
	var id := f.get_instance_id()
	if not RuneTrap._status.has(id):
		RuneTrap._status[id] = {}
	voices[id] = RuneTrap.clock()+span
	RuneTrap._status[id]["silenced"] = voices[id]
	note("short_voice",span)


func _pressure(f: Fighter,p: VoxelPart,a: Vector3,d: Vector3,k: float) -> void:
	if earth or not eligible(f) or struck.has(f.get_instance_id()) or not is_instance_valid(p) or p.severed or p.missing or p.fighter!=f:
		return
	var pt := p.to_global(p.to_local(a).clamp(-p.half_ext,p.half_ext))
	if not _open(a,pt):
		return
	var way := d.normalized() if not d.is_zero_approx() else flat_aim()
	if DuelWard.covers(f,way):
		warded(f,way,pt,"air")
		return
	_strip(f,way)
	if warded(f,way,pt,"air"):
		return
	var h := blow(f,p,pt,way,budget*float(cfg.hit_k)*k,"air")
	if h==null:
		return
	h.set_meta(&"school_trial",true)
	h.set_meta(&"bone_safe",true)
	eats(h,float(cfg.pit_m)*sqrt(k))
	var look := {"kind":"plaster","colors":[PALE,SKY,MINT],"emit":0.73,"climb_s":0.12,"burn_s":0.14,"linger_s":0.26,"fill":0.14}
	var flat := way.slide(UP).normalized()
	var v := float(cfg.push_mps)*k*clampf(spec.power,0.79,1.17)
	pay_off(f,flat_aim() if flat.is_zero_approx() else flat,v/maxf(0.1,Tuning.f("knockback.gain_hit")),look,"air")
	_control(f,k)
	note("pressure",f.get_instance_id())
	if spec.form=="imbue":
		note("returned",f.get_instance_id())


func _cone(a: Vector3,d: Vector3,reach: float,angle: float,k: float) -> void:
	if earth:
		return
	_pane(a,d,reach,angle)
	for f: Fighter in others():
		if not eligible(f) or struck.has(f.get_instance_id()):
			continue
		var p := brushes(f,a,reach) if f is Creature else f.torso
		if is_instance_valid(p) and _inside_fan(a,d,p.global_position,reach,angle):
			_pressure(f,p,a,a.direction_to(p.global_position),k)
	strokes.append({"a":a,"d":d,"reach":reach,"angle":angle,"born":age})
	if not muted:
		cue("splinter_hum",a)


func _pulse(a: Vector3,r: float,k: float,single := 0,d := Vector3.ZERO) -> void:
	if earth:
		return
	_pane(a,Vector3.ZERO,r,0.0)
	_booming(a,r)
	for f: Fighter in others():
		if not eligible(f,single):
			continue
		var p := brushes(f,a,r)
		if is_instance_valid(p):
			var dir := d if not d.is_zero_approx() else a.direction_to(p.global_position)
			_pressure(f,p,a,dir,k)


func _advance_waves(_dt: float,_read: bool) -> void:
	strokes = strokes.filter(func(q):return age-float(q.born)<float(cfg.release_s))


func active() -> bool:
	return super() or not strokes.is_empty()


func water(_at: Vector3,_r: float) -> void: pass


func felt(school: String,at: Vector3,r: float,_energy: float,_from: Vector3) -> void:
	if not retired and school=="earth" and _inside(at,r):
		earth = true
		note("stopped")
		retire()


func paint(out: Array) -> void:
	if retired:
		return
	const BeamInk := preload("res://scripts/duel/pairs/wing_etch.gd")
	if held>=0.0 and not jet.is_empty():
		var beam_a: Vector3 = jet.from
		var beam_b: Vector3 = jet.to
		for strip in 9:
			BeamInk.line(out,beam_a.lerp(beam_b,strip/9.0),beam_a.lerp(beam_b,(strip+1)/9.0),0.086,Color("c8fbff"),1.02)
	var d := flat_aim()
	var side := d.cross(UP)
	for q: Dictionary in strokes:
		var u := clampf((age-float(q.born))/float(cfg.release_s),0.0,1.0)
		var far := float(q.reach)*u
		var width := float(cfg.lane_m) if q.angle<=0.0 else 0.36+far*tan(deg_to_rad(float(q.angle)))
		for i in 15:
			var offset := side*width*(i-7)/7.0
			var tip: Vector3 = q.a+q.d*far+offset+UP*0.16*sin(i*2.17)
			Ink.line(out,tip,tip-q.d*(0.43+0.25*sin(i*1.4)),0.051,PALE,0.93)
			if not muted:
				out.append(VoxelShape.cube(tip-q.d*0.66,0.078,MINT,1.17))
	for q: Dictionary in arcs:
		var u := clampf((age-float(q.born))/float(cfg.release_s),0.0,1.0)
		for i in 20:
			var dir := d.rotated(UP,i*TAU/20.0)
			var pt: Vector3 = q.at+dir*float(q.r)*u
			Ink.line(out,pt,pt-dir*0.4+UP*0.26,0.071,PALE if i%2 else MINT,1.05)
	for q: Dictionary in sites+([] if trap.is_empty() else [trap]):
		for i in 7:
			var axis := side.rotated(UP,i*TAU/7.0)
			var a: Vector3 = q.at+axis*0.36+UP*0.06
			var top := 0.33 if not trap.is_empty() else 1.16+0.47*sin(i*1.41+(0.0 if quiet else age)*5.6)
			Ink.line(out,a,a+UP*top-axis.cross(UP)*0.35,0.085,MINT)
			Ink.line(out,a+UP*top,a+UP*(top+0.28)-d*0.41,0.063,PALE)
	if coat>0.0 and is_instance_valid(source):
		for i in 3:
			var a := source.torso.global_position+UP*(i-1)*0.19
			Ink.line(out,a-side*0.45,a+side*0.45,0.057,PALE if i%2 else SKY)
