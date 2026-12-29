extends "res://scripts/duel/pairs/sky_cast.gd"
## DESIGN, Blades payload guard. Marking an intact part, knocking a
## standing foe down, or passing through another person's wound can
## never license a finish. All contacts share one physical cut ledger.
const Gold := preload("res://scripts/duel/pairs/weight_edge.gd")
const Hook := preload("res://scripts/duel/pairs/hook_line.gd")
var _ledger := {}
var _finished := false


func start() -> void:
	court.hits.landed.connect(_confirm)
	super()


func release_look() -> Dictionary:
	return Gold.look()


func warning(q: Dictionary) -> void:
	if marks.size() == 1:
		cue("stone_whistle", q.at + UP * float(cfg.drop_m))


func _low(f: Fighter) -> bool:
	return f.state == "down" or f.kneeling


func _ready_cut(f: Fighter, p: VoxelPart, at: Vector3) -> bool:
	return not f is Creature and not p.stone and p.frozen_until <= VoxelPart.clock() and not SpellHits.turned_by_ice(p, "cut", "blades") and Hook.prepared(f, p, at)


func qualifies(f: Fighter, p: VoxelPart, at: Vector3) -> bool:
	if _finished or _ledger.has("severed_part") or spec.form not in ["bolt", "beam", "nova", "imbue"]:
		return false
	return spec.size_class == RecognitionResult.Size.LARGE and _low(f) and _ready_cut(f, p, at)


func _height_limit(f: Fighter, p: VoxelPart) -> int:
	# Even if all chips were in a single slice of the narrowest
	# section, the ordinary lost-share test must remain negative.
	if f.sever_rules.is_empty():
		return Tuning.i("chip.vox_min")
	var axis: int = p._root_axis()[0] if p.def.get("ca") != null else 1
	var layers := maxi(1, p.grid[axis])
	var fraction := float(f.sever_rules.get("stage_lost_share", 0.0))
	return maxi(0, ceili(fraction * float(p.fx.size()) / layers) - 1)


func _strike_point(q: Dictionary, f: Fighter, late: bool) -> VoxelPart:
	var eye: Vector3 = q.at + UP * float(cfg.drop_m)
	if f is Creature:
		return brushes(f, q.at + UP * 1.23, float(q.r) + 0.97)
	if late:
		return leg(f)
	# Sample the visible body beneath the blade. A wounded leg on
	# the far side of the torso is not an automatic homing target.
	var best := INF
	var chosen: VoxelPart
	for p: VoxelPart in f.parts:
		if not is_instance_valid(p) or p.severed or p.missing or p.freeze:
			continue
		var at := p.global_position
		var gap := (at - (q.at as Vector3)).slide(UP).length()
		if gap > float(q.r) + 0.16 or not _clear(q, at):
			continue
		var end := Vector3(at.x, eye.y, at.z)
		var ray := PhysicsRayQueryParameters3D.create(end, at, VoxelPart.LAYER_BODY)
		var hit := get_world_3d().direct_space_state.intersect_ray(ray)
		if not hit.is_empty() and hit.collider != p:
			continue
		var weight := gap * 1.68 - (at.y - eye.y) * 0.34
		if p == f.torso:
			weight += 0.24
		if weight < best:
			chosen = p
			best = weight
	return chosen


func contact(q: Dictionary, f: Fighter, late: bool) -> void:
	var p := _strike_point(q, f, late)
	if p == null or p.severed or p.missing or p.freeze:
		return
	var id := f.get_instance_id()
	q.seen[id] = true
	var point := skin_at(f, q.at + UP * 1.23) if f is Creature else p.global_position
	if not _clear(q, point):
		return
	if p.stone or p.frozen_until > VoxelPart.clock() or SpellHits.turned_by_ice(p, "cut", "blades"):
		note("shattered", p)
		cue("brand_clang", point)
		return
	var hazard_ := late or spec.form in ["rune", "raise", "wall"]
	var direction := Vector3.DOWN if not late else (q.axis as Vector3)
	var at := point if f is Creature else _comes_in(p, point, direction)
	var prior := not hazard_ and qualifies(f, p, at)
	var amount := budget * float(q.k) * float(cfg.hit_k)
	if late:
		amount *= float(cfg.floor_k)
	var h := blow(f, p, at, direction, amount, "blades", "cut")
	if h == null:
		return
	h.set_meta(&"school_trial", true)
	h.set_meta(&"bone_safe", true)
	h.set_meta(&"drop_cast", get_instance_id())
	h.set_meta(&"depth_k", minf(by_size("depth"), float(cfg.core_k if p == f.head or p == f.torso else cfg.skin_k)))
	SpellHits.set_edge(h, (q.axis as Vector3).cross(UP) * float(cfg.edge_m))
	SpellHits.set_cast(h, _ledger)
	if not f is Creature:
		var ceiling := _height_limit(f, p)
		if _ready_cut(f, p, at):
			ceiling = maxi(ceiling, p.fx.size() - p.alive_count + Tuning.i("chip.vox_min"))
		h.set_meta(&"drop_limit", ceiling)
	if prior:
		h.set_meta(&"prior_stage", p.get_instance_id())
		note("qualified", p)
	var speed := float(cfg.push_mps) * sqrt(float(q.k)) * (0.55 if late else 1.0)
	pay_off(f, q.axis, speed / maxf(0.1, Tuning.f("knockback.gain_hit")), Gold.print_of(), "blades")
	if not late and not _low(f):
		var span := control(f, float(cfg.down_s))
		if span > 0.0:
			if f is Creature:
				f.stagger = maxf(f.stagger, span)
			elif f.state == "stand":
				f.fall(span)
			note("weighted", id)
	splash(at, UP, 9, 1.8, 0.056, Gold.PALE, 0.84)
	cue("impact_blades_body", at)
	note("edge", p)
	note("pressure", id)
	if spec.form == "imbue":
		note("returned", id)


