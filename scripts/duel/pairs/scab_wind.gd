extends "res://scripts/duel/pairs/red_gust.gd"
## Air then Blood. A pressure front is useful against an unhurt body.
## The blood rider can peel just one sealed, windward cut on that body.
const Art := preload("res://scripts/duel/pairs/scab_wind_art.gd")
var flakes: Array = []


func release_look() -> Dictionary:
	return {"chunks": Art.IVORY, "sparks": Art.RED, "light": Art.IVORY[1], "n": 13}


func flash_look() -> Dictionary:
	return {"kind": "plaster", "colors": Art.IVORY, "fill": 0.13, "size": 0.048,
		"climb_s": 0.19, "burn_s": 0.21, "linger_s": 1.38, "top": 0.74}


func bolt() -> void:
	wave(ev.tip, ev.aim_dir, float(cfg.half_deg), float(cfg.range_m))
	cue("snow_wind", ev.tip)


func burst() -> void:
	for k in [0, -1, 1]:
		var dir := ev.aim_dir.rotated(UP, k * deg_to_rad(float(cfg.splay_deg)))
		wave(ev.tip, dir, float(cfg.burst_deg), float(cfg.burst_m))
	cue("blade_air", ev.tip)


func beam() -> void:
	super()
	cue("snow_wind", ev.tip)


func breathe() -> void:
	# Bodies do not eat the entire lane. Each candidate has its own
	# unobstructed route from the wand, so masonry still blocks it.
	wave(jet.from, jet.dir, float(cfg.beam_deg), float(cfg.beam_m))


func wall() -> void:
	upright(true)
	cue("blade_air", ev.tip)


func raise() -> void:
	upright(false)
	if not posts.is_empty():
		cue("snow_wind", posts[0])


func across(foot: Vector3, f: Fighter, p: VoxelPart, at: Vector3) -> void:
	var origin := foot + UP * 0.91
	var out := (at - origin).slide(UP).normalized()
	if spec.form == "wall":
		out = flat_aim() if out.dot(flat_aim()) >= 0.0 else -flat_aim()
	else:
		# A barber pole of wind catches the exposed flank and throws
		# it sideways. Facing the centre alone need not protect a cut.
		out = (out + out.cross(UP) * 1.22 + UP * 0.17).normalized()
	contact(f, p, at, out, origin)


func nova() -> void:
	wave(source.torso.global_position, flat_aim(), 180.0, float(cfg.nova_m))
	cue("snow_wind", ev.tip)


func rune() -> void:
	plate()


func spring(foot: Vector3, f: Fighter) -> void:
	var origin := foot + UP * 0.8
	var way := origin.direction_to(skin_at(f, origin)).slide(UP).normalized()
	# A standing victim right above the trap is caught in the upsweep.
	wave(origin, way, 180.0, float(cfg.rune_m) + float(cfg.gate_m))
	cue("blade_air", origin)


func imbue() -> void:
	var fore := casting_arm()
	if fore == null:
		return
	# A mantle pays for the mist on the arm only if ordinary mana debt
	# did not already draw blood. No refund on a miss or early expiry.
	if ev.wound_bleed <= 0.0:
		var cost := float(Grammar.school("blood").base_cost) * Tuning.f("blood.debt_rate")
		var amount := cost * Tuning.f("blood.debt_bleed_per_mana")
		ev.price_cut(fore, amount)
		fore.open_wound(Vector3.RIGHT * fore.half_ext.x, Vector3.RIGHT, false, 0.0, amount)
	note("mist_price", fore)
	wear()
	cue("rain_blown", ev.tip)


func felt(school: String, at: Vector3, r: float, _energy: float, _from: Vector3) -> void:
	if school == "life" and spec.form == "imbue":
		close_price(at, r, "sealed")


func _windward(f: Fighter, way: Vector3, from: Vector3) -> VoxelPart:
	var best: VoxelPart
	var newest := -1
	for p: VoxelPart in f.parts:
		if not is_instance_valid(p) or p.missing or p.severed or p.has_meta(&"cocoon_dry"):
			continue
		if not p.has_meta(&"wind_cut"):
			continue
		var sealed := p.has_meta(&"rime_stump")
		if p.has_meta(&"chilblain_hold"):
			var seal: Variant = p.get_meta(&"chilblain_hold")
			if not is_instance_valid(seal) or float(seal.chilled_flow(p, p.bleed, p.artery)) >= 0.0:
				continue
			sealed = true
		if not sealed and (p.bleed > 0.0 or p.artery > 0.0 or (p.stump and p.stump_t < 12.0)):
			continue
		var cut: Dictionary = p.get_meta(&"wind_cut")
		if int(cut.rank) <= newest:
			continue
		var normal := (p.global_basis * (cut.normal as Vector3)).normalized()
		if normal.dot(-way) <= float(cfg.scab_k) or not sees(from, p.to_global(cut.lp)):
			continue
		best = p
		newest = int(cut.rank)
	return best


func on_skin(f: Fighter, _hit: VoxelPart, at: Vector3, dir: Vector3, origin: Vector3) -> void:
	if get_meta(&"rolled_receipt", "") == "air+chaos":
		note("pressure", f.get_instance_id())
	else:
		note("pressure", f)
	var p := _windward(f, dir, origin)
	if p == null:
		splash(at, -dir + UP, 6, 1.8, 0.05, Art.IVORY)
		return
	var cut: Dictionary = p.get_meta(&"wind_cut")
	var reopened := minf(float(cfg.flow_cap), float(cut.flow) * clampf(spec.power * Tuning.f("combo.payload_share"), 0.0, 1.0))
	if reopened <= 0.0:
		return
	if p.has_meta(&"chilblain_hold"):
		var seal: Variant = p.get_meta(&"chilblain_hold")
		if not is_instance_valid(seal) or not seal.has_method(&"peel_cut") or not seal.peel_cut(p):
			return
	if p.has_meta(&"rime_stump"):
		p.remove_meta(&"rime_stump")
	if p.has_meta(&"char_until"):
		p.remove_meta(&"char_until")
	# Resume as an ordinary cut. Never stack the stored flow with its
	# earlier frozen copy or restore the old arterial pressure.
	p.artery = 0.0
	p.bleed = reopened
	p.open_wound(cut.lp, cut.normal, false)
	var here := p.to_global(cut.lp)
	var edge := (p.global_basis * (cut.normal as Vector3)).normalized()
	flakes.append({"at": here, "edge": edge, "dir": dir, "born": age})
	note("peeled", p)
	note("flow", reopened)
	splash(here, edge + UP * 0.33, 8, 1.91, 0.043, Art.RED, 0.16, 0.78)
	cue("mud_suck", here)


func extra() -> void:
	flakes = flakes.filter(func(q): return age - float(q.born) < 0.65)


func lingers() -> bool: return not flakes.is_empty()


func retire() -> void:
	super()
	flakes.clear()


func paint(out: Array) -> void:
	Art.paint(out, self)


func glows() -> Array:
	if flakes.is_empty():
		return []
	return [{"at": flakes[-1].at, "c": Art.RED[2], "r": 1.7, "e": 0.67}]
