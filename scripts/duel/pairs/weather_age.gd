extends RefCounted
const Stitch := preload("res://scripts/duel/pairs/life_suture.gd")
const UP := Vector3.UP


static func clot(c: Node, f: Fighter) -> void:
	for p: VoxelPart in Stitch.wounds(f):
		if p.stump or p.artery > 0.0 or p.bleed > float(c.cfg.small_cut) or p.has_meta(&"chilblain_hold"):
			continue
		if Stitch.close(p):
			c.note("clotted", p.part_name)


static func _weather_cloth(f: Fighter, s: ClothSurface) -> void:
	if s != null and (s.damp or not s.fronts.is_empty()):
		ClothLayer.current._op(f, s, "wind_dry", {})


static func _hem(c: Node, f: Fighter, s: ClothSurface) -> bool:
	if s == null:
		return false
	for r: int in [ClothLayout.R_HEM, ClothLayout.R_SKIRT_L, ClothLayout.R_SKIRT_R, ClothLayout.R_BELL_L, ClothLayout.R_BELL_R]:
		if not s.lay.loose.has(r):
			continue
		var region: Dictionary = s.lay.loose[r]
		var ends := PackedInt32Array()
		var phase := int(c.cast_id) % ClothLayout.BINS
		for step_ in ClothLayout.BINS:
			var b := (phase + step_) % ClothLayout.BINS
			var best := -1
			for j in range(int(region.start[b]), int(region.start[b + 1])):
				var k := int(region.cells[j])
				if not s.opened(k):
					best = maxi(best, ClothLayout.tq(s.lay.cl[k]))
			if best < 0:
				continue
			ends.append(b)
			ends.append(maxi(0, best - (74 if c.spec.form == "rune" else 39)))
			if ends.size() >= int(c.cfg.fray_n) * 2:
				break
		if ends.is_empty():
			continue
		var op := ClothLayer.current._op(f, s, "drop", {"fam": "region", "r": r, "bt": ends, "burn": false})
		if int(op.get("_opened", 0)) > 0:
			c.note("frayed", int(op._opened))
			return true
	return false


static func body(c: Node, f: Fighter, friend_: bool) -> void:
	clot(c, f)
	var n := 0
	for p: VoxelPart in f.parts:
		if not is_instance_valid(p) or p.missing or p.severed:
			continue
		if is_instance_valid(c.court.matter):
			var m: Matter = c.court.matter
			if m.parts.has(p.get_instance_id()):
				var state := m.read(p)
				m.add_part(p, "wet", -1.0)
				m.add_part(p, "heat", -float(state.heat))
				m.add_part(p, "cold", -1.5)
		if p.spots.any(func(s): return s.kind == "fire"):
			p.spots = p.spots.filter(func(s): return s.kind != "fire")
			p.set_flames(false)
			if is_instance_valid(p.flames):
				p.flames.visible = false
			Fire.cool(p)
			c.note("doused", p.part_name)
		if p.frozen_until > VoxelPart.clock():
			p.frozen_until = 0.0
		if f is Creature or not ClothLayer.on():
			continue
		var robe := ClothLayer.surface(p, not friend_)
		_weather_cloth(f, robe)
		if not friend_ and n < (3 if c.spec.form == "rune" else 1) and _hem(c, f, robe):
			n += 1
	if not f is Creature:
		var w := ClothLayer.wizard_of(f) as Wizard
		if is_instance_valid(w) and is_instance_valid(w.hat) and not w.hat.flown:
			if ClothLayer.on():
				_weather_cloth(f, ClothLayer.hat_surface(f, false))
			if not friend_:
				w.hat.fly()
				c.note("hat", f.get_instance_id())
	c.note("aged", f.get_instance_id())


static func erode(c: Node3D, b: Breakable, at: Vector3, d: Vector3) -> void:
	if b.broken or b.kind not in ["wood", "stone", "marble", "slate", "earth", "plaster"] or (b.kind == "wood" and not b.masonry):
		return
	var id := b.get_instance_id()
	var cuts: Array = c.faces.get(id, [])
	if cuts.size() >= (3 if c.spec.form == "raise" else 1) or cuts.any(func(p): return at.distance_to(p) < float(c.cfg.erosion_m)):
		return
	cuts.append(at)
	c.faces[id] = cuts
	if is_instance_valid(c.court.matter):
		var matter: Matter = c.court.matter
		matter.surface.contact(matter, b, at, -1.0, 0.0)
		var wet := matter.prop_state(b)
		wet.wet = 0.0
		wet.heat = 0.0
	var depth := Tuning.i("combo.weathering.depth_vox")
	# Breakable owns collision, support and the native fracture grid. Do
	# not collapse an intact wall by subtracting its entire HP at once.
	if b.has_chunk_model and not b._assembled:
		if b.masonry and is_instance_valid(b.structure):
			b.structure.unbatch(b.node)
		b._assemble()
	var before := b._alive_count()
	var impulse := float(c.cfg.stone_J)
	if before > maxi(2, b._chunks.size() / 5 + depth):
		b._chip(at, d, impulse, depth)
		if not b.broken:
			b._check_carry()
		c.note("layer", before - b._alive_count() if not b.broken else before)
	if not b.broken:
		# Procedural props with a single unpartitioned collider have wear
		# but cannot shed an arbitrary voxel from that mesh.
		b.hp = maxf(minf(1.0, b.hp), b.hp - impulse * impulse * Breakable.DAMAGE_K)
		b.hit.emit(b, at, impulse, d)
	c.splash(at, -d + UP * 0.7, 11, 1.73, 0.053, [Color("d3bd97"), Color("9b927c"), Color("877566")], 0.14)
	c.weather_marks.append({"at": at, "dir": d, "born": c.age, "wood": b.kind == "wood"})
	c.note("eroded", b.kind)


static func ground(c: Node3D, at: Vector3, r: float) -> void:
	if not at.is_finite():
		return
	var scar: Node3D = c.home.scar
	if is_instance_valid(scar):
		for marks: Array in [scar.marks, scar.plumes]:
			for m: Dictionary in marks.duplicate():
				if m.at.distance_to(at) < r and c.sees(at + UP * 0.09, m.at + UP * 0.09):
					marks.erase(m)
					c.note("faded", at)
	var floor_: Node = c.home.water_floor
	for pool: Dictionary in floor_.pools.duplicate():
		if at.distance_to(pool.at) <= r and c.sees(at + UP * 0.09, pool.at + UP * 0.09):
			floor_.pools.erase(pool)
			c.note("dry_pool", at)
	for other: Node in c.home._alive():
		if other == c:
			continue
		if other.has_method(&"melt"):
			other.melt(at, r * 0.72)
		var roots: Node = other.burning_roots()
		if is_instance_valid(roots) and roots.burning > 0:
			roots.douse(at, r)
