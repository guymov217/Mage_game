extends "res://scripts/duel/pairs/gravity_cast.gd"
## One warning, one physical piece and one summon. Inspect without
## reserving. Recheck the exact item, floor, roof and seat on landing.
const Tool := preload("res://scripts/duel/pairs/falling_bench.gd")
const Supply := preload("res://scripts/duel/pairs/clutter_stock.gd")
const Slots := preload("res://scripts/duel/pairs/bone_crawler.gd")
const Garden := preload("res://scripts/duel/pairs/sight_garden.gd")
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const HONEY := Color("ffcb63")
const OAK := Color("995835")
const VIOLET := Color("c18efd")
var pile := false
var walker: Tool
var committed := false
var still := false
var stamp := 0


func start() -> void:
	still = is_instance_valid(court.hud) and court.hud.reduce_motion
	super()


func release_look() -> Dictionary:
	return {"chunks":[HONEY,OAK,VIOLET],"sparks":[HONEY,VIOLET],"light":HONEY,"n":11}


func eligible(f: Fighter,single := 0) -> bool:
	return Garden.opponent(self,f) and super(f,single)


func _answer() -> void:
	if coat>0.0 and is_instance_valid(source.grabbed_by) and source.grabbed_by is Wizard and eligible(source.grabbed_by.f):
		_reply = coat_grab(source.grabbed_by.f,source.torso.global_position)
		coat = 0.0
		note("shed")
	super()


# The stock list is distance-sorted. A held shard must not conceal
# a usable chair or become loot during a temporary physics freeze.
func _free_piece(item: Dictionary) -> bool:
	const StockCheck := preload("res://scripts/duel/pairs/prop_stock.gd")
	var b: Node = item.body
	if not is_instance_valid(b) or StockCheck._busy_piece(b):
		return false
	if b is Breakable.Piece:
		var piece := b as Breakable.Piece
		return not piece.freeze or (piece.freeze_mode==RigidBody3D.FREEZE_MODE_STATIC and (piece.still>1.0 or piece.age>7.0))
	return true


func _choice(at: Vector3,r: float) -> Dictionary:
	var a := at+UP*0.49
	var found := Supply.row(self,a,a,Tuning.f("combo.prop_drop.reach_m"))
	var overhead := {}
	var floor_item := {}
	for item: Dictionary in found:
		if not _free_piece(item):
			continue
		var h: float = item.at.y-at.y
		if h>1.82 and (item.at-at).slide(UP).length()<=r+0.55 and item.body is Breakable:
			if overhead.is_empty() or float(item.kg)>float(overhead.kg):
				overhead = item
		elif h>=-0.31 and h<=1.82 and floor_item.is_empty():
			floor_item = item
	return floor_item if overhead.is_empty() else overhead


func _point(at: Vector3,r: float,k: float,_wait := 0.0,single := 0) -> void:
	if retired or committed or not marks.is_empty() or not at.is_finite():
		return
	if not Slots.enough(self):
		note("full")
		return
	var item := _choice(at,r)
	if item.is_empty():
		note("no_prop")
		return
	var delay := Tuning.f("combo.gravity_drop_delay_s") if sky else float(cfg.launch_s)
	var q := {"at":at,"r":r,"radius":r,"k":k,"single":single,"born":age,"due":age+delay,
		"frozen":false,"lifted":false,"t":0.0,"stock":[],"seen":{},"item":item,
		"id":item.body.get_instance_id(),"axis":flat_aim()}
	if not _supports(q):
		note("roof",at)
		return
	marks.append(q)
	note("marker",at)
	note("offered",q.id)
	cue("charge_hum_rise",at)


func _supports(q: Dictionary) -> bool:
	var b: Node3D = q.item.body
	if not is_instance_valid(b):
		return false
	var ids: Array[RID] = [q.item.body.get_rid()]
	var p: Vector3 = q.at
	var world := get_world_3d().direct_space_state
	var at := world.intersect_ray(PhysicsRayQueryParameters3D.create(p+UP*0.19,p-UP*0.17,MASK,ids))
	if at.is_empty() or at.normal.y<0.67:
		return false
	return not sky or world.intersect_ray(PhysicsRayQueryParameters3D.create(p+UP*0.09,p+UP*float(cfg.drop_m),MASK,ids)).is_empty()


func _fresh(q: Dictionary) -> bool:
	var item: Dictionary = q.item
	if not Slots.enough(self):
		note("full")
		return false
	if not is_instance_valid(item.body) or not Supply._live(self,item.body) or item.body.get_instance_id()!=q.id:
		note("lost")
		return false
	var now := _choice(q.at,q.r)
	if now.is_empty() or now.body!=item.body or now.at.distance_to(item.at)>0.22:
		note("lost")
		return false
	if not _supports(q):
		note("roof",q.at)
		return false
	return true


