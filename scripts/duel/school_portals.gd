extends Node3D
## Scoped to one round: the School Lab's, or a friends' room's (friends_magic.gd: a pair for each caster). The existing solid sweep asks all
## permeable planes for their first crossing *before* resolving the nearest
## obstacle. Nothing is spawned on transfer, including a replacement spell.
const Ice := preload("res://scripts/ordan/maps/lake_ice.gd")
const Art := preload("res://scripts/duel/school_portal_art.gd")
const WORLD := VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE
const SOLID := WORLD | VoxelPart.LAYER_BODY | VoxelPart.LAYER_WEAPON | VoxelPart.LAYER_CORPSE
const WIDTH := 1.06  # half clear width
const HEIGHT := 2.72
const PAIR_S := 9.0
const FIRST_S := 12.0
const SHORTCUT_S := 4.5
const WINDUP_S := 0.53
const REENTRY_S := 1.42
const GAP_MIN := 2.85
const GAP_MAX := 14.0
const LIMP_M := 0.7   # how far before and behind his middle a thrown man asks for room

signal turned(p: SolidPieces.Piece, end: Vector3)
signal crossed(slot: int, pair: int, from: Vector3, to: Vector3)

var gates: Array[Dictionary] = []
var passed := 0
var denied := 0
var owner_slot := 0
var home: Node               # friends_magic.gd, or null in the lab
var _lab
var _ice: Ice
var _duel: DuelMatch
var _solid: SolidPieces
var _until := 0.0
var _automatic := -1.0
var _positions := {}
var _ready_after := {}
var _tone_at := -1.0
var _destination := Vector3.ZERO
var _box := BoxShape3D.new()
var _query := PhysicsShapeQueryParameters3D.new()


func _ready() -> void:
	_lab = get_parent()
	_duel = _lab.duel
	_solid = _duel.court.solid
	_ice = _duel.court.get_node_or_null("LakeIce") as Ice
	if _ice:
		_ice.changed.connect(_ice_changed)
	_query.shape = _box
	_query.collision_mask = SOLID
	set_physics_process(false)


func _exit_tree() -> void:
	if is_instance_valid(_solid):
		_solid.blade_walls.erase(self)


func _live() -> bool:
	if home != null:
		return is_instance_valid(home) and is_instance_valid(_solid) and home.playing()
	return is_instance_valid(_duel) and is_instance_valid(_duel.court) and is_instance_valid(_solid) \
			and _duel.opts.get("school_lab", false) and not _duel.networked and _lab._active()


func _clear() -> void:
	if is_instance_valid(_solid):
		_solid.blade_walls.erase(self)
	for gate in gates:
		if is_instance_valid(gate.art):
			gate.art.queue_free()
	gates.clear()
	if home == null:
		_positions.clear()
	_automatic = -1.0
	_tone_at = -1.0
	set_physics_process(false)


# A thawed centre or jamb leaves no stable threshold. Remove both
# gates before the next crossing, even when the shot itself melted it.
func _ice_changed(cell: Vector2i, frozen: bool) -> void:
	if frozen:
		return
	for gate in gates:
		var side := Vector3.UP.cross(gate.n) * WIDTH
		for pos: Vector3 in [gate.at, gate.at - side, gate.at + side]:
			if _ice.cell_at(pos) == cell:
				_clear()
				return


func _floor(point: Vector3) -> Vector3:
	if _ice and not _ice.frozen(_ice.cell_at(point)):
		return Vector3.INF
	var ward := _duel.court.ward
	if ward != null and (point.x < ward.x0 + 0.12 or point.x > ward.x1 - 0.12 \
			or point.z < ward.z0 + 0.12 or point.z > ward.z1 - 0.12):
		return Vector3.INF
	var q := PhysicsRayQueryParameters3D.create(point + Vector3.UP * 0.36, point - Vector3.UP * 0.56, WORLD)
	q.hit_from_inside = true
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty() or hit.normal.y < 0.76:
		return Vector3.INF
	var body: Object = hit.collider
	if _ice:
		if body is StaticBody3D and body.has_meta("lake_ice_cell") and _ice.frozen(body.get_meta("lake_ice_cell")):
			return hit.position
		return Vector3.INF
	if body is FloorLayer or (body is Breakable and (body.family == "tile" or body.get_meta("tag", "") == "floor")):
		return hit.position
	return Vector3.INF


