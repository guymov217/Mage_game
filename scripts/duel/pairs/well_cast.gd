extends "res://scripts/duel/pairs/gravity_cast.gd"
## One owner per loose piece. Sweep every move, restore the native
## collision and ammo entry on counter, expiry, blockage or retirement.
const Cargo := preload("res://scripts/duel/pairs/hour_cargo.gd")
var pulls := {}
var collected := {}


func _inside(f: Fighter, q: Dictionary) -> bool:
	if not eligible(f, q.single) or not mobile(f) or f.in_air():
		return false
	var chest := f.torso.global_position
	return absf(chest.y - q.at.y) < 2.12 and flat_gap(f, q.at) < float(q.radius) and sees(q.at + UP * 0.57, chest)


func _draw_in(q: Dictionary, f: Fighter) -> void:
	var id := f.get_instance_id()
	if used.has(id) or not _inside(f, q):
		return
	var span := float(cfg.swirl_s if wet else cfg.draw_s)
	span = control(f, minf(float(q.end) - age, span))
	if span <= 0.0:
		return
	pulls[id] = {"f":f, "well":q, "start":age, "until":age + span, "span":span, "turned":false}
	note("caught", f)


func _let_go(id: int) -> void:
	if pulls.has(id):
		pulls.erase(id)
		note("free", id)


func after(dt: float) -> void:
	for id: int in pulls.keys():
		var s: Dictionary = pulls[id]
		if age >= float(s.until) or not is_instance_valid(s.f) or not _inside(s.f, s.well) or not guide(s, dt):
			_let_go(id)


func guide(_s: Dictionary, _dt: float) -> bool:
	return false


func _collect(q: Dictionary) -> void:
	var cap := mini(int(cfg.pile_n), Tuning.i("duel.loose_pieces_cap"))
	if collected.size() >= cap:
		return
	var a: Vector3 = q.at + UP * 0.28
	for obj: Node in get_tree().get_nodes_in_group(&"ammo"):
		if collected.size() >= cap:
			break
		if collected.has(obj.get_instance_id()) or not Cargo.available(self, obj):
			continue
		var p := obj as Breakable.Piece
		var off := p.global_position - a
		if off.slide(UP).length() > float(q.radius) or absf(off.y) > 1.04 or not Cargo.clear(self, a, p.global_position, p):
			continue
		var shape: CollisionShape3D
		for child: Node in p.get_children():
			if child is CollisionShape3D and not child.disabled:
				shape = child
				break
		if shape == null or shape.shape == null:
			continue
		var ext := AABB()
		if shape.shape is BoxShape3D:
			var size: Vector3 = (shape.shape as BoxShape3D).size
			ext = AABB(-size * 0.5, size)
		elif shape.shape is ConvexPolygonShape3D:
			var points := (shape.shape as ConvexPolygonShape3D).points
			if points.is_empty():
				continue
			ext = AABB(points[0], Vector3.ZERO)
			for point: Vector3 in points:
				ext = ext.expand(point)
		else:
			continue
		if ext.size.length() > 1.48 or ext.size.y < 0.024:
			continue
		var item := Cargo.adopt(self, p)
		if item.is_empty():
			continue
		item["shape"] = shape
		var box := shape.global_transform * ext
		item["rank"] = q.stock.size()
		item["offset"] = p.global_position.y - box.position.y
		item["park"] = p.global_position
		q.stock.append(item)
		collected[p.get_instance_id()] = true
		note("gathered", p)


func _free_spot(item: Dictionary, at: Vector3) -> bool:
	var shape: CollisionShape3D = item.shape
	if not is_instance_valid(shape) or shape.shape == null:
		return false
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape.shape
	query.collision_mask = MASK | VoxelPart.LAYER_BODY | VoxelPart.LAYER_CORPSE
	var move := shape.global_transform
	move.origin += at - (item.where as Vector3)
	query.transform = move
	return get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


func _drop(q: Dictionary, item: Dictionary, landed_: bool) -> void:
	q.stock.erase(item)
	if not Cargo.live(self, item):
		return
	var b: Breakable.Piece = item.body
	if not _free_spot(item, item.where):
		landed_ = false
		if _free_spot(item, item.park):
			Cargo.move(self, item, item.park)
		else:
			for i in 12:
				var a: Vector3 = item.where + UP * 0.13 * (i + 1)
				if _free_spot(item, a) and Cargo.move(self, item, a):
					break
	Cargo.drop(self, item, Vector3.ZERO)
	b.angular_velocity = Vector3.ZERO
	if landed_:
		b.sleeping = true
		note("stacked", b)
	else:
		note("freed", b)


func _heap(q: Dictionary, dt: float, read: bool) -> void:
	if read:
		_collect(q)
	for item: Dictionary in q.stock.duplicate():
		if not Cargo.live(self, item):
			q.stock.erase(item)
			continue
		if age - float(item.born) < 0.082 * int(item.rank):
			continue
		var p: Vector3 = item.where
		var radial := (p - (q.at as Vector3)).slide(UP)
		var distance := radial.length()
		var step_m := (2.43 if wet else float(cfg.rock_mps)) * dt
		var next := radial.limit_length(maxf(0.0, distance - step_m))
		if wet:
			next = next.rotated(UP, dt * 3.65)
		var at: Vector3 = q.at + next
		var top := ground(at + UP * 1.29, 1.76)
		if not top.is_finite() or absf(top.y - q.at.y) > 1.24:
			_drop(q, item, false)
			continue
		var goal := top.y + float(item.offset) + 0.024
		at.y = move_toward(p.y, goal, dt * 4.75)
		if not _free_spot(item, at) and goal > p.y + 0.02:
			at = p + UP * minf(goal - p.y, dt * 4.75)
		if not _free_spot(item, at) or not Cargo.move(self, item, at):
			_drop(q, item, false)
			continue
		item.park = at
		if distance < 0.078 and absf(at.y - goal) < 0.06:
			_drop(q, item, true)


func refresh(q: Dictionary, dt: float, read: bool) -> void:
	if read:
		for f: Fighter in others():
			_draw_in(q, f)
	_heap(q, dt, read)


func closed(q: Dictionary) -> void:
	for id: int in pulls.keys():
		if is_same(pulls[id].well, q):
			_let_go(id)
	for item: Dictionary in q.stock.duplicate():
		_drop(q, item, false)


func felt(school: String, at: Vector3, r: float, _energy: float, _from: Vector3) -> void:
	if retired or school != "levitation":
		return
	for f: Fighter in others():
		if eligible(f) and brushes(f, at, r) != null:
			used[f.get_instance_id()] = true
			_let_go(f.get_instance_id())
	if not wet:
		for q: Dictionary in fields.duplicate():
			if near_flat(at, q.at, float(q.radius)) and sees(at + UP * 0.04, q.at + UP * 0.5):
				finish(q)
				note("unstacked", q.at)


func _deflect(at: Vector3, r: float) -> void:
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and not p.has_meta(&"well_turned") and p.pos.distance_to(at) <= r + p.radius and sees(at, p.pos):
			p.set_meta(&"well_turned", true)
			p.vel = p.vel.rotated(UP, 0.96 if (p.pos - at).dot(flat_aim().cross(UP)) >= 0.0 else -0.96)
			p.basis = SolidPieces.basis_fwd(p.vel)
			note("deflected", p.pos)


func landed(f: Fighter, p: VoxelPart, _frozen: bool) -> void:
	if wet:
		if is_instance_valid(Matter.current):
			Matter.current.wet_part(p, 0.94)
		ClothLayer.soak(f, p, p.global_position, 0.69)
