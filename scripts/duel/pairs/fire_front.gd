extends "res://scripts/duel/pairs/resonant_ember.gd"
## A corner can transmit pressure. Heat always needs a straight
## unblocked segment from this front's own point of origin.
var climbs := []
var first_wall := {}
var hot_voice := true


func _wave(a: Vector3,d: Vector3,reach: float,k: float,ring := false,seed := false) -> void:
	if muted or retired or not a.is_finite() or fronts.size()>=4:
		return
	var face := d.normalized() if not d.is_zero_approx() else flat_aim()
	fronts.append({"from":a,"at":a,"dir":face,"reach":reach,"k":k,"ring":ring,"radius":0.0,
		"r":0.22 if ring else float(cfg.front_m),"hot":hot_voice,"seed":seed,"next":age,"blocked":false})
	cue("splinter_hum",a)
	note("rolling",a)


func bolt() -> void:
	_wave(ev.tip,ev.aim_dir,float(cfg.beam_m),1.0)


func burst() -> void:
	_wave(ev.tip,ev.aim_dir,clampf(ev.tip.distance_to(ev.lock_point),1.19,float(cfg.burst_m)),0.91,false,true)


func nova() -> void:
	_wave(source.torso.global_position,flat_aim(),float(cfg.nova_m),0.91,true)


func _lane(dt: float) -> void:
	jet = stream(dt)
	if muted or jet.is_empty() or age<beat_at:
		return
	beat_at = age+float(cfg.beam_gap)
	_wave(jet.from,jet.dir,float(cfg.beam_m),0.82)


func place(at: Vector3,radius: float,k: float,single := 0,along := Vector3.ZERO) -> void:
	if spec.form in ["raise","wall"]:
		_new_site(at,radius,k)
	elif spec.form=="imbue":
		var from := source.torso.global_position
		for f: Fighter in others():
			if not eligible(f,single):
				continue
			var p := brushes(f,from,float(cfg.coat_m))
			if is_instance_valid(p):
				var pt := p.to_global(p.to_local(from).clamp(-p.half_ext,p.half_ext))
				if sees(from,pt):
					_thump(f,p,pt,along,k,hot_voice)
			break
	else:
		_wave(at+UP*0.363,flat_aim(),maxf(radius,float(cfg.arc_m)),k,true)


func _ring(q: Dictionary) -> void:
	var a: Vector3 = q.at+UP*0.83
	if spec.form=="raise":
		_wave(a,flat_aim(),float(q.r),float(q.k),true)
		_booming(a,float(q.r))
		return
	for row_: Array in near(a,float(q.r)):
		var f: Fighter = row_[0]
		if eligible(f) and not struck.has(f.get_instance_id()):
			_wave(a,flat_aim(),float(q.r),float(q.k),true)
			q.beat = age+0.33
			break


func _path(a: Vector3,b: Vector3) -> float:
	if sees(a,b):
		return 1.0
	var side := a.direction_to(b).cross(UP).normalized()*float(cfg.bend_m)
	for sign_: int in [-1,1]:
		var edge := a+side*sign_
		var far := b+side*sign_
		if sees(a,edge) and sees(edge,far) and sees(far,b):
			return 0.5
	return 0.0


func _ignite_prop(prop: Breakable,at: Vector3) -> void:
	if not is_instance_valid(court.matter) or not is_instance_valid(prop) or prop.broken or prop.kind not in ["wood","paper","straw","cloth"]:
		return
	var id := prop.get_instance_id()
	if charred.has(id) or charred.size()>=int(cfg.prop_n):
		return
	charred[id] = true
	court.matter.contact_prop(prop,at,"fire",null,clampf(spec.power*Tuning.f("combo.payload_share"),0.41,1.0))
	if court.matter.prop_state(prop).burning:
		note("fuel",id)


func _climb(at: Vector3,normal: Vector3,body: Breakable) -> void:
	if climbs.size()>=6:
		return
	var origin := at+normal*0.093
	var top := origin+UP*Tuning.f("combo.fire_front.climb_m")
	var high := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(origin,top,MASK))
	if not high.is_empty():
		top = high.position
		_ignite_prop(SolidPieces.breakable_of(high.collider),top)
	var foot := ground(origin)
	if foot.is_finite():
		origin = foot+UP*0.076
		top.y = minf(top.y,foot.y+Tuning.f("combo.fire_front.climb_m"))
	climbs.append({"at":origin,"top":top,"born":age})
	_ignite_prop(body,at)
	for j in 5:
		var pt := origin.lerp(top,(j+0.5)/5.0)
		var edge := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(pt,pt-normal*0.39,MASK))
		if not edge.is_empty():
			_ignite_prop(SolidPieces.breakable_of(edge.collider),edge.position)
	note("climbed",at)
	cue("fire_wave",at)


func _surface(q: Dictionary,a: Vector3,b: Vector3) -> bool:
	if (not q.hot and not q.seed) or a.distance_squared_to(b)<0.0001:
		return false
	var h := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a,b,MASK))
	if h.is_empty():
		return false
	var point: Vector3 = h.position
	var normal: Vector3 = h.normal
	var lip := point+normal*0.061
	if not sees(q.from,lip):
		return false
	if q.seed:
		q.at = lip
	var key := point.snapped(Vector3.ONE*1.44)
	if q.hot and not first_wall.has(key) and absf(normal.y)<0.62:
		first_wall[key] = true
		_climb(point,normal,SolidPieces.breakable_of(h.collider))
	return true


