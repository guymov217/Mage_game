extends "res://scripts/duel/pairs/pair_forms.gd"
## Telekinesis then Water. The hand lifts a wet sheet from the room.
## It retains charge, chill, grip and life. Ice on an airborne sheet
## makes a brittle plate. A bare floor leaves only a weaker handful.
const Art := preload("res://scripts/duel/pairs/lift_water_art.gd")
var shots := []
var laid := []
var sheet := {}
var fold := []
var _check := 0.0
var _slid := {}


func release_look() -> Dictionary:
	return {"chunks": Art.SEA, "sparks": [Art.FOAM, Art.Hand.RIM], "light": Art.SEA[2], "shape": "block", "n": 16}


func busy() -> bool:
	return not shots.is_empty() or not laid.is_empty() or not sheet.is_empty() or not fold.is_empty()


func _lift() -> Dictionary:
	var s: Dictionary = home.water_floor.take(feet_point(), float(cfg.reach_m))
	if s.is_empty():
		note("handful")
		return {"at": ev.tip, "r": 0.54, "k": float(cfg.small_k), "left": 0.0, "charge": 0.0, "chill": 0.0,
			"plate": false, "grip": 1.0, "full": false}
	s.full = true
	s.k = 1.0
	s.plate = false
	s.r = minf(float(cfg.flat_m), float(s.r))
	fold.append({"at": s.at, "r": s.r})
	note("lifted", s.at)
	cue("hand_close", s.at)
	return s


func bolt() -> void:
	_throw(_lift(), ev.tip, ev.aim_dir)


func burst() -> void:
	var s := _lift()
	for i in range(-1, 2):
		var strip := s.duplicate()
		strip.r = float(s.r) / sqrt(3.0)
		_throw(strip, ev.tip, ev.aim_dir.rotated(UP, deg_to_rad(float(cfg.fan_deg)) * i), 3)


func nova() -> void:
	var from := source.torso.global_position
	var foes := near(from, float(cfg.nova_m))
	foes.sort_custom(func(a, b): return a[1] < b[1])
	var lifted := []
	for i in int(cfg.pool_max):
		var s := _lift()
		if not s.full and i > 0:
			break
		lifted.append(s)
		if not s.full:
			break
	for i in lifted.size():
		var way := flat_aim().rotated(UP, TAU * i / lifted.size())
		if not foes.is_empty():
			way = from.direction_to(foes[i % foes.size()][2].global_position)
		_throw(lifted[i], from + way * 0.34, way, lifted.size())


func _throw(s: Dictionary, from: Vector3, way: Vector3, count := 1) -> void:
	lasting = true
	var p := throw_body("telekinesis", budget * float(cfg.throw_k) * float(s.k) / count,
		_contact, Art.flying.bind(s), from, way)
	if p != null:
		shots.append({"p": p, "water": s})
		if shots.size() == 1:
			cue("hand_out", from)


func beam() -> void:
	super()
	_stand(feet_point())


func wall() -> void:
	_stand(spot_ahead())


func raise() -> void:
	_stand(spot_ahead())


func _stand(spot: Vector3) -> void:
	if spot.is_finite():
		lasting = true
		sheet = _lift()
		sheet.at = spot


func rune() -> void:
	_stand(spot_ahead())
	if not sheet.is_empty():
		set_trap(sheet.at, spec.radius_m)


func imbue() -> void:
	_stand(feet_point())
	set_coat(func(_h: HitEvent, _p: VoxelPart) -> void:
		if sheet.is_empty():
			return
		note("burst_coat")
		_drench(sheet, sheet.at, float(sheet.r) + 0.6)
		_leave())


