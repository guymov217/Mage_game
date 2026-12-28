extends Node
## Authoritative ground contacts. The ordinary stance motor still accepts
## movement and jump input. A slick changes how hard the legs can accelerate
## or brake, never the camera, position or the direction of the player's aim.
const Rules := preload("res://scripts/duel/party_rules.gd")
const SOLID := VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE

signal patch_started(kind: String, start: Vector3, end: Vector3, radius: float, life: float)

var duel: DuelMatch
var _cfg: Dictionary
var _patches: Array[Dictionary] = []
var _riders := {}
# Set only by a local school trial. A new floor masks the covered
# contact points of a slick, keeping the uncovered lane intact.
var floor_mask: Callable


func _ready() -> void:
	_cfg = Tuning.value("party.surf")
	# Resolve body blows, mixed control and party pulses before ground contact.
	process_physics_priority = 12


func _active() -> bool:
	return is_instance_valid(duel) and Rules._authority(duel) and duel.court == get_parent() \
		and not duel.opts.get("teams", false) and not duel.opts.get("coop", false) and not duel.opts.get("cup", false) \
		and not duel.decided and duel.phase in ["fight", "final_test"] and not duel.court.rules.over


func _live(f: Fighter) -> bool:
	return is_instance_valid(f) and f.alive and not f.untouchable and is_instance_valid(f.torso) \
		and not duel.is_out(f.slot) and duel.wizard(f.slot).f == f and not Rules.shielded(duel, f.slot)


func _ray(a: Vector3, b: Vector3) -> Dictionary:
	if a.is_equal_approx(b):
		return {}
	var ray := PhysicsRayQueryParameters3D.create(a, b, SOLID)
	ray.hit_from_inside = true
	return duel.court.get_world_3d().direct_space_state.intersect_ray(ray)


func land(school: String, payload: String, source: Fighter, target: Fighter, at: Vector3, direction: Vector3, strength: float) -> void:
	if not _active() or not _live(source) or _patches.size() >= int(_cfg.max_patches) \
			or not at.is_finite() or not direction.is_finite() or not is_finite(strength) or strength <= 0.0:
		return
	var kind := school
	if school == "water" and payload == "ice":
		kind = "ice"
	elif school == "ice" and payload == "water":
		kind = "frost_star"
	elif school not in ["water", "ice"] or payload != "":
		return
	var axis := Vector3(direction.x, 0.0, direction.z).normalized()
	if axis.is_zero_approx() and kind != "frost_star":
		return
	if target != null:
		if not _live(target):
			return
		at = target.torso.global_position
		at.y = target.ground_level
	var step := float(_cfg.step_m)
	# Ignore sides of furniture, raised platforms and hanging impacts.
	var bounds := duel.court._return_bounds()
	if absf(at.y) > step or not bounds.has_point(Vector2(at.x, at.z)):
		return
	var up := Vector3.UP * step
	var floor_hit := _ray(at + up, at - up * 2.0)
	if floor_hit.is_empty() or floor_hit.normal.y < 0.9 or absf(floor_hit.position.y) > step:
		return
	var start: Vector3 = floor_hit.position
	var end := start
	var radius := float(_cfg.lane_radius_m)
	var life := float(_cfg.water_s if kind == "water" else _cfg.ice_s)
	if kind == "frost_star":
		radius = float(_cfg.star_radius_m)
		life = float(_cfg.star_s)
	else:
		var length := float(_cfg.water_m if kind == "water" else _cfg.ice_m)
		if absf(axis.x) > 1e-6:
			length = minf(length, ((bounds.end.x if axis.x > 0.0 else bounds.position.x) - start.x) / axis.x)
		if absf(axis.z) > 1e-6:
			length = minf(length, ((bounds.end.y if axis.z > 0.0 else bounds.position.y) - start.z) / axis.z)
		var wall := _ray(start + up, start + up + axis * length)
		if not wall.is_empty():
			length = maxf(0.0, start.distance_to(wall.position - up) - step)
		end = start + axis * length
	var spent := {}
	# A direct victim already got the bolt's native push or frost. This
	# patch can still catch a second runner, or even the caster later.
	if target != null:
		spent[target.get_instance_id()] = true
	_patches.append({"kind": kind, "start": start, "end": end, "axis": axis, "radius": radius,
		"strength": clampf(strength, 0.0, 1.0), "expires": duel.clock + life, "spent": spent})
	patch_started.emit(kind, start, end, radius, life)


