extends RefCounted
## Weight is balanced by a per-part impulse, as on the Levitation rune.
## Cancelling the cast stops that impulse immediately. No global gravity
## flag, collision layer or attachment can outlive the effect.
const Wall := preload("res://scripts/duel/party_throw.gd")
const Growth := preload("res://scripts/duel/pairs/growth.gd")
const UP := Vector3.UP


static func fixtures(court: Courtyard) -> Array:
	var out := []
	for lamp: OmniLight3D in court.find_children("*", "OmniLight3D", true, false):
		# The renderer's pooled lights move or disappear at lower FX
		# quality. Read the actual spell matter separately, never its pool.
		if String(lamp.name).begins_with("FxLight"):
			continue
		var p := lamp.get_parent()
		while p != null and p != court and not (p is Fighter or p is Wizard or p is VfxDirector):
			p = p.get_parent()
		if p == court:
			out.append(lamp)
	return out


static func _smoke(c: Node, a: Vector3, b: Vector3) -> bool:
	if is_instance_valid(Matter.current) and Matter.current.obscures(a, b):
		return true
	if c.home.obscures(a, b):
		return true
	if is_instance_valid(DuelSpells.current):
		for field in DuelSpells.current.get_children():
			if field.has_method(&"obscures") and field.obscures(a, b):
				return true
	return false


static func _blocked(c: Node, at: Vector3) -> bool:
	for area: Dictionary in c.dark:
		if (area.at as Vector3).distance_to(at) <= float(area.r) and c.sees(area.at, at):
			return true
	return _smoke(c, at, at + UP * 0.06)


static func _source(c: Node, m: Dictionary, at: Vector3, energy: float, r: float, what: String) -> void:
	if energy <= 0.0:
		return
	var delta: Vector3 = m.at - at
	var dist := delta.length()
	r = minf(float(c.cfg.range_m), r)
	if dist >= r or dist < 0.003 or not c.sees(at, m.at) or _smoke(c, at, m.at):
		return
	var k := energy * pow(1.0 - dist / r, 2.0) * float(c.cfg.push_per_lux)
	var axis := delta.slide(UP)
	if axis.length() < 0.008 or k < 0.04:
		return
	m.force += axis.normalized() * k
	if m.from.size() < 8:
		m.from.append({"dir": axis.normalized(), "k": k, "kind": what, "at": at})
	if not c.told.has(what):
		c.note(what, at)


static func _fires(c: Node, m: Dictionary) -> void:
	var r := float(c.cfg.range_m)
	var strength := float(c.cfg.flame_lux)
	if is_instance_valid(Matter.current):
		for fire: Dictionary in Matter.current.surface.fires.values():
			if is_instance_valid(fire.body) and not fire.body.broken and not fire.get("lightless",false):
				_source(c, m, fire.at, strength * 2.0, r, "flame")
	for body: Fighter in Growth.bodies():
		if not is_instance_valid(body) or not is_instance_valid(body.torso) or body.torso.global_position.distance_to(m.at) > r + 2.0:
			continue
		for p: VoxelPart in body.parts:
			if not is_instance_valid(p) or p.severed or p.missing:
				continue
			for spot: Dictionary in p.spots:
				if spot.kind == "fire" and spot.t > 0.0 and not spot.get("lightless",false):
					_source(c, m, Fire.spot_world(p, spot), strength, r, "flame")
		if body is Creature or not ClothLayer.on():
			continue
		for s: ClothSurface in ClothLayer.surfaces_of(body):
			if not s.live() or s.p.missing or s.p.severed:
				continue
			for front: Dictionary in s.fronts:
				if float(front.t_left) > 0.0 and not front.get("lightless",false):
					var node: Node3D = s.mi if s.hat != null else s.p
					if is_instance_valid(node):
						_source(c, m, node.to_global(front.c), strength, r, "flame")


