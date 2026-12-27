extends "res://scripts/duel/pairs/pair_forms.gd"
## Fire → Psychic. The body always faces the ordinary fire contact.
## The one short reversal requires both a line of sight and a live flame.
const Mind := preload("res://scripts/duel/pairs/mind_motion.gd")
const Sight := preload("res://scripts/duel/pairs/psychic_sight.gd")
const Arc := preload("res://scripts/duel/pairs/arc_path.gd")
const Art := preload("res://scripts/duel/pairs/panic_art.gd")
var posts := []
var wave := {}
var ray := {}
var embers := []
var beats := {}
var _unseen := {}
var _reply := {}
var _next := 0.0
var _beat_due := 0.0
var _steps := 0


func start() -> void:
	court.hits.landed.connect(_landed)
	super()


func release_look() -> Dictionary:
	return {"chunks": [Art.COAL, Art.FIRE], "sparks": [Art.HONEY, Art.SILK], "light": Art.FIRE, "n": 17}


func busy() -> bool:
	return not embers.is_empty() or not posts.is_empty() or not wave.is_empty() or not _reply.is_empty() or Mind.busy(self)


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
	if retired or p.has_meta(&"cooled"):
		return
	if p.ward_hit:
		note("ward")
		return
	if hit.get("fighter") != null:
		_light(hit.fighter, hit.part, hit.at, hit.dir, hit.at - hit.dir * 1.32, p.has_meta(&"dispelled"))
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


func _shed(h: HitEvent, p: VoxelPart) -> void:
	if retired or coat <= 0.0 or not is_instance_valid(p):
		return
	coat = 0.0
	_reply = {"at": p.global_position, "slot": h.caster_id}
	note("shed", p)


func _grab() -> void:
	if not is_instance_valid(source):
		return
	if coat > 0.0:
		for w: Wizard in court.wizards:
			if is_instance_valid(w) and source.grabbed_by == w:
				coat = 0.0
				_reply = {"at": source.torso.global_position, "slot": w.f.slot}
				note("shed", w.f)
				break
	if _reply.is_empty():
		return
	var a: Vector3 = _reply.at
	for f: Fighter in others():
		if not f is Creature and f.slot != _reply.slot:
			continue
		var p := brushes(f, a, float(cfg.coat_m))
		if p != null and sees(a, p.global_position):
			_light(f, p, p.global_position, a.direction_to(p.global_position), a)
			break
	_reply.clear()


func _light(f: Fighter, p: VoxelPart, at: Vector3, way: Vector3, eye: Vector3, dispelled := false) -> void:
	if retired or not home.can_hit(f) or not is_instance_valid(p) or p.missing or p.severed or DuelDodge.passing(f):
		return
	if f == source or (not f is Creature and friend(f)):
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
	var heat := 0.0 if wet else float(cfg.heat) * clampf(float(share.fire), 0.48, 1.0) * (1.0 if spec.form != "beam" else (0.56 if n == 0 else 0.11))
	var h := blow(f, p, at, way, budget * k * 0.74, "fire", "burn", heat)
	if h == null:
		return
	h.set_meta(&"bone_safe", true)
	h.set_meta(&"school_trial", true)
	h.set_meta(&"mind_cast", cast_id)
	beats[id] = n + 1
	eats(h, float(cfg.pit_m) * sqrt(k))
	if n > 0:
		return
	var push := way.slide(UP).normalized()
	if push.is_zero_approx():
		push = flat_aim()
	pay_off(f, push, float(cfg.recoil_mps), {"kind": "smoulder", "burn_s": 0.12 if wet else 0.43, "linger_s": 0.62}, "fire")
	note("entry", at)
	cue("steam_hiss" if wet else "fire_in", at)
	if wet:
		note("wet", p)
		return
	var seen := not dispelled and Sight.sees(self, f, eye, spec.form == "rune")
	if not seen:
		note("averted", f)
	# A creature room resolves its own strike. Wizard contacts wait
	# until the queue confirms the hit and its surviving part.
	if f is Creature:
		_start_fire(f, p, h.point, seen)
	else:
		h.set_meta(&"saw_fire", seen)


func _landed(h: HitEvent, f: Fighter, p: VoxelPart, result: Dictionary) -> void:
	if retired or int(h.get_meta(&"mind_cast", -1)) != cast_id or not h.has_meta(&"saw_fire"):
		return
	if result.is_empty() or result.get("blocked", false) or result.get("clot", false):
		return
	_start_fire(f, p, h.point, h.get_meta(&"saw_fire"))


func _start_fire(f: Fighter, p: VoxelPart, at: Vector3, seen: bool) -> void:
	if not home.can_hit(f) or not is_instance_valid(p) or p.severed or p.missing or Arc.wet(self, f):
		return
	var spot := Fire.add_spot(p, "fire", float(cfg.burn_s) * clampf(float(share.fire), 0.52, 1.0), at)
	if spot.is_empty():
		return
	var panic := seen and not _unseen.has(f.get_instance_id()) and Mind.invert(self, f, Mind.span(self), true)
	var dodge := DuelDodge.of_fighter(f) if not f is Creature else null
	var jumps := dodge.jumps if dodge != null else 0
	embers.append({"f": f, "p": p, "spot": spot, "at": at, "panic": panic, "jumps": jumps, "fanned": false,
		"end": age + float(cfg.burn_s) + float(cfg.fan_s)})
	note("burn", p)
	if panic:
		note("panic", f)
		cue("snow_glint", at)


