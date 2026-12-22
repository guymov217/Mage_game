extends RefCounted
## A half-beat between phrases in the large open arena. Pair only mutual
## neighbours. Jumping out cancels both steps, never passes one to a third
## wizard. No forced facing, injury, attack credit, teleport or cast lock.
const RANGE_M := 7.5
const SPEED := 3.25
const LIFT := 1.8
const TINT := Color("70ffe4")
const HEEL := Color("ff84b1")


static func enabled(m: DuelMatch) -> bool:
	return m.opts.get("party", false) and m.opts.get("open_arena", false) \
		and m.score.size() in [6, 7, 8] and not m.opts.get("ranked", false) \
		and not m.opts.get("teams", false) and not m.opts.get("cup", false) \
		and not m.opts.get("school_lab", false) and not m.opts.get("coop", false)


## The forecast uses ground, pose and Ward from the public snapshots.
## A dash, pending jump or recent control immunity is the host's call.
static func _ready_for_step(w: Wizard, resolve: bool) -> bool:
	var f := w.f
	var pane := DuelWard.of(w)
	if f.state != "stand" or not f.on_ground or (pane != null and pane.up):
		return false
	return not resolve or (not f.torso.freeze and not is_instance_valid(f.grabbed_by)
		and not w.airborne() and not DuelDodge.passing(f) and not Knockback.guarded(f)
		and float(RuneTrap._cc_until.get(f.get_instance_id(), -1.0)) <= RuneTrap.clock())


## Use the arena's own headroom, map hazards, ice holes and margin test
## halfway along the step and at the landing. A wall on either side
## cancels the pair before either person moves.
static func _room(court: Courtyard, f: Fighter, axis: Vector3) -> bool:
	var step := SPEED * maxf(Tuning.f("knockback.reel_s") * 0.5, 2.0 * LIFT / f.gravity)
	var floor_at := f.torso.global_position.slide(Vector3.UP)
	return court.safe_return(floor_at + axis * (step * 0.5)) and court.safe_return(floor_at + axis * step)


## At most 28 horizontal distances, four sight lines and eight clearances.
## Inspect all the lanes on the same pose before the referee moves anyone.
static func plan(m: DuelMatch, resolve := false) -> Dictionary:
	var arrows := {}
	if not enabled(m) or (resolve and m.opts.get("replica", false)):
		return arrows
	var live: Array[int] = []
	for slot in m.score.size():
		if m.is_out(slot) or m.protected_until[slot] > m.clock:
			continue
		var w := m.wizard(slot)
		if is_instance_valid(w) and is_instance_valid(w.f) and w.f.alive and not w.f.untouchable and is_instance_valid(w.f.torso):
			live.append(slot)
	if live.size() < 2:
		return arrows
	var to := PackedInt32Array()
	var dist := PackedFloat32Array()
	to.resize(m.score.size())
	to.fill(-1)
	dist.resize(m.score.size())
	dist.fill(RANGE_M * RANGE_M)
	for i in live.size():
		var a := live[i]
		var here := m.wizard(a).f.torso.global_position
		for j in range(i + 1, live.size()):
			var b := live[j]
			var d := m.wizard(b).f.torso.global_position - here
			var gap := d.x * d.x + d.z * d.z
			# Strict comparison, ascending seat order breaks a tie.
			if gap < dist[a]:
				to[a] = b
				dist[a] = gap
			if gap < dist[b]:
				to[b] = a
				dist[b] = gap
	var space := m.court.get_world_3d().direct_space_state
	for slot in live:
		var other := to[slot]
		if other <= slot or to[other] != slot or dist[slot] < 0.04:
			continue
		var a := m.wizard(slot)
		var b := m.wizard(other)
		if not _ready_for_step(a, resolve) or not _ready_for_step(b, resolve):
			continue
		var first := a.f.torso.global_position
		var last := b.f.torso.global_position
		var ray := PhysicsRayQueryParameters3D.create(first, last, VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE)
		ray.hit_from_inside = true
		if absf(first.y - last.y) > 1.0 or not space.intersect_ray(ray).is_empty():
			continue
		var side := (last - first).cross(Vector3.UP).normalized()
		if _room(m.court, a.f, side) and _room(m.court, b.f, -side):
			arrows[slot] = side
			arrows[other] = -side
	return arrows


## Two tiny stepping boots and a white tip point down each real lane.
## Both boots share the existing depth-tested spark batch.
static func shoes(cubes: Array, foot: Vector3, axis: Vector3, charge: float) -> void:
	var side := Vector3.UP.cross(axis)
	var bounce := sin(charge * TAU * 2.0)
	for leg: int in [-1, 1]:
		var step := float(leg) * bounce
		var at := foot + axis * (0.62 + 0.11 * step) + side * (0.145 * leg)
		at += Vector3.UP * (0.045 + 0.13 * maxf(step, 0.0))
		var shade := HEEL if leg < 0 else TINT
		for layer in 4:
			for i in (4 if layer < 2 else 2):
				var p := at + axis * (i - 1.0) * 0.090 + Vector3.UP * layer * 0.084
				cubes.append(VoxelShape.cube(p, 0.104, Color.WHITE if layer == 0 else shade, 1.24, 0.0))
		for k: int in [-1, 1]:
			var cuff := at + side * k * 0.066 + Vector3.UP * 0.274
			cubes.append(VoxelShape.cube(cuff, 0.088, Color("ffcd63"), 1.38, 0.0))
	for i in range(-3, 4):
		var p := foot + axis * (1.23 - 0.088 * absi(i)) + side * 0.099 * i + Vector3.UP * 0.062
		cubes.append(VoxelShape.cube(p, 0.095, Color.WHITE if i == 0 else TINT, 1.72, 0.0))
