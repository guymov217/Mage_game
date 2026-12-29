extends "res://scripts/duel/pairs/fourfold.gd"
## Save four places and choose one of the wrong three. A real replay is
## a contact test at its new location, never a deferred hit on the victim.
const AMBER := Color("ffd065")
const SILVER := Color("d8dbf3")
const SLATE := Color("596084")
var used_target := {}
var records := []
var tickets := []
var rerolled := false
var replayed := false


func start() -> void:
	super()
	if tickets.is_empty():
		tickets = offsets.duplicate()


func _touch(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,k: float) -> bool:
	if not super(f,p,at,d,k):
		return false
	if tickets.is_empty():
		tickets = offsets.duplicate()
	_book(at,d.normalized(),k)
	return true


func stopped(hit: Dictionary) -> void:
	if not is_instance_valid(hit.get("fighter")) and hit.get("at",Vector3.INF).is_finite():
		_book(hit.at-hit.dir*0.12,hit.dir,0.92)


func _book(at: Vector3,d: Vector3,k: float) -> void:
	if records.size()>=int(cfg.rows) or tickets.size()!=3 or not at.is_finite():
		return
	var locations := [at]
	var dir := d if not d.is_zero_approx() else flat_aim()
	for delta: Vector3 in tickets:
		var offset := delta
		if spec.form in ["burst","bolt"]:
			# Reconstruct the silent body's own lane at the real depth.
			var axis := ev.aim_dir
			var strength := tan(deg_to_rad(float(cfg.burst_deg)))/float(cfg.lane_m) if spec.form=="burst" else 0.084
			var fake := (axis+delta*strength).normalized()
			offset = (fake-axis)*ev.tip.distance_to(at)
		var end := at+offset
		var start := ev.tip if spec.form in ["burst","bolt"] else at
		var q := PhysicsRayQueryParameters3D.create(start,end,MASK)
		var obstacle := get_world_3d().direct_space_state.intersect_ray(q)
		if not obstacle.is_empty():
			end = (obstacle.position as Vector3)+(obstacle.normal as Vector3)*0.076
		locations.append(end)
	var chosen := rng.randi_range(1,3)
	var when := age+Tuning.f("combo.time.replay_s")
	records.append({"places":locations,"pick":chosen,"due":when,"dir":dir,"k":k,"original":at})
	note("shuffled",chosen)


func _replay(q: Dictionary) -> void:
	var at: Vector3 = q.places[q.pick]
	replayed = true
	note("returned_at",at)
	var d: Vector3 = q.dir
	splash(at,-d,12,1.71,0.055,[SILVER,SLATE,AMBER],0.8)
	cue("bubble_pop",at)
	for f: Fighter in others():
		var id := f.get_instance_id()
		if not _allowed(f) or used_target.has(id) or left_for(f)<=0.05:
			continue
		var p := brushes(f,at,float(cfg.catch_m))
		if not _live(p):
			continue
		var impact := p.to_global(p.to_local(at).clamp(-p.half_ext,p.half_ext))
		if at.distance_to(impact)>float(cfg.catch_m) or not sees(at,impact):
			continue
		var way := at.direction_to(impact)
		if way.length_squared()<0.01:
			way = d
		if warded(f,way,impact,"time"):
			continue
		var j := budget*float(cfg.hit_k)*float(q.k)*Tuning.f("combo.payload_share")
		var h := blow(f,p,impact,way,j,"time","blunt")
		if h==null:
			continue
		h.set_meta(&"bone_safe",true)
		h.set_meta(&"school_trial",true)
		h.set_meta(&"replay_at",at)
		eats(h,float(cfg.gouge_m)*0.65)
		var flat := way.slide(UP).normalized()
		pay_off(f,flat_aim() if flat.is_zero_approx() else flat,float(cfg.second_mps),Etch.pay(false),"time")
		used_target[id] = true
		note("echo_hit",id)


func advance(dt: float) -> void:
	super(dt)
	for q: Dictionary in records.duplicate():
		if age>=float(q.due):
			records.erase(q)
			_replay(q)


