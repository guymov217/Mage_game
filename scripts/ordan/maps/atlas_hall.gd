extends Courtyard
## Chapter four, the vault of the Atlas of Rune Floors. Face +X down a
## twelve metre reading lane. Everything between the wards is physical
## except the loose paper in the draught above the outer shelves.
const Kit := preload("res://scripts/ordan/maps/garden_views.gd")
const CELL := 2.0
const COLS := 12
const ROWS := 10
const HALF_X := COLS*CELL*0.5
const HALF_Z := ROWS*CELL*0.5
const SLAB := "ms_slab_stone_200x20x200_v0"
const U := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK
const OAK := Color("754639")
const WALNUT := Color("422433")
const INK := Color("211f36")
const BLUE := Color("334666")
const GOLD := Color("e5aa5f")
const LIT := Color("ffd087")
const IVORY := Color("ffe6b6")
const BRASS := Kit.Surface.COPPER
const GLOW := Kit.Surface.LAMP
var _kit: Kit
var _loose: MultiMesh
var _age := 0.0


func build(headless_: bool) -> void:
	trial_room = true
	_stage_duel(headless_)
	name = "AtlasHall"
	structure = Structure.attach(self,not headless)
	_atlas_floor()
	ward = AcademyWard.build(self,{"x0":-HALF_X,"x1":HALF_X,"z0":-HALF_Z,"z1":HALF_Z,
			"floor_y":-Tuning.f("floor.tile_t_m")},not headless)
	ward.wizards = wizards
	_spawns()
	_furniture()
	structure.finalize()
	cam = Camera3D.new()
	cam.name = "VaultOverview"
	add_child(cam)
	cam.position = Vector3(-9.8,4.8,5.95)
	cam.look_at(Vector3(2.3,2.17,0))
	cam.current = true
	if not headless:
		_illuminate()
		_vault()
		_pages()
	set_process(not headless)
	sound = SoundDirector.attach(self)


## Individual star-chart slabs above continuous bedrock. As in the
## Observatory, the finish goes away with a broken tile, exposing a crater.
func _atlas_floor() -> void:
	var depth := Tuning.f("floor.tile_t_m")
	var extent := Vector2(HALF_X,HALF_Z)
	floor_body = FloorLayer.build(self,Rect2(-extent,extent*2),-depth,not headless)
	var tile := Vector3(CELL,depth,CELL)
	var mesh := BoxMesh.new()
	mesh.size = tile
	if not headless:
		_on_ground_layer(floor_body)
		var plate := ShaderMaterial.new()
		plate.shader = preload("res://scripts/ordan/maps/atlas_hall_floor.gdshader")
		mesh.material = plate
	var ids_of_tiles := []
	var ground := PackedInt32Array()
	var volume := CELL*CELL*depth
	var hp := clampf(volume/Tuning.f("masonry.hp_ref_m3"),Tuning.f("masonry.hp_scale_min"),Tuning.f("masonry.hp_scale_max"))
	Breakable.warm(SLAB,true)
	for x in COLS:
		for z in ROWS:
			var p := Vector3(x+0.5-COLS*0.5,0,z+0.5-ROWS*0.5)*CELL-U*depth*0.5
			var b := Breakable.make(self,SLAB,"stone",p,0,_box(tile),Vector3.ZERO,[],{},false,hp)
			b.solid_rubble = true
			b.masonry = true
			b.family = "tile"
			b.litres_total = 1000.0*volume
			b.local_box = AABB(-tile*0.5,tile)
			b.set_meta("tag","floor")
			ids_of_tiles.append(structure.register(b,ground,1,-1,true,ground,ground,b.family))
			if not headless:
				var face := MeshInstance3D.new()
				face.mesh = mesh
				face.layers |= Fx.GROUND_LAYER
				b.add_child(face)
				b.visual = face
	asset = {"ids":ids_of_tiles,"elements":{"floor":range(ids_of_tiles.size())}}


func _furniture() -> void:
	for side: float in [-1.0,1.0]:
		for end: float in [-1.0,1.0]:
			var yaw := (PI if side>0 else 0.0) + side*end*0.26
			columns.append(_book_prop("lib_bookcase",Vector3(end*6.6,0,side*7.7),yaw,Vector3(2.4,2.7,0.6)))
		low_walls.append(_book_prop("lib_table",Vector3(0,0,side*7.7),side*PI*0.5,Vector3(1,1,2.8)))
	Breakable.warm("lib_bookcase",true)
	Breakable.warm("lib_table",true)


