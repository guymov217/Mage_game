extends "res://scripts/duel/pairs/rescue_seed.gd"
## The life seed and its moving object share one budget. The walking
## shell may split once. It owns its summon slot until it dies.
const Garden := preload("res://scripts/duel/pairs/sight_garden.gd")
const Walker := preload("res://scripts/duel/pairs/wicker_body.gd")
const Slots := preload("res://scripts/duel/pairs/bone_crawler.gd")
const Stock := preload("res://scripts/duel/pairs/prop_stock.gd")
const Gather := preload("res://scripts/duel/pairs/clutter_stock.gd")
const Knots := preload("res://scripts/duel/pairs/wick_bonds.gd")
var bonds := Knots.new()
var pile := false
var walkers := []
var reservations := []
var used_stock := {}
var next_loom := 0.0
var lash := {}


func eligible(f: Fighter,single := 0) -> bool:
	return super(f,single) and Garden.opponent(self,f)


func _candidate(b: Breakable) -> Dictionary:
	if not is_instance_valid(b) or not court.is_ancestor_of(b) or not Stock._accept(b,false):
		return {}
	var box := Growth.box_of(b)
	var litres := b.litres_total if b.litres_total>0.0 else box.get_volume()*127.0
	var kg := litres*float(Breakable.KINDS[b.kind].density)
	var k := clampf(sqrt(kg/float(Tuning.value("combo.animation").weight_kg)),0.54,1.0)
	return {"body":b,"at":box.get_center(),"model":b.model,"kg":kg,"kind":b.kind,"k":k}


func _queue_item(at: Vector3,direct: Breakable=null,local := false) -> void:
	if retired or not home.live() or not is_instance_valid(source) or not source.alive or spec.form=="imbue":
		return
	var cap := Tuning.i("duel.max_summons") if spec.form in ["beam"] else 1
	if reservations.size()+used_stock.size()>=cap:
		return
	var item := _candidate(direct) if is_instance_valid(direct) else Stock.nearest(court,at,false)
	if item.is_empty() or not is_instance_valid(item.body):
		note("no_prop")
		return
	if local and at.distance_to(item.at)>float(cfg.reach_m):
		return
	var id: int = item.body.get_instance_id()
	if used_stock.has(id) or reservations.any(func(q):return q.ref==id):
		return
	reservations.append({"item":item,"from":at,"ref":id})


func _wake_item(q: Dictionary) -> void:
	if not Slots.enough(self):
		note("full")
		return
	var item: Dictionary = q.item
	if not is_instance_valid(item.body) or item.body.is_queued_for_deletion() or not court.is_ancestor_of(item.body):
		note("lost")
		return
	var b: Node3D = item.body
	if b is Breakable.Piece and (b.freeze or b.linear_velocity.length()>=1.0 or b.has_meta(&"ord_tk_held") or Stock._busy_piece(b)):
		return
	if b is Breakable and not Stock._accept(b,false):
		return
	var a := Growth.box_of(b).get_center() if b is Breakable else b.global_position
	if a.distance_to(q.from)>float(Tuning.value("combo.animation").prop_reach):
		return
	var ignore: Array[RID] = [item.body.get_rid()]
	var ray := PhysicsRayQueryParameters3D.create(q.from,a,Stock.MASK,ignore)
	if not get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
		return
	var tool := Walker.new()
	var spot := tool.fit(self,a,ignore)
	if not spot.is_finite() or not Stock.take(item):
		tool.free()
		note("lost")
		return
	used_stock[q.ref] = true
	var dir := (source.torso.global_position-spot).slide(UP).normalized()
	if dir.is_zero_approx():
		dir = flat_aim()
	tool.assemble(self,item,spot,-dir,0)
	tool.hp *= Tuning.f("combo.payload_share")
	tool.initial_hp = tool.hp
	if spec.form=="burst":
		for part: Dictionary in Gather.row(self,q.from,spot,float(cfg.burst_m)):
			if tool.items.size()>=4:
				break
			var gap: Vector3 = part.at-source.torso.global_position
			if gap.slide(UP).normalized().dot(flat_aim())>0.55 and Gather.take(self,part):
				tool.pack(part)
	walkers.append(tool)
	note("woven",tool.origin_id)
	note("start_hp",tool.hp)
	cue("root_creep",spot)


