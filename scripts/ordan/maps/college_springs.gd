extends Node3D
## Flush floor jets. The Area3D describes the supply to other systems but
## never collides. The host wets the parts actually inside the spray.
const WORLD := VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE
var pads: Array[Vector3] = []
var radius: float
var height: float
var _court: Courtyard
var _duel: DuelMatch
var _replica := false
var _interval: float
var _next := {}
var _damp := {}


func setup(c: Courtyard, theme: String) -> void:
	_court = c
	_duel = c.get_parent() as DuelMatch
	_replica = _duel != null and _duel.opts.get("replica", false)
	set_physics_process(_duel != null)
	radius = Tuning.f("relics.spring_radius_m")
	height = Tuning.f("relics.spring_height_m")
	_interval = Tuning.f("lake.soak_interval_s")
	var seats := c.spawns.size()
	var offset := Tuning.arr("relics.spring_open_m" if c.open_arena else "relics.spring_duel_m")
	for marker: Marker3D in c.spawns:
		var radial := marker.position.normalized()
		var tangent := Vector3(-radial.z, 0.0, radial.x)
		var at := radial * float(offset[0]) + tangent * float(offset[1])
		if seats > 2 and not c.open_arena:
			var ring := float(Tuning.arr("relics.spring_ring_m")[seats - 3])
			var off: float = load("res://scripts/ordan/maps/map_things.gd").off_middle(theme, seats)
			if off > 0.0:
				ring = maxf(ring, off + radius + 0.6)      # (the map's special thing stands between the middle and one of them: not in its water)
			at = (radial * cos(PI / seats) + tangent * sin(PI / seats)) * ring
		pads.append(at)
		var supply := Area3D.new()
		supply.collision_layer = 0
		supply.collision_mask = 0
		supply.monitoring = false
		supply.monitorable = false
		supply.name = "Spring%d" % pads.size()
		add_child(supply)
		supply.add_to_group("water_source")
		supply.position = at + Vector3.UP * height * 0.5
		var cs := CollisionShape3D.new()
		cs.shape = HubKit.cyl(radius, height)
		supply.add_child(cs)
		if c.water == null:
			c.water = supply
	# Old builds must fail the existing layout barrier. No extra prop ids,
	# mutable water state or bytes on the frame stream.
	c.relics.layout.append(["springs", pads.duplicate(), radius, height, _interval])
	if not c.headless:
		var art: Variant = load("res://scripts/ordan/maps/spring_view.gd").new()
		add_child(art)
		art.dress(c, theme, pads, radius, height)


func safe(point: Vector3) -> bool:
	var clearance := radius + Tuning.f("open.return_margin_m")
	for at: Vector3 in pads:
		if point.distance_squared_to(at) < clearance * clearance:
			return false
	return true


func _physics_process(dt: float) -> void:
	if _replica and not _damp.is_empty():
		_dry(dt)
	if not is_instance_valid(_duel) or _duel.court != _court or _duel.phase not in ["fight", "final_test"]:
		return
	for slot in _court.wizards.size():
		var wizard := _duel.wizard(slot)
		if not is_instance_valid(wizard) or _duel.is_out(slot):
			continue
		var f := wizard.f
		if not is_instance_valid(f) or not f.alive or f.untouchable or not is_instance_valid(f.torso) or not f.torso.is_inside_tree():
			continue
		if _next.has(slot) and _next[slot].id == f.get_instance_id() and _duel.clock < _next[slot].until:
			continue
		var at := to_local(f.torso.global_position)
		for pad: Vector3 in pads:
			if _inside(at - pad):
				if _rinse(f, to_global(pad)):
					_next[slot] = {"id": f.get_instance_id(), "until": _duel.clock + _interval}
				break


func _inside(delta: Vector3) -> bool:
	return delta.y >= 0.0 and delta.y <= height and delta.x * delta.x + delta.z * delta.z <= radius * radius


func _rinse(f: Fighter, at: Vector3) -> bool:
	# Cover built over a jet stops the stream. Check from the floor,
	# not the player's viewpoint on the other side of a wall.
	var origin := at + Vector3.UP * Tuning.f("env.lane_y0_m")
	var space := get_world_3d().direct_space_state
	var rinsed := false
	for p: VoxelPart in f.parts:
		if not is_instance_valid(p) or p.severed or p.missing or not p.is_inside_tree():
			continue
		var point := p.global_position
		if not _inside(point - at):
			continue
		var query := PhysicsRayQueryParameters3D.create(origin, point, WORLD)
		query.hit_from_inside = true
		if not space.intersect_ray(query).is_empty():
			continue
		rinsed = true
		if not _replica:
			_court.matter.wet_part(p, 1.0)
		# Body wetness is per part. One visible patch on the robe per
		# refresh avoids flooding the cloth log with every limb and hat.
		if p == f.torso and _court.cloth != null:
			ClothLayer.soak(f, p, point, 1.0)
			if _replica:
				_damp[p.get_instance_id()] = ClothLayer.surface(p, false)
	return rinsed


## As on the lake, guest physics is frozen. Tick only the wet fabric on
## this guest's rendered bodies, without advancing any fire or Matter.
func _dry(dt: float) -> void:
	var period := 1.0 / Tuning.f("cloth.tick_hz")
	for id in _damp.keys():
		var surf: ClothSurface = _damp[id]
		if surf == null or not surf.live() or not surf.damp:
			_damp.erase(id)
			continue
		surf.tick_phase += dt
		if surf.tick_phase >= period and surf.fronts.is_empty():
			surf.tick_phase -= period
			_court.cloth._tick(surf, period)
