extends RefCounted
## One cast, one allowance of fittings. Structure and HangingSign retain
## ownership of their loads. Only the removed iron enters SolidPieces.
const Sign := preload("res://scripts/ordan/maps/hanging_sign.gd")
const Growth := preload("res://scripts/duel/pairs/growth.gd")
const FITTINGS := ["bracket", "torch_holder", "chain", "gate_bar", "sconce"]
const LOADS := ["lantern", "torch", "chandelier", "shelf", "sign"]
var flying: Array[SolidPieces.Piece] = []
var released := 0


static func _removable(c: Node, b: Breakable) -> bool:
	if not is_instance_valid(b) or b.broken or b.masonry or not b.carrying or b.is_queued_for_deletion():
		return false
	if b.kind not in ["iron", "steel", "metal"] or b.family not in FITTINGS or b.collision_layer == 0:
		return false
	if not c.court.is_ancestor_of(b) or b.has_meta(&"protected") or b.has_meta(&"awake_wall") or b.has_meta(&"riders"):
		return false
	if b.structure == null:
		return b.node < 0
	# A socket can carry lights and other small hanging loads, never
	# masonry, arches, stacks, walls or another load-bearing support.
	var s := b.structure
	var id := b.node
	if not is_instance_valid(s) or id < 0 or id >= s.size() or s.blocks[id] != b or s.state[id] != Structure.SLEEP:
		return false
	var g := s.graph
	if g.group[id] >= 0 or s.stack_of[id] >= 0 or not g.carries[id].is_empty():
		return false
	for child in g.hung_by[id]:
		var load_body: Breakable = s.blocks[child]
		if not is_instance_valid(load_body) or load_body.is_queued_for_deletion() or load_body.masonry or load_body.has_meta(&"protected") or load_body.family not in LOADS:
			return false
		if s.state[child] != Structure.SLEEP or g.group[child] >= 0 or s.stack_of[child] >= 0 or not g.carries[child].is_empty() or not g.hung_by[child].is_empty():
			return false
	return true


static func _candidate(c: Node, at: Vector3, target: StaticBody3D, centre: Vector3, strength: float, size_m: float, out: Array) -> void:
	var d := at.distance_to(centre)
	if d > float(c.cfg.fixture_radius_m):
		return
	var q := PhysicsRayQueryParameters3D.create(at, centre, c.MASK, [target.get_rid()])
	if not c.get_world_3d().direct_space_state.intersect_ray(q).is_empty():
		return
	out.append({"target":target, "at":centre, "distance":d, "strength":strength, "size":size_m})


func pull(c: Node, at: Vector3, magnitude: float) -> int:
	var limit := 1 if c.spec.form == "rune" else int(c.cfg.fixture_n)
	if c.retired or released >= limit or magnitude < float(c.cfg.fixture_scale) or not at.is_finite():
		return 0
	if not is_instance_valid(c.source) or not c.source.alive or not c.home.live():
		return 0
	var choices := []
	for b: Breakable in Breakable.all:
		if _removable(c, b):
			var box := Growth.box_of(b)
			_candidate(c, at, b, box.get_center(), b.hp, box.size.length(), choices)
	if is_instance_valid(c.duel) and is_instance_valid(c.court.relics) and c.duel.phase in ["fight", "final_test"] and not c.duel.decided:
		for board: Sign in c.court.relics.signs:
			if not is_instance_valid(board) or board.state not in [Sign.HUNG, Sign.SWAY]:
				continue
			# Pull the nearer iron shackle at the top of its real rope.
			var pin := Vector3.INF
			for rope: CollisionShape3D in board._ropes:
				var end := rope.to_global(Vector3.UP * Sign.CHAIN_M * 0.5)
				if at.distance_squared_to(end) < at.distance_squared_to(pin):
					pin = end
			_candidate(c, at, board.body, pin, float(c.cfg.fixture_strength), Sign.CHAIN_M, choices)
	choices.sort_custom(func(a, b): return a.distance < b.distance)
	var before := released
	for q: Dictionary in choices:
		if released >= limit or c.retired:
			break
		var force := float(c.cfg.fixture_strength) * magnitude * (1.0 - 0.5 * float(q.distance) / float(c.cfg.fixture_radius_m))
		if force <= float(q.strength) or not is_instance_valid(q.target):
			continue
		if q.target is Breakable:
			var b: Breakable = q.target
			if not _removable(c, b):
				continue
			b.away() # synchronous loss of the exact support, including its footprint
		else:
			var board := q.target.get_parent() as Sign
			if not is_instance_valid(board) or board.state not in [Sign.HUNG, Sign.SWAY]:
				continue
			# The same swept clearance, landing and guarded impact as a cut.
			board._release(c.duel, Vector3.ZERO)
			board._place(c.duel.clock)
			if board.state == Sign.FALL:
				c.note("dropped", int(c.told.get("dropped", 0)) + 1)
		released += 1
		c.cue("brand_clang", q.at)
		_launch(c, q.at, at, q.size, magnitude)
		c.note("wrenched", released)
	return released - before


