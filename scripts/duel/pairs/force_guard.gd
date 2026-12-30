extends "res://scripts/duel/pairs/force_order.gd"
## The force ball still shoves the struck opponent. All later
## contacts belong to a completely defensive piece of moving cover.
const Garden := preload("res://scripts/duel/pairs/sight_garden.gd")
const Stock := preload("res://scripts/duel/pairs/prop_stock.gd")
const Slots := preload("res://scripts/duel/pairs/bone_crawler.gd")
const Porter := preload("res://scripts/duel/pairs/force_porter.gd")
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const JADE := Color("7efed2")
var response := {}
var port: Porter
var entry := {}
var used_prop := false
var next_watch := -1.0


func start() -> void:
	entry = Stock.nearest(court,ev.tip,false)
	if entry.is_empty():
		note("no_prop")
	super()


func _allowed(f: Fighter) -> bool:
	return super(f) and Garden.opponent(self,f)


func adversary(f: Fighter) -> bool:
	return Garden.opponent(self,f)


func release_look() -> Dictionary:
	return {"chunks":[Art.WHITE,JADE],"light":JADE,"sparks":[Art.WHITE,JADE],"n":11}


func _contact(p: SolidPieces.Piece,hit: Dictionary,k: float) -> void:
	if p.caster==source and not p.has_meta(&"catcher_hold"):
		super(p,hit,k)


func _ward_for(at: Vector3) -> Fighter:
	var f := source
	if spec.form in ["nova","rune","imbue"]:
		return f
	var dist := float(cfg.awake_m)
	for body: Fighter in others():
		if body is Creature or not friend(body) or not body.alive or not is_instance_valid(body.torso):
			continue
		var gap := at.distance_to(body.torso.global_position)
		if gap<dist and sees(at,body.torso.global_position):
			dist = gap
			f = body
	return f


func _awaken(at: Vector3,d: Vector3,specific: Breakable=null) -> void:
	if used_prop or retired or not home.live() or not is_instance_valid(source) or not source.alive:
		return
	used_prop = true
	if not Slots.enough(self):
		note("full")
		return
	if is_instance_valid(specific) and Stock._accept(specific,false) and court.is_ancestor_of(specific):
		var box := Growth.box_of(specific)
		var litres := specific.litres_total if specific.litres_total>0.0 else box.get_volume()*127.0
		var kg := litres*float(Breakable.KINDS[specific.kind].density)
		var tune: Dictionary = Tuning.value("combo.animation")
		entry = {"body":specific,"at":box.get_center(),"kind":specific.kind,"kg":kg,"model":specific.model,"k":clampf(sqrt(kg/float(tune.weight_kg)),float(tune.min_k),1.0)}
	if entry.is_empty() or not is_instance_valid(entry.body) or entry.body.is_queued_for_deletion() or not court.is_ancestor_of(entry.body):
		note("lost")
		return
	var b: Node3D = entry.body
	if b is Breakable and (b.broken or not Stock._accept(b,false)):
		note("lost")
		return
	if b is Breakable.Piece and b.linear_velocity.length()>=1.0:
		note("lost")
		return
	var a := Growth.box_of(b).get_center() if b is Breakable else b.global_position
	var exclude: Array[RID] = [entry.body.get_rid()]
	var start_at := source.torso.global_position
	var ray := PhysicsRayQueryParameters3D.create(start_at,a,Stock.MASK,exclude)
	var world := get_world_3d().direct_space_state
	if start_at.distance_to(a)>float(Tuning.value("combo.animation").prop_reach) or not world.intersect_ray(ray).is_empty():
		note("lost")
		return
	var floor_ray := PhysicsRayQueryParameters3D.create(a+UP*0.11,a-UP*3.1,Stock.MASK,exclude)
	var down := world.intersect_ray(floor_ray)
	if down.is_empty() or down.normal.y<0.61:
		note("blocked_site")
		return
	var seat: Vector3 = down.position+UP*0.99
	var hull := BoxShape3D.new()
	hull.size = Vector3(0.89,1.59,0.45)
	var query := PhysicsShapeQueryParameters3D.new()
	query.collision_mask = Stock.MASK|VoxelPart.LAYER_BODY
	query.exclude = exclude
	query.shape = hull
	query.transform = Transform3D(Basis.looking_at(flat_aim(),UP),seat)
	if not world.intersect_shape(query,1).is_empty():
		note("blocked_site")
		return
	entry.hp = maxf(0.01,b.hp) if b is Breakable else maxf(0.47,float(entry.k)*float(cfg.tool_hp))
	var protect := _ward_for(at)
	if not Stock.take(entry):
		note("lost")
		return
	port = Porter.new()
	port.stand(self,entry,seat,protect,d)
	note("protect",protect.get_instance_id())
	note("reserve",entry.hp)


