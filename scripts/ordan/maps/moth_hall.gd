extends Courtyard
## The night reading room. Its great lamp has left its hooks.
## Keep the air from the open book to the flying colony free, including
## every route back to the sides. All little flying shapes are real foes.
const Kit := preload("res://scripts/ordan/maps/garden_views.gd")
const CELL := 2.0
const COLS := 12
const ROWS := 10
const HALF_X := COLS * CELL * 0.5
const HALF_Z := ROWS * CELL * 0.5
const SLAB := "ms_slab_stone_200x20x200_v0"
const U := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK
const INK := Color("181931")
const SHADE := Color("252139")
const ASH := Color("625468")
const CEDAR := Color("68474a")
const ELDER := Color("382939")
const SILVER := Color("b1abba")
const BRONZE := Color("98745f")
const GOLD := Color("bc966c")
const WAX := Color("dac29c")
const WICK := Color("ffcc85")
const LIGHT := Kit.Surface.LAMP
const METAL := Kit.Surface.COPPER
const GLASS := preload("res://scripts/ordan/maps/moth_hall_glass.gdshader")
const STACKS := preload("res://scripts/ordan/maps/atlas_hall_stacks.gdshader")
const SILK := preload("res://scripts/ordan/maps/moth_hall_silk.gdshader")
var _kit: Kit
var _panes := {}


func build(headless_: bool) -> void:
	trial_room = true
	_stage_duel(headless_)
	name = "MothHall"
	structure = Structure.attach(self,not headless)
	_mosaic()
	ward = AcademyWard.build(self,{"x0":-HALF_X,"x1":HALF_X,"z0":-HALF_Z,"z1":HALF_Z,
			"floor_y":-Tuning.f("floor.tile_t_m")},not headless)
	ward.wizards = wizards
	_spawns()
	_reading_tables()
	structure.finalize()
	cam = Camera3D.new()
	cam.name = "MothOverview"
	add_child(cam)
	cam.position = Vector3(-10.7,3.45,4.5)
	cam.look_at(Vector3(2.6,3.4,0))
	cam.current = true
	if not headless:
		_illuminate()
		_night_room()
	sound = SoundDirector.attach(self)


## The mosaic travels with its actual stone tile. A hit can break the
## floor all the way to the bedrock without leaving a floating decal.
func _mosaic() -> void:
	var depth := Tuning.f("floor.tile_t_m")
	var extent := Vector2(HALF_X,HALF_Z)
	floor_body = FloorLayer.build(self,Rect2(-extent,extent*2),-depth,not headless)
	var tile := Vector3(CELL,depth,CELL)
	var mesh := BoxMesh.new()
	mesh.size = tile
	if not headless:
		_on_ground_layer(floor_body)
		var plate := ShaderMaterial.new()
		plate.shader = preload("res://scripts/ordan/maps/moth_hall_floor.gdshader")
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


func _reading_tables() -> void:
	# Every collision above the path belongs to real, burnable furniture.
	Breakable.warm("lib_table",true)
	Breakable.warm("lib_scroll_rack",true)
	for sx: float in [-1.0,1.0]:
		for sz: float in [-1.0,1.0]:
			var angle := -sx * PI * 0.5
			low_walls.append(_paper("lib_table",Vector3(sx*8.84,0,sz*9.04),angle,Vector3(1.0,1.0,2.8)))
			columns.append(_paper("lib_scroll_rack",Vector3(sx*10.48,0,sz*9.04),angle,Vector3(1.0,1.6,0.45)))


func _paper(model: String, at: Vector3, yaw: float, size: Vector3) -> Breakable:
	var prop := Breakable.make(self,model,"wood",at,yaw,_box(size),U*size.y*0.5,[],{},not headless,Tuning.f("lib.cover_hp_mul"))
	prop.add_to_group("flammable")
	prop.set_meta("burn_mul",Tuning.f("lib.paper_burn_mul"))
	prop.set_meta("material","paper")
	prop.solid_rubble = true
	return prop


