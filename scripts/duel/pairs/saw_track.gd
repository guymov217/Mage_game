extends RefCounted
## A row of nearby surviving metal tiles. The edge can open a slit
## through one skin of plate. A second layer turns the slit into a score.
const Joint := preload("res://scripts/duel/pairs/weld_joint.gd")
const UP := Vector3.UP


## Armour is voxel-aligned. Radial normals at a shoulder would aim
## along a flat shoulder strip and count the next tile as a backing.
static func face(tile: Dictionary) -> Vector3:
	var p: VoxelPart = tile.p
	var at: Vector3 = tile.ad.pts[tile.i]
	var above := at.abs() - p.half_ext
	var axis := above.max_axis_index()
	var outward := Vector3.ZERO
	outward[axis] = signf(at[axis])
	return outward if not outward.is_zero_approx() else Vector3.FORWARD


static func _line(f: Fighter, centre: Dictionary, normal: Vector3, axis: Vector3, cfg: Dictionary) -> Dictionary:
	var p: VoxelPart = centre.p
	var start: Vector3 = centre.ad.pts[centre.i]
	var length := float(cfg.mill_m) * f.S * Tuning.f("combo.payload_share")
	var span := float(cfg.slot_m) * f.S
	var thick := false
	var row := []
	for candidate: Array in f._armor_near(p, start, length + span):
		var ad: Dictionary = candidate[0]
		var i: int = candidate[1]
		if Fighter._cosmetic(ad.id) or not ClashSound.is_metal(ad.mat) or ad.get("anvil", {}).has(i):
			continue
		var off: Vector3 = ad.pts[i] - start
		var radial := off.dot(normal)
		# A second nearby ring faces the same way. The inside of the
		# opposite half of a bracer is not another layer on this face.
		var behind: bool = absf(radial) >= float(cfg.stack_m) * f.S or ad != centre.ad
		if behind and off.slide(normal).length() <= float(cfg.layer_m) * f.S \
				and absf(radial) <= float(cfg.stack_max_m) * f.S and (ad.pts[i] as Vector3).dot(normal) > 0.0:
			thick = true
		if ad != centre.ad:
			continue
		if absf(radial) > float(cfg.stack_m) * f.S or absf(off.dot(axis)) > length or absf(off.dot(normal.cross(axis))) > span:
			continue
		if row.size() < int(cfg.width_n):
			row.append({"p": p, "ad": ad, "i": i, "dx": off.dot(axis)})
	if row.is_empty():
		return {}
	row.sort_custom(func(a, b): return a.dx < b.dx)
	return {"row": row, "thick": thick}


static func seat(c: Node, o: Dictionary) -> void:
	if not is_instance_valid(o.f) or not c.home.can_hit(o.f) or not is_instance_valid(o.p) or o.p.severed or o.p.missing:
		return
	var f: Fighter = o.f
	var p: VoxelPart = o.p
	var start := p.to_global(o.local)
	var tile := Joint.worn(f, start, float(c.cfg.plate_m) * f.S)
	if tile.is_empty():
		c.note("gone", start)
		return
	for prior: Dictionary in c.discs:
		if prior.tile.p == tile.p and prior.tile.ad == tile.ad:
			return
	p = tile.p
	var normal := face(tile)
	var axis := Vector3.RIGHT.slide(normal).normalized()
	if axis.is_zero_approx():
		axis = UP.slide(normal).normalized()
	var path := _line(f, tile, normal, axis, c.cfg)
	if path.is_empty():
		return
	var id := f.get_instance_id()
	var seconds := Tuning.f("metal.lodge_s") * float(c.home.room.dazes(f))
	if c.spec.form == "rune":
		seconds = minf(seconds, Tuning.f("rune.control_max_s"))
	# A stream can keep cutting on its body allowance, never reattach
	# a second full load or prolong the first turn of the teeth.
	if not c.loads.has(id):
		var kg := 0.0
		if not Knockback.guarded(f) and seconds > 0.0 and RuneTrap.claim_control(f, seconds):
			kg = Tuning.f("metal.lodge_mass") * float(c.home.room.yields(f))
		c.loads[id] = {"end": c.age + seconds, "mass": kg}
	var load_data: Dictionary = c.loads[id]
	if c.age >= float(load_data.end):
		return
	var at := Joint.point(tile)
	var disc := {"tile": tile, "f": f, "local": tile.ad.pts[tile.i], "at": at, "n": normal, "e": axis,
		"born": c.age, "end": load_data.end, "ticks": 0, "row": path.row, "thick": path.thick, "done": false,
		"kg": minf(float(load_data.mass), p.mass * float(c.cfg.max_kg_k)), "face": p.global_basis * normal}
	load_data.mass = 0.0
	c.discs.append(disc)
	c.note("lodged", p)
	c.cue("brand_clang", at)


static func _score(c: Node, d: Dictionary) -> void:
	var amount := Tuning.f("blades.hard_material_damage")
	d.ticks += 1
	var progress := minf(1.0, int(d.ticks) * amount)
	var p: VoxelPart = d.tile.p
	for tile: Dictionary in d.row:
		if not Joint.intact(tile):
			continue
		var ad: Dictionary = tile.ad
		if not ad.has("wear"):
			ad.wear = PackedFloat32Array()
			ad.wear.resize(ad.pts.size())
		var limit := Fighter.plate_wear(ad.mat)
		var stop := float(c.cfg.thick_k) if d.thick else 1.0
		var before := float(ad.wear[tile.i])
		ad.wear[tile.i] = maxf(before, minf(limit * stop, before + amount * limit * stop))
	var axis: Vector3 = p.global_basis * d.e
	var spark: Vector3 = d.at + axis * (progress * 2.0 - 1.0) * float(c.cfg.mill_m) * Tuning.f("combo.payload_share") * float(d.f.S)
	c.splash(spark, d.face, 5, 1.88, 0.034, [Color("ffd06f"), Color("def8ff")], 1.64)
	c.cue("brand_sizzle", spark)
	c.note("score", d.ticks)
	if progress < 1.0:
		return
	d.done = true
	if d.thick:
		c.note("backing", p)
		return
	var n := 0
	var f: Fighter = d.f
	for tile: Dictionary in d.row:
		if Joint.intact(tile):
			# The joined halves below own the released matter. Do not
			# also spawn one flying plate for every individual cell.
			f._knock_plate(p, tile.ad, int(tile.i), d.face, 0.0, false)
			n += 1
	if n > 0:
		f.armor_changed()
		c.split(d.at, d.face, axis, p.linear_velocity, n)
		c.note("split", n)


static func step(c: Node, d: Dictionary, dt: float) -> bool:
	if not is_instance_valid(d.f) or not c.home.can_hit(d.f) or not Joint.intact(d.tile) or c.age >= float(d.end):
		return false
	var p: VoxelPart = d.tile.p
	d.at = Joint.point(d.tile)
	d.face = p.global_basis * d.n
	if not p.freeze and float(d.kg) > 0.0:
		# Extra weight only while attached. Never overwrite a real
		# mass change due to simultaneous wounds on a moving actor.
		p.apply_central_impulse(Vector3.DOWN * float(d.kg) * float(d.f.gravity) * dt)
	if d.done:
		return true
	var u := clampf((float(c.age) - float(d.born)) / Tuning.f("combo.disc_saw.spin_s"), 0.0, 1.0)
	var beat := maxf(0.001, Tuning.f("blades.hard_material_damage"))
	while (int(d.ticks) + 1) * beat <= u + 0.0001 and not d.done:
		_score(c, d)
	return not d.done or d.thick