func _touch(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,k: float) -> bool:
	if not _allowed(f) or not _live(p) or p.fighter!=f or not super(f,p,at,d,k):
		return false
	note("pressure",f.get_instance_id())
	if spec.form=="imbue":
		note("returned",f.get_instance_id())
	_awaken(at,d)
	return true


func stopped(hit: Dictionary) -> void:
	var b := SolidPieces.breakable_of(hit.get("collider"))
	if is_instance_valid(b) and Stock._accept(b,false):
		_awaken(hit.at,hit.dir,b)


func stations(at: Vector3) -> void:
	_awaken(at,flat_aim())


func _watch() -> void:
	super()
	if spec.form in ["wall","raise"] and not sites.is_empty() and age>=float(sites[0].ready):
		_awaken(sites[0].at,flat_aim())


func answer(h: HitEvent,p: VoxelPart) -> void:
	response = coat_hit(h,p.global_position)
	coat = 0.0


func _reply() -> void:
	if coat>0.0 and is_instance_valid(source.grabbed_by):
		var grabbing_body: Node = source.grabbed_by.f if source.grabbed_by is Wizard else source.grabbed_by
		response = coat_grab(grabbing_body,source.torso.global_position)
		coat = 0.0
		note("shed")
	if response.is_empty():
		return
	for f: Fighter in others():
		if not _allowed(f) or not coat_from(f,response):
			continue
		var p := brushes(f,response.at,float(cfg.coat_m))
		if _live(p) and sees(response.at,p.global_position):
			_touch(f,p,p.global_position,p.global_position-response.at,0.88)
		break
	response.clear()


func advance(dt: float) -> void:
	if not home.live():
		retire()
		return
	_reply()
	if not used_prop and not trap.is_empty() and age>=float(trap.arm) and age>=next_watch and is_instance_valid(court.solid):
		next_watch = age+float(cfg.refresh_s)
		for p: SolidPieces.Piece in court.solid.pieces:
			if not p.in_flight() or not is_instance_valid(p.caster) or not adversary(p.caster) or p.ward_hit:
				continue
			var delta := source.torso.global_position-p.pos
			if delta.length()<float(cfg.beam_m) and p.vel.normalized().dot(delta.normalized())>0.96 and sees(p.pos,source.torso.global_position):
				_awaken(trap.at,flat_aim())
				trap.clear()
				break
	if is_instance_valid(port) and not port.dead:
		port.step(dt)


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	if retired:
		return
	if school=="necromancy" and is_instance_valid(port) and not port.dead and at.distance_to(port.global_position)<=r+0.68:
		note("unbound",port.origin_id)
		port.retire()
	else:
		super(school,at,r,energy,from)


func cancel_at(at: Vector3,r: float,_school: String) -> void:
	if coat>0.0 and source.torso.global_position.distance_to(at)<=r+0.47:
		coat = 0.0
		response.clear()


func clear_objects() -> void:
	if is_instance_valid(port):
		port.retire()
	port = null
	response.clear()


func active() -> bool:
	return is_instance_valid(port) and not port.dead or not response.is_empty()


func picture(out: Array,t: float) -> void:
	if spec.form=="wall":
		var guard_axis: Vector3 = flat_aim().cross(UP).normalized()
		for post: Dictionary in sites:
			var upper := clampf(age/maxf(0.01,float(post.ready)),0.0,1.0)
			var ridge: Vector3 = post.at+UP*(0.96+0.43*upper)
			for wing: int in [-1,1]:
				var crest := ridge+guard_axis*wing*0.38+UP*0.17
				var corner := ridge+guard_axis*wing*0.44-UP*0.33
				Ink.line(out,ridge,crest,0.109,Art.WHITE,1.03)
				Ink.line(out,crest,corner,0.096,JADE,0.88)
				Ink.line(out,corner,ridge-UP*0.82,0.089,JADE,1.05)
	if is_instance_valid(port) and not port.dead:
		port.paint(out,t)
	for p: SolidPieces.Piece in thrown:
		if p.in_flight():
			Ink.line(out,p.pos,p.pos-p.vel.normalized()*0.49,0.11,JADE,1.0)