func _illuminate() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = INK
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("c6bfe8")
	env.ambient_light_energy = 0.39
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.97
	env.fog_enabled = true
	env.fog_light_color = Color("312948")
	env.fog_density = 0.005
	env.glow_enabled = true
	env.glow_intensity = 0.48
	env.glow_hdr_threshold = 1.24
	env.glow_bloom = 0.012
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	var key := DirectionalLight3D.new()
	key.name = "WindowLight"
	key.light_color = Color("ccdaff")
	key.light_energy = 0.94
	key.shadow_enabled = true
	key.directional_shadow_max_distance = 34.0
	key.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	add_child(key)
	key.look_at_from_position(Vector3(-3,10,-8),Vector3.ZERO)
	var rim := DirectionalLight3D.new()
	rim.light_color = Color("ffdeb8")
	rim.light_energy = 0.59
	add_child(rim)
	rim.look_at_from_position(Vector3(5,4,8),Vector3.ZERO)
	for sign_z: float in [-1.0,1.0]:
		for sign_x: float in [-1.0,1.0]:
			_glass_light(Vector3(6.3*sign_x,4.3,sign_z*8.4),Color("ffd199"),3.45,7.8)
		_glass_light(Vector3(sign_z*9.8,7.9,0),Color("bba5ff"),3.4,11.4)


func _glass_light(p: Vector3, tint: Color, power: float, radius: float) -> void:
	var light := OmniLight3D.new()
	light.position = p
	light.light_color = tint
	light.light_specular = 0.19
	light.light_energy = power
	light.omni_range = radius
	add_child(light)


func _night_room() -> void:
	_kit = Kit.new()
	_kit.name = "NightReaders"
	add_child(_kit)
	for side in 4:
		var end := side%2 == 1
		var axes := Basis(U,PI*side*0.5)
		_kit._frame = Transform3D(axes,axes*Z*(HALF_X if end else HALF_Z))
		var width := (HALF_Z if end else HALF_X)*2.0
		_block(Vector3(0,-0.20,2.95),Vector3(width+4,0.40,5.96),ELDER)
		_block(Vector3(0,8.2,5.64),Vector3(width+11.3,17.0,0.48),INK)
		if end:
			_wing_wall()
		else:
			_carrels()
		_kit._flush(side)
	_kit._frame = Transform3D.IDENTITY
	_roof()
	_kit._flush(4)


func _block(p: Vector3, size: Vector3, color: Color, kind := 0, axes := Basis.IDENTITY) -> void:
	_kit._block(p,size,color,kind,axes)


func _bar(a: Vector3, b: Vector3, width: float, tint: Color, kind := 0) -> void:
	_kit._strut(a,b,width,tint,kind)


## One shared mesh per panel size for glass, books and moving cloth.
func _panel(center: Vector3, size: Vector2, shader: Shader, large := false) -> void:
	var id := Vector3(size.x,size.y,1.0 if large else 0.0)
	if not _panes.has(id):
		var quad := QuadMesh.new()
		quad.size = size
		var paint := ShaderMaterial.new()
		paint.shader = shader
		if shader == GLASS:
			paint.set_shader_parameter("great_window",large)
		if shader == SILK:
			quad.subdivide_width = 26
			quad.subdivide_depth = 22
		quad.material = paint
		_panes[id] = quad
	var panel := MeshInstance3D.new()
	panel.mesh = _panes[id]
	panel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	panel.transform = _kit._frame * Transform3D(Basis(U,PI),center)
	_kit.add_child(panel)


func _drape(center: Vector3, size: Vector2, beam_h: float) -> void:
	var rod := center+U*(size.y*0.5)
	_block(rod,Vector3(size.x+0.28,0.097,0.24),GOLD,METAL)
	for s: float in [-1.0,1.0]:
		var hook := rod+X*s*(size.x*0.5+0.07)
		_bar(hook,Vector3(hook.x,beam_h,hook.z+0.65),0.072,BRONZE,METAL)
		_block(hook,Vector3.ONE*0.159,SILVER,METAL,Basis(Z,PI*0.25))
	_panel(center,size,SILK)


