extends "res://scripts/duel/pairs/pair_forms.gd"
## A real bright object. The hand follows where the victim now faces,
## not where the caster wishes the victim were looking.
const Hand := preload("res://scripts/duel/pairs/iron_hand.gd")
const Sight := preload("res://scripts/duel/pairs/psychic_sight.gd")
const Mind := preload("res://scripts/duel/pairs/mind_motion.gd")
const Screen := preload("res://scripts/duel/pairs/coin_screen.gd")
const Art := preload("res://scripts/duel/pairs/coin_turn_art.gd")
var coins := []
var rips := []
var ray := {}
var pole := Vector3.INF
var _pending := false
var _next := 0.0
var _beam_n := 0


func start() -> void:
	lasting = true
	Screen.new().bind(self)
	super()


func busy() -> bool:
	return _pending or not coins.is_empty() or Mind.busy(self)


func release_look() -> Dictionary:
	return {"chunks":[Art.GILT, Art.BRONZE], "sparks":[Art.PINK, Art.EDGE], "light":Art.PINK, "n":15}


func _send(direction: Vector3, k: float) -> void:
	var kg := Hand.take(self)
	if kg <= 0.0:
		return
	var p := throw_body("metal", budget * k, _land.bind(k), Art.fly, ev.tip, direction, float(cfg.speed_mps))
	if p == null:
		Hand.release(self, ev.tip, kg, Art.spent())
		return
	p.hits = p.bounces + 1
	p.can_sever = false
	p.g = 0.0
	p.g_after = 0.0
	p.mass_kg = kg
	p.set_meta(&"iron_edge", true)


func bolt() -> void:
	_send(ev.aim_dir, 1.0)
	cue("hand_out", ev.tip)


func burst() -> void:
	for i in range(-1, 2):
		_send(ev.aim_dir.rotated(UP, deg_to_rad(float(cfg.fan_deg) * i)), 1.0 / 3.0)
	cue("hand_out", ev.tip)


