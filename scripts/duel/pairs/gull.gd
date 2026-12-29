extends "res://scripts/duel/pairs/flight_cast.gd"
## Each gust has a leading pressure hit and a fixed downwind lane.
## The gull has to fly through the lane to deliver a cut or a stolen item.
const Wind := preload("res://scripts/duel/pairs/gale.gd")
const Stock := preload("res://scripts/duel/pairs/rib_stock.gd")
var used_metal := {}
var wind: Wind
var lanes := []
var posts := []
var wall_due := 0.0
var front_paid := {}


func start() -> void:
	wind = Wind.new(self,float(cfg.speed_mps))
	super()


func _gust(a: Vector3,d: Vector3,r: float,degrees: float,life: float,single := 0) -> void:
	var g := wind.blow(a,d,degrees,r,life)
	g["single"] = single
	g["born"] = false
	g["repelled"] = false
	g["belt"] = false
	cue("snow_wind",a)


func bolt() -> void:
	_gust(ev.tip,ev.aim_dir,float(cfg.range_m),float(cfg.angle_deg),float(cfg.gust_s))


func burst() -> void:
	_gust(ev.tip,ev.aim_dir,float(cfg.burst_m),float(cfg.fan_deg),float(cfg.gust_s))


func nova() -> void:
	_gust(launch_at+UP,flat_aim(),float(cfg.nova_m),180.0,float(cfg.gust_s))


func open_beam() -> void:
	_gust(jet.from,jet.dir,float(cfg.beam_m),5.0,float(cfg.beam_s))


func raise() -> void:
	var a := spot_ahead()
	if a.is_finite() and sees(ev.tip,a+UP*0.31):
		_gust(a+UP*0.76,flat_aim(),float(cfg.raise_m),180.0,float(cfg.up_s))


func wall() -> void:
	var a := spot_ahead()
	if not a.is_finite():
		return
	var side := flat_aim().cross(UP)
	for sign_: float in [-1.0,1.0]:
		var foot := ground(a+side*sign_*float(cfg.half_m))
		if foot.is_finite() and sees(ev.tip,foot+UP*0.71):
			posts.append({"at":foot+UP*0.93,"dir":-side*sign_})
	wall_due = age+float(cfg.arm_s)


func intercept(f: Fighter,at: Vector3) -> void:
	var d := at.direction_to(skin_at(f,at))
	if spec.form=="imbue":
		_gust(at,flat_aim() if d.is_zero_approx() else d,float(cfg.coat_m)+0.61,73.0,0.32,f.get_instance_id())
	else:
		_gust(at+UP*0.78,flat_aim(),float(cfg.rune_m)+0.53,180.0,0.34,f.get_instance_id())


func _trace(g: Dictionary,f: Fighter) -> Dictionary:
	for point: Vector3 in meets_at(f,g.from,g.dir,float(g.far)):
		var w := wind.at(g,point)
		if g.belt:
			var off: Vector3 = point-g.from
			var forward := off.dot(g.dir)
			if forward<wind.tail(g) or forward>wind.head(g) or off.slide(g.dir).length()>float(cfg.width_m):
				continue
			w = [1.0,g.dir]
		if float(w[0])<=0.0 or not sees(g.from,point):
			continue
		var p := brushes(f,point,0.7) if f is Creature else f.torso
		if p==null:
			continue
		var axis: Vector3 = w[1].slide(UP).normalized()
		if axis.is_zero_approx():
			axis = flat_aim()
		return {"at":point,"p":p,"axis":axis,"k":float(w[0])}
	return {}


func _route(origin: Vector3,d: Vector3,reach: float,contact: Vector3,single: int) -> void:
	if not Bird.Slots.enough(self):
		return
	var far := minf(reach,maxf(3.0,(contact-origin).dot(d)+float(cfg.after_m)))
	var start := origin+d*0.297
	var end := origin+d*far
	var ray := PhysicsRayQueryParameters3D.create(origin,end,MASK)
	ray.hit_from_inside = true
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if not hit.is_empty():
		end = hit.position-d*0.31
	if (end-start).dot(d)<0.93:
		return
	var seat := start.lerp(end,clampf(((contact-start).dot(d)-0.74)/start.distance_to(end),0.06,0.74))
	var perch := seat+UP*0.81
	if not sees(start,seat) or not sees(seat,perch):
		return
	var span := Tuning.f("combo.air_beasts.lane_s")
	var body := hatch(perch,d,span+float(cfg.ground_s),single,spec.form=="nova")
	if body==null:
		return
	body.route = {"start":start,"end":end,"stop":age+span,"next":age+Tuning.f("combo.air_beasts.dive_interval_s"),"along":d}
	body.mode = "wheel"
	if spec.form=="imbue":
		# The sleeve has already struck its sender. Its one bird may
		# carry an abandoned object away, never pay a second blow.
		hits[single] = INF
		body.mode = "dive"
		body.destination = contact
	lanes.append(body.route)
	note("lane",end)


