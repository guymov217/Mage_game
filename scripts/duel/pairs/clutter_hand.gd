extends "res://scripts/duel/pairs/chord_hand.gd"
## Only reserve after a slot and an unobstructed spawn both exist.
## The same physical carrier occupies that slot until it breaks.
const Supply := preload("res://scripts/duel/pairs/clutter_stock.gd")
const Walker := preload("res://scripts/duel/pairs/clutter_walker.gd")
const Slots := preload("res://scripts/duel/pairs/bone_crawler.gd")
var pile := false
var walkers := []
var pending := []


func start() -> void:
	pile = spec.subject=="telekinesis"
	super()


func release_look() -> Dictionary:
	return {"chunks":[Walker.OAK,Walker.STEEL,Walker.JAM],"sparks":[Hand.HOT,Walker.MOSS],"light":Hand.LILAC,"n":13}


func _lane(a: Vector3,d: Vector3) -> Array:
	if pile and spec.form!="nova":
		return Supply.row(self,a,a+d*float(cfg.beam_m),Tuning.f("combo.tk_anim.sweep_m"))
	var limit := float(cfg.ring_m) if spec.form=="nova" else float(Tuning.value("combo.animation").prop_reach)
	return Supply.row(self,a,a,limit)


func _stock() -> int:
	return Tuning.i("combo.tk_anim.max_pieces") if pile else 1


func _wake(a: Vector3,d: Vector3,only := 0,max_items := 0) -> bool:
	if not Slots.enough(self):
		note("full")
		return false
	var choices := _lane(a,d)
	if choices.is_empty():
		note("no_prop")
		return false
	var q: Dictionary = choices[0]
	var stem: Vector3 = q.at
	var body := Walker.new()
	var ignore: Array[RID] = [q.body.get_rid()]
	if pile:
		stem = a+d*0.72
		if spec.form in ["raise","wall"]:
			var target_foot := spot_ahead()
			if target_foot.is_finite() and sees(ev.tip,target_foot+UP*0.48):
				stem = target_foot+UP*0.48
	elif spec.form=="imbue":
		stem = source.torso.global_position+d*0.58
	# The floor below it, never its own top: the thing is gone once it walks. A lectern (1.12 m) stood its walker on thin air.
	var from := stem+UP*(0.06 if stem.is_equal_approx(q.at) else 0.68)
	var foot := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from,stem-UP*3.87,MASK,ignore))
	if not foot.is_empty() and foot.normal.y>0.5:
		stem.y = foot.position.y+0.47
	var spot := body.fit(self,stem,ignore)
	if not spot.is_finite() or not Supply.take(self,q):
		body.free()
		note("jammed")
		return false
	var face := d
	if not pile and ev.lock_point.is_finite():
		var wish := (ev.lock_point-spot).slide(UP)
		if wish.length()>0.13:
			face = wish.normalized()
	body.assemble(self,q,spot,face,only)
	walkers.append(body)
	var limit := _stock() if max_items<=0 else mini(max_items,_stock())
	for next: Dictionary in choices.slice(1,limit):
		if Supply.take(self,next):
			body.pack(next)
	note("weight",body.kg)
	note("slots",walkers.size())
	return true


func bolt() -> void:
	var a := source.torso.global_position
	if not _wake(a,flat_aim()) and pile and told.has("no_prop"):
		pending.append({"at":ev.tip,"d":ev.aim_dir,"end":age+float(cfg.launch_s)})


func burst() -> void:
	for i: int in [0,-1,1]:
		var d := flat_aim().rotated(UP,i*0.39)
		if not _wake(source.torso.global_position,d,0,2) and not Slots.enough(self):
			break
		if not pile:
			break


func nova() -> void:
	for i: int in (1 if pile else Tuning.i("duel.max_summons")):
		var d := flat_aim().rotated(UP,TAU*i/maxi(1,Tuning.i("duel.max_summons")))
		if not _wake(source.torso.global_position,d):
			break


func wall() -> void:
	for i: int in (1 if pile else 3):
		if not _wake(source.torso.global_position,flat_aim().rotated(UP,(i-1)*0.23 if not pile else 0.0)):
			break


func raise() -> void:
	_wake(source.torso.global_position,flat_aim())


func beam() -> void:
	super()
	_wake(source.torso.global_position,flat_aim())


func deliver(f: Fighter,p: VoxelPart,from: Vector3,_k: float) -> void:
	if spec.form=="beam":
		return
	var d := (p.global_position-from).slide(UP).normalized()
	if d.is_zero_approx():
		d = flat_aim()
	_wake(from,d,f.get_instance_id() if spec.form=="imbue" else 0)


