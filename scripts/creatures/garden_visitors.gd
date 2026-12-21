extends Node3D
## Two greenhouse visitors. Only CreatureDirector's optional practice room
## creates these. The director owns time and CreatureSpells owns cast travel.
const Art := preload("res://scripts/creatures/garden_visitor_art.gd")
const Push := preload("res://scripts/duel/party_rules.gd")
const COVER := VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE | SpellLayers.LAYER_SPELL
const PEA_TELL := 1.05
const KITE_TELL := 1.45
const LEAP := 0.65
const SPORES := 0.75

class Visitor:
	var pea: bool
	var label: String
	var pos: Vector3
	var origin: Vector3
	var goal: Vector3
	var axis: Vector3
	var phase := "rest"
	var left: float
	var hp: float
	var maximum: float
	var radius: float
	var pain := 0.0
	var art: Node3D
	var struck := false

	func _init(is_pea: bool, at: Vector3) -> void:
		pea = is_pea
		label = "Spring Pea" if pea else "Spore Kite"
		radius = 0.47 if pea else 0.61
		maximum = 3.2 if pea else 3.8
		hp = maximum
		pos = at
		goal = at
		origin = at
		axis = Vector3.LEFT
		left = 2.0 if pea else 4.7

var actors: Array[Visitor] = []
var _d
var _elapsed := 0.0
var _safe := 0.0
var _sphere := SphereShape3D.new()


func start(d) -> void:
	_d = d
	var foot: Vector3 = _d.yard.spawns[0].position
	actors.append(Visitor.new(true, foot + Vector3(5.5, 0.52, -1.0)))
	actors.append(Visitor.new(false, foot + Vector3(7.4, 1.91, 1.34)))
	if not _d.yard.headless:
		for a in actors:
			a.art = Art.new()
			add_child(a.art)
			a.art.build(a.pea)
			a.art.pose(a, 0.0, 0.0)
			a.art.reset_physics_interpolation()


func alive_count() -> int:
	var count := 0
	for a in actors:
		if a.hp > 0:
			count += 1
	return count


func hud_hint() -> String:
	for a in actors:
		if a.phase in ["tell", "attack"]:
			return "Sidestep the leap!" if a.pea else "Dodge the spores!"
	if not actors.is_empty() and actors[0].hp > 0:
		return "Water stops a Spring Pea mid-leap."
	return "Use Air when the Spore Kite inhales."


func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z)


func _clear(p: Vector3, end: Vector3) -> bool:
	if p.is_equal_approx(end):
		return true
	var q := PhysicsRayQueryParameters3D.create(p, end, COVER)
	q.collide_with_areas = true
	q.hit_from_inside = true
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


## Limit hops to the near side of cover, even if the player built it in flight.
func _room(p: Vector3, travel: Vector3, radius: float) -> float:
	if travel.is_zero_approx():
		return 1.0
	_sphere.radius = radius
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _sphere
	q.transform = Transform3D(Basis.IDENTITY, p)
	q.motion = travel
	q.collision_mask = COVER
	q.collide_with_areas = true
	return get_world_3d().direct_space_state.cast_motion(q)[0]


func tick(dt: float) -> void:
	_elapsed += dt
	_safe -= dt
	var player: Vector3 = _d.player()
	for a in actors:
		if a.hp <= 0:
			continue
		a.left = maxf(0, a.left - dt)
		a.pain = maxf(0, a.pain - dt)
		var progress := 0.0
		match a.phase:
			"rest":
				var diff := _flat(player - a.pos)
				if diff.length() > 0.01:
					a.axis = diff.normalized()
				if a.pea:
					a.pos.y = 0.52 + 0.15 * absf(sin(_elapsed * 4.0))
				else:
					var drift := a.axis * clampf(diff.length() - 5.7, -1.6, 2.5)
					drift += a.axis.cross(Vector3.UP) * sin(_elapsed * 1.4)
					drift.y = (1.93 + sin(_elapsed * 3) * 0.22 - a.pos.y) * 3
					a.pos += drift * dt * _room(a.pos, drift * dt, a.radius)
				if a.left <= 0:
					a.origin = a.pos
					a.goal = a.pos + diff.limit_length(7.6 if a.pea else 10.0)
					a.goal.y = 0.52 if a.pea else player.y
					a.phase = "tell"
					a.left = PEA_TELL if a.pea else KITE_TELL
			"tell":
				progress = 1.0 - a.left / (PEA_TELL if a.pea else KITE_TELL)
				if a.left <= 0:
					a.phase = "attack"
					a.left = LEAP if a.pea else SPORES
					a.struck = false
					progress = 0.0
			"attack":
				progress = 1.0 - a.left / (LEAP if a.pea else SPORES)
				if a.pea:
					var next := a.origin.lerp(a.goal, progress)
					next.y += sin(PI * progress) * 0.93
					var fraction := _room(a.pos, next - a.pos, a.radius)
					a.pos = a.pos.lerp(next, fraction)
					if fraction < 1.0:
						a.left = 0
					elif a.pos.distance_to(player) < 0.96:
						_hit(a, player)
				else:
					var wave := a.origin.lerp(a.goal, progress)
					if wave.distance_to(player) < 1.18:
						_hit(a, player)
				if a.left <= 0:
					a.phase = "recover"
					a.left = 1.05
			"recover", "stunned":
				# The pea springs back out of the wizard's feet so it stays
				# easy to aim at even if the player blocked at point blank.
				if a.pea and a.phase == "recover":
					var recoil := -a.axis * 2.1 * dt
					a.pos += recoil * _room(a.pos, recoil, a.radius)
					a.pos.y = 0.52 + 0.34 * sin(PI * a.left / 1.05)
				else:
					a.pos.y = move_toward(a.pos.y, 0.52 if a.pea else 0.81, dt * 3.5)
				if a.left <= 0:
					a.phase = "rest"
					a.left = 2.5 if a.pea else 2.6
		if a.art:
			a.art.pose(a, _elapsed, progress)


