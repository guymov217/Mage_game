extends "res://scripts/duel/pairs/gravity_cast.gd"
## Each piece falls only on a connected, open stretch of the marked line.
## Empty stretches stay passable. No collider is created inside a victim.
const Garden := preload("res://scripts/duel/pairs/sight_garden.gd")
const Cover := preload("res://scripts/duel/pairs/fold_cover.gd")
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const Leaf := preload("res://scripts/duel/pairs/grove_art.gd")
const PIN := &"ord_fallen_log"
const GOLD := Color("ffb34e")
var stand: Cover
var pins := {}
var landings := []


const BlossomArt := preload("res://scripts/duel/pairs/gold_inlay.gd")
var _bloom_contacts := []


func _bloom_landed(h: HitEvent,f: Fighter,p: VoxelPart,res: Dictionary) -> void:
	BlossomArt.bloom_contact(h,f,p,res,self,_bloom_contacts)


func start() -> void:
	if DisplayServer.get_name()!="headless" and not has_meta(&"rolled_receipt") and is_instance_valid(court.hits):
		court.hits.landed.connect(_bloom_landed)
	stand = Cover.new(self)
	super()


func eligible(f: Fighter,single := 0) -> bool:
	return Garden.opponent(self,f) and super(f,single)


func _answer() -> void:
	if coat>0.0 and is_instance_valid(source.grabbed_by) and source.grabbed_by is Wizard and eligible(source.grabbed_by.f):
		_reply = coat_grab(source.grabbed_by.f,source.torso.global_position)
		coat = 0.0
		note("shed")
	super()


func wall() -> void:
	var a := spot_ahead()
	if a.is_finite() and sees(ev.tip,a+UP*0.42):
		_point(a,float(cfg.wall_m),0.85)


func _axis(at: Vector3) -> Vector3:
	var d := flat_aim()
	if spec.form=="nova":
		var radial := (at-feet_point()).slide(UP).normalized()
		return radial.cross(UP) if not radial.is_zero_approx() else d
	if spec.form=="wall":
		return d.cross(UP)
	if ev.stroke!=null and ev.stroke.points.size()>2:
		var trail := ev.stroke.points
		var last := trail[-1]
		for i in range(trail.size()-2,-1,-1):
			var v := last-trail[i]
			if v.length()>maxf(6.0,ev.stroke.screen_size.y*0.024):
				return (d.cross(UP)*v.x-d*v.y).normalized()
	return d


func _point(at: Vector3,r: float,k: float,wait := 0.0,single := 0) -> void:
	var n := marks.size()
	super(at,r,k,wait,single)
	if n==marks.size():
		return
	var q: Dictionary = marks.back()
	q["axis"] = _axis(at)
	q["half"] = float(cfg.fence_m) if spec.form=="wall" else float(cfg.log_m)
	if spec.form in ["burst","nova","beam","imbue"]:
		q.half = float(cfg.short_m)
	elif spec.form=="raise":
		q.half = float(cfg.tree_m)
	q["width"] = float(cfg.band_m)
	q["tree"] = spec.form=="raise"


func _clear_drop(a: Vector3) -> bool:
	return sees(a+UP*0.094,a+UP*float(cfg.drop_m))


func _band(q: Dictionary,f: Fighter) -> Vector3:
	var a: Vector3 = q.at
	var axis: Vector3 = q.axis
	var d := (f.torso.global_position-a).slide(UP)
	var u := d.dot(axis)
	var point := a+axis*clampf(u,-float(q.half),float(q.half))
	var face := flat_gap(f,point)
	if face>float(q.width)+minf(0.26,f.torso.half_ext.x) or not _clear_drop(point):
		return Vector3.INF
	return point if sees(a+UP*0.25,point+UP*0.25) else Vector3.INF


