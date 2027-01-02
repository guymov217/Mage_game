extends RefCounted
## THE ROOM'S OWN FURNITURE, MOVED WHOLE. A Breakable is a standing solid: a push breaks it or does nothing. Here one that is
## light enough and holds nothing up is taken as it stands (its shape, its look, its candle, its number in the map), carried by
## a pair's force, and given back: set down on its feet where it stopped, or smashed on whatever it was thrown at. It is the
## same body the whole way, so spells, blades and men meet it as before, and it breaks at the true point of contact.
## The host's: moved a step at a time in the order of the map's own numbers, no chance in it.
const UP := Vector3.UP
const CLAIM := &"loose_load"
static var moving: Array = []     # every Load on its way now, whoever moves it
static var _boxes := {}      # model -> its solids' box in its own frame


## Its solids' box, in its own frame.
static func box_of(b: Breakable) -> AABB:
	var key := b.model if b.model != "" and b.has_chunk_model and not b._assembled else ""
	if _boxes.has(key):
		return _boxes[key]
	var box := AABB()
	var first := true
	for cs: Node in b.find_children("*", "CollisionShape3D", true, false):
		var s := cs as CollisionShape3D
		if s.shape == null or s.disabled or s.is_queued_for_deletion():
			continue
		var local := b.global_transform.affine_inverse() * s.global_transform
		var part := AABB((s.shape as BoxShape3D).size * -0.5, (s.shape as BoxShape3D).size) if s.shape is BoxShape3D else s.shape.get_debug_mesh().get_aabb()
		box = local * part if first else box.merge(local * part)
		first = false
	if key != "" and not first:
		_boxes[key] = box
	return box


## What it weighs: its pieces by their litres, or a part of its box when it has none.
static func kg_of(b: Breakable) -> float:
	var density := float((Breakable.KINDS.get(b.kind, Breakable.KINDS.stone) as Dictionary).density)
	var litres: Array = Breakable.template(b.model).get("litres", []) if b.model != "" and b.has_chunk_model else []
	if not litres.is_empty():
		return maxf(0.5, float(litres.reduce(func(a, x): return a + x, 0.0)) * density)
	var size := box_of(b).size
	return maxf(0.5, size.x * size.y * size.z * 1000.0 * density * Tuning.f("combo.loose_room.fill"))


## Whether a pair may take it: a thing of its own, whole, light enough, that carries nothing and that nobody else holds.
static func loose(c: Node, b: Variant, max_kg: float) -> bool:
	if not is_instance_valid(b) or not b is Breakable:
		return false
	var it := b as Breakable
	if it.broken or it.masonry or it.topples or it.node >= 0 or it.collision_layer == 0 or not it.is_inside_tree() or not c.court.is_ancestor_of(it):
		return false
	if it.has_meta(CLAIM) or it.has_meta(&"whole_hold") or it.has_meta(&"marching") or it.has_meta(&"map_thing") or it.has_meta(&"transmute_locked") or it.has_meta(&"cover") or it.get_groups().any(func(g): return g in [&"spell_wall", &"summon"]):
		return false
	return box_of(it).size.length() > 0.12 and kg_of(it) <= max_kg


## A heavy thing in full flight does not stop at him: he goes over with it, by its weight against his. One control, like any
## other; a Ward, a guard and the two seconds after a control keep him standing. For the pairs whose things are thrown.
static func bowl(c: Node, l: RefCounted, f: Fighter, v: float) -> bool:
	if f is Creature or f.state != "stand" or Knockback.guarded(f) or RuneTrap.has_status(f, "rooted"):
		return false
	var dv := v * float(l.kg) / (float(l.kg) + Knockback.body_mass(f)) * Tuning.f("combo.loose_room.bowl_k")
	if dv < Tuning.f("combo.loose_room.bowl_mps") or not RuneTrap.claim_control(f, 1.0):
		return false
	return preload("res://scripts/duel/pairs/true_push.gd").launch(c, f, (l.vel as Vector3).slide(UP).normalized() * dv + UP * 1.2)