func lit_segment(a: Vector3,b: Vector3,width: float,skin: Fighter) -> void:
	super(a,b,width,skin)
	if retired or opened:
		return
	for q: Dictionary in records:
		for lane: Vector3 in q.places:
			var nearest := Geometry3D.get_closest_point_to_segment(lane,a,b) if a!=b else a
			if lane.distance_to(nearest)<=width+0.23 and sees(lane,nearest):
				_expose()
				return


func felt(school: String,at: Vector3,r: float,energy: float,from_: Vector3) -> void:
	super(school,at,r,energy,from_)
	if retired or rerolled or school!="chaos":
		return
	for q: Dictionary in records:
		# The final gold warning is binding. No last-frame swap.
		if float(q.due)-age<=float(cfg.tell_s):
			continue
		for lane: Vector3 in q.places:
			if lane.distance_to(at)>r+0.26 or not sees(lane,at):
				continue
			q.pick = 1+posmod(int(q.pick)-1+rng.randi_range(1,2),3)
			rerolled = true
			note("scrambled",q.pick)
			return


func active() -> bool:
	return super() or not records.is_empty()


func clear_objects() -> void:
	records.clear()
	tickets.clear()
	super()


func _orb(out: Array,a: Vector3,d: Vector3,scale_: float) -> void:
	var side := d.cross(UP).normalized()
	if side.is_zero_approx():
		side = Vector3.RIGHT
	for i in 7:
		var top := UP*(i-3)*0.064*scale_
		var w := (0.064+absf(i-3)*0.049)*scale_
		Etch.line(out,a+top-side*w,a+top+side*w,0.064*scale_,SLATE if i in [0,6] else SILVER,0.52)
	out.append(VoxelShape.cube(a,0.101*scale_,Snowglass,1.37))


func _panel(out: Array,a: Vector3,high: bool,t: float) -> void:
	if spec.form!="wall":
		super(out,a,high,t)
		return
	# Use the same clock on every lane. Only the final replay cue is gold.
	var side := flat_aim().cross(UP)
	var throat := a+UP*0.91
	for sign_: float in [-1.0,1.0]:
		var rim := throat+UP*(0.72*sign_)
		Etch.line(out,rim-side*0.436,rim+side*0.436,0.085,SLATE,0.76)
		Etch.line(out,rim-side*0.35,rim+side*0.35,0.048,SILVER,1.22)
		for edge: float in [-1.0,1.0]:
			var corner := rim+side*(0.36*edge)
			Etch.line(out,corner,throat+side*(0.032*edge),0.068,SILVER,1.09)
			out.append(VoxelShape.cube(corner,0.127,Violetglass,1.29))
	for i in 4:
		var width := side*(0.245-0.058*i)
		var pile := throat-UP*(0.625-0.073*i)
		Etch.line(out,pile-width,pile+width,0.073,Violetglass,0.93)
		var falling := throat+UP*(0.18-fposmod(t*0.75+i*0.142,0.56))
		out.append(VoxelShape.cube(falling,0.068,Snowglass,1.37))


func picture(out: Array,t: float) -> void:
	super(out,t)
	for q: Dictionary in records:
		var warning := float(q.due)-age<float(cfg.tell_s)
		for i: int in q.places.size():
			if opened and i!=q.pick:
				continue
			var at: Vector3 = q.places[i]
			var real: bool = i==q.pick and (warning or opened)
			var color := AMBER if real else SILVER
			var side := flat_aim().cross(UP)
			for j in 9:
				var d := side.rotated(flat_aim(),j*TAU/9.0+t*2.35)
				var p := at+d*float(cfg.catch_m)
				Etch.line(out,p-d*0.084,p+d*0.081,0.063,color,1.36 if real else 0.53)
			if real:
				var axis := side.rotated(flat_aim(),(float(q.due)-age)*TAU)
				Etch.line(out,at,at+axis*float(cfg.catch_m),0.072,AMBER,1.46)
