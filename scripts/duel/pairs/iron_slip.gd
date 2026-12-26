extends "res://scripts/duel/pairs/pair_forms.gd"
## Water first. The steel centre of the jet skips away and turns the
## impact into a short sideways pull. The hand, wand and wet floor
## have separate tests. A magnet can never disarm an oak wand.
const Iron := preload("res://scripts/duel/pairs/iron_sense.gd")
const Skid := preload("res://scripts/duel/pairs/iron_skid.gd")
const Art := preload("res://scripts/duel/pairs/iron_slip_art.gd")
const Contacts := preload("res://scripts/duel/pairs/pair_contacts.gd")
var bed: Zone
var posts := []
var tugs := []
var loose := []
var ray := {}
var _next := 0.0
var _end := 0.0
var _reply := {}
var _seen := {}


func start() -> void:
	bed = Zone.new(self, 8.0)
	lasting = true
	super()


func release_look() -> Dictionary:
	return {"chunks":[Art.SEA, Art.STEEL], "sparks":[Art.FOAM, Art.FLASH], "light":Art.FOAM, "n":17}


func busy() -> bool:
	return not loose.is_empty() or not tugs.is_empty() or not bed.cells.is_empty() or not posts.is_empty() or not _reply.is_empty()


func _pour(at: Vector3, width: float) -> void:
	var foot := ground(at)
	if foot.is_finite() and sees(at, foot + UP * 0.065):
		bed.pour(foot, width)
		_end = age + float(cfg.wet_floor_s)


func wet_at(at: Vector3) -> bool:
	return not retired and bed.has(at) and (ice == null or not ice.has(at))


func _send(d: Vector3, k: float) -> void:
	var p := throw_body("water", budget * k, _hit.bind(k), Art.jet, ev.tip, d, float(cfg.speed_mps))
	if p != null:
		p.hits = p.bounces + 1
		p.can_sever = false


func bolt() -> void:
	_send(ev.aim_dir, 1.0)
	cue("rain_blown", ev.tip)


func burst() -> void:
	for i in range(-1, 2):
		_send(ev.aim_dir.rotated(UP, i * deg_to_rad(float(cfg.fan_deg))), 1.0 / 3.0)
	cue("rain_blown", ev.tip)


