extends "res://scripts/duel/pairs/razor.gd"
## Water then Blades. A narrow pressure jet, not a blade trailing a puddle.
## The white line has to stay in one notch before stone gives up a chip.
const Nozzle := preload("res://scripts/duel/pairs/jetcut_art.gd")
const HARD := ["stone", "marble", "slate", "iron", "bronze"]
var focus := {}
var scars := []
var cuts := {}
var jets := []
var _spray_at := 0.0
var _pause_until := 0.0
var _joint := Vector3.INF


func release_look() -> Dictionary:
	return {"chunks": [Nozzle.BLUE, Nozzle.DEEP], "sparks": [Nozzle.FOAM, Nozzle.CREST],
		"light": Nozzle.BLUE, "shape": "block", "n": 12}


func _impact_colors() -> Array:
	return [Nozzle.BLUE, Nozzle.FOAM, Nozzle.CREST]


func _flash() -> Dictionary:
	return {"kind": "plaster", "colors": _impact_colors(), "size": 0.044, "fill": 0.082,
		"climb_s": 0.11, "burn_s": 0.12, "linger_s": 0.46, "top": 0.82}


func busy() -> bool:
	return super() or not cuts.is_empty() or not scars.is_empty() or not jets.is_empty()


func _send(at: Vector3, way: Vector3, k: float, turn := 0.0, speed := -1.0) -> void:
	var nozzle := {"ice": false}
	if speed < 0.0:
		speed = float(cfg.speed_k) * maxf(float(home.throw_mps()), spec.speed_mps)
	var p := throw_body("water", budget * k, _meets.bind(k, turn), Nozzle.flying.bind(turn, nozzle), at, way, speed)
	if p == null:
		return
	p.hits = p.bounces + 1               # Razor._meets pays this one edge
	p.can_sever = false
	p.kind = "cut"
	p.set_meta(&"range_from", at)
	p.set_meta(&"nozzle", nozzle)
	if turn == 0.0:
		cue("steam_hiss", at)


func _edge_reached(p: SolidPieces.Piece, at: Vector3) -> void:
	if p.ward_hit:
		return
	var floor_ := ground(at)
	if floor_.is_finite() and at.distance_to(floor_) <= 0.18:
		home.water_floor.lay(floor_, float(cfg.pool_r_m), float(cfg.pool_s))


func _snag(h: HitEvent, sleeve: VoxelPart) -> void:
	super(h, sleeve)
	# Razor has already consumed the cloth and retained the sender.
	if get_meta(&"rolled_receipt", "") == "water+chaos" and not _razor_reply.is_empty():
		note("shed", sleeve)


func _prepare(h: HitEvent) -> void:
	h.can_sever = false
	h.school = "water"
	h.wet = clampf(float(share.get("water", 0.0)) * float(cfg.wet_k), 0.0, 1.0)
	h.set_meta(&"pair", get_meta(&"rolled_receipt", "water+blades"))
	h.set_meta(&"bone_safe", true)


func _slice(f: Fighter, p: VoxelPart, at: Vector3, way: Vector3, k: float, turn := 0.0) -> void:
	if not is_instance_valid(f) or f == source or not home.can_hit(f) or not is_instance_valid(p) or p.severed or p.missing:
		return
	way = way.normalized() if not way.is_zero_approx() else flat_aim()
	if warded(f, way, at, "water"):
		return
	_sheet = turn
	var first := not struck.has(f.get_instance_id())
	var h := blow(f, p, at, way, budget * k, "water", "cut")
	if h == null:
		return
	h.set_meta(&"prior_flow", p.bleed)
	if first:
		var flat := way.slide(UP).normalized()
		pay_off(f, flat if not flat.is_zero_approx() else flat_aim(), float(cfg.recoil_mps), _flash(), "water")
		cue("impact_blades_body", h.point)
		note("sheared", p)
	if f is Creature:
		if is_instance_valid(Matter.current):
			Matter.current.wet_part(p, h.wet)
		note("wet", p)
	if spec.form in ["rune", "wall", "imbue"]:
		var a := h.point - way * 0.82
		if spec.form == "rune":
			a = trap.at + UP * 0.05
		jets.append({"a": a, "b": h.point, "end": age + 0.24})
	splash(h.point, -way, 10, 3.8, 0.05, _impact_colors(), 0.6, 0.85)


