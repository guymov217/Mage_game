extends "res://scripts/duel/pairs/silent_edge.gd"
## Three draw-only trajectories keep going after the physical edge
## passes a guard. Only the real edge owns a body and its whistle.
var phantoms := []
var armour := []
var last_whistle := -1.0


func _offset(i: int) -> Vector3:
	var side := flat_aim().cross(UP)
	return (side*cos(i*TAU/3.0)+UP*sin(i*TAU/3.0))*float(cfg.offset_m)


func _footprint(i: int) -> Vector3:
	return flat_aim().rotated(UP,i*TAU/3.0+0.53)*float(cfg.copy_m)


func _send(at: Vector3,way: Vector3,k: float,turn := 0.0,speed := -1.0) -> void:
	var before := thrown.size()
	super(at,way,k,turn,speed)
	if exposed or before>=thrown.size():
		return
	var p: SolidPieces.Piece = thrown.back()
	var velocity := p.vel
	for i in 3:
		var off := _offset(i)
		var d := (way+off*0.139).normalized()
		phantoms.append({"a":at+off*0.14,"v":d*velocity.length(),"d":d,"turn":turn,"born":age})
	note("fakes",phantoms.size())


func imbue() -> void:
	super()
	for i in 3:
		var image := Echo.new()
		add_child(image)
		image.place(source,source.torso.global_position+_footprint(i),coat)
		armour.append(image)
	note("armour",armour.size())


func _remove_gear() -> void:
	for image: Node3D in armour:
		if is_instance_valid(image):
			image.hide()
			image.queue_free()
	armour.clear()


func animate(dt: float) -> void:
	for q: Dictionary in phantoms.duplicate():
		var b: Vector3 = q.a+q.v*dt
		if age-float(q.born)>float(cfg.fake_s) or not sees(q.a,b):
			phantoms.erase(q)
			continue
		q.a = b
	if coat<=0.0 or Reveal.marked(source):
		_remove_gear()
	for i: int in armour.size():
		var image = armour[i]
		var a := source.torso.global_position
		var b := a+_footprint(i)
		image.visible = sees(a,b) and ground(b).is_finite()
		image.global_position = b
		image.track(coat)
	# A persistent fence or beam still has an audible real edge. No
	# sound event is produced by an offset image, even on a Ward.
	if age>=last_whistle+0.42:
		var point := Vector3.INF
		if not saw.is_empty():
			point = saw.to
		elif not posts.is_empty():
			point = posts[posts.size()/2]+UP
		elif fan.is_finite():
			point = fan
		elif not trap.is_empty() and age>=float(trap.arm):
			point = trap.at+UP*0.16
		if point.is_finite():
			cue("stone_whistle",point)
			last_whistle = age
			note("tone",point)


func _lit(a: Vector3,b: Vector3,r: float) -> bool:
	var points := []
	for q: Dictionary in phantoms:
		points.append(q.a)
	for image: Node3D in armour:
		if is_instance_valid(image):
			points.append(image.global_position)
	for p: SolidPieces.Piece in thrown:
		if p.in_flight():
			points.append(p.pos)
	if not saw.is_empty():
		var cross := Geometry3D.get_closest_points_between_segments(a,b,saw.from,saw.to)
		if cross[0].distance_to(cross[1])<=r+float(cfg.offset_m) and sees(cross[0],cross[1]):
			return true
	var bases := []
	if not trap.is_empty():
		bases.append(trap.at+UP*0.21)
	if hunt.is_finite():
		bases.append(hunt+UP*float(cfg.rise_m))
	for foot: Vector3 in posts:
		bases.append(foot+UP*0.96)
	for at: Vector3 in bases:
		points.append(at)
		for i in 3:
			points.append(at+_footprint(i))
	if fan.is_finite():
		var centre := Geometry3D.get_closest_point_to_segment(fan,a,b) if not a.is_equal_approx(b) else a
		if centre.distance_to(fan)<=spec.radius_m+r and sees(centre,fan):
			return true
	for pt: Vector3 in points:
		var point := Geometry3D.get_closest_point_to_segment(pt,a,b) if not a.is_equal_approx(b) else a
		if pt.distance_to(point)<=r+0.33 and sees(pt,point):
			return true
	return false


func shine(a: Vector3,b: Vector3,r: float,_skin: Fighter) -> void:
	if exposed or not _lit(a,b,r):
		return
	exposed = true
	dismiss()
	note("revealed")


func dismiss() -> void:
	phantoms.clear()
	_remove_gear()


func busy() -> bool:
	return super() or not phantoms.is_empty()


func _plane(out: Array,a: Vector3,b: Vector3,t: float) -> void:
	var axis := a.direction_to(b)
	# Leave a gap between successive groups of false cuts so each
	# can be followed independently of the unbroken saw underneath.
	var count := 4 if not saw.is_empty() else 7
	for i in count:
		var u := fposmod(i/float(count)+t*1.7,1.0)
		Art._crescent(out,a.lerp(b,u),axis,0.52,0.21,t,4)


func _ring_copy(out: Array,a: Vector3,r: float,t: float) -> void:
	for j in 9:
		var d := flat_aim().rotated(UP,j*TAU/9.0+t*1.99)
		Art._crescent(out,a+d*r,d,0.37,0.172,t,4)


func paint(out: Array) -> void:
	super(out)
	if exposed:
		return
	var t := 0.0 if quiet else age
	for q: Dictionary in phantoms:
		Art._crescent(out,q.a,q.d,q.turn,by_size("half_m"),t)
	for i in 3:
		var d := _footprint(i)
		if not saw.is_empty():
			_plane(out,saw.from,saw.to+_offset(i),t)
		for foot: Vector3 in posts:
			var a := foot+d+UP*0.23
			for j in 3:
				Art._crescent(out,a+UP*j*0.56,flat_aim(),sin(j*1.73+t*2.71),0.31,t,4)
		if not trap.is_empty():
			_ring_copy(out,trap.at+d+UP*0.12,0.49,t)
		if fan.is_finite():
			var u := minf(1.0,age/float(cfg.ring_s))
			_ring_copy(out,fan+UP*(i-1.5)*0.29,spec.radius_m*u,t)
		if hunt.is_finite():
			_plane(out,hunt+d+UP*0.11,hunt+d+UP*float(cfg.rise_m),t)
		if i<armour.size() and is_instance_valid(armour[i]) and armour[i].visible:
			_ring_copy(out,armour[i].global_position,0.42,t)
