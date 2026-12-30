extends "res://scripts/duel/pairs/amber_window.gd"
## A magnet borrows real free iron only. It never copies a body or
## changes ownership of a flying spell. A physical approach and a clear
## path still have to deliver each bump after the clock releases.
const Stock := preload("res://scripts/duel/pairs/prop_stock.gd")
const STEEL := Color("95c4ed")
const CLAIM := &"hour_debris"
var magnets := {}
var cargo := {}
var used := {}
var next_scan := 0.0
var muted := {}


func start() -> void:
	accent = STEEL
	paint_edge = Color("485688")
	super()


func _offer(f: Fighter,q: Dictionary) -> void:
	if q.get("dead",false) or not _allowed(f) or not occupied(f,q):
		return
	var id := f.get_instance_id()
	if magnets.has(id) or muted.has(id):
		return
	magnets[id] = {"id":id,"f":f,"q":q,"at":f.torso.global_position,"count":0}
	note("magnet",id)


func prepare(f: Fighter,_p: VoxelPart,_h: HitEvent,_axis: Vector3,_k: float,q: Dictionary) -> void:
	_offer(f,q)


func _clear(b: RigidBody3D,a: Vector3) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(a,b.global_position,MASK,[b.get_rid()])
	ray.hit_from_inside = true
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func _take(row: Dictionary,b: RigidBody3D) -> void:
	if int(row.count)>=int(cfg.cap) or not b.is_inside_tree() or b.is_queued_for_deletion() or not court.is_ancestor_of(b) or b.freeze or b.collision_layer==0 or b.mass>float(cfg.light_kg):
		return
	var id := b.get_instance_id()
	if used.has(id) or Stock._busy_piece(b) or not _clear(b,row.at):
		return
	if closest(row.q,b.global_position).distance_to(b.global_position)>float(row.q.r)+0.23 or row.at.distance_to(b.global_position)<0.29:
		return
	used[id] = true
	row.count = int(row.count)+1
	b.set_meta(CLAIM,self)
	var ammo := b.is_in_group(&"ammo")
	if ammo:
		b.remove_from_group(&"ammo")
	cargo[id] = {"id":id,"b":b,"ammo":ammo,"target":row,"snap":false,"was":b.global_position,"end":0.0}
	note("gathered",id)


func _gather(row: Dictionary) -> void:
	for b: Variant in Breakable.pieces:
		if is_instance_valid(b) and b is Breakable.Piece and b.get_meta(&"kind","") in ["iron","steel","metal","bronze"]:
			_take(row,b)
	for p: Node in get_tree().get_nodes_in_group(&"unlaced_plates"):
		if is_instance_valid(p) and p is RigidBody3D and not p.reclaimed and ClashSound.is_metal(p.gear.mat):
			_take(row,p)
	for shot: SolidPieces.Piece in court.solid.live():
		if not shot.in_flight() or shot.has_meta(&"catcher_hold") or shot.has_meta(&"catcher_return") or (shot.school!="metal" and not shot.mat.begins_with("metal")):
			continue
		if closest(row.q,shot.pos).distance_to(shot.pos)>float(row.q.r) or not sees(shot.pos,row.at):
			continue
		var d: Vector3 = row.at-shot.pos
		if d.length_squared()>0.09:
			shot.vel = (shot.vel+d.normalized()*float(cfg.drift_mps)*factor()).limit_length(shot.vel.length())
			note("turned",shot.id)


func _release(q: Dictionary) -> void:
	cargo.erase(q.id)
	if is_instance_valid(q.b) and q.b.has_meta(CLAIM) and q.b.get_meta(CLAIM)==self:
		q.b.remove_meta(CLAIM)
		if q.ammo and not q.b.is_queued_for_deletion() and q.b.is_inside_tree() and q.b.collision_layer!=0 and not q.b.is_in_group(&"ammo"):
			q.b.add_to_group(&"ammo")


func _owned(q: Dictionary) -> bool:
	if not is_instance_valid(q.b) or not q.b.has_meta(CLAIM) or q.b.get_meta(CLAIM)!=self:
		return false
	var b: RigidBody3D = q.b
	if not b.is_inside_tree() or b.is_queued_for_deletion() or b.freeze or b.collision_layer==0 or not court.is_ancestor_of(b):
		return false
	return not b.is_in_group(&"unlaced_plates") or not b.get("reclaimed")


func _land(q: Dictionary) -> void:
	var f: Fighter = q.target.f
	var b: RigidBody3D = q.b
	var p := brushes(f,b.global_position,float(cfg.brush_m))
	if not _live(p) or not _clear(b,p.global_position):
		return
	var d := b.linear_velocity.normalized()
	if d.is_zero_approx():
		d = q.was.direction_to(p.global_position)
	_release(q)
	if d.is_zero_approx() or warded(f,d,b.global_position,"metal"):
		return
	var j := budget*float(cfg.snap_k)*Tuning.f("combo.payload_share")/maxi(1,int(q.target.count))
	var h := blow(f,p,b.global_position,d,j,"metal","blunt")
	if h==null:
		return
	h.set_meta(&"school_trial",true)
	h.set_meta(&"bone_safe",true)
	eats(h,float(cfg.gouge_m)*0.61)
	b.linear_velocity = -d*1.14+UP*0.84
	cue("brand_clang",b.global_position)
	note("clang",b.get_instance_id())