## What stands on it does not stop with it: up to `n` of its small things (the cups and the pot, the books) go on at `v`.
static func spill(b: Breakable, v: Vector3, n: int) -> int:
	if not is_instance_valid(b) or b.broken or not b.is_in_group(&"party_furniture"):
		return 0
	var out := 0
	for i in n:
		var had := Breakable.pieces.size()
		b._chip(middle(b), v.normalized(), Breakable.J_MIN, 1)
		if b.broken or Breakable.pieces.size() <= had:
			break
		for p: Variant in Breakable.pieces.slice(had):
			if is_instance_valid(p) and p is RigidBody3D:
				p.linear_velocity = v * (0.8 + 0.09 * (out % 4)) + UP * (1.3 + 0.35 * (out % 3))
				out += 1
	return out


static func middle(b: Breakable) -> Vector3:
	return b.global_transform * box_of(b).get_center()


## Everything `free` whose middle (or nearest side) lies within `r` over the floor of `at`, nearest first.
static func near(c: Node, at: Vector3, r: float, max_kg: float) -> Array:
	var out := []
	for b: Variant in Breakable.all:
		if not loose(c, b, max_kg):
			continue
		var gap := ((middle(b) - at) as Vector3).slide(UP).length()
		if gap <= r and absf(middle(b).y - at.y) < 2.2:
			out.append([b, gap])
	out.sort_custom(func(a, b): return a[1] < b[1] if not is_equal_approx(a[1], b[1]) else a[0].pid < b[0].pid)
	return out.map(func(e): return e[0])


static func take(c: Node, b: Breakable) -> Load:
	var l := Load.new()
	l.c = c
	l.b = b
	l.kg = kg_of(b)
	l.box = box_of(b)
	l.home = b.global_transform
	b.set_meta(CLAIM, c.get_instance_id())
	PhysicsServer3D.body_set_mode(b.get_rid(), PhysicsServer3D.BODY_MODE_KINEMATIC)
	moving = moving.filter(func(x): return not x.done and x.alive())
	moving.append(l)
	return l


## The loose lumps of what is already broken (rubble of the room, and spell matter that lies about) within `r` over the floor of
## `at`, at most `most`, nearest first: Breakable pieces and SolidPieces. Move them with `shove`.
static func lumps(c: Node, at: Vector3, r: float, most: int) -> Array:
	var out := []
	for p: Variant in Breakable.pieces:
		if not is_instance_valid(p) or not p is RigidBody3D or p.is_queued_for_deletion() or not c.court.is_ancestor_of(p) or p.collision_layer == 0 or p.has_meta(&"cover") or p.has_meta(CLAIM):
			continue
		var gap := (p.global_position - at as Vector3).slide(UP).length()
		if gap <= r and absf(p.global_position.y - at.y) < 2.2:
			out.append([p, gap, out.size()])
	for s: SolidPieces.Piece in c.court.solid.live():
		var gap := (s.pos - at).slide(UP).length()
		if s.state in [SolidPieces.LOOSE, SolidPieces.REST] and not s.energy and gap <= r and absf(s.pos.y - at.y) < 2.2:
			out.append([s, gap, out.size()])
	out.sort_custom(func(a, b): return a[1] < b[1] if not is_equal_approx(a[1], b[1]) else a[2] < b[2])
	return out.slice(0, most).map(func(e): return e[0])


## Where a lump is, or INF when it is gone.
static func lump_at(o: Variant) -> Vector3:
	if o is SolidPieces.Piece:
		return o.pos if o.state != SolidPieces.GONE else Vector3.INF
	return o.global_position if is_instance_valid(o) and not o.is_queued_for_deletion() else Vector3.INF


## A lump goes at `v` (it wakes if it lay still).
static func shove(o: Variant, v: Vector3) -> void:
	if o is SolidPieces.Piece:
		if o.state in [SolidPieces.LOOSE, SolidPieces.REST]:
			o.ground = false
			o.state = SolidPieces.LOOSE
			o.vel = v
	elif is_instance_valid(o) and not o.is_queued_for_deletion():
		if o.freeze:
			o.freeze = false
			o.set_physics_process(true)
			if "age" in o:
				o.age = 0.0
				o.still = 0.0
			o.angular_velocity = v.cross(UP) * -0.8
		o.sleeping = false
		o.linear_velocity = v


