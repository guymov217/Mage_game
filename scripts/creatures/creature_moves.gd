class_name CreatureMoves
extends RefCounted
## A creature's attacks as data (docs/bestiary/FRAMEWORK.md "moves"): every move from its file (CreatureDef: telegraph_s, active_s,
## recover_s, cooldown_s, range_m, hit) runs the same three phases, ticked in Creature._physics_process:
##   tell     telegraph_s x the difficulty's telegraph_k, never under telegraph_floor_s (0.3 s: CLAUDE.md, every attack is read
##            before it lands). Mirrored in c.telegraph, so the rig's and the drawing's wind-up lean, CreatureReact's rock delay
##            (+0.1 s, at most 0.2 s a tell) and its interrupts work on it as on every trial creature; the pose <move>_tell plays
##   active   active_s (at least moves.hold_min_s): its hit volume (a sphere of hit.radius_m, else a third of its size, at its reach
##            in front of it: `volume` may replace it) is swept every step against LAYER_BODY, its own bodies excluded; each
##            fighter it touches takes ONE blow a move through the game's path (HitQueue.push -> SpellHits.apply: Knockback pushes
##            him by J, HitChips takes his voxels where it landed, Fighter.apply_hit wounds and may sever when hit.can_sever).
##            J = hit.J_Ns, else hit.mass_kg (else moves.effective_mass_kg) x hit.speed_mps x (1 + e) (e: flesh_e, hard_e for
##            rigid matter), x the difficulty's damage_k. The school is moves.contact_school ("beasts") unless the move names one
##   recover  recover_s, then its cooldown (cooldown_s x cooldown_k) starts
## interrupt(): a stagger or more during the tell or the active frames (CreatureReact 2.7) ends the move where it is (its volume
## off), its cooldown restarted at half. Deterministic: no RNG; the sweep's results sorted by distance, then position.

signal phase(id: String, name: String)   ## "tell", "active", "recover", "done", "interrupted"
signal landed(id: String, f: Fighter, part: VoxelPart, J: float)

var c: Creature
var list: Dictionary = {}
var tier: Dictionary = {}
var floor_s := 0.3
var clock := 0.0
var cur: Dictionary = {}           # {id, phase, left, target, struck: {}}
var ready_at: Dictionary = {}      # id -> clock
var volume: Callable = Callable()  # (c, move) -> [centre: Vector3, radius: float]
var trail: Array = []               # {id, phase, at} (tests)
var hits: Array = []               # {id, f, part, J, point} (tests)


func _init(owner: Creature, def: Dictionary, difficulty := "normal") -> void:
	c = owner
	list = def.get("moves", {})
	var tiers: Dictionary = def.get("tiers", {})
	tier = tiers.get(difficulty, tiers.get("normal", {"telegraph_k": 1.0, "cooldown_k": 1.0, "damage_k": 1.0}))
	floor_s = maxf(CreatureReactData.f("moves.telegraph_floor_s"), float(tiers.get("telegraph_floor_s", 0.0)))


func telegraph_of(id: String) -> float:
	return CreatureDef.telegraph_of({"moves": list, "tiers": {"t": tier, "telegraph_floor_s": floor_s}}, id, "t")


func cooldown_of(id: String) -> float:
	return float(list[id].cooldown_s) * float(tier.get("cooldown_k", 1.0))


func busy() -> bool:
	return not cur.is_empty()


func active() -> bool:
	return not cur.is_empty() and String(cur.phase) == "active"


func ready(id: String) -> bool:
	return list.has(id) and clock >= float(ready_at.get(id, 0.0))


## In its range (range_m [lo, hi], flat distance to `at`).
func in_range(id: String, at: Vector3) -> bool:
	if not list.has(id) or not is_instance_valid(c.torso):
		return false
	var d := Vector2(at.x - c.pos().x, at.z - c.pos().z).length()
	var r: Array = list[id].range_m
	return d >= float(r[0]) and d <= float(r[1])


## Starts move `id` at `target` (its tell). False when busy, not ready or knocked about (CreatureReact.busy).
func start(id: String, target: Fighter = null) -> bool:
	if busy() or not ready(id) or not c.alive or (c.rx != null and c.rx.busy()):
		return false
	var tell := telegraph_of(id)
	cur = {"id": id, "phase": "tell", "left": tell, "target": target, "struck": {}}
	c.telegraph = tell
	_phase("tell")
	return true


