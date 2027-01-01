extends Node
## Frozen Lake. The arena owns the StaticBody3Ds and their drawing. A cell is
## the same (x,z) index in the collision tags, live events and reconnect data.
## Only the host listens to physical contacts and changes the state of matter.

signal changed(cell: Vector2i, frozen: bool)

var _court: Courtyard
var _lake: Variant                  # the same, where it is a lake that can be torn open (FrozenLake.tear)
var _bounds: Rect2
var _pitch: float
var _size: Vector2i
var _y: float
var _locked := {}
var _water := {}
var _replica := false
var _waves := []
var _clock := 0.0
var _next_soak := {}
var _wet_boots := {}


func bind(c: Courtyard, bounds: Rect2, pitch: float, surface_y := 0.0, locked: Array = []) -> void:
	_court = c
	_lake = c if c.has_method("in_hole") else null
	_bounds = bounds
	_pitch = pitch
	_size = Vector2i((bounds.size / pitch).round())
	_y = surface_y
	for cell in locked:
		_locked[cell] = true
	if c.solid != null:
		c.solid.contacted.connect(_on_piece)
	# DuelMatch normally attaches the executor after the arena is ready.
	c.child_entered_tree.connect(_watch)
	_watch(c.get_node_or_null("DuelSpells"))


func _watch(child: Node) -> void:
	if child is DuelSpells and not child.released.is_connected(_on_cast):
		child.released.connect(_on_cast)


func cell_at(point: Vector3) -> Vector2i:
	var q := (Vector2(point.x, point.z) - _bounds.position) / _pitch
	# A shot precisely on a seam must resolve the same way from either side.
	return Vector2i(roundi(q.x) if is_equal_approx(q.x, roundf(q.x)) else floori(q.x),
		roundi(q.y) if is_equal_approx(q.y, roundf(q.y)) else floori(q.y))


func _centre(cell: Vector2i) -> Vector3:
	var p := _bounds.position + (Vector2(cell) + Vector2.ONE * 0.5) * _pitch
	return Vector3(p.x, _y, p.y)


func valid_cell(cell: Vector2i) -> bool:
	return Rect2i(Vector2i.ZERO, _size).has_point(cell) and not _locked.has(cell)


func frozen(cell: Vector2i) -> bool:
	return not _water.has(cell)


func snapshot() -> Array:
	return _water.keys()


func melt(cell: Vector2i) -> bool:
	return not _replica and _change(cell, false)


func freeze(cell: Vector2i) -> bool:
	return not _replica and _change(cell, true)


func set_replica() -> void:
	_replica = true
	_waves.clear()


func apply_cell(cell: Vector2i, is_frozen: bool) -> bool:
	return _replica and _change(cell, is_frozen)


func _change(cell: Vector2i, is_frozen: bool) -> bool:
	if not valid_cell(cell) or frozen(cell) == is_frozen:
		return false
	if is_frozen:
		_water.erase(cell)
	else:
		_water[cell] = true
	changed.emit(cell, is_frozen)
	if _court.sound != null:
		_court.sound.play("ward.crack" if is_frozen else "world.column_crack", _centre(cell), "LakeIce")
	return true


## Use the resolved heat (including inversion) rather than the colour of a
## cast. Thaw mixtures vent their heat into melting, not into body damage.
static func _heat(base: float, mix: Variant) -> float:
	if is_instance_valid(mix):
		return 1.0 if mix.kind in ["thaw_splash", "thaw_runoff"] else float(mix.heat)
	return base


func _on_piece(p: SolidPieces.Piece, info: Dictionary) -> void:
	if _replica or not info.first or p.form not in ["bolt", "burst"]:
		return
	var heat := _heat(p.heat, p.get_meta("mix") if p.has_meta("mix") else null)
	if not is_zero_approx(heat) and info.has("collider"):
		_hit(info.collider, info.at, info.dir, heat, p.prev)


func _hit(col: Object, at: Vector3, dir: Vector3, heat: float, from: Vector3) -> void:
	if not is_instance_valid(col):
		return
	var plate := col.has_meta("lake_ice_cell")
	if not plate and col != _court.floor_body:
		return
	if plate and not valid_cell(col.get_meta("lake_ice_cell")):
		return
	# A swept bolt has width. At a grazing angle its rim can touch the
	# preceding tile. Prefer the centre line within one tile of that real
	# contact, including a shot aimed through a narrow gap at its far lip.
	if dir.y < 0.0 and from.y >= _y:
		var on_sheet := from + dir * ((_y - from.y) / dir.y)
		if Vector2(on_sheet.x - at.x, on_sheet.z - at.z).length() <= _pitch:
			var aimed := cell_at(on_sheet)
			if heat < 0.0 and not frozen(aimed):
				freeze(aimed)
				return
			if heat > 0.0 and plate and valid_cell(aimed):
				melt(aimed)
				return
	# A low shot through an opening can hit the far lip or the lake bed a
	# cell away. Freeze the opening through which the shot entered.
	if heat < 0.0:
		if dir.y < 0.0 and at.y < _y:
			var entry := cell_at(at + dir * ((_y - at.y) / dir.y))
			if not frozen(entry):
				freeze(entry)
				return
		freeze(cell_at(at))
	elif plate:
		melt(col.get_meta("lake_ice_cell"))


