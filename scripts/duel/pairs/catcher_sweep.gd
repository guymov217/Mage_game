extends Node
## A bidirectional court sweep, just like the other interception fields.
## The genuine projectile stops, remains visible, then travels again
## with its original shape and mass. No duplicate or stored damage packet.
const Sweep := preload("res://scripts/duel/pairs/ground_arc.gd")
const TOKEN := &"catcher_hold"
const RETURNED := &"catcher_return"
var cast: Node
var solid: SolidPieces


func bind(c: Node) -> void:
	cast = c
	solid = c.court.solid
	c.add_child(self)
	solid.blade_walls.append(self)


func _exit_tree() -> void:
	if is_instance_valid(solid):
		solid.blade_walls.erase(self)


func crossing(_start: Vector3, _motion: Vector3, _kind: String, _reach := 0.0) -> Dictionary:
	return {}


func eligible(p: SolidPieces.Piece) -> bool:
	if cast.retired or cast.is_queued_for_deletion() or p.state != SolidPieces.FLY or p.contacts > 0 or p.ward_hit:
		return false
	if p.has_meta(TOKEN) or p.has_meta(RETURNED) or p.has_meta(&"water_globe"):
		return false
	if p.caster == cast.source or p.energy or p.school in ["fire", "light", "lightning", "air", "sound", "shadow", "arcane"]:
		return false
	if p.vel.length() < float(cast.cfg.thrown_mps) or p.mass_kg <= 0.0:
		return false
	return true


func cross_piece(p: SolidPieces.Piece, motion: Vector3) -> Dictionary:
	if not eligible(p):
		return {}
	var best := {}
	for m: Dictionary in cast.mitts:
		if not cast.open(m):
			continue
		var u := Sweep.entry(p.pos, p.pos + motion, m.at, Tuning.f("combo.catcher.reach_m") + p.radius)
		if not is_finite(u) or u >= float(best.get("fraction", INF)):
			continue
		var at := p.pos + motion * u
		if cast.sees(at, m.at):
			best = {"curtain": self, "fraction": u, "at": at, "mitt": m}
	return best


func intercept(p: SolidPieces.Piece, cut: Dictionary) -> bool:
	if not eligible(p) or not cast.open(cut.mitt):
		return false
	var hand: Dictionary = cut.mitt
	p.set_meta(TOKEN, cast)
	p.pos = cut.at
	p.prev = cut.at
	p.vel = Vector3.ZERO
	p.clash = false
	p.ground = false
	p.can_sever = false
	p.on_contact = Callable()
	p.hits = p.bounces + 1
	p.heat = 0.0
	p.wet = 0.0
	p.charge = 0.0
	p.outcome = "caught"
	if p.has_meta(&"mix"):
		p.remove_meta(&"mix")
	hand.piece = p
	cast.close_hand(hand, cut.at)
	return true


func release(m: Dictionary, target: Vector3) -> void:
	var p: SolidPieces.Piece = m.piece
	m.erase("piece")
	if not p.has_meta(TOKEN) or p.get_meta(TOKEN) != cast:
		return
	p.remove_meta(TOKEN)
	if p.state == SolidPieces.GONE:
		return
	p.g = SolidPieces.rf("fly.gravity")
	p.g_after = 0.0
	p.drag = 0.0
	p.hit_age = -1.0
	if not target.is_finite() or p.pos.is_equal_approx(target) or not is_instance_valid(cast.source):
		p.state = SolidPieces.LOOSE
		p.outcome = "dropped"
		p.vel = Vector3.DOWN * 0.52
		return
	# The old payload is spent. The return has one physical contact and
	# still meets the regular Ward, dodges, cover and breakable geometry.
	p.set_meta(RETURNED, true)
	p.set_meta(&"unique_pair", cast)
	p.set_meta(&"school_trial", true)
	p.cast = cast.cast_id
	p.caster = cast.source
	p.state = SolidPieces.FLY
	p.outcome = "returned"
	p.age = 0.0
	p.g_after = float(cast.cfg.reach_m) / Tuning.f("combo.catcher.speed")
	p.vel = p.pos.direction_to(target) * Tuning.f("combo.catcher.speed")
	p.basis = SolidPieces.basis_fwd(p.vel)
	p.prev_basis = p.basis
	p.p0 = p.mass_kg * p.vel.length()
	p.on_contact = cast.return_hit
	cast.thrown.append(p)
	cast.note("sent_back", p.id)
	cast.cue("stone_whistle", p.pos)


## Unscripted rigid rubble still uses the engine's collisions and its
## existing body mass. Stop it with no persistent freeze or gravity flag.
func rigid(m: Dictionary) -> bool:
	var r := Tuning.f("combo.catcher.reach_m")
	var q := PhysicsShapeQueryParameters3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = r
	q.shape = sphere
	q.transform.origin = m.at
	q.collision_mask = cast.MASK
	for hit: Dictionary in cast.get_world_3d().direct_space_state.intersect_shape(q, 12):
		var body := hit.collider as RigidBody3D
		if not is_instance_valid(body) or body is VoxelPart or body.freeze or body.mass > float(cast.cfg.prop_kg):
			continue
		if body.has_meta(TOKEN) or body.has_meta(&"cover") or not body.is_in_group("ammo"):
			continue
		if body.linear_velocity.length() < float(cast.cfg.thrown_mps):
			continue
		var ray := PhysicsRayQueryParameters3D.create(m.at, body.global_position, cast.MASK, [body.get_rid()])
		if not cast.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			continue
		var lock := float(body.get_meta(RETURNED, -1.0))
		if lock > RuneTrap.clock():
			continue
		body.set_meta(TOKEN, cast)
		body.linear_velocity = Vector3.ZERO
		m.rigid = body
		cast.close_hand(m, body.global_position)
		return true
	return false


func free_rigid(m: Dictionary, target: Vector3) -> void:
	var body := m.rigid as RigidBody3D
	m.erase("rigid")
	if not is_instance_valid(body) or not body.has_meta(TOKEN) or body.get_meta(TOKEN) != cast:
		return
	body.remove_meta(TOKEN)
	body.sleeping = false
	body.linear_velocity = Vector3.DOWN * 0.5
	if target.is_finite():
		var speed := minf(Tuning.f("combo.catcher.speed"), float(cast.budget) / maxf(body.mass, 0.01))
		body.linear_velocity = body.global_position.direction_to(target) * speed
		body.set_meta(RETURNED, RuneTrap.clock() + 1.0)
		cast.note("sent_prop", body.global_position)