func _hit(p: SolidPieces.Piece, hit: Dictionary, k: float) -> void:
	if retired or not hit.get("first", false) or hit.get("curtain", false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit:
		note("ward")
		return
	if hit.get("fighter") != null:
		_jet(hit.fighter, hit.part, hit.at, hit.dir, k)
	else:
		_pour(hit.at + hit.normal * 0.12, float(cfg.wet_m))
		var b := SolidPieces.breakable_of(hit.get("collider"))
		if is_instance_valid(b) and is_instance_valid(Matter.current):
			Matter.current.contact_prop(b, hit.at, "water")


func wall() -> void:
	posts = row(int(cfg.wall_n), float(cfg.wall_half_m))
	_next = float(cfg.arm_s)
	for base: Vector3 in posts:
		_pour(base + UP * 0.13, 0.48)
	if not posts.is_empty():
		cue("rain_blown", posts[posts.size() >> 1])


func raise() -> void:
	var base := spot_ahead()
	if base.is_finite():
		posts.append(base)
		_pour(base + UP * 0.2, 0.76)
		_next = 0.15
		cue("brand_rack", base)


func rune() -> void:
	var base := spot_ahead()
	if base.is_finite():
		set_trap(base, float(cfg.rune_m))
		_pour(base + UP * 0.15, float(cfg.rune_m))
		cue("rune_carve", base)


func nova() -> void:
	posts.append(feet_point())
	cue("bubble_out", ev.tip)


func imbue() -> void:
	set_coat(_shed)
	cue("rain_blown", ev.tip)


func _shed(h: HitEvent, p: VoxelPart) -> void:
	if is_instance_valid(p):
		_reply = {"slot":h.caster_id, "at":p.global_position}
	note("shed")


func _target(at: Vector3, d: Vector3, f: Fighter) -> Vector3:
	var aim := Iron.nearest(self, at, Iron.targets(self, f), float(cfg.iron_m))
	if aim.is_finite():
		return aim
	# Nothing ferrous nearby. The steel plug of the jet itself skips
	# sideways and becomes the visible anchor on the wet floor.
	var out := d.cross(UP).normalized()
	if out.is_zero_approx():
		out = flat_aim().cross(UP)
	for offset: Vector3 in [-out, out, -flat_aim()]:
		var foot := ground(at + offset * float(cfg.magnet_m))
		if foot.is_finite() and sees(at, foot + UP * 0.15):
			return foot + UP * 0.15
	return at + UP * 0.11


func _jet(f: Fighter, p: VoxelPart, at: Vector3, d: Vector3, k: float) -> void:
	if not home.can_hit(f) or not is_instance_valid(p) or p.missing or p.severed or DuelDodge.passing(f) or (not f is Creature and friend(f)):
		return
	if struck.has(f.get_instance_id()) or warded(f, d, at, "water"):
		return
	var h := blow(f, p, at, d, budget * k * 0.68, "water")
	if h == null:
		return
	h.set_meta(&"school_trial", true)
	h.set_meta(&"bone_safe", true)
	eats(h, float(cfg.pit_m) * sqrt(k))
	var wet := float(cfg.wet) * clampf(sqrt(spec.power), 0.54, 1.1)
	var side := ""
	var w: Weapon
	var grip: VoxelPart
	if not f is Creature:
		side = "L" if f.weapons.get("L") != null else "R"
		w = f.weapons.get(side)
		grip = f.arm[side].fore
	var plate := Iron.armour(f)
	if is_instance_valid(Matter.current):
		Matter.current.wet_part(p, wet)
		if is_instance_valid(plate):
			Matter.current.wet_part(plate, wet)
		if not f is Creature:
			ClothLayer.soak(f, p, at, wet)
			if is_instance_valid(grip) and grip.global_position.distance_to(at) <= float(cfg.mist_m) and sees(at, grip.global_position):
				Matter.current.wet_part(grip, wet)
		Contacts.wet(self, f, at)
	var centre := f.torso.global_position
	var start := w.global_position if is_instance_valid(w) else centre
	var goal := _target(start, d, f)
	_pour(start, float(cfg.wet_m))
	if not f is Creature and is_instance_valid(grip):
		_pour(grip.global_position, float(cfg.wet_m) * 0.83)
	var toward := (goal - start).slide(UP).normalized()
	if toward.is_zero_approx():
		toward = flat_aim()
	if spec.form == "beam":
		for i in 4:
			var spot := start + toward * (0.65 * i)
			if sees(start, spot):
				_pour(spot, 0.69)
	var pull_part := plate if is_instance_valid(plate) else p
	var t := {"f":f, "part":pull_part, "goal":goal, "side":side, "wand":w, "dir":toward, "born":age, "live":true, "tried":false}
	tugs.append(t)
	var speed := float(cfg.kick_mps) * clampf(sqrt(spec.power * k), 0.74, 1.18)
	pay_off(f, d + UP * 0.13, speed / Tuning.f("knockback.gain_hit"), Art.print_of(), "water")
	splash(at, UP, 17, 2.67, 0.068, [Art.FOAM, Art.SEA, Art.STEEL], 0.44)
	cue("brand_clang", at)
	note("wash", at)


func iron_sites(list: Array, ignore: Fighter) -> void:
	for t: Dictionary in tugs:
		if t.live and t.f != ignore:
			list.append({"at":t.goal, "magnet":true, "caster":source})


func _pull(t: Dictionary, dt: float) -> void:
	var f := t.f as Fighter
	var p := t.part as VoxelPart
	if not t.live or age >= t.born + float(cfg.magnet_s) or not home.can_hit(f) or not is_instance_valid(p) or p.severed or p.missing:
		t.live = false
		tugs.erase(t)
		return
	if not sees(p.global_position, t.goal):
		return
	if not t.tried and age >= t.born + float(cfg.tremble_s):
		t.tried = true
		var s := Skid.let_go(self, t)
		if not s.is_empty():
			loose.append(s)
	var d: Vector3 = (t.goal - p.global_position).slide(UP)
	if d.length_squared() > 0.025:
		var gain := Tuning.f("combo.payload_share") * clampf(spec.power, 0.27, 1.13) * float(home.room.yields(f))
		var dv := (d * 3.5 - p.linear_velocity.slide(UP)).limit_length(float(cfg.draw_mps2) * dt * gain)
		if not p.freeze:
			p.apply_central_impulse(dv * p.mass)
			told["tug_Ns"] = float(told.get("tug_Ns", 0.0)) + dv.length() * p.mass
		if not t.tried and not f is Creature:
			var fore: VoxelPart = f.arm[t.side].fore
			if is_instance_valid(fore) and not fore.severed:
				fore.apply_central_impulse(d.normalized() * sin((age - t.born) * 96.0) * fore.mass * dt * 11.4)
	for shot: SolidPieces.Piece in court.solid.live():
		if not shot.in_flight() or (shot.school != "metal" and not shot.has_meta(&"iron_edge")) or shot.caster == source or shot.pos.distance_to(t.goal) > 0.63:
			continue
		if not sees(shot.pos, t.goal):
			continue
		var other: Variant = shot.get_meta(&"unique_pair", null) if shot.has_meta(&"unique_pair") else null
		if is_instance_valid(other) and other.has_method(&"caught_magnet"):
			other.caught_magnet(shot, t.goal)
			note("caught_iron", t.goal)


func _gate(foot: Vector3, r: float) -> void:
	var at := foot + UP * 0.87
	for item: Array in near(at, r):
		var p: VoxelPart = item[2]
		var d := at.direction_to(p.global_position)
		_jet(item[0], p, p.global_position, d if not d.is_zero_approx() else flat_aim(), 0.87)


func _sleeves() -> void:
	for item: Array in near(source.torso.global_position, float(cfg.claw_m)):
		var f: Fighter = item[0]
		if _seen.has(f.get_instance_id()):
			continue
		if f == source.grabbed_by or (not _reply.is_empty() and f.slot == _reply.slot):
			_seen[f.get_instance_id()] = true
			var p: VoxelPart = item[2]
			_jet(f, p, p.global_position, source.torso.global_position.direction_to(p.global_position), 0.78)
	_reply.clear()


func work(dt: float) -> void:
	if retired or not home.live():
		for s: Dictionary in loose:
			Skid.retrieve(s)
		loose.clear()
		tugs.clear()
		posts.clear()
		_reply.clear()
		bed.cells.clear()
		bed.pours.clear()
		held = -1.0
		return
	if coat > 0.0:
		_sleeves()
	else:
		_reply.clear()
	if spec.form == "nova" and not posts.is_empty():
		_gate(posts[0], float(cfg.nova_m))
		posts.clear()
	elif age > spec.duration_s:
		posts.clear()
	if held >= 0.0:
		ray = stream(dt)
		if not ray.is_empty() and age >= _next:
			_next = age + float(cfg.beam_step_s)
			if ray.hit.get("fighter") != null:
				_jet(ray.hit.fighter, ray.hit.part, ray.hit.at, ray.dir, 0.89)
			var n := ceili((ray.from as Vector3).distance_to(ray.to) / 0.63)
			if not told.has("lane"):
				for i in n:
					_pour(ray.from.lerp(ray.to, float(i + 1) / n), 0.44)
				note("lane")
	if not posts.is_empty() and age >= _next:
		_next = age + float(cfg.wall_shot_s)
		for foot: Vector3 in posts:
			_gate(foot, float(cfg.gate_m) if spec.form == "wall" else float(cfg.rod_m))
	var stepper := sprung(true)
	if stepper != null:
		var base: Vector3 = trap.at
		trap.clear()
		_gate(base, float(cfg.rune_m) + 0.25)
	bed.grow(dt)
	if age >= _end:
		bed.cells.clear()
		bed.pours.clear()
	for t: Dictionary in tugs.duplicate():
		_pull(t, dt)
	for s: Dictionary in loose.duplicate():
		if not Skid.move(self, s, dt):
			loose.erase(s)


func felt(school: String, at: Vector3, r: float, _energy: float, from: Vector3) -> void:
	if school == "ice":
		for p: SolidPieces.Piece in thrown:
			if p.in_flight() and not p.has_meta(&"bent_jet") and at.distance_to(p.pos) <= r + p.radius and sees(at, p.pos):
				var sign_ := -1.0 if from.is_finite() and p.vel.cross(at - from).y < 0.0 else 1.0
				p.vel = p.vel.rotated(UP, sign_ * float(cfg.deflect_rad))
				p.set_meta(&"bent_jet", true)
				note("deflected", p.pos)
	if school == "lightning":
		for t: Dictionary in tugs:
			if t.live and (at.distance_to(t.goal) <= r or (is_instance_valid(t.part) and at.distance_to(t.part.global_position) <= r + 0.37)):
				t.live = false
				note("grounded", at)


func cold(at: Vector3, r: float) -> void:
	var patch := bed.around(at, r)
	if patch.is_empty():
		return
	if ice == null:
		make_ice(float(cfg.ice_s))
	for k: Vector2i in patch:
		var cell: Dictionary = bed.cells[k]
		cell.t = 0.0
		ice.cells[k] = cell
		bed.cells.erase(k)
	for s: Dictionary in loose:
		if ice.has(s.at):
			s.stopped = true
	note("frozen", at)
	cue("ice_grow", at)


func hazard(at: Vector3) -> Vector3:
	for p: Vector3 in posts:
		if near_flat(p, at, float(cfg.rod_m) if spec.form == "raise" else float(cfg.gate_m)):
			return p
	if not trap.is_empty() and near_flat(at, trap.at, float(trap.r)):
		return trap.at
	return Vector3.INF


func paint(out: Array) -> void:
	Art.paint(self, out)


func glows() -> Array:
	if not loose.is_empty():
		return [{"at":loose[0].at + UP * 0.22, "c":Art.FLASH, "e":1.89, "r":2.25}]
	if not tugs.is_empty():
		return [{"at":tugs[0].goal, "c":Art.FOAM, "e":1.54, "r":2.46}]
	return []


func _exit_tree() -> void:
	for s: Dictionary in loose:
		Skid.retrieve(s)
	super()