func _clear(e: Dictionary, quenched := false) -> void:
	if is_instance_valid(e.f):
		Mind.clear_cast(self, e.f)
		if quenched:
			for p: VoxelPart in e.f.parts:
				if is_instance_valid(p) and not p.severed and not p.missing:
					Matter.douse_part(p)
			note("doused", e.at)
	e.panic = false
	embers.erase(e)


func _follow(e: Dictionary) -> void:
	if not is_instance_valid(e.f) or not home.can_hit(e.f) or not is_instance_valid(e.p) or e.p.missing or e.p.severed:
		_clear(e)
		return
	var f: Fighter = e.f
	if Arc.wet(self, f):
		_clear(e, true)
		return
	if age >= float(e.end) or e.spot not in e.p.spots or float(e.spot.t) <= 0.0:
		_clear(e)
		return
	e.at = Fire.spot_world(e.p, e.spot)
	e.panic = Mind.owns(self, f)
	if not e.panic or f is Creature or e.fanned:
		return
	var dodge := DuelDodge.of_fighter(f)
	if dodge != null and dodge.jumps > int(e.jumps):
		e.fanned = true
		e.spot.t = minf(float(e.end) - age, float(e.spot.t) + float(cfg.fan_s))
		splash(e.at, UP, 15, 2.48, 0.057, [Art.FIRE, Art.SILK], 1.71)
		note("fanned", e.at)


func _fan() -> void:
	note("fan")
	for item: Array in near(wave.a, float(wave.r)):
		var p: VoxelPart = item[2]
		var d: Vector3 = wave.a.direction_to(p.global_position)
		if flat_aim().angle_to(d.slide(UP)) <= float(wave.arc):
			_light(item[0], p, p.global_position, d, wave.a)


func _pillars() -> void:
	var column := spec.form == "raise"
	for foot: Vector3 in posts:
		var start := foot + UP * 0.72
		for item: Array in near(start, float(cfg.column_m) if column else float(cfg.gate_m)):
			var p: VoxelPart = item[2]
			_light(item[0], p, p.global_position, start.direction_to(p.global_position), start)


func work(dt: float) -> void:
	if retired:
		return
	if not is_instance_valid(source) or not source.alive:
		retire()
		return
	_grab()
	if age >= spec.duration_s:
		posts.clear()
	if not wave.is_empty():
		if not told.has("fan"):
			_fan()
		if age >= float(cfg.flash_s):
			wave.clear()
	if not posts.is_empty() and age >= _next and (spec.form != "raise" or age >= float(cfg.wind_s)):
		_next = age + float(cfg.gate_step_s)
		_pillars()
	var f := sprung(true)
	if f != null:
		var p := leg(f)
		var eye: Vector3 = trap.at + UP * 0.15
		if p != null and sees(eye, p.global_position):
			trap.clear()
			_light(f, p, p.global_position, UP, eye)
	ray = stream(dt)
	if not ray.is_empty() and age >= _beat_due and _steps < int(cfg.beam_beats):
		_steps += 1
		_beat_due = age + float(cfg.beam_step_s)
		if ray.hit.get("fighter") != null:
			_light(ray.hit.fighter, ray.hit.part, ray.to, ray.dir, ray.from)
		elif ray.hit.has("collider"):
			_prop(ray.hit.collider, ray.to)
	for e: Dictionary in embers.duplicate():
		_follow(e)


func rain_on(f: Fighter, at: Vector3, r: float) -> void:
	for e: Dictionary in embers.duplicate():
		if e.f == f and is_instance_valid(f) and ((e.at as Vector3).distance_to(at) <= r or brushes(f, at, r) != null):
			_clear(e, true)


func water(at: Vector3, r: float) -> void:
	var changed := false
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and not p.has_meta(&"cooled") and p.pos.distance_to(at) <= r + p.radius:
			p.vel = p.vel.rotated(UP, float(cfg.deflect_rad)) * 0.64
			p.set_meta(&"cooled", true)
			note("deflected", p.pos)
			changed = true
	for e: Dictionary in embers.duplicate():
		if is_instance_valid(e.f) and brushes(e.f, at, r) != null and sees(at, e.at):
			_clear(e, true)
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


func lit_segment(_a: Vector3, b: Vector3, _width: float, skin: Fighter) -> void:
	if is_instance_valid(skin):
		_relief(skin, b)


func _relief(f: Fighter, at: Vector3) -> void:
	_unseen[f.get_instance_id()] = true
	if not Mind.owns(self, f):
		return
	Mind.clear_cast(self, f)
	for e: Dictionary in embers:
		if e.f == f:
			e.panic = false
	note("clear", at)
	cue("snow_glint", at)


func felt(school: String, at: Vector3, r: float, _energy: float, _from: Vector3) -> void:
	if retired or school != "light":
		return
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and p.pos.distance_to(at) <= r + p.radius:
			p.set_meta(&"dispelled", true)
	for f: Fighter in others():
		if struck.has(f.get_instance_id()) and brushes(f, at, r) != null and sees(at, f.torso.global_position):
			_relief(f, at)


func retire() -> void:
	super()
	for e: Dictionary in embers.duplicate():
		_clear(e)
	_reply.clear()
	held = -1.0
	coat = 0.0
	ray.clear()
	wave.clear()
	posts.clear()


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