func on_surface(hit: Dictionary,_k: float) -> void:
	var b := SolidPieces.breakable_of(hit.get("collider"))
	_queue_item(hit.at,b,true)


func _receipt(h: HitEvent,f: Fighter,p: VoxelPart,res: Dictionary) -> void:
	bonds.settle(self,h,f,p,res)


func _submit(h: HitEvent,f: Fighter,p: VoxelPart) -> void:
	bonds.ticket(self,h,f,p)
	if not court.hits.landed.is_connected(_receipt):
		court.hits.landed.connect(_receipt)


func blow(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,J: float,school: String,kind := "blunt",heat := 0.0) -> HitEvent:
	var h := super(f,p,at,d,J,school,kind,heat)
	if h!=null and spec.form=="imbue":
		_submit(h,f,p)
	return h


func received(f: Fighter,p: VoxelPart,at: Vector3,_dir: Vector3,_k: float) -> void:
	if spec.form=="imbue":
		var w := preload("res://scripts/duel/pairs/emerald_socket.gd").wand(f)
		if is_instance_valid(w) and f.weapons.values().has(w):
			lash = {"w":w,"p":p,"f":f,"end":age+0.37}
			var axis := w.global_basis.y.cross(w.global_position.direction_to(at))
			if not w.freeze and not axis.is_zero_approx():
				w.apply_torque_impulse(axis.normalized()*w.mass*0.015)
			note("turned",w.get_instance_id())
		return
	_queue_item(at)


func aid(_f: Fighter,p: VoxelPart,_dir: Vector3) -> void:
	if spec.form!="imbue":
		_queue_item(p.global_position)


func setup_site(q: Dictionary) -> void:
	super(q)
	if spec.form in ["rune","nova","wall","raise"]:
		_queue_item(q.at+UP*0.43)


func _lane(dt: float) -> void:
	super(dt)
	if not jet.is_empty() and age>=next_loom:
		next_loom = age+0.23
		var b := SolidPieces.breakable_of(jet.hit.get("collider"))
		_queue_item(jet.to,b,true)


func smash(body: Walker,f: Fighter,p: VoxelPart) -> bool:
	if retired or not eligible(f) or body.pilot!=source or body.dead or not body.pieces.is_empty() or not is_instance_valid(p) or p.fighter!=f or p.severed or p.missing:
		return false
	var h := blow(f,p,p.global_position,body.axis,budget*float(cfg.fight_k)*body.weight,"animation")
	if h==null:
		return false
	h.set_meta(&"school_trial",true)
	h.set_meta(&"bone_safe",true)
	h.set_meta(&"origin_piece",body.origin_id)
	eats(h,float(cfg.pit_m)*0.59)
	_submit(h,f,p)
	note("root_attack",body.origin_id)
	cue("rock_knock",p.global_position)
	return true


func try_pin(_body: Walker,_f: Fighter) -> bool:
	return true


func upkeep(dt: float) -> void:
	super(dt)
	bonds.tick(self,dt)
	for q: Dictionary in reservations.duplicate():
		reservations.erase(q)
		_wake_item(q)
	for tool: Variant in walkers.duplicate():
		if not is_instance_valid(tool) or tool.dead:
			walkers.erase(tool)
		else:
			tool.step(dt)
	if not lash.is_empty() and age>=float(lash.end):
		lash.clear()


