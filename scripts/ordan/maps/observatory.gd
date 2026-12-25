extends Courtyard
## The chapter-three teaching roof. The outer Ward catches stray missiles
## beyond the roof, never a student pushed off it. CreatureDirector checks
## the same drop below the floor as the other trial rooms.
const SLAB := "ms_slab_stone_200x20x200_v0"
const TILE := 2.0
const ROWS := 8
const SIDES := 128
var radius: float
var instruments: Array[Breakable] = []
var terrace: Node3D


func build(headless_: bool) -> void:
	trial_room = true
	_stage_duel(headless_)
	name = "Observatory"
	radius = float(Tuning.arr("relics.side_m")[0]) * 0.5
	structure = Structure.attach(self, not headless)
	_roof()
	var bound := radius + Tuning.f("court.wall_h_m")
	ward = AcademyWard.build(self, {"x0": -bound, "x1": bound, "z0": -bound, "z1": bound,
		"floor_y": -2.0*Tuning.f("duel.ring_out_below_m")}, not headless)
	ward.wizards = wizards
	_spawns()
	_cover()
	_stations()
	structure.finalize()
	cam = Camera3D.new()
	cam.name = "RoofOverview"
	add_child(cam)
	cam.position = Vector3(-10,5.3,7)
	cam.look_at(Vector3(1,1.9,0))
	cam.current = true
	if not headless:
		terrace = preload("res://scripts/ordan/maps/observatory_sky.gd").new()
		terrace.name = "CelestialInstruments"
		add_child(terrace)
		terrace.call("compose",self,radius)
	sound = SoundDirector.attach(self)


func safe_return(point: Vector3) -> bool:
	return point.length() < radius - Tuning.f("open.return_margin_m") and super.safe_return(point)


func _return_bounds() -> Rect2:
	return Rect2(-Vector2.ONE*radius,Vector2.ONE*radius*2.0)


## The metal border goes from the square field of breakable slabs to the
## circular lip. Collision and art use the very same triangles. There is no
## spare square plane at the corners to catch a falling wizard.
func _border() -> ArrayMesh:
	var span := TILE * ROWS * 0.5
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_normal(Vector3.UP)
	for i in SIDES:
		var a := Vector3.RIGHT.rotated(Vector3.UP,TAU*i/SIDES)
		var b := Vector3.RIGHT.rotated(Vector3.UP,TAU*((i+1)%SIDES)/SIDES)
		var p := a * (span / maxf(absf(a.x),absf(a.z)))
		var q := b * (span / maxf(absf(b.x),absf(b.z)))
		for v: Vector3 in [p,b*radius,a*radius,p,q,b*radius]:
			surface.add_vertex(v)
	return surface.commit()


func _roof() -> void:
	var depth := Tuning.f("floor.tile_t_m")
	var base := FloorLayer.new()
	base.name = "RoofCore"
	base.top_y = -depth
	base.collision_layer = VoxelPart.LAYER_WORLD
	base.collision_mask = 0
	add_child(base)
	floor_body = base
	var stone := CollisionShape3D.new()
	stone.shape = _cyl(radius,1.0)
	stone.position.y = -depth-0.5
	base.add_child(stone)
	var border := _border()
	var edge := CollisionShape3D.new()
	edge.name = "Rim"
	edge.shape = border.create_trimesh_shape()
	base.add_child(edge)
	var tile := Vector3(TILE,depth,TILE)
	var paving := BoxMesh.new()
	paving.size = tile
	if not headless:
		var mosaic := ShaderMaterial.new()
		mosaic.shader = preload("res://scripts/ordan/maps/observatory_floor.gdshader")
		mosaic.set_shader_parameter("radius",radius)
		paving.material = mosaic
		border.surface_set_material(0,mosaic)
		_surface(base,border)
		var bed := CylinderMesh.new()
		bed.top_radius = radius
		bed.bottom_radius = radius
		bed.height = 1.0
		bed.radial_segments = SIDES
		var basalt := StandardMaterial3D.new()
		basalt.albedo_color = Color("273043")
		basalt.roughness = 1.0
		bed.material = basalt
		_surface(base,bed).position.y = stone.position.y
	var ids_of_tiles := []
	var ground := PackedInt32Array()
	var volume := TILE*TILE*depth
	var hp := clampf(volume/Tuning.f("masonry.hp_ref_m3"),Tuning.f("masonry.hp_scale_min"),Tuning.f("masonry.hp_scale_max"))
	Breakable.warm(SLAB,true)
	for x in ROWS:
		for z in ROWS:
			var p := Vector3(x+0.5-ROWS*0.5,0,z+0.5-ROWS*0.5)*TILE
			var b := Breakable.make(self,SLAB,"stone",p-Vector3.UP*depth*0.5,0,_box(tile),Vector3.ZERO,[],{},false,hp)
			b.solid_rubble = true
			b.masonry = true
			b.family = "tile"
			b.litres_total = 1000.0*volume
			b.local_box = AABB(-tile*0.5,tile)
			b.set_meta("tag","floor")
			ids_of_tiles.append(structure.register(b,ground,1,-1,true,ground,ground,b.family))
			if not headless:
				b.visual = _surface(b,paving)
	asset = {"ids":ids_of_tiles,"elements":{"floor":range(ids_of_tiles.size())}}


func _surface(body: Node3D, mesh: Mesh) -> MeshInstance3D:
	var view := MeshInstance3D.new()
	view.mesh = mesh
	view.layers |= Fx.GROUND_LAYER
	body.add_child(view)
	return view


## The four existing toppling columns frame the lane. Fixed light positions
## are also built headlessly because Mirror Shard senses nearby braziers.
func _stations() -> void:
	for i in columns.size():
		var col: Breakable = columns[i]
		var beacon := OmniLight3D.new()
		beacon.name = "Brazier"
		beacon.light_color = Color("ffae52")
		beacon.light_energy = 3.7
		beacon.omni_range = 7.3
		beacon.position = Vector3.UP*4.85
		col.add_child(beacon)
		col.broke.connect(func(_prop: Breakable): beacon.queue_free(), CONNECT_ONE_SHOT)
		beacon.add_to_group("lights")
	for side: float in [-1.0,1.0]:
		for sign_x: float in [-1.0,1.0]:
			var p := Vector3(sign_x*7.45,0,side*6.65)
			var yaw := side*sign_x*0.68
			var wall := Breakable.make(self,"ac_low_wall","stone",p,yaw,
				_box(Vector3(3.1,0.92,0.6)),Vector3.UP*0.46,[],{},not headless,Tuning.f("cover.wall_hp_mul"))
			wall.name = "SurveyBench"
			wall.solid_rubble = true
			low_walls.append(wall)
		var globe := Breakable.make(self,"lib_globe","wood",Vector3(0,0,side*5.88),0,
			_box(Vector3(0.8,0.95,0.8)),Vector3.UP*0.475,[],{},not headless,Tuning.f("lib.prop_hp_mul"))
		globe.solid_rubble = true
		instruments.append(globe)
		var focus := OmniLight3D.new()
		focus.name = "LensLamp"
		focus.position = Vector3.UP*1.02
		focus.light_color = Color("94d8ff")
		focus.light_energy = 1.63
		focus.omni_range = 5.4
		globe.add_child(focus)
		focus.add_to_group("lights")
		globe.broke.connect(func(_prop: Breakable): focus.queue_free(), CONNECT_ONE_SHOT)
	for model in ["lib_globe","ac_low_wall"]:
		Breakable.warm(model,true)