func _free(at: Vector3, half: Vector3, basis: Basis, skip: Array[RID]) -> bool:
	_box.size = half.max(Vector3.ONE * 0.016) * 2.0
	_query.transform = Transform3D(basis, at)
	_query.exclude = skip
	return get_world_3d().direct_space_state.intersect_shape(_query, 1).is_empty()


func _stand(at: Vector3, n: Vector3) -> bool:
	if not at.is_finite() or absf(at.y) > 0.46:
		return false
	var side := Vector3.UP.cross(n)
	for s: float in [-1.0, 1.0]:
		if not _floor(at + side * WIDTH * s).is_finite():
			return false
	# A stance can straddle a portal. Exclude the two living bodies only
	# during placement; at traversal time the entire exit must be empty.
	var skip: Array[RID] = []
	for wizard: Wizard in _duel.court.wizards:
		for body in _members(wizard.f):
			skip.append(body.get_rid())
	return _free(at + Vector3.UP * (HEIGHT * 0.5 + 0.07), Vector3(WIDTH, HEIGHT * 0.5, 0.09), Basis.looking_at(n), skip)


## One glyph marks a door. A second marks its mate, aimed in the new
## direction. Two glyphs in one cast use the caster's feet for the entrance.
func mark(at: Vector3, horizontal: Vector3, shortcut: bool, caster: Fighter) -> bool:
	if not _live() or not _lab._live(caster) or caster.slot != owner_slot:
		return false
	var n := Vector3(horizontal.x, 0.0, horizontal.z).normalized()
	if n.is_zero_approx():
		return false
	var point := _floor(at)
	if not _stand(point, n):
		_reject()
		return false
	var now := _duel.clock
	if shortcut:
		var pos := caster.torso.global_position
		var start := _floor(Vector3(pos.x, 0.0, pos.z))
		if not _stand(start, n) or not _range(start, point):
			_reject()
			return false
		_clear()
		_add(start, -n)
		_add(point, n)
		_automatic = now + WINDUP_S
		_until = now + SHORTCUT_S
	elif gates.size() == 1 and now < _until:
		if not _range(gates[0].at, point):
			_reject()
			return false
		_add(point, n)
		_until = now + PAIR_S
	else:
		_clear()
		_add(point, -n)
		_until = now + FIRST_S
	if self not in _solid.blade_walls:
		_solid.blade_walls.append(self)
	set_physics_process(true)
	return true


func _range(a: Vector3, b: Vector3) -> bool:
	var gap := a.distance_to(b)
	return gap >= GAP_MIN and gap <= GAP_MAX


func _add(at: Vector3, n: Vector3) -> void:
	var art: Art
	if not _duel.headless():
		art = Art.new()
		add_child(art)
		art.build(at, n, WIDTH, HEIGHT, gates.size())
	gates.append({"at": at, "n": n, "art": art})
	_pulse(false)


func _pulse(blocked: bool) -> void:
	for gate in gates:
		if is_instance_valid(gate.art):
			gate.art.pulse(blocked)


func _reject() -> void:
	denied += 1
	_pulse(true)


func dispel(at: Vector3) -> bool:
	if not _live():
		return false
	for gate in gates:
		if at.distance_to(gate.at) <= WIDTH:
			_clear()
			return true
	return false


## Oriented-plane crossing from either side. Keep lateral offset,
## clearance above the floor and the original speed; rotate in yaw only.
static func trace(doors: Array, start: Vector3, motion: Vector3, span: Vector2) -> Dictionary:
	var result := {}
	for i in doors.size():
		var n: Vector3 = doors[i].n
		var d := (start - Vector3(doors[i].at)).dot(n)
		var step := motion.dot(n)
		if d * step >= 0.0 or absf(d) > absf(step) + 0.00001 or absf(step) < 0.00001:
			continue
		var t := clampf(-d / step, 0.0, 1.0)
		if not result.is_empty() and t >= float(result.fraction):
			continue
		var intercept_at := start + motion * t
		var offset: Vector3 = intercept_at - doors[i].at
		if absf(offset.dot(Vector3.UP.cross(n))) + span.x > WIDTH or offset.y - span.y < -0.045 or offset.y + span.y > HEIGHT:
			continue
		result = {"fraction": t, "slot": i, "at": intercept_at, "offset": offset}
		if doors.size() < 2:
			continue
		var out: Vector3 = doors[1-i].n
		var spin := Basis(Vector3.UP, (-n).signed_angle_to(out, Vector3.UP))
		result.rotation = spin
		result.exit = doors[1-i].at + spin * offset
		result.normal = out * signf(d)
	return result


