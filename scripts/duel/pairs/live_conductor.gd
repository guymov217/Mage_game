extends "res://scripts/duel/pairs/plate_arc.gd"
## A loose conductor, never an armour plate. The waking arc is physical.
## Subsequent arcs can end on the moving collector and feed its next blow.
const Walker := preload("res://scripts/duel/pairs/arc_walker.gd")
const Supply := preload("res://scripts/duel/pairs/live_metal.gd")
const Funnel := preload("res://scripts/duel/pairs/arc_funnel.gd")
const Slots := preload("res://scripts/duel/pairs/bone_crawler.gd")
const Garden := preload("res://scripts/duel/pairs/sight_garden.gd")
var pile := false
var pending := []
var walkers: Array[Walker] = []
var funnel: Funnel
var conducts := false
var opening := false
var previous := {}
var spent := false
var guard_id := 0


const InlayTrace := preload("res://scripts/duel/pairs/gold_inlay.gd")
var _inlay_edges := []


func _inlay_strike(h: HitEvent,f: Fighter,p: VoxelPart,res: Dictionary) -> void:
	InlayTrace.inlay_contact(h,f,p,res,self,_inlay_edges)


func start() -> void:
	if DisplayServer.get_name()!="headless" and not has_meta(&"rolled_receipt") and is_instance_valid(court.hits):
		court.hits.landed.connect(_inlay_strike)
	if not Slots.enough(self):
		note("full")
		return
	pending = Supply.row(court,source.torso.global_position,flat_aim(),spec.form in ["nova","imbue"])
	if pending.is_empty():
		note("no_metal")
		return
	var limit := 2 if spec.form in ["wall","nova","burst"] else 1
	pending.resize(mini(pending.size(),limit))
	note("offered",pending.front().id)
	super()


func eligible(f: Fighter) -> bool:
	return Garden.opponent(self,f) and super(f)


func sprung(settle := false) -> Fighter:
	if trap.is_empty() or age<float(trap.arm):
		return null
	for f: Fighter in others():
		if not eligible(f) or f.in_air() or flat_gap(f,trap.at)>float(trap.r) or not sees(trap.at+UP*0.12,f.torso.global_position):
			continue
		if settle and trap.get("landing",0)!=f.get_instance_id():
			trap["landing"] = f.get_instance_id()
			return null
		note("sprung",f)
		return f
	trap.erase("landing")
	return null


func _read(item: Dictionary) -> Dictionary:
	if not Slots.enough(self) or not is_instance_valid(item.body) or item.body.get_instance_id()!=int(item.id):
		return {}
	return Supply.offer(court,source.torso.global_position,flat_aim(),item.body,spec.form in ["nova","imbue"])


func _wire(item: Dictionary) -> Dictionary:
	var q := _read(item)
	if q.is_empty():
		return {}
	var a := source.torso.global_position
	var hit := Wire.segment(self,a,q.at,{},{"prop":q.body},true)
	arcs.append({"a":a,"b":hit.at,"born":age})
	if hit.kind!="metal" or hit.prop!=q.body:
		return {}
	return hit


func conduct_order(q: Dictionary) -> void:
	if spent:
		if spec.form=="beam" and not walkers.is_empty():
			# The held beam must still reach the funnel. It never
			# bypasses the actual first contact to top up the store.
			var clip := PhysicsRayQueryParameters3D.create(q.a,q.b,SolidPieces.mask(),Wire._exclude(self,{}))
			var hit := get_world_3d().direct_space_state.intersect_ray(clip)
			var end: Vector3 = hit.get("position",q.b)
			Wire.GroundArc.stop(court,q.a,end)
		return
	if not conducts:
		if pending.is_empty():
			return
		previous = _wire(pending.front())
		if previous.is_empty():
			note("lost")
			spent = true
			pending.clear()
			return
		conducts = true
	guard_id = int(q.get("only",0))
	var hit := route(q,previous)
	if not blocked.is_empty() or told.has("grounded"):
		spent = true
		opening = false
		pending.clear()
		previous.clear()
		return
	if not hit.is_empty():
		fork(hit,previous.at)
	# A direct miss can still wake metal on the actual first arc.
	opening = true


func _deploy(item: Dictionary) -> bool:
	var live := _read(item)
	if live.is_empty():
		return false
	var a: Vector3 = live.at
	var skip: Array[RID] = [live.body.get_rid()]
	var floor_ := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a,a-UP*3.2,MASK,skip))
	if floor_.is_empty() or floor_.normal.y<0.55:
		return false
	var actor := Walker.new()
	var point := actor.fit(self,floor_.position+UP*0.41,skip)
	if not point.is_finite() or not Slots.enough(self) or not Supply.Stock.take(live):
		actor.free()
		return false
	actor.assemble(self,live,point,flat_aim(),guard_id)
	actor.stored = float(cfg.initial_k)
	walkers.append(actor)
	note("charged_prop",actor.origin_id)
	cue("brand_clang",point)
	return true