func interrupt(why := "") -> void:
	if cur.is_empty() or String(cur.phase) == "recover":
		return
	var id := String(cur.id)
	cur = {}
	c.telegraph = 0.0
	ready_at[id] = clock + cooldown_of(id) * 0.5
	trail.append({"id": id, "phase": "interrupted", "why": why, "at": clock})
	phase.emit(id, "interrupted")


func tick(dt: float) -> void:
	clock += dt
	if cur.is_empty():
		return
	var id := String(cur.id)
	match String(cur.phase):
		"tell":
			# (c.telegraph is the tell's clock: CreatureReact's rock delay adds to it)
			c.telegraph = maxf(0.0, c.telegraph - dt)
			if c.telegraph <= 0.0:
				cur.phase = "active"
				cur.left = maxf(float(list[id].active_s), CreatureReactData.f("moves.hold_min_s"))
				_phase("active")
		"active":
			_sweep(id)
			cur.left = float(cur.left) - dt
			if float(cur.left) <= 0.0:
				cur.phase = "recover"
				cur.left = float(list[id].recover_s)
				_phase("recover")
		"recover":
			cur.left = float(cur.left) - dt
			if float(cur.left) <= 0.0:
				ready_at[id] = clock + cooldown_of(id)
				cur = {}
				trail.append({"id": id, "phase": "done", "at": clock})
				phase.emit(id, "done")


func _phase(name: String) -> void:
	var id := String(cur.id)
	trail.append({"id": id, "phase": name, "at": clock})
	if c.anim != null:
		c.anim.pose("%s_%s" % [id, {"tell": "tell", "active": "strike", "recover": "recover"}.get(name, name)])
	phase.emit(id, name)


## Its hit volume now: [centre, radius].
func volume_of(id: String) -> Array:
	if volume.is_valid():
		return volume.call(c, list[id])
	var m: Dictionary = list[id]
	var r := float(m.hit.radius_m) if float(m.hit.radius_m) > 0.0 else maxf(0.15, c.extent.length() / 3.0)
	var fwd := c.torso.global_basis.z
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length() > 0.01 else Vector3.FORWARD
	var reach := clampf(float((m.range_m as Array)[1]), 0.0, c.extent.length() + float((m.range_m as Array)[1]))
	return [c.pos() + fwd * maxf(reach - r * 0.5, 0.0), r]


## Find the surface of the oriented box touched by the volume. When the
## sample already lies inside, trace back to the face the blow came through.
static func _face(xf: Transform3D, half: Vector3, sample: Vector3, incoming: Vector3) -> Vector3:
	var local := xf.affine_inverse() * sample
	var near := local.max(-half).min(half)
	if local != near:
		return xf * near
	var toward := xf.basis.inverse() * (-incoming.normalized() if not incoming.is_zero_approx() else Vector3.BACK)
	var distance := INF
	for i in 3:
		if absf(toward[i]) > 0.00001:
			distance = minf(distance, (half[i] - local[i] * signf(toward[i])) / absf(toward[i]))
	return xf * (local + toward * distance)


## Named bites and swipes have a target limb but no shape index.
static func surface_point(part: VoxelPart, sample: Vector3, incoming: Vector3) -> Vector3:
	return _face(part.global_transform, part.half_ext, sample, incoming)


## A radial attack has already selected one exposed fighter. Keep its
## single damage share and find the part facing the wave on that fighter.
static func wave_contact(f: Fighter, origin: Vector3, incoming: Vector3) -> Dictionary:
	var centre := f.torso.global_position
	var space := f.torso.get_world_3d().direct_space_state
	var skip: Array[RID] = []
	if origin.distance_squared_to(centre) > 0.000001:
		var query := PhysicsRayQueryParameters3D.create(origin, centre, VoxelPart.LAYER_BODY)
		query.hit_from_inside = true
		for i in 24:
			var hit := space.intersect_ray(query)
			if hit.is_empty():
				break
			var collider := hit.collider as VoxelPart
			if is_instance_valid(collider) and collider.fighter == f:
				var part := collider.host_part(hit.shape)
				if not part.severed and not part.missing:
					var point: Vector3 = hit.position
					if (hit.normal as Vector3).is_zero_approx():
						point = surface_point(part, point, incoming)
					return {"part":part, "point":point}
			skip.append(hit.rid)
			query.exclude = skip
	# A burst at the wizard's exact centre has no incoming ray.
	return {"part":f.torso, "point":surface_point(f.torso, centre, incoming)}