## A shot in flight changes hands: it goes on at `v`, as the caster's of `c`, with one blow left in it that `hit` settles.
static func turn(c: Node, p: SolidPieces.Piece, v: Vector3, hit: Callable) -> void:
	p.vel = v
	p.basis = SolidPieces.basis_fwd(v)
	p.prev_basis = p.basis
	p.hits = p.bounces + 1
	p.hit_age = -1.0
	p.age = 0.0
	p.cast = c.cast_id
	p.caster = c.source
	p.on_contact = hit
	p.p0 = p.mass_kg * v.length()
	c.thrown.append(p)


## One thing on its way.
class Load extends RefCounted:
	var c: Node
	var b: Breakable
	var kg := 1.0
	var box := AABB()
	var home := Transform3D()
	var vel := Vector3.ZERO
	var spin := Vector3.ZERO           # world, radians a second
	var flying := false                # it falls, and breaks where it lands
	var upright := true                # it is held level (it slides, or hangs)
	var men := {}                      # who it has struck, once each
	var skip: Array[RID] = []          # what goes along with it
	var met: Object = null             # what stopped it
	var met_at := Vector3.INF
	var done := false
	var tip := {}                      # it goes over its front edge: {way, axis, pivot, arm (weight against turning), w (radians a second), lean}

	func alive() -> bool:
		return is_instance_valid(b) and not b.broken and b.is_inside_tree() and not b.is_queued_for_deletion()

	func mid() -> Vector3:
		return b.global_transform * box.get_center()

	## A step at `vel`. "" while it goes on; "wall" (a thing stopped it), "landed", "broken", "gone".
	func step(dt: float) -> String:
		if done:
			return "gone"
		if not alive():
			done = true
			return "broken"
		if flying:
			vel += Vector3.DOWN * Tuning.f("combo.loose_room.g") * dt
		var move := vel * dt
		if spin.length() > 0.001:
			_turn(dt)
		if move.length() < 0.00001:
			return ""
		_men(move, dt)
		if not alive():
			done = true
			return "broken"
		var space := b.get_world_3d().direct_space_state
		var q := PhysicsShapeQueryParameters3D.new()
		var s := BoxShape3D.new()
		var pad := Tuning.f("combo.loose_room.pad_m")
		s.size = (box.size - Vector3.ONE * pad * 2.0).max(Vector3.ONE * 0.04)
		q.shape = s
		q.transform = Transform3D(b.global_basis.orthonormalized(), mid() + (Vector3.ZERO if flying else UP * pad))
		q.collision_mask = VoxelPart.LAYER_WORLD
		var off: Array[RID] = [b.get_rid()]
		off.append_array(skip)
		q.exclude = off
		q.motion = move
		var safe: PackedFloat32Array = space.cast_motion(q)
		if safe[0] >= 1.0:
			b.global_position += move
			_floor(dt)
			return ""
		b.global_position += move * maxf(0.0, safe[0] - 0.02)
		q.transform.origin += move * minf(1.0, safe[1] + 0.02)
		q.motion = Vector3.ZERO
		q.margin = 0.02
		var info := space.get_rest_info(q)
		if info.is_empty():
			vel *= 0.5
			return ""
		return _meet(info)

	func _turn(dt: float) -> void:
		var m := mid()
		var turn := Basis(spin.normalized(), spin.length() * dt)
		var t := b.global_transform
		b.global_transform = Transform3D(turn * t.basis, m + turn * (t.origin - m))

	## A sliding thing keeps to the floor, up and down small steps.
	func _floor(dt: float) -> void:
		if flying or not upright:
			return
		var foot: Vector3 = c.ground(b.global_position + UP * 0.12, 0.6)
		if foot.is_finite():
			b.global_position.y = move_toward(b.global_position.y, foot.y, 1.6 * dt)
		elif not b.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(mid(), mid() + Vector3.DOWN * (box.size.y + 0.6), VoxelPart.LAYER_WORLD, [b.get_rid()])):
			fly(vel, Vector3.ZERO)      # (over an edge)

	func fly(v: Vector3, w: Vector3) -> void:
		vel = v
		spin = w
		flying = true
		upright = false

	## Its feet stopped dead and the rest of it was going at `v` toward `way`: that turn about its front edge, by its own height
	## and depth. False when it is too broad and low to go over by it (it only rocks, and stays as it is).
	func tip_over(way: Vector3, v: float) -> bool:
		var half := box.size * 0.5
		var turned := b.global_basis.orthonormalized()
		var deep := absf(turned.x.dot(way)) * half.x + absf(turned.y.dot(way)) * half.y + absf(turned.z.dot(way)) * half.z
		var high := absf(turned.x.y) * half.x + absf(turned.y.y) * half.y + absf(turned.z.y) * half.z
		var arm := (deep * deep + high * high) * 4.0 / 3.0
		var w := v * high / arm
		if 0.5 * arm * w * w <= Tuning.f("combo.loose_room.g") * (sqrt(deep * deep + high * high) - high):
			return false
		tip = {"way": way, "axis": UP.cross(way).normalized(), "pivot": mid() + way * deep - UP * high, "arm": arm, "w": w, "lean": 0.0, "high": high}
		return true

	## A step of that fall. "" while it goes over; "broken" where its top struck the floor, a wall or a man; "stands" (it came back).
	func tipping(dt: float) -> String:
		if done:
			return "gone"
		if not alive():
			done = true
			return "broken"
		var r: Vector3 = mid() - (tip.pivot as Vector3)
		var over := r.dot(tip.way)
		tip.w = float(tip.w) + Tuning.f("combo.loose_room.g") * over / float(tip.arm) * dt
		if over < 0.0 and float(tip.w) < 0.05:
			settle()
			return "stands"
		vel = (tip.axis as Vector3).cross(r) * float(tip.w)
		_men(vel * dt, dt)
		if not alive():
			done = true
			return "broken"
		var was := b.global_transform
		var by := Basis(tip.axis, float(tip.w) * dt)
		b.global_transform = Transform3D(by * was.basis, (tip.pivot as Vector3) + by * (was.origin - (tip.pivot as Vector3)))
		tip.lean = float(tip.lean) + float(tip.w) * dt
		var q := PhysicsShapeQueryParameters3D.new()
		var s := BoxShape3D.new()
		s.size = (box.size - Vector3.ONE * Tuning.f("combo.loose_room.pad_m") * 2.0).max(Vector3.ONE * 0.04)
		q.shape = s
		q.transform = Transform3D(b.global_basis.orthonormalized(), mid())
		q.collision_mask = VoxelPart.LAYER_WORLD
		var off: Array[RID] = [b.get_rid()]
		off.append_array(skip)
		q.exclude = off
		var info := b.get_world_3d().direct_space_state.get_rest_info(q)
		if info.is_empty() and float(tip.lean) < PI * 0.5:
			return ""
		# It breaks where its top came down, as fast as its top was.
		var at: Vector3 = (tip.pivot as Vector3) + (tip.way as Vector3) * float(tip.high) * 2.0 if info.is_empty() else info.point
		return smash(at, (tip.way as Vector3), maxf(Tuning.f("combo.loose_room.break_mps"), float(tip.w) * float(tip.high) * 2.0))

	## A wall, a post, the floor, another thing of the room.
	func _meet(info: Dictionary) -> String:
		var n: Vector3 = info.normal
		var at: Vector3 = info.point
		var into := maxf(0.0, -vel.dot(n))
		met = instance_from_id(int(info.collider_id))
		met_at = at
		if n.y > 0.6 and into < Tuning.f("combo.loose_room.break_mps"):
			if flying and absf(b.global_basis.y.normalized().y) < 0.94:
				return smash(at, vel.normalized(), maxf(into, 2.0))   # (it came down on its side)
			if not flying:
				vel = vel.slide(n)
				b.global_position += n * 0.004
				return ""
			settle()
			return "landed"
		if into >= Tuning.f("combo.loose_room.break_mps"):
			var prop := SolidPieces.breakable_of(met) if met is Node else null
			var way := vel.normalized()
			if is_instance_valid(prop) and not prop.broken:
				prop.struck(at, kg * into * Tuning.f("combo.loose_room.blow_k"), way)
			return smash(at, way, into)
		vel = vel.slide(n) * 0.4
		if vel.length() < 0.4 or not flying:
			settle()
			return "wall"
		return ""

	func smash(at: Vector3, way: Vector3, into: float) -> String:
		done = true
		b.remove_meta(CLAIM)
		b.hp = 0.0
		b.collapse(at, way, clampf(kg * into * Tuning.f("combo.loose_room.blow_k"), 34.0, 140.0))
		return "broken"

	## A man in its way: struck once, by its weight and speed, and it goes to pieces on him when it came fast.
	func _men(move: Vector3, _dt: float) -> void:
		var v := vel.length()
		if v < Tuning.f("combo.loose_room.man_mps"):
			return
		var q := PhysicsShapeQueryParameters3D.new()
		var s := BoxShape3D.new()
		s.size = box.size + Vector3.ONE * 0.04
		q.shape = s
		q.transform = Transform3D(b.global_basis.orthonormalized(), mid() + move + vel.normalized() * 0.03)
		q.collision_mask = VoxelPart.LAYER_BODY
		var best := {}
		for hit: Dictionary in b.get_world_3d().direct_space_state.intersect_shape(q, 24):
			var part := hit.collider as VoxelPart
			if part == null or not is_instance_valid(part.fighter):
				continue
			part = part.host_part(int(hit.shape))
			if not is_instance_valid(part) or part.missing or part.severed or men.has(part.fighter.get_instance_id()):
				continue
			var id: int = part.fighter.get_instance_id()
			var gap := (part.global_position - mid()).dot(vel.normalized())
			if (part.global_position - mid()).dot(vel) > 0.0 and gap < float((best.get(id, {}) as Dictionary).get("gap", INF)):
				best[id] = {"f": part.fighter, "p": part, "gap": gap}
		for id: int in best:
			var p: VoxelPart = best[id].p
			v = (vel - Knockback.com_velocity(best[id].f)).dot(vel.normalized())     # (one who goes along with it is not struck by it)
			if v < Tuning.f("combo.loose_room.man_mps"):
				continue
			men[id] = true
			var m := mid()
			var at := p.to_global(p.to_local(m).clamp(-p.half_ext, p.half_ext))
			if c.has_method(&"thing_strikes"):
				c.thing_strikes(self, best[id].f, p, at, v)
			if v >= Tuning.f("combo.loose_room.break_mps") and alive():
				smash(at, vel.normalized(), v)
				return

	## Given back to the room: on its feet, where it is, a standing solid again.
	func settle() -> void:
		if done:
			return
		done = true
		if not alive():
			return
		b.remove_meta(CLAIM)
		var flat := b.global_basis.z.slide(UP)
		var t := b.global_transform
		if flat.length() > 0.01:
			t.basis = Basis(UP, atan2(flat.x, flat.z)).scaled(t.basis.get_scale())
		b.global_transform = t
		var foot: Vector3 = _under()
		if foot.is_finite():
			b.global_position.y = foot.y - minf(0.0, box.position.y)
		PhysicsServer3D.body_set_mode(b.get_rid(), PhysicsServer3D.BODY_MODE_STATIC)
		if b.foot.size() > 0:
			var by := Vector2(b.global_position.x - home.origin.x, b.global_position.z - home.origin.z)
			b.foot.min += by
			b.foot.max += by

	func _under() -> Vector3:
		var m := mid()
		var hit := b.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(m, m + Vector3.DOWN * (box.size.y + 6.0), VoxelPart.LAYER_WORLD, [b.get_rid()]))
		return hit.position if not hit.is_empty() else Vector3.INF