func _confirm(h: HitEvent, f: Fighter, p: VoxelPart, res: Dictionary) -> void:
	if get_meta(&"rolled_receipt","")=="chaos+blades":
		return
	if retired or _finished or h.get_meta(&"drop_cast", 0) != get_instance_id() or not h.has_meta(&"prior_stage"):
		return
	if not is_instance_valid(p) or p.get_instance_id() != int(h.get_meta(&"prior_stage")) or p.fighter != f or not eligible(f):
		return
	if float(res.get("dmg", 0.0)) <= 0.0 or res.get("blocked", false) or res.get("stopped", false) or not qualifies(f, p, h.point):
		return
	var kept := PackedInt32Array()
	for i in p.alive.size():
		if p.alive[i]:
			kept.append(i)
	if kept.is_empty():
		return
	var detached := {"severed":[], "removed":[]}
	f.sever(p, detached, kept)
	if p.severed:
		_finished = true
		_ledger["severed_part"] = p.part_name
		h.set_meta(&"severed_part", p.part_name)
		note("finished", p)
		cue("bone_click", h.point)


func _break_at(at: Vector3, r: float) -> void:
	for q: Dictionary in marks.duplicate():
		var centre: Vector3 = q.at + UP * clampf(at.y - q.at.y, 0.0, float(cfg.drop_m))
		if at.distance_to(centre) <= r + 0.25:
			marks.erase(q)
			cue("brand_clang", centre)
			note("broken", centre)
	for q: Dictionary in fields.duplicate():
		if q.at.distance_to(at) <= r + 0.32:
			finish(q)
			note("broken", q.at)


func felt(school: String, at: Vector3, r: float, energy: float, from: Vector3) -> void:
	super(school, at, r, energy, from)
	if not retired and school == "earth":
		_break_at(at, r)


func cold(at: Vector3, r: float) -> void:
	if not retired:
		_break_at(at, r)


func paint(out: Array) -> void:
	for q: Dictionary in marks:
		Gold.sky(out, q, age, float(cfg.drop_m))
	for q: Dictionary in fields:
		if spec.form in ["wall", "raise"]:
			var d: Vector3 = q.axis
			var h := 1.66 if spec.form == "raise" else 1.04
			for i in 17:
				var p: Vector3 = q.at + UP * ((i + 1) * h / 17.0)
				out.append(VoxelShape.cube(p, 0.128, Gold.STEEL, 0.54))
				out.append(VoxelShape.cube(p + d * 0.081, 0.082, Gold.PEARL, 1.33))
			Gold.edge(out, q.at + UP * h, UP, d.cross(UP), float(cfg.post_m), age, true)
	if not trap.is_empty():
		Gold.edge(out, trap.at + UP * 0.061, flat_aim(), flat_aim().cross(UP), 0.37, age)
	if coat > 0.0 and is_instance_valid(source):
		for side: int in [-1, 1]:
			var d := flat_aim().rotated(UP, side * PI * 0.5 + 0.2 * sin(age * 3.4))
			Gold.edge(out, source.torso.global_position + d * 0.38, Vector3.DOWN, d, 0.23, age)
	if not jet.is_empty():
		var start_at: Vector3 = jet.from
		for i in 47:
			var u := fposmod(float(i) / 47.0 + age * 1.68, 1.0)
			out.append(VoxelShape.cube(start_at.lerp(jet.to, u), 0.068, Gold.GILT, 1.14))
