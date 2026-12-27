extends RefCounted
## Shared by shadow-led pairs. No lamp or particles attached to the shot.
## The close listener catches one low flutter as the ripple comes into view.
## Light bends the real velocity once. It cannot steer back to the target.


static func launch(_c: Node, p: SolidPieces.Piece) -> void:
	p.g = 0.0
	p.hits = p.bounces + 1
	p.can_sever = false


static func travel(c: Node3D, look: Dictionary) -> void:
	if c.thrown.is_empty() or c.retired:
		return
	var camera := c.get_viewport().get_camera_3d()
	if not is_instance_valid(camera):
		return
	var reach := Tuning.f("shadow.haze_range")
	for p: SolidPieces.Piece in c.thrown:
		if not p.in_flight():
			continue
		look.haze = camera.global_position.distance_to(p.pos) <= reach
		if look.haze and not p.has_meta(&"wisp_heard"):
			p.set_meta(&"wisp_heard", true)
			c.cue("mud_out", p.pos)


static func bend(c: Node, look: Dictionary, at: Vector3, r: float, from: Vector3) -> void:
	if c.retired or look.bright:
		return
	for p: SolidPieces.Piece in c.thrown:
		if p.in_flight() and p.pos.distance_to(at) <= r + p.radius and c.sees(at, p.pos):
			var side := -1.0 if from.is_finite() and p.vel.cross(at - from).y < 0.0 else 1.0
			var cfg: Dictionary = Tuning.value("lab.drizzle")
			p.vel = p.vel.rotated(Vector3.UP, side * float(cfg.bend_rad)) * float(cfg.bend_k)
			look.bright = true
			c.note("turned", p.pos)
			c.cue("prism_split", p.pos)
			return
