extends "res://scripts/duel/pairs/arc_edge.gd"
## One rigid, horizontal bearing. Holding the plane only removes intervening
## armour losses. Size, momentum, sever permission and the raw depth stay Razor.


func _prepare(h: HitEvent) -> void:
	super(h)
	if not _soft:
		h.set_meta(&"pure_edge", true)
		note("flat")
	else:
		note("ordinary")


func felt(school: String, at: Vector3, r: float, energy: float, from: Vector3) -> void:
	if retired:
		return
	if school == "earth":
		super(school, at, r, energy, from)
		for p: SolidPieces.Piece in thrown:
			if p.in_flight() and p.has_meta(&"blunted"):
				pairs_off(p)
	elif school == "space" and alter(at, r, false):
		note("unbound", at)


func _hunt() -> void:
	# Head-height launch, actual sweep. A shielding hand, solid cover or
	# the target moving away after launch still intercepts the blade.
	var a := hunt + UP * float(cfg.rise_m)
	var nearest := float(cfg.hunt_m)
	var aim := Vector3.INF
	for f: Fighter in others():
		if not _valid(f):
			continue
		var pos := skin_at(f, a)
		if not f is Creature and is_instance_valid(f.head) and not f.head.missing and not f.head.severed:
			pos = f.head.global_position + UP * f.head.half_ext.y * 0.34
		if a.distance_to(pos) < nearest and sees(a, pos):
			nearest = a.distance_to(pos)
			aim = pos
	if aim.is_finite():
		var d := a.direction_to(aim)
		_send(a, d if not d.is_zero_approx() else flat_aim(), 1.0, 0.0, float(cfg.hunt_mps))
		cue("stone_whistle", a)
		note("hunted", aim)
		hunt = Vector3.INF


func landed_edge(f: Fighter, p: VoxelPart, h: HitEvent, res: Dictionary) -> void:
	if not h.has_meta(&"pure_edge"):
		return
	var d := SpellHits.dir_of(h)
	var edge: Vector3 = h.get_meta(&"arc_axis")
	var half := by_size("half_m") * 1.41
	flash_line(h.point, edge, half)
	if res.get("pure_through", false):
		note("through_plate", p.part_name)
		cue("brand_clang", h.point)
		_score(f, p, h.point, d, edge, half)
	if not ClothLayer.on():
		return
	var surf := ClothLayer.surface(p)
	if surf == null:
		return
	var inv := p.global_basis.orthonormalized().inverse()
	var op := ClothLayer.current._op(f, surf, "slit", {
		"c": ClothLayer._q3(p.to_local(h.point)), "ld": ClothLayer._q3(inv * d),
		"n": ClothLayer._q3(inv * edge.cross(d).normalized()), "a": ClothLayer._q3(inv * edge),
		"len": half * 2.0, "wd": float(cfg.cut_w), "d": float(cfg.plane_w) * 2.0})
	if int(op.get("_opened", 0)) > 0:
		note("straight_seam", p.part_name)


func _score(f: Fighter, p: VoxelPart, at: Vector3, d: Vector3, e: Vector3, half: float) -> void:
	# Trim only live cells in the same narrow plane on the incoming face.
	var normal := d.cross(e).normalized()
	var n := 0
	var bits_ := []
	f._tuck_hold += 1
	for ad: Dictionary in p.get_meta(&"armor", []):
		if String(ad.mat) in ["stone", "ice"] or (Fighter._cosmetic(ad.id) and not String(ad.id).begins_with("hat_wizard_")):
			continue
		for i in ad.on.size():
			if ad.on[i] == 0:
				continue
			var offset := p.to_global(ad.pts[i]) - at
			if absf(offset.dot(e)) > half or absf(offset.dot(normal)) > float(cfg.plane_w) * f.S:
				continue
			if offset.dot(d) < -0.21 * f.S or offset.dot(d) > 0.04 * f.S:
				continue
			f._knock_plate(p, ad, i, d, 0.0, true, bits_)
			n += 1
	f._tuck_end()
	if not bits_.is_empty():
		Chunk.spawn(p, bits_, d * 0.84 + UP * 0.53)
	if n > 0:
		f.armor_changed()
		note("scored_cells", n)
