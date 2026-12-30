extends "res://scripts/duel/pairs/fourfold.gd"
## The three enticing steps are light alone. The Raise's true tread
## uses a solid collider. Only the real pulse buys a single float.
const Lift := preload("res://scripts/duel/pairs/sky_lift.gd")
const GOLD := Color("ffbe79")
const LILAC := Color("e0c8ff")
var riders := []
var dropped := {}
var platform: StaticBody3D
var spot := Vector3.INF
var tried := false


func deliver(f: Fighter,_p: VoxelPart) -> void:
	if not _allowed(f) or Knockback.guarded(f) or dropped.has(f.get_instance_id()) or home.room.yields(f)<=0.0:
		return
	var span := Tuning.f("levitation.hang_s")*Tuning.f("combo.payload_share")*float(home.room.dazes(f))
	if self.get_meta(&"rolled_receipt","")=="chaos+levitation":
		span *= preload("res://scripts/duel/pairs/wing_weight.gd").factor(self,f)
		if span<=0.0:
			return
	if span<=0.0 or not RuneTrap.claim_control(f,span):
		return
	var at := f.torso.global_position
	var steps := []
	for i: int in Tuning.i("combo.illusion_levitation.ledges"):
		var d := flat_aim().rotated(UP,i*TAU/3.0+0.72)
		var pos := at+d*float(cfg.ledge_m)+UP*(i*0.32-0.64)
		if sees(at,pos):
			steps.append({"at":pos,"side":d.cross(UP)})
	riders.append({"f":f,"start":at,"end":age+span,"ledges":steps})
	dropped[f.get_instance_id()] = false
	note("floated",f.get_instance_id())
	note("ledges",steps.size())
	var foot := ground(at)
	if foot.is_finite():
		splash(foot,UP,13,2.06,0.064,[GOLD,Color("8e705b")],0.11)


func _drift(q: Dictionary,dt: float) -> void:
	var f: Fighter = q.f
	if not _allowed(f) or age>=q.end or (not f is Creature and f.state!="stand") or Knockback.guarded(f):
		riders.erase(q)
		return
	var at := f.torso.global_position
	var distance := at.y-float(q.start.y)
	var head := f.head if is_instance_valid(f.head) and not f.head.severed else f.torso
	if distance>=Tuning.f("levitation.max_drift_m") or not sees(head.global_position,head.global_position+UP*(head.half_ext.y+0.16)):
		riders.erase(q)
		note("solid",at)
		return
	# Cancel vertical weight with bounded impulses. No horizontal
	# controller, sticky point, teleport or changed gravity property.
	var goal := float(cfg.alt_m)*float(home.room.yields(f))
	var speed := clampf((goal-distance)*3.65,-0.68,float(cfg.rise_mps))
	Lift._drive(f,speed,dt,true)


func _step() -> void:
	if tried or spec.form!="raise" or sites.is_empty() or age<float(sites[0].ready):
		return
	tried = true
	var at: Vector3 = sites[0].at+UP*float(cfg.shelf_m)
	var slab := BoxShape3D.new()
	slab.size = Vector3(1.21,0.14,0.64)
	var shape := PhysicsShapeQueryParameters3D.new()
	shape.shape = slab
	shape.transform = Transform3D(Basis.looking_at(flat_aim(),UP),at)
	shape.collision_mask = MASK | VoxelPart.LAYER_BODY
	if not get_world_3d().direct_space_state.intersect_shape(shape,1).is_empty():
		note("occupied",at)
		return
	platform = StaticBody3D.new()
	platform.collision_layer = VoxelPart.LAYER_WORLD
	platform.collision_mask = 0
	var hit := CollisionShape3D.new()
	hit.shape = slab
	platform.add_child(hit)
	court.add_child(platform)
	platform.global_transform = shape.transform
	spot = at
	note("solid_step",at)


func _remove_step() -> void:
	if is_instance_valid(platform):
		platform.collision_layer = 0
		platform.queue_free()
	platform = null
	spot = Vector3.INF


func advance(dt: float) -> void:
	super(dt)
	_step()
	if sites.is_empty() and is_instance_valid(platform):
		_remove_step()
	for q: Dictionary in riders.duplicate():
		if not is_instance_valid(q.f):
			riders.erase(q)
			continue
		_drift(q,dt)


func felt(school: String,at: Vector3,r: float,energy: float,from_: Vector3) -> void:
	# PerfectQuartet forwards light to lit_segment. The same ledge
	# must respect cover for point light and a travelling beam.
	super(school,at,r,energy,from_)
	for q: Dictionary in riders.duplicate():
		if not is_instance_valid(q.f):
			continue
		if school=="gravity" and brushes(q.f,at,r+0.22)!=null:
			riders.erase(q)
			dropped[q.f.get_instance_id()] = true
			note("dropped",at)
	if school=="gravity" and spot.is_finite() and spot.distance_to(at)<r+0.69:
		_remove_step()


func lit_segment(a: Vector3,b: Vector3,width: float,skin: Fighter) -> void:
	super(a,b,width,skin)
	for q: Dictionary in riders:
		if skin==q.f:
			_expose()
		for ledge: Dictionary in q.ledges:
			if _crosses(a,b,ledge.at,width+0.42):
				_expose()


func active() -> bool:
	return super() or not riders.is_empty() or is_instance_valid(platform)


func clear_objects() -> void:
	_remove_step()
	riders.clear()
	super()


func _plank(out: Array,at: Vector3,side: Vector3,t: float) -> void:
	var forward := side.cross(UP)
	for i in 5:
		var centre := at+forward*(i-2)*0.125
		Etch.line(out,centre-side*0.56,centre+side*0.56,0.134,LILAC if i%2 else PrismWindow,0.31)
	for sign_: float in [-1.0,1.0]:
		var p := at+side*sign_*0.58
		Etch.line(out,p-forward*0.31,p+forward*0.31,0.092,Snowglass,1.05)
		for i in 4:
			var u := fposmod(t*1.21+i*0.25,1.0)
			out.append(VoxelShape.cube(p+UP*u*0.37+forward*sin(u*TAU)*0.16,0.062*(1.0-u),Violetglass,1.12))


func picture(out: Array,t: float) -> void:
	super(out,t)
	if spot.is_finite():
		var side := flat_aim().cross(UP)
		_plank(out,spot,side,t)
		if not opened:
			for delta: Vector3 in offsets:
				_plank(out,spot+delta,side,t)
	if opened:
		return
	for q: Dictionary in riders:
		for ledge: Dictionary in q.ledges:
			_plank(out,ledge.at,ledge.side,t)
	for q: Dictionary in echoes:
		if is_instance_valid(q.image) and q.image.visible:
			_plank(out,q.image.global_position-UP*0.98,flat_aim().cross(UP),t)