func _contact(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if not hit.get("first", false) or hit.get("curtain", false):
		return
	for shot: Dictionary in shots:
		if shot.p != p:
			continue
		shots.erase(shot)
		p.state = SolidPieces.GONE
		if p.ward_hit:
			note("ward")
			return
		var s: Dictionary = shot.water
		var f: Fighter = hit.get("fighter")
		var at: Vector3 = hit.at
		if is_instance_valid(f):
			_slap(s, f, hit.part, at, hit.dir)
		var n: Vector3 = hit.get("normal", UP)
		splash(at, n, 22, 3.2, 0.10, Art.GLASS if s.plate else Art.SEA, 0.24, 1.0)
		_drop(s, at + n * 0.10)
		return


func _drop(s: Dictionary, at: Vector3) -> void:
	if s.plate:
		note("shattered")
		cue("ice_crack", at)
		return
	cue("rain_fall", at)
	home.touch("water", "spray", at, 0.0, Vector3.INF, self)
	if not s.full or float(s.left) <= 0.0 or retired:
		return
	var foot := ground(at)
	if not foot.is_finite():
		return
	var pool: Dictionary = home.water_floor.lay(foot, s.r, s.left, s)
	if not pool.is_empty():
		laid.append(pool)
		note("laid", pool.at)
		home.touch("water", "spray", foot, 0.0, Vector3.INF, self)


func _leave() -> void:
	var old := sheet
	sheet = {}
	coat = 0.0
	held = -1.0
	trap = {}
	_drop(old, old.at)


func _slap(s: Dictionary, f: Fighter, part: VoxelPart, at: Vector3, dir: Vector3) -> void:
	if not is_instance_valid(f) or not home.can_hit(f) or not is_instance_valid(part) or struck.has(f.get_instance_id()):
		return
	var way := dir.normalized() if not dir.is_zero_approx() else flat_aim()
	if warded(f, way, at, "telekinesis"):
		return
	var k := float(s.k)
	var j := budget * k * (1.0 - float(cfg.throw_k))
	var school := "ice" if s.plate else "water"
	var h := blow(f, part, at, way, j, school, "blunt", -0.45 if s.plate else 0.0)
	if h == null:
		return
	eats(h, float(cfg.bruise_m) * sqrt(k))
	if not s.plate:
		for limb: VoxelPart in [part, leg(f)]:
			if not is_instance_valid(limb) or limb.severed:
				continue
			ClothLayer.soak(f, limb, limb.global_position, k)
			if is_instance_valid(Matter.current):
				Matter.current.wet_part(limb, k)
				Matter.current.add_part(limb, "charge", float(s.charge))
				Matter.current.add_part(limb, "cold", float(s.chill))
		note("drenched", f)
		if float(s.charge) > 0.0:
			note("conducted", part)
			splash(at, UP, 14, 2.0, 0.085, [Art.SPARK, Art.FOAM], 1.6)
	var shove := way.slide(UP).normalized()
	pay_off(f, flat_aim() if shove.is_zero_approx() else shove, float(cfg.recoil_mps) * sqrt(k),
		{"kind": "plaster", "colors": Art.GLASS if s.plate else Art.SEA, "fill": 0.26 * k, "size": 0.08,
		"climb_s": 0.08, "burn_s": 0.35, "linger_s": 1.2, "top": 0.95}, school)
	cue("mud_splat", at)


func _drench(s: Dictionary, foot: Vector3, r: float) -> void:
	var mid := foot + UP * 0.93
	for entry: Array in near(mid, r):
		var f: Fighter = entry[0]
		if spec.form == "wall" and absf((f.torso.global_position - mid).dot(flat_aim())) > 0.68 and not f is Creature:
			continue
		_slap(s, f, entry[2], entry[2].global_position, flat_aim())


func _move_sheet(dt: float) -> void:
	if spec.form == "beam":
		var ray := stream(dt)
		if ray.is_empty():
			_leave()
			return
		var foot := ground(ray.to - ray.dir * 0.1)
		if foot.is_finite() and sees(sheet.at + UP * 0.16, foot + UP * 0.16):
			sheet.at = foot
	elif spec.form == "imbue" and coat > 0.0:
		sheet.at = feet_point()
	if sheet.full:
		sheet.left -= dt
	if retired or age > spec.duration_s or (sheet.full and float(sheet.left) <= 0.0) or (spec.form == "imbue" and coat <= 0.0):
		_leave()
		return
	if spec.form == "rune":
		var f := sprung()
		if f != null:
			var part := leg(f)
			if part != null and sees(sheet.at + UP * 0.12, part.global_position):
				_slap(sheet, f, part, part.global_position, flat_aim())
				_leave()
		return
	if age < _check or (spec.form in ["wall", "raise"] and age < float(cfg.arm_s)):
		return
	var r := float(cfg.wall_m) if spec.form == "wall" else (float(cfg.post_m) if spec.form == "raise" else float(sheet.r))
	_drench(sheet, sheet.at, r)
	if sheet.plate and not struck.is_empty():
		_leave()


func _step_on(s: Dictionary) -> void:
	for f: Fighter in others():
		if f.in_air() or not home.water_floor._covers(f.torso.global_position.slide(UP) + UP * f.ground_level, s.at, s.r):
			continue
		var key := f.get_instance_id()
		var limb := leg(f)
		if _slid.has(key) or not is_instance_valid(limb):
			continue
		_slid[key] = true
		if is_instance_valid(Matter.current):
			Matter.current.wet_part(limb, 0.65)
			Matter.current.add_part(limb, "charge", float(s.charge))
			Matter.current.add_part(limb, "cold", float(s.chill))
		if not Knockback.guarded(f) and RuneTrap.claim_control(f, float(cfg.slip_s)):
			f.slow(float(cfg.slip_s), clampf(float(s.grip), 0.65, 1.0))
			note("slid", f)


func work(dt: float) -> void:
	if age > 0.25:
		fold.clear()
	for shot: Dictionary in shots.duplicate():
		var p: SolidPieces.Piece = shot.p
		if p.ward_hit or not p.in_flight():
			if p.ward_hit:
				note("ward")
			shots.erase(shot)
		elif shot.water.full:
			shot.water.left -= dt
			if float(shot.water.left) <= 0.0:
				p.state = SolidPieces.GONE
				shots.erase(shot)
	if not sheet.is_empty():
		_move_sheet(dt)
	if age < _check:
		return
	_check = age + float(cfg.check_s)
	for s: Dictionary in laid.duplicate():
		if retired:
			home.water_floor.pools.erase(s)
		if s not in home.water_floor.pools:
			laid.erase(s)
		else:
			_step_on(s)


func _counter(at: Vector3, r: float, freeze_: bool) -> void:
	for shot: Dictionary in shots.duplicate():
		var p: SolidPieces.Piece = shot.p
		if p.pos.distance_to(at) > r:
			continue
		if freeze_:
			shot.water.plate = true
			note("plate")
		else:
			p.state = SolidPieces.GONE
			shots.erase(shot)
			_drop(shot.water, p.pos)
			note("released")
	if not sheet.is_empty() and (sheet.at - at as Vector3).slide(UP).length() <= r:
		if freeze_:
			sheet.plate = true
			note("plate")
		else:
			_leave()
			note("released")


func arcane(at: Vector3, r: float) -> void:
	_counter(at, r, false)


func cold(at: Vector3, r: float) -> void:
	_counter(at, r, true)


func wet_at(at: Vector3) -> bool:
	return not sheet.is_empty() and sheet.full and not sheet.plate and spec.form in ["beam", "imbue"] and home.water_floor._covers(at, sheet.at, sheet.r)


func hazard(at: Vector3) -> Vector3:
	for s: Dictionary in laid:
		if s in home.water_floor.pools and near_flat(s.at, at, s.r):
			return s.at
	if not sheet.is_empty() and near_flat(sheet.at, at, sheet.r):
		return sheet.at
	return Vector3.INF


func paint(out: Array) -> void:
	Art.paint(self, out)