# Resolve the descending boughs over the marked strip once, at landing.
# Circling or crouching during the warning changes the exposed surface.
# Skip whole limbs below the best contact. Never project a near miss
# back onto the torso or choose the pinning leg as the impact part.
func _canopy_contact(q: Dictionary,f: Fighter) -> Dictionary:
	var base: Vector3 = q.at
	var axis: Vector3 = q.axis
	var side := axis.cross(UP)
	var half := float(q.half)
	var width := float(q.width)
	var height := float(cfg.drop_m)
	var layers: Array[Dictionary] = []
	for p: VoxelPart in f.parts:
		if not is_instance_valid(p) or p.missing or p.severed or p.fighter!=f or p.alive_count<=0 or not p.is_inside_tree():
			continue
		var delta: Vector3 = p.global_position-base
		var reach: float = p.half_ext.length()+p.vf*p.part_scale
		if delta.y+reach<=0.0 or delta.y-reach>height or absf(delta.dot(axis))>half+reach or absf(delta.dot(side))>width+reach:
			continue
		layers.append({"p":p,"top":delta.y+reach})
	layers.sort_custom(func(l: Dictionary,r: Dictionary) -> bool: return float(l.top)>float(r.top))
	var top: float = 0.0
	var result := {}
	for layer: Dictionary in layers:
		if float(layer.top)<top:
			break
		var p: VoxelPart = layer.p
		var pose: Transform3D = p.global_transform
		var cells: PackedVector3Array = p.local_positions()
		var local_up: Vector3 = (pose.basis.inverse()*UP).abs()
		# A vertical line through the cell centre enters the upper
		# face here, even when the voxel's own up axis is tilted.
		var step: float = 0.499*p.vf*p.part_scale/maxf(local_up.x,maxf(local_up.y,local_up.z))
		var best: float = top
		var point := Vector3.INF
		for i in cells.size():
			if not p.alive[i]:
				continue
			var v: Vector3 = pose*cells[i]-base
			var level: float = v.y+step
			if level<=best or level>height or absf(v.dot(axis))>half or absf(v.dot(side))>width:
				continue
			best = level
			point = base+v+UP*step
		if not point.is_finite():
			continue
		var foot := Vector3(point.x,base.y,point.z)
		if not _clear_drop(foot) or not sees(base+UP*0.25,foot+UP*0.25):
			continue
		top = best
		result = {"part":p,"point":point}
	return result


func _open(q: Dictionary) -> void:
	if q.lifted:
		note("suspended",q.at)
		return
	var a: Vector3 = q.at
	var floor_ := ground(a)
	if not floor_.is_finite() or absf(floor_.y-a.y)>0.16 or not _clear_drop(a):
		note("roof",a)
		return
	var caught := []
	for f: Fighter in others():
		if not eligible(f,q.single) or struck.has(f.get_instance_id()):
			continue
		var below := _band(q,f)
		if not below.is_finite():
			continue
		var surface := _canopy_contact(q,f)
		if surface.is_empty():
			continue
		var p: VoxelPart = surface.part
		var at: Vector3 = surface.point
		if not sees(below+UP*0.15,at):
			continue
		if _impact(f,p,at,Vector3.DOWN,q.k,false) and a.distance_to(below)<=float(cfg.pin_middle_m):
			caught.append(f)
	note("landed",a)
	cue("impact_floor",a)
	splash(a+UP*0.17,UP,13,2.74,0.067,Leaf.BARK,0.47)
	if not q.frozen:
		landings.append({"mark":q,"caught":caught})


