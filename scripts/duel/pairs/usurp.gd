extends "res://scripts/duel/pairs/bench_drive.gd"
## A single real carrier flies the line. Only an enemy's active prop
## can change hands. A guard spends an independent, cold remnant.
const Club := preload("res://scripts/duel/pairs/woken_club.gd")
const Hand := preload("res://scripts/duel/pairs/bone_hands.gd")
const Guard := preload("res://scripts/duel/pairs/marrow_guard.gd")
const Rig := preload("res://scripts/duel/pairs/rib_walker_art.gd")
# Child nodes can expire between ticks. Check validity before any typed conversion.
var tools := []
var guards := []
var transfers := {}
var turns := []
var seized := false
var checked_at := 0.0
var births := 0
var fired_at_body := false


func start() -> void:
	if spec.form=="raise" and not Club.Slot.enough(self):
		note("full")
		return
	court.solid.contacted.connect(_on_piece)
	super()
	little = false


func release_look() -> Dictionary:
	return {"chunks":[OAK,Hand.IVORY,BRASS],"sparks":[Club.MOSS,STAR],"light":Club.MOSS,"n":13}


func burst() -> void:
	_turn(source.torso.global_position,float(cfg.burst_m))
	_charge(ev.tip,ev.aim_dir,0.87)


func nova() -> void:
	_turn(source.torso.global_position,float(cfg.nova_m))
	super()


func _arrive(p: SolidPieces.Piece,hit: Dictionary,k: float,native: float) -> void:
	if retired or seized:
		return
	fired_at_body = is_instance_valid(hit.get("fighter"))
	super(p,hit,k,native)
	fired_at_body = false


func _break(at: Vector3,way: Vector3) -> void:
	super(at,way)
	if fired_at_body or spec.form not in ["bolt","beam","raise","burst"]:
		return
	var point := at+way*0.091
	_turn(point,float(cfg.seize_m))
	_rise(point)


func _bench_landed(h: HitEvent,f: Fighter,p: VoxelPart,res: Dictionary) -> void:
	if not f is Creature and float(res.get("dmg",0.0))<=0.0:
		_bench_contacts.waiting.erase(h)
		return
	super(h,f,p,res)


func on_arrival(f: Fighter,_p: VoxelPart,at: Vector3,_d: Vector3,_k: float) -> void:
	if seized:
		return
	note("receipt",f.get_instance_id())
	_turn(at,float(cfg.seize_m))
	_rise(at)


func _points() -> Array:
	return [] if seized else super()


func _hostile(f: Fighter) -> bool:
	if not is_instance_valid(f) or f==source or not home.can_hit(f) or not is_instance_valid(f.torso):
		return false
	if f is Creature:
		return int(f.memory.get("summoner",-1))!=source.slot
	return not friend(f)


func _turn(at: Vector3,radius: float) -> void:
	if retired or seized or not at.is_finite() or not is_instance_valid(source) or not source.alive:
		return
	for other: Node in home._alive():
		if other==self or other.retired or other.spec.subject!="animation" or not _hostile(other.source) or not ("prop" in other) or other.prop.is_empty():
			continue
		if not Club.Slot.enough(self) or transfers.size()>=Tuning.i("duel.max_summons"):
			note("full")
			return
		var enemy: Fighter = other.source
		var key := other.get_instance_id()
		if transfers.has(key):
			continue
		var points: Array = []
		var stock: Dictionary = other.prop
		var original := false
		var ignore: Array[RID] = []
		if is_instance_valid(gate):
			ignore.append(gate.get_rid())
		if other.has_method("_ready_prop") and other._ready_prop():
			original = true
			points.append(stock.at)
			ignore.append(stock.body.get_rid())
		elif other.has_method("_points") and stock.has("id"):
			points = other._points()
			if is_instance_valid(other.gate):
				ignore.append(other.gate.get_rid())
		else:
			continue
		var item := stock.duplicate()
		var point := Vector3.INF
		for pos: Vector3 in points:
			if not pos.is_finite() or at.distance_to(pos)>radius:
				continue
			var ray := PhysicsRayQueryParameters3D.create(at,pos,MASK,ignore)
			if at.distance_to(pos)>0.03 and not get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
				continue
			point = pos
			break
		if not point.is_finite():
			continue
		var tool := Club.new()
		var free_at := tool.fit(self,point+UP*0.23,ignore)
		if not free_at.is_finite():
			tool.free()
			continue
		if original:
			var uid: int = stock.body.get_instance_id()
			if not other._spend():
				tool.free()
				continue
			item.erase("body")
			item["id"] = uid
		other.note("seized",point)
		if other.has_method("lose_carrier"):
			other.lose_carrier()
		else:
			other.retire()
		transfers[key] = item.id
		tool.wake(self,item,free_at)
		tools.append(tool)
		tool.drop(enemy)
		turns.append({"at":free_at,"born":age})
		cue("hand_close",point)
		note("turned",item.id)


