class_name MixObjects
extends Node
## Intentional Bolt pairs with a physical object. One controller per throw. The body's existing shape, mass and
## registration survive the throw. No SolidPieces projectile is launched beside it. Load from the game side only.

const BUSY := &"mixed_throw"
const FUEL := ["wood", "paper", "straw", "cloth"]
const ROCK := ["stone", "marble", "earth"]

var _body: RigidBody3D
var _fx: SpellFx
var _mix: Node
var _kind: String
var _cut_kind := ""
var _target: Vector3
var _cast: int
var _caster_id := -1
var _charge: float
var _speed: float
var _J: float
var _delay := 0.0
var _pull := Vector3.ZERO
var _socket: Breakable
var _age := 0.0
var _flight_s: float
var _saved_gravity: float
var _saved_mask: int
var _saved_ccd: bool
var _burn_left := 0.0
var _flames: GPUParticles3D
var _released := false


## Called at release, before SpellFx spawns the ordinary bolt. No eligible object leaves the normal path intact.
static func launch(fx: SpellFx) -> bool:
	if not fx.has_meta("mixed_cast") or not fx.is_inside_tree() or fx.school != "telekinesis" or fx._flight_path.is_valid():
		return false
	var mix := fx.get_meta("mixed_cast") as Node
	if not is_instance_valid(mix) or String(mix.get("kind")) not in ["torch", "quarry", "through"]:
		return false
	return _take(fx, mix, fx.orb_pos(), fx.to, false)


## The Stone Lance keeps its own first hit. The second beat uses only a loose piece visible from the struck face,
## and aims at the original point even if the opponent moves. A glance or later bounce cannot collect a second one.
static func rethrow(fx: SpellFx, info: Dictionary) -> bool:
	if not fx.has_meta("mixed_cast") or not fx.is_inside_tree() or fx.has_meta("mix_rethrow"):
		return false
	var mix := fx.get_meta("mixed_cast") as Node
	if not is_instance_valid(mix) or String(mix.get("kind")) != "ricochet" or bool(info.get("ward", false)):
		return false
	fx.set_meta("mix_rethrow", true)
	var at: Vector3 = info.at
	var normal: Vector3 = info.get("normal", -fx.aim)
	var cfg: Dictionary = Tuning.value("combo.duel")
	return _take(fx, mix, at + normal * float(cfg.collider_bias_m), at, true)


static func _take(fx: SpellFx, mix: Node, origin: Vector3, dest: Vector3, second: bool) -> bool:
	var cfg: Dictionary = Tuning.value("combo.duel")
	var profile: Dictionary = Tuning.value("combo.duel_profiles")[String(mix.get("key"))]
	var kind := String(mix.get("kind"))
	var reach := float(profile.radius) if second else float(cfg.grip_max_m)
	var options := []
	if kind == "quarry":
		_stones(fx, origin, reach, options)
	else:
		_loose(fx, origin, reach, kind, options)
	# Stable tie break in scene registration order. Never see through a different body to a more convenient piece.
	options.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a.d < b.d or (a.d == b.d and a.order < b.order))
	var eye := fx.get_world_3d().direct_space_state
	var exclude: Array[RID] = []
	var f := mix.get("source") as Fighter
	if is_instance_valid(f):
		for part: VoxelPart in f.parts:
			if is_instance_valid(part):
				exclude.append(part.get_rid())
	for option: Dictionary in options:
		if dest.is_equal_approx(option.at):
			continue
		var ray := PhysicsRayQueryParameters3D.create(origin, option.at, SolidPieces.mask(), exclude)
		ray.hit_from_inside = true
		var hit := eye.intersect_ray(ray)
		if not hit.is_empty() and hit.collider != option.object:
			continue
		var body: RigidBody3D
		if kind == "quarry":
			if hit.is_empty() or (hit.normal as Vector3).is_zero_approx():
				continue
			body = _extract(option.object, int(option.index))
		else:
			body = option.object
		if not is_instance_valid(body) or body.is_queued_for_deletion():
			continue
		var grip := new()
		grip._kind = kind
		grip._mix = mix
		grip._body = body
		var material := String(body.get_meta("kind", body.get_meta("material", "")))
		if _fuel(body):
			grip._cut_kind = "wood"
		elif material in ["ice", "summon", "corpse"]:
			grip._cut_kind = material
		grip._target = dest
		grip._cast = fx.id
		grip._caster_id = f.slot if is_instance_valid(f) else -1
		grip._charge = fx.charge
		grip._J = fx.J * (float(cfg.aftershock_k) if second else float(profile.push_k))
		grip._speed = fx.speed
		grip._flight_s = float(cfg.cast_grace_s)
		if second:
			grip._delay = float(cfg.fragment_delay_s)
		else:
			if kind == "quarry":
				# Pull the block outward into the visible space before aiming the throw. The old socket's
				# collider is still queued for removal this tick. Its exception lasts only for the outward pull.
				grip._delay = float(cfg.ground_delay_s)
				grip._socket = option.object
				grip._pull = (hit.normal as Vector3) * float(profile.radius) / grip._delay
				body.add_collision_exception_with(grip._socket)
			grip._fx = fx
			mix.set("cast_id", fx.id)
			fx._flight_path = grip._position
			fx.impact_f = 1 << 30
		fx.director.add_child(grip)
		grip._start(cfg, profile)
		return true
	return false


