extends "res://scripts/duel/pairs/razor.gd"
## Blades then Water. The wet path is also a fuse, with no friendly end.
const Trace := preload("res://scripts/duel/pairs/wet_trace.gd")
const Rain := preload("res://scripts/duel/pairs/wet_line_art.gd")
var trail: Trace
var path := {}                        # charged cells and distance along the channel
var flash_at := -INF
var cuts := {}                        # cut part -> clock when it dries
var _shocked := {}
var _drip := 0.0
var _last_step := Vector3.INF


func start() -> void:
	trail = Trace.new(self)
	trail.width = float(cfg.width_m)
	trail.rise = float(cfg.floor_step)
	trail.cap = int(cfg.max_cells)
	lasting = true                    # the whole network costs one zone, including its ice
	super()


func release_look() -> Dictionary:
	return {"chunks": [Art.GOLD, Rain.WATER], "sparks": [Rain.FOAM], "light": Rain.WATER, "n": 12}


func busy() -> bool:
	return super() or not trail.cells.is_empty() or not cuts.is_empty()


func _drawing() -> Callable: return Rain.flying
func _impact_colors() -> Array: return [Rain.WATER, Rain.FOAM]


func _flash() -> Dictionary:
	return {"kind": "plaster", "colors": _impact_colors(), "fill": 0.10, "size": 0.043, "climb_s": 0.10,
		"burn_s": 0.25, "linger_s": 0.42, "top": 0.8, "run_m": 0.35}


func _send(at: Vector3, way: Vector3, k: float, turn := 0.0, speed := -1.0) -> void:
	var n := thrown.size()
	super(at, way, k, turn, speed)
	if thrown.size() > n and spec.form != "raise":
		trail.draw_segment(feet_point() + UP * 0.12, at)


func _edge_reached(p: SolidPieces.Piece, at: Vector3) -> void:
	if not retired:
		trail.draw_segment(p.prev, at)


func wall() -> void:
	super()
	for i in range(1, posts.size()):
		var a: Vector3 = posts[i - 1]
		var b: Vector3 = posts[i]
		if sees(a + UP * 0.14, b + UP * 0.14):
			trail.draw_segment(a, b)


func _circle(at: Vector3, radius: float) -> void:
	var n := maxi(12, ceili(TAU * radius / 0.25))
	var last := Vector3.INF
	for i in range(n + 1):
		var way := flat_aim().rotated(UP, TAU * i / n)
		var to := at + way * radius
		if not sees(at + UP * 0.12, to + UP * 0.12):
			last = Vector3.INF
			continue
		if last.is_finite():
			trail.draw_segment(last, to)
		last = to


func _ring() -> void:
	super()
	if not fan.is_finite() and not retired:
		_circle(feet_point(), spec.radius_m)


func _slice(f: Fighter, p: VoxelPart, at: Vector3, way: Vector3, k: float, turn := 0.0) -> void:
	# Reserve one share for a later lightning hit. No amount of sawing can spend it.
	var left := left_for(f) / maxf(0.001, budget)
	if not _shocked.has(f):
		left -= float(cfg.arc_k)
	if left > 0.0:
		super(f, p, at, way, minf(k * (1.0 - float(cfg.arc_k)), left), turn)


func _prepare(h: HitEvent) -> void:
	h.wet = clampf(float(share.get("water", 0.0)) * float(cfg.wet_cut), 0.0, 1.0)


func _on_prop(b: Breakable, at: Vector3) -> void:
	if is_instance_valid(Matter.current):
		Matter.current.contact_prop(b, at, "water")


func _on_beast(p: VoxelPart, h: HitEvent) -> void:
	if is_instance_valid(Matter.current):
		Matter.current.wet_part(p, h.wet)
	note("soaked", p)


func _on_body(h: HitEvent, p: VoxelPart) -> void:
	if h.wet <= 0.0 or retired:
		return
	var ends := VoxelPart.clock() + h.wet / maxf(0.01, Tuning.f("matter.dry_per_s"))
	ends = maxf(ends, float(p.get_meta(&"razor_wet_until", 0.0)))
	p.set_meta(&"razor_wet_until", ends)
	cuts[p] = ends
	cue("mud_splat", h.point)
	note("soaked", p)


func _dry(p: VoxelPart, freeze_cut: bool) -> void:
	var until_s := float(cuts[p])
	cuts.erase(p)
	if not is_instance_valid(p) or float(p.get_meta(&"razor_wet_until", -1.0)) != until_s:
		return
	p.remove_meta(&"razor_wet_until")
	if freeze_cut:
		p.frozen_until = maxf(p.frozen_until, VoxelPart.clock() + float(cfg.freeze_s))
		ClothLayer.frost(p.fighter, p, p.global_position, 0.45)
		note("frosted", p)
		return
	if is_instance_valid(Matter.current):
		Matter.current.add_part(p, "wet", -1.0)
	ClothLayer.soak(p.fighter, p, p.global_position, -1.0)
	note("dried", p)


