extends "res://scripts/duel/pairs/door_cast.gd"
## The departing parcel and its walking remains are the same object.
## Never replace a broken reservation with something else at the bell.
const Walker := preload("res://scripts/duel/pairs/clutter_walker.gd")
const Stock := preload("res://scripts/duel/pairs/prop_stock.gd")
const Slots := preload("res://scripts/duel/pairs/bone_crawler.gd")
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const LABEL := Color("ffd074")
var entry := {}
var walkers := []
var pile := false
var dispatched := 0


func start() -> void:
	entry = Stock.nearest(court,ev.tip,false)
	if entry.is_empty():
		note("no_prop")
		return
	super()


func exit_vector(at: Vector3) -> Vector3:
	if spec.form=="rune":
		return UP*float(cfg.drop_m)
	var side := flat_aim().cross(UP)*float(cfg.approach_m)
	for d: Vector3 in [side,-side,flat_aim()*float(cfg.approach_m),-flat_aim()*float(cfg.approach_m)]:
		var v := d+UP*(0.47 if spec.form=="raise" else float(cfg.side_h))
		if Mouth.clear(self,at,at+v,0.31):
			return v
	return UP*float(cfg.drop_m)


func _receiver(q: Dictionary) -> Fighter:
	var chosen: Fighter
	var best := float(q.r)+0.001
	for f: Fighter in others():
		if not eligible(f,q.single) or struck.has(f.get_instance_id()) or not is_instance_valid(f.torso) or f.torso.missing:
			continue
		var distance := flat_gap(f,q.at)
		if distance>=best or absf(f.torso.global_position.y-q.at.y)>2.37 or not sees(q.exit,f.torso.global_position):
			continue
		chosen = f
		best = distance
	return chosen


func _open(q: Dictionary) -> void:
	if dispatched>=(Tuning.i("duel.max_summons") if spec.form in ["burst","wall","beam","nova"] else 1):
		return
	if not Slots.enough(self):
		note("full")
		return
	if spec.form=="nova" and _receiver(q)==null:
		return
	super(q)


func unfold(q: Dictionary) -> void:
	var item := entry if dispatched==0 else Stock.nearest(court,ev.tip,false)
	if item.is_empty() or not is_instance_valid(item.body) or not court.is_ancestor_of(item.body):
		note("lost")
		return
	if item.body is Breakable.Piece:
		var chip := item.body as Breakable.Piece
		if chip.linear_velocity.length()>=1.0 or chip.global_position.distance_to(ev.tip)>float(Tuning.value("combo.animation").prop_reach):
			note("lost")
			return
		item.at = chip.global_position
	else:
		item.at = Growth.box_of(item.body).get_center()
	var ignore: Array[RID] = [item.body.get_rid()]
	if not get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(ev.tip,item.at,Stock.MASK,ignore)).is_empty():
		note("lost")
		return
	var f := _receiver(q)
	var body := Walker.new()
	# The parcel arrives sideways (or drops through a ceiling Rune).
	# Its clockwork feet need a whole free box on this side of cover.
	var start_at: Vector3 = q.exit
	start_at.y = q.at.y+0.48
	if spec.form=="rune":
		start_at += flat_aim()*0.74
	var spot := body.fit(self,start_at,ignore)
	if not spot.is_finite() or not sees(q.exit,spot) or not Stock.take(item):
		body.free()
		note("lost")
		return
	var way := (q.at as Vector3)-spot
	way = way.slide(UP).normalized()
	if way.is_zero_approx():
		way = flat_aim()
	dispatched += 1
	item.at = q.exit
	body.assemble(self,item,spot,way,q.single)
	body.hp *= Tuning.f("combo.payload_share")
	body.ready_at = age+float(Tuning.value("combo.animation").charge_interval)
	walkers.append(body)
	q.end = age+float(cfg.launch_s)
	q["arrival"] = spot
	note("parcel",body.origin_id)
	if not is_instance_valid(f):
		return
	var p := f.torso
	var at := p.global_position
	if Mouth.guarded(self,f,q.gate,at,"space"):
		body.retire()
		return
	var d := (q.exit as Vector3).direction_to(at)
	var k := body.weight*float(q.k)
	var j := minf(left_for(f),budget*float(cfg.hit_k)*k)
	var h := blow(f,p,at,d,j,"animation")
	if h==null:
		return
	h.mass_kg = maxf(0.09,body.kg)
	h.velocity = d*j/h.mass_kg
	h.set_meta(&"origin_piece",body.origin_id)
	h.set_meta(&"school_trial",true)
	h.set_meta(&"bone_safe",true)
	eats(h,float(cfg.pit_m)*sqrt(k))
	pay_off(f,d,float(cfg.push_mps)*sqrt(k),Lip.mark(false),"animation")
	q["arrival"] = at
	note("pressure",f.get_instance_id())
	if spec.form=="imbue":
		note("returned",f.get_instance_id())
	cue("rock_knock",at)