func _follow(q: Dictionary) -> void:
	var row: Dictionary = q.target
	if not _owned(q) or muted.has(row.id) or not is_instance_valid(row.f) or not _allowed(row.f):
		_release(q)
		return
	var b: RigidBody3D = q.b
	var a: Vector3 = row.f.torso.global_position
	if not _clear(b,a):
		_release(q)
		note("screen",q.id)
		return
	if q.snap:
		if age>=float(q.end):
			_release(q)
			return
		_land(q)
		return
	if row.q not in pockets or not occupied(row.f,row.q):
		_release(q)
		return
	var d := a-b.global_position
	if d.length()>0.43:
		var desired := d.normalized()*float(cfg.drift_mps)*factor()
		b.linear_velocity = desired+UP*0.14
	else:
		b.linear_velocity = UP*0.11
	b.angular_velocity = b.angular_velocity.limit_length(2.31)
	q.was = b.global_position


func finish(zone: Dictionary) -> void:
	for q: Dictionary in cargo.values():
		var row: Dictionary = q.target
		if not is_same(row.q,zone) or q.snap:
			continue
		if not _owned(q) or not is_instance_valid(row.f) or not _allowed(row.f) or muted.has(row.id):
			_release(q)
			continue
		var f: Fighter = row.f
		var b: RigidBody3D = q.b
		var a := f.torso.global_position
		if closest(zone,a).distance_to(a)>float(zone.r) or not _clear(b,a):
			_release(q)
			continue
		q.was = b.global_position
		q.snap = true
		q.end = age+float(cfg.flight_s)
		b.linear_velocity = b.global_position.direction_to(a)*float(cfg.snap_mps)
		note("snapped",q.id)


func advance(dt: float) -> void:
	super(dt)
	if age>=next_scan:
		next_scan = age+float(cfg.scan_s)
		if not pockets.is_empty():
			for f: Fighter in others():
				if not _allowed(f):
					continue
				for zone: Dictionary in pockets:
					_offer(f,zone)
		for row: Dictionary in magnets.values():
			if not is_instance_valid(row.f) or row.q not in pockets or not _allowed(row.f) or not occupied(row.f,row.q):
				magnets.erase(row.id)
				continue
			row.at = row.f.torso.global_position
			_gather(row)
	for q: Dictionary in cargo.values():
		_follow(q)


func spark(at: Vector3,r: float) -> void:
	for zone: Dictionary in pockets:
		var a := closest(zone,at)
		if a.distance_to(at)<=r+0.29 and sees(a,at):
			zone["dead"] = true
	for row: Dictionary in magnets.values():
		if row.q.get("dead",false) or at.distance_to(row.at)<=r+0.31 and sees(at,row.at):
			muted[row.id] = true
			magnets.erase(row.id)
			note("demagnetized",row.id)
	for q: Dictionary in cargo.values():
		if muted.has(q.target.id) or _owned(q) and q.b.global_position.distance_to(at)<=r and _clear(q.b,at):
			_release(q)


func felt(school: String,at: Vector3,r: float,power: float,from: Vector3) -> void:
	super(school,at,r,power,from)
	if school=="chaos":
		for q: Dictionary in cargo.values():
			if not q.snap and q.target.q not in pockets:
				_release(q)


func active() -> bool:
	return super() or not cargo.is_empty()


func clear_objects() -> void:
	for q: Dictionary in cargo.values():
		_release(q)
	magnets.clear()


func picture(out: Array,t: float) -> void:
	if spec.form=="wall" and not retired and not sites.is_empty():
		var across := flat_aim().cross(UP)
		# High horseshoe poles draw loose filings toward the gap.
		for i: int in sites.size():
			var base: Vector3 = sites[i].at+UP*1.52
			Ink.line(out,base-across*0.25,base+across*0.25,0.182,STEEL,0.65)
			for slope: float in [-1.0,1.0]:
				var foot := base+across*(slope*0.25)
				var tip := foot+UP*0.73
				Ink.line(out,foot,tip,0.178,STEEL,0.63)
				out.append(VoxelShape.cube(tip,0.204,Art.HONEY,1.12))
				var f := fposmod(t*0.88+i*0.37,1.0)
				out.append(VoxelShape.cube(tip+UP*(0.34-f*0.25)-across*slope*0.13,0.103,STEEL,0.94))
	for row: Dictionary in magnets.values():
		var a: Vector3 = row.at
		for j in 7:
			var d := flat_aim().rotated(UP,j*TAU/7.0+t*0.73)
			var u := d.cross(UP)*0.077
			var tip := a+d*(0.47+0.116*sin(t*5.3+j))+UP*cos(t*4.8+j)*0.21
			Ink.line(out,tip-u,tip+u,0.076,STEEL,0.91)
			Ink.line(out,tip-u,tip-u-d*0.17,0.064,Art.HONEY,1.11)
			Ink.line(out,tip+u,tip+u-d*0.17,0.064,Art.HONEY,1.11)
	for q: Dictionary in cargo.values():
		if not _owned(q):
			continue
		for i in 6:
			var a: Vector3 = q.b.global_position.lerp(q.target.at,fposmod(t*0.83+i/6.0,1.0))
			out.append(VoxelShape.cube(a,0.063,Art.HONEY if q.snap else STEEL,0.93))