func _new_tool() -> Tool:
	return Tool.new()


# A large sender can fill every ordinary slot. Try one ring inside the
# same warning, without moving the marker or changing who may be struck.
func _reply_foot(q: Dictionary,ids: Array[RID]) -> Vector3:
	if not is_instance_id_valid(int(q.single)):
		return Vector3.INF
	var sender := instance_from_id(int(q.single)) as Fighter
	var at: Vector3 = q.at
	if not is_instance_valid(sender) or not sender.alive or not eligible(sender,int(q.single)) or flat_gap(sender,at)>float(q.r):
		return Vector3.INF
	var offset := minf(1.22,float(q.r)-0.31)
	if offset<=0.71:
		return Vector3.INF
	var world := get_world_3d().direct_space_state
	var box := BoxShape3D.new()
	box.size = Vector3(0.46,0.56,0.38)
	var path := PhysicsShapeQueryParameters3D.new()
	path.shape = box
	path.exclude = ids
	var centre := at+UP*0.47
	path.transform = Transform3D(Basis.IDENTITY,centre)
	path.collision_mask = MASK
	if not world.intersect_shape(path,1).is_empty():
		return Vector3.INF
	for i in 8:
		var delta := (-flat_aim()).rotated(UP,TAU*i/8.0)*offset
		var base := at+delta
		var floor_hit := world.intersect_ray(PhysicsRayQueryParameters3D.create(base+UP*0.19,base-UP*0.17,MASK,ids))
		if floor_hit.is_empty() or floor_hit.normal.y<0.67 or absf(floor_hit.position.y-at.y)>0.12:
			continue
		if sky and not world.intersect_ray(PhysicsRayQueryParameters3D.create(base+UP*0.09,base+UP*float(cfg.drop_m),MASK,ids)).is_empty():
			continue
		# Sweep the full box through scenery, with body clearance at rest.
		path.transform = Transform3D(Basis.IDENTITY,centre)
		path.collision_mask = MASK
		path.motion = delta
		var travel := world.cast_motion(path)
		if travel.is_empty() or travel[0]<1.0:
			continue
		path.motion = Vector3.ZERO
		path.collision_mask = MASK|VoxelPart.LAYER_BODY
		path.transform = Transform3D(Basis.IDENTITY,centre+delta)
		if world.intersect_shape(path,1).is_empty():
			return centre+delta
	return Vector3.INF


func _open(q: Dictionary) -> void:
	if committed or q.lifted or q.frozen or not _fresh(q):
		return
	var tool := _new_tool()
	var ids: Array[RID] = [q.item.body.get_rid()]
	var spot := tool.fit(self,q.at+UP*0.47,ids)
	if not spot.is_finite() and spec.form=="imbue" and int(q.single)!=0:
		spot = _reply_foot(q,ids)
	if not spot.is_finite() or not Slots.enough(self) or not Supply.take(self,q.item):
		tool.free()
		note("lost")
		return
	committed = true
	stamp = int(q.id)
	q.k *= float(q.item.k)
	if not _land(q):
		tool.free()
		return
	q.item.at = q.at+UP*0.24 if sky else q.item.at
	tool.assemble(self,q.item,spot,q.axis,int(q.single))
	walker = tool
	tool.finish_at = age+float(cfg.guard_s)
	note("awake",stamp)


func _land(q: Dictionary) -> bool:
	super._open(q)
	return fields.has(q)


func blow(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,j: float,school: String,kind := "blunt",heat := 0.0) -> HitEvent:
	var h := super(f,p,at,d,j,school,kind,heat)
	if h!=null and stamp!=0:
		h.set_meta(&"origin_piece",stamp)
	return h


func _walk_k(body: Tool) -> float:
	return body.weight*float(cfg.fight_k)


func smash(body: Tool,f: Fighter,p: VoxelPart) -> bool:
	if retired or body!=walker or body.dead or not body._enemy(f) or not is_instance_valid(p) or p.fighter!=f or p.severed or p.missing or p.stone or not is_instance_valid(HitQueue.current):
		return false
	if SpellHits.turned_by_ice(p,"blunt","animation"):
		return false
	var id := f.get_instance_id()
	var j := minf(left_for(f),maxf(Tuning.f("combo.min_body_impact"),budget*_walk_k(body)))
	if j<=0.06:
		return false
	var h := HitEvent.new()
	h.caster_id = body.pilot.slot
	h.school = "animation"
	h.spell_name = spec.name
	h.kind = "blunt"
	h.point = p.global_position if f is Creature else _comes_in(p,p.global_position,body.axis)
	h.normal = -body.axis
	h.mass_kg = maxf(0.09,body.kg)
	h.velocity = body.axis*j/h.mass_kg
	h.can_sever = false
	h.set_meta(&"pair",get_meta(&"rolled_receipt",spec.subject+"+"+spec.payload))
	h.set_meta(&"school_trial",true)
	h.set_meta(&"bone_safe",true)
	h.set_meta(&"origin_piece",body.origin_id)
	eats(h,float(cfg.pit_m)*sqrt(clampf(_walk_k(body),0.28,1.0)))
	_given[id] = float(_given.get(id,0.0))+j
	if not home.room.strike(self,f,h,j):
		HitQueue.current.push(h,f,p,j,h.point,cast_id,body.axis)
	struck[id] = true
	var speed := minf(Tuning.f("combo.max_push"),float(cfg.push_mps)*sqrt(_walk_k(body)))
	pay_off(f,body.axis,speed/maxf(0.1,Tuning.f("knockback.gain_hit")),Chart.coating(false,false),"animation")
	note("pressure",id)
	note("ram",body.origin_id)
	if spec.form=="imbue":
		note("returned",id)
	cue("rock_knock",p.global_position)
	return true


