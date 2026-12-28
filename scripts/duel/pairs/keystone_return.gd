extends "res://scripts/duel/pairs/through_blow.gd"
## Hold only the masonry this cast broke. Chunks retain their own shape and
## mesh and cannot enter the ordinary loose-ammunition pool in the meantime.
const Gilt := preload("res://scripts/duel/pairs/keystone_return_art.gd")
var loans := []
var echoes := []
var pave := {}
var flagstone: StaticBody3D
var _seal_until := INF
var spent := false
var _rise_at := INF


func start() -> void:
	lasting = true
	super()


func supports(f: Fighter) -> bool:
	return super(f) and (not f is Creature or int((f as Creature).memory.get("summoner", -1)) != source.slot)


func release_look() -> Dictionary:
	return {"chunks": Art.STRATA, "sparks": [Gilt.GOLD, Art.WHITE], "light": Gilt.GOLD, "n": 12}


func launch_stone(dir: Vector3, k := 1.0) -> void:
	var rock := throw_body("earth", budget * k, _land, Gilt.missile, ev.tip, dir, float(cfg.strike_mps))
	if rock != null:
		rock.mass_kg = stone_mass()
		rock.g = 0.0
		rock.can_sever = false
		rock.hits = rock.bounces + 1
		rock.set_meta(&"strike_k", k)
		rock.set_meta(&"keystone_return", rewind_piece)


func surface(hit: Dictionary, _k: float) -> void:
	pulse(hit.at, -hit.dir, "split")
	note("cover", hit.at)


func worn(h: HitEvent, p: VoxelPart) -> void:
	if coat <= 0.0 or retired or h.kind == "burn" or h.momentum() <= 0.0:
		return
	super(h, p)
	coat = 0.0


func _answer() -> void:
	super()
	if told.has("shed"):
		coat = 0.0


func _tap(b: Breakable, at: Vector3, d: Vector3, k: float) -> void:
	if not masonry(b) or taps.has(b.get_instance_id()):
		return
	var j := budget * float(cfg.hit_k) * k
	if not rewind_piece(b, at, j, d):
		taps[b.get_instance_id()] = true
		b.struck(at, j, d)


func rewind_piece(b: Breakable, at: Vector3, strength: float, dir: Vector3) -> bool:
	if retired or mute or strength < Breakable.J_MIN or not masonry(b) or b.is_queued_for_deletion():
		return false
	if taps.has(b.get_instance_id()) or loans.size() >= int(cfg.chips):
		return false
	if b.has_chunk_model and not b._assembled:
		if is_instance_valid(b.structure) and b.node >= 0:
			b.structure.unbatch(b.node)
		b._assemble()
	var choices := []
	for part: Dictionary in b._chunks:
		if not part.alive or not is_instance_valid(part.node) or not is_instance_valid(part.shape) or part.shape.disabled:
			continue
		var v: Vector3 = b.to_global(part.c) - at
		var along := v.dot(dir)
		var gap := v.slide(dir).length()
		if gap < float(cfg.hole_m) and along >= -0.26 and along < float(cfg.through_m):
			choices.append({"part": part, "rank": gap + absf(along) * 0.13})
	choices.sort_custom(func(i, j): return i.rank < j.rank)
	var n := mini(int(cfg.chips) - loans.size(), clampi(2 + int(strength / 7.0), 2, int(cfg.per_prop)))
	var start_n := loans.size()
	for slot: Dictionary in choices.slice(0, n):
		_borrow(b, slot.part, dir)
	# A spell slab has one collider and no fracture template. Never borrow
	# an entire structural wall or a load-bearing floor as a fallback.
	if b._chunks.is_empty() and b.structure == null and is_instance_valid(b.whole_shape):
		var shape := b.whole_shape.shape as BoxShape3D
		if shape != null and not b.whole_shape.disabled and shape.size.length() <= float(cfg.whole_m):
			_borrow(b, {}, dir)
	if loans.size() == start_n:
		return false
	taps[b.get_instance_id()] = true
	note("breach", b)
	cue("stone_burst", at)
	return true


