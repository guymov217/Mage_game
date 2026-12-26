extends "res://scripts/duel/pairs/pair_forms.gd"
## The first flash lands on the real ray contact. Current can only leave
## through a limb that touches solid ground. Fire divides between the two.
const Arc := preload("res://scripts/duel/pairs/arc_path.gd")
const Art := preload("res://scripts/duel/pairs/shock_fire_art.gd")
var strokes := []
var flares := []
var poles := []
var sunrise := []
var _beats := {}
var _next := 0.0
var _pulse := 0
var _shot := false
var _stepping: Fighter
var _return := {}


func release_look() -> Dictionary:
	return {"chunks": [Art.GOLD, Art.COPPER], "sparks": [Art.WHITE, Art.GOLD], "light": Art.GOLD, "n": 16}


func busy() -> bool:
	return _shot or not _return.is_empty() or not strokes.is_empty() or not flares.is_empty() or not poles.is_empty() or not sunrise.is_empty()


func bolt() -> void:
	_shot = true
	cue("prism_ray", ev.tip)


func burst() -> void:
	sunrise = [ev.tip, float(cfg.burst_m), deg_to_rad(float(cfg.fan_deg))]
	cue("prism_split", ev.tip)


func nova() -> void:
	sunrise = [feet_point() + UP * 0.32, float(cfg.nova_m), PI]
	cue("charge_hum_rise", feet_point())


func wall() -> void:
	poles = row(int(cfg.wall_n), float(cfg.wall_half_m))
	lasting = not poles.is_empty()
	if lasting:
		_next = float(cfg.arm_s)
		cue("charge_hum_rise", poles[poles.size() / 2])


func raise() -> void:
	var base := spot_ahead()
	if base.is_finite():
		poles.append(base)
		lasting = true
		_next = float(cfg.arm_s)
		cue("fuse_light", base)


func rune() -> void:
	var base := spot_ahead()
	if base.is_finite():
		set_trap(base, float(cfg.rune_m))
		cue("rune_carve", base)


func imbue() -> void:
	set_coat(_catch)
	cue("fuse_light", source.torso.global_position)


func _catch(h: HitEvent, limb: VoxelPart) -> void:
	if retired or not is_instance_valid(limb):
		return
	coat = 0.0
	note("shed")
	# Return current on the following physics step, outside HitQueue.
	_return = {"at": limb.global_position, "slot": h.caster_id}


func _reply() -> void:
	var sender := _return
	_return = {}
	if not home.live() or not is_instance_valid(source) or not source.alive:
		return
	var at: Vector3 = sender.at
	for item: Array in near(at, float(cfg.grab_m)):
		var f: Fighter = item[0]
		if f is Creature or f.slot == sender.slot:
			_to_body(at, f, item[2].global_position)
			return
	# A distant hit sheds the coat but cannot reach across the courtyard.
	_flash(at, at + UP * 0.55, 0.42)


## Test actual rotated bounds. A raised leg, a shelf under one knee and a
## missing shin are different situations even when on_ground is the same.
func contact(f: Fighter) -> Dictionary:
	if f.in_air() and not f is Creature:
		return {}
	var best := {}
	var low := INF
	for part: VoxelPart in f.parts:
		if not is_instance_valid(part) or part.missing or part.severed:
			continue
		var y := part.low_y()
		if y >= low:
			continue
		var p := part.global_position
		p.y = y
		var floor_ := ground(p, float(cfg.floor_m) + 0.05)
		if not floor_.is_finite() or absf(y - floor_.y) > float(cfg.floor_m):
			continue
		low = y
		var local := part.to_local(p + UP * 0.035).clamp(-part.half_ext, part.half_ext)
		best = {"part": part, "at": part.to_global(local), "floor": floor_}
	return best


func _flash(a: Vector3, b: Vector3, k: float) -> void:
	strokes.append({"a": a, "b": b, "k": k, "born": age})


func _flare(p: VoxelPart, at: Vector3, kind: String) -> void:
	flares.append({"part": p, "offset": p.to_local(at), "kind": kind, "born": age})