func _hit(a: Visitor, player: Vector3) -> void:
	if a.struck or _safe > 0 or not _clear(a.pos, player):
		return
	a.struck = true
	var source := a.origin if a.pea else a.pos
	# The normal trial hit path checks the direction of the Ward and pays
	# for a block. Only an unblocked hit can move the player's feet.
	if not _d.strike_at(source, "air", 0.46 if a.pea else 0.35):
		return
	_safe = 1.1
	var f: Fighter = _d.wizard.f
	if f.state != "stand" or f.jump_t > 0 or f.torso.freeze:
		return
	var dv := a.axis * 2.3 + Vector3.UP * 3.25 if a.pea else -a.axis * 4.4
	Push._push(f, dv)


## CreatureSpells compares the earliest contact against the world's sweep.
func raycast(start_at: Vector3, finish: Vector3, radius := 0.0) -> Dictionary:
	var v := finish - start_at
	var vv := v.length_squared()
	if vv < 1e-12:
		return {}
	var best := {}
	for a in actors:
		if a.hp <= 0:
			continue
		var offset := start_at - a.pos
		var b := v.dot(offset)
		var r := radius + a.radius
		var c := offset.length_squared() - r * r
		var disc := b * b - vv * c
		if disc < 0:
			continue
		var t := 0.0 if c <= 0 else (-b - sqrt(disc)) / vv
		if t < 0 or t > 1 or t >= float(best.get("fraction", 2.0)):
			continue
		var n := (offset + t * v).normalized()
		if n.is_zero_approx():
			n = -v.normalized()
		best = {"visitor": a, "collider": a.art if a.art != null else self, "fraction": t,
				"normal": n, "position": a.pos + n * a.radius}
	return best


func impact(a: Visitor, spec: SpellSpec, power: float, at: Vector3) -> void:
	if a.hp <= 0 or power <= 0:
		return
	var counter := ("water" if a.pea else "air") in [spec.subject, spec.payload]
	if counter and a.phase in ["tell", "attack"]:
		a.phase = "stunned"
		a.left = 1.8
		power *= 2.0
	a.hp = maxf(0, a.hp - power)
	a.pain = 0.18
	_d.flash(at, Caster.school_color(spec.subject), 0.28)
	if a.hp <= 0:
		a.phase = "gone"
		if a.art:
			a.art.hide()
		_d.flash(a.pos, Color("e2ff66") if a.pea else Color("73fbef"), 0.54)


func burst(tip: Vector3, aim: Vector3, spec: SpellSpec, angle: float, reach: float) -> Array:
	var contacts := []
	for a in actors:
		var dir := tip.direction_to(a.pos)
		var dist := tip.distance_to(a.pos)
		if a.hp <= 0 or dist - a.radius > reach:
			continue
		if dist > a.radius and dir.angle_to(aim) > angle + asin(a.radius / dist):
			continue
		var hit: Dictionary = _d.projectiles.raycast(tip, a.pos)
		if hit.get("visitor") != a:
			continue
		contacts.append({"at": hit.position, "surface": "body"})
		var falloff := float(_d.projectiles._cfg.burst_falloff)
		impact(a, spec, spec.power * (1 - falloff * tip.distance_to(hit.position) / maxf(0.01, reach)), hit.position)
	return contacts


func field_hit(field: Dictionary) -> bool:
	var fired := false
	var spec: SpellSpec = field.spec
	var center: Vector3 = field.center
	var axis: Vector3 = field.axis
	for a in actors:
		if a.hp <= 0:
			continue
		var diff := a.pos - center
		var power := spec.power * float(_d.projectiles._cfg.beam_power)
		match spec.form:
			"rune":
				if _flat(diff).length() > spec.radius_m + a.radius or diff.y - a.radius > 0.14:
					continue
				if not _clear(center + Vector3.UP * 0.1, a.pos):
					continue
				power = spec.power
				fired = true
			"raise":
				if _flat(diff).length() > float(field.fx.radius) + a.radius or diff.y - a.radius > float(field.fx.top_y):
					continue
			"wall":
				var seg: Vector3 = _d.projectiles.SEGMENT
				var side := diff.dot(Vector3.UP.cross(axis))
				if absf(diff.dot(axis)) > seg.z * 0.5 + a.radius or absf(side) > field.reach + a.radius or diff.y - a.radius > seg.y:
					continue
				if not field.panels.is_empty():
					var idx := clampi(floori((side + float(field.reach)) / seg.x), 0, field.panels.size() - 1)
					if not is_instance_valid(field.panels[idx]) or field.panels[idx].broken:
						continue
			_:
				if diff.length() > spec.radius_m + a.radius or not _clear(center, a.pos):
					continue
		impact(a, spec, power, a.pos - diff.normalized() * a.radius)
	return fired