## MixObjects also asks every plane about special conjured cutting
## materials. Those have their own lifetime and do not turn into blades.
func crossing(_start: Vector3, _motion: Vector3, _kind: String, _reach := 0.0) -> Dictionary:
	return {}


func cross_piece(p: SolidPieces.Piece, motion: Vector3, loose := false) -> Dictionary:
	if gates.is_empty() or _duel.clock >= _until or p.school == "space" or p.ward_hit or p.has_meta(&"space_crossed"):
		return {}
	if gates.size() == 1 and p.school != "arcane":
		return {}
	var radius := p.half.length() if p.half != Vector3.ZERO else p.radius
	var cut := trace(gates, p.prev if loose else p.pos, motion, Vector2.ONE * radius)
	if not cut.is_empty():
		cut.curtain = self
		cut.radius = radius
	return cut


func intercept(p: SolidPieces.Piece, cut: Dictionary) -> bool:
	if not _live() or gates.is_empty() or p.has_meta(&"space_crossed"):
		return false
	if p.school == "arcane":
		_clear()
		return false
	if gates.size() != 2 or not cut.has("exit"):
		return false
	var radius := maxf(0.02, cut.radius)
	var end: Vector3 = cut.exit + cut.normal * (radius + 0.046)
	# A wall placed after linking either mouth wins. Let the unmodified
	# sweep finish on the near side when there is no safe destination.
	if not _mouth_clear(cut, radius) or not _free(end, Vector3.ONE * radius, Basis.IDENTITY, []):
		_reject()
		return false
	var spin: Basis = cut.rotation
	p.set_meta(&"space_crossed", true)
	p.pos = end
	p.prev = end
	p.basis = spin * p.basis
	p.prev_basis = p.basis
	p.vel = spin * p.vel
	p.spin_axis = spin * p.spin_axis
	turned.emit(p, end)
	_pass(cut.at, end)
	return true


func _mouth_clear(cut: Dictionary, radius: float) -> bool:
	var floor_at: Vector3 = gates[1 - int(cut.slot)].at
	if not _floor(floor_at).is_finite():
		return false
	return _free(cut.exit + cut.normal * (0.5 * radius), Vector3(radius, radius, radius * 0.60), Basis.looking_at(cut.normal), [])


func _members(f: Fighter) -> Array:
	var bodies := []
	for limb: VoxelPart in f.parts:
		if is_instance_valid(limb) and not limb.severed and not limb.missing:
			bodies.append(limb)
	for hand in f.weapons:
		var wand = f.weapons[hand]
		if is_instance_valid(wand) and wand.holder == f and not bodies.has(wand):
			bodies.append(wand)
	return bodies