func _piece(q: Dictionary,index: int) -> void:
	if stand._taken() or stand.serial>=int(cfg.piece_cap):
		return
	var axis: Vector3 = q.axis
	var mid: Vector3 = q.at
	var pos := mid+axis*float(index)*float(cfg.pitch_m)
	var at := ground(pos+UP*0.03,0.25)
	if not at.is_finite() or absf(at.y-mid.y)>0.12 or not _clear_drop(at):
		return
	if index!=0:
		var skip: Array[RID] = []
		for entry: Dictionary in stand.blocks:
			if is_instance_valid(entry.b) and is_same(entry.line,q):
				skip.append(entry.b.get_rid())
		var path := PhysicsRayQueryParameters3D.create(mid+UP*0.33,at+UP*0.33,MASK,skip)
		if not get_world_3d().direct_space_state.intersect_ray(path).is_empty():
			return
	var size := Vector3(float(cfg.thick_m),float(cfg.trunk_m) if q.tree else float(cfg.high_m),float(cfg.pitch_m)-0.012)
	var center := UP*(0.028+size.y*0.5)
	var yaw := atan2(axis.x,axis.z)
	var shape := BoxShape3D.new()
	shape.size = size
	var test := PhysicsShapeQueryParameters3D.new()
	test.shape = shape
	test.transform = Transform3D(Basis(UP,yaw),at+center)
	test.collision_mask = MASK|VoxelPart.LAYER_BODY|VoxelPart.LAYER_CORPSE
	if not get_world_3d().direct_space_state.intersect_shape(test,1).is_empty():
		return
	if stand.slot==null:
		stand.slot = SpellFx.new()
		stand.slot.name = "TimberCover"
		add_child(stand.slot)
		var list := court.get_node_or_null("DuelSpells") as DuelSpells
		if list!=null:
			list._track_wall(ev.slot,stand.slot)
	if stand._taken():
		return
	var b := Breakable.make(self,"","wood",at,yaw,shape,center,[],{},false,float(cfg.block_hp))
	b.has_chunk_model = false
	stand.serial += 1
	b.pid = 232000000+posmod(cast_id,1000000)*32+stand.serial
	b.local_box = AABB(center-size*0.5,size)
	stand.blocks.append({"b":b,"pid":b.pid,"at":at,"size":size,"cold":false,"until":age+float(cfg.block_s),"axis":axis,"tree":q.tree,"line":q})
	note("timber",b.pid)


func _root(q: Dictionary,f: Fighter) -> void:
	if not eligible(f) or f.in_air() or not mobile(f) or f.has_meta(PIN) or RuneTrap.has_status(f,"rooted") or is_instance_valid(f.holding):
		return
	var p := leg(f)
	if not is_instance_valid(p) or p.fighter!=f or p.severed or p.missing or p.stone or p.freeze:
		return
	var best := float(cfg.grip_m)
	var log_ := {}
	for item: Dictionary in stand.blocks:
		if not is_same(item.line,q):
			continue
		var foot: Vector3 = item.at
		var gap := p.global_position.distance_to(foot+UP*0.24)
		var ray := PhysicsRayQueryParameters3D.create(p.global_position,foot+UP*0.24,MASK,[item.b.get_rid()])
		if gap<best and get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			log_ = item
			best = gap
	if log_.is_empty():
		return
	var span := control(f,float(cfg.pin_s))
	if span<=0.0:
		return
	var id := f.get_instance_id()
	var until := RuneTrap.clock()+span
	if not RuneTrap._status.has(id):
		RuneTrap._status[id] = {}
	RuneTrap._status[id]["rooted"] = until
	f.set_meta(PIN,self)
	pins[id] = {"id":id,"f":f,"p":p,"log":log_,"until":until,"end":age+span}
	note("pinned",log_.pid)


func _unpin(q: Dictionary) -> void:
	pins.erase(q.id)
	if RuneTrap._status.has(q.id) and RuneTrap._status[q.id].get("rooted")==q.until:
		RuneTrap._status[q.id].erase("rooted")
	if is_instance_valid(q.f) and q.f.has_meta(PIN) and q.f.get_meta(PIN)==self:
		q.f.remove_meta(PIN)
	note("freed",q.id)