func _land(p: SolidPieces.Piece, hit: Dictionary, k: float) -> void:
	if retired or not hit.get("first", false) or hit.get("curtain", false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit:
		note("ward")
		return
	if hit.get("fighter") != null and _touch(hit.fighter, hit.part, hit.at, hit.dir, k, p.mass_kg):
		return
	Hand.release(self, hit.at + hit.normal * 0.15, p.mass_kg, Art.spent())


func caught_magnet(p: SolidPieces.Piece, at: Vector3) -> void:
	if p.in_flight() and p in thrown:
		p.state = SolidPieces.GONE
		note("intercept", at)


func wall() -> void:
	for foot: Vector3 in row(int(cfg.wall_n), float(cfg.wall_half_m)):
		_spawn(foot + UP * 1.53, float(cfg.iron_kg), 0.0)
	_next = float(cfg.arm_s)
	cue("brand_rack", ev.tip)


func nova() -> void:
	_pending = true
	cue("hand_open", ev.tip)


func rune() -> void:
	var at := spot_ahead()
	if at.is_finite():
		set_trap(at, float(cfg.rune_m))
		cue("rune_carve", at)


func raise() -> void:
	pole = spot_ahead()
	if pole.is_finite():
		_spawn(pole + UP * 1.68, float(cfg.iron_kg), 0.0)
		_next = float(cfg.arm_s)
		cue("brand_rack", pole)


func imbue() -> void:
	set_coat(_shed)
	for i in 3:
		var phase := TAU * i / 3.0
		_spawn(orbit(phase), float(cfg.iron_kg), phase)
	cue("hand_close", ev.tip)


func orbit(phase: float) -> Vector3:
	return Sight.point(source) + flat_aim().rotated(UP, phase + age * float(cfg.orbit_rad_s)) * float(cfg.orbit_m)


func _shed(_h: HitEvent, _p: VoxelPart) -> void:
	coat = 0.0
	note("shed")


func _spawn(at: Vector3, kg: float, phase: float, victim: Fighter = null) -> Dictionary:
	if not at.is_finite():
		return {}
	var b := RigidBody3D.new()
	var col := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = float(cfg.coin_r_m)
	col.shape = sphere
	b.add_child(col)
	b.mass = kg
	b.gravity_scale = 0.0
	b.can_sleep = false
	b.continuous_cd = true
	b.collision_layer = VoxelPart.LAYER_DEBRIS
	b.collision_mask = MASK | VoxelPart.LAYER_BODY | VoxelPart.LAYER_WEAPON
	b.contact_monitor = true
	b.max_contacts_reported = 3
	add_child(b)
	b.global_position = at
	b.angular_velocity = UP * float(cfg.swing_rad_s)
	var q := {"body":b, "at":at, "home":at, "phase":phase, "kg":kg, "f":victim,
		"born":age, "live":true, "bumped":false, "held":victim != null}
	b.body_entered.connect(func(_other: Node): q.bumped = true)
	coins.append(q)
	return q


func _forward(f: Fighter) -> Vector3:
	if f is Creature and f.brain != null:
		return f.brain.gaze_axis().slide(UP).normalized()
	var yaw := f.torso.global_rotation.y
	var h: Caster = home.room.hand(f.slot)
	if is_instance_valid(h) and h.wizard.f == f:
		yaw = h.wizard.face_yaw
	return Vector3(sin(yaw), 0.0, cos(yaw))


func _goal(f: Fighter, side: float) -> Vector3:
	var d := _forward(f)
	var line := d * Tuning.f("combo.tk_psychic.lure_m")
	var arc := (d.cross(UP) * cos(age * 5.4) + UP * sin(age * 5.4)) * side * float(cfg.turn_m)
	return Sight.point(f) + line + arc + UP * 0.073


func _watches(f: Fighter, at: Vector3) -> bool:
	if not Sight.sees(self, f, at):
		return false
	# Read pitch only. A sharp look at the ground breaks the spell
	# without waiting for the hand to lose its horizontal track.
	if not f is Creature and is_instance_valid(duel) and f.slot >= 0 and f.slot < duel.inputs.size():
		var camera: Variant = duel.inputs[f.slot].cam
		if is_instance_valid(camera) and absf(float(camera.pitch)) > deg_to_rad(float(cfg.glance_deg)):
			return false
	return true


func _touch(f: Fighter, p: VoxelPart, at: Vector3, d: Vector3, k: float, kg: float, token := {}) -> bool:
	if not home.can_hit(f) or not is_instance_valid(p) or p.severed or p.missing or DuelDodge.passing(f) or (not f is Creature and friend(f)):
		return false
	if warded(f, d, at, "metal"):
		return false
	var first := not struck.has(f.get_instance_id())
	if not first and spec.form not in ["burst","beam"]:
		return false
	var j := maxf(Tuning.f("combo.min_body_impact"), budget * float(cfg.hit_k) * k * clampf(kg / float(cfg.iron_kg), 0.62, 1.12))
	var h := blow(f, p, at, d, j, "metal")
	if h == null:
		return false
	h.set_meta(&"bone_safe", true)
	h.set_meta(&"school_trial", true)
	h.set_meta(&"mind_cast", cast_id)
	eats(h, float(cfg.pit_m) * sqrt(k))
	if not first:
		return false
	var held_coin := false
	var spot: Vector3 = token.at if not token.is_empty() else _goal(f, 0.0)
	if _watches(f, spot) and Mind.invert(self, f, Mind.span(self)):
		if not token.is_empty():
			token.f = f
			token.held = true
			held_coin = true
		elif spec.form == "beam":
			for phase: float in [-1.0, 1.0]:
				_spawn(_goal(f, phase), kg * 0.5, phase, f)
			held_coin = true
		else:
			_spawn(spot, kg, 0.0, f)
			held_coin = true
		note("lured", f)
		cue("hand_close", spot)
	var speed := float(cfg.recoil_mps) * clampf(sqrt(spec.power * k), 0.68, 1.15)
	pay_off(f, d + UP * 0.15, speed / Tuning.f("knockback.gain_hit"), Art.print_of(), "metal")
	splash(h.point, UP, 13, 2.42, 0.059, [Art.GILT, Art.PINK, Art.EDGE], 0.77)
	return held_coin


func loose(q: Dictionary, why: String) -> void:
	if not q.live:
		return
	q.live = false
	coins.erase(q)
	if is_instance_valid(q.body):
		q.at = q.body.global_position
		q.body.collision_layer = 0
		q.body.collision_mask = 0
		q.body.queue_free()
	if q.held and is_instance_valid(q.f) and not coins.any(func(other): return other.held and other.f == q.f):
		Mind.clear_cast(self, q.f)
	if spec.form == "raise":
		pole = Vector3.INF
	if spec.form == "imbue" and coins.is_empty():
		coat = 0.0
		note("shed")
	if not retired and home.live():
		Hand.release(self, q.at, q.kg, Art.spent())
		splash(q.at, UP, 7, 1.17, 0.042, [Art.GILT, Art.EDGE], 0.46)
		cue("brand_clang", q.at)
	note(why, q.at)


func _watch(q: Dictionary, dt: float, gate: bool) -> void:
	if not q.live:
		return
	if not is_instance_valid(q.body) or q.bumped:
		loose(q, "swat")
		return
	var b: RigidBody3D = q.body
	var at := b.global_position
	q.at = at
	var goal: Vector3 = q.home
	if q.held:
		var f: Fighter = q.f
		if not Mind.owns(self, f) or not home.can_hit(f) or not _watches(f, at):
			loose(q, "lost")
			return
		if spec.form != "raise":
			goal = _goal(f, q.phase if spec.form == "beam" else 0.0)
	elif age >= spec.duration_s or (spec.form == "imbue" and coat <= 0.0):
		loose(q, "released")
		return
	else:
		if spec.form == "imbue":
			goal = orbit(q.phase)
		if gate:
			var radius := float(cfg.gate_m) if spec.form == "wall" else float(cfg.rod_m)
			for item: Array in near(at, radius):
				var viewer: Fighter = item[0]
				if struck.has(viewer.get_instance_id()):
					continue
				var p: VoxelPart = item[2]
				var axis := at.direction_to(p.global_position)
				if spec.form in ["raise","imbue"] and not _watches(viewer, at):
					continue
				if _touch(viewer, p, p.global_position, axis, 0.79, q.kg, q):
					break
	if not goal.is_finite() or not sees(at, goal):
		loose(q, "cover")
		return
	b.linear_velocity = ((goal - at) / maxf(dt, 0.001)).limit_length(float(cfg.track_mps))
	b.angular_velocity = UP * float(cfg.swing_rad_s)


func work(dt: float) -> void:
	if retired or not home.live() or not is_instance_valid(source) or not source.alive:
		_pending = false
		held = -1.0
		coat = 0.0
		for q: Dictionary in coins.duplicate():
			loose(q, "released")
		return
	if _pending:
		_pending = false
		var centre := source.torso.global_position
		for item: Array in near(centre, float(cfg.nova_m)):
			var p: VoxelPart = item[2]
			_touch(item[0], p, p.global_position, centre.direction_to(p.global_position), 0.79, cfg.iron_kg)
	ray = stream(dt)
	var ready := age >= _next
	if ready and not ray.is_empty() and _beam_n < int(cfg.beam_n) and ray.hit.get("fighter") != null:
		_beam_n += 1
		_next = age + float(cfg.beam_s)
		_touch(ray.hit.fighter, ray.hit.part, ray.hit.at, ray.dir, 1.0 / int(cfg.beam_n), cfg.iron_kg)
	if ready and spec.form in ["wall","raise","imbue"]:
		_next = age + float(cfg.gate_s)
	var f := sprung(true)
	if f != null:
		var foot: Vector3 = trap.at
		trap.clear()
		var p := leg(f)
		if is_instance_valid(p) and sees(foot + UP * 0.055, p.global_position):
			_touch(f, p, p.global_position, UP, 1.0, cfg.iron_kg)
			rips.append({"at":foot, "to":_goal(f, 0.0), "born":age})
	for q: Dictionary in coins.duplicate():
		_watch(q, dt, ready)


func felt(school: String, at: Vector3, r: float, _energy: float, _from: Vector3) -> void:
	if retired:
		return
	if school == "arcane":
		for p: SolidPieces.Piece in thrown:
			if p.in_flight() and at.distance_to(p.pos) <= r + p.radius and sees(at, p.pos):
				p.state = SolidPieces.GONE
				Hand.release(self, p.pos, p.mass_kg, Art.spent())
				note("deflected", p.pos)
	for q: Dictionary in coins.duplicate():
		var magic := school in ["arcane", "light"]
		if at.distance_to(q.at) <= (r if magic else float(cfg.coin_r_m) + 0.06) and sees(at, q.at):
			loose(q, "broken" if magic else "swat")
		elif magic and q.held and is_instance_valid(q.f) and Sight.point(q.f).distance_to(at) < r:
			loose(q, "broken")


func lit_segment(a: Vector3, b: Vector3, width: float, skin: Fighter) -> void:
	for q: Dictionary in coins.duplicate():
		var at := Geometry3D.get_closest_point_to_segment(q.at, a, b)
		if (q.held and q.f == skin) or at.distance_to(q.at) < width + float(cfg.coin_r_m):
			loose(q, "broken")


func hazard(at: Vector3) -> Vector3:
	if not trap.is_empty() and near_flat(at, trap.at, float(trap.r)):
		return trap.at
	for q: Dictionary in coins:
		if not q.held and at.distance_to(q.at) <= float(cfg.gate_m):
			return q.at
	return Vector3.INF


func paint(out: Array) -> void:
	Art.paint(self, out)


func glows() -> Array:
	if not coins.is_empty():
		return [{"at":coins[0].at, "c":Art.PINK, "e":1.54, "r":2.08}]
	return []