func _empty(q: Dictionary) -> void:
	var hit := SpellPhysics.beam_contact(q.at,q.at+q.d*float(cfg.beam_m),source)
	if hit.get("ward",false):
		var defender: Fighter = hit.get("fighter")
		if valid(defender):
			warded(defender,q.d,hit.at,"telekinesis")
		return
	var f: Fighter = hit.get("fighter")
	var p: VoxelPart = hit.get("part")
	if not valid(f) or not is_instance_valid(p) or p.fighter!=f or warded(f,q.d,hit.at,"telekinesis"):
		return
	var h := blow(f,p,hit.at,q.d,maxf(Tuning.f("combo.min_body_impact"),budget*0.14),"telekinesis")
	if h!=null:
		h.set_meta(&"bone_safe",true)
		eats(h,0.017)
		pay_off(f,q.d,0.0,Hand.print_of(),"telekinesis")
		note("empty_palm",f.get_instance_id())
		note("pressure",f.get_instance_id())


func smash(body: Walker,f: Fighter,p: VoxelPart) -> bool:
	if not is_instance_valid(body.pilot) or not is_instance_valid(p) or p.fighter!=f or p.severed or p.missing:
		return false
	var id := f.get_instance_id()
	var first := not struck.has(id)
	var j := minf(left_for(f),maxf(Tuning.f("combo.min_body_impact"),budget*float(cfg.hit_k)*body.weight))
	if j<=0.06:
		return false
	# On a captured body, the room must see its actual new caster at
	# queue time, without changing who paid for the original actor.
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
	eats(h,float(cfg.bruise_m)*sqrt(body.weight))
	_given[id] = float(_given.get(id,0.0))+j
	if not home.room.strike(self,f,h,j):
		HitQueue.current.push(h,f,p,j,h.point,cast_id,body.axis)
	struck[id] = true
	if first:
		# Match WokenClub's charge on the first real ram. Further pulses
		# spend the same impact budget without another whole-body shove.
		var recoil := 0.0
		if not f is Creature:
			_last_surface[id] = [p,h.point,Engine.get_physics_frames()]
			recoil = (0.91+body.weight*1.37)*0.72/maxf(0.1,Tuning.f("knockback.gain_hit"))
		pay_off(f,body.axis,recoil,Hand.print_of(),"animation")
	note("pressure",id)
	note("ram",body.origin_id)
	if spec.form=="imbue":
		note("returned",id)
	cue("rock_knock",p.global_position)
	return true


func try_pin(_body: Walker,_f: Fighter) -> bool:
	return false


func advance(dt: float) -> void:
	for q: Dictionary in pending.duplicate():
		if age>=float(q.end):
			pending.erase(q)
			_empty(q)
	for node: Variant in walkers.duplicate():
		if not is_instance_valid(node) or node.dead or node.is_queued_for_deletion():
			walkers.erase(node)
			continue
		var body := node as Walker
		if pile and held>=0.0 and not jet.is_empty() and body.items.size()<_stock() and age>=next_post:
			next_post = age+float(cfg.read_s)
			var options := Supply.row(self,jet.from,jet.to,Tuning.f("combo.tk_anim.sweep_m"))
			if not options.is_empty() and Supply.take(self,options[0]):
				body.pack(options[0])
				note("fed",body.items.size())
		body.step(dt)


func felt(school: String,at: Vector3,r: float,_energy: float,_from: Vector3) -> void:
	if school!="necromancy" or retired:
		return
	for node: Variant in walkers:
		if not is_instance_valid(node) or node.dead or node.global_position.distance_to(at)>r+0.37:
			continue
		# A swept bolt transfers ownership in the exact collider callback.
		# An area event carries no seat. Unbind it without guessing a thief.
		if node.pilot==source:
			node.unbind_at = minf(node.unbind_at,age+2.0*get_physics_process_delta_time())


func arcane(at: Vector3,r: float) -> void:
	super(at,r)
	for q: Dictionary in pending.duplicate():
		if q.at.distance_to(at)<=r+0.38:
			pending.erase(q)
			note("broken",at)
	for node: Variant in walkers:
		if not is_instance_valid(node) or node.dead or node.global_position.distance_to(at)>r+0.39:
			continue
		if pile and age<node.ready_at:
			node.retire()
			note("broken",at)
		elif not pile:
			node.unpin()


func moving() -> bool:
	return not walkers.is_empty() or not pending.is_empty()


func release_all() -> void:
	for node: Variant in walkers:
		if is_instance_valid(node) and not node.dead:
			node.retire()
	walkers.clear()
	pending.clear()


func paint(out: Array) -> void:
	super(out)
	if retired:
		return
	for node: Variant in walkers:
		if is_instance_valid(node) and not node.dead:
			node.paint(out,0.0 if quiet else age)
	for q: Dictionary in pending:
		Hand.palm(out,q.at+q.d*0.27,flat_aim(),0.41,0.94)
