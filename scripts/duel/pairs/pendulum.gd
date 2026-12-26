extends "res://scripts/duel/pairs/pair_forms.gd"
## A clockwork gate. The orb can bump, the outward sweep cuts, and the
## pale return is a real opportunity to cross. One zone per cast.
const Arc := preload("res://scripts/duel/pairs/pendulum_arc.gd")
const Art := preload("res://scripts/duel/pairs/pendulum_art.gd")
const Lips := preload("res://scripts/duel/pairs/searing_lips.gd")
var pivots := []
var dropped := []
var ray := {}
var _taps := {}
var _props := {}
var _next_sound := 0.0
var _grabbing := {}
var _passes := {}


func release_look() -> Dictionary:
	return {"chunks": [Art.BRASS, Art.GOLD], "sparks": [Art.WHITE, Art.SILK], "light": Art.SILK, "n": 14}


func busy() -> bool:
	return not pivots.is_empty() or not dropped.is_empty() or not _grabbing.is_empty()


func _hang(at: Vector3, side: Vector3, mode := "park", goal := Vector3.INF, phase := 0.0, factor := 1.0) -> void:
	if not at.is_finite():
		return
	var life := Tuning.f("levitation.hang_s")
	if mode == "sail":
		life += float(cfg.range_m) / float(cfg.drift_mps)
	elif mode == "coat":
		life = minf(life, coat)
	var m := {"at": at, "side": side, "mode": mode, "goal": goal, "phase": phase, "born": age, "end": age + life,
		"scale": factor, "last": Vector3.INF, "seek": age, "held": false, "spent": false, "dull": false,
		"taken": {}, "whistle": -1}
	m.frame = Arc.sample(m, age, cfg)
	pivots.append(m)
	lasting = true


func bolt() -> void:
	_hang(ev.tip, flat_aim().cross(UP), "sail", ev.tip + ev.aim_dir * float(cfg.range_m))
	cue("snow_glint", ev.tip)


func burst() -> void:
	var side := flat_aim().cross(UP)
	var centre := feet_point() + flat_aim() * float(cfg.burst_m)
	for i in range(-1, 2):
		var foot := ground(centre + side * i * float(cfg.spread_m))
		if foot.is_finite():
			var goal := Arc.crown(self, foot)
			if goal.is_finite():
				_hang(ev.tip, side, "spread", goal, (i + 1) / 3.0)
	cue("release_blades", ev.tip)


func beam() -> void:
	super()
	_hang(ev.tip, flat_aim().cross(UP), "tow")
	cue("charge_hum_rise", ev.tip)


func wall() -> void:
	for foot: Vector3 in row(int(cfg.wall_n), float(cfg.wall_half_m)):
		_hang(Arc.crown(self, foot), flat_aim().cross(UP))
	if not pivots.is_empty():
		cue("brand_clang", pivots[pivots.size() >> 1].at)


func nova() -> void:
	var centre := feet_point()
	for foot: Vector3 in ring(int(cfg.nova_n), float(cfg.nova_m)):
		var d := (foot - centre).slide(UP).normalized()
		var goal := Arc.crown(self, foot)
		if goal.is_finite():
			_hang(source.torso.global_position + d * 0.54, d, "spread", goal)
	cue("release_blades", source.torso.global_position)


func rune() -> void:
	var foot := spot_ahead()
	if foot.is_finite():
		set_trap(foot, float(cfg.rune_m))
		cue("rune_carve", foot)


func raise() -> void:
	var foot := spot_ahead()
	if foot.is_finite():
		_hang(Arc.crown(self, foot), flat_aim().cross(UP), "follow")
		cue("brand_clang", foot)


func shoulder() -> Vector3:
	return source.torso.global_position + UP * 0.59 + flat_aim().cross(UP) * 0.47


func imbue() -> void:
	set_coat(_snag)
	_hang(shoulder(), flat_aim(), "coat", Vector3.INF, 0.0, float(cfg.blade_scale))
	cue("release_blades", source.torso.global_position)


func _snag(h: HitEvent, limb: VoxelPart) -> void:
	if not is_instance_valid(limb) or pivots.is_empty() or retired:
		return
	_grabbing = {"slot": h.caster_id, "at": limb.global_position, "end": age + Tuning.f("combo.pendulum.period_s") * 0.65}
	note("shed")


func _answer() -> void:
	if pivots.is_empty() or age > float(_grabbing.end):
		_grabbing.clear()
		return
	var m: Dictionary = pivots.front()
	if not m.frame.cutting:
		return
	var at: Vector3 = _grabbing.at
	for f: Fighter in others():
		if not f is Creature and f.slot != _grabbing.slot:
			continue
		var p := brushes(f, at, float(cfg.reach_m)) if f is Creature else Lips.hand(f, at)
		if p != null and p.global_position.distance_to(at) <= float(cfg.reach_m) and sees(m.at, p.global_position):
			nick(f, p, p.global_position, m.frame.tangent, float(m.frame.speed))
			note("caught", p.part_name)
			coat = 0.0
			m.spent = true
			break
	_grabbing.clear()


func tap_orb(m: Dictionary, d: Vector3) -> bool:
	if d.is_zero_approx():
		return false
	for f: Fighter in others():
		if DuelDodge.passing(f) or _taps.has(f.get_instance_id()) or (not f is Creature and friend(f)):
			continue
		var p := brushes(f, m.at, float(cfg.orb_m))
		if p == null or not sees(m.at, p.global_position):
			continue
		var at := p.to_global(p.to_local(m.at).clamp(-p.half_ext, p.half_ext))
		if warded(f, d, at, "levitation"):
			m.spent = true
			return true
		var j := maxf(Tuning.f("combo.min_body_impact"), budget * float(cfg.touch_k))
		var h := blow(f, p, at, d, j, "levitation")
		if h != null:
			_taps[f.get_instance_id()] = true
			h.set_meta(&"bone_safe", true)
			h.set_meta(&"school_trial", true)
			eats(h, float(cfg.chip_m))
			_step_back(f, d)
			note("thump", p.part_name)
		return true
	return false