## Two wings of leaded glass spring from the dark screen behind the
## lantern. Below the balcony, slender brass inlay catches the moon.
func _wing_wall() -> void:
	_panel(Vector3(0,8.3,4.57),Vector2(20.8,14.6),GLASS,true)
	_block(Vector3(0,2.34,2.75),Vector3(9.96,4.7,1.23),SHADE)
	for step in 5:
		_block(Vector3(0,0.1+step*0.18,0.68+step*0.35),Vector3(9.58,0.2,0.42),ASH)
		_block(Vector3(0,0.19+step*0.18,0.46+step*0.35),Vector3(9.63,0.014,0.028),BRONZE,METAL)
	for s: float in [-1.0,1.0]:
		for j in 6:
			var x := s*(j+0.5)*0.777
			_block(Vector3(x,2.67,2.02),Vector3(0.74,3.56,0.21),ELDER)
			_block(Vector3(x,2.62,1.9),Vector3(0.56,2.88,0.061),SHADE)
			_block(Vector3(x,2.67,1.84),Vector3(0.026,2.11,0.028),ASH)
			_block(Vector3(x,3.79,1.84),Vector3(0.11,0.11,0.05),BRONZE,METAL,Basis(Z,PI*0.25))
		var foot := Vector3(4.96*s,0.0,1.44)
		_pillar(foot,5.42)
		_candles(foot + U*2.78 - Z*0.71)
		# The giant carved ribs sweep out from the sill like a fan.
		for i in 4:
			var start := Vector3(s*(1.4+i*0.74),4.55,3.85)
			var prev := start
			for j in range(1,13):
				var f := j/12.0
				var p := start + Vector3(s*(7.92-i*0.75)*sin(f*1.36), (1.0-cos(1.36*f))*(11.99-i*1.75),0)
				_bar(prev,p,0.14,ELDER)
				_bar(prev-Z*0.09,p-Z*0.09,0.032,SILVER,METAL)
				prev = p
		_drape(Vector3(8.85*s,10.78,1.28),Vector2(2.24,8.12),15.48)
		_pillar(Vector3(s*9.84,0,0.87),12.6)
		_book_niche(Vector3(7.42*s,0.24,2.32))
		_candles(Vector3(7.58*s,4.78,1.06))
		for h: float in [0.19,4.56]:
			_block(Vector3(7.42*s,h,1.81),Vector3(4.85,0.35,1.31),CEDAR)
			_block(Vector3(7.42*s,h+0.16,1.08),Vector3(4.85,0.057,0.083),GOLD,METAL)
	_block(Vector3(0,4.59,1.86),Vector3(10.2,0.29,0.81),ELDER)
	_block(Vector3(0,4.59,1.43),Vector3(10.2,0.057,0.08),BRONZE,METAL)
	for j in 4:
		_block(Vector3(0,15.9-j*0.18,2.47),Vector3(21.4,0.13,1.0),ASH if j%2 else ELDER)


func _book_niche(center: Vector3) -> void:
	_panel(center+U*2.1,Vector2(4.34,4.2),STACKS)
	for j in 10:
		var p := center+U*(4.2*j/9.0)-Z*0.07
		_block(p,Vector3(4.45,0.059,0.4),CEDAR)
		if j%3 == 0:
			_block(p-Z*0.21,Vector3(4.41,0.018,0.021),GOLD,METAL)
	for s in [-1,0,1]:
		_block(center+U*2.1+X*2.17*s-Z*0.13,Vector3(0.101,4.2,0.48),ELDER)


