extends "res://scripts/duel/pairs/transmute_cast.gd"
## A low alchemical arc and the resulting machine share one receipt.
## Real slots are claimed at the instant each physical prop is taken.
const Garden := preload("res://scripts/duel/pairs/sight_garden.gd")
const Walker := preload("res://scripts/duel/pairs/iron_step.gd")
const Slots := preload("res://scripts/duel/pairs/bone_crawler.gd")
const Stock := preload("res://scripts/duel/pairs/prop_stock.gd")
const Timber := preload("res://scripts/duel/pairs/iron_stock.gd")
var pile := false
var walkers := []
var reservations := []
var picked := {}
var plain := false
var next_row := 0.0


func eligible(f: Fighter,single := 0) -> bool:
	return super(f,single) and Garden.opponent(self,f)


func _arrive(p: SolidPieces.Piece,hit: Dictionary) -> void:
	if p.caster!=source or p.has_meta(&"catcher_hold"):
		return
	plain = p.has_meta(&"bead_turned")
	var before := stamps.size()
	super(p,hit)
	if stamps.size()>before:
		stamps.back()["plain"] = plain
	plain = false


func _reserve(at: Vector3,direct: Breakable=null,wooden := false) -> void:
	if retired or not home.live() or spec.form=="imbue" or not at.is_finite():
		return
	var cap := 1
	if spec.form in ["nova","beam","burst"]:
		cap = mini(3,Tuning.i("duel.max_summons"))
	if picked.size()>=cap:
		return
	var nearby_wood := [Timber.sample(court,at,direct)] if is_instance_valid(direct) else Timber.wood(court,at)
	for item: Dictionary in nearby_wood:
		if item.is_empty():
			continue
		var id: int = item.body.get_instance_id()
		if picked.has(id):
			continue
		if spec.form=="nova" and float(item.gap)>float(cfg.nova_m):
			continue
		if spec.form=="beam" and not jet.is_empty() and not is_instance_valid(direct):
			var nearest := Geometry3D.get_closest_point_to_segment(item.at,jet.from,jet.to)
			if nearest.distance_to(item.at)>float(cfg.surface_m):
				continue
		picked[id] = true
		reservations.append({"wood":item.body,"at":at,"plain":wooden})
		if spec.form not in ["nova","beam"] or picked.size()>=cap:
			return


func obstacle(b: Breakable,a: Vector3,_n: Vector3,_d: Vector3) -> void:
	_reserve(a,b,plain)


func pave(_piece: SolidPieces.Piece,hit: Dictionary) -> bool:
	if not is_instance_valid(SolidPieces.breakable_of(hit.get("collider"))) and hit.normal.y>=0.56:
		_reserve(hit.at+UP*0.13,null,plain)
	return plain


# A projectile may collide with active protection after it has been
# submitted to the body queue. A rejected bead must not spend a real
# bench. A direct wood or floor impact goes through obstacle or pave.
func _impact(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,k: float,frozen: bool) -> bool:
	var n := stamps.size()
	if not super(f,p,at,d,k,frozen):
		return false
	if stamps.size()>n and not f is Creature and spec.form in ["bolt","burst","beam"]:
		var q: Dictionary = stamps.back()
		q["accepted"] = false
		q.due = age+0.26
		if not court.hits.landed.is_connected(_bead_receipt):
			court.hits.landed.connect(_bead_receipt)
	return true


func _bead_receipt(h: HitEvent,f: Fighter,p: VoxelPart,res: Dictionary) -> void:
	if retired or not home.live() or h.get_meta(&"transmute_owner",0)!=get_instance_id():
		return
	for q: Dictionary in stamps:
		if q.f!=f or q.p!=p or not q.has("accepted"):
			continue
		q.accepted = not res.is_empty() and not res.get("blocked",false) and not res.get("clot",false) and not res.get("stone",false) and not res.get("cocoon",false)
		q.due = age
		return


