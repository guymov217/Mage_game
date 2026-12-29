extends "res://scripts/duel/pairs/fire_front.gd"
## Only the listener struck by the front hears a delayed copy of their
## own emitted 3D takes, at the positions where they actually spoke.
const Reprise := &"ord_reprise"
const Reveal := preload("res://scripts/duel/pairs/flare_reveal.gd")
const Lilac := Color("e4a3ff")
var listeners := {}
var playing := []


func start() -> void:
	hot_voice = false
	super()


func release_look() -> Dictionary:
	return {"chunks":[MINT,SKY,Lilac],"sparks":[MINT],"light":SKY,"n":10}


func _thump(f: Fighter,p: VoxelPart,pt: Vector3,d: Vector3,k: float,_hot: bool,side_blow := false) -> bool:
	if not super(f,p,pt,d,k,false,side_blow):
		return false
	if not f is Creature and not Reveal.marked(f) and not (f.has_meta(Reprise) and is_instance_valid(f.get_meta(Reprise))):
		var id := f.get_instance_id()
		var span := Tuning.f("combo.phantom_noise.s")*Tuning.f("combo.payload_share")*clampf(k,0.58,1.0)
		listeners[id] = {"f":f,"id":id,"end":age+span,"queue":[]}
		f.set_meta(Reprise,self)
		note("listening",id)
	return true


func _real(q: Dictionary) -> bool:
	return not retired and age<float(q.end) and is_instance_valid(q.f) and q.f.alive and is_instance_valid(q.f.torso) and q.f.has_meta(Reprise) and q.f.get_meta(Reprise)==self and not Reveal.marked(q.f)


func listen_to(f: Fighter,event: String,voice: AudioStreamPlayer3D) -> void:
	if not is_instance_valid(f) or not is_instance_valid(voice) or voice.stream==null or not voice.is_inside_tree():
		return
	var q: Dictionary = listeners.get(f.get_instance_id(),{})
	if q.is_empty() or not _real(q) or not home.room.mine(f) or q.queue.size()>=int(cfg.max_notes):
		return
	var due := age+Tuning.f("combo.own_replay.delay_s")
	if due>=float(q.end):
		return
	q.queue.append({"at":voice.global_position,"stream":voice.stream,"db":voice.volume_db,
		"bus":voice.bus,"pitch":voice.pitch_scale,"range":voice.max_distance,"unit":voice.unit_size,
		"due":due,"event":event})
	note("heard",event)


func _repeat(q: Dictionary,take: Dictionary) -> void:
	if not home.room.mine(q.f) or playing.size()>=int(cfg.max_voices):
		return
	var voice := AudioStreamPlayer3D.new()
	voice.bus = take.bus
	voice.volume_db = minf(-3.0,float(take.db)-float(cfg.fade_db))
	voice.pitch_scale = take.pitch
	voice.unit_size = take.unit
	voice.max_distance = take.range
	voice.stream = take.stream
	add_child(voice)
	voice.global_position = take.at
	# Never call SoundDirector.play here. This keeps the original
	# sample and avoids recursion, another RNG roll or a public cue.
	voice.play()
	playing.append({"voice":voice,"id":q.id,"until":age+minf(float(cfg.clip_s),voice.stream.get_length()/maxf(voice.pitch_scale,0.1))})
	note("replayed",take.at)


func _end(v: Dictionary) -> void:
	if is_instance_valid(v.voice):
		v.voice.stop()
		v.voice.queue_free()
	playing.erase(v)


func _clear(q: Dictionary) -> void:
	for v: Dictionary in playing.duplicate():
		if v.id==q.id:
			_end(v)
	if is_instance_valid(q.f) and q.f.has_meta(Reprise) and q.f.get_meta(Reprise)==self:
		q.f.remove_meta(Reprise)
	q.queue.clear()
	listeners.erase(q.id)
	note("quiet",q.id)


func _advance_waves(dt: float,read: bool) -> void:
	super(dt,read)
	for v: Dictionary in playing.duplicate():
		if age>=float(v.until) or not is_instance_valid(v.voice):
			_end(v)
	for q: Dictionary in listeners.values():
		if not _real(q):
			_clear(q)
			continue
		while not q.queue.is_empty() and age>=float(q.queue[0].due):
			_repeat(q,q.queue.pop_front())


func lit_segment(a: Vector3,b: Vector3,width: float,skin: Fighter) -> void:
	for q: Dictionary in listeners.values():
		if not _real(q):
			continue
		var pt: Vector3 = q.f.torso.global_position
		var near := a if a.is_equal_approx(b) else Geometry3D.get_closest_point_to_segment(pt,a,b)
		if skin==q.f or (near.distance_to(pt)<=width+0.68 and sees(near,pt)):
			_clear(q)


func felt(school: String,at: Vector3,r: float,_energy: float,_from: Vector3) -> void:
	if school=="light":
		lit_segment(at,at,r,null)


func _feed(_q: Dictionary,_old: float,_now: float) -> void: pass
func _surface(_q: Dictionary,_a: Vector3,_b: Vector3) -> bool: return false
func water(_at: Vector3,_r: float) -> void: pass


func active() -> bool:
	return super() or not listeners.is_empty()


func retire() -> void:
	for q: Dictionary in listeners.values():
		_clear(q)
	super()


func _exit_tree() -> void:
	for q: Dictionary in listeners.values():
		_clear(q)
	super()


func _flame(out: Array,at: Vector3,k: float,t: float,seed: int) -> void:
	for i in 9:
		var u := i/8.0
		var a := at+UP*u*k+flat_aim().cross(UP)*0.096*sin(TAU*u+seed+t*4.1)
		out.append(VoxelShape.cube(a,0.082+u*0.045,Lilac if i==8 else SKY,0.77))


func _details(out: Array,t: float) -> void:
	const Filament := preload("res://scripts/duel/pairs/wing_etch.gd")
	if held>=0.0 and not jet.is_empty():
		var tip_: Vector3 = jet.from+UP*0.0
		var end_: Vector3 = jet.to+UP*0.0
		for link: int in 9:
			Filament.line(out,tip_.lerp(end_,link/9.0),tip_.lerp(end_,(link+1)/9.0),0.075,Color("cea6ff"),1.18)
	super(out,t)
	# Two opposed tuning forks on the pressure front, never above
	# the listener. There is no enemy-position hint after impact.
	for q: Dictionary in fronts:
		for side: int in [-1,1]:
			var root: Vector3 = q.at+flat_aim().cross(UP)*side*0.48
			Ink.line(out,root-UP*0.24,root,0.081,Lilac)
			for sign_: int in [-1,1]:
				var tip := root+UP*0.29+flat_aim().cross(UP)*sign_*(0.082+0.019*sin(t*6.0))
				Ink.line(out,root,tip,0.055,MINT,0.86)


func glows() -> Array:
	var lights := super()
	for q: Dictionary in lights:
		q.c = Lilac
	return lights