static func _loose(fx: SpellFx, origin: Vector3, reach: float, kind: String, out: Array) -> void:
	var pieces := Breakable.pieces.duplicate()
	# Extra stage props may advertise themselves as ammunition without belonging to the rubble budget.
	for tag: String in ["ammo", "flammable"]:
		for n: Node in fx.get_tree().get_nodes_in_group(tag):
			if n is RigidBody3D and not pieces.has(n):
				pieces.append(n)
	for p: Variant in pieces:
		if not is_instance_valid(p) or not p is RigidBody3D or p is VoxelPart:
			continue
		var b := p as RigidBody3D
		if not b.is_inside_tree() or b.is_queued_for_deletion() or b.get_world_3d() != fx.get_world_3d():
			continue
		if b.has_meta(BUSY) or b.has_meta("cover") or b is FallingBlock or b.get_shape_owners().is_empty():
			continue
		if kind == "ricochet" and not Breakable.pieces.has(b):
			continue
		var d := origin.distance_squared_to(b.global_position)
		if d > reach * reach:
			continue
		if kind == "torch" and (_wet(b) or not _fuel(b)):
			continue
		out.append({"object": b, "at": b.global_position, "d": d, "order": out.size()})


## Masonry records its material on each body. Older courtyard and library props keep it on the released mesh
## alone ("wood@2", "cloth@5" etc.). Read the mesh surface name, not the environment shader override.
static func _fuel(b: RigidBody3D) -> bool:
	if b.is_in_group("flammable"):
		return true
	if b.has_meta("kind") or b.has_meta("material"):
		return String(b.get_meta("kind", b.get_meta("material", ""))) in FUEL
	for child: Node in b.get_children():
		if child is MeshInstance3D and (child as MeshInstance3D).mesh != null:
			var mesh := (child as MeshInstance3D).mesh
			for i in mesh.get_surface_count():
				var mat := mesh.surface_get_material(i)
				if mat != null and mat.resource_name.get_slice("@", 0) in FUEL:
					return true
	return false


static func _stones(fx: SpellFx, origin: Vector3, reach: float, out: Array) -> void:
	for b: Breakable in Breakable.all:
		if not is_instance_valid(b) or b.broken or b.kind not in ROCK or not b.has_chunk_model:
			continue
		if not b.is_inside_tree() or b.is_queued_for_deletion() or b.get_world_3d() != fx.get_world_3d():
			continue
		# Broad phase before reading a chunk asset. A column's origin can be below the hand's reach.
		if b.local_box.has_volume():
			if not b.local_box.grow(reach).has_point(b.to_local(origin)):
				continue
		elif is_instance_valid(b.whole_shape) and b.whole_shape.shape is BoxShape3D:
			var size := (b.whole_shape.shape as BoxShape3D).size
			if not AABB(-size * 0.5, size).grow(reach).has_point(b.whole_shape.to_local(origin)):
				continue
		var path := VoxelArt.DIR + b.model + "_chunks.glb"
		if not Breakable._tpl.has(b.model) and not ResourceLoader.exists(path) and not FileAccess.file_exists(path):
			continue
		var t := Breakable.template(b.model)
		if t.is_empty():
			continue
		for i in (t.c as Array).size():
			if b._assembled and (i >= b._chunks.size() or not bool(b._chunks[i].alive)):
				continue
			if b.masonry and float(t.litres[i]) < Tuning.f("debris.gameplay_litres"):
				continue
			var at := b.to_global(t.c[i])
			var d := origin.distance_squared_to(at)
			if d <= reach * reach:
				out.append({"object": b, "at": at, "index": i, "d": d, "order": out.size()})


