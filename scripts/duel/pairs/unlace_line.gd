extends RefCounted
## The geometry is authoritative. Only a fastening actually crossed by the
## line can fall. No lookup for "nearest armour" outside the struck fighter.
const Plate := preload("res://scripts/duel/pairs/loose_plate.gd")
const UP := Vector3.UP


static func _crosses(ad: Dictionary, a: Vector3, b: Vector3, radius: float) -> bool:
	for i in ad.on.size():
		if ad.on[i] == 0:
			continue
		var q: Vector3 = ad.pts[i]
		if q.distance_squared_to(Geometry3D.get_closest_point_to_segment(q, a, b)) <= radius * radius:
			return true
	return false


static func _release(c: Node3D, f: Fighter, p: VoxelPart, a: Vector3, b: Vector3, d: Vector3, r: float) -> void:
	for ad: Dictionary in p.get_meta(&"armor", []):
		if Fighter._cosmetic(ad.id) or String(ad.mat) in ["stone", "ice"] or not _crosses(ad, a, b, r):
			continue
		var plate := Plate.new()
		if plate.drop(c, f, p, ad, d):
			c.note("dropped", p.part_name)
			c.cue("brand_clang", p.global_position)
		else:
			plate.free()


static func _op(s: ClothSurface, f: Fighter, kind: int) -> int:
	var result := ClothLayer.current._op(f, s, "seam_piece", {"piece": kind})
	return int(result.get("_opened", 0))


static func _rip(c: Node3D, f: Fighter, p: VoxelPart, a: Vector3, b: Vector3, depth: Vector3, r: float) -> int:
	if not ClothLayer.on():
		return 0
	var s := ClothLayer.surface(p)
	if s == null:
		return 0
	# Clip the line to this limb before querying fine cloth buckets. A long
	# vertical stroke must not trigger a body-sized search on every sleeve.
	var along := a.direction_to(b)
	var total := a.distance_to(b)
	var projected := p.half_ext.dot(along.abs()) + 0.09 * f.S
	var mid := -a.dot(along)
	var lo := clampf(mid - projected, 0.0, total)
	var hi := clampf(mid + projected, 0.0, total)
	if hi <= lo:
		return 0
	b = a + along * hi
	a += along * lo
	var crossed := s.lay.along_segment(a, b, r)
	if crossed.is_empty():
		return 0
	var openings := 0
	var belt := false
	var boot := false
	for i in crossed:
		if s.opened(i):
			continue
		var cls := ClothLayout.cls(s.lay.cl[i])
		belt = belt or cls == ClothLayout.SASH
		boot = boot or cls == ClothLayout.BOOT
	if belt:
		openings += _op(s, f, ClothLayout.SASH)
		c.note("sash", p.part_name)
	if boot and c.spec.form == "rune":
		openings += _op(s, f, ClothLayout.BOOT)
		c.note("boot", p.part_name)
	var ld := depth.slide(along).normalized()
	if ld.is_zero_approx():
		ld = Vector3.FORWARD.slide(along).normalized()
	if ld.is_zero_approx():
		ld = Vector3.RIGHT.slide(along).normalized()
	var centre := (a + b) * 0.5
	var n := along.cross(ld).normalized()
	var args := {"c": ClothLayer._q3(centre), "n": ClothLayer._q3(n), "a": ClothLayer._q3(along),
		"ld": ClothLayer._q3(ld), "len": a.distance_to(b), "wd": float(c.cfg.cut_w) * f.S, "d": r}
	var slit := ClothLayer.current._op(f, s, "slit", args)
	openings += int(slit.get("_opened", 0))
	return openings


static func _crown(c: Node3D, f: Fighter, a: Vector3, b: Vector3, r: float) -> void:
	var w := ClothLayer.wizard_of(f) as Wizard
	if not is_instance_valid(w) or not is_instance_valid(w.hat) or w.hat.flown or not is_instance_valid(w.hat.mi):
		return
	var hat := w.hat
	var s := ClothLayer.hat_surface(f)
	if s == null:
		return
	var local_a := hat.mi.to_local(a)
	var local_b := hat.mi.to_local(b)
	var from := Geometry3D.get_closest_point_to_segment(Vector3.ZERO, local_a, local_b)
	if from.length() > 0.63 * f.S + r:
		return
	var cells := s.lay.along_segment(local_a, local_b, r)
	for i in cells:
		if s.opened(i):
			continue
		var region := ClothLayout.region(s.lay.cl[i])
		if region in [ClothLayout.R_HAT_BRIM, ClothLayout.R_HAT_BAND]:
			hat.fly()
			c.note("hat", f.get_instance_id())
			return


static func cross_line(c: Node3D, f: Fighter, p: VoxelPart, h: HitEvent) -> void:
	var edge: Vector3 = h.get_meta(&"arc_axis")
	var d := SpellHits.dir_of(h)
	var at := h.point
	var half := Tuning.f("combo.arcane_blades.line_m") * 0.5
	if c.spec.form == "rune":
		# Run through the actual two ankles, regardless of the facing of
		# the caster. A missing leg never gets a substitute hit.
		var shins := RuneTrap.shins_of(f)
		var ankle := p.to_global(-UP * p.half_ext.y * 0.67)
		at = ankle
		for shin: VoxelPart in shins:
			if shin == p:
				continue
			var other := shin.to_global(-UP * shin.half_ext.y * 0.67)
			if ankle.distance_to(other) > 0.01:
				edge = ankle.direction_to(other)
				at = (ankle + other) * 0.5
			break
	elif c.spec.form == "imbue":
		# The cuff belongs to the actual reaching arm, not the other hand.
		at = p.global_position
		edge = p.global_basis.y.normalized()
		half = minf(half, p.half_ext.y + 0.06)
	var r := float(c.cfg.plate_r) * f.S
	var a := at - edge * half
	var b := at + edge * half
	var opened := 0
	c.flash_line(at, edge, half)
	for part: VoxelPart in f.parts:
		if not is_instance_valid(part) or part.missing or part.severed or part.stone:
			continue
		var nm := String(part.part_name)
		if c.spec.form == "imbue" and part != p:
			continue
		if c.spec.form == "rune" and not nm.begins_with("shin") and not nm.begins_with("foot"):
			continue
		var near := Geometry3D.get_closest_point_to_segment(part.global_position, a, b)
		if near.distance_to(part.global_position) > part.half_ext.length() + r + 0.09 or not c.sees(at, near):
			continue
		var aa := part.to_local(a)
		var bb := part.to_local(b)
		# The seam can slit trailing cloth, but the metal clasp has to
		# be on the struck part. The ankle rune explicitly spans both boots.
		if part == p or c.spec.form == "rune":
			_release(c, f, part, aa, bb, d, r)
		opened += _rip(c, f, part, aa, bb, part.global_basis.orthonormalized().inverse() * d, r)
	if c.spec.form not in ["rune", "imbue"] and is_instance_valid(f.head) and not f.head.severed and c.sees(at, f.head.global_position):
		_crown(c, f, a, b, r)
	c.note("seam", {"part": p.part_name, "opened": opened, "a": a, "b": b})