func dress(q: Dictionary) -> void:
	if not q.get("accepted",true) or not Garden.opponent(self,q.f):
		return
	if spec.form=="imbue":
		note("gauntlet",q.f.get_instance_id())
	elif spec.form in ["bolt","burst","beam"]:
		_reserve(q.p.to_global(q.lp),null,q.get("plain",false))


func present(q: Dictionary) -> void:
	if spec.form in ["rune","raise","nova","wall"]:
		_reserve(q.at+UP*0.48)


func _lane(dt: float) -> void:
	super(dt)
	if not jet.is_empty() and age>=next_row and picked.size()<3:
		next_row = age+0.21
		if not jet.hit.is_empty() and is_instance_valid(jet.hit.get("fighter")) and not eligible(jet.hit.fighter):
			return
		_reserve(jet.to-jet.dir*0.13)


func _wake(q: Dictionary) -> void:
	if not Slots.enough(self):
		note("full")
		return
	if not is_instance_valid(q.wood):
		return
	var item := Timber.sample(court,q.at,q.wood)
	if item.is_empty():
		return
	var ignore: Array[RID] = [item.body.get_rid()]
	var tool := Walker.new()
	var at: Vector3 = item.at
	if spec.form=="rune":
		var drop: Vector3 = q.at+UP*1.96
		var victim: Variant = told.get("sprung")
		if is_instance_valid(victim) and is_instance_valid(victim.torso):
			drop = victim.torso.global_position+UP*1.34
		var ray := PhysicsRayQueryParameters3D.create(at,drop,Stock.MASK,ignore)
		if not get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			tool.free()
			return
		at = drop
	var spot := tool.fit(self,at,ignore)
	if not spot.is_finite() or not Stock.take(item):
		tool.free()
		return
	tool.board_kg = item.kg
	tool.plain_k = item.k
	if not q.plain:
		item.kind = "iron"
		item.kg *= float(Breakable.KINDS.iron.density)/float(Breakable.KINDS.wood.density)
		item.k = clampf(sqrt(float(item.kg)/float(Tuning.value("combo.animation").weight_kg)),0.54,1.0)
	var d := (spot-source.torso.global_position).slide(UP).normalized()
	tool.assemble(self,item,spot,flat_aim() if d.is_zero_approx() else d,0)
	tool.hp *= Tuning.f("combo.payload_share")
	walkers.append(tool)
	note("march" if not q.plain else "timber",tool.origin_id)
	cue("brand_clang",spot)


func smash(body: Walker,f: Fighter,p: VoxelPart) -> bool:
	if retired or not is_instance_valid(body.pilot) or not body._enemy(f) or not is_instance_valid(p) or p.fighter!=f or p.severed or p.missing:
		return false
	if other_gust(f) or fuel_soaked(f) or not is_instance_valid(HitQueue.current):
		return false
	var id := f.get_instance_id()
	var ratio := 1.0 if body.material=="iron" else 0.61
	var j := minf(left_for(f),budget*float(cfg.fight_k)*ratio*body.weight)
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
	eats(h,float(cfg.pit_m)*sqrt(ratio*body.weight))
	_given[id] = float(_given.get(id,0.0))+j
	if not home.room.strike(self,f,h,j):
		HitQueue.current.push(h,f,p,j,h.point,cast_id,body.axis)
	if not struck.has(id):
		pay_off(f,body.axis,float(cfg.push_mps)*ratio*body.weight,Etch.pay(false),"animation")
	struck[id] = true
	note("pressure",id)
	note("hammer",body.origin_id)
	cue("rock_knock",p.global_position)
	return true


func try_pin(_body: Walker,_f: Fighter) -> bool:
	return spec.form in ["raise","beam","wall","nova"]


func travel(dt: float) -> void:
	for q: Dictionary in reservations.duplicate():
		reservations.erase(q)
		_wake(q)
	for tool: Variant in walkers.duplicate():
		if not is_instance_valid(tool) or tool.dead:
			walkers.erase(tool)
		else:
			tool.step(dt)


