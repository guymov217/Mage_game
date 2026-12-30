extends "res://scripts/duel/pairs/hanging_lens.gd"
## A stagger and the soft first contact have separate radii. Every
## drum in a cast shares one claim per body, including the moving coat.
const Glass := preload("res://scripts/duel/pairs/timbre_break.gd")
const Chips := preload("res://scripts/duel/pairs/wave_debris.gd")
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const MINT := Color("80ffe5")
const LILAC := Color("e6d8ff")
const INK := Color("663e98")
var brittle := Glass.new()
var rattled := {}
var spent := {}
var last_foot := Vector3.INF
var stride := 0.0
var next_sound := 0.0


func start() -> void:
	super()
	if is_instance_valid(watch):
		watch.blade_walls.erase(self)


func release_look() -> Dictionary:
	return {"chunks":[MINT,INK,LILAC],"sparks":[LILAC,MINT],"light":LILAC,"n":17}


func cross_piece(_p: SolidPieces.Piece,_motion: Vector3) -> Dictionary:
	return {}


func intercept(_p: SolidPieces.Piece,_cut: Dictionary) -> bool:
	return false


func eligible(f: Fighter,single := 0) -> bool:
	if not super(f,single) or friend(f):
		return false
	if f is Creature:
		var summoner_slot := int(f.memory.get("summoner",-1))
		if summoner_slot>=0 and (summoner_slot==source.slot or SpellHits.teammate(summoner_slot,source)):
			return false
	return true


func measure(_f: Fighter,_p: VoxelPart) -> float:
	return 1.0


func _open(q: Dictionary) -> void:
	if spec.form=="raise":
		var a: Vector3 = q.at+UP*float(cfg.high_m)
		if sees(q.at+UP*0.11,a):
			var drum := _gate(a,a,flat_aim(),float(cfg.orb_m),"park",q.k)
			drum["hunt"] = true
		return
	super(q)


func _lane(dt: float) -> void:
	jet = stream(dt)
	if jet.is_empty():
		return
	if serial==0:
		_gate(jet.from,jet.to,jet.dir,float(cfg.orb_m),"tow",0.89)
	if gates.is_empty() or gates[0].mode!="tow":
		return
	var q: Dictionary = gates[0]
	var a: Vector3 = jet.from
	var b: Vector3 = jet.to
	q.goal = a.move_toward(b,minf(float(cfg.tow_m),maxf(0.0,a.distance_to(b)-0.18)))
	q.n = jet.dir


func _hunt(q: Dictionary) -> Vector3:
	var a: Vector3 = q.at
	var best := float(cfg.chase_m)
	var goal := a
	for f: Fighter in others():
		if not eligible(f) or struck.has(f.get_instance_id()) or not is_instance_valid(f.torso):
			continue
		var b := f.torso.global_position
		if a.distance_to(b)<best and sees(a,b):
			best = a.distance_to(b)
			goal = b
	return a.direction_to(goal)*float(cfg.chase_mps)


func _drift(q: Dictionary,v: Vector3,dt: float) -> void:
	if v.length_squared()<0.0001:
		return
	var a: Vector3 = q.at
	var n := v.normalized()
	var b := a+v*dt
	var ray := PhysicsRayQueryParameters3D.create(a,b+n*float(cfg.sweep_m),MASK)
	ray.hit_from_inside = true
	var wall := get_world_3d().direct_space_state.intersect_ray(ray)
	if not wall.is_empty():
		q.at = a.move_toward(wall.position,maxf(0.0,a.distance_to(wall.position)-float(cfg.sweep_m)))
		q["velocity"] = Vector3.ZERO
		if q.mode=="tow":
			_park(q)
		note("stopped",q.at)
		return
	q.n = n
	q.at = b


func _move_gate(q: Dictionary,dt: float) -> void:
	if q.mode=="wand":
		if coat<=0.0:
			gates.erase(q)
			return
		var a := source.torso.global_position
		q.at = a-UP*0.54
		if last_foot.is_finite() and not source.in_air():
			var dr := (a-last_foot).slide(UP).length()
			if dr<0.42:
				stride += dr
				if stride>=float(cfg.stride_m):
					stride = 0.0
					_drum_pulse(q)
		last_foot = a
		return
	if q.mode=="tow":
		if jet.is_empty():
			_park(q)
		else:
			var velocity: Vector3 = (q.goal-q.at).limit_length(13.2*dt)/maxf(dt,0.0001)
			_drift(q,velocity,dt)
			if q.mode=="tow":
				_touch_gate(q)
		return
	if q.mode=="park" and q.get("hunt",false):
		_drift(q,_hunt(q),dt)
		return
	super(q,dt)