func _sweep(id: String) -> void:
	if not is_instance_valid(c.torso) or not c.torso.is_inside_tree():
		return
	var vol := volume_of(id)
	if c.has_meta(&"aq_jaw") and float(vol[1]) > 0.0:
		vol = [c.pos().lerp(vol[0], float(c.get_meta(&"aq_jaw"))), vol[1]]
	# An attack with a custom volume can switch off its melee contact.
	# The mirror shard's glint and spray are delivered by their own effects.
	if float(vol[1]) <= 0.0:
		return
	var centre: Vector3 = vol[0]
	var sphere := SphereShape3D.new()
	sphere.radius = float(vol[1])
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = sphere
	q.transform = Transform3D(Basis(), centre)
	q.collision_mask = VoxelPart.LAYER_BODY
	var skip: Array[RID] = []
	for p in c.parts:
		if is_instance_valid(p):
			skip.append((p as CollisionObject3D).get_rid())
	q.exclude = skip
	var found := c.torso.get_world_3d().direct_space_state.intersect_shape(q, 32)
	var near := []
	for r: Dictionary in found:
		var b := r.get("collider") as VoxelPart
		if not is_instance_valid(b) or not is_instance_valid(b.fighter) or b.fighter == c or b.severed or b.missing:
			continue
		var p := b.host_part(r.shape)
		if p.severed or p.missing or cur.struck.has(p.fighter.get_instance_id()):
			continue
		# A shoulder shell can belong to the arm while riding on the torso.
		# Calculate the point on the shell first, then hurt its actual host.
		var shape := b.shape_owner_get_owner(b.shape_find_owner(r.shape)) as CollisionShape3D
		var way := p.global_position - c.pos()
		var point: Vector3
		if is_instance_valid(shape) and shape.shape is BoxShape3D:
			point = _face(shape.global_transform, (shape.shape as BoxShape3D).size * 0.5, centre, way)
		else:
			point = surface_point(p, centre, way)
		near.append([point.distance_squared_to(centre), p, point, int(r.shape)])
	near.sort_custom(func(a, b):
		if a[0] != b[0]:
			return a[0] < b[0]
		var pa: Vector3 = a[2]
		var pb: Vector3 = b[2]
		if pa != pb:
			return pa < pb
		return int(a[3]) < int(b[3]))
	for e: Array in near:
		var p: VoxelPart = e[1]
		var f: Fighter = p.fighter
		if (cur.struck as Dictionary).has(f.get_instance_id()) or not f.alive:
			continue
		cur.struck[f.get_instance_id()] = true
		_land(id, f, p, e[2])


func _land(id: String, f: Fighter, part: VoxelPart, at: Vector3) -> void:
	var m: Dictionary = list[id]
	var mv: Dictionary = CreatureReactData.shared().moves
	var rigid := CreatureReactData.style_of(c.react_row()) == "rigid"
	var e := float(mv.hard_e) if rigid else float(mv.flesh_e)
	var speed := float(m.hit.speed_mps) if float(m.hit.speed_mps) > 0.0 else maxf(1.0, c.torso.linear_velocity.length())
	var mass := float(m.hit.mass_kg) if float(m.hit.mass_kg) > 0.0 else float(mv.effective_mass_kg)
	var J := float(m.hit.J_Ns) if float(m.hit.J_Ns) > 0.0 else mass * speed * (1.0 + e)
	J *= float(tier.get("damage_k", 1.0))
	var dir := part.global_position - c.pos()
	dir.y *= 0.3
	dir = dir.normalized() if dir.length() > 0.001 else Vector3.FORWARD
	var ev := HitEvent.new()
	ev.set_meta(&"attacking_creature", c.get_instance_id())
	var school := String((m.src as Dictionary).get("school", mv.contact_school)) if (m.src as Dictionary).get("school") is String else String(mv.contact_school)
	ev.school = school
	var kind := String(m.hit.kind)
	ev.kind = kind if kind in ["cut", "stab", "blunt", "burn", "push"] else "blunt"
	ev.point = at
	ev.part = String(part.part_name)
	ev.normal = -dir
	ev.mass_kg = J / maxf(speed, 0.001)
	ev.velocity = dir * speed
	ev.can_sever = bool(m.hit.can_sever)
	ev.time = clock
	if HitQueue.current != null and is_instance_valid(HitQueue.current):
		HitQueue.current.push(ev, f, part, J)
	else:
		SpellHits.apply(ev, f, part, J)
	hits.append({"id": id, "f": f, "part": part, "J": J, "point": at})
	landed.emit(id, f, part, J)
