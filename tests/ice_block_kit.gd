extends RefCounted
## Shared by the suites of the lake's hanging block of ice: its room, the real aimed throw, and waiting. Not a suite.
const Kit := preload("res://tests/duel_c_kit.gd")
const Bells := preload("res://tests/bell_throw_kit.gd")
const Things := preload("res://scripts/ordan/maps/map_things.gd")
const Ice := preload("res://scripts/ordan/maps/things/ice_block.gd")


static func room(holder: Node, more := {}) -> DuelMatch:
	var guest: bool = more.get("replica", false)
	var o := {"mode": "net", "arena": "lake", "party": true, "players": 4, "round_s": 60.0, "final_test_at_s": 59.0,
		"dedicated": not guest, "local_slot": 1}
	o.merge(more, true)
	o.open_arena = o.get("open_arena", int(o.players) > 4)
	var m := Kit.start(holder, o)
	m._fight()
	var pulses := m.court.get_node_or_null("PartyRules")
	if pulses != null:
		pulses.set_physics_process(false)
	# (Nor does the open arena's visitor, once a minute, which wounds whom it finds.)
	var visitor := m.court.get_node_or_null("OpenCreatures")
	if visitor != null:
		visitor.set(&"_retry", INF)
	return m


static func of(m: DuelMatch) -> Ice:
	return m.court.things.things[0] if m.court.things != null and not m.court.things.things.is_empty() else null


static func until(holder: Node, m: DuelMatch, age: float) -> void:
	var b := of(m)
	while b.state == Things.ACTIVE and m.court.things.age_of(b) < age:
		await Kit.steps(holder, 1)


## A blow on it from the side `from`.
static func off(b: Ice, from: Vector3, J := 90.0) -> void:
	b.shells[0].struck(b.position + Basis(Vector3.UP, b.yaw) * (from.normalized() * 0.6) + Vector3.UP * 1.6, J, -(Basis(Vector3.UP, b.yaw) * from.normalized()))


static func clear_of(m: DuelMatch, who: Array, r := 5.4, turn := 0.0) -> void:
	# (Everybody else down a lane of his own, where nothing rises, those next to `turn` last: two wands in one lane wound each
	# other. The lake ends 5.8 m south of it with two seats.)
	var b := of(m)
	var lanes: Array = b.lanes.duplicate()
	lanes.sort_custom(func(p: float, q: float) -> bool: return absf(angle_difference(p, turn)) > absf(angle_difference(q, turn)))
	# (Where nothing of the room stands, first of all.)
	var ask := PhysicsShapeQueryParameters3D.new()
	ask.shape = Ice.box(Vector3(0.8, 1.2, 0.8))
	ask.collision_mask = VoxelPart.LAYER_WORLD
	var shut := lanes.filter(func(a: float) -> bool:
		ask.transform = Transform3D(Basis.IDENTITY, b.position + Ice.dir(a) * r + Vector3.UP * 0.9)
		return not m.court.get_world_3d().direct_space_state.intersect_shape(ask, 1).is_empty())
	lanes = lanes.filter(func(a: float) -> bool: return not a in shut) + shut
	for w: Wizard in m.court.wizards:
		if not w.slot in who:
			w.f.teleport(b.position + Ice.dir(lanes.pop_front()) * r, true)


## Nothing but the thing itself stands where she and he are set down, nor on his way.
static func open(m: DuelMatch, far: float, turn: float) -> bool:
	var b := of(m)
	var n := Ice.dir(turn)
	var he := n * far
	var she := n * (far + 0.6) + n.cross(Vector3.UP) * 1.9
	var q := PhysicsShapeQueryParameters3D.new()
	q.collision_mask = VoxelPart.LAYER_WORLD
	var own: Array[RID] = []
	for shell: Breakable in b.shells:
		own.append(shell.get_rid())
	q.exclude = own
	for way: Array in [[he, Vector3.ZERO], [she, he]]:
		var d: Vector3 = way[1] - way[0]
		q.shape = Ice.box(Vector3(0.7, 1.2, d.length() + 0.6))
		q.transform = Transform3D(Basis.looking_at(d.normalized()), b.position + (way[0] + way[1]) * 0.5 + Vector3.UP * 0.9)
		if not m.court.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty():
			return false
	# (Nor is he set down in one of its own legs.)
	return b.feet.all(func(a: float) -> bool: return (Ice.dir(a) * 1.95).distance_to(he) > 0.5)


## `who` is thrown at it by `by`, from `far` metres, from the side `turn`. True: his body set it off.
static func throw(holder: Node, m: DuelMatch, by := 0, who := 1, far := 2.8, turn := 0.07, cast := 820000, off_deg := 0.0) -> bool:
	var b := of(m)
	var n := Ice.dir(turn)
	clear_of(m, [by, who], 5.4, turn)
	m.wizard(who).f.teleport(b.position + n * far, true)
	m.wizard(by).f.teleport(b.position + n * (far + 0.6) + n.cross(Vector3.UP) * 1.9, true)
	await Kit.steps(holder, 36)
	Bells.aim(m, by, b.position, who)
	if not await Bells.lift(holder, m, by, who, cast):
		return false
	for tick in 240:
		Bells.aim(m, by, b.position, who)
		m.cams[by].yaw += deg_to_rad(off_deg)
		await Kit.steps(holder, 1)
		if b.state == Things.ACTIVE:
			return true
	return false