func _book_prop(model: String, p: Vector3, yaw: float, size: Vector3) -> Breakable:
	var item := Breakable.make(self,model,"wood",p,yaw,_box(size),U*size.y*0.5,[],{},not headless,Tuning.f("lib.cover_hp_mul"))
	item.add_to_group("flammable")
	item.set_meta("burn_mul",Tuning.f("lib.paper_burn_mul"))
	item.set_meta("material","paper")
	item.solid_rubble = true
	return item


func _illuminate() -> void:
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = INK
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("aeb6e7")
	e.ambient_light_energy = 0.43
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.tonemap_exposure = 0.83
	e.glow_enabled = true
	e.glow_intensity = 0.72
	e.glow_hdr_threshold = 1.22
	e.glow_bloom = 0.022
	e.fog_enabled = true
	e.fog_light_color = Color("302d52")
	e.fog_density = 0.004
	var world := WorldEnvironment.new()
	world.environment = e
	add_child(world)
	var key := DirectionalLight3D.new()
	key.name = "ReadingLight"
	key.light_color = Color("ffdbb5")
	key.light_energy = 0.68
	key.shadow_enabled = true
	key.directional_shadow_max_distance = 35
	key.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	add_child(key)
	key.look_at_from_position(Vector3(-5.3,11.8,5),Vector3.ZERO)
	var rim := DirectionalLight3D.new()
	rim.light_color = Color("b2c7ff")
	rim.light_energy = 0.41
	add_child(rim)
	rim.look_at_from_position(Vector3(8,4,-2.8),Vector3.ZERO)
	for side: float in [-1.0,1.0]:
		_lantern(Vector3(0,6.6,side*5),IVORY,3.6,9.7)
		_lantern(Vector3(side*9,4.15,0),Color("ffad61"),2.15,6.8)


func _lantern(where: Vector3, tint: Color, power: float, reach: float) -> void:
	var lamp := OmniLight3D.new()
	lamp.position = where
	lamp.light_color = tint
	lamp.light_energy = power
	lamp.light_specular = 0.2
	lamp.omni_range = reach
	add_child(lamp)


## Each wall is built facing inward (-Z in local space). The book stacks,
## arcades and windows are entirely beyond the spell ward. A texture of
## individual spines keeps thousands of tiny books to a handful of draws.
func _vault() -> void:
	_kit = Kit.new()
	_kit.name = "ScholarsGallery"
	add_child(_kit)
	for i in 4:
		var end := i%2==1
		var half := HALF_Z if end else HALF_X
		var basis_ := Basis(U,i*PI*0.5)
		_kit._frame = Transform3D(basis_,basis_*Z*(HALF_X if end else HALF_Z))
		_elevation(half,end)
		_kit._flush(i)
	_kit._frame = Transform3D.IDENTITY
	_ceiling()
	_kit._flush(4)


func _panel(p: Vector3,size: Vector2, shader: Shader) -> void:
	var panel := QuadMesh.new()
	panel.size = size
	var mat := ShaderMaterial.new()
	mat.shader = shader
	panel.material = mat
	var view := MeshInstance3D.new()
	view.mesh = panel
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_kit.add_child(view)
	view.transform = _kit._frame*Transform3D(Basis(U,PI),p)


func _elevation(half: float, end: bool) -> void:
	_kit._block(Vector3(0,9.65,1.49),Vector3(half*2+3,19.6,0.9),INK)
	_kit._block(Vector3(0,-0.13,0.77),Vector3(half*2+3,0.26,1.58),WALNUT)
	var bays := 5 if end else 6
	for i in bays:
		var x := -half+(i+0.5)*4.0
		if end and i==2:
			_entrance()
		else:
			_cabinet(x,0.0)
			if not end or absf(x)>4.1:
				_cabinet(x,4.85)
		if not end or absf(x)>4.1:
			_lancet(x)
	for i in bays+1:
		var x := -half+4*i
		if end and absf(x)<3.0:
			_kit._block(Vector3(x,2.21,0.37),Vector3(0.41,4.42,0.61),OAK)
			_kit._block(Vector3(x,2.21,0.071),Vector3(0.051,4.42,0.064),GOLD,BRASS)
		else:
			_pier(x)
		if (end and absf(x) in [2.0,6.0]) or (not end and absf(x)==4.0):
			_sconce(x,3.18)
	# Cantilevered mezzanine. Open access for the huge window above each door.
	for y: float in [0.19,4.57,9.46,14.8]:
		if end and y>8 and y<11:
			continue
		var w := 2.0*half
		_kit._block(Vector3(0,y,0.65),Vector3(w,0.31,1.21),WALNUT)
		_kit._block(Vector3(0,y+0.18,0.60),Vector3(w,0.085,1.17),GOLD,BRASS)
		_kit._block(Vector3(0,y-0.16,0.61),Vector3(w,0.057,1.16),GOLD,BRASS)
	for i in 4*bays:
		var x := -half+i+0.5
		for j in 3:
			_kit._block(Vector3(x+(j-1)*0.33,5.12,0.18),Vector3(0.055,0.78,0.055),OAK)
		_kit._block(Vector3(x,5.53,0.18),Vector3(1.0,0.082,0.13),GOLD,BRASS)
	if end:
		_rose()