## Use the same single-piece removal as a burnt-through block. It reparents the very mesh, removes its old
## collider, lets unsupported neighbours fall and updates the structure graph. Never spawn a duplicate chunk.
static func _extract(b: Breakable, i: int) -> RigidBody3D:
	if b.masonry and is_instance_valid(b.structure):
		b.structure.unbatch(b.node)
	b._assemble()
	if i >= b._chunks.size() or not bool(b._chunks[i].alive):
		return null
	var mesh: Node = b._chunks[i].node
	b.burn_away(i)
	return mesh.get_parent() as RigidBody3D if is_instance_valid(mesh) else null


static func _wet(b: Node) -> bool:
	return float(b.get_meta("wet", 0.0)) >= Tuning.f("matter.douse_wet")


func _position() -> Vector3:
	return _body.global_position if is_instance_valid(_body) else Vector3.INF


func _start(cfg: Dictionary, profile: Dictionary) -> void:
	_saved_gravity = _body.gravity_scale
	_saved_mask = _body.collision_mask
	_saved_ccd = _body.continuous_cd
	_body.set_meta(BUSY, true)
	_body.freeze = false
	_body.sleeping = false
	_body.continuous_cd = true
	_body.gravity_scale = 0.0
	_body.collision_mask |= SolidPieces.mask()
	if _body is Breakable.Piece:
		var p := _body as Breakable.Piece
		p.age = 0.0
		p.still = 0.0
		p.set_physics_process(true)
		if is_instance_valid(Debris.current) and not Debris.current.live.has(p):
			Debris.current.live.append(p)
	if _kind == "torch":
		_burn_left = float(profile.life_s)
		_body.set_meta("mix_burning", get_instance_id())
		_flames = BurnFx.make(_body, "wood", true)
	if _delay > 0.0:
		_body.linear_velocity = _pull if _kind == "quarry" else Vector3.UP * float(cfg.grip_dv_mps)
	else:
		_body.linear_velocity = _throw_velocity()


func _throw_velocity() -> Vector3:
	return _body.global_position.direction_to(_target) * _speed


func _physics_process(dt: float) -> void:
	if not is_instance_valid(_body) or not _body.is_inside_tree() or _body.is_queued_for_deletion():
		_finish()
		return
	_age += dt
	if _burn_left > 0.0:
		_burn_left -= dt
		if _burn_left <= 0.0 or _wet(_body):
			_extinguish()
	if _released:
		if _burn_left <= 0.0:
			queue_free()
		return
	if _age >= _flight_s or _body.freeze:
		_finish()
		return
	if _delay > 0.0:
		_delay -= dt
		if _delay <= 0.0:
			_close_socket()
			_body.linear_velocity = _throw_velocity()
	# The real rigid body advances in the solver. Sweep its actual hull over the next step too, catching thin
	# cover before CCD would bounce it, and stop once at that contact before handing it back to normal gravity.
	var v := _body.linear_velocity
	var hit := _body.move_and_collide(v * dt, true)
	if _curtain_cut(hit.get_travel() if hit != null else v * dt, v):
		return
	if hit == null or v.dot(hit.get_normal()) >= 0.0:
		return
	var at := hit.get_position()
	var normal := hit.get_normal()
	var collider := hit.get_collider()
	var J := minf(_J, _body.mass * v.length())
	_body.move_and_collide(v * dt)
	_body.linear_velocity = Vector3.ZERO
	_release()
	_contact(collider, at, normal, v, J)
	_finish()