func _stagger(f: Fighter,k: float) -> void:
	var id := f.get_instance_id()
	if spent.has(id) or not mobile(f) or Tuning.i("combo.zone_control_hits")<1:
		return
	spent[id] = true
	var span := control(f,float(cfg.stagger_s)*Tuning.f("combo.payload_share")*k)
	if span>0.0:
		f.stagger = maxf(f.stagger,span)
		note("staggered",id)
		note("span",span)


func _impact(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,k: float,frozen: bool) -> bool:
	if not super(f,p,at,d,k,frozen):
		return false
	_stagger(f,k)
	return true


func _shake(a: Vector3,r: float) -> void:
	for p: Breakable.Piece in Chips.candidates(self,a,r):
		if rattled.size()>=int(cfg.chip_n):
			return
		if rattled.has(p.get_instance_id()):
			continue
		var d := (p.global_position-a).slide(UP).normalized()
		if d.is_zero_approx():
			d = flat_aim()
		Chips.wake(p)
		p.apply_central_impulse((d+UP*0.63)*p.mass*float(cfg.chip_mps))
		rattled[p.get_instance_id()] = true
		note("rattled",p.get_instance_id())


func _drum_pulse(q: Dictionary) -> void:
	if q.get("quiet",false) or q.mode=="fall" or q.single!=0:
		return
	var a: Vector3 = q.at
	var r := Tuning.f("combo.drum.radius_m")
	q["last"] = age
	_flash(a,UP,q.k)
	if age>=next_sound:
		next_sound = age+0.15
		cue("splinter_burst",a)
	_shake(a,r)
	if spec.power>=1.0:
		brittle.strike(self,a,r,false)
	else:
		for b: Breakable in Breakable.all:
			if not is_instance_valid(b) or b.broken or b.kind not in ["glass","ice","crystal"] or not court.is_ancestor_of(b):
				continue
			var box := Growth.box_of(b)
			var p := a.clamp(box.position,box.end)
			if p.distance_to(a)<=r and sees(a,p+p.direction_to(a)*0.053):
				cue("snow_glint",p)
				note("rang",p)
				break
	for f: Fighter in others():
		if not eligible(f) or spent.has(f.get_instance_id()) or not is_instance_valid(f.torso):
			continue
		var p := brushes(f,a,r)
		if not is_instance_valid(p) or p.freeze or p.fighter!=f:
			continue
		var point := p.to_global(p.to_local(a).clamp(-p.half_ext,p.half_ext))
		if not sees(a,point):
			continue
		var d := a.direction_to(point)
		if d.is_zero_approx():
			d = flat_aim()
		if not warded(f,d,point,"sound"):
			_stagger(f,float(q.k)*Tuning.f("combo.drum.pulse_share"))
	note("beat",q.id)


func upkeep(dt: float) -> void:
	super(dt)
	for q: Dictionary in gates:
		if q.mode not in ["park","tow"] or q.get("quiet",false) or q.single!=0:
			continue
		if not q.has("next"):
			var phase := 0.44 if spec.form=="burst" else 0.0
			q["next"] = age+Tuning.f("combo.drum.beat_s")*(1.0-phase)
		if age>=float(q.next):
			q.next = age+Tuning.f("combo.drum.beat_s")
			_drum_pulse(q)


func gust(at: Vector3,r: float) -> void:
	if retired:
		return
	for q: Dictionary in gates:
		if q.at.distance_to(at)<=r+float(q.r) and sees(at,q.at):
			q["quiet"] = true
			note("smothered",q.id)


func felt(school: String,at: Vector3,r: float,_energy: float,_origin: Vector3) -> void:
	if retired:
		return
	if school=="gravity":
		for q: Dictionary in gates:
			if q.mode=="fall" or q.at.distance_to(at)>r+float(q.r) or not sees(at,q.at):
				continue
			if q.mode=="wand":
				coat = 0.0
			if q.mode=="tow":
				held = -1.0
				jet.clear()
			var soil := ground(q.at,13.0)
			q.goal = soil+UP*0.076 if soil.is_finite() else q.at-UP*3.0
			q.mode = "fall"
			q.end = age+1.21
			note("dropped",q.id)