func _unweave(at: Vector3,r: float,key: String) -> void:
	if retired:
		return
	for tool: Walker in walkers:
		if not is_instance_valid(tool) or tool.dead:
			continue
		var nearest := tool.global_position
		var skip: Array[RID] = [tool.get_rid()]
		for b: Breakable.Piece in tool.pieces:
			if is_instance_valid(b):
				skip.append(b.get_rid())
				if b.global_position.distance_to(at)<nearest.distance_to(at):
					nearest = b.global_position
		if nearest.distance_to(at)>r+0.36:
			continue
		var ray := PhysicsRayQueryParameters3D.create(at,nearest,Stock.MASK,skip)
		if not at.is_equal_approx(nearest) and not get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			continue
		note(key,tool.origin_id)
		tool.retire()
	bonds.cut(self,at,at,r)


func blade(a: Vector3,b: Vector3,r: float) -> void:
	super(a,b,r)
	bonds.cut(self,a,b,r)


func flame(at: Vector3,r: float) -> void:
	super(at,r)
	_unweave(at,r,"burnt")


func felt(school: String,at: Vector3,r: float,_energy: float,_from: Vector3) -> void:
	if school=="fire":
		flame(at,r)
	elif school=="necromancy":
		_unweave(at,r,"unbound")


func extra() -> bool:
	return super() or not walkers.is_empty() or not reservations.is_empty() or not bonds.live.is_empty() or not bonds.waiting.is_empty() or not lash.is_empty()


func _sweep_up() -> void:
	for tool: Variant in walkers:
		if is_instance_valid(tool) and not tool.dead:
			tool.retire()
	walkers.clear()
	reservations.clear()
	bonds.clear()
	lash.clear()
	if is_instance_valid(court) and is_instance_valid(court.hits) and court.hits.landed.is_connected(_receipt):
		court.hits.landed.disconnect(_receipt)


func stop_all() -> void:
	_sweep_up()
	super()


func _exit_tree() -> void:
	_sweep_up()
	super()


func details(out: Array) -> void:
	if held>=0.0 and not jet.is_empty():
		var ray_start: Vector3 = jet.from
		var ray_end: Vector3 = jet.to
		var ray_segments := clampi(ceili(ray_start.distance_to(ray_end)/0.074),1,288)
		var ray_scroll := 0.0 if quiet else age*4.1
		for ray_i: int in ray_segments:
			var ray_u := (ray_i+0.5)/ray_segments
			var ray_lit := fposmod(ray_u*5.0-ray_scroll,1.0)<0.18
			out.append(VoxelShape.cube(ray_start.lerp(ray_end,ray_u),0.094+(0.017 if ray_lit else 0.0),Color("fffac9") if ray_lit else Color("a3f27b"),1.37 if ray_lit else 0.96))
	if spec.form=="wall":
		var loom_axis := flat_aim().cross(UP)
		var weave := 0.0 if quiet else sin(age*3.4)*0.055
		for stake: Dictionary in marks+fields:
			var base_at: Vector3 = stake.at+UP*0.06
			for twine: int in [-1,1]:
				var knot_at := base_at+loom_axis*twine*0.27
				for rise in range(1,5):
					var bend := base_at+UP*rise*0.47+loom_axis*(twine*0.27*cos(rise*PI)+weave*rise)
					Ink.line(out,knot_at,bend,0.096,Knots.TINT[2 if rise==4 else 1],0.64)
					out.append(VoxelShape.cube(bend,0.133,Knots.TINT[0],0.30))
					knot_at = bend
	super(out)
	for tool: Walker in walkers:
		if is_instance_valid(tool) and not tool.dead:
			tool.paint(out,0.0 if quiet else age)
	if not lash.is_empty() and is_instance_valid(lash.w) and is_instance_valid(lash.p) and is_instance_valid(lash.f) and lash.f.weapons.values().has(lash.w):
		var a: Vector3 = lash.w.global_position
		var b: Vector3 = lash.p.global_position
		var mid := a.lerp(b,0.5)+UP*0.21
		Ink.line(out,a,mid,0.088,Knots.TINT[1],1.17)
		Ink.line(out,mid,b,0.078,Knots.TINT[2],0.88)