func _touches(p: Dictionary, feet: Array) -> bool:
	# Check visibility from the impact again on every contact. A wall raised
	# after the cast cuts off the current, including the disc's outer edge.
	var start: Vector3 = p.start
	var step := float(_cfg.step_m)
	for foot: Vector3 in feet:
		if absf(foot.y - start.y) > step:
			continue
		if floor_mask.is_valid() and floor_mask.call(foot):
			continue
		foot.y = start.y
		var near := start if start == p.end else Geometry3D.get_closest_point_to_segment(foot, start, p.end)
		if near.distance_to(foot) <= float(p.radius) and _ray(start + Vector3.UP * step, foot + Vector3.UP * step).is_empty():
			return true
	return false


func _standing(w: Wizard) -> bool:
	if is_instance_valid(w.f) and w.f.has_meta(&"stone_soles"):
		return false
	var f := w.f
	return _live(f) and f.state == "stand" and not f.torso.freeze and f.on_ground and not w.airborne() \
		and f.reel_t <= 0.0 and f.slow_timer <= 0.0 and not is_instance_valid(f.grabbed_by) \
		and not DuelDodge.passing(f) and not Knockback.guarded(f) and not RuneTrap.takes(f).has("step")


func _enter(f: Fighter, p: Dictionary) -> void:
	var v := Knockback.com_velocity(f)
	v.y = 0.0
	var water: bool = p.kind == "water"
	var axis: Vector3 = p.axis
	if not water and v.length() < float(_cfg.ice_entry_mps):
		return
	if Knockback.rune_ward_k(f) < 1.0 or (water and Knockback.ward_k(f, axis) < 1.0):
		return
	var duration := minf(float(_cfg.contact_s), float(p.expires) - duel.clock)
	if not RuneTrap.claim_control(f, duration):
		return
	var fid := f.get_instance_id()
	p.spent[fid] = true
	var grip := float(_cfg.water_grip if water else _cfg.ice_grip)
	f.mods.accel *= grip
	_riders[fid] = {"patch": p, "until": duel.clock + duration, "grip": grip}
	if water:
		# Top up forward speed once. Ice never supplies an impulse. Respect
		# the same per-body budget as all other hits in this physics step.
		var speed := float(_cfg.water_mps) * float(p.strength)
		var dv := Knockback._cap(f, axis * (speed - clampf(v.dot(axis), 0.0, speed)))
		for part: VoxelPart in f.parts:
			if is_instance_valid(part) and not part.severed and not part.missing and not part.freeze:
				part.apply_central_impulse(dv * part.mass)


func _release(id: int) -> void:
	var rider: Dictionary = _riders[id]
	var f := instance_from_id(id) as Fighter
	if is_instance_valid(f):
		# Remove only our factor, preserving any rune puddle on the floor.
		f.mods.accel /= float(rider.grip)
	_riders.erase(id)


func _physics_process(_dt: float) -> void:
	if _patches.is_empty():
		return
	if not _active():
		_clear()
		return
	for i in range(_patches.size() - 1, -1, -1):
		if duel.clock >= float(_patches[i].expires):
			_patches.remove_at(i)
	for id: int in _riders.keys():
		var rider: Dictionary = _riders[id]
		# A return in the open arena replaces the entire body, even though
		# the seat number stays the same. Never restore a modifier onto it.
		var f := instance_from_id(id) as Fighter
		if duel.clock >= float(rider.until) or not _live(f) or not _standing(duel.wizard(f.slot)) \
				or not _touches(rider.patch, RuneTrap.feet_of(f)):
			_release(id)
	for w: Wizard in duel.court.wizards:
		if not is_instance_valid(w) or not _standing(w):
			continue
		var fid := w.f.get_instance_id()
		if _riders.has(fid):
			continue
		var feet := RuneTrap.feet_of(w.f)
		for p: Dictionary in _patches:
			if not p.spent.has(fid) and _touches(p, feet):
				_enter(w.f, p)
				if _riders.has(fid):
					break


func _clear() -> void:
	for id: int in _riders.keys():
		_release(id)
	_patches.clear()


func _exit_tree() -> void:
	_clear()