func lose_carrier() -> void:
	if seized:
		return
	seized = true
	_free_post()
	_remove_wall()
	base = Vector3.INF
	for p: SolidPieces.Piece in thrown:
		if p.in_flight():
			p.state = SolidPieces.GONE
	wake.clear()
	trap.clear()
	backs.clear()
	thread.clear()
	held = -1.0
	coat = 0.0


func _rise(at: Vector3) -> void:
	if not at.is_finite() or not is_instance_valid(source) or not source.alive or births>=Tuning.i("duel.max_summons"):
		return
	if not Club.Slot.enough(self):
		note("full")
		return
	var item := Hand.nearest(self,at,float(cfg.bone_m))
	if item.is_empty():
		note("bare")
		return
	var g := Guard.new()
	var d := flat_aim()
	var side := d.cross(UP)
	for delta: Vector3 in [Vector3.ZERO,-d*0.94,side*0.96,-side*0.96,d*0.93]:
		var spot := ground(at+delta)
		if not spot.is_finite() or not g.can_stand(self,spot) or not sees(at+UP*0.07,spot+UP*0.63) or not sees(item.at+UP*0.06,spot+UP*0.67):
			continue
		if not Hand.spend(item):
			break
		g.wake(self,spot,d,item.at,Tuning.f("necromancy.skeleton_J")*Tuning.f("combo.payload_share"))
		guards.append(g)
		births += 1
		if duel==null:
			home.room.d.projectiles.register_summon(g)
		note("risen",g.get_instance_id())
		cue("bone_click",spot)
		return
	g.free()


func dismiss(g: Guard) -> void:
	guards.erase(g)
	if not retired:
		cue("bone_crack",g.global_position+UP)
		note("crumbled",g.get_instance_id())


func _on_piece(p: SolidPieces.Piece,hit: Dictionary) -> void:
	if retired or p.cast==cast_id or p.ward_hit or not hit.get("first",false) or hit.get("collider") not in guards:
		return
	var g: Guard = hit.collider
	g.hp -= maxf(float(hit.get("J",0.0)),p.mass_kg*float(hit.get("speed",0.0)))
	if g.hp<=0.0 or p.school=="life":
		g.retire()


func _claw(g: Guard,dt: float) -> void:
	if not g.step(dt) or g.used_hand:
		return
	var foe: Fighter
	var best := float(cfg.seek_m)
	for f: Fighter in others():
		if not _hostile(f) or DuelDodge.passing(f) or not g.clear_to(f.torso.global_position):
			continue
		var gap := g.global_position.distance_to(f.torso.global_position)
		if gap<best:
			best = gap
			foe = f
	if foe==null:
		return
	var p := brushes(foe,g.global_position+UP,float(cfg.seek_m)) if foe is Creature else foe.torso
	if not is_instance_valid(p) or p.missing or p.severed:
		return
	var pt := p.to_global(p.to_local(g.global_position+UP).clamp(-p.half_ext,p.half_ext))
	if not g.pursue(pt,dt,float(cfg.step_mps),float(cfg.claw_m)):
		return
	g.used_hand = true
	g.fist = 1.0
	if warded(foe,g.face,pt,"necromancy"):
		return
	# This attack cannot purchase further raises.
	var h := blow(foe,p,pt,g.face,budget*0.21,"animation")
	if h==null:
		return
	h.set_meta(&"bone_safe",true)
	h.set_meta(&"school_trial",true)
	eats(h,0.036)
	pay_off(foe,g.face,1.02/maxf(0.1,Tuning.f("knockback.gain_hit")),Rig.print_of(),"necromancy")
	note("clawed",foe.get_instance_id())