func _touch_metal(at: Vector3,r: float,key: String) -> void:
	if retired:
		return
	for tool: Walker in walkers:
		if not is_instance_valid(tool) or tool.dead or at.distance_to(tool.global_position)>r+0.48 or not tool._clear(at):
			continue
		match key:
			"alchemy":
				tool.undo()
			"lightning":
				tool.arc_stop()
			"necromancy":
				if tool.pilot==source:
					tool.unbind_at = minf(tool.unbind_at,age+2.0*get_physics_process_delta_time())
			"fire":
				if tool.material=="wood":
					tool.retire()


func counter(at: Vector3,r: float) -> void:
	for q: Dictionary in reservations:
		if at.distance_to(q.at)<=r+0.29:
			q.plain = true
	_touch_metal(at,r,"alchemy")


func spark(at: Vector3,r: float) -> void:
	_touch_metal(at,r,"lightning")


func flame(at: Vector3,r: float) -> void:
	_touch_metal(at,r,"fire")


func felt(school: String,at: Vector3,r: float,_energy: float,_from: Vector3) -> void:
	if school in ["lightning","necromancy","fire"]:
		_touch_metal(at,r,school)


func iron_knots() -> Array:
	var list := []
	for tool: Walker in walkers:
		if is_instance_valid(tool) and not tool.dead and tool.material=="iron":
			list.append(tool.global_position+UP*0.39)
	return list


func iron_sites(list: Array,_ignore: Fighter) -> void:
	for at: Vector3 in iron_knots():
		list.append({"at":at})


func extra() -> bool:
	return not walkers.is_empty() or not reservations.is_empty()


func clear_all() -> void:
	for tool: Variant in walkers:
		if is_instance_valid(tool) and not tool.dead:
			tool.retire()
	walkers.clear()
	reservations.clear()


func details(out: Array) -> void:
	if held>=0.0 and not jet.is_empty():
		var ray_start: Vector3 = jet.from
		var ray_end: Vector3 = jet.to
		var ray_segments := clampi(ceili(ray_start.distance_to(ray_end)/0.081),1,288)
		var ray_scroll := 0.0 if quiet else age*5.9
		for ray_i: int in ray_segments:
			var ray_u := (ray_i+0.5)/ray_segments
			var ray_lit := fposmod(ray_u*5.0-ray_scroll,1.0)<0.18
			out.append(VoxelShape.cube(ray_start.lerp(ray_end,ray_u),0.101+(0.017 if ray_lit else 0.0),Color("ffcf75") if ray_lit else Color("caf4ff"),1.37 if ray_lit else 0.96))
	if spec.form=="wall":
		var rail := flat_aim().cross(UP)
		for stake: Dictionary in marks+fields:
			var base_at: Vector3 = stake.at+UP*0.10
			var crown := base_at+UP*1.86
			Etch.line(out,base_at,crown,0.178,Walker.STEEL,0.34)
			for wing: int in [-1,1]:
				var arm_at := crown+rail*(0.38*wing)
				Etch.line(out,crown-UP*0.64,arm_at,0.15,Walker.STEEL,0.56)
				Etch.line(out,arm_at,arm_at+UP*0.40,0.113,Etch.GOLD,1.0)
	var t := 0.0 if quiet else age
	for tool: Walker in walkers:
		if is_instance_valid(tool) and not tool.dead:
			tool.paint(out,t)
	if spec.form=="imbue" and coat>0.0 and is_instance_valid(source) and is_instance_valid(source.torso):
		var side := flat_aim().cross(UP)
		for sign_: float in [-1.0,1.0]:
			var a := source.torso.global_position+side*sign_*0.37
			var b := a+flat_aim()*(0.27+0.062*sin(t*3.0+sign_))
			Etch.line(out,a,b,0.131,Walker.STEEL,0.57)
			out.append(VoxelShape.cube(b,0.17,Etch.GOLD,0.73))