## Open study niches below the choir, velvet ribbons in the air above.
func _carrels() -> void:
	for i in 5:
		var x := (i-2)*4.8
		_panel(Vector3(x,8.35,3.97),Vector2(4.62,7.72),GLASS)
		_book_niche(Vector3(x,0.3,4.2))
		# A slanted lectern, loose leaves and the dark ladder to its right.
		_block(Vector3(x,0.51,1.99),Vector3(2.32,1.02,0.61),ELDER)
		_block(Vector3(x,1.08,1.94),Vector3(2.64,0.12,0.94),CEDAR,0,Basis(X,-0.18))
		for s: float in [-1.0,1.0]:
			_block(Vector3(x+s*0.19,1.20,1.88),Vector3(0.37,0.059,0.45),WAX,0,Basis(X,-0.18)*Basis(Z,-s*0.19))
			_bar(Vector3(x+1.51+s*0.25,0.03,2.37),Vector3(x+1.51+s*0.25,4.53,3.82),0.069,BRONZE)
		for step in 12:
			_block(Vector3(x+1.51,step*0.36+0.2,step*0.116+2.42),Vector3(0.58,0.061,0.065),CEDAR)
		_candles(Vector3(x-0.82,1.22,2.14))
		for j in 8:
			var root := Vector3(x+(j-3.5)*0.565,4.66,0.94)
			for sign_x in [-1,1]:
				_bar(root+X*sign_x*0.26,root+U*0.87-X*sign_x*0.26,0.042,BRONZE,METAL)
			_block(root+U*0.435,Vector3(0.116,0.116,0.102),GOLD,METAL,Basis(Z,PI*0.25))
	for y: float in [0.18,4.56,5.58,12.34]:
		var depth := 3.7 if y==4.56 else 1.46
		_block(Vector3(0,y,0.69+depth*0.5),Vector3(24.22,0.21,depth),ELDER)
		_block(Vector3(0,y+0.063,0.68),Vector3(24.22,0.034,0.05),BRONZE,METAL)
	for i in 6:
		var x := i*4.8-12.0
		var post := Vector3(x,0,1.11)
		_pillar(post,12.41)
		_block(Vector3(x,6.53,3.59),Vector3(0.37,12.92,3.49),INK)
		if i>0 and i<5:
			_drape(Vector3(x,9.01,0.71),Vector2(1.48,5.59),12.34)
			_candles(post+U*3.37-Z*0.71)


func _pillar(p: Vector3, h: float) -> void:
	_block(p+U*h*0.5,Vector3(0.72,h,0.72),SHADE)
	for s in [-1,1]:
		_block(p+U*h*0.5+X*s*0.31-Z*0.37,Vector3(0.149,h,0.17),CEDAR)
		_block(p+U*h*0.5+X*s*0.21-Z*0.43,Vector3(0.038,h,0.044),BRONZE,METAL)
		_bar(p+U*(h-1.35),p+U*h+X*s*1.39,0.19,ELDER)
		_bar(p+U*(h-1.53)-Z*0.19,p+U*(h-0.18)+X*s*1.39-Z*0.19,0.052,GOLD,METAL)
	for height: float in [0.16,0.63,h-0.65,h-0.21]:
		_block(p+U*height,Vector3(0.98,0.31,0.98),ASH)
		_block(p+U*(height+0.17),Vector3(1.03,0.04,1.03),BRONZE,METAL)


func _candles(p: Vector3) -> void:
	_block(p,Vector3(0.7,0.058,0.43),BRONZE,METAL)
	if p.y>2.0:
		_bar(p,p+Z*0.45-U*0.42,0.088,ELDER)
		_block(p+Z*0.25,Vector3(0.34,0.064,0.49),GOLD,METAL)
	for j in 3:
		var h: float = [0.29,0.46,0.21][j]
		var root := p+X*(j-1)*0.178
		_block(root+U*h*0.5,Vector3(0.092,h,0.092),WAX)
		_block(root+U*(h+0.082),Vector3(0.055,0.139,0.055),WICK,LIGHT,Basis(Z,0.12*(j-1)))


func _roof() -> void:
	# Curved double ribs, dark shingled soffit and a narrow ridge light.
	for side: float in [-1.0,1.0]:
		var prev := Vector3(0,12.34,side*10.87)
		for j in range(1,11):
			var f := j/10.0
			var here := Vector3(0,12.34+sin(f*1.51)*4.03,side*(10.87-10.31*f))
			var tilt := atan2(prev.y-here.y,here.z-prev.z)
			var axes := Basis(X,tilt)
			_block((here+prev)*0.5,Vector3(25.82,0.21,prev.distance_to(here)+0.018),SHADE if j%2 else INK,0,axes)
			for i in 6:
				var x := i*4.8-12.0
				_block((here+prev)*0.5+X*x-U*0.25,Vector3(0.53,0.34,prev.distance_to(here)+0.12),ELDER,0,axes)
				_bar(prev+X*x-U*0.49,here+X*x-U*0.49,0.059,BRONZE,METAL)
			prev = here
		_block(Vector3(0,16.18,side*0.65),Vector3(25.45,0.32,0.26),CEDAR)
	_block(Vector3(0,16.34,0),Vector3(25.75,0.11,1.16),Color("777497"),LIGHT)
