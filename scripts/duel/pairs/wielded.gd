extends "res://scripts/duel/pairs/pale_guard.gd"
## A walker and a weapon are two different things. The walker pays
## with a real remnant. The weapon pays with one visible object.
const Club := preload("res://scripts/duel/pairs/woken_club.gd")
const Stock := preload("res://scripts/duel/pairs/prop_stock.gd")
var weapon: Club
var offered := false
var delivery := {}
var arm_at := INF
var answer := 0
var incoming: SolidPieces.Piece


func start() -> void:
	if spec.form=="imbue":
		court.solid.contacted.connect(_catch_piece)
	super()
	rig_role = Anatomy.Role.WRESTLER
	tint = Club.COPPER
	jet_ivory_light = 0.54


func release_look() -> Dictionary:
	return {"chunks":[Fingers.IVORY,Club.COPPER,Club.OAK],"sparks":[Club.COPPER,Club.GOLD],"light":Club.COPPER,"n":12}


func _nearest_guard(at: Vector3) -> Guard:
	var best := float(cfg.grasp_m)
	var chosen: Guard
	for child: Node in court.get_children():
		var g := child as Guard
		if g==null or g.dead or g.is_queued_for_deletion() or g.get_meta(&"raised_by",0)!=source.get_instance_id() or g.has_meta(&"armed_club"):
			continue
		var d := g.global_position.distance_to(at)
		if d<best and g.clear_to(at+UP*0.31):
			best = d
			chosen = g
	return chosen


func _arm(g: Guard,at: Vector3,exact: Breakable=null) -> void:
	if retired or offered or not at.is_finite() or not is_instance_valid(g) or g.has_meta(&"armed_club") or g.dead:
		return
	if not _space_for_bone():
		note("full")
		return
	var hand := g.global_position+UP*0.91
	var probe := at if exact!=null else hand
	var item := Stock.nearest(court,probe,false)
	if item.is_empty() or (exact!=null and item.body!=exact) or item.body.has_meta(&"ord_woken_prop") or item.at.distance_to(hand)>float(cfg.grasp_m):
		note("empty_hands")
		return
	var ignore: Array[RID] = [item.body.get_rid(),g.get_rid()]
	var world := get_world_3d().direct_space_state
	if not world.intersect_ray(PhysicsRayQueryParameters3D.create(hand,item.at,MASK,ignore)).is_empty():
		return
	var tool := Club.new()
	var pos := tool.fit(self,item.at,ignore)
	if not pos.is_finite() or not Stock.take(item):
		tool.free()
		return
	offered = true
	weapon = tool
	weapon.wake(self,item,pos)
	weapon.carry_by(g)
	note("original_mass",weapon.kg)


func rouse(at: Vector3,foe_: Fighter = null) -> Guard:
	if spent>0 or spec.form=="imbue":
		return null
	var body := super(at,foe_)
	if body!=null:
		if delivery.is_empty():
			_arm(body,at)
		else:
			_arm(body,delivery.at,delivery.object)
	return body


func _wake_at(at: Vector3,f: Fighter=null,exact: Breakable=null) -> void:
	if retired or not at.is_finite() or offered:
		return
	var g := _nearest_guard(at)
	if g==null:
		if is_instance_valid(exact):
			delivery = {"object":exact,"at":at}
		g = rouse(at,f)
		delivery.clear()
	if g!=null and not offered:
		_arm(g,at,exact)


func on_surface(hit: Dictionary,_k: float) -> void:
	if not hit.has("at") or not hit.at.is_finite():
		return
	var at: Vector3 = hit.at+hit.normal*0.07
	var object := SolidPieces.breakable_of(hit.get("collider"))
	_wake_at(at,null,object)


func setup_site(q: Dictionary) -> void:
	if spec.form in ["wall","nova","rune","raise"] and not told.has("ward"):
		_wake_at(q.at)


func _answer_bone(f: Fighter,_p: VoxelPart,at: Vector3) -> void:
	if spec.form=="imbue":
		if not offered and _space_for_bone():
			_offer_from_impact(f,at)
	elif spec.form!="nova":
		_wake_at(at,f)


func _catch_piece(p: SolidPieces.Piece,hit: Dictionary) -> void:
	if retired or incoming!=null or p.ward_hit or p.energy or p.cast==cast_id or not hit.get("first",false):
		return
	if hit.get("fighter")==source and is_instance_valid(p.caster) and _live_foe(p.caster):
		incoming = p


