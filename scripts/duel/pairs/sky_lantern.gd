extends "res://scripts/duel/pairs/pair_forms.gd"
## Fire then Levitation. The victim's actual fire is the burner.
## Water leaves the weightless interval intact; gravity ends it.
const Art := preload("res://scripts/duel/pairs/sky_lantern_art.gd")
const Lift := preload("res://scripts/duel/pairs/sky_lift.gd")
const Arc := preload("res://scripts/duel/pairs/arc_path.gd")
var lifts := []
var beats := {}
var posts := []
var wave := {}
var ray := {}
var _next := 0.0
var _beat_due := 0.0
var _steps := 0


func release_look() -> Dictionary:
	return {"chunks": [Art.COAL, Art.FIRE], "sparks": [Art.HONEY, Art.SILK], "light": Art.FIRE, "n": 17}


func busy() -> bool:
	return not lifts.is_empty() or not posts.is_empty() or not wave.is_empty()


func bolt() -> void:
	var p := throw_body("fire", budget, _land, Art.flight, ev.tip, ev.aim_dir, float(cfg.bolt_mps))
	if p != null:
		p.hits = p.bounces + 1
		p.can_sever = false
	cue("fire_wave", ev.tip)


func _land(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if not hit.get("first", false) or hit.get("curtain", false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit:
		note("ward")
		return
	if hit.get("fighter") != null:
		_light(hit.fighter, hit.part, hit.at, hit.dir)
	else:
		_prop(hit.collider, hit.at)
	splash(hit.at, hit.normal, 14, 3.25, 0.05, [Art.FIRE, Art.HONEY, Art.SILK], 1.1)


func _prop(collider: Object, at: Vector3) -> void:
	var prop := SolidPieces.breakable_of(collider)
	if prop != null and not prop.broken and is_instance_valid(Matter.current):
		Matter.current.contact_prop(prop, at, "fire", null, float(cfg.heat))


func burst() -> void:
	wave = {"a": ev.tip, "r": float(cfg.burst_m), "arc": deg_to_rad(float(cfg.fan_deg))}
	cue("fire_wave", ev.tip)


func nova() -> void:
	wave = {"a": feet_point() + UP * 0.62, "r": float(cfg.nova_m), "arc": PI}
	cue("wildfire_blast", wave.a)


func wall() -> void:
	posts = row(int(cfg.wall_n), float(cfg.wall_half_m))
	lasting = not posts.is_empty()
	if lasting:
		cue("fire_in", posts[posts.size() >> 1])


func raise() -> void:
	var foot := spot_ahead()
	if foot.is_finite():
		posts.append(foot)
		lasting = true
		cue("fire_in", foot)


func rune() -> void:
	var foot := spot_ahead()
	if foot.is_finite():
		set_trap(foot, float(cfg.rune_m))
		cue("rune_carve", foot)


func imbue() -> void:
	set_coat(_shed)
	cue("fuse_light", source.torso.global_position)


func _shed(_h: HitEvent, p: VoxelPart) -> void:
	if coat > 0.0 and is_instance_valid(p):
		splash(p.global_position, UP, 12, 2.3, 0.054, [Art.FIRE, Art.SILK], 1.03)
		note("shed")


func _light(f: Fighter, p: VoxelPart, at: Vector3, way: Vector3) -> void:
	if not home.can_hit(f) or not is_instance_valid(p) or p.missing or p.severed or DuelDodge.passing(f):
		return
	if way.is_zero_approx():
		way = flat_aim()
	var id := f.get_instance_id()
	var n := int(beats.get(id, 0))
	if n > 0 and (spec.form != "beam" or n >= int(cfg.beam_beats)):
		return
	if warded(f, way, at, "fire"):
		return
	var k := 1.0 / int(cfg.beam_beats) if spec.form == "beam" else 1.0
	var wet := Arc.wet(self, f)
	var heat := 0.0 if wet else float(cfg.heat) * (1.0 if spec.form != "beam" else (0.56 if n == 0 else 0.11))
	var h := blow(f, p, at, way, budget * k * 0.75, "fire", "burn", heat)
	if h == null:
		return
	h.set_meta(&"bone_safe", true)
	h.set_meta(&"school_trial", true)
	beats[id] = n + 1
	eats(h, float(cfg.pit_m) * sqrt(k))
	if n > 0:
		return
	var push := way.slide(UP).normalized()
	if push.is_zero_approx():
		push = flat_aim()
	if spec.form == "rune":
		push = UP
	pay_off(f, push, float(cfg.recoil_mps), {"kind": "smoulder", "burn_s": 0.12 if wet else 0.47, "linger_s": 0.71}, "fire")
	note("entry", at)
	cue("steam_hiss" if wet else "fire_in", at)
	if wet:
		note("wet")
	Lift.start(self, f)


func _fan() -> void:
	note("fan")
	for item: Array in near(wave.a, float(wave.r)):
		var p: VoxelPart = item[2]
		var d: Vector3 = wave.a.direction_to(p.global_position)
		if flat_aim().angle_to(d.slide(UP)) <= float(wave.arc):
			_light(item[0], p, p.global_position, d)


func _pillars() -> void:
	var column := spec.form == "raise"
	for foot: Vector3 in posts:
		if column:
			Lift.debris(self, foot)
		var start := foot + UP * 0.72
		for item: Array in near(start, float(cfg.column_m) if column else float(cfg.gate_m)):
			var p: VoxelPart = item[2]
			_light(item[0], p, p.global_position, start.direction_to(p.global_position))


func work(dt: float) -> void:
	if retired or age >= spec.duration_s:
		posts.clear()
	if not wave.is_empty():
		if not told.has("fan"):
			_fan()
		if age >= float(cfg.flash_s):
			wave.clear()
	if not posts.is_empty() and age >= _next:
		_next = age + float(cfg.gate_step_s)
		_pillars()
	if coat > 0.0:
		Lift.brake(self, dt)
	var f := sprung()
	if f != null:
		var p := leg(f)
		if p != null and sees(trap.at + UP * 0.15, p.global_position):
			trap.clear()
			_light(f, p, p.global_position, UP)
	ray = stream(dt)
	if not ray.is_empty() and age >= _beat_due and _steps < int(cfg.beam_beats):
		_steps += 1
		_beat_due = age + float(cfg.beam_step_s)
		if ray.hit.get("fighter") != null:
			_light(ray.hit.fighter, ray.hit.part, ray.to, ray.dir)
		elif ray.hit.has("collider"):
			_prop(ray.hit.collider, ray.to)
	for s: Dictionary in lifts.duplicate():
		if not Lift.advance(self, s, dt):
			lifts.erase(s)
			note("released", s.at)


func water(at: Vector3, r: float) -> void:
	var changed := false
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and not p.has_meta(&"cooled") and p.pos.distance_to(at) <= r + p.radius:
			p.vel = p.vel.rotated(UP, float(cfg.deflect_rad)) * 0.64
			p.set_meta(&"cooled", true)
			note("deflected", p.pos)
			changed = true
	for s: Dictionary in lifts:
		if is_instance_valid(s.f) and brushes(s.f, at, r) != null:
			for limb: VoxelPart in s.f.parts:
				if is_instance_valid(limb) and not limb.severed and not limb.missing:
					Matter.douse_part(limb)
			s.heat = 0.0
			s.wet = true
			changed = true
	var count := posts.size()
	posts = posts.filter(func(p): return p.distance_to(at) > r + 0.42)
	if not trap.is_empty() and (trap.at as Vector3).distance_to(at) <= r + float(trap.r):
		trap.clear()
		changed = true
	if coat > 0.0 and is_instance_valid(source) and brushes(source, at, r) != null:
		coat = 0.0
		changed = true
	if changed or posts.size() != count:
		note("doused", at)
		cue("steam_hiss", at)
		splash(at, UP, 8, 1.8, 0.063, [Art.SILK, Color("dddbea")])


func felt(school: String, at: Vector3, r: float, _energy: float, _away: Vector3) -> void:
	if school != "gravity":
		return
	for s: Dictionary in lifts.duplicate():
		if is_instance_valid(s.f) and brushes(s.f, at, r) != null:
			lifts.erase(s)
			note("weight", s.at)
	if coat > 0.0 and is_instance_valid(source) and brushes(source, at, r) != null:
		coat = 0.0
		note("weight", at)


func hazard(at: Vector3) -> Vector3:
	if not trap.is_empty() and near_flat(trap.at, at, float(trap.r)):
		return trap.at
	for foot: Vector3 in posts:
		if near_flat(foot, at, float(cfg.column_m) if spec.form == "raise" else float(cfg.gate_m)):
			return foot
	return Vector3.INF


func paint(out: Array) -> void:
	Art.paint(self, out)


func glows() -> Array:
	return Art.glows(self)
