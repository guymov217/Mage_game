extends Courtyard
## A through-layer of individual floes. Changing a cell removes its collision
## and its rendered instance together, leaving the shallow, solid lake bed.
const Scenery = preload("res://scripts/ordan/maps/lake_shore.gd")
var ice: Variant
var bounds: Rect2
var pitch: float
var surface: MultiMesh
var plates := {}
var cargo: Array = []
var _slots := {}
var _thickness: float
var _pool: MultiMesh
var _banks: Node3D
var _torn := {}            # cell -> [the holes' own numbers, the body of what is left of it]
var _holes := {}           # a hole's number -> the frame of its middle (x, z along it) and its half size
const TORN := 4            # a plate is opened in quarters of its side


func build(headless_: bool) -> void:
	_stage_duel(headless_)
	name = "FrozenLake"
	var size := Vector2(Tuning.f("lake.width_m"), Tuning.f("lake.depth_m"))
	if open_arena:
		size = Vector2.ONE * Tuning.f("lake.open_side_m")
	elif group_size > 2:
		size = Vector2.ONE * Tuning.f("lake.group_side_%d_m" % group_size)
	bounds = Rect2(-0.5 * size, size)
	pitch = Tuning.f("lake.open_pitch_m" if open_arena else "lake.pitch_m")
	var bed := Tuning.f("lake.bed_y_m")
	_thickness = -bed
	floor_body = FloorLayer.build(self, bounds.grow(1.0), bed, false)
	structure = Structure.attach(self, not headless)
	var edge := {"x0": bounds.position.x, "x1": bounds.end.x, "z0": bounds.position.y,
		"z1": bounds.end.y, "floor_y": bed}
	ward = AcademyWard.build(self, edge, not headless)
	_water_source()
	_lake_cover()
	structure.finalize()
	_spawns()
	ice = load("res://scripts/ordan/maps/lake_ice.gd").new()
	ice.name = "LakeIce"
	add_child(ice)
	var fixed := _plates()
	ice.bind(self, bounds, pitch, 0.0, fixed)
	ice.changed.connect(_changed)
	cam = Camera3D.new()
	add_child(cam)
	cam.position = Vector3(-8.2, 4.5, 8.2)
	cam.look_at(Vector3(0, 0.8, 0))
	cam.current = true
	if not headless:
		_banks = Scenery.new()
		_banks.name = "Shore"
		add_child(_banks)
		_banks.call("dress", self, bounds)
	sound = SoundDirector.attach(self)


func _water_source() -> void:
	water = Area3D.new()
	water.name = "GlacialWater"
	water.add_to_group("water_source")
	water.collision_layer = 0
	water.collision_mask = 0
	var cs := CollisionShape3D.new()
	var h := Tuning.f("lake.water_y_m") - Tuning.f("lake.bed_y_m")
	cs.shape = _box(Vector3(bounds.size.x, h, bounds.size.y))
	cs.position.y = Tuning.f("lake.bed_y_m") + 0.5 * h
	water.add_child(cs)
	add_child(water)


## Every starting lane has a burnable screen on one side and low stone
## on the other. The inner beacons block adjacent crossfire. Leave the
## outer bank walkable, including behind each of the six trio spawns.
func _lake_radius() -> float:
	return Tuning.f("lake.open_spawn_m" if open_arena else "lake.spawn_%d_m" % group_size)


func party_spawns(count: int) -> void:
	super.party_spawns(count)
	for marker: Marker3D in spawns:
		marker.position = marker.position.normalized() * _lake_radius()


## Reject a thawed cell under either foot, including along cell seams.
## Check the authoritative cell state even before the physics broadphase
## catches up with a fire bolt from this very step.
func safe_return(point: Vector3) -> bool:
	if not super.safe_return(point):
		return false
	var pad := Vector3(1, 0, 1) * Tuning.f("open.return_margin_m")
	var lo: Vector2i = ice.cell_at(point - pad)
	var hi: Vector2i = ice.cell_at(point + pad)
	for z in range(lo.y, hi.y + 1):
		for x in range(lo.x, hi.x + 1):
			if not ice.frozen(Vector2i(x, z)) or _torn.has(Vector2i(x, z)):
				return false
	return true