func _event(f: Fighter, p: VoxelPart, at: Vector3, way: Vector3, k: float, heat: float, entry: bool) -> HitEvent:
	var h := blow(f, p, at, way, budget * k * float(cfg.entry_k if entry else cfg.exit_k),
		"lightning" if entry else "fire", "burn", heat)
	if h != null:
		h.set_meta(&"school_trial", true)
		h.set_meta(&"bone_safe", true)
		if entry:
			h.charge_e = float(cfg.charge_k) * k
			eats(h, float(cfg.pit_m) * sqrt(k))
	return h


func _through(hit: Dictionary, k: float, reverse := false) -> void:
	var f: Fighter = hit.f
	var p: VoxelPart = hit.part
	if not is_instance_valid(p) or p.severed or p.missing or DuelDodge.passing(f):
		return
	var id := f.get_instance_id()
	var first := not _beats.has(id)
	if not first and (spec.form != "beam" or int(_beats[id]) >= int(cfg.beam_beats)):
		return
	var foot := contact(f)
	var wet: bool = hit.kind == "wet" or (not foot.is_empty() and home.soaked(foot.floor))
	var start: Vector3 = hit.at
	var way: Vector3 = hit.a.direction_to(start)
	if way.is_zero_approx():
		way = flat_aim()
	var end := foot.duplicate()
	if reverse and not foot.is_empty():
		p = foot.part
		start = foot.at
		way = UP
		var top := f.head if is_instance_valid(f.head) and not f.head.missing and not f.head.severed else f.torso
		end = {"part": top, "at": top.global_position + UP * top.half_ext.y * 0.86}
	var total := 0.0 if wet else float(share.get("fire", 0.0)) * k
	var in_heat := total * float(cfg.heat_entry)
	var out_heat := total - in_heat if not end.is_empty() else 0.0
	# CreatureDirector tests each protected part itself. Submit its full
	# thermal dose as a single contact so a hidden puzzle part stays hidden.
	if _event(f, p, start, way, k, in_heat + (out_heat if f is Creature else 0.0), true) == null:
		return
	_beats[id] = int(_beats.get(id, 0)) + 1
	note("entry", start)
	if not wet:
		_flare(p, start, "ember")
	if not end.is_empty():
		var exit_at: Vector3 = end.at
		_flash(start, exit_at, 0.78)
		if wet:
			_flare(foot.part, foot.at, "steam")
			cue("steam_hiss", foot.at)
			note("steam", foot.at)
		else:
			if not f is Creature:
				_event(f, end.part, exit_at, UP if not reverse else Vector3.DOWN, k, out_heat, false)
			_flare(end.part, exit_at, "crown" if reverse else "hem")
			note("exit", exit_at)
			cue("fire_in", exit_at)
	else:
		note("airborne", f)
	note("heat", float(told.get("heat", 0.0)) + in_heat + out_heat)
	if first:
		var d := way.slide(UP).normalized()
		var step := float(cfg.recoil_mps) * (1.0 if spec.form == "beam" else k)
		var climbs: bool = not wet and not reverse and not foot.is_empty()
		pay_off(f, (flat_aim() if d.is_zero_approx() else d) + UP * 0.12, step,
			{"kind":"flame" if climbs else "smoulder", "top":0.59, "climb_s":0.48, "burn_s":0.66, "linger_s":1.15}, "lightning")


func _resolve(hit: Dictionary, k: float, reverse := false) -> void:
	_flash(hit.a, hit.at, 1.0 if k > 0.3 or spec.form == "beam" else 0.58)
	if hit.f != null:
		_through(hit, k, reverse)
	elif hit.kind in ["metal", "pool", "ground", "wall"]:
		home.touch("lightning", "burn", hit.at, 0.0, hit.a, self, source.slot)
		note("surface", hit.kind)
		splash(hit.at, hit.normal, 10, 2.4, 0.055, [Art.GOLD, Art.COPPER], 0.84)
	elif hit.kind == "grounded":
		cue("impact_earth", hit.at)


func _to_body(at: Vector3, f: Fighter, end: Vector3, reverse := false) -> void:
	if at.distance_squared_to(end) < 0.0001:
		at += UP * 0.08
	var segment := Arc.segment(self, at, end, {}, {"f": f}, true)
	_resolve(segment, 1.0, reverse)


func _fan() -> void:
	var centre: Vector3 = sunrise[0]
	for item: Array in near(centre, float(sunrise[1])):
		var f: Fighter = item[0]
		var part: VoxelPart = item[2]
		var way := centre.direction_to(part.global_position)
		if flat_aim().angle_to(way.slide(UP)) > float(sunrise[2]):
			continue
		_to_body(centre, f, part.global_position)