func _body(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,k: float) -> void:
	super(f,p,at,d,k)
	for h: HitEvent in _bench_contacts.waiting.keys():
		var q: Dictionary = _bench_contacts.waiting[h]
		if q.f==f:
			q.until = minf(float(q.until),age+float(cfg.receipt_s))


func tick_extra(dt: float) -> void:
	if not seized and is_instance_valid(gate) and age>=checked_at:
		checked_at = age+0.036
		var across := flat_aim().cross(UP)
		for i in range(-2,3):
			_turn(gate.global_position+UP*0.97+across*i*float(cfg.wall_half_m)*0.42,0.72)
	for g: Variant in guards.duplicate():
		if not is_instance_valid(g) or g.is_queued_for_deletion():
			guards.erase(g)
		else:
			_claw(g,dt)
	for tool: Variant in tools.duplicate():
		if not is_instance_valid(tool) or tool.dead:
			tools.erase(tool)
		else:
			tool.step(dt)
	while not turns.is_empty() and age-float(turns[0].born)>0.41:
		turns.pop_front()


func felt(school: String,at: Vector3,r: float,_energy: float,_from: Vector3) -> void:
	if retired:
		return
	if school=="life":
		for g: Variant in guards.duplicate():
			if is_instance_valid(g) and g.gap(at)<=r:
				g.retire()
				note("dust")
		for h: HitEvent in _bench_contacts.waiting.keys():
			var q: Dictionary = _bench_contacts.waiting[h]
			if is_instance_valid(q.p) and q.at.distance_to(at)<=r:
				_bench_contacts.waiting.erase(h)
	elif school=="necromancy":
		for tool: Variant in tools.duplicate():
			if is_instance_valid(tool) and tool.global_position.distance_to(at)<r+0.19:
				tool.retire()
		for point: Vector3 in _points():
			if point.distance_to(at)<=r+0.35:
				lose_carrier()
				note("seized",point)
				return


func ongoing() -> bool:
	return not guards.is_empty() or not tools.is_empty() or not turns.is_empty()


func finish_extra() -> void:
	for tool: Variant in tools.duplicate():
		if is_instance_valid(tool):
			tool.retire()
	for g: Variant in guards.duplicate():
		if is_instance_valid(g):
			g.pair = null
			g.retire()
	tools.clear()
	guards.clear()
	turns.clear()


func detail(out: Array) -> void:
	var t := 0.0 if rest else age
	for g: Variant in guards:
		if is_instance_valid(g) and not g.dead:
			var palms: Variant = g.pose(out,t,Rig.Role.REAPER)
			for pt: Vector3 in palms:
				out.append(VoxelShape.cube(pt,0.106,Club.MOSS,1.23))
	for tool: Variant in tools:
		if is_instance_valid(tool):
			tool.paint(out,t)
	for q: Dictionary in turns:
		var u := smoothstep(0.0,0.41,age-float(q.born))
		for i in 9:
			var d := flat_aim().rotated(UP,TAU*i/9.0)
			var at: Vector3 = q.at+d*(0.19+0.58*u)+UP*(0.51-u*u+sin(i*1.37)*0.21)
			Rig.bone(out,at,at+UP*0.14,0.065,Club.MOSS)
			out.append(VoxelShape.cube(at,0.094,Club.MOSS,0.91))