func _borrow(b: Breakable, piece: Dictionary, d: Vector3) -> void:
	var shape: CollisionShape3D = b.whole_shape if piece.is_empty() else piece.shape
	var centre: Vector3 = shape.global_position if piece.is_empty() else b.to_global(piece.c)
	var i := loans.size()
	var lift := UP * (0.35 + 0.13 * (i % 4))
	var side := d.cross(UP).normalized() * sin(i * 2.36) * 0.45
	var displacement := d * (0.72 + 0.14 * (i % 3)) + lift + side
	var stop := PhysicsRayQueryParameters3D.create(centre, centre + displacement, MASK, [b.get_rid()])
	var obstruction := get_world_3d().direct_space_state.intersect_ray(stop)
	if not obstruction.is_empty():
		displacement = displacement.limit_length(maxf(0.0, centre.distance_to(obstruction.position) - 0.21))
	var entry := {"b": b, "shape": shape, "pose": shape.global_transform, "base": b.global_transform,
		"at": centre, "piece": piece, "visible": b.visible, "d": d, "throw": displacement, "offset": Vector3.ZERO,
		"born": age, "due": age + Tuning.f("combo.time.replay_s"), "k": 1.0}
	if piece.is_empty():
		b.visible = false
		entry["size"] = (shape.shape as BoxShape3D).size
	else:
		piece.alive = false
		entry["original"] = piece.node.transform
		entry.k = clampf(sqrt(float(piece.litres) / 13.0), 0.47, 1.0)
	shape.set_meta(&"keystone_owner", get_instance_id())
	shape.disabled = true
	loans.append(entry)


func _valid(q: Dictionary) -> bool:
	return is_instance_valid(q.b) and not q.b.broken and not q.b.is_queued_for_deletion() and is_instance_valid(q.shape) \
		and not q.shape.is_queued_for_deletion() and q.shape.get_meta(&"keystone_owner", 0) == get_instance_id() \
		and (q.piece.is_empty() or (is_instance_valid(q.piece.node) and not q.piece.node.is_queued_for_deletion()))


func _occupants(q: Dictionary, offset: Vector3, returning: bool) -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = q.shape.shape
	query.transform = (q.pose as Transform3D).translated(offset)
	query.margin = 0.018
	query.collision_mask = VoxelPart.LAYER_BODY | VoxelPart.LAYER_CORPSE | Breakable.LAYER_RUBBLE
	var hits := get_world_3d().direct_space_state.intersect_shape(query, 24)
	if returning:
		for entry: Dictionary in hits:
			var p := entry.collider as VoxelPart
			if p == null or not is_instance_valid(p.fighter) or p.fighter == source or not supports(p.fighter):
				continue
			var f: Fighter = p.fighter
			var axis: Vector3 = q.d
			if (f.torso.global_position - (q.at as Vector3)).dot(axis) <= 0.0:
				axis = -axis
			if punch(f, p, p.global_position, axis, float(q.k)):
				note("ejected", f)
	return not hits.is_empty()


func _settle(q: Dictionary, keep: bool) -> void:
	loans.erase(q)
	if not _valid(q):
		return
	var b: Breakable = q.b
	q.shape.remove_meta(&"keystone_owner")
	if keep:
		if q.piece.is_empty():
			b.visible = q.visible
		else:
			q.piece.node.transform = q.original
			q.piece.alive = true
		q.shape.disabled = false
		note("set_back", q.at)
		if not told.has("chimed"):
			cue("rock_knock", q.at)
			note("chimed")
		return
	# Nobody is teleported. An obstructed gap stays open. Do not return
	# other missing chunks or resurrect a structure another attack felled.
	if q.piece.is_empty():
		b.away()
	else:
		q.piece.node.queue_free()
		q.shape.queue_free()
		var pending := loans.any(func(other): return is_instance_valid(other.b) and other.b == b)
		if not pending:
			b._check_carry()
			if b._alive_count() == 0 and not b.broken:
				b.away()
	note("lost", q.at)


