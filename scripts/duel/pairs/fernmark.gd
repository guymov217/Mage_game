extends "res://scripts/duel/pairs/pair_forms.gd"
## Fernmark. An arc seeks conductors. Every contact plants a figure in
## its own surface. The shallow leaves open in sequence as the flash fades.
const Arc := preload("res://scripts/duel/pairs/arc_path.gd")
const Leaves := preload("res://scripts/duel/pairs/fern_surface.gd")
const Art := preload("res://scripts/duel/pairs/fernmark_art.gd")
const Hand := preload("res://scripts/duel/pairs/searing_lips.gd")
var veins := []
var strokes := []
var poles := []
var bloom := {}
var _pending := false
var _sender := {}
var _beats := {}
var _pulse := 0
var _next := 0.0


func release_look() -> Dictionary:
	return {"chunks": [Art.AMBER, Art.RUST], "sparks": [Art.GOLD, Art.WHITE], "light": Art.GOLD, "n": 14}


func busy() -> bool:
	return _pending or not _sender.is_empty() or not bloom.is_empty() or not veins.is_empty() or not poles.is_empty() or not strokes.is_empty()


func bolt() -> void:
	_pending = true
	cue("prism_ray", ev.tip)


func burst() -> void:
	bloom = {"at": ev.tip, "r": float(cfg.burst_m), "angle": deg_to_rad(float(cfg.fan_deg))}
	cue("prism_split", ev.tip)


func nova() -> void:
	bloom = {"at": feet_point() + UP * 0.78, "r": float(cfg.nova_m), "angle": PI}
	cue("charge_hum_rise", bloom.at)


func wall() -> void:
	poles = row(int(cfg.wall_n), float(cfg.wall_half_m))
	if not poles.is_empty():
		lasting = true
		_next = float(cfg.arm_s)
		cue("charge_hum_rise", poles[poles.size() >> 1])


func rune() -> void:
	var spot := spot_ahead()
	if spot.is_finite():
		set_trap(spot, float(cfg.rune_m))
		cue("rune_carve", spot)


func raise() -> void:
	var spot := spot_ahead()
	if spot.is_finite():
		poles.append(spot)
		lasting = true
		_next = float(cfg.arm_s)
		cue("brand_clang", spot)


func imbue() -> void:
	set_coat(_grabbed)
	cue("fuse_light", source.torso.global_position)


func _grabbed(h: HitEvent, p: VoxelPart) -> void:
	if retired or not is_instance_valid(p):
		return
	coat = 0.0
	_sender = {"slot": h.caster_id, "at": p.global_position}
	note("shed")


func _answer() -> void:
	var sender := _sender
	_sender = {}
	if not is_instance_valid(source) or not source.alive:
		return
	var at: Vector3 = sender.at
	for item: Array in near(at, float(cfg.grab_m)):
		var f: Fighter = item[0]
		if not f is Creature and sender.slot != f.slot:
			continue
		var limb: VoxelPart = item[2] if f is Creature else Hand.hand(f, at)
		if is_instance_valid(limb):
			_toward(at, f, limb.global_position)
			return
	splash(at, UP, 10, 2.1, 0.033, [Art.GOLD, Art.WHITE], 0.96)


func _plant(hit: Dictionary, weight: float) -> void:
	var f: Fighter = hit.f
	var p: VoxelPart = hit.part
	if not is_instance_valid(p) or p.severed or p.missing or DuelDodge.passing(f):
		return
	var id := f.get_instance_id()
	var beat := int(_beats.get(id, 0))
	if beat > 0 and (spec.form != "beam" or beat >= int(cfg.beam_beats)):
		return
	var at: Vector3 = hit.at
	var way: Vector3 = hit.a.direction_to(at)
	if way.is_zero_approx():
		way = flat_aim()
	var link := float(hit.k)
	var k := weight * link
	var out: Vector3 = hit.normal
	if out.is_zero_approx():
		out = -way
	# The entry takes a fixed fraction even if a plate arrests every leaf.
	# Missing leaves never give power back to the other ones.
	var entry := blow(f, p, at, way, budget * k * float(cfg.entry_k), "lightning", "burn")
	if entry == null:
		return
	entry.set_meta(&"bone_safe", true)
	entry.set_meta(&"school_trial", true)
	entry.charge_e = float(share.lightning) * float(cfg.charge_k) * k
	eats(entry, float(cfg.pit_m) * sqrt(k))
	_beats[id] = beat + 1
	note("entry", at)
	if beat == 0:
		var d := way.slide(UP).normalized()
		if d.is_zero_approx():
			d = flat_aim()
		var kick := float(cfg.recoil_mps) * link
		pay_off(f, d + UP * 0.085, kick, {"kind": "plaster", "colors": [Art.GOLD, Art.WHITE],
			"fill": 0.035, "size": 0.028, "climb_s": 0.14, "burn_s": 0.16, "linger_s": 0.24, "emit": 1.24, "top": 0.63}, "lightning")
		cue("fuse_spit", at)
	var scale := sqrt(link) * (0.7 if spec.form == "wall" else 1.0)
	if spec.form == "beam":
		scale *= 0.58 + 0.42 * float(beat + 1) / int(cfg.beam_beats)
	var rows := Leaves.pattern(self, f, p, at, out, scale, beat)
	var count := Tuning.i("combo.fernmark.branches")
	if spec.form == "beam":
		count = maxi(1, ceili(float(count) / int(cfg.beam_beats)))
	for v: Dictionary in rows:
		v.j = budget * k * float(cfg.branch_k) / count
		veins.append(v)
	if not rows.is_empty():
		note("leaves", int(told.get("leaves", 0)) + rows.size())