func _group_cover() -> void:
	var r := _lake_radius()
	var a := deg_to_rad(Tuning.f("party.triangle_deg")) if group_size == 3 else 0.0
	for i in group_size:
		var angle := a + TAU * i / group_size
		var n := Vector3(cos(angle), 0, sin(angle))
		var tangent := Vector3(-n.z, 0, n.x)
		var lane := n * (r - Tuning.f("lake.cover_depth_m"))
		var yaw := atan2(n.x, n.z)
		add_wood_screen(lane + tangent * Tuning.f("lake.screen_offset_m"), yaw)
		var at := lane - tangent * Tuning.f("lake.wall_offset_m")
		var wall := Breakable.make(self, "ac_low_wall", "stone", at, yaw,
			_box(Vector3(3.1, 0.92, 0.6)), Vector3(0, 0.46, 0), [], {}, not headless, Tuning.f("cover.wall_hp_mul"))
		wall.name = "Windbreak"
		wall.solid_rubble = true
		low_walls.append(wall)
		_freight(at, n, tangent, yaw)
		var mid := angle + PI / group_size
		var radial := Vector3(cos(mid), 0, sin(mid))
		var bisector := r * cos(PI / group_size)
		var beacon := Breakable.make(self, "ac_column", "marble", radial * bisector, 0.0,
			_cyl(0.32, 4.5), Vector3(0, 2.25, 0), [], {}, not headless, Tuning.f("cover.column_hp_mul"))
		beacon.name = "Beacon"
		beacon.topples = true
		beacon.solid_rubble = true
		columns.append(beacon)
		# A radial wing behind the beacon hides a moving player on either side.
		var wing := bisector + (1.6 if group_size == 3 else -1.6)
		add_wood_screen(radial * wing, -mid)
		if open_arena:
			# Relay cover halfway to the centre. The open spokes remain
			# clear and either side of a screen leads to another lane.
			add_wood_screen(radial * (r * 0.5), atan2(radial.x, radial.z))
	for model in ["ac_column", "ac_low_wall"]:
		Breakable.warm(model, true)


## Shore supplies belong to the same replicated terrain as the screen.
## Keep the straight sprint lane and the retreat around the bank clear.
func _freight(wall: Vector3, n: Vector3, side: Vector3, yaw: float) -> void:
	var row := wall + n * Tuning.f("lake.cargo_back_m")
	var spread := Tuning.f("lake.cargo_pitch_m")
	var crate := Breakable.make(self, "hub_crate", "wood", row + side * spread, yaw + 0.09,
		_box(Vector3.ONE * 0.8), Vector3.UP * 0.4, [], {}, not headless)
	crate.name = "Tackle"
	var cask := Breakable.make(self, "hub_barrel", "wood", row, yaw, _cyl(0.34, 0.9),
		Vector3.UP * 0.45, [], {}, not headless)
	cask.name = "Cask"
	var brazier := Breakable.make(self, "hub_brazier", "stone", row - side * spread, yaw,
		_cyl(0.3, 1.05), Vector3.UP * 0.52, [], {}, not headless)
	brazier.name = "Coals"
	for prop: Breakable in [crate, cask, brazier]:
		prop.solid_rubble = true
		cargo.append(prop)
		Breakable.warm(prop.model, true)
	if not headless:
		var ember := Node3D.new()
		brazier.add_child(ember)
		var light := OmniLight3D.new()
		light.light_color = Color("ff993f")
		light.light_energy = Tuning.f("hub.brazier_energy")
		light.omni_range = 3.7
		light.position.y = 1.25
		ember.add_child(light)
		for j in [-1, 0, 1]:
			HubKit.flame(ember, Vector3(j * 0.105, 1.1 if j else 1.18, 0), 0.105, Color("ff9b35"))
		brazier.broke.connect(func(_b: Breakable): ember.hide())


func _lake_cover() -> void:
	if group_size > 2:
		_group_cover()
		return
	# A free central lane, paired shelter on alternating banks, four
	# toppleable posts and a short return route behind each parapet.
	for sign_x in [-1, 1]:
		for sign_z in [-1, 1]:
			var at := Vector3(2.5 * sign_x, 0.0, 4.5 * sign_z)
			var post := Breakable.make(self, "ac_column", "marble", at, 0.0, _cyl(0.32, 4.5),
				Vector3(0, 2.25, 0), [], {}, not headless, Tuning.f("cover.column_hp_mul"))
			post.name = "Beacon"
			post.topples = true
			post.solid_rubble = true
			columns.append(post)
		var at := Vector3(4.5 * sign_x, 0, -2.5 * sign_x)
		var cover := Breakable.make(self, "ac_low_wall", "stone", at, PI * 0.5,
			_box(Vector3(3.1, 0.92, 0.6)), Vector3(0, 0.46, 0), [], {}, not headless,
			Tuning.f("cover.wall_hp_mul"))
		cover.name = "Parapet"
		cover.solid_rubble = true
		low_walls.append(cover)
	for model in ["ac_column", "ac_low_wall"]:
		Breakable.warm(model, true)


