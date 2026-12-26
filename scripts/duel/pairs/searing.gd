extends "res://scripts/duel/pairs/razor.gd"
## Blades then Fire: what is left when the hot edge has gone by.

func _prepare(h: HitEvent) -> void:
	h.set_meta(&"char_s", float(cfg.char_s))


func _on_beast(p: VoxelPart, h: HitEvent) -> void:
	seams.append(Lips.open(p, h, cfg, false))


func _on_body(h: HitEvent, part: VoxelPart) -> void:
	if not h.has_meta(&"char_s"):
		return
	var s := Lips.open(part, h, cfg, false)
	seams.append(s)
	Lips.char_edge(s)
	cue("brand_sizzle", h.point)
	note("seared", part)
	if is_instance_valid(Matter.current):
		Matter.current.add_part(part, "heat", float(share.get("fire", 0.0)))


func _on_prop(b: Breakable, at: Vector3) -> void:
	if is_instance_valid(Matter.current):
		Matter.current.contact_prop(b, at, "fire", null, float(share.get("fire", 0.0)))
		cue("brand_sizzle", at)


func work(dt: float) -> void:
	super(dt)
	for s: Dictionary in seams.duplicate():
		if not Lips.live(s) or float(s.t) >= float(cfg.char_s):
			seams.erase(s)
		elif Lips.step(s, cfg, dt, float(share.get("fire", 0.0))):
			note("torn", s.p.part_name)
			splash(Lips.place(s), UP, 9, 1.8, 0.045, [Art.OXIDE, Art.CHAR])
			cue("steam_hiss", Lips.place(s))


func water(at: Vector3, r: float) -> void:
	for s: Dictionary in seams:
		if Lips.live(s) and not s.cold and Lips.place(s).distance_to(at) <= r:
			Lips.quench(s)
			note("doused", s.p.part_name)
			cue("steam_hiss", Lips.place(s))
	for foot: Vector3 in posts.duplicate():
		if (foot - at).slide(UP).length() <= r and absf(foot.y - at.y) <= float(cfg.wall_high_m) + r:
			posts.erase(foot)
			note("gap", foot)
	if (hunt.is_finite() and hunt.distance_to(at) <= r + 0.5) or (not trap.is_empty() and at.distance_to(trap.at) <= r):
		hunt = Vector3.INF
		trap.clear()
		note("doused", at)
		cue("steam_hiss", at)