func _read(g: Dictionary) -> void:
	for f: Fighter in others():
		var id := f.get_instance_id()
		if not valid(f,g.single) or front_paid.has(id):
			continue
		var q := _trace(g,f)
		if q.is_empty():
			continue
		var d: Vector3 = q.axis
		var k := clampf(float(q.k)*sqrt(spec.power),0.59,1.0)
		if not hit_body(f,q.p,q.at,d,budget*float(cfg.pressure_k)*k,d*float(cfg.push_mps)*k):
			if blocked.has(id):
				g.repelled = true
			continue
		front_paid[id] = true
		note("front",id)
		if not g.born or (spec.form=="nova" and birds.size()<2):
			_route(g.from,d,float(g.far),q.at,g.single)
			g.born = true
	if not g.born and not g.repelled and wind.head(g)>=float(g.far) and spec.form!="imbue":
		var d := (g.dir as Vector3).slide(UP).normalized()
		if d.is_zero_approx():
			d = flat_aim()
		_route(g.from,d,float(g.far),g.from+d*minf(float(g.far)*0.64,5.3),g.single)
		g.born = true


func flock(dt: float) -> void:
	if not posts.is_empty() and age>=wall_due:
		for p: Dictionary in posts:
			_gust(p.at,p.dir,float(cfg.half_m)*2.0,0.0,float(cfg.wall_s))
			wind.gusts[-1].belt = true
		posts.clear()
	wind.step(dt)
	for g: Dictionary in wind.gusts:
		_read(g)
	lanes = lanes.filter(func(r):return age<float(r.stop))


func _eligible_item(b: RigidBody3D) -> bool:
	if not Stock._free(self,b) or b.freeze or b.collision_layer==0 or not b.visible or b.mass>Tuning.f("combo.air_beasts.carry_kg"):
		return false
	if b is Breakable.Piece:
		return b.is_in_group(&"ammo")
	if not b is Weapon:
		return false
	if b.has_meta(&"ord_pick_owner") or b.has_meta(&"pinch_transit"):
		return false
	return not is_instance_valid(b.holder) and b.stuck==null and not b.welded and b.chain_links.is_empty() and not is_instance_valid(b.chain_parent)


func _snatch(body: Bird) -> void:
	if body.taken or not body.hold.items.is_empty():
		return
	var pool := get_tree().get_nodes_in_group(&"ammo") as Array
	if is_instance_valid(Combat.current):
		for w: Variant in Combat.current.loose_weapons:
			if is_instance_valid(w) and w is Weapon:
				pool.append(w)
	var best := float(cfg.snatch_m)
	var item: RigidBody3D
	for v: Variant in pool:
		if not is_instance_valid(v) or not v is RigidBody3D or not _eligible_item(v):
			continue
		var gap := body.global_position.distance_to(v.global_position)
		if gap<best and Stock.clear(self,body.hold,v,body.global_position,v.global_position):
			best = gap
			item = v
	if item!=null:
		body.taken = true
		body.hold.dir = body.axis
		Stock.attach(self,body.hold,item)
		note("snatched",item.get_instance_id())


func unload(body: Bird) -> void:
	for e: Dictionary in body.hold.items.duplicate():
		Stock.release(self,body.hold,e)
	lanes.erase(body.route)


func _drop(body: Bird) -> void:
	for e: Dictionary in body.hold.items.duplicate():
		Stock.release(self,body.hold,e)


func _victim(body: Bird,grounded: bool) -> Dictionary:
	var best := float(cfg.seek_m)
	var chosen := {}
	for f: Fighter in others():
		var id := f.get_instance_id()
		if not valid(f,body.prey) or float(hits.get(id,0.0))>age:
			continue
		var q := target_piece(body,f,false)
		if q.is_empty() or float(q.gap)>best:
			continue
		if not grounded:
			var point := Geometry3D.get_closest_point_to_segment(q.at,body.route.start,body.route.end)
			if point.distance_to(q.at)>float(cfg.width_m) or not body.clear(body.route.start,point):
				continue
		if not body.clear(body.global_position,q.at):
			continue
		best = q.gap
		chosen = q
	return chosen


func _strike(body: Bird,q: Dictionary) -> void:
	var d := body.axis if body.mode!="ground" else body.face
	var k := Tuning.f("combo.payload_share")
	if hit_body(q.f,q.p,q.at,d,budget*float(cfg.peck_k)*k,d*float(cfg.dive_push)*k,true):
		hits[q.f.get_instance_id()] = age+Tuning.f("combo.air_beasts.dive_interval_s")
		note("pecks",int(told.get("pecks",0))+1)