## VoxelPart owns the wet multiplier and clotting. Share its one deadline
## with Wet Line and never reset a longer one or heal an older injury.
func _on_body(h: HitEvent, p: VoxelPart) -> void:
	if h.wet <= 0.0 or retired:
		return
	var ceiling := Tuning.f("blades.wound_bleed_cap") / Tuning.f("blades.wet_bleed_mult")
	var before := float(h.get_meta(&"prior_flow", p.bleed))
	p.bleed = minf(p.bleed, maxf(before, ceiling))
	if before <= ceiling:
		var duration := minf(float(cfg.wet_s), h.wet / maxf(0.01, Tuning.f("matter.dry_per_s")))
		var until_s := VoxelPart.clock() + duration
		if until_s > float(p.get_meta(&"razor_wet_until", 0.0)):
			p.set_meta(&"razor_wet_until", until_s)
			cuts[p] = {"end": until_s, "local": p.to_local(h.point), "d": p.global_basis.inverse() * h.normal}
	note("wet", p)


func work(dt: float) -> void:
	super(dt)
	for p in cuts.keys():
		var until_s := float(cuts[p].end)
		if not is_instance_valid(p) or float(p.get_meta(&"razor_wet_until", -1.0)) != until_s:
			cuts.erase(p)
		elif p.missing or p.severed or VoxelPart.clock() >= until_s:
			p.remove_meta(&"razor_wet_until")
			cuts.erase(p)
	for mark: Dictionary in scars.duplicate():
		if not is_instance_valid(mark.b) or mark.b.broken or age >= float(mark.end):
			scars.erase(mark)
	for jet: Dictionary in jets.duplicate():
		if age >= float(jet.end):
			jets.erase(jet)


func stream(dt: float) -> Dictionary:
	var ray := super(dt)
	if ray.is_empty():
		focus.clear()
		return ray
	if age < _pause_until:
		ray.to = Geometry3D.get_closest_point_to_segment(_joint, ray.from, ray.to)
		ray.hit = {}
		focus.clear()
		return ray
	var hit: Dictionary = ray.hit
	if hit.is_empty() or hit.get("fighter") != null:
		focus.clear()
		return ray
	var b := SolidPieces.breakable_of(hit.collider)
	if not is_instance_valid(b) or b.broken or b.kind not in HARD or _props.has(b):
		focus.clear()
		return ray
	var pt := b.to_local(hit.at)
	if focus.is_empty() or focus.b != b or pt.distance_to(focus.local) > float(cfg.focus_m):
		focus = {"b": b, "local": pt, "time": 0.0, "normal": hit.n}
		note("aimed", hit.at)
	focus.time = float(focus.time) + dt
	if age >= _spray_at:
		_spray_at = age + float(cfg.chip_s)
		splash(hit.at, hit.n, 4, 2.8, 0.038, _impact_colors())
	if float(focus.time) >= Tuning.f("blades.beam_full_depth_s"):
		_score(b, hit.at, ray.dir, hit.n)
		focus.clear()
	return ray


func _score(b: Breakable, at: Vector3, way: Vector3, n: Vector3) -> void:
	# Breakable damage grows as the square of impulse. Halving the impulse
	# would score only a quarter of a full-pressure cut.
	var J := budget * sqrt(Tuning.f("blades.water_jet_hard_damage"))
	_props[b] = true                      # at most one full notch in each stone
	if not b.struck(at, J, way):
		note("beaded", at)
		return
	_groove(b, at, n, true)
	note("scored", at)
	cue("impact_stone", at)
	splash(at, n, 16, 3.7, 0.056, Nozzle.CHIP)