func _cabinet(x: float, y: float) -> void:
	_panel(Vector3(x,y+2.36,0.86),Vector2(3.72,4.36),
			preload("res://scripts/ordan/maps/atlas_hall_stacks.gdshader"))
	for i in 10:
		var h := y+0.18+i*4.36/9.0
		_kit._block(Vector3(x,h,0.78),Vector3(3.76,0.064,0.44),OAK)
		if i%3==0:
			_kit._block(Vector3(x,h+0.018,0.554),Vector3(3.71,0.026,0.028),GOLD,BRASS)
	for i in [-1,1]:
		_kit._block(Vector3(x+0.64*i,y+2.4,0.7),Vector3(0.069,4.35,0.35),WALNUT)


func _pier(x: float) -> void:
	_kit._block(Vector3(x,7.48,0.65),Vector3(0.46,15.0,0.82),WALNUT)
	_kit._block(Vector3(x,7.48,0.21),Vector3(0.24,15.0,0.17),OAK)
	for i in [-1,1]:
		_kit._block(Vector3(x+0.126*i,7.44,0.12),Vector3(0.031,14.91,0.065),GOLD,BRASS)
	for y: float in [0.42,2.12,4.13,5.74,9.1,11.2,14.28]:
		_kit._block(Vector3(x,y,0.46),Vector3(0.64,0.22,0.82),OAK)
		_kit._block(Vector3(x,y+0.12,0.46),Vector3(0.67,0.06,0.84),GOLD,BRASS)
	for y: float in [4.29,9.15]:
		for k in [-1,1]:
			_kit._strut(Vector3(x,y-0.96,0.46),Vector3(x+0.94*k,y,0.46),0.17,OAK)
			_kit._strut(Vector3(x,y-0.72,0.35),Vector3(x+0.72*k,y,0.35),0.055,GOLD,BRASS)


func _sconce(x: float, y: float) -> void:
	var p := Vector3(x,y,0.31)
	_kit._block(p,Vector3(0.34,0.65,0.37),LIT,GLOW)
	for side: float in [-1.0,1.0]:
		_kit._block(p+U*0.36*side,Vector3(0.5,0.09,0.5),GOLD,BRASS)
		_kit._block(p+X*0.17*side-Z*0.18,Vector3(0.04,0.69,0.05),WALNUT)
		_kit._strut(p+U*side*0.37-X*0.23,p+U*side*0.66,0.059,GOLD,BRASS)
		_kit._strut(p+U*side*0.37+X*0.23,p+U*side*0.66,0.059,GOLD,BRASS)
	_lantern(_kit._frame*(p-Z*1.25),LIT,2.45,5.3)


func _entrance() -> void:
	_kit._door(0.86,BLUE,Color("f4bd74"))
	for i in 7:
		_kit._block(Vector3((i-3)*0.43,1.56,0.575),Vector3(0.05,2.83,0.076),WALNUT)


func _lancet(x: float) -> void:
	for j in [-1,1]:
		var p := Vector3(x+j*0.72,10.05,0.88)
		_kit._block(p+U*1.43,Vector3(1.08,2.86,0.12),Color("b07955"),GLOW)
		for i in 5:
			_kit._block(p+U*(2.93+i*0.14),Vector3(1.04-i*0.21,0.15,0.12),Color("dca766"),GLOW)
		for k in 4:
			_kit._block(p+U*(0.58+k*0.61),Vector3(1.16,0.052,0.25),INK)
		_kit._block(p+U*1.65,Vector3(0.09,3.55,0.21),INK)
		_kit._block(p+U*1.65,Vector3(0.035,3.55,0.26),GOLD,BRASS)