func _walk(body: Bird,dt: float) -> void:
	var a := body.global_position
	var here := body.floor_at(a)
	if not here.is_finite():
		body.retire("lost")
		return
	var perch := here+UP*0.329
	if a.y>perch.y+0.06:
		if not body.fly(perch,float(cfg.land_mps),dt):
			body.retire("landed")
		return
	var q := _victim(body,true)
	if q.is_empty():
		return
	var d := ((q.at as Vector3)-a).slide(UP)
	if d.length()<=float(cfg.beak_m) and absf(q.at.y-a.y)<1.12:
		_strike(body,q)
		body.retire("spent")
		return
	var spot := body.floor_at(a+d.limit_length(dt*float(cfg.walk_mps)))
	if spot.is_finite() and absf(spot.y-here.y)<0.19:
		body.fly(spot+UP*0.329,float(cfg.walk_mps),dt)


func advance(body: Bird,dt: float) -> void:
	var lane := body.route
	if age>=lane.stop:
		if body.mode!="ground":
			_drop(body)
			body.mode = "ground"
			note("grounded",body.get_instance_id())
		_walk(body,dt)
		return
	if not body.clear(lane.start,lane.end):
		body.retire("crosswall")
		return
	var a := body.global_position
	if body.mode=="wheel":
		var rise := 0.87+sin(age*4.31)*0.35
		var turn := lane.start as Vector3
		var pos := turn+UP*rise+body.axis*(0.51+0.37*cos(age*4.31))+body.axis.cross(UP)*sin(age*4.31)*0.39
		if age>=float(lane.next) and a.distance_to(pos)<0.81:
			var q := _victim(body,false)
			body.destination = q.at if not q.is_empty() else (lane.start as Vector3).lerp(lane.end,0.57)-UP*0.43
			body.mode = "dive"
			body.taken = false
			body.attempts += 1
			lane.next = age+Tuning.f("combo.air_beasts.dive_interval_s")
			note("dives",body.attempts)
			cue("shard_out",a)
		elif not body.fly(pos,float(cfg.cruise_mps),dt):
			body.retire("blocked")
		return
	if body.mode=="dive":
		if not body.fly(body.destination,float(cfg.dive_mps),dt):
			body.retire("blocked")
			return
		_snatch(body)
		var q := _victim(body,false)
		if not q.is_empty() and q.gap<=float(cfg.beak_m):
			_strike(body,q)
			body.mode = "carry"
		elif body.global_position.distance_to(body.destination)<0.123:
			body.mode = "carry"
	else:
		var end: Vector3 = lane.end+UP*0.16
		if not body.fly(end,float(cfg.dive_mps),dt):
			body.retire("blocked")
			return
		_snatch(body)
		if body.global_position.distance_to(end)<0.12:
			_drop(body)
			if spec.form=="imbue":
				body.retire("spent")
				return
			body.mode = "wheel"
	if not body.hold.items.is_empty():
		body.hold.at = body.global_position-UP*0.223
		Stock.follow(self,body.hold,dt)


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	super(school,at,r,energy,from)
	if retired or school!="earth":
		return
	for g: Dictionary in wind.gusts.duplicate():
		if wind.at(g,at)[0]>0.0:
			wind.gusts.erase(g)
			note("earthbreak")
	for body: Bird in birds.duplicate():
		if body.mode!="ground" and Geometry3D.get_closest_point_to_segment(at,body.route.start,body.route.end).distance_to(at)<=r:
			body.retire("crosswall")


func busy() -> bool:
	return super() or not posts.is_empty() or not wind.gusts.is_empty()


func retire() -> void:
	posts.clear()
	lanes.clear()
	if wind!=null:
		wind.gusts.clear()
	super()


func paint(out: Array) -> void:
	super(out)
	var t := 0.0 if quiet else age
	for post: Dictionary in posts:
		Line.line(out,post.at-UP*0.89,post.at+UP*0.87,0.094,Bird.OCHRE)
	for g: Dictionary in wind.gusts:
		var far := wind.head(g)
		for i in 9:
			var d: Vector3 = g.dir.rotated(UP,TAU*i/9.0 if g.ring else (i-4)*float(g.half)/4.0)
			var tip: Vector3 = g.from+d*far
			Line.line(out,tip,tip-d*0.42,0.052,Bird.WHITE,0.76)
	for q: Dictionary in lanes:
		var d: Vector3 = q.along
		for j in 12:
			var u := fposmod(j*0.087+t*0.74,1.0)
			var a: Vector3 = q.start.lerp(q.end,u)+d.cross(UP)*(0.41*sin(j*11.9))+UP*(0.31*cos(2.0*j))
			Line.line(out,a,a+d*0.47,0.043,Bird.WHITE if j%3 else Bird.OCHRE,0.63)
