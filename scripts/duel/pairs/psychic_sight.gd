extends RefCounted
## Read the facing of the living viewer at contact. In particular a bot
## or monster uses the same body it shows, not the local player's camera.
const UP := Vector3.UP


static func brow(f: Fighter) -> VoxelPart:
	if not is_instance_valid(f) or not f.alive or not is_instance_valid(f.torso):
		return null
	if f is Creature:
		var point: Vector3 = f.part_target("head")
		var best := INF
		var chosen: VoxelPart = null
		for p: VoxelPart in f.parts:
			if is_instance_valid(p) and not p.missing and not p.severed:
				var dist := p.global_position.distance_squared_to(point)
				if dist < best:
					best = dist
					chosen = p
		return chosen
	if is_instance_valid(f.head) and not f.head.severed and not f.head.missing:
		return f.head
	return null


static func point(f: Fighter) -> Vector3:
	var p := brow(f)
	if not is_instance_valid(p):
		return Vector3.INF
	if f is Creature:
		return f.part_target("head")
	return p.global_position + UP * minf(0.045, p.half_ext.y * 0.25)


static func sees(c: Node, f: Fighter, at: Vector3, down := false) -> bool:
	if is_instance_valid(f) and f.has_meta(&"ord_clear_mind") and f.get_meta(&"ord_clear_mind")!=c and "spec" in c and c.spec!=null:
		if c.spec.subject in ["psychic","illusion"] or c.spec.payload in ["psychic","illusion"]:
			return false
	if not at.is_finite() or not is_instance_valid(f) or DuelDodge.passing(f):
		return false
	var eye := point(f)
	if not eye.is_finite() or not c.sees(eye, at):
		return false
	var toward := (at - eye).slide(UP)
	if toward.length_squared() < 0.024:
		if not is_instance_valid(c.source) or not is_instance_valid(c.source.torso):
			return false
		toward = (c.source.torso.global_position - eye).slide(UP)
	var front := Vector3.ZERO
	if f is Creature and f.brain != null:
		front = f.brain.gaze_axis().slide(UP).normalized()
		# The ordinary creature brain reports yaw only. Down-facing
		# contacts also require a real tilt of the head or body.
		if down:
			var p := brow(f)
			var tilt := (p.global_basis * (Basis(UP, -f.torso.global_rotation.y) * front)).normalized()
			if tilt.y > -sin(deg_to_rad(float(Tuning.value("psychic.gaze").down_deg))):
				return false
	else:
		var yaw := f.torso.global_rotation.y
		for w: Wizard in c.court.wizards:
			if is_instance_valid(w) and w.f == f:
				yaw = w.face_yaw
				break
		if down:
			if not is_instance_valid(c.duel) or f.slot < 0 or f.slot >= c.duel.inputs.size():
				return false
			var camera: Variant = c.duel.inputs[f.slot].cam
			if not is_instance_valid(camera) or float(camera.pitch) > -deg_to_rad(float(Tuning.value("psychic.gaze").down_deg)):
				return false
		front = Vector3(sin(yaw), 0.0, cos(yaw))
	return front.dot(toward.normalized()) >= cos(deg_to_rad(Tuning.f("psychic.sight_cone")))