func paint(out: Array) -> void:
	const FineInk := preload("res://scripts/duel/pairs/wing_etch.gd")
	if held>=0.0 and not retired and not jet.is_empty():
		var ray_from: Vector3 = jet.from
		var ray_to: Vector3 = jet.to
		for segment: int in range(10):
			FineInk.line(out,ray_from.lerp(ray_to,segment/10.0),ray_from.lerp(ray_to,(segment+1)/10.0),0.069,Color("baf2ff"),0.97)
	if spec.form=="wall":
		# Show each drum shell tightening before its real gate opens.
		var drum_axis := flat_aim().cross(UP)
		for mark: Dictionary in marks:
			var ready_k := clampf((age-float(mark.born))/float(cfg.arm_s),0.0,1.0)
			var hub: Vector3 = mark.at+UP*float(cfg.high_m)*(0.41+0.59*ready_k)
			var face := hub+UP*0.26
			for rib: int in range(12):
				var around := drum_axis.rotated(UP,rib*TAU/12.0)*0.37
				Ink.line(out,face+around,hub+around-UP*0.26,0.132,LILAC if rib%2 else INK,0.68)
				Ink.line(out,face+around,face,0.084,MINT,0.91)
			Ink.line(out,face+drum_axis*0.41+UP*0.61,face+UP*0.43*(1.0-ready_k),0.098,LILAC,1.07)
	var t := 0.0 if quiet else age
	for q: Dictionary in gates:
		var a: Vector3 = q.at
		var n: Vector3 = q.n if absf(q.n.y)<0.94 else flat_aim()
		var right := n.cross(UP).normalized()
		var armed: bool = not q.get("quiet",false) and q.mode!="fall"
		var bright := MINT if armed else INK
		var h := 0.0 if not armed or quiet else 1.0-clampf((age-float(q.get("last",-1.0)))/0.28,0.0,1.0)
		var radius := 0.22 if q.mode=="wand" else 0.39+0.093*h
		var cap := a+n*(0.17+h*0.16)
		for j in 12:
			var d := right.rotated(n,j*TAU/12.0)
			var edge := a+d*radius
			Ink.line(out,edge-n*0.23,edge+n*0.16,0.118,INK if j%2 else LILAC,0.47)
			Ink.line(out,edge+n*0.16,cap,0.105,bright,0.94)
			Ink.line(out,edge-n*0.21,a+right.rotated(n,(j+1)*TAU/12.0)*radius+n*0.17,0.051,LILAC,0.53)
			if armed and j%2==1:
				var tick := clampf(1.0-(float(q.get("next",age+1.0))-age)/Tuning.f("combo.drum.beat_s"),0.0,1.0)
				if j<tick*12.0:
					out.append(VoxelShape.cube(edge+d*0.084,0.099,MINT,1.21))
		out.append(VoxelShape.cube(cap,0.16,LILAC,1.17))
	if not jet.is_empty() and not gates.is_empty():
		Ink.line(out,jet.from,gates[0].at,0.062,LILAC,0.83)
	if not trap.is_empty():
		for j in 7:
			var d := flat_aim().rotated(UP,j*TAU/7.0)
			var a: Vector3 = trap.at+d*0.12+UP*0.042
			Ink.line(out,a,a+d*0.46+UP*(0.1+0.08*sin(t*3.29+j)),0.099,MINT if j%2 else INK,0.76)
	for q: Dictionary in flashes:
		var u := clampf((age-float(q.born))/0.26,0.0,1.0)
		for j in 14:
			var d := flat_aim().rotated(UP,j*TAU/14.0)
			var a: Vector3 = q.at+d*u*Tuning.f("combo.drum.radius_m")
			Ink.line(out,a,a+UP*(1.0-u)*(0.19+0.16*(j%3)),0.081,MINT,1.03)


func glows() -> Array:
	var lights := []
	for q: Dictionary in gates:
		if not q.get("quiet",false):
			lights.append({"at":q.at,"e":0.79,"r":1.47,"c":MINT})
		if lights.size()>=2:
			break
	return lights