func _step_back(f: Fighter, way: Vector3) -> void:
	var d := way.slide(UP).normalized()
	pay_off(f, flat_aim() if d.is_zero_approx() else d, float(cfg.recoil_mps),
		{"kind": "plaster", "colors": [Art.SILK, Art.GOLD], "fill": 0.04, "size": 0.035,
		"climb_s": 0.12, "burn_s": 0.15, "linger_s": 0.31, "top": 0.55, "emit": 1.14}, "levitation")


func nick(f: Fighter, p: VoxelPart, at: Vector3, d: Vector3, speed: float) -> void:
	if not home.can_hit(f) or not is_instance_valid(p) or p.severed or p.missing or DuelDodge.passing(f):
		return
	if speed <= 0.19 or warded(f, d, at, "blades"):
		return
	var id := f.get_instance_id()
	# Neighbouring pendulums may overlap. A simultaneous pass is
	# still one nick and never a new control or sever opportunity.
	if age < float(_passes.get(id, -1.0)):
		return
	var first := not struck.has(id)
	var j := budget * float(cfg.cut_k) * clampf(speed, 0.38, 1.0)
	var h := blow(f, p, at, d, j, "blades", "cut")
	if h == null:
		return
	_passes[id] = age + Tuning.f("combo.pendulum.period_s") * 0.35
	h.set_meta(&"bone_safe", true)
	h.set_meta(&"school_trial", true)
	h.set_meta(&"depth_k", float(cfg.depth_k))
	SpellHits.set_edge(h, UP.slide(d).normalized() * 0.21)
	if first:
		_step_back(f, d)
	cue("impact_blades_body", at)
	splash(at, -d, 7, 1.9, 0.033, [Art.GOLD, Art.WHITE], 1.16)
	note("nick", int(told.get("nick", 0)) + 1)


func score(collider: Object, at: Vector3, way: Vector3) -> void:
	var b := SolidPieces.breakable_of(collider)
	if b == null or b.broken or _props.has(b):
		return
	_props[b] = true
	b.struck(at, budget * float(cfg.prop_k), way)
	splash(at, -way, 6, 1.56, 0.045, [Art.BRASS, Art.GOLD])
	note("scored", at)


func whistle(at: Vector3) -> void:
	# Synchronous gates sing together, not once per overlapping blade.
	if age >= _next_sound:
		_next_sound = age + 0.14
		cue("stone_whistle", at)
		note("swing", int(told.get("swing", 0)) + 1)


func work(dt: float) -> void:
	if retired:
		pivots.clear()
		dropped.clear()
		_grabbing.clear()
		coat = 0.0
		held = -1.0
		return
	ray = stream(dt)
	var f := sprung(true)
	if f != null:
		var at: Vector3 = trap.at
		trap.clear()
		_hang(Arc.crown(self, at), flat_aim().cross(UP), "park", Vector3.INF, 0.16)
	for m: Dictionary in pivots.duplicate():
		if m.spent or age >= float(m.end) or (m.mode == "coat" and coat <= 0.0):
			if m.mode == "coat":
				coat = 0.0
			pivots.erase(m)
			continue
		Arc.move(self, m, dt)
		if not m.spent:
			Arc.sweep(self, m)
	if not _grabbing.is_empty():
		_answer()
	for e: Dictionary in dropped.duplicate():
		e.speed += dt * 9.8
		var b: Vector3 = e.at - UP * float(e.speed) * dt
		if age >= float(e.end) or not sees(e.at, b):
			dropped.erase(e)
			cue("brand_clang", e.at)
		else:
			e.at = b


func felt(school: String, at: Vector3, r: float, _energy: float, _away: Vector3) -> void:
	if school not in ["earth", "gravity"]:
		return
	for m: Dictionary in pivots.duplicate():
		if at.distance_to(m.at) > r + float(cfg.orb_m) and at.distance_to(m.frame.at) > r + float(cfg.edge_m):
			continue
		if school == "gravity":
			if m.mode == "coat":
				coat = 0.0
			if m.mode == "tow":
				held = -1.0
				ray.clear()
			dropped.append({"at": m.at, "end": age + 0.92, "speed": 0.35})
			pivots.erase(m)
			note("fell", m.at)
		elif not m.dull:
			m.dull = true
			m.frame.cutting = false
			note("blunted", m.frame.at)
			cue("brand_clang", m.frame.at)
			splash(m.frame.at, UP, 8, 1.88, 0.044, [Art.BRASS, Art.SILK])
	if not trap.is_empty() and near_flat(trap.at, at, r + float(trap.r)):
		trap.clear()
		note("cancelled", at)


func hazard(at: Vector3) -> Vector3:
	if not trap.is_empty() and near_flat(trap.at, at, float(trap.r)):
		return trap.at
	for m: Dictionary in pivots:
		if m.spent or m.dull or m.mode == "coat":
			continue
		var predicted := Arc.sample(m, age + 0.11, cfg)
		if (m.frame.cutting and near_flat(m.frame.at, at, float(cfg.edge_m))) or (predicted.cutting and near_flat(predicted.at, at, float(cfg.edge_m))):
			return m.frame.at
	return Vector3.INF


func paint(out: Array) -> void:
	Art.paint(self, out)


func glows() -> Array:
	return Art.glows(self)
