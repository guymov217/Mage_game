extends RefCounted
## Live steam parcels, Matter, scar plumes, grit and airborne ash keep their
## own lifetime. A parcel belongs to its nearest visible core this step.
const Mist := preload("res://scripts/duel/pairs/steam.gd")
const Mix := preload("res://scripts/spells/spell_mix.gd")
const UP := Vector3.UP


static func _delta(c: Node, p: Vector3, dt: float) -> Vector3:
	var nearest := {}
	var gap := Tuning.f("combo.thermal.draw_m")
	for core: Dictionary in c.cores:
		var height := p.y - float(core.at.y)
		if height < -0.24 or height >= float(core.h) - 0.22 or height < float(core.lift) - 0.42:
			continue
		var foot: Vector3 = core.at + UP * maxf(height,0.08)
		var lateral := p.distance_to(foot)
		if lateral < gap and c.sees(foot, p + UP * 0.036):
			gap = lateral
			nearest = core
	if nearest.is_empty():
		return Vector3.ZERO
	var toward: Vector3 = (nearest.at - p).slide(UP)
	var rising := 1.0 - smoothstep(float(nearest.r)*0.58, float(nearest.r)*1.52, gap)
	var lift := UP * dt * lerpf(0.37, float(c.cfg.smoke_mps), rising)
	var step := toward.limit_length(dt * float(c.cfg.draw_mps)) + lift
	return step if c.sees(p + UP * 0.035, p + step) else Vector3.ZERO


static func _move(c: Node, row: Dictionary, key: String, dt: float) -> bool:
	var shift := _delta(c,row[key],dt)
	if shift.is_zero_approx():
		return false
	row[key] += shift
	if row.has("origin"):
		row.origin += shift
	return true


static func draw(c: Node, dt: float) -> void:
	var moved := 0
	for cloud: Dictionary in c.court.matter.clouds:
		if _move(c,cloud,"centre",dt):
			moved += 1
	for plume: Dictionary in c.home.scar.plumes:
		if _move(c,plume,"at",dt):
			moved += 1
	for other: Node in c.home._alive():
		if other.spec.subject + "+" + other.spec.payload in ["fire+shadow","air+shadow"] and "banks" in other:
			for bank: Dictionary in other.banks:
				if bank.get("gone", false) or bank.get("drowned", false) or float(other.age) < float(bank.get("release", 0.0)):
					continue
				var shift := _delta(c, bank.at, dt)
				if shift.is_zero_approx():
					continue
				# Do not pull the top through a ceiling. A rolling bank
				# keeps drifting horizontally while the column lifts it.
				var top: Vector3 = bank.at + UP * float(other.height(bank))
				if not c.sees(top, top + shift) or not c.sees(bank.at + UP * 0.04, top + shift):
					continue
				bank.at += shift
				if bank.has("track"):
					bank.lofted = true
				moved += 1
		for child in other.get_children():
			if child is Mist:
				for parcel: Dictionary in child.parcels:
					var step := _delta(c,parcel.at,dt)
					if not step.is_zero_approx():
						parcel.vel = (parcel.vel as Vector3).lerp(step / dt, 0.78)
						moved += 1
	var spells := c.court.get_node_or_null("DuelSpells") as Node
	if is_instance_valid(spells):
		for child in spells.get_children():
			if child is Mix and child.kind in ["steam_cloud","steam_lane","grit","blizzard"]:
				for v: Dictionary in child.active:
					if float(v["until"]) <= child.age or v.shape not in ["cloud","vortex","corridor"]:
						continue
					var step := _delta(c,v.at,dt)
					if not step.is_zero_approx() and (v.shape != "corridor" or c.sees(v.to,v.to + step)):
						v.at += step
						if v.shape == "corridor":
							v.to += step
						moved += 1
	if moved > 0:
		c.note("updraft",moved)


static func toss(c: Node, core: Dictionary, dt: float) -> void:
	var at: Vector3 = core.at + UP * (0.52 + float(core.lift))
	var q := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()
	ball.radius = float(core.r) + 0.17
	q.shape = ball
	q.transform.origin = at
	q.collision_mask = c.MASK | VoxelPart.LAYER_DEBRIS
	for row: Dictionary in c.get_world_3d().direct_space_state.intersect_shape(q,12):
		var body := row.collider as RigidBody3D
		if not is_instance_valid(body) or body is VoxelPart or body.freeze or body.mass > float(c.cfg.light_kg):
			continue
		var dv := clampf(float(c.cfg.loose_mps) - body.linear_velocity.y, 0.0, dt * 25.0)
		body.apply_central_impulse(UP * body.mass * dv)
		c.note("loose",body)
	for p: SolidPieces.Piece in c.court.solid.live():
		if p.in_flight() and p.mass_kg < float(c.cfg.light_kg) and p.pos.distance_to(at) < float(core.r) + p.radius and c.sees(at,p.pos):
			p.vel.y = maxf(p.vel.y, minf(float(c.cfg.loose_mps),p.vel.y + 25.0 * dt))
			c.note("flutter",p)