func _offer_from_impact(f: Fighter,at: Vector3) -> void:
	# Give priority to the actual spent weapon. Embedded shards stay
	# attached. A nearby prop is the substitute on an unarmed grab.
	if incoming!=null and incoming.caster==f and incoming in court.solid.pieces and incoming.state in [SolidPieces.REST,SolidPieces.LOOSE] and not incoming.has_meta(&"ord_scavenged"):
		var hand := source.torso.global_position+flat_aim().cross(UP)*0.63
		var ready := Club.new()
		var actor_exclusions: Array[RID] = []
		var point := ready.fit(self,hand,actor_exclusions)
		if point.is_finite() and incoming.pos.distance_to(hand)<=float(cfg.grasp_m) and sees(hand,incoming.pos):
			var mass := incoming.mass_kg
			var scale_ := clampf(sqrt(mass/float(Tuning.value("combo.animation").weight_kg)),0.21,1.0)
			incoming.state = SolidPieces.GONE
			weapon = ready
			offered = true
			weapon.wake(self,{"id":incoming.id,"kg":mass,"k":scale_,"kind":incoming.mat},point)
			weapon.drop(f)
			note("caught",incoming.id)
			return
		ready.free()
	var item := Stock.nearest(court,at,false)
	if item.is_empty() or item.body.has_meta(&"ord_woken_prop") or float(item.d)>float(cfg.grasp_m):
		return
	var ignore: Array[RID] = [item.body.get_rid()]
	var tool := Club.new()
	var pos := tool.fit(self,item.at,ignore)
	if not pos.is_finite() or not Stock.take(item):
		tool.free()
		return
	offered = true
	weapon = tool
	weapon.wake(self,item,pos)
	weapon.drop(f)
	note("glove",f.get_instance_id())


func _beat_guard(body: Guard,dt: float) -> void:
	if body.used_hand or Fingers.buried(self,body.global_position):
		if not body.used_hand:
			body.retire()
		return
	var f := choose(body)
	if f==null:
		return
	var at := collar(body,f)
	if not at.is_finite():
		return
	var armed := is_instance_valid(weapon) and not weapon.dead and weapon.keeper==body
	var distance := float(cfg.swing_m) if armed else float(cfg.claw_m)
	if not body.pursue(at,dt,float(cfg.step_mps),distance):
		arm_at = INF
		return
	if armed and not weapon.lifted:
		return
	if arm_at==INF or answer!=f.get_instance_id():
		arm_at = age+float(cfg.wind_s)
		answer = f.get_instance_id()
		body.curl = 0.63
		return
	if age<arm_at:
		return
	body.used_hand = true
	body.fist = 1.0
	body.curl = 0.0
	if armed:
		weapon.swing_at(f,at)
	else:
		rake(body,f,at)


func cut_loose(body: Guard) -> void:
	if is_instance_valid(weapon) and weapon.keeper==body and not retired:
		weapon.drop(body.quarry if is_instance_valid(body.quarry) else null)
	super(body)


func _maintain(dt: float) -> void:
	if not is_instance_valid(weapon) or weapon.dead:
		return
	weapon.step(dt)
	if weapon.dead or weapon.loose:
		return
	# A guard from a prior cast still owns its ordinary action. This
	# cast can lend it one additional, independently paid weapon arc.
	if weapon.keeper not in guards and weapon.lifted and not weapon.latched:
		var f := weapon._find()
		if f!=null and weapon.global_position.distance_to(f.torso.global_position)<float(cfg.swing_m):
			weapon.swing_at(f,f.torso.global_position)


func felt(school: String,at: Vector3,r: float,energy: float,origin: Vector3) -> void:
	if retired:
		return
	if school=="necromancy" and is_instance_valid(weapon) and not weapon.dead and weapon.global_position.distance_to(at)<=r+0.21:
		note("unbound",weapon.origin_id)
		weapon.retire()
	elif school=="life":
		_cancel_receipts(at,r)
	super(school,at,r,energy,origin)


func extra() -> bool:
	return (is_instance_valid(weapon) and not weapon.dead) or super()


func _leave() -> void:
	if is_instance_valid(weapon):
		weapon.retire()
	delivery.clear()
	super()


func _decorate(out: Array,body: Guard,hands: PackedVector3Array) -> void:
	for wrist: Vector3 in hands:
		out.append(VoxelShape.cube(wrist,0.12,Club.COPPER,1.07))
		if is_instance_valid(weapon) and not weapon.dead and weapon.keeper==body:
			if not weapon.handle.is_finite() or wrist.distance_to(weapon.global_position)<weapon.handle.distance_to(weapon.global_position):
				weapon.handle = wrist


func _extras(out: Array) -> void:
	if is_instance_valid(weapon) and not weapon.dead:
		weapon.paint(out,0.0 if quiet else age)
		weapon.handle = Vector3.INF


func _site_art(out: Array,a: Vector3,r: float,t: float,primed: bool) -> void:
	var axis := flat_aim()
	var side := axis.cross(UP)
	var k := 0.19 if primed else 0.83
	for i in 5:
		var step := side*(i-2)*minf(r*0.24,0.419)
		var foot := a+step+UP*0.072
		var wrist := foot+UP*k*(0.81+0.22*sin(t*7.0+i))+axis*0.13
		Anatomy.bone(out,foot,wrist,0.061)
		Fingers.hand(out,wrist,UP,axis,k+0.21,0.57)
		out.append(VoxelShape.cube(wrist+UP*k*0.121,0.127,Club.COPPER,0.89))
	if not primed:
		Jaw.draw(out,a+UP*1.13,axis,0.71,0.62,0.46+0.38*sin(t*10),Club.GOLD)
