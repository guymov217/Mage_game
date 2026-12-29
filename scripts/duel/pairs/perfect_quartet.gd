extends "res://scripts/duel/pairs/mirror_force.gd"
## The three silent paths have no SolidPieces, wards, collision layers
## or queued strikes. Their clocks survive an early Ward or Space.
const Copy := preload("res://scripts/duel/pairs/silent_twin.gd")
const Reveal := preload("res://scripts/duel/pairs/flare_reveal.gd")
var offsets := []
var pictures := []
var echoes := []
var station_echo := []
var next_hum := 0.0
var opened := false
var true_spot := Vector3.INF
var steady := 1.0


func start() -> void:
	steady = clampf(Tuning.f("spell.arcane_payload_power"),0.0,1.0)
	var lanes := [-2,-1,1,2]
	lanes.remove_at(rng.randi_range(0,3))
	for lane: int in lanes:
		var axis := flat_aim() if spec.form=="wall" else flat_aim().cross(UP)
		offsets.append(axis*lane*float(cfg.lane_m))
	super()
	if spec.form not in ["bolt","burst"]:
		_archive()
	note("silent_count",offsets.size())


func release_look() -> Dictionary:
	# No extra travel lamp betraying the live member.
	return {"chunks":[Snowglass,Violetglass],"sparks":[PrismWindow,Snowglass],"light":Color.BLACK,"n":9}


func glows() -> Array:
	return []


func burst() -> void:
	# Exactly four pops across one short fan, three without force.
	_send(ev.aim_dir,0.91)


func travelling(p: SolidPieces.Piece) -> void:
	var wide := spec.form=="burst"
	for delta: Vector3 in offsets:
		var angle := tan(deg_to_rad(float(cfg.burst_deg)))/float(cfg.lane_m) if wide else 0.084
		var aim := (p.vel.normalized()+delta*angle).normalized()
		var end := p.pos+aim*float(cfg.burst_m if wide else cfg.range_m)
		var test := PhysicsRayQueryParameters3D.create(p.pos,end,MASK)
		var hit := get_world_3d().direct_space_state.intersect_ray(test)
		if not hit.is_empty():
			end = hit.position
		pictures.append({"at":p.pos,"dir":aim,"speed":p.vel.length(),"left":p.pos.distance_to(end)})
	true_spot = p.pos


func _archive() -> void:
	if not trap.is_empty():
		station_echo.append({"at":trap.at,"r":trap.r})
	for site: Dictionary in sites:
		station_echo.append({"at":site.at,"r":0.0})
	if coat>0.0:
		for delta: Vector3 in offsets:
			var image := Copy.new()
			add_child(image)
			image.place(source,source.torso.global_position+delta,coat)
			echoes.append({"image":image,"delta":delta})


func _drop_copies() -> void:
	for q: Dictionary in echoes:
		if is_instance_valid(q.image):
			q.image.hide()
			q.image.queue_free()
	echoes.clear()


func _lamp() -> Vector3:
	for p: SolidPieces.Piece in thrown:
		if p.in_flight():
			return p.pos
	if not ray.is_empty():
		return ray.to
	if not sites.is_empty():
		return sites[sites.size()>>1].at+UP*0.75
	if not trap.is_empty():
		return trap.at+UP*0.19
	if coat>0.0 and is_instance_valid(source.torso):
		return source.torso.global_position
	return circle_at


func advance(dt: float) -> void:
	super(dt)
	if spec.form=="burst":
		for body: SolidPieces.Piece in thrown:
			if body.in_flight() and body.pos.distance_to(ev.tip)>=float(cfg.burst_m):
				body.state = SolidPieces.GONE
				prints.append({"at":body.pos,"dir":body.vel.normalized(),"t":age})
	true_spot = _lamp()
	if true_spot.is_finite() and age>=next_hum:
		cue("splinter_hum",true_spot)
		note("hum",true_spot)
		next_hum = age+float(cfg.chime_s)
	if opened:
		return
	for p: Dictionary in pictures.duplicate():
		var distance := minf(float(p.left),float(p.speed)*dt)
		p.at += p.dir*distance
		p.left -= distance
		if float(p.left)<=0.0001:
			if spec.form=="burst":
				prints.append({"at":p.at,"dir":p.dir,"t":age})
			pictures.erase(p)
	if age>=spec.duration_s or spec.form=="rune" and trap.is_empty() and told.has("sprung"):
		station_echo.clear()
	if not echoes.is_empty():
		if coat<=0.0 or not is_instance_valid(source.torso) or Reveal.marked(source):
			_drop_copies()
		else:
			for q: Dictionary in echoes:
				var a: Vector3 = source.torso.global_position
				var at: Vector3 = a+q.delta
				if sees(a,at):
					q.image.global_position = at
					q.image.show()
					q.image.track(coat)
				else:
					q.image.hide()


func _crosses(a: Vector3,b: Vector3,pt: Vector3,width: float) -> bool:
	if not pt.is_finite():
		return false
	var near := a if a.is_equal_approx(b) else Geometry3D.get_closest_point_to_segment(pt,a,b)
	return near.distance_to(pt)<=width and sees(near,pt)


func _expose() -> void:
	if opened:
		return
	opened = true
	offsets.clear()
	pictures.clear()
	station_echo.clear()
	_drop_copies()
	note("revealed",true_spot)


func lit_segment(a: Vector3,b: Vector3,width: float,skin: Fighter) -> void:
	if opened or retired:
		return
	if skin==source or _crosses(a,b,_lamp(),width+0.44):
		_expose()
		return
	for q: Dictionary in pictures:
		if _crosses(a,b,q.at,width+0.24):
			_expose()
			return
	for delta: Vector3 in offsets:
		for item: Dictionary in station_echo:
			if _crosses(a,b,item.at+delta+UP*0.34,width+0.71):
				_expose()
				return
		if coat>0.0 and _crosses(a,b,source.torso.global_position+delta,width+0.72):
			_expose()
			return
		if not ray.is_empty():
			var pt := Geometry3D.get_closest_point_to_segment(a,ray.from,ray.to+delta)
			if _crosses(a,b,pt,width+0.11):
				_expose()
				return


func felt(school: String,at: Vector3,r: float,energy: float,from_: Vector3) -> void:
	super(school,at,r,energy,from_)
	if school=="light":
		lit_segment(at,at,r,null)


func cancel_at(at: Vector3,r: float,school: String) -> void:
	if school!="space":
		return
	if coat>0.0 and brushes(source,at,r)!=null:
		coat = 0.0
		note("swallowed",at)


func active() -> bool:
	return super() or not pictures.is_empty() or not station_echo.is_empty()


func clear_objects() -> void:
	_drop_copies()
	pictures.clear()
	station_echo.clear()
	offsets.clear()
	super()


func picture(out: Array,t: float) -> void:
	# The stabilizer holds the same constant size and light output as
	# the real orb. The false bodies lose no opacity in their final frame.
	if opened:
		return
	for q: Dictionary in pictures:
		var k := 1.0 if quiet or steady>=1.0 else 1.0+0.079*(1.0-steady)*sin(t*28.0)
		_orb(out,q.at,q.dir,k)
	for delta: Vector3 in offsets:
		if not station_echo.is_empty():
			for item: Dictionary in station_echo:
				if float(item.r)>0.0:
					_glyph(out,item.at+delta,item.r,t)
				else:
					_panel(out,item.at+delta,spec.form=="raise",t)
		elif spec.form=="nova":
			stage(out,delta*0.52,t)
		elif spec.form in ["beam","imbue"]:
			stage(out,delta,t)