func _grow(v: Dictionary) -> void:
	v.spent = true
	var f: Fighter = v.f
	var p: VoxelPart = v.tip.part
	if not f.alive or not home.can_hit(f):
		return
	var root: Vector3 = v.root.at()
	var tip: Vector3 = v.tip.at()
	if tip.distance_to(root) > float(cfg.shear_m) or Leaves.covered(f, p, tip, float(cfg.plate_m)):
		return
	var edge := root.direction_to(tip) * minf(float(cfg.leaf_m), root.distance_to(tip))
	var normal: Vector3 = v.tip.out()
	var cut := blow(f, p, tip, -normal, float(v.j), "blades", "cut")
	if cut == null:
		return
	cut.set_meta(&"bone_safe", true)
	cut.set_meta(&"school_trial", true)
	cut.set_meta(&"depth_k", float(cfg.depth_k))
	SpellHits.set_edge(cut, edge)
	if not f is Creature:
		# The contact opens fitted cloth. Sweep the exposed sheet as well so
		# a loose sleeve draped over the same cut splits in the same direction.
		ClothLayer.sweep(f, root + v.root.out() * 0.027, tip - normal * 0.015, float(cfg.cloth_m), "cut")
	if not told.has("cut"):
		cue("impact_blades_body", tip)
	note("cut", int(told.get("cut", 0)) + 1)


func _resolve(hit: Dictionary, weight: float) -> void:
	strokes.append({"a": hit.a, "b": hit.at, "k": float(hit.k), "born": age})
	if hit.f != null:
		_plant(hit, weight)
	elif hit.kind == "grounded":
		cue("impact_earth", hit.at)
	elif hit.kind in ["metal", "pool", "wall", "ground"]:
		home.touch("lightning", "burn", hit.at, 0.0, hit.a, self, source.slot)
		splash(hit.at, hit.normal, 9, 2.3, 0.045, [Art.AMBER, Art.WHITE], 1.4)
		note("surface", hit.kind)


func _toward(a: Vector3, f: Fighter, b: Vector3) -> void:
	if a.distance_squared_to(b) < 0.0001:
		a -= flat_aim() * 0.12
	_resolve(Arc.segment(self, a, b, {}, {"f": f}, true), 1.0)


func _bloom() -> void:
	note("fan")
	var centre: Vector3 = bloom.at
	for item: Array in near(centre, float(bloom.r)):
		var f: Fighter = item[0]
		var dest: Vector3 = item[2].global_position
		if flat_aim().angle_to(centre.direction_to(dest).slide(UP)) <= float(bloom.angle):
			_toward(centre, f, dest)


func _zone() -> void:
	var rod := spec.form == "raise"
	for foot: Vector3 in poles:
		var top := foot + UP * (float(cfg.rod_height_m) if rod else 0.92)
		for item: Array in near(foot + UP * 0.68, float(cfg.rod_m) if rod else float(cfg.gate_m)):
			var f: Fighter = item[0]
			if _beats.has(f.get_instance_id()) or blocked.has(f.get_instance_id()) or DuelDodge.passing(f):
				continue
			_toward(top, f, item[2].global_position)


func _shoot(a: Vector3, way: Vector3, weight: float) -> void:
	for hit: Dictionary in Arc.shoot(self, a, way, float(cfg.beam_m)):
		_resolve(hit, weight)


func work(dt: float) -> void:
	strokes = strokes.filter(func(s): return age - s.born < float(cfg.flash_s))
	veins = veins.filter(func(v): return age - v.born < float(cfg.scar_s) and v.root.holds() and v.tip.holds())
	for v: Dictionary in veins:
		if not v.spent and age >= v.due:
			_grow(v)
	if retired or age >= spec.duration_s:
		poles.clear()
	if not _sender.is_empty():
		_answer()
	if _pending:
		_pending = false
		_shoot(ev.tip, ev.aim_dir, 1.0)
	if not bloom.is_empty():
		if not told.has("fan"):
			_bloom()
		if age > float(cfg.flash_s):
			bloom.clear()
	if not poles.is_empty() and age >= _next:
		_zone()
		_next = age + float(cfg.gate_step_s)
	var f := sprung(true)
	if f != null:
		var origin: Vector3 = trap.at + UP * 0.065
		trap.clear()
		var foot := leg(f)
		if foot != null:
			_toward(origin, f, foot.global_position)
	if held >= 0.0:
		var ray := stream(dt)
		if not ray.is_empty() and age >= _next and _pulse < int(cfg.beam_beats):
			_pulse += 1
			_next = age + float(cfg.beam_step_s)
			_shoot(ray.from, ray.dir, 1.0 / int(cfg.beam_beats))


func felt(school: String, at: Vector3, r: float, _energy: float, _away: Vector3) -> void:
	if school != "earth":
		return
	var was := poles.size()
	poles = poles.filter(func(p): return Geometry3D.get_closest_point_to_segment(at, p, p + UP * float(cfg.rod_height_m)).distance_to(at) > r)
	if not trap.is_empty() and at.distance_to(trap.at) <= r + float(trap.r):
		trap.clear()
		was += 1
	if was > poles.size():
		note("grounded", at)
		cue("impact_earth", at)
		splash(at, UP, 10, 2.2, 0.074, [Art.RUST, Art.GOLD], 0.6)


func hazard(at: Vector3) -> Vector3:
	if not trap.is_empty() and near_flat(trap.at, at, float(trap.r)):
		return trap.at
	for foot: Vector3 in poles:
		if near_flat(foot, at, float(cfg.rod_m) if spec.form == "raise" else float(cfg.gate_m)):
			return foot
	return Vector3.INF


func paint(out: Array) -> void:
	Art.paint(self, out)


func glows() -> Array:
	return Art.glows(self)