func try_pin(_body: Tool,_f: Fighter) -> bool:
	return false


func wall() -> void:
	# A broad bench has a single owner and a single impact budget.
	var mid := spot_ahead()
	if mid.is_finite() and sees(ev.tip,mid+UP*0.51):
		_point(mid,float(cfg.wall_m),0.81)


func after(dt: float) -> void:
	if is_instance_valid(walker) and not walker.dead:
		walker.step(dt)


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	super(school,at,r,energy,from)
	if retired or school!="necromancy" or energy<=0.0:
		return
	if is_instance_valid(walker) and walker.pilot==source and not walker.dead and walker.global_position.distance_to(at)<r+0.41 and walker._clear(at):
		walker.unbind_at = minf(walker.unbind_at,age+2.0*get_physics_process_delta_time())
	for q: Dictionary in marks.duplicate():
		if q.item.at.distance_to(at)<r+0.27 and is_instance_valid(q.item.body):
			marks.erase(q)
			note("unbound")


func busy() -> bool:
	return super() or (is_instance_valid(walker) and not walker.dead)


func retire() -> void:
	if is_instance_valid(walker) and not walker.dead:
		walker.retire()
	super()


func details(out: Array) -> void:
	if held>=0.0 and not jet.is_empty():
		var ray_start: Vector3 = jet.from
		var ray_end: Vector3 = jet.to
		var ray_segments := clampi(ceili(ray_start.distance_to(ray_end)/0.081),1,288)
		var ray_scroll := 0.0 if still else age*4.8
		for ray_i: int in ray_segments:
			var ray_u := (ray_i+0.5)/ray_segments
			var ray_lit := fposmod(ray_u*5.0-ray_scroll,1.0)<0.18
			out.append(VoxelShape.cube(ray_start.lerp(ray_end,ray_u),0.101+(0.017 if ray_lit else 0.0),Color("fff7de") if ray_lit else Color("ffd287"),1.37 if ray_lit else 0.96))
	if spec.form=="wall" and sky:
		for load_mark: Dictionary in marks:
			if load_mark.lifted:
				continue
			var joist: Vector3 = load_mark.axis.cross(UP)
			var beam_top: Vector3 = load_mark.at+UP*(float(cfg.drop_m)-0.17)
			Ink.line(out,beam_top-joist*0.94,beam_top+joist*0.94,0.114,OAK,0.42)
			for hook: int in [-1,1]:
				var tackle := beam_top+joist*hook*0.74
				Ink.line(out,tackle,tackle-UP*0.64,0.078,HONEY,1.0)
				Ink.line(out,tackle-UP*0.64,tackle-UP*0.52-joist*hook*0.18,0.095,VIOLET,0.84)
	if is_instance_valid(walker) and not walker.dead:
		walker.paint(out,0.0 if still else age)
	for q: Dictionary in marks:
		var at: Vector3 = q.item.at
		var high: Vector3 = q.at+UP*float(cfg.drop_m)
		var u := clampf((age-float(q.born))/maxf(0.01,float(q.due)-float(q.born)),0.0,1.0)
		var mid := at.lerp(high,clampf(u*1.9,0.0,1.0)) if sky else at
		var to := mid.lerp(q.at+UP*0.53,0.27 if q.lifted else pow(maxf(0.0,u*2.0-1.0),2.0)) if sky else at.lerp(q.at+UP*0.51,u)
		var x: Vector3 = q.axis.cross(UP)
		for i in range(-3,4):
			var p := to+x*i*0.126
			out.append(VoxelShape.cube(p,0.136,HONEY if i%2 else OAK,0.5))
			if abs(i)==3:
				Ink.line(out,p,p+UP*0.29,0.102,OAK)
			if sky:
				Ink.line(out,p+UP*0.12,p+UP*0.28,0.036,VIOLET,0.73)