func work(dt: float) -> void:
	if retired:
		trail.cells.clear()
		path.clear()
		cuts.clear()                   # the cut's clock keeps running without the lane
		coat = 0.0
		held = -1.0
	for p: SolidPieces.Piece in thrown:
		if not retired and p.in_flight():
			trail.draw_segment(p.prev, p.pos)
	var waited := not trap.is_empty()
	var centre: Vector3 = trap.get("at", Vector3.INF)
	super(dt)
	if waited and trap.is_empty() and told.has("sprung"):
		_circle(centre, spec.radius_m * 0.8)
	trail.grow(dt)
	for k: Vector2i in trail.cells.keys():
		if float(trail.cells[k].t) >= float(cfg.wet_s) or preload("res://scripts/duel/pairs/salt_ground.gd").here(self, trail.place(k)):
			trail.cells.erase(k)
			path.erase(k)
	for p in cuts.keys():
		if not is_instance_valid(p) or p.severed or p.missing or VoxelPart.clock() >= float(cuts[p]):
			cuts.erase(p)
	if age - flash_at > float(cfg.arc_s):
		path.clear()
	if age < _drip:
		return
	_drip = age + float(cfg.drip_s)
	if not saw.is_empty():
		trail.draw_segment(saw.from, saw.to)
	if coat > 0.0 and not source.in_air():
		var here := feet_point()
		if not _last_step.is_finite() or _last_step.distance_to(here) > 1.8:
			_last_step = here
		trail.draw_segment(_last_step, here)
		_last_step = here
	if not trail.cells.is_empty():
		for f: Fighter in Growth.bodies():
			if not home.can_hit(f) or not trail.feet_in(f, trail.cells):
				continue
			var p := leg(f)
			if p != null and is_instance_valid(Matter.current):
				Matter.current.wet_part(p, 0.08)


func wet_at(at: Vector3) -> bool:
	return not retired and trail != null and trail.has(at)


func cold(at: Vector3, r: float) -> void:
	for p in cuts.keys():
		if is_instance_valid(p) and p.global_position.distance_to(at) <= r:
			_dry(p, true)
	var frozen := trail.network(at, r, float(cfg.chain_m))
	if frozen.is_empty():
		return
	if ice == null:
		make_ice(float(cfg.ice_s))
	for k: Vector2i in frozen:
		var cell: Dictionary = trail.cells[k]
		cell.t = 0.0
		ice.cells[k] = cell
		trail.cells.erase(k)
		path.erase(k)
	cue("ice_grow", at)
	note("frozen", frozen.size())


func flame(at: Vector3, r: float) -> void:
	melt(at, r)
	for p in cuts.keys():
		if is_instance_valid(p) and p.global_position.distance_to(at) <= r:
			_dry(p, false)
	var dry := trail.around(at, r)
	for k: Vector2i in dry:
		trail.cells.erase(k)
		path.erase(k)
	if not dry.is_empty():
		cue("steam_hiss", at)
		note("gap", dry.size())


func spark(at: Vector3, r: float) -> void:
	conduct(at, r, -1)


## The caller is the real lightning contact. A foot either stands in this connected
## channel now or has stepped clear. There is one reserved shock, including on us.
func conduct(at: Vector3, r: float, seat: int) -> void:
	if retired or age - flash_at < float(cfg.pulse_s) or trail.cells.is_empty():
		return
	var reached := trail.network(at, r, float(cfg.chain_m))
	if reached.is_empty():
		return
	path = reached
	flash_at = age
	note("conducted", path.size())
	for f: Fighter in Growth.bodies():
		if not home.can_hit(f) or _shocked.has(f) or not trail.feet_in(f, path):
			continue
		var p := leg(f)
		var J := minf(left_for(f), budget * float(cfg.arc_k))
		if p == null or J < 0.05:
			continue
		_shocked[f] = true
		_given[f.get_instance_id()] = budget - left_for(f) + J
		var h := HitEvent.new()
		h.caster_id = seat
		h.school = "lightning"
		h.spell_name = spec.name
		h.kind = "burn"
		h.point = p.global_position - UP * p.half_ext.y
		h.velocity = UP * float(cfg.strike_mps)
		h.normal = -UP
		h.mass_kg = J / float(cfg.strike_mps)
		h.charge_e = float(cfg.charge)
		h.can_sever = false
		h.set_meta(&"school_trial", true)
		h.set_meta(&"no_auto_ignite", true)
		h.set_meta(&"bone_safe", true)
		if not home.room.strike(self, f, h, J) and is_instance_valid(HitQueue.current):
			HitQueue.current.push(h, f, p, J, h.point, -1, UP)
		splash(h.point, UP, 8, 2.8, 0.05, [Rain.FOAM, Rain.ARC], 2.0)
		note("back_arc" if f == source else "forward_arc", f)


func hazard(at: Vector3) -> Vector3:
	if ice != null:
		var slip := ice.near(at, 0.42)
		if slip.is_finite():
			return slip
	return super(at)


func paint(out: Array) -> void:
	Rain.paint(self, out)


func glows() -> Array:
	if age - flash_at < float(cfg.arc_s) and not path.is_empty() and trail.cells.has(path.keys()[0]):
		return [{"at": trail.place(path.keys()[0]) + UP * 0.15, "e": 2.0, "c": Rain.ARC, "r": 1.7}]
	return []
