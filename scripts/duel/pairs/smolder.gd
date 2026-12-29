extends "res://scripts/duel/pairs/pair_forms.gd"
## Fire then Shadow. The coals stay where they fell. Sight checks and
## burning use the same dwindling height. Escape upwind or flood a bank.
const Art := preload("res://scripts/duel/pairs/smolder_art.gd")
const Film := preload("res://scripts/duel/pairs/soot_film.gd")
var banks := []
var jet := {}
var faces := {}
var touched := {}
var _claims := {}
var _answer := {}
var _next := 0.0
var _row := 0.0
var _bank_id := 0


func start() -> void:
	add_to_group(&"pair_conceals_trace")
	lasting = spec.form != "imbue"
	super()


func release_look() -> Dictionary:
	if spec.form == "imbue":
		return {"chunks": Art.SMOKE, "sparks": [], "light": Color.BLACK, "n": 7}
	return {"chunks": Art.SMOKE, "sparks": [Art.HOT, Art.FIRE], "light": Art.FIRE, "n": 17}


func bolt() -> void:
	var p := throw_body("fire", budget, _arrive, Art.ball, ev.tip, ev.aim_dir, float(cfg.strike_mps))
	if p != null:
		p.hits = p.bounces + 1
		p.can_sever = false
		p.g = 0.0
		cue("coal_out", ev.tip)


