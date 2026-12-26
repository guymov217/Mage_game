extends RefCounted
## Weightless travel is linear. A wall stops the orb on the near side,
## a gust removes its tether, and a gravity hit produces one falling coal.
const UP := Vector3.UP


static func park(c: Node, mote: Dictionary) -> void:
	if mote.mode == "sail":
		mote.ends = c.age + Tuning.f("levitation.hang_s")
	mote.mode = "park"
	mote.vel = Vector3.ZERO
	mote.next = minf(float(mote.next), c.age + 0.08)
	c.note("parked", mote.at)


static func _hand_open(c: Node, mote: Dictionary) -> bool:
	var hand: Caster = c.home.room.hand(c.ev.slot)
	if not is_instance_valid(hand) or hand.input == null:
		return false
	if hand.input.fire_held and hand.input.fire_hand == c.ev.hand:
		# A quick tap means full range. A deliberate hold buys early parking.
		if c.age >= 0.15:
			mote.held = true
		return false
	return bool(mote.held)


static func _hunt(c: Node, mote: Dictionary) -> Vector3:
	var best := float(c.cfg.chase_m)
	var mark: Vector3 = mote.at
	for f: Fighter in c.others():
		if not f.alive or DuelDodge.passing(f):
			continue
		var skin: Vector3 = c.skin_at(f, mote.at)
		var d: float = mote.at.distance_to(skin)
		if d < best and c.sees(mote.at, skin):
			best = d
			mark = skin + UP * (0.42 if f is Creature else 0.55)
	return mark


static func shoulder(c: Node) -> Vector3:
	var torso: VoxelPart = c.source.torso
	return torso.global_position + UP * 0.81 - c.flat_aim().cross(UP) * 0.44


static func _destination(c: Node, mote: Dictionary, dt: float) -> Vector3:
	var a: Vector3 = mote.at
	match mote.mode:
		"sail":
			if _hand_open(c, mote) or a.distance_to(mote.start) >= float(c.cfg.range_m):
				park(c, mote)
				return a
		"chase":
			if c.age >= float(mote.seek):
				mote.seek = c.age + float(c.cfg.check_s)
				mote.goal = _hunt(c, mote)
			return a.move_toward(mote.goal, dt * float(c.cfg.chase_mps))
		"fan":
			if a.is_equal_approx(mote.goal):
				park(c, mote)
				return a
			return a.move_toward(mote.goal, dt * float(c.cfg.drag_mps))
		"tow":
			if c.ray.is_empty():
				park(c, mote)
				return a
			return a.move_toward(c.ray.to, dt * float(c.cfg.drag_mps))
		"shoulder":
			if c.coat <= 0.0 or not is_instance_valid(c.source):
				mote.ends = c.age
				return a
			return shoulder(c)
		"park":
			return a
		"wind":
			mote.vel = (mote.vel as Vector3).move_toward(Vector3.ZERO, dt * 3.9)
			if (mote.vel as Vector3).length_squared() < 0.01:
				park(c, mote)
				return a
	return a + mote.vel * dt


static func advance(c: Node, mote: Dictionary, dt: float) -> bool:
	if c.age >= float(mote.ends):
		return false
	var a: Vector3 = mote.at
	var b := _destination(c, mote, dt)
	if not b.is_equal_approx(a):
		var way := a.direction_to(b)
		var q := PhysicsRayQueryParameters3D.create(a, b + way * float(c.cfg.orb_m), c.MASK)
		var hit: Dictionary = c.get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty():
			b = a + way * maxf(0.0, a.distance_to(hit.position) - float(c.cfg.orb_m))
			c.ignite_prop(hit.collider, hit.position)
			park(c, mote)
		mote.at = b
	if mote.mode in ["sail", "wind", "tow", "fan"] or c.age >= float(mote.check):
		mote.check = c.age + float(c.cfg.check_s)
		for f: Fighter in c.others() + ([c.source] if mote.turned else []):
			if not c.home.can_hit(f) or c.struck.has(f.get_instance_id()) or DuelDodge.passing(f):
				continue
			var limb: VoxelPart = c.brushes(f, b, float(c.cfg.orb_m))
			if limb == null or not c.sees(b, limb.global_position):
				continue
			var at := limb.to_global(limb.to_local(b).clamp(-limb.half_ext, limb.half_ext))
			var d := a.direction_to(b) if a.distance_to(b) > 0.001 else b.direction_to(limb.global_position)
			if not c.burn(f, limb, at, d, true):
				if c.blocked.has(f.get_instance_id()):
					return false
				continue
			if mote.mode == "sail":
				park(c, mote)
				break
	if mote.mode not in ["sail", "fan"] and c.age >= float(mote.next):
		mote.next = c.age + Tuning.f("combo.lantern.drip_s")
		c.drop_coal(b, mote.turned)
	return c.age < float(mote.ends)


static func reveal(c: Node, mote: Dictionary) -> void:
	var light := Tuning.f("combo.lantern.light_m")
	var at: Vector3 = mote.at
	if is_instance_valid(c.home.lab()) and c.home.lab().perception != null:
		c.home.lab().perception.reveal_at(at)
	for other: Node in c.home._alive():
		if other != c and not other.retired and other.has_method(&"lit_segment"):
			other.felt("light", at, light, 0.0, at)