func _wizard(w: Wizard, cut: Dictionary) -> bool:
	var f := w.f
	var key := f.get_instance_id()
	var pane := DuelWard.of(w)
	if home != null:
		if not _may_pass(w, f, pane):
			return false
	elif f.has_meta(&"ord_gravepost") or not _lab._live(f) or f.state != "stand" or f.holding != null or not w.dash_v.is_zero_approx() \
			or Knockback.guarded(f) or Knockback.rune_ward_k(f) < 1.0 or (is_instance_valid(pane) and pane.up) \
			or _duel.court.knock.gripped(f) or RuneTrap.takes(f).has("step") \
			or _duel.clock < float(_ready_after.get(key, -1.0)) or _duel.clock < float(_lab.ready_at.get(f.slot, -1.0)):
		return false
	var thrown := home != null and f.state == "down"
	var bodies := _members(f)
	var skip: Array[RID] = []
	var center := f.torso.global_position
	var offset: Vector3 = cut.exit - gates[1-int(cut.slot)].at
	# Include boots and wand in the opening and landing checks. The
	# player's reticle and body facing stay fixed, even at a right angle.
	var side := Vector3.UP.cross(Vector3(cut.normal))
	var along := 0.36
	var width := 0.34
	var height := 1.94
	var entry_side := Vector3.UP.cross(gates[cut.slot].n)
	for limb in bodies:
		skip.append(limb.get_rid())
		var rel: Vector3 = limb.global_position - center
		var extent: Vector3 = limb.half_ext if limb is VoxelPart else Vector3.ONE * 0.10
		var span: Vector3 = limb.global_basis.x.abs() * extent.x + limb.global_basis.y.abs() * extent.y + limb.global_basis.z.abs() * extent.z
		if not thrown and absf(entry_side.dot(rel + Vector3(cut.offset))) + entry_side.abs().dot(span) > WIDTH:
			_reject()
			return false
		width = maxf(width, absf(side.dot(rel)) + side.abs().dot(span))
		along = maxf(along, absf(cut.normal.dot(rel)) + cut.normal.abs().dot(span))
		height = maxf(height, offset.y + rel.y + span.y)
	if thrown:
		# Arms and legs trail behind a man in the air. The frame is no wall: only what stands beyond it can stop him.
		width = minf(width, WIDTH - absf(offset.dot(side)))
		height = minf(height, HEIGHT)
		along = minf(along, LIMP_M)
	elif absf(offset.dot(side)) + width > WIDTH or height > HEIGHT or along > 1.3:
		_reject()
		return false
	var landing: Vector3 = cut.exit + cut.normal * (along + 0.09)
	var foot := landing - Vector3.UP * offset.y
	var ground := _floor(foot)
	var ceiling := Vector3.UP * (height + 0.075) * 0.5
	# Probe from the far doorway to the front of his stance. What stands behind that door (a court lantern) is not in his way.
	if not ground.is_finite() or absf(ground.y - foot.y) > 0.09 or not _free(foot + ceiling - cut.normal * 0.05, \
			Vector3(width + 0.04, (height - 0.075) * 0.5, along + 0.13), Basis.looking_at(cut.normal), skip):
		_reject()
		return false
	var shift := landing - center
	shift.y += ground.y - foot.y
	var velocity := Knockback.com_velocity(f)
	var change: Vector3 = cut.rotation * velocity - velocity
	for limb in bodies:
		var v: Vector3 = limb.linear_velocity
		var omega: Vector3 = limb.angular_velocity
		limb.global_position += shift
		limb.linear_velocity = v + change
		limb.angular_velocity = omega
		limb.snap_drawing()
	for footstep in f.feet.values():
		if footstep != null:
			for k in ["from", "anchor", "land"]:
				footstep[k] += shift
	_positions[key] = center + shift
	_ready_after[key] = _duel.clock + REENTRY_S
	if home == null:
		_lab.ready_at[f.slot] = _duel.clock + float(_lab.cfg.cooldown_s)
	else:
		_turn_flight(key, cut.rotation)
		crossed.emit(w.slot, owner_slot, center, landing)
	_pass(center, landing)
	return true


func _track_wizards() -> void:
	for w: Wizard in _duel.court.wizards:
		var f := w.f
		if not is_instance_valid(f) or not is_instance_valid(f.torso):
			continue
		var key := f.get_instance_id()
		var at := f.torso.global_position
		var from: Vector3 = _positions.get(key, at)
		_positions[key] = at
		var cut := _cut_of(f, from, at)
		if not cut.is_empty():
			_wizard(w, cut)


func _cut_of(f: Fighter, from: Vector3, at: Vector3) -> Dictionary:
	if _automatic >= 0.0 and f.slot == owner_slot:
		if _duel.clock < _automatic:
			return {}
		_automatic = -1.0
		var delta: Vector3 = at - gates[0].at
		if Vector2(delta.x,delta.z).length() > 0.82:
			return {}
		# The double glyph opens around him. Walking clear or raising
		# a Ward during the short warning cancels the automatic step.
		from = gates[0].at + Vector3.UP * delta.y + gates[0].n * 0.24
		at = from - gates[0].n * 0.48
	if from.distance_squared_to(at) > 1.0:
		return {}
	return trace(gates, from, at - from, Vector2(0.34, 0.54))