func _move_back(q: Dictionary) -> void:
	if not _valid(q):
		loans.erase(q)
		return
	if not q.b.global_transform.is_equal_approx(q.base):
		_settle(q, false)
		return
	var back := age - float(q.due)
	var u := clampf(back / float(cfg.travel_s), 0.0, 1.0)
	var prev: Vector3 = q.offset
	var k := 1.0 - smoothstep(0.0, 1.0, u) if back >= 0.0 else smoothstep(0.0, 0.24, age - float(q.born))
	var offset: Vector3 = q["throw"] * k + UP * sin(PI * k) * 0.21
	if back >= 0.0 and not q.has("waiting"):
		var count := clampi(ceili(prev.distance_to(offset) / 0.065), 1, 12)
		for i in count:
			_occupants(q, prev.lerp(offset, float(i + 1) / count), true)
	if u >= 1.0:
		if not _occupants(q, Vector3.ZERO, false):
			_settle(q, true)
			return
		if back > float(cfg.travel_s) + float(cfg.wait_s):
			_settle(q, false)
			return
		q["waiting"] = true
		note("waiting", q.at)
		offset = q["throw"] * 0.73
	q.offset = offset
	if not q.piece.is_empty():
		q.piece.node.transform = (q.original as Transform3D).translated(q.b.global_basis.inverse() * offset)


func after(f: Fighter, at: Vector3, d: Vector3) -> void:
	var p: VoxelPart = told.get("hammer")
	if mute or not is_instance_valid(p):
		return
	echoes.append({"part": p, "f": f, "local": p.to_local(at), "d": d.normalized(), "born": age,
		"due": age + Tuning.f("combo.time.replay_s")})


func _repeat(q: Dictionary) -> void:
	var p: VoxelPart = q.part if is_instance_valid(q.part) else null
	if p == null or p.missing or p.severed or not is_instance_valid(q.f) or p.fighter != q.f:
		echoes.erase(q)
		return
	if age < float(q.due):
		return
	echoes.erase(q)
	var f: Fighter = q.f
	var at := p.to_global(q.local)
	var d: Vector3 = q.d
	if f is Creature and int((f as Creature).memory.get("summoner", -1)) == source.slot:
		return
	if not eligible(f) or Suture.friendly(self, f) or Knockback.guarded(f) or warded(f, d, at, "earth"):
		return
	var h := blow(f, p, at, d, budget * float(cfg.echo_k), "earth")
	if h != null:
		h.set_meta(&"bone_safe", true)
		h.set_meta(&"school_trial", true)
		eats(h, float(cfg.pit_m) * 0.4)
		pulse(at, d, "split")
		note("crater", p)


func build(at: Vector3, post: bool) -> void:
	super(at, post)
	if is_instance_valid(slab) and post:
		_rise_at = age + 0.19


func _incoming(b: Breakable, at: Vector3, j: float, dir: Vector3) -> void:
	if b != slab or retired or mute or spent or b.hp > 0.0:
		return
	if rewind_piece(b, at, j, dir.normalized()):
		spent = true
		b.hp = b.hp_max * 0.55


func _lean_post() -> void:
	pass


func rune() -> void:
	super()
	if not trap.is_empty():
		_place_stone(trap.at)


func _place_stone(at: Vector3) -> void:
	var box := BoxShape3D.new()
	box.size = Vector3(1.67, 0.084, 1.67)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = box
	query.collision_mask = MASK | VoxelPart.LAYER_BODY | VoxelPart.LAYER_CORPSE | Breakable.LAYER_RUBBLE
	query.transform = Transform3D(Basis.IDENTITY, at + UP * 0.059)
	if not get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty():
		return
	flagstone = StaticBody3D.new()
	flagstone.collision_layer = VoxelPart.LAYER_WORLD
	flagstone.collision_mask = 0
	var col := CollisionShape3D.new()
	col.shape = box
	flagstone.add_child(col)
	add_child(flagstone)
	flagstone.global_transform = query.transform


