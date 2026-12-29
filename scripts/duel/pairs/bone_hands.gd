extends RefCounted
## In world metres. Up points from wrist through fingers, forward points
## out of the palm. Closing curls each joint in turn around that axis.
const IVORY := Color("f5e9c8")
const BONE := Color("c2af8c")
const JOINT := Color("857661")
const Growth := preload("res://scripts/duel/pairs/growth.gd")


## Only loose, cold bone qualifies. One intact corpse is one source.
## Re-read position on every use so a moving limb carries its magic.
static func position(found: Dictionary) -> Vector3:
	var loose: SolidPieces.Piece = found.get("piece")
	if loose != null:
		if loose.cls == "bone" and loose.state in [SolidPieces.LOOSE, SolidPieces.REST] and loose.heat <= 0.0:
			return loose.pos
		return Vector3.INF
	if not is_instance_valid(found.get("part")):
		return Vector3.INF
	var p: VoxelPart = found.part
	if p.missing or p.alive_count <= 0 or not p.is_inside_tree() or p.has_meta(&"ossuary_spent") or p.has_meta(&"carried_bone") or p.is_queued_for_deletion():
		return Vector3.INF
	if not p.severed and (not is_instance_valid(p.fighter) or p.fighter.alive or p != p.fighter.torso):
		return Vector3.INF
	for s: Dictionary in p.spots:
		if s.kind == "fire" and s.t > 0.0:
			return Vector3.INF
	return p.global_position


## Every live patch belongs to a particular yard. A raw stock
## query by Burial itself must still see remains so it can sink them.
static func buried(c: Node, at: Vector3) -> bool:
	if not at.is_finite() or not is_instance_valid(c) or not c.is_inside_tree():
		return false
	for bed: Node in c.get_tree().get_nodes_in_group(&"ord_burial"):
		if is_instance_valid(bed) and not bed.is_queued_for_deletion() and bed.court == c.court and bed.is_buried(at):
			return true
	return false


static func has_bone(p: VoxelPart) -> bool:
	for i: int in mini(p.alive.size(), p.bone.size()):
		if p.alive[i] and p.bone[i]:
			return true
	return false


static func nearest(cast: Node, at: Vector3, r: float, require_bone := false) -> Dictionary:
	if buried(cast, at):
		return {}
	var candidates := []
	for loose: SolidPieces.Piece in cast.court.solid.pieces:
		if loose.cls == "bone":
			candidates.append({"piece": loose, "part": null})
	var bodies := Growth.bodies()
	var director := cast.court.get_node_or_null("CreatureDirector") as CreatureDirector
	if director != null:
		for dead: Creature in director.fallen:
			if is_instance_valid(dead) and dead not in bodies:
				bodies.append(dead)
	for f: Fighter in bodies:
		for p: VoxelPart in f.parts:
			if is_instance_valid(p) and cast.court.is_ancestor_of(p) and (p.severed or (not f.alive and p == f.torso)):
				if require_bone and not has_bone(p):
					continue
				candidates.append({"piece": null, "part": p})
	var best := {}
	for pick: Dictionary in candidates:
		var here := position(pick)
		if here.is_finite() and here.distance_to(at) <= r and not buried(cast, here) and cast.sees(at + Vector3.UP * 0.18, here + Vector3.UP * 0.05):
			r = here.distance_to(at)
			best = pick
			best.at = here
	return best


static func spend(found: Dictionary) -> bool:
	if not position(found).is_finite():
		return false
	if found.piece != null:
		found.piece.state = SolidPieces.GONE
	else:
		# Keep the fighter's ragdoll and wound bookkeeping intact.
		found.part.set_meta(&"ossuary_spent", true)
	return true


static func hand(out: Array, wrist: Vector3, up: Vector3, forward: Vector3, k: float, closed: float, mirror := 1.0) -> void:
	up = up.normalized()
	var front := forward.slide(up).normalized()
	if front.is_zero_approx():
		front = Vector3.RIGHT.slide(up).normalized() if absf(up.x) < 0.9 else Vector3.FORWARD
	var side := front.cross(up) * mirror
	var fold := clampf(closed, 0.0, 1.0)
	for sign_x: float in [-1.0, 1.0]:
		for i in 4:
			var v := wrist + k * (side * sign_x * (0.045 + i * 0.008) - up * 0.078 * i)
			out.append(VoxelShape.cube(v, (0.104 if i == 0 else 0.078) * k, BONE, 0.0))
	# Separate metacarpals under four fingers with staggered knuckles.
	for n in 4:
		var x := n - 1.5
		var length_k := 1.0 - 0.075 * pow(absf(x + 0.5), 2)
		var tip := wrist
		for i in range(1, 4):
			tip = wrist + k * (side * x * (0.04 + 0.016 * i) + up * 0.076 * i * length_k)
			out.append(VoxelShape.cube(tip, 0.083 * k, IVORY if i == 3 else BONE, 0.0))
		for i in 3:
			var bend := fold * (0.96 + 1.12 * i)
			var way := (up * cos(bend) + front * sin(bend) + side * x * (1.0 - fold) * 0.13).normalized()
			tip += way * k * length_k * (0.086 - i * 0.012)
			out.append(VoxelShape.cube(tip, k * (0.081 - i * 0.007), IVORY if i != 1 else BONE, 0.0))
	# Thumb swings across the palm as the fingers curl down.
	var thumb := wrist + k * (side * 0.10 + up * 0.05)
	for i in 3:
		var d := side * (1.05 - 0.36 * i - fold * 1.01) + front * (0.55 + fold * (0.45 - 0.39 * i)) + up * 0.55
		thumb += d.normalized() * k * 0.083
		out.append(VoxelShape.cube(thumb, k * 0.09, IVORY if i == 2 else BONE, 0.0))