func _feed(q: Dictionary,old: float,now: float) -> void:
	if not q.hot or charred.size()>=int(cfg.prop_n):
		return
	var a: Vector3 = q.from
	var d: Vector3 = q.dir
	for prop: Breakable in Breakable.all.duplicate():
		if not is_instance_valid(prop) or prop.broken or prop.is_queued_for_deletion() or prop.kind not in ["wood","cloth","straw","paper"] or charred.has(prop.get_instance_id()) or not court.is_ancestor_of(prop):
			continue
		if prop.global_position.distance_to(q.at)>float(q.r)+3.4:
			continue
		var box := Growth.box_of(prop)
		var where: Vector3 = q.at
		if q.ring:
			where = a+a.direction_to(box.get_center()).slide(UP).normalized()*now
		var pt := where.clamp(box.position,box.end)
		var span := (pt-a).slide(UP).length() if q.ring else (pt-a).dot(d)
		if span<old-0.69 or span>now+0.29 or absf(pt.y-where.y)>1.12:
			continue
		if not q.ring and (pt-where).slide(d).slide(UP).length()>float(q.r):
			continue
		if _visible_prop(a,pt,prop):
			_ignite_prop(prop,pt)


func _touch_arc(q: Dictionary,old: float,now: float) -> void:
	var origin: Vector3 = q.from
	var forward: Vector3 = q.dir
	for f: Fighter in others():
		if not eligible(f) or struck.has(f.get_instance_id()) or not is_instance_valid(f.torso):
			continue
		var ref_: Vector3 = q.at
		if q.ring:
			ref_ = origin+origin.direction_to(f.torso.global_position).slide(UP).normalized()*now
		var p := brushes(f,ref_,float(cfg.front_m)) if f is Creature or q.ring else f.torso
		if not is_instance_valid(p):
			continue
		var dir := (p.global_position-origin).normalized() if q.ring else forward
		var local := p.to_local(origin)
		var edge := p.to_global(local.clamp(-p.half_ext,p.half_ext))
		var dp := edge-origin
		var dist := dp.slide(UP).length() if q.ring else dp.dot(forward)
		if dist<old-0.31 or dist>now+0.21:
			continue
		if not q.ring and dp.slide(forward).length()>float(cfg.front_m):
			continue
		var path := _path(origin,edge)
		if path<=0.0:
			continue
		if q.seed:
			if warded(f,dir,edge,"sound"):
				q.blocked = true
			q.reach = now
			return
		var hot := bool(q.hot) and path>=1.0
		if _thump(f,p,edge,dir,float(q.k)*path,hot):
			if path<1.0:
				note("bent",f.get_instance_id())
		elif blocked.has(f.get_instance_id()) and spec.form=="bolt":
			q.blocked = true
			return


func _advance_waves(dt: float,_read: bool) -> void:
	climbs = climbs.filter(func(q):return age-float(q.born)<0.68)
	for q: Dictionary in fronts.duplicate():
		var old := float(q.radius)
		var now := minf(float(q.reach),old+dt*float(cfg.speed_mps))
		var prev: Vector3 = q.at
		q.radius = now
		if q.ring:
			q.r = now
			if q.hot:
				for i in 8:
					var offset := flat_aim().rotated(UP,i*TAU/8.0)
					_surface(q,q.from+offset*old,q.from+offset*now)
		else:
			q.at = q.from+q.dir*now
			if _surface(q,prev,q.at):
				if q.seed:
					q.reach = now
				else:
					q.hot = false
		_touch_arc(q,old,now)
		if q.blocked:
			fronts.erase(q)
			continue
		if not q.seed and (age>=float(q.next) or now>=float(q.reach)):
			q.next = age+0.047
			_feed(q,old,now)
			if q.ring:
				_brittle(q.from,now+0.42,maxf(0.0,old-0.87))
			else:
				_brittle(q.at,float(cfg.front_m))
		if now>=float(q.reach):
			fronts.erase(q)
			if q.seed:
				_wave(q.at,flat_aim(),float(cfg.arc_m),float(q.k),true)
				if not fronts.is_empty():
					fronts.back().hot = q.hot
			_booming(q.at,float(cfg.arc_m))


func _after_water(at: Vector3,r: float) -> void:
	for q: Dictionary in fronts:
		if q.at.distance_to(at)<r+float(q.r):
			q.hot = false
			note("cooled",at)
	if coat>0.0 and source.torso.global_position.distance_to(at)<r+0.65:
		hot_voice = false
	climbs = climbs.filter(func(q):return at.distance_to(q.at)>r+0.7)


func active() -> bool:
	return super() or not climbs.is_empty()


func _details(out: Array,t: float) -> void:
	for q: Dictionary in fronts:
		var n := 28 if q.ring else 13
		for i: int in n:
			var u := i/float(n-1)
			var d: Vector3 = flat_aim().rotated(UP,u*TAU) if q.ring else q.dir
			var side := d.cross(UP).normalized()
			var a: Vector3 = q.from+d*float(q.radius) if q.ring else q.at+side*(u-0.5)*float(cfg.front_m)*2.0-d*pow(u-0.5,2)*0.92
			for j in 3:
				var pt := a-d*j*0.128+UP*(j*0.143+0.133*sin(i*0.53+t*6.1))
				out.append(VoxelShape.cube(pt,0.114,MINT if j%2 else SKY,1.12))
			if q.hot and i%2==0:
				_flame(out,a-UP*0.23,0.62+0.086*sin(i+t*8.0),t,i)
	for climb: Dictionary in climbs:
		var u := clampf((age-float(climb.born))/0.31,0.0,1.0)
		for i in 6:
			var a: Vector3 = climb.at.lerp(climb.top,u*i/6.0)
			_flame(out,a,0.36,t,i)