func _on_cast(ev: CastEvent, effects: Array) -> void:
	if _replica or ev.spec.backfire:
		return
	for fx: SpellFx in effects:
		if not is_instance_valid(fx) or fx.draw_only or fx.form not in ["beam", "nova", "burst"]:
			continue
		var heat := fx.cast_heat if is_finite(fx.cast_heat) else float(Grammar.element(fx.school).get("heat", 0.0))
		heat = _heat(heat, fx.get_meta("mixed_cast") if fx.has_meta("mixed_cast") else null)
		if is_zero_approx(heat):
			continue
		if fx is BeamFx:
			# Preserve the ordinary beam contact window (damage, walls, wards).
			fx.on_impact = _on_beam.bind(fx.on_impact, heat)
		elif fx is NovaFx or fx.form == "burst":
			_waves.append({"fx": fx, "heat": heat, "last": -1.0})


func _on_beam(fx: BeamFx, at: Vector3, n: Vector3, impulse: float, original: Callable, heat: float) -> void:
	if original.is_valid():
		original.call(fx, at, n, impulse)
	if not _replica:
		_hit(fx.contact.get("collider"), at, fx.beam_dir, heat, at)


## For an expanding ring or non-solid cone, visit each crossed cell once,
## testing both the actual front and intervening cover. Solid shards already
## report their own contacts through SolidPieces.
func _wave_done(w: Dictionary) -> bool:
	if not is_instance_valid(w.fx) or w.fx.done:
		return true
	var fx: SpellFx = w.fx
	var age := float(fx.f - fx.fire_f)
	if age < 0.0:
		return false
	var origin: Vector3
	var radius: float
	var limit := Tuning.f("lake.wave_radius_m")
	var lift := Tuning.f("lake.wave_clearance_m") * Vector3.UP
	if fx is NovaFx:
		origin = fx.origin + lift
		radius = NovaRing.radius_at(age, fx.r_max)
		limit = minf(limit, fx.r_max)
	else:
		if fx.burst == null or fx.burst.solid:
			return true
		origin = fx.burst.tip
		radius = BurstFx.front(age, fx.burst.P)
		limit = minf(limit, float(fx.burst.P.L))
	radius = minf(radius, limit)
	if radius <= float(w.last):
		return radius >= limit
	var offset := Vector3(radius, 0, radius)
	var lo := cell_at(origin - offset).max(Vector2i.ZERO)
	var hi := cell_at(origin + offset).min(_size - Vector2i.ONE)
	for z in range(lo.y, hi.y + 1):
		for x in range(lo.x, hi.x + 1):
			var cell := Vector2i(x, z)
			if not valid_cell(cell) or frozen(cell) == (w.heat < 0.0):
				continue
			var to := _centre(cell) + lift
			var v := to - origin
			# BurstFx fans out in the horizontal plane from the wand.
			v.y = 0.0
			var d := v.length()
			if d > radius or d <= float(w.last):
				continue
			if fx.burst != null and v.normalized().dot(-fx.burst.basis.z) < cos(float(fx.burst.P.half)):
				continue
			var ray := PhysicsRayQueryParameters3D.create(origin, to, VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE)
			if is_zero_approx(d) or _court.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
				_change(cell, w.heat < 0.0)
	w.last = radius
	return radius >= limit


func _physics_process(dt: float) -> void:
	if _court == null:
		return
	for i in range(_waves.size() - 1, -1, -1):
		if _wave_done(_waves[i]):
			_waves.remove_at(i)
	_clock += dt
	if not _wet_boots.is_empty():
		_dry_replica_boots(dt)
	var torn: bool = _lake != null and not _lake._holes.is_empty()     # (holes that no plate of ours tells of: map things)
	if _water.is_empty() and not torn:
		return
	var level := _y + Tuning.f("lake.water_y_m")
	for wizard: Wizard in _court.wizards:
		if not is_instance_valid(wizard) or not is_instance_valid(wizard.f):
			continue
		for shin: VoxelPart in RuneTrap.shins_of(wizard.f):
			var foot := shin.to_global(Vector3.DOWN * shin.half_ext.y)
			if foot.y > level or (frozen(cell_at(foot)) and not (torn and _lake.in_hole(foot))):
				continue
			var id := shin.get_instance_id()
			if _clock < float(_next_soak.get(id, 0.0)):
				continue
			_next_soak[id] = _clock + Tuning.f("lake.soak_interval_s")
			# Matter handles dousing, drying and electrical conduction. The
			# client follows replicated shins and draws soaked clothing only.
			if not _replica and _court.matter != null:
				_court.matter.wet_part(shin, 1.0)
			if _court.cloth != null:
				ClothLayer.soak(wizard.f, shin, foot, 1.0)
				if _replica:
					_wet_boots[id] = ClothLayer.surface(shin, false)


## DuelPose disables the guest's combat simulation, including cloth ticks.
## Fade the guest's wet texels at the ordinary rate, without simulating fire.
func _dry_replica_boots(dt: float) -> void:
	var step := 1.0 / Tuning.f("cloth.tick_hz")
	for id in _wet_boots.keys():
		var boot: ClothSurface = _wet_boots[id]
		if boot == null or not boot.live() or not boot.damp:
			_wet_boots.erase(id)
			continue
		boot.tick_phase += dt
		if boot.tick_phase >= step and boot.fronts.is_empty():
			boot.tick_phase -= step
			_court.cloth._tick(boot, step)