func _arrive(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if retired or not hit.get("first", false) or hit.get("curtain", false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit or hit.get("ward", false):
		note("ward")
		return
	var at: Vector3 = hit.at
	if hit.get("fighter") != null and not _tap(hit.fighter, hit.part, at, hit.dir):
		return
	var foot := ground(at + hit.normal * 0.12)
	if not foot.is_finite():
		foot = at + hit.normal * 0.12 - UP * 0.6
	_bank(foot, float(cfg.dome_m), float(cfg.high_m), float(cfg.life_s))
	splash(at, hit.normal, 17, 2.74, 0.077, [Art.FIRE, Art.HOT, Art.SMOKE[0]], 0.42, 0.87)


func burst() -> void:
	# A low fan, wider at the far edge. Every finger stops at cover.
	var base := feet_point()
	for row_i in 3:
		var dist := 0.91 + row_i * 1.27
		for i in range(-row_i - 1, row_i + 2):
			var d := flat_aim().rotated(UP, deg_to_rad(float(cfg.fan_deg)) * i / (1.0 + row_i))
			var at := ground(base + d * dist)
			if at.is_finite() and sees(base + UP * 0.54, at + UP * 0.54):
				_bank(at, 0.92, 1.46, float(cfg.burst_s))
	cue("fire_wave", ev.tip)


func wall() -> void:
	for at: Vector3 in row(int(cfg.wall_n), float(cfg.wall_half_m)):
		_bank(at, float(cfg.wall_m), 2.24, float(cfg.life_s))
	cue("wildfire_catch", ev.lock_point)


func nova() -> void:
	_bank(feet_point(), float(cfg.nova_m), float(cfg.high_m), float(cfg.life_s))
	cue("wildfire_blast", feet_point())


func raise() -> void:
	var at := spot_ahead()
	if at.is_finite():
		_bank(at, float(cfg.post_m), float(cfg.post_h), float(cfg.life_s))
		cue("fire_in", at)


func rune() -> void:
	var at := spot_ahead()
	if at.is_finite():
		set_trap(at, float(cfg.rune_m))
		cue("rune_carve", at)


func imbue() -> void:
	set_coat(_shed)


func _shed(h: HitEvent, p: VoxelPart) -> void:
	coat = 0.0
	_answer = coat_hit(h, p.global_position)
	note("shed")


func _grab() -> void:
	if coat > 0.0 and is_instance_valid(source.grabbed_by) and source.grabbed_by is Fighter:
		_answer = {"slot": source.grabbed_by.slot, "beast": source.grabbed_by.get_instance_id() if source.grabbed_by is Creature else 0, "at":source.torso.global_position}
		coat = 0.0
		note("shed")
	if _answer.is_empty():
		return
	var at: Vector3 = _answer.at
	for q: Array in near(at, float(cfg.grab_m)):
		var f: Fighter = q[0]
		if not coat_from(f, _answer):
			continue
		var p := brushes(f, at, float(cfg.grab_m))
		if p != null:
			_tap(f, p, p.global_position, at.direction_to(p.global_position))
		break
	splash(at, UP, 11, 2.1, 0.061, [Art.FIRE, Art.HOT], 0.54, 0.36)
	_answer.clear()


func beam() -> void:
	super()
	cue("fuse_light", ev.tip)


func _smoke_line(dt: float) -> void:
	jet = stream(dt)
	if jet.is_empty() or age < _row:
		return
	_row = age + float(cfg.line_tick_s)
	var end: Vector3 = jet.to
	if jet.hit.get("fighter") != null:
		_tap(jet.hit.fighter, jet.hit.part, end, jet.dir)
	var start_at: Vector3 = jet.from
	var n := clampi(ceili(start_at.distance_to(end) / 1.04), 1, 16)
	for i in range(1, n + 1):
		var at := ground(start_at.lerp(end, float(i) / n))
		if not at.is_finite():
			continue
		var old := false
		for e: Dictionary in banks:
			if at.distance_to(e.at) < 0.63:
				if not e.drowned:
					e.end = age + float(cfg.line_s)
				old = true
				break
		if not old:
			_bank(at, 0.73, 1.67, float(cfg.line_s))


func _bank(at: Vector3, radius: float, height: float, life: float) -> void:
	_bank_id += 1
	if banks.size() >= int(cfg.cap):
		banks.pop_front()
	banks.append({"at":at, "r":radius, "h":height, "born":age, "end":age + life,
		"lit":-1.0, "drowned":false, "sid":_bank_id, "gust":Vector3.ZERO, "still":0.0})
	if _bank_id == 1:
		note("smolder", at)
		cue("wildfire_catch", at)


func height(e: Dictionary) -> float:
	return float(e.h) * smoothstep(0.0, float(cfg.fall_s), float(e.end) - age)


func _tap(f: Fighter, p: VoxelPart, at: Vector3, dir: Vector3) -> bool:
	if get_meta(&"rolled_receipt","")=="chaos+shadow" and ((f is Creature and int(f.memory.get("summoner",-1))==source.slot) or (not f is Creature and friend(f))):
		return false
	if not home.can_hit(f) or not is_instance_valid(p) or p.severed or p.missing or DuelDodge.passing(f):
		return false
	var id := f.get_instance_id()
	if struck.has(id):
		return true
	var way := dir.normalized() if not dir.is_zero_approx() else flat_aim()
	if warded(f, way, at, "fire"):
		return false
	# One contact per victim. Later sparks can only relight a sleeve.
	var h := blow(f,p,at,way,budget * float(cfg.hit_k),"fire","blunt")
	if h == null:
		return false
	h.set_meta(&"bone_safe", true)
	h.set_meta(&"school_trial", true)
	eats(h, float(cfg.pit_m))
	var flat := way.slide(UP).normalized()
	var v := float(cfg.push_mps) * clampf(sqrt(spec.power),0.8,1.0) / maxf(0.1,Tuning.f("knockback.gain_hit"))
	pay_off(f, flat if not flat.is_zero_approx() else flat_aim(), v, Art.dust(), "fire")
	_heat(f,p,h.point)
	touched[id] = age + float(cfg.relight_s)
	return true


func _heat(f: Fighter, p: VoxelPart, at: Vector3) -> void:
	var heat := spec.power * Tuning.f("combo.payload_share")
	if is_instance_valid(Matter.current) and float(Matter.current.read(p).wet) >= Tuning.f("matter.douse_wet"):
		Matter.current.add_part(p, "wet", -minf(0.25,heat))
		cue("steam_hiss",at)
		return
	var cloth := not f is Creature and ClothLayer.ignite(f,p,at,heat)
	if not cloth:
		Fire.add_spot(p,"fire",minf(float(cfg.skin_s),heat * 1.8),at)
	note("ember", p)
	cue("wildfire_catch", at)


func _in_bank(e: Dictionary, pos: Vector3, size: float) -> bool:
	var delta: Vector3 = pos - e.at
	return delta.y > -0.08 and delta.y <= height(e) + size and delta.slide(UP).length() <= float(e.r) + size


func _meet(f: Fighter) -> void:
	if DuelDodge.passing(f):
		return
	var id := f.get_instance_id()
	var look := false
	for e: Dictionary in banks:
		if e.drowned:
			continue
		var origin: Vector3 = e.at + UP * minf(0.79, height(e))
		var p := brushes(f,origin,float(e.r) + 0.52) if f is Creature else f.torso
		if p == null or not _in_bank(e,p.global_position,0.21 if f is Creature else 0.09) or not sees(origin,p.global_position):
			continue
		if f != source:
			var way := origin.direction_to(p.global_position).slide(UP).normalized()
			if spec.form in ["wall","burst","beam","raise"]:
				way = flat_aim()
			if not _tap(f,p,p.global_position,way):
				continue
		elif age < float(cfg.grace_s) or spec.form == "nova":
			continue
		if age >= float(touched.get(id,0.0)):
			_heat(f,p,skin_at(f,origin))
			touched[id] = age + float(cfg.relight_s)
			note("relit", f)
		if age > e.lit and height(e) >= 1.13:
			look = true
	if look:
		_face(f)


func _face(f: Fighter) -> void:
	var id := f.get_instance_id()
	if not _claims.has(id):
		var span := float(cfg.smoke_s) * float(home.room.dazes(f))
		var ok := span > 0.0 and not Knockback.guarded(f) and RuneTrap.claim_control(f,span)
		_claims[id] = ok
		if not ok:
			return
		var e := {"f":f, "cap":age + span, "end":age, "out":age, "view":null}
		if not f is Creature and home.room.mine(f) and DisplayServer.get_name() != "headless":
			var view := Film.new()
			view.setup(f.slot, is_instance_valid(court.hud) and court.hud.reduce_motion)
			add_child(view)
			e.view = view
		faces[id] = e
		if f is Creature:
			f.stagger = maxf(f.stagger,minf(float(cfg.beast_s),span * 0.14))
		note("soot", f)
	if faces.has(id):
		var e: Dictionary = faces[id]
		e.out = age + float(cfg.scan_s) * 1.1
		e.end = minf(float(e.cap), age + Tuning.f("combo.smolder.soot_s"))


func _wipe(id: int) -> void:
	var e: Dictionary = faces[id]
	if is_instance_valid(e.view):
		e.view.queue_free()
	faces.erase(id)
	note("clear")


func _clean() -> void:
	for id: int in faces.keys():
		var e: Dictionary = faces[id]
		if not home.can_hit(e.f) or age >= e.end or home.soaked(e.f.torso.global_position):
			_wipe(id)
		elif is_instance_valid(e.view):
			e.view.level(1.0 if age <= e.out else clampf((float(e.end) - age) / Tuning.f("combo.smolder.soot_s"), 0.0, 0.55))


func obscures(a: Vector3,b: Vector3) -> bool:
	for e: Dictionary in banks:
		if e.drowned or age <= e.lit or height(e) < 0.25:
			continue
		var mid: Vector3 = e.at + UP * (height(e) * 0.55)
		var foot := Geometry3D.get_closest_point_to_segment(mid,a,b)
		if _in_bank(e,foot,0.0):
			return true
	for e: Dictionary in faces.values():
		if home.can_hit(e.f) and e.f.torso.global_position.distance_to(a) < 1.0 and a.distance_to(b) > float(cfg.soot_m):
			return true
	return false


func hides_trace(viewer: Wizard, author: Wizard) -> bool:
	if not is_instance_valid(viewer) or not is_instance_valid(author) or not is_instance_valid(viewer.f) or not is_instance_valid(author.f):
		return false
	if not is_instance_valid(viewer.f.torso) or not is_instance_valid(author.f.torso):
		return false
	if coat > 0.0 and author.f == source:
		return true
	return obscures(viewer.f.torso.global_position,author.f.torso.global_position)


func hazard(at: Vector3) -> Vector3:
	for e: Dictionary in banks:
		if not e.drowned and _in_bank(e,at,0.14):
			return e.at
	if not trap.is_empty() and near_flat(trap.at,at,float(trap.r)):
		return trap.at
	return Vector3.INF


func _wash(at: Vector3,r: float,wind: bool) -> void:
	for e: Dictionary in banks:
		var mid: Vector3 = e.at + UP * minf(0.71,height(e))
		if e.drowned or at.distance_to(mid) > r + float(e.r) or not sees(at + UP * 0.06,mid):
			continue
		if wind:
			var dir := mid.direction_to(at).slide(UP).normalized()
			e.gust = -dir if not dir.is_zero_approx() else flat_aim()
			e.h *= 0.51
			e.still = age + float(cfg.gust_s)
			e.end = minf(e.end,age + float(cfg.gust_s))
			note("thinned")
		else:
			e.drowned = true
			e.end = minf(e.end,age + float(cfg.grey_s))
			note("drowned")
			cue("steam_hiss",mid)
	for id: int in faces.keys():
		var f: Fighter = faces[id].f
		if home.can_hit(f) and at.distance_to(f.torso.global_position) <= r + 0.8:
			_wipe(id)


func gust(at: Vector3,r: float) -> void:
	_wash(at,r,true)


func water(at: Vector3,r: float) -> void:
	_wash(at,r,false)
	if not trap.is_empty() and at.distance_to(trap.at) <= r:
		trap.clear()
		note("drowned")
	if coat > 0.0 and at.distance_to(source.torso.global_position) <= r + 0.7:
		coat = 0.0
		note("drowned")


func cold(_at: Vector3,_r: float) -> void:
	pass


func felt(school: String, at: Vector3, r: float, _energy: float, _from: Vector3) -> void:
	if school != "light":
		return
	for e: Dictionary in banks:
		var mid: Vector3 = e.at + UP * minf(0.71,height(e))
		if at.distance_to(mid) <= r + float(e.r) and sees(at + UP * 0.06,mid):
			e.lit = age + float(cfg.reveal_s)
			note("shown")
	for id: int in faces.keys():
		if home.can_hit(faces[id].f) and at.distance_to(faces[id].f.torso.global_position) <= r + 0.71:
			_wipe(id)


func work(dt: float) -> void:
	if retired:
		return
	for p: SolidPieces.Piece in thrown:
		if p.ward_hit and not told.has("ward"):
			note("ward")
	if coat > 0.0 or not _answer.is_empty():
		_grab()
	if not trap.is_empty():
		var f := sprung(true)
		if f != null:
			_bank(trap.at,float(cfg.dome_m),float(cfg.high_m),float(cfg.life_s))
			trap.clear()
	_smoke_line(dt)
	for e: Dictionary in banks.duplicate():
		if age >= e.end:
			banks.erase(e)
		elif age < e.still:
			var target: Vector3 = e.at + e.gust * float(cfg.drift_mps) * dt
			if sees(e.at + UP * 0.44,target + UP * 0.44):
				e.at = target
	if not banks.is_empty() and age >= _next:
		_next = age + float(cfg.scan_s)
		for f: Fighter in others():
			_meet(f)
		if home.can_hit(source):
			_meet(source)
	if not faces.is_empty():
		_clean()


func busy() -> bool:
	return not banks.is_empty() or not faces.is_empty() or not _answer.is_empty()


func retire() -> void:
	super()
	for id: int in faces.keys():
		_wipe(id)
	for p: SolidPieces.Piece in thrown:
		if p.in_flight():
			p.state = SolidPieces.GONE
	banks.clear()
	jet.clear()
	_answer.clear()
	trap.clear()
	held = -1.0
	coat = 0.0


func paint(out: Array) -> void:
	Art.paint(self,out)
