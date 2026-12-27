extends "res://scripts/duel/pairs/pair_forms.gd"
## Shadow then Fire. A dark wick burns on real cloth, skin or timber.
## It cannot hide someone else's normal flame or count as a lamp.
const Wisp := preload("res://scripts/duel/pairs/shadow_wisp.gd")
const Art := preload("res://scripts/duel/pairs/lightless_art.gd")
var look := {"bright":false,"haze":false}
var jet := {}
var plume := {}
var posts := []
var marks := []
var wood := []
var _touched := {}
var _answer := {}
var _check := 0.0
var _scan := 0.0
var _beam_tick := 0.0


func release_look() -> Dictionary:
	return {"chunks": Art.INK, "sparks": [], "light": Color.BLACK, "n": 13}


func bolt() -> void:
	var p := throw_body("shadow",budget,_land,Art.wisp.bind(look),ev.tip,ev.aim_dir,float(cfg.strike_mps))
	if p != null:
		Wisp.launch(self,p)


func _land(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if retired or not hit.get("first",false) or hit.get("curtain",false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit or hit.get("ward",false):
		note("ward")
		return
	if hit.get("fighter") != null:
		_catch(hit.fighter,hit.part,hit.at,hit.dir)
	else:
		_timber(SolidPieces.breakable_of(hit.get("collider")),hit.at)
		splash(hit.at,hit.normal,13,1.91,0.058,Art.INK,0.0)
		note("cover",hit.at)


func burst() -> void:
	# A single moving puff opens just short of the first obstacle.
	var from := ev.tip
	var end := from + flat_aim() * float(cfg.puff_ahead_m)
	var ray := PhysicsRayQueryParameters3D.create(from,end,MASK)
	var h := get_world_3d().direct_space_state.intersect_ray(ray)
	if not h.is_empty():
		end = h.position + h.normal * 0.11
	plume = {"at":end,"nova":false,"r":0.0,"end":float(cfg.puff_s)}
	cue("mud_out",from)


func nova() -> void:
	plume = {"at":feet_point() + UP * 0.51,"nova":true,"r":0.0,"end":float(cfg.ring_s)}
	cue("mud_out",ev.tip)


func _sweep() -> void:
	var end := float(plume.end)
	var at: Vector3 = plume.at
	var radius := float(cfg.ring_m if plume.nova else cfg.puff_m)
	var u := clampf(age / maxf(0.01,end),0.0,1.0)
	var prev := float(plume.r)
	var r := radius * (1.0 - pow(1.0 - u,1.52))
	plume.r = r
	for row_: Array in near(at,r + 0.22):
		var f: Fighter = row_[0]
		if struck.has(f.get_instance_id()) or (plume.nova and float(row_[1]) < prev - 0.42):
			continue
		var p: VoxelPart = row_[2]
		if not plume.nova and (p.global_position - ev.tip).dot(flat_aim()) < -0.09:
			continue
		_catch(f,p,p.global_position,at.direction_to(p.global_position) if plume.nova else flat_aim())
	if age >= _scan or u >= 1.0:
		_scan = age + float(cfg.fuel_tick_s)
		_fuel(at,r)
	if u >= 1.0:
		plume.clear()


func beam() -> void:
	super()
	cue("mud_out",ev.tip)


func _ray(dt: float) -> void:
	jet = stream(dt)
	if jet.is_empty() or age < _beam_tick:
		return
	_beam_tick = age + float(cfg.beam_tick_s)
	if jet.hit.get("fighter") != null:
		_catch(jet.hit.fighter,jet.hit.part,jet.to,jet.dir)
	elif jet.hit.has("collider"):
		_timber(SolidPieces.breakable_of(jet.hit.collider),jet.to)


func wall() -> void:
	for at: Vector3 in row(int(cfg.wall_n),float(cfg.wall_half_m)):
		_post(at,float(cfg.curtain_m),float(cfg.curtain_h),false)


func raise() -> void:
	var at := spot_ahead()
	if at.is_finite():
		_post(at,float(cfg.spire_m),float(cfg.spire_h),true)


func _post(at: Vector3,r: float,h: float,tall: bool) -> void:
	if posts.is_empty():
		cue("wildfire_catch",at)
		lasting = true
	posts.append({"at":at,"r":r,"h":h,"spire":tall,"lit":-1.0,"sid":posts.size(),"end":age + float(cfg.life_s)})


func _cross() -> void:
	var burn := age >= _scan
	if burn:
		_scan = age + float(cfg.fuel_tick_s)
	for e: Dictionary in posts.duplicate():
		if age > e.end:
			posts.erase(e)
			continue
		var core: Vector3 = e.at + UP * 0.89
		if burn:
			_fuel(core,float(e.r))
		for f: Fighter in others():
			if struck.has(f.get_instance_id()) or flat_gap(f,e.at) > float(e.r):
				continue
			var p := brushes(f,core,float(e.r) + 0.67) if f is Creature else f.torso
			if p == null or absf(p.global_position.y - e.at.y) > float(e.h) or not sees(core,p.global_position):
				continue
			_catch(f,p,p.global_position,core.direction_to(p.global_position) if e.spire else flat_aim())


func rune() -> void:
	var at := spot_ahead()
	if at.is_finite():
		set_trap(at,float(cfg.rune_m))
		cue("rune_carve",at)


func imbue() -> void:
	set_coat(_shed)


func _shed(h: HitEvent, p: VoxelPart) -> void:
	coat = 0.0
	_answer = coat_hit(h, p.global_position)
	note("shed")


func _retaliate() -> void:
	if coat > 0.0 and is_instance_valid(source.grabbed_by) and source.grabbed_by is Fighter:
		coat = 0.0
		_answer = {"slot":source.grabbed_by.slot, "beast": source.grabbed_by.get_instance_id() if source.grabbed_by is Creature else 0,"at":source.torso.global_position}
		note("shed")
	if _answer.is_empty():
		return
	for row_: Array in near(_answer.at,float(cfg.catch_m)):
		var f: Fighter = row_[0]
		if not coat_from(f, _answer):
			continue
		var p := brushes(f,_answer.at,float(cfg.catch_m))
		if p != null:
			var at: Vector3 = _answer.at
			_catch(f,p,p.global_position,at.direction_to(p.global_position))
		break
	_answer.clear()


func _heat() -> float:
	return Tuning.f("combo.payload_share") * spec.power


func _catch(f: Fighter, p: VoxelPart, at: Vector3, dir: Vector3) -> void:
	if not home.can_hit(f) or not is_instance_valid(p) or p.severed or p.missing or DuelDodge.passing(f):
		return
	var way := dir.normalized() if not dir.is_zero_approx() else flat_aim()
	if struck.has(f.get_instance_id()) or warded(f,way,at,"shadow"):
		return
	var h := blow(f,p,at,way,budget * float(cfg.hit_k),"shadow","blunt")
	if h == null:
		return
	h.set_meta(&"bone_safe",true)
	h.set_meta(&"school_trial",true)
	eats(h,float(cfg.pit_m))
	var flat := way.slide(UP).normalized()
	var push := maxf(Tuning.f("shadow.impact_floor"),float(cfg.push_mps) * minf(1.0,sqrt(spec.power)))
	pay_off(f,flat if not flat.is_zero_approx() else flat_aim(),push / maxf(0.1,Tuning.f("knockback.gain_hit")),Art.dust(),"shadow")
	if is_instance_valid(Matter.current) and float(Matter.current.read(p).wet) >= Tuning.f("matter.douse_wet"):
		Matter.current.add_part(p,"wet",-minf(0.26,_heat()))
		note("damp",p)
		cue("steam_hiss",h.point)
		return
	# Set the real contact alight, before the hole underneath it opens.
	# Wet cloth soaks up heat. No second strike when it burns through.
	var cloth := not f is Creature and ClothLayer.ignite(f,p,h.point,_heat(),true)
	if not cloth:
		Fire.add_spot(p,"fire",minf(float(cfg.skin_cap_s),_heat() * float(cfg.skin_s)),h.point,true)
	marks.append({"p":p,"f":f,"spots":[],"lit":-1.0,"at":h.point})
	_track(marks.back())
	if not marks.back().spots.is_empty():
		note("black",p)
		cue("wildfire_catch",h.point)
	else:
		note("damp",p)


func _track(e: Dictionary) -> void:
	# The flame travels with the live material, not a timer at impact.
	# A neighbour's ordinary fire never becomes dark by association.
	e.spots.clear()
	if not home.can_hit(e.f):
		return
	for p: VoxelPart in e.f.parts:
		if not is_instance_valid(p) or p.missing or p.severed:
			continue
		for s: Dictionary in p.spots:
			if s.kind == "fire" and s.t > 0.0 and s.get("lightless",false):
				e.spots.append({"part":p,"node":p,"offset":s.lp})
	if not e.f is Creature and ClothLayer.on():
		for surf: ClothSurface in ClothLayer.surfaces_of(e.f):
			if not surf.live() or surf.p.missing or surf.p.severed:
				continue
			for front: Dictionary in surf.fronts:
				if front.t_left > 0.0 and front.get("lightless",false):
					e.spots.append({"part":surf.p,"node":surf.mi if surf.hat != null else surf.p,"offset":front.c})


func _fuel(at: Vector3, r: float) -> void:
	for b: Breakable in Breakable.all:
		if not is_instance_valid(b) or b.broken or not b.is_inside_tree() or b.kind not in ["wood","paper","straw","cloth"] or _touched.has(b.pid):
			continue
		if b.get_world_3d() != get_world_3d() or at.distance_to(b.global_position) > r + 6.5:
			continue
		var box := Growth.box_of(b)
		var pin := at.clamp(box.position,box.end)
		if pin.distance_to(at) > r:
			continue
		var ray := PhysicsRayQueryParameters3D.create(at,box.get_center(),MASK)
		var h := get_world_3d().direct_space_state.intersect_ray(ray)
		if not h.is_empty() and SolidPieces.breakable_of(h.get("collider")) == b and at.distance_to(h.position) <= r + 0.1:
			_timber(b,h.position)


func _timber(b: Breakable, at: Vector3) -> void:
	if not is_instance_valid(b) or b.broken or not is_instance_valid(Matter.current) or _touched.has(b.pid):
		return
	_touched[b.pid] = true
	var matter := Matter.current
	matter.surface.contact(matter,b,at,_heat(),0.0,true)
	var fire: Dictionary = matter.surface.fires.get(b.pid,{})
	if fire.get("lightless",false):
		wood.append({"body":b,"at":at,"id":b.pid,"lit":-1.0})
		note("wood",b)
		cue("wildfire_catch",at)


func felt(school: String, at: Vector3, r: float, _energy: float, from: Vector3) -> void:
	if school != "light" or retired:
		return
	Wisp.bend(self,look,at,r,from)
	for e: Dictionary in marks + posts + wood:
		var point: Vector3 = e.p.global_position if e.has("p") and is_instance_valid(e.p) else e.at
		if at.distance_to(point) <= r + 0.37 and sees(at,point):
			e.lit = age + float(cfg.reveal_s)
			note("visible")


func water(at: Vector3,r: float) -> void:
	for e: Dictionary in marks:
		for q: Dictionary in e.spots:
			if is_instance_valid(q.part) and is_instance_valid(q.node):
				var p: Vector3 = q.node.to_global(q.offset)
				if p.distance_to(at) <= r and sees(at + UP * 0.07,p):
					Matter.douse_part(q.part)
					note("doused")
	for e: Dictionary in wood:
		if at.distance_to(e.at) <= r and is_instance_valid(e.body) and is_instance_valid(Matter.current):
			Matter.current.contact_prop(e.body,e.at,"water")
			note("doused")
	for e: Dictionary in posts.duplicate():
		if at.distance_to(e.at + UP * 0.71) <= r + 0.51:
			posts.erase(e)
			note("gap",e.at)
	if not trap.is_empty() and at.distance_to(trap.at) <= r:
		trap.clear()
		note("doused")
	if coat > 0.0 and at.distance_to(source.torso.global_position) < r + 0.52:
		coat = 0.0
		note("doused")


func cold(_at: Vector3,_r: float) -> void:
	pass


func hazard(at: Vector3) -> Vector3:
	if not trap.is_empty() and near_flat(trap.at,at,float(trap.r)):
		return trap.at
	for e: Dictionary in posts:
		if near_flat(e.at,at,float(e.r)):
			return e.at
	return Vector3.INF


func work(dt: float) -> void:
	if retired:
		return
	Wisp.travel(self,look)
	for p: SolidPieces.Piece in thrown:
		if p.ward_hit and not told.has("ward"):
			note("ward")
	if coat > 0.0 or not _answer.is_empty():
		_retaliate()
	if not trap.is_empty():
		var f := sprung(true)
		if f != null:
			var p := leg(f)
			if p != null and sees(trap.at + UP * 0.12,p.global_position):
				_catch(f,p,p.global_position,(flat_aim() + UP * 0.31).normalized())
			trap.clear()
	if not plume.is_empty():
		_sweep()
	_ray(dt)
	if age >= _check:
		_check = age + float(cfg.scan_s)
		if not posts.is_empty():
			_cross()
		for e: Dictionary in marks.duplicate():
			_track(e)
			if e.spots.is_empty():
				marks.erase(e)
				note("out")
		for e: Dictionary in wood.duplicate():
			if not is_instance_valid(Matter.current) or not is_instance_valid(e.body) or e.body.broken or not Matter.current.surface.fires.get(e.id,{}).get("lightless",false):
				wood.erase(e)


func busy() -> bool:
	return not marks.is_empty() or not posts.is_empty() or not wood.is_empty() or not plume.is_empty() or not _answer.is_empty()


func retire() -> void:
	super()
	for p: SolidPieces.Piece in thrown:
		if p.in_flight():
			p.state = SolidPieces.GONE
	posts.clear()
	marks.clear()
	wood.clear()
	plume.clear()
	jet.clear()
	_answer.clear()
	held = -1.0
	coat = 0.0
	trap.clear()


func paint(out: Array) -> void:
	Art.paint(self,out)