func _cell_frame(cell: Vector2i) -> Transform3D:
	var centre := bounds.position + (Vector2(cell) + Vector2.ONE * 0.5) * pitch
	return Transform3D(Basis.IDENTITY, Vector3(centre.x, -_thickness * 0.5, centre.y))


func _sheet(shader: String, cells: int, height: float) -> MultiMesh:
	var mesh := BoxMesh.new()
	mesh.size = Vector3(pitch, height, pitch)
	var mat := ShaderMaterial.new()
	mat.shader = load(shader)
	mesh.material = mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = cells
	var instance := MultiMeshInstance3D.new()
	# A plate switches between its cell and a hidden slot below the map.
	# It must never interpolate across those 100 metres, even on rematch.
	instance.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	instance.multimesh = mm
	instance.layers |= Fx.GROUND_LAYER
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.custom_aabb = AABB(Vector3(bounds.position.x, -1.0, bounds.position.y), Vector3(bounds.size.x, 2.0, bounds.size.y))
	add_child(instance)
	return mm


func _plates() -> Array:
	var locked := []
	var count := Vector2i((bounds.size / pitch).round())
	if not headless:
		surface = _sheet("res://scripts/ordan/maps/lake_sheet.gdshader", count.x * count.y, _thickness)
		_pool = _sheet("res://scripts/ordan/maps/lake_pool.gdshader", count.x * count.y, 0.025)
	var shape := _box(Vector3(pitch, _thickness, pitch))
	for z in count.y:
		for x in count.x:
			var cell := Vector2i(x, z)
			var frame := _cell_frame(cell)
			var plate := StaticBody3D.new()
			plate.collision_layer = VoxelPart.LAYER_WORLD
			plate.collision_mask = 0
			plate.set_meta("lake_ice_cell", cell)
			var cs := CollisionShape3D.new()
			cs.shape = shape
			plate.add_child(cs)
			plate.transform = frame
			add_child(plate)
			plates[cell] = plate
			_slots[cell] = z * count.x + x
			if open_arena and _shore_footing(cell, count):
				locked.append(cell)
				_visual(cell, true)
				continue
			# Shore rock directly below the heavy footings and provisions.
			for b: Breakable in columns + low_walls + screens + cargo:
				var delta := b.transform.affine_inverse() * frame.origin
				if group_size > 2:
					var ext := Vector2(0.32, 0.32) if b.topples else (Vector2(1.2, 0.08) if b.kind == "wood" else Vector2(1.55, 0.3))
					if b in cargo:
						ext = Vector2(0.4, 0.4)
					if absf(delta.x) < ext.x + pitch * 0.4 and absf(delta.z) < ext.y + pitch * 0.4:
						locked.append(cell)
						break
					continue
				delta = frame.origin - b.position
				if absf(delta.x) < pitch * 0.5 and absf(delta.z) < (0.5 if b.topples else 1.55):
					locked.append(cell)
					break
			_visual(cell, true)
	return locked


## An ice patch at each corner and halfway down each bank leaves eight
## dry, widely separated pads even after every exposed floe has melted. In the open arena the pad of each bank lies on the free
## side of the starting line there: on the other one stands that seat's table (party_furnish.gd).
func _shore_footing(cell: Vector2i, count: Vector2i) -> bool:
	var edge_x := cell.x < 2 or cell.x >= count.x - 2
	var edge_z := cell.y < 2 or cell.y >= count.y - 2
	var middle := Vector2i(Vector2(count) * 0.5)
	var along := cell
	if open_arena and cell.x >= middle.x:
		along.y = count.y - 1 - cell.y
	if open_arena and cell.y < middle.y:
		along.x = count.x - 1 - cell.x
	return (edge_x and edge_z) or (edge_x and along.y in [middle.y, middle.y + 1]) \
		or (edge_z and along.x in [middle.x, middle.x + 1])


func _changed(cell: Vector2i, frozen: bool) -> void:
	var plate: StaticBody3D = plates[cell]
	plate.collision_layer = VoxelPart.LAYER_WORLD if frozen and not _torn.has(cell) else 0
	if _torn.has(cell):
		(_torn[cell][1] as StaticBody3D).collision_layer = VoxelPart.LAYER_WORLD if frozen else 0
	_visual(cell, frozen)