func after(_dt: float) -> void:
	for result: Dictionary in landings:
		var q: Dictionary = result.mark
		var span := 0 if q.tree else floori(float(q.half)/float(cfg.pitch_m))
		_piece(q,0)
		for j in range(1,span+1):
			_piece(q,j)
			_piece(q,-j)
		for f: Fighter in result.caught:
			_root(q,f)
	landings.clear()
	stand.step()
	for q: Dictionary in pins.values():
		if age>=q.end or not eligible(q.f) or not mobile(q.f) or not is_instance_valid(q.p) or q.p.fighter!=q.f or q.p.severed or q.p.missing or q.p.stone or q.p.freeze or q.log not in stand.blocks or not is_instance_valid(q.log.b) or q.log.b.broken:
			_unpin(q)
			continue
		if not q.f.has_meta(PIN) or q.f.get_meta(PIN)!=self or not RuneTrap.has_status(q.f,"rooted") or RuneTrap._status.get(q.id,{}).get("rooted")!=q.until:
			_unpin(q)
			continue
		# Only the same exposed leg beside the original log remains pinned.
		var site: Vector3 = q.log.at+UP*0.24
		var ray := PhysicsRayQueryParameters3D.create(q.p.global_position,site,MASK,[q.log.b.get_rid()])
		if q.p.global_position.distance_to(site)>float(cfg.grip_m) or not get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			_unpin(q)


func glacier_cover() -> bool:
	return stand!=null and stand.active()


func _cut(a: Vector3,b: Vector3,r: float,why: String) -> void:
	if retired:
		return
	for q: Dictionary in stand.blocks.duplicate():
		if not is_instance_valid(q.b):
			continue
		var at: Vector3 = q.at+UP*float(q.size.y)*0.51
		var near_ := a if a==b else Geometry3D.get_closest_point_to_segment(at,a,b)
		if at.distance_to(near_)>r+float(cfg.thick_m)*0.77:
			continue
		var query := PhysicsRayQueryParameters3D.create(near_,at,MASK,[q.b.get_rid()])
		if not get_world_3d().direct_space_state.intersect_ray(query).is_empty():
			continue
		stand.dismiss(q)
		for hold: Dictionary in pins.values():
			if is_same(hold.log,q):
				_unpin(hold)
		note(why,at)
		splash(at,UP,7,1.46,0.066,Leaf.BARK,0.27)


func flame(at: Vector3,r: float) -> void:
	_cut(at,at,r,"burnt")


func blade(a: Vector3,b: Vector3,r: float) -> void:
	_cut(a,b,r,"chopped")


func felt(school: String,at: Vector3,r: float,energy: float,origin: Vector3) -> void:
	if retired or energy<=0.0:
		return
	if school=="levitation":
		for q: Dictionary in marks:
			var d: Vector3 = at-q.at
			var nearest: Vector3 = q.at+q.axis*clampf(d.dot(q.axis),-float(q.half),float(q.half))
			var point := nearest+UP*clampf(d.y,0.084,float(cfg.drop_m))
			if point.distance_to(at)<r+float(q.width) and sees(at,point):
				q.lifted = true
				note("held_up",q.at)
		for q: Dictionary in pins.values():
			if is_instance_valid(q.p) and at.distance_to(q.p.global_position)<r+0.28 and sees(at,q.p.global_position):
				_unpin(q)
		return
	super(school,at,r,energy,origin)


func busy() -> bool:
	return super() or not pins.is_empty() or not landings.is_empty() or glacier_cover()


func retire() -> void:
	for q: Dictionary in pins.values():
		_unpin(q)
	if stand!=null:
		stand.close()
	landings.clear()
	super()