func _gate() -> void:
	var rod := spec.form == "raise"
	var reach := float(cfg.rod_m) if rod else float(cfg.gate_m)
	for foot: Vector3 in poles:
		var best := INF
		var target: Fighter
		var end := Vector3.ZERO
		var from := foot + UP * (float(cfg.rod_height_m) if rod else 0.94)
		for item: Array in near(foot + UP * 0.68, reach):
			var f: Fighter = item[0]
			if _beats.has(f.get_instance_id()) or DuelDodge.passing(f):
				continue
			var point: Vector3 = item[2].global_position
			if rod:
				var sole := contact(f)
				if sole.is_empty():
					continue
				point = sole.at
			var gap := point.distance_squared_to(foot)
			if gap < best and sees(from, point):
				target = f
				best = gap
				end = point
		if target != null:
			_to_body(from, target, end)


func _held(dt: float) -> void:
	held += dt
	if held > spec.duration_s or (ev.held_fn.is_valid() and not bool(ev.held_fn.call())) or not source.alive:
		held = -1.0
		return
	if age < _next or _pulse >= int(cfg.beam_beats):
		return
	_pulse += 1
	_next = age + float(cfg.beam_step_s)
	var wand := ev.caster.tip()
	var mark: Vector3 = ev.aim_fn.call() if ev.aim_fn.is_valid() else ev.lock_point
	cue("fuse_spit", wand)
	for link: Dictionary in Arc.shoot(self, wand, wand.direction_to(mark), float(cfg.beam_m)):
		_resolve(link, float(link.k) / int(cfg.beam_beats))


func work(dt: float) -> void:
	strokes = strokes.filter(func(s): return age - s.born < float(cfg.flash_s))
	flares = flares.filter(func(s): return age - s.born < float(cfg.flare_s) and is_instance_valid(s.part))
	if retired or age >= spec.duration_s:
		poles.clear()
	if not _return.is_empty():
		_reply()
	if _shot:
		_shot = false
		for hit: Dictionary in Arc.shoot(self, ev.tip, ev.aim_dir, float(cfg.beam_m)):
			_resolve(hit, float(hit.k))
	if not sunrise.is_empty():
		if not told.has("fan"):
			note("fan")
			_fan()
		if age > float(cfg.flash_s):
			sunrise.clear()
	if not poles.is_empty() and age >= _next:
		_next = age + float(cfg.gate_step_s)
		_gate()
	if held >= 0.0:
		_held(dt)
	var f := sprung()
	# Wait for the physics space to register the landing before tracing
	# from the rune up through the body. A vanished step spends no rune.
	if f != _stepping:
		_stepping = f
		return
	if f != null and not contact(f).is_empty():
		var at: Vector3 = trap.at + UP * 0.055
		trap.clear()
		_to_body(at, f, f.torso.global_position, true)


func felt(school: String, at: Vector3, r: float, _energy: float, _from: Vector3) -> void:
	if school != "earth":
		return
	var before := poles.size()
	poles = poles.filter(func(p): return Geometry3D.get_closest_point_to_segment(at, p, p + UP * float(cfg.rod_height_m)).distance_to(at) > r + float(cfg.foot_m))
	if not trap.is_empty() and at.distance_to(trap.at) <= r + float(trap.r):
		trap.clear()
		before += 1
	if before > poles.size():
		note("grounded", at)
		cue("impact_earth", at)
		splash(at, UP, 12, 1.9, 0.092, [Art.COPPER, Art.GOLD], 0.62)


func hazard(at: Vector3) -> Vector3:
	for base: Vector3 in poles:
		if base.distance_to(at) <= (float(cfg.rod_m) if spec.form == "raise" else 1.75):
			return base
	return Vector3.INF


func paint(out: Array) -> void:
	Art.paint(self, out)


func glows() -> Array:
	if not strokes.is_empty():
		return [{"at":strokes.back().b, "c":Art.GOLD, "e":2.6, "r":2.35}]
	if not poles.is_empty():
		return [{"at":poles[0] + UP, "c":Art.GOLD, "e":1.9, "r":3.15}]
	return []