static func _sources(c: Node, m: Dictionary) -> void:
	m.from.clear()
	m.force = Vector3.ZERO
	m.shade = _blocked(c, m.at)
	if m.shade:
		if not c.told.has("sheltered"):
			c.note("sheltered", m.at)
		return
	for lamp in c.lamps:
		if is_instance_valid(lamp) and lamp.is_visible_in_tree() and not lamp.light_negative:
			_source(c, m, lamp.global_position, lamp.light_energy, lamp.omni_range, "lamp")
	_fires(c, m)
	# The needle is directional. It keeps steering a held ray on contact.
	if m.f == c.source and c.spec.form == "imbue":
		# Imbue leaves instantly, without the charged-shot aim callback.
		var hand: Caster = c.home.room.hand(c.ev.slot)
		var mark: Vector3 = hand.crosshair_point() if is_instance_valid(hand) and hand.wizard == c.ev.caster else c.ev.lock_point
		var dir: Vector3 = c.ev.caster.tip().direction_to(mark).slide(UP).normalized()
		m.dir = dir
		m.force += dir * float(c.cfg.beam_lux) * float(c.cfg.push_per_lux)
	elif c.age < float(m.ray_until) and c.spec.form != "rune":
		var k := float(c.cfg.beam_lux) if c.spec.form == "beam" else float(c.cfg.ray_lux)
		m.force += (m.dir as Vector3).slide(UP).normalized() * k * float(c.cfg.push_per_lux)
	for other: Node in c.home._alive():
		if other.retired or other.spec.subject != "light":
			continue
		if other.has_method(&"shine_on"):
			other.shine_on(c, m)
		elif other.has_method(&"glows"):
			for glow: Dictionary in other.glows():
				_source(c, m, glow.at, float(glow.e), float(glow.r), "spell_light")
	for p: SolidPieces.Piece in c.court.solid.live():
		if p.school == "light" and p.in_flight():
			_source(c, m, p.pos, float(c.cfg.ray_lux), float(c.cfg.range_m), "spell_light")
	m.force = (m.force as Vector3).limit_length(float(c.cfg.accel_mps2)) * float(m.scale)


## Light from a bank, flying sparks or a raised sun can push a body made
## weightless by a different cast. It never buys a second control.
static func field(owner: Node, c: Node, m: Dictionary) -> void:
	var r := float(owner.cfg.range_m)
	for point: Dictionary in owner.lights:
		_source(c, m, point.at, float(owner.cfg.burst_lux), r, "spell_light")
	if owner.sun.is_finite():
		_source(c, m, owner.sun, float(owner.cfg.hover_lux), r, "spell_light")
	for base: Vector3 in owner.posts:
		_source(c, m, base + UP * 1.16, 1.25, float(owner.cfg.wall_m) * 2.7, "spell_light")


static func _slam(c: Node, m: Dictionary, f: Fighter) -> bool:
	if (m.last as Vector3).length() < 2.4:
		return false
	var hit := Wall.contact(f, m.last)
	if hit.is_empty():
		return false
	var part: VoxelPart = c.brushes(f, hit.at, 0.43)
	if part == null:
		return false
	var scale := minf(1.0, pow(float(hit.speed) / float(c.cfg.slam_mps), 2.0))
	var h: HitEvent = c.blow(f, part, hit.at, hit.normal, float(c.budget) * float(c.cfg.slam_k) * scale, "levitation", "blunt")
	if h == null:
		return false
	h.set_meta(&"bone_safe", true)
	c.note("slam", float(hit.speed))
	c.cue("impact_stone", hit.at)
	c.splash(hit.at, hit.normal, 14, 2.77, 0.058, [Color("fffbe0"), Color("bd8eff")], 0.73)
	return true


static func step(c: Node, m: Dictionary, dt: float) -> bool:
	if not is_instance_valid(m.f) or not c.home.can_hit(m.f) or c.age >= float(m.ends):
		return false
	var f: Fighter = m.f
	if (not f is Creature and f.state != "stand") or c.home.room.yields(f) <= 0.0:
		return false
	m.at = f.torso.global_position
	if _slam(c, m, f):
		return false
	if (m.at - m.start as Vector3).slide(UP).length() >= float(c.cfg.drift_m):
		c.note("limit", m.at)
		return false
	m.last = f.torso.linear_velocity
	if c.age >= float(m.sample):
		m.sample = c.age + float(c.cfg.check_s)
		_sources(c, m)
	var speed := float(c.cfg.drift_mps) * float(m.scale)
	var desired := ((m.vel as Vector3) + (m.force as Vector3) * dt).limit_length(speed)
	if m.shade:
		desired = desired.move_toward(Vector3.ZERO, float(c.cfg.accel_mps2) * dt)
	m.vel = desired
	var dv := (desired - f.torso.linear_velocity.slide(UP)).limit_length(float(c.cfg.accel_mps2) * dt)
	# A short rise and a hover. Hold the feet off the ground exactly as
	# the existing rune drive does. A creature's mount keeps its own motor.
	var y := float(m.start.y) + float(c.cfg.lift_m) * float(m.scale)
	var up := clampf((y - float(m.at.y)) * 4.6, -1.25, 2.33)
	var rate := minf(1.0, dt * Tuning.f("rune.drive_hz"))
	if not f is Creature:
		f.jump_t = maxf(f.jump_t, dt * 3.0)
	for p: VoxelPart in f.parts:
		if not is_instance_valid(p) or p.severed or p.missing or p.freeze:
			continue
		var lift := (up - p.linear_velocity.y) * rate + f.gravity * p.gravity_scale * dt
		p.apply_central_impulse((dv + UP * lift) * p.mass)
	return true