## The grip moves a real rigid body instead of a spell piece. Test the same
## curtain against its motion up to the first collider reported by Jolt. A
## chipped prop is already a fragment. Release it on the entry side without
## generating another through-cast or a second physics body.
func _curtain_cut(motion: Vector3, v: Vector3) -> bool:
	var sp := SolidPieces.current
	if _cut_kind.is_empty() or not is_instance_valid(sp) or sp.blade_walls.is_empty():
		return false
	var nearest := {}
	for curtain: Variant in sp.blade_walls:
		var cut: Dictionary = curtain.crossing(_body.global_position, motion, _cut_kind)
		if not cut.is_empty() and (nearest.is_empty() or float(cut.fraction) < float(nearest.fraction)):
			nearest = cut
	if nearest.is_empty():
		return false
	nearest.curtain.fx.wall.hit(nearest.at, minf(_J, _body.mass * v.length()), _cut_kind, v.normalized())
	_body.move_and_collide((nearest.at as Vector3) - _body.global_position)
	_body.linear_velocity = Vector3.ZERO
	_release()
	if is_instance_valid(_fx) and not _fx.done:
		_fx.strike(nearest.at, nearest.n, "wood" if _cut_kind == "wood" else "stone")
	_finish()
	return true


func _contact(col: Object, at: Vector3, n: Vector3, v: Vector3, J: float) -> void:
	var part := col as VoxelPart
	var surface := "stone"
	var burning := _burn_left > 0.0
	if part != null and part.fighter is Fighter:
		var f := part.fighter as Fighter
		if DuelWard.covers(f, v.normalized()):
			DuelWard.take(f, SpellContact.ward_cost(J, _charge), at, "telekinesis")
			surface = "ward"
			part = null
		else:
			surface = "body"
			# A through-cast fans out from the object. Its first victim already took the actual object.
			if _kind == "through" and is_instance_valid(_mix):
				var touched: Dictionary = _mix.get("touched")
				touched[f.get_instance_id()] = true
			var ev := HitEvent.new()
			ev.caster_id = _caster_id
			ev.kind = "blunt"
			ev.school = "fire" if burning else "earth"
			ev.spell_name = _kind
			ev.point = at
			ev.normal = n
			ev.velocity = v
			ev.mass_kg = J / maxf(v.length(), 0.001)
			ev.heat = float(Grammar.element("fire").get("heat", 1.0)) if burning else 0.0
			if is_instance_valid(HitQueue.current):
				HitQueue.current.push(ev, f, part, J, at, _cast, v)
			else:
				SpellHits.apply(ev, f, part, J, at)
	elif col is Breakable:
		var prop := col as Breakable
		if prop.kind in FUEL:
			surface = "wood"
			if burning and is_instance_valid(Matter.current):
				Matter.current.contact_prop(prop, at, "fire")
		prop.struck(at, J, v.normalized())
	elif col is RigidBody3D and not (col as RigidBody3D).freeze:
		(col as RigidBody3D).apply_central_impulse(v.normalized() * J)
	if is_instance_valid(_fx) and not _fx.done:
		_fx.strike(at, n, surface, part)
	if _kind == "through" and surface != "ward" and is_instance_valid(_mix):
		_mix.call("surface", at, n, col, J)


func _finish() -> void:
	if not _released:
		_release()
		if is_instance_valid(_fx) and not _fx.done:
			_fx.spent()
	if _burn_left <= 0.0 or not is_instance_valid(_body):
		queue_free()


func _close_socket() -> void:
	if is_instance_valid(_socket) and is_instance_valid(_body):
		_body.remove_collision_exception_with(_socket)
	_socket = null


func _release() -> void:
	_released = true
	_close_socket()
	if is_instance_valid(_body):
		_body.remove_meta(BUSY)
		_body.gravity_scale = _saved_gravity
		_body.collision_mask = _saved_mask
		_body.continuous_cd = _saved_ccd


func _extinguish() -> void:
	_burn_left = 0.0
	if is_instance_valid(_body) and int(_body.get_meta("mix_burning", 0)) == get_instance_id():
		_body.remove_meta("mix_burning")
	if is_instance_valid(_flames):
		_flames.queue_free()


func _exit_tree() -> void:
	if not _released:
		_release()
	if _burn_left > 0:
		_extinguish()