# An intercepted parcel now belongs to the thief. Resolve the second
# hit with the pilot's seat at queue time, charging the original ledger.
func smash(body: Walker,f: Fighter,p: VoxelPart) -> bool:
	if not is_instance_valid(body.pilot) or not body.pilot.alive or not body._enemy(f) or p.fighter!=f or p.freeze or p.severed or p.missing:
		return false
	var j := minf(left_for(f),budget*float(cfg.fight_k)*body.weight)
	if j<=0.06 or not is_instance_valid(HitQueue.current) or SpellHits.turned_by_ice(p,"blunt","animation"):
		return false
	var id := f.get_instance_id()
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
	eats(h,float(cfg.pit_m)*sqrt(body.weight))
	_given[id] = float(_given.get(id,0.0))+j
	if not home.room.strike(self,f,h,j):
		HitQueue.current.push(h,f,p,j,h.point,cast_id,body.axis)
	if not struck.has(id):
		pay_off(f,body.axis,0.0,Lip.mark(false),"animation")
	struck[id] = true
	note("pressure",id)
	note("ram",body.origin_id)
	cue("rock_knock",p.global_position)
	return true


func try_pin(_body: Walker,_f: Fighter) -> bool:
	return false


func after(dt: float) -> void:
	for node: Variant in walkers.duplicate():
		if not is_instance_valid(node) or node.dead or node.is_queued_for_deletion():
			walkers.erase(node)
			continue
		node.step(dt)


func felt(school: String,at: Vector3,r: float,_energy: float,_from: Vector3) -> void:
	if retired or school!="necromancy":
		return
	for node: Variant in walkers:
		if is_instance_valid(node) and not node.dead and node.pilot==source and node.global_position.distance_to(at)<=r+0.37:
			node.unbind_at = minf(node.unbind_at,age+2.0*get_physics_process_delta_time())


func busy() -> bool:
	return super() or not walkers.is_empty()


func retire() -> void:
	for node: Variant in walkers:
		if is_instance_valid(node) and not node.dead:
			node.retire()
	walkers.clear()
	super()


func details(out: Array) -> void:
	const FineInk := preload("res://scripts/duel/pairs/wing_etch.gd")
	if held>=0.0 and not retired and not jet.is_empty():
		var ray_from: Vector3 = jet.from
		var ray_to: Vector3 = jet.to
		for segment in 10:
			FineInk.line(out,ray_from.lerp(ray_to,segment/10.0),ray_from.lerp(ray_to,(segment+1)/10.0),0.074,Color("fccb73"),1.02)
	if dispatched==0 and not marks.is_empty() and not entry.is_empty() and is_instance_valid(entry.get("body")):
		var side := flat_aim().cross(UP)
		for s: float in [-1.0,1.0]:
			var p: Vector3 = entry.at+side*0.25*s
			Ink.line(out,p,p+UP*(0.43+0.042*sin(age*14.0)),0.051,LABEL)
			Ink.line(out,p+UP*0.4,entry.at+UP*0.59,0.052,Lip.JADE)
	for q: Dictionary in fields:
		if not q.has("arrival"):
			continue
		var u := clampf((age-float(q.t))/float(cfg.launch_s),0.0,1.0)
		Lip.lip(out,q.exit,q.dir,0.43,age,1.0-u)
		var at: Vector3 = q.exit.lerp(q.arrival,minf(u*2.7,1.0))
		var side := flat_aim().cross(UP).rotated(flat_aim(),u*PI*1.5)
		for i in range(-2,3):
			var mid := at+side*i*0.088
			Ink.line(out,mid-UP*0.14,mid+UP*0.14,0.082,LABEL if i==0 else Walker.OAK)
	for node: Variant in walkers:
		if is_instance_valid(node) and not node.dead:
			node.paint(out,age)