func tick_images(dt: float) -> void:
	if opening:
		spent = true
		opening = false
		if not pending.is_empty() and _deploy(pending.front()):
			if pending.size()>1 and not _wire(pending[1]).is_empty():
				_deploy(pending[1])
			funnel = Funnel.new()
			funnel.bind(self)
		else:
			note("lost")
		pending.clear()
		previous.clear()
	for i in range(walkers.size()-1,-1,-1):
		var actor: Walker = walkers[i]
		if not is_instance_valid(actor) or actor.dead:
			walkers.remove_at(i)
			continue
		actor.step(dt)
	if walkers.is_empty() and is_instance_valid(funnel):
		_disconnect()


func electrodes() -> Array:
	var list := []
	for actor: Walker in walkers:
		if not is_instance_valid(actor) or actor.dead or not is_instance_valid(actor.pilot) or not actor.pilot.alive:
			continue
		list.append({"at":actor.global_position,"r":Tuning.f("lightning.chain_range_m"),"body":actor})
	return list


func strikes_stone(_p: SolidPieces.Piece) -> bool:
	return false


func ground_link(e: Dictionary,a: Vector3,at: Vector3) -> void:
	if retired or not is_instance_valid(e.body) or e.body.dead or not e.body._clear(at):
		return
	e.body.feed()
	if arcs.size()<24:
		arcs.append({"a":a,"b":at,"born":age})
		arcs.append({"a":at,"b":e.body.global_position,"born":age})
	note("absorbed",e.body.origin_id)


func try_pin(_body: Walker,_f: Fighter) -> bool:
	return false


func smash(body: Walker,f: Fighter,p: VoxelPart) -> bool:
	if retired or not is_instance_valid(body.pilot) or not body._enemy(f) or not is_instance_valid(p) or p.fighter!=f or p.severed or p.missing or fuel_soaked(f) or not is_instance_valid(HitQueue.current):
		return false
	var id := f.get_instance_id()
	var power := minf(body.stored,Tuning.f("combo.lt_anim.store_max"))
	var j := minf(left_for(f),budget*float(cfg.fight_k)*body.weight*(1.0+power))
	if j<=0.06:
		return false
	var h := HitEvent.new()
	h.caster_id = body.pilot.slot
	h.school = "lightning"
	h.spell_name = spec.name
	h.kind = "blunt"
	h.point = p.global_position if f is Creature else _comes_in(p,p.global_position,body.axis)
	h.normal = -body.axis
	h.mass_kg = maxf(0.09,body.kg)
	h.velocity = body.axis*j/h.mass_kg
	h.charge_e = float(cfg.charge)*power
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
		pay_off(f,body.axis,float(cfg.kick_mps)*body.weight,Ink.pay(false),"lightning")
	struck[id] = true
	body.stored = 0.0
	note("discharge",power)
	note("pressure",id)
	cue("fuse_spit",p.global_position)
	return true


func felt(school: String,at: Vector3,r: float,energy: float,origin: Vector3) -> void:
	if retired:
		return
	if school=="earth":
		super(school,at,r,energy,origin)
	if school not in ["earth","necromancy"]:
		return
	for actor: Walker in walkers:
		if is_instance_valid(actor) and not actor.dead and at.distance_to(actor.global_position)<=r+0.41 and actor._clear(at):
			# An unowned area effect supplies no new pilot.
			actor.retire()
			note("grounded" if school=="earth" else "unbound",actor.origin_id)


func lingering() -> bool:
	return not walkers.is_empty()


func _disconnect() -> void:
	if is_instance_valid(funnel):
		if is_instance_valid(court) and is_instance_valid(court.solid):
			court.solid.blade_walls.erase(funnel)
		funnel.queue_free()
	funnel = null


func end_images() -> void:
	_disconnect()
	for actor: Walker in walkers:
		if is_instance_valid(actor):
			actor.retire()
	walkers.clear()
	pending.clear()


func _exit_tree() -> void:
	if not retired:
		retire()
	super()


func paint(out: Array) -> void:
	var inlay_path: Dictionary = jet if held>=0.0 else {}
	InlayTrace.filigree(self,out,_inlay_edges,inlay_path,Color("45bdd9"),Color("fff9bd"),4)
	super(out)
	for actor: Walker in walkers:
		if is_instance_valid(actor) and not actor.dead:
			actor.paint(out,0.0 if quiet else age)