func paint(out: Array) -> void:
	BlossomArt.bloom(self,out,_bloom_contacts,1,Color("b36b3c"),Color("ffdc89"))
	# Logs keep their own warning and physical drop. Trace the live wand
	# only up to the first obstacle, including when the log itself blocks it.
	if not retired and held>=0.0 and not jet.is_empty():
		var root_tip: Vector3 = jet.from
		var root_stop: Vector3 = jet.to
		var span_m := root_tip.distance_to(root_stop)
		if span_m>0.001:
			var rib := root_tip.direction_to(root_stop).cross(UP).normalized()
			var grain_n := clampi(ceili(span_m/0.076),1,192)
			var still: bool = is_instance_valid(court.hud) and court.hud.reduce_motion
			var time_s := 0.0 if still else age
			for grain in grain_n:
				var along := (grain+0.5)/grain_n
				var core := root_tip.lerp(root_stop,along)
				var amber := fposmod(along*4.0-time_s*1.2,1.0)<0.28
				out.append(VoxelShape.cube(core,0.096 if amber else 0.084,Color("fff4cb") if amber else GOLD,1.24 if amber else 0.96))
				if grain%8==4 and grain+4<grain_n:
					var offshoot := rib*(0.11 if grain%16==4 else -0.11)
					out.append(VoxelShape.cube(core+offshoot,0.108,Leaf.LEAVES[grain%3],0.86))
	for q: Dictionary in marks:
		var a: Vector3 = q.at
		var u := clampf((age-float(q.born))/maxf(0.01,float(q.due)-float(q.born)),0.0,1.0)
		var axis: Vector3 = q.axis
		var side := axis.cross(UP)
		var fall := 1.0 if q.lifted else 1.0-u*u
		var shade := Ink.SKY if q.lifted else GOLD
		for j in 33:
			var x := (j/16.0-1.0)*float(q.half)
			var center := a+axis*x
			out.append(VoxelShape.cube(center+UP*0.047,0.12,Leaf.BARK[0],0.44))
			for s: float in [-1.0,1.0]:
				out.append(VoxelShape.cube(center+side*s*float(q.width)+UP*0.048,0.098,shade,1.12))
			var high := center+UP*(0.24+fall*float(cfg.drop_m))
			out.append(VoxelShape.cube(high,0.34,Leaf.BARK[j%4],0.44))
			if j%4==0:
				# The tips sweep the same strip as the two warning rails.
				for flank: float in [-1.0,1.0]:
					var tip: Vector3 = high+side*flank*(float(q.width)-0.078)
					var fork: Vector3 = high.lerp(tip,0.62)+axis*(0.09 if j%8==0 else -0.09)
					Ink.line(out,high,fork,0.134,Leaf.BARK[2])
					Ink.line(out,fork,tip,0.112,Leaf.BARK[1])
					out.append(VoxelShape.cube(tip,0.156,Leaf.LEAVES[j%3],0.63))
	if not trap.is_empty():
		Ink.line(out,trap.at-flat_aim()*0.72+UP*0.04,trap.at+flat_aim()*0.72+UP*0.04,0.078,GOLD,0.78)
	if coat>0.0 and is_instance_valid(source.torso):
		Ink.line(out,source.torso.global_position-UP*0.47,source.torso.global_position+UP*0.44,0.147,Leaf.BARK[1])
	for q: Dictionary in stand.blocks:
		var a: Vector3 = q.at+UP*float(q.size.y)*0.54
		var axis: Vector3 = UP if q.tree else q.axis
		var wide := float(q.size.y if q.tree else q.size.z)*0.51
		var across := Vector3.RIGHT if q.tree else axis.cross(UP)
		for i in 8:
			var d := across.rotated(axis,i*TAU/8.0)
			var p := a+d*float(cfg.thick_m)*0.4
			Ink.line(out,p-axis*wide,p+axis*wide,0.142,Leaf.BARK[i%4])
		out.append(VoxelShape.cube(a+across*0.29+UP*0.19,0.137,Leaf.LEAVES[2],0.58))
	for q: Dictionary in pins.values():
		if is_instance_valid(q.p):
			Ink.line(out,q.log.at+UP*0.21,q.p.global_position,0.074,GOLD,0.66)