func _rose() -> void:
	var center := Vector3(0,8.96,0.50)
	_panel(center,Vector2(6.5,6.5),preload("res://scripts/ordan/maps/atlas_hall_rose.gdshader"))
	for i in 48:
		var a := X.rotated(Z,i*TAU/48)
		var b := X.rotated(Z,(i+1)*TAU/48)
		_kit._strut(center+a*3.31,center+b*3.31,0.29,OAK)
		_kit._strut(center+a*3.18-Z*0.137,center+b*3.18-Z*0.137,0.072,GOLD,BRASS)
		_kit._strut(center+a*3.46,center+b*3.46,0.07,GOLD,BRASS)
		if i%4==0:
			_kit._block(center+a*3.31-Z*0.145,Vector3(0.171,0.171,0.075),LIT,GLOW,Basis(Z,PI*0.25))
	for side: float in [-1.0,1.0]:
		var x := 4.64*side
		_kit._block(Vector3(x,9.18,0.74),Vector3(1.5,6.37,0.12),Color("78364b"))
		for k in [-1,1]:
			_kit._block(Vector3(x+k*0.67,9.18,0.645),Vector3(0.036,6.32,0.035),GOLD,BRASS)
		for i in 4:
			var at := Vector3(x,7.82,0.6)
			var a := X.rotated(Z,i*PI*0.5)
			var b := a.rotated(Z,PI*0.5)
			_kit._strut(at+a*0.5,at+b*0.5,0.053,LIT,GLOW)
		_kit._block(Vector3(x,7.82,0.6),Vector3(0.19,0.19,0.052),LIT,GLOW,Basis(Z,PI*0.25))
		_kit._block(Vector3(x,10.74,0.58),Vector3(0.045,3.2,0.046),GOLD,BRASS)
		_kit._block(Vector3(x,6.72,0.58),Vector3(0.045,1.42,0.046),GOLD,BRASS)


func _ceiling() -> void:
	# A high coffered barrel vault, its lower ribs carried on the piers.
	# The chandeliers are entirely above the academy ward's lid.
	_kit._block(Vector3(0,19.2,0),Vector3(27.0,0.6,22.7),INK)
	for i in 18:
		var a := i*PI/18
		var b := (i+1)*PI/18
		var p := Vector3(0,13.97+sin(a)*4.61,10.26*cos(a))
		var q := Vector3(0,13.97+sin(b)*4.61,10.26*cos(b))
		var tilt := Basis(X,-atan2(q.y-p.y,q.z-p.z))
		_kit._block((p+q)*0.5,Vector3(25.5,0.26,p.distance_to(q)+0.075),BLUE if i%2 else INK,0,tilt)
		for k in range(-3,4):
			var shift := X*k*4.0 - U*0.19
			_kit._strut(p+shift,q+shift,0.32,OAK)
			_kit._strut(p+shift-U*0.18,q+shift-U*0.18,0.069,GOLD,BRASS)
		if i%3==0:
			_kit._block(p-U*0.19,Vector3(24.8,0.16,0.14),GOLD,BRASS)
	for x: float in [-8.0,0.0,8.0]:
		var c := Vector3(x,12.81,0)
		_kit._strut(c+U*2.1,c+U*5.7,0.077,GOLD,BRASS)
		for i in 20:
			var a := X.rotated(U,TAU*i/20)
			var b := X.rotated(U,TAU*(i+1)/20)
			_kit._strut(c+a*1.97,c+b*1.97,0.13,GOLD,BRASS)
			_kit._strut(c+a*1.97-U*0.09,c+b*1.97-U*0.09,0.044,LIT,GLOW)
			if i%5==0:
				_kit._strut(c+a*1.97,c+U*2.21,0.042,GOLD,BRASS)
			if i%2==0:
				_kit._block(c+a*1.97+U*0.29,Vector3(0.14,0.53,0.14),IVORY,GLOW)
				_kit._block(c+a*1.97+U*0.65,Vector3(0.106,0.19,0.106),LIT,GLOW,Basis(Z,0.26))


func _pages() -> void:
	# Thin creased folios with three lines of ink, fluttering up either side.
	# They stay off the aim line and well above the breakable reading desks.
	var page := QuadMesh.new()
	page.size = Vector2(0.31,0.43)
	page.subdivide_width = 3
	page.subdivide_depth = 4
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://scripts/ordan/maps/atlas_hall_paper.gdshader")
	page.material = mat
	_loose = MultiMesh.new()
	_loose.transform_format = MultiMesh.TRANSFORM_3D
	_loose.mesh = page
	_loose.instance_count = 44
	var folios := MultiMeshInstance3D.new()
	folios.name = "LooseFolio"
	folios.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	folios.multimesh = _loose
	folios.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_kit.add_child(folios)
	_process(0.0)


func _process(delta: float) -> void:
	if _loose==null:
		return
	_age += delta
	for i in _loose.instance_count:
		var wave := _age*0.29+i*2.4
		var side := 1.0 if i%2 else -1.0
		var x := 10.3*sin(i*4.13+_age*0.047)
		var y := 6.91 + 1.85*cos(wave*0.7) + sin(x*0.47)
		var z := side*(8.32+0.74*sin(wave))
		var turn := Basis.from_euler(Vector3(0.37*sin(wave*1.7),wave*0.51,0.62*cos(wave)))
		_loose.set_instance_transform(i,Transform3D(turn,Vector3(x,y,z)))