## A friends' room: whoever walks, reels or flies through a door comes out of the other one. Not in a grip, a snare or a
## dash, not behind his Ward, and not again at once. His fall and his getting up go on by their own clocks.
func _may_pass(w: Wizard, f: Fighter, pane: DuelWard) -> bool:
	return _lab._live(f) and not f.has_meta(&"ord_gravepost") and f.state in ["stand", "down"] and f.holding == null \
		and w.dash_v.is_zero_approx() and not (is_instance_valid(pane) and pane.up) and not _duel.court.knock.gripped(f) \
		and not RuneTrap.takes(f).has("step") and _duel.clock >= float(_ready_after.get(f.get_instance_id(), -1.0))


## The flight he is in (Knockback) turns with him: a door is not a wall he was stopped by.
func _turn_flight(key: int, spin: Basis) -> void:
	var fl: Variant = _duel.court.knock.flights.get(key)
	if fl is Dictionary:
		for k in ["v", "launch"]:
			if fl.get(k) is Vector3:
				fl[k] = spin * (fl[k] as Vector3)


## Every pair of doors in a friends' room at once, each body asked once: the earliest crossing takes it, then the lower
## seat (`pairs` comes in the order of the seats).
static func sweep(pairs: Array) -> void:
	var one: Node = pairs[0]
	for w: Wizard in one._duel.court.wizards:
		var f := w.f
		if not is_instance_valid(f) or not is_instance_valid(f.torso):
			continue
		var key := f.get_instance_id()
		var at := f.torso.global_position
		var from: Vector3 = one._positions.get(key, at)
		one._positions[key] = at
		var best := {}
		var via: Node = null
		for d: Node in pairs:
			var cut: Dictionary = d._cut_of(f, from, at)
			if not cut.is_empty() and (best.is_empty() or float(cut.fraction) < float(best.fraction)):
				best = cut
				via = d
		if via != null:
			via._wizard(w, best)
	for p: SolidPieces.Piece in one._solid.pieces:
		if p.state != SolidPieces.LOOSE or p.energy or p.has_meta(&"space_crossed"):
			continue
		var best := {}
		var via: Node = null
		for d: Node in pairs:
			var cut: Dictionary = d.cross_piece(p, p.pos - p.prev, true)
			if not cut.is_empty() and (best.is_empty() or float(cut.fraction) < float(best.fraction)):
				best = cut
				via = d
		if via != null:
			via.intercept(p, best)
	for piece in Breakable.pieces:
		if not is_instance_valid(piece) or piece.freeze or piece.sleeping or not one._duel.court.is_ancestor_of(piece):
			continue
		var at: Vector3 = piece.global_position
		var key: int = piece.get_instance_id()
		var from: Vector3 = one._positions.get(key, at)
		one._positions[key] = at
		if from == at or one._duel.clock < float(one._ready_after.get(key, -1.0)) or from.distance_squared_to(at) > 2.25:
			continue
		var best := {}
		var via: Node = null
		for d: Node in pairs:
			var cut: Dictionary = trace(d.gates, from, at - from, Vector2.ZERO)
			if not cut.is_empty() and (best.is_empty() or float(cut.fraction) < float(best.fraction)):
				best = cut
				via = d
		if via != null:
			via._chunk(piece, best)


func _track_chunks() -> void:
	for p: SolidPieces.Piece in _solid.pieces:
		if p.state == SolidPieces.LOOSE and not p.energy and not p.has_meta(&"space_crossed"):
			var cut := cross_piece(p, p.pos - p.prev, true)
			if not cut.is_empty():
				intercept(p, cut)
	# A single loose body may be sent back deliberately. It must first
	# leave the doorway and remain out of transit for the cooldown.
	for piece in Breakable.pieces:
		if not is_instance_valid(piece) or piece.freeze or piece.sleeping or not _duel.court.is_ancestor_of(piece):
			continue
		var at: Vector3 = piece.global_position
		var key: int = piece.get_instance_id()
		var from: Vector3 = _positions.get(key, at)
		_positions[key] = at
		if _duel.clock < float(_ready_after.get(key, -1.0)) or from.distance_squared_to(at) > 2.25:
			continue
		var cut := trace(gates, from, at - from, Vector2.ZERO)
		if not cut.is_empty():
			_chunk(piece, cut)