func _sink_stone() -> void:
	if is_instance_valid(flagstone):
		flagstone.collision_layer = 0
		flagstone.queue_free()
		flagstone = null


func _cross() -> void:
	var tile: Vector3 = trap.get("at", Vector3.INF)
	super()
	if tile.is_finite() and trap.is_empty() and told.has("sprung"):
		_sink_stone()
		pave = {"at": tile, "born": age, "due": age + Tuning.f("combo.time.replay_s")}
		cue("stone_burst", tile)


func hazard(at: Vector3) -> Vector3:
	for q: Dictionary in loans:
		if near_flat(q.at, at, 1.05):
			return q.at
	return super(at)


func felt(school: String, at: Vector3, r: float, _energy: float, _from: Vector3) -> void:
	if school != "chaos" or retired:
		return
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and p.pos.distance_to(at) <= r + p.radius:
			if p.has_meta(&"keystone_return"):
				p.remove_meta(&"keystone_return")
			mute = true
			note("scrambled")
	for q: Dictionary in loops_in(at, r):
		_settle(q, false)
		note("scrambled")
	for q: Dictionary in echoes.duplicate():
		if is_instance_valid(q.part) and at.distance_to(q.part.to_global(q.local)) <= r + 0.24:
			echoes.erase(q)
			note("scrambled")
	if not pave.is_empty() and near_flat(pave.at, at, r):
		_sink_stone()
		pave.clear()
		note("scrambled")
	if stop_at(at, r) or (is_instance_valid(slab) and slab.local_box.grow(r).has_point(slab.to_local(at))):
		mute = true
		note("scrambled")


func loops_in(at: Vector3, r: float) -> Array:
	return loans.filter(func(q): return at.distance_to(q.at) < r + 0.37 or at.distance_to(q.at + q.offset) < r + 0.37)


func work(dt: float) -> void:
	if retired:
		pulses.clear()
		flashes.clear()
		return
	if not is_instance_valid(source) or not source.alive:
		retire()
		return
	super(dt)
	if lifted and not spent and not mute and age >= _rise_at and is_instance_valid(slab):
		spent = rewind_piece(slab, slab.global_position + UP, 36.0, flat_aim())
		_rise_at = INF
	for q: Dictionary in loans.duplicate():
		_move_back(q)
	for q: Dictionary in echoes.duplicate():
		_repeat(q)
	if not pave.is_empty() and age >= float(pave.due):
		if not pave.has("closed"):
			_place_stone(pave.at)
			_seal_until = age + 0.37
			pave["closed"] = true
			cue("rock_knock", pave.at)
		elif age >= _seal_until:
			_sink_stone()
			pave.clear()
	if pave.is_empty() and trap.is_empty():
		_sink_stone()


func busy() -> bool:
	return super() or not loans.is_empty() or not echoes.is_empty() or not pave.is_empty()


func _clear_loans() -> void:
	for q: Dictionary in loans.duplicate():
		if _valid(q):
			_settle(q, q.b.global_transform.is_equal_approx(q.base) and not _occupants(q, Vector3.ZERO, false))
	loans.clear()


func retire() -> void:
	_clear_loans()
	_sink_stone()
	echoes.clear()
	pave.clear()
	held = -1.0
	coat = 0.0
	for p: SolidPieces.Piece in thrown:
		if p.in_flight():
			p.state = SolidPieces.GONE
	super()


func _exit_tree() -> void:
	if is_instance_valid(court) and not court.is_queued_for_deletion() and is_inside_tree():
		_clear_loans()
	super()


func paint(out: Array) -> void:
	var quiet := is_instance_valid(court.hud) and bool(court.hud.reduce_motion)
	Gilt.paint(self, out, quiet)


func glows() -> Array:
	if not loans.is_empty():
		return [{"at": loans[0].at, "c": Gilt.GOLD, "e": 1.42, "r": 2.45}]
	return super()