func _prop(b: Breakable, at: Vector3, way: Vector3, k: float, swept := false) -> void:
	if not is_instance_valid(b) or b.broken or _props.has(b):
		return
	if b.kind in HARD:
		if spec.form == "beam":
			return                        # the sustained stream owns hard cover
		_props[b] = true
		var cap := budget * sqrt(Tuning.f("blades.hard_material_damage")) * k
		if swept and is_instance_valid(SolidPieces.current):
			SolidPieces.current.set_cast_cap(cast_id, cap)
		elif not swept:
			b.struck(at, cap, way)
		note("blocked", at)
		return
	_props[b] = true
	if not swept:
		b.struck(at, budget * (1.0 if b.kind == "wood" else k), way)
	if is_instance_valid(Matter.current):
		Matter.current.contact_prop(b, at, "water")
	if b.kind == "wood":
		_groove(b, at, -way, false)
		note("split", at)
		splash(at, -way, 11, 3.0, 0.051, Nozzle.WOOD)


func _groove(b: Breakable, at: Vector3, n: Vector3, hard: bool) -> void:
	if not is_instance_valid(b) or b.broken:
		return
	scars.append({"b": b, "local": b.to_local(at), "normal": b.global_basis.inverse() * n.normalized(),
		"born": age, "end": age + float(cfg.scar_s), "hard": hard})


func felt(school: String, at: Vector3, r: float, _energy: float, from: Vector3) -> void:
	if school not in ["earth", "ice"]:
		return
	for p: SolidPieces.Piece in thrown:
		if not p.in_flight() or p.pos.distance_to(at) > r or not sees(p.pos, at):
			continue
		var nozzle: Dictionary = p.get_meta(&"nozzle")
		if school == "earth":
			p.state = SolidPieces.GONE
			note("stopped", p.pos)
		elif not nozzle.ice:
			nozzle.ice = true
			var turn := -1.0 if from.is_finite() and p.vel.cross(at - from).y < 0.0 else 1.0
			p.vel = p.vel.rotated(UP, turn * float(cfg.ice_turn)) * float(cfg.ice_k)
			note("bent", p.pos)
		else:
			continue
		splash(p.pos, UP, 11, 3.0, 0.067, _impact_colors())
		cue("ice_crack" if school == "ice" else "mud_splat", p.pos)
	if not saw.is_empty():
		var pt := Geometry3D.get_closest_point_to_segment(at, saw.from, saw.to)
		if pt.distance_to(at) <= r and sees(at, pt):
			focus.clear()
			_joint = pt
			_pause_until = age + float(cfg.jam_s)
			note("jammed", pt)
			splash(pt, UP, 12, 2.6, 0.053, _impact_colors())
	for foot: Vector3 in posts.duplicate():
		if foot.distance_to(at) <= r + 0.75:
			posts.erase(foot)
			note("gap", foot)
	if not trap.is_empty() and at.distance_to(trap.at) <= r:
		trap.clear()
		note("buried", at)


func cold(at: Vector3, r: float) -> void:
	_close(at, r, true)


func flame(at: Vector3, r: float) -> void:
	_close(at, r, false)


func _close(at: Vector3, r: float, freeze_cut: bool) -> void:
	for p in cuts.keys():
		if not is_instance_valid(p) or at.distance_to(p.global_position) > r:
			continue
		if float(p.get_meta(&"razor_wet_until", -1.0)) != float(cuts[p].end):
			continue
		p.remove_meta(&"razor_wet_until")
		cuts.erase(p)
		if freeze_cut:
			p.frozen_until = maxf(p.frozen_until, VoxelPart.clock() + float(cfg.freeze_s))
			ClothLayer.frost(p.fighter, p, p.global_position, 0.38)
		else:
			ClothLayer.soak(p.fighter, p, p.global_position, -1.0)
		note("frosted" if freeze_cut else "dry", p)


func paint(out: Array) -> void:
	Nozzle.paint(self, out)


func glows() -> Array:
	if focus.is_empty() or saw.is_empty():
		return []
	return [{"at": saw.to - saw.dir * 0.14, "e": 0.92, "c": Nozzle.BLUE, "r": 1.14}]