func _chunk(piece: RigidBody3D, cut: Dictionary) -> bool:
	# Real convex fragments are not necessarily centred at the body's
	# origin. Bound every corner of their collision volume in door space.
	var reach := 0.0
	var vertical := 0.0
	for node in piece.get_children():
		if node is CollisionShape3D and node.shape is ConvexPolygonShape3D:
			for point in node.shape.points:
				var v: Vector3 = piece.global_basis * (node.transform * point)
				reach = maxf(reach, Vector2(v.x, v.z).length())
				vertical = maxf(vertical, absf(v.y))
		elif node is CollisionShape3D:
			var size: Vector3
			if node.shape is BoxShape3D:
				size = node.shape.size * 0.5
			elif node.shape is CylinderShape3D:
				size = Vector3(node.shape.radius, node.shape.height * 0.5, node.shape.radius)
			elif node.shape is SphereShape3D:
				size = Vector3.ONE * node.shape.radius
			else:
				return false
			var b: Basis = node.global_basis
			var h := b.x.abs() * size.x + b.y.abs() * size.y + b.z.abs() * size.z
			h += (piece.global_basis * node.position).abs()
			reach = maxf(reach, Vector2(h.x, h.z).length())
			vertical = maxf(vertical, h.y)
	if reach <= 0 or reach > WIDTH:
		return false
	var local: Vector3 = cut.offset
	var n: Vector3 = gates[cut.slot].n
	if local.y + vertical > HEIGHT or absf(local.dot(Vector3.UP.cross(n))) + reach > WIDTH:
		return false
	var end: Vector3 = cut.exit + cut.normal * (reach + 0.06)
	var skip: Array[RID] = [piece.get_rid()]
	var bottom: float = gates[1 - int(cut.slot)].at.y
	if not _floor(gates[1 - int(cut.slot)].at).is_finite() or end.y < bottom - 0.01:
		return false
	# Ignore the supporting floor below the body's lowest corner, but test
	# all the air between the exit plane and the farthest point of the prop.
	var low := maxf(bottom + 0.018, end.y - vertical)
	var high := end.y + vertical
	var check_at: Vector3 = end - cut.normal * 0.05
	check_at.y = (low + high) * 0.5
	if not _free(check_at, Vector3(reach, (high-low)*0.5, reach + 0.055), Basis.looking_at(cut.normal), skip):
		_reject()
		return false
	var spin: Basis = cut.rotation
	var v := piece.linear_velocity
	var omega := piece.angular_velocity
	piece.global_transform = Transform3D(spin * piece.global_basis, end)
	piece.linear_velocity = spin * v
	piece.angular_velocity = spin * omega
	piece.reset_physics_interpolation()
	_positions[piece.get_instance_id()] = end
	_ready_after[piece.get_instance_id()] = _duel.clock + REENTRY_S
	_pass(cut.at, end)
	return true


func _pass(entry: Vector3, end: Vector3) -> void:
	passed += 1
	_pulse(false)
	var sound := _duel.court.sound
	if is_instance_valid(sound) and _tone_at < 0:
		sound.play("spell.air.cast", entry, "portal_in", -6.0)
		_tone_at = _duel.clock + 0.076
		_destination = end


func _physics_process(_dt: float) -> void:
	if not _live() or _duel.clock >= _until:
		_clear()
		return
	if _tone_at >= 0.0 and _duel.clock >= _tone_at:
		_tone_at = -1.0
		if is_instance_valid(_duel.court.sound):
			_duel.court.sound.play("spell.air.impact", _destination, "portal_out", -5.0)
	if gates.size() == 2 and home == null:
		_track_wizards()
		_track_chunks()
	for gate in gates:
		if is_instance_valid(gate.art):
			gate.art.pose(_duel.clock, gates.size() == 2, _until - _duel.clock)