func _launch(c: Node, start: Vector3, to: Vector3, length_m: float, magnitude: float) -> void:
	var speed := float(c.cfg.fixture_speed)
	var j := minf(float(c.cfg.fixture_J), float(c.budget)) * minf(1.0, magnitude / Tuning.f("size.max_scale"))
	var axis := start.direction_to(to)
	if axis.is_zero_approx() or j <= 0.0:
		return
	# A broken U-shaped fitting, with both feet torn out. The sweep
	# fits this same voxel hull in rendered and headless play.
	var unit := clampf(length_m / 5.0, 0.034, 0.082)
	var cubes := []
	for i in range(-2, 3):
		cubes.append(VoxelShape.cube(Vector3.RIGHT * unit * i, unit, Color("485364"), 0.0))
		if absi(i) == 2:
			cubes.append(VoxelShape.cube(Vector3(i, 1, 0) * unit, unit, Color("a1adbb"), 0.0))
			cubes.append(VoxelShape.cube(Vector3(i, 2, 0) * unit, unit, Color("fdac45"), 0.65))
	var p: SolidPieces.Piece = c.court.solid.spawn({"cast":c.cast_id, "caster":c.source, "school":"metal", "mat":"metal_ingot",
		"form":"bolt", "kind":"blunt", "leading":"blunt", "can_sever":false, "clash":true, "cubes":cubes,
		"mass_kg":j / speed, "size_m":unit * 5.0, "pos":start, "vel":axis * speed, "on_contact":_contact.bind(c, j)})
	p.hits = p.bounces + 1 # no automatic damage ahead of the guarded contact
	p.set_meta(&"unique_pair", c)
	p.set_meta(&"school_trial", true)
	p.set_meta(&"wrench_until", c.age + start.distance_to(to) / speed)
	flying.append(p)


static func _contact(p: SolidPieces.Piece, hit: Dictionary, c: Node, j: float) -> void:
	if not is_instance_valid(c) or p.caster != c.source or p.cast != c.cast_id or p.has_meta(&"catcher_hold"):
		return
	p.state = SolidPieces.GONE
	if c.retired or not hit.get("first", false):
		return
	if p.ward_hit or hit.get("ward", false) or hit.get("curtain", false) or not is_instance_valid(c.source) or not c.source.alive:
		return
	var f: Fighter = hit.get("fighter")
	var part: VoxelPart = hit.get("part")
	if not is_instance_valid(f) or not c.eligible(f) or not is_instance_valid(part) or part.fighter != f or part.severed or part.missing:
		return
	if c.warded(f, hit.dir, hit.at, "metal"):
		return
	# Real swept contact, still limited by the shared per-victim budget.
	# This loose iron has no second magnet, knockdown or size effect.
	var h: HitEvent = c.blow(f, part, hit.at, hit.dir, minf(j, p.mass_kg * float(hit.speed)), "metal", "blunt")
	if h != null:
		h.set_meta(&"bone_safe", true)
		h.set_meta(&"school_trial", true)
		h.set_meta(&"wrench_piece", p.id)


func busy(c: Node) -> bool:
	for p: SolidPieces.Piece in flying.duplicate():
		if p.caster != c.source or p.cast != c.cast_id or p.has_meta(&"catcher_hold"):
			flying.erase(p)
		elif p.state == SolidPieces.GONE or c.retired or c.age >= float(p.get_meta(&"wrench_until")):
			p.state = SolidPieces.GONE
			flying.erase(p)
	return not flying.is_empty()


func clear(c: Node) -> void:
	for p: SolidPieces.Piece in flying:
		if p.caster == c.source and p.cast == c.cast_id and not p.has_meta(&"catcher_hold"):
			p.state = SolidPieces.GONE
	flying.clear()