# ------------------------------------------------------------------ holes of any shape (the hanging block: maps/things/ice_block.gd)
# A slab that stands up out of the lake leaves its own hole, not whole plates: the plates under it keep what lies outside of it,
# as solid as before, and thaw and freeze as ever. Each machine opens the same ones by the thing's own row, so nothing of it goes
# over the wire. What is drawn is cut out by lake_sheet.gdshader (`tear`), the black water in it is the thing's.

## Opens the hole `id`: `frame` is its middle on the ice, `half` its half size along the frame's x and z.
func tear(id: int, frame: Transform3D, half: Vector2) -> void:
	if _holes.has(id):
		return
	_holes[id] = [frame.affine_inverse(), half]
	var far := Vector3(half.length(), 0, half.length())
	var lo := Vector2i(((Vector2(frame.origin.x - far.x, frame.origin.z - far.z) - bounds.position) / pitch).floor()).max(Vector2i.ZERO)
	var hi := Vector2i(((Vector2(frame.origin.x + far.x, frame.origin.z + far.z) - bounds.position) / pitch).floor())
	for z in range(lo.y, hi.y + 1):
		for x in range(lo.x, hi.x + 1):
			if plates.has(Vector2i(x, z)):
				_cut(Vector2i(x, z), id)


## Every hole is whole ice again.
func mend_holes() -> void:
	for cell: Vector2i in _torn:
		(_torn[cell][1] as StaticBody3D).queue_free()
		plates[cell].collision_layer = VoxelPart.LAYER_WORLD if ice.frozen(cell) else 0
	_torn.clear()
	_holes.clear()


func in_hole(at: Vector3) -> bool:
	for id: int in _holes:
		var p: Vector3 = (_holes[id][0] as Transform3D) * at
		if absf(p.x) < _holes[id][1].x and absf(p.z) < _holes[id][1].y:
			return true
	return false


func _cut(cell: Vector2i, id: int) -> void:
	var ids: Array = (_torn[cell][0] as Array).duplicate() if _torn.has(cell) else []
	ids.append(id)
	var frame := _cell_frame(cell)
	var step := pitch / TORN
	var open := 0
	var rows := []                                    # [from, to, row] of whole ice
	for z in TORN:
		var from := -1
		for x in TORN + 1:
			var wet := x == TORN
			if not wet:
				var at := frame.origin + Vector3((x + 0.5) * step - pitch * 0.5, 0, (z + 0.5) * step - pitch * 0.5)
				for k: int in ids:
					var p: Vector3 = (_holes[k][0] as Transform3D) * at
					wet = wet or (absf(p.x) < _holes[k][1].x and absf(p.z) < _holes[k][1].y)
				open += int(wet)
			if not wet and from < 0:
				from = x
			elif wet and from >= 0:
				rows.append([from, x, z])
				from = -1
	if open == 0:
		return
	if _torn.has(cell):
		(_torn[cell][1] as StaticBody3D).queue_free()
	var body := StaticBody3D.new()
	body.collision_layer = VoxelPart.LAYER_WORLD if ice.frozen(cell) else 0
	body.collision_mask = 0
	body.set_meta("lake_ice_cell", cell)
	for r: Array in rows:
		var cs := CollisionShape3D.new()
		cs.shape = _box(Vector3((r[1] - r[0]) * step, _thickness, step))
		cs.position = Vector3((r[0] + r[1]) * 0.5 * step - pitch * 0.5, 0, (r[2] + 0.5) * step - pitch * 0.5)
		body.add_child(cs)
	body.transform = frame
	add_child(body)
	plates[cell].collision_layer = 0
	_torn[cell] = [ids, body]


## The one material of the whole sheet.
func sheet() -> ShaderMaterial:
	return (surface.mesh as BoxMesh).material if surface != null else null


func _visual(cell: Vector2i, frozen: bool) -> void:
	if headless:
		return
	var frame := _cell_frame(cell)
	var hidden := Transform3D(Basis.IDENTITY, Vector3(0, -100.0, 0))
	surface.set_instance_transform(_slots[cell], frame if frozen else hidden)
	frame.origin.y = Tuning.f("lake.water_y_m") - 0.0125
	_pool.set_instance_transform(_slots[cell], hidden if frozen else frame)
