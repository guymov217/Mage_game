extends Courtyard
## The old lecture theatre. Six tiers of walnut benches look down on
## the exam floor. The chalk and both rolling blackboards belong to combat.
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
const INK := Color("221d2b")
const ROSE := Color("764048")
const WALNUT := Color("624137")
const OAK := Color("8f5f47")
const SHADE := Color("372732")
const STONE := Color("56454b")
const GOLD := Color("b38958")
const LIGHT := Kit.Surface.LAMP
const METAL := Kit.Surface.COPPER
var _kit: Kit


func build(headless_: bool) -> void:
	trial_room = true
	_stage_duel(headless_)
	name = "LectureHall"
	structure = Structure.attach(self,not headless)
	_mosaic()
	ward = AcademyWard.build(self,{"x0":-HALF_X,"x1":HALF_X,"z0":-HALF_Z,"z1":HALF_Z,
			"floor_y":-Tuning.f("floor.tile_t_m")},not headless)
	ward.wizards = wizards
	_spawns()
	_lecterns()
	structure.finalize()
	cam = Camera3D.new()
	cam.name = "LectureOverview"
	add_child(cam)
	cam.position = Vector3(-10.7,3.45,4.5)
	cam.look_at(Vector3(2.6,2.7,0))
	cam.current = true
	if not headless:
		_illuminate()
		_theatre()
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
		plate.shader = preload("res://scripts/ordan/maps/lecture_hall_floor.gdshader")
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


func _lecterns() -> void:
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
	env.ambient_light_color = Color("dcc7c5")
	env.ambient_light_energy = 0.39
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.97
	env.fog_enabled = true
	env.fog_light_color = Color("48343a")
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
	key.light_color = Color("ffdfbc")
	key.light_energy = 0.94
	key.shadow_enabled = true
	key.directional_shadow_max_distance = 34.0
	key.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	add_child(key)
	key.look_at_from_position(Vector3(-3,10,-8),Vector3.ZERO)
	var rim := DirectionalLight3D.new()
	rim.light_color = Color("bfcaf1")
	rim.light_energy = 0.59
	add_child(rim)
	rim.look_at_from_position(Vector3(5,4,8),Vector3.ZERO)
	for sign_z: float in [-1.0,1.0]:
		for sign_x: float in [-1.0,1.0]:
			_sconce(Vector3(6.3*sign_x,4.3,sign_z*8.4),Color("ffd1a3"),3.45,7.8)
		_sconce(Vector3(sign_z*9.8,7.9,0),Color("ffb87b"),3.4,11.4)


func _sconce(p: Vector3, tint: Color, power: float, radius: float) -> void:
	var light := OmniLight3D.new()
	light.position = p
	light.light_color = tint
	light.light_specular = 0.19
	light.light_energy = power
	light.omni_range = radius
	add_child(light)



func _theatre() -> void:
	_kit = Kit.new()
	_kit.name = "Amphitheatre"
	add_child(_kit)
	_kit._block(Vector3(0,-1.35,0),Vector3(56,1.8,49),STONE)
	_kit._block(U*17.7,Vector3(56,0.7,49),SHADE)
	for i in 11:
		_kit._block(Vector3(13-i*3.6,17.06,0),Vector3(0.33,0.68,43),WALNUT)
	_rail(Basis(U,PI*0.5),HALF_X,HALF_Z)
	_rail(Basis(U,-PI*0.5),HALF_X,HALF_Z)
	_rail(Basis.IDENTITY,HALF_Z,HALF_X)
	_rail(Basis(U,PI),HALF_Z,HALF_X)
	_stage()
	_kit._flush(0)
	for sector in 16:
		var theta := deg_to_rad(40+17.5*sector)
		_gallery(theta,deg_to_rad(17.5))
		if sector % 4 == 3:
			_kit._flush(1+floori(sector/4.0))
	_dust()


func _rail(axes: Basis, edge: float, span: float) -> void:
	_kit._frame = Transform3D(axes,axes.z*(edge+0.27))
	_kit._block(U*0.1,Vector3(span*2+1,1.1,0.44),WALNUT)
	_kit._block(U*0.67,Vector3(span*2+1,0.12,0.51),OAK)
	_kit._block(U*0.58,Vector3(span*2+1,0.036,0.49),GOLD,METAL)
	for i in range(-int(span),int(span)+1,2):
		_kit._block(X*i+U*0.18,Vector3(0.21,1.26,0.51),SHADE)
		_kit._block(X*i+U*0.78,Vector3(0.26,0.09,0.53),GOLD,METAL)


## Locally +Z points out of the hall. Frame the lecturer with carved pipe
## screens and put the gilded book above the upper edge of the exam board.
func _stage() -> void:
	_kit._frame = Transform3D(Basis(U,PI*0.5),X*14.4)
	_kit._block(Z*1.5+U*8.3,Vector3(48,18,0.8),SHADE)
	var cloth := QuadMesh.new()
	cloth.size = Vector2(25.0,14.5)
	cloth.subdivide_width = 240
	cloth.subdivide_depth = 24
	var velvet := ShaderMaterial.new()
	velvet.shader = preload("res://scripts/ordan/maps/lecture_hall_velvet.gdshader")
	cloth.material = velvet
	var drape := MeshInstance3D.new()
	drape.mesh = cloth
	drape.transform = Transform3D(Basis(U,-PI/2),Vector3(14.4,7.1,0))
	drape.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(drape)
	for side: float in [-1.0,1.0]:
		for i in 12:
			var h := 7.4+sin(i*PI/11.0)*4.4
			var p := X*side*(8.8+i*0.44)-Z*0.32
			_kit._block(p+U*h*0.5,Vector3(0.375,h,0.4),GOLD if i%2 else OAK,METAL)
			_kit._block(p+U*(h-0.12),Vector3(0.43,0.22,0.47),GOLD,METAL)
			_kit._block(p+U*4.66-Z*0.22,Vector3(0.24,0.83,0.07),INK)
		_kit._block(X*side*11.35+U*1.62-Z*0.43,Vector3(6.1,4.15,1.35),WALNUT)
		_kit._block(X*side*11.35+U*3.75-Z*0.43,Vector3(6.12,0.23,1.5),GOLD,METAL)
		for x: float in [8.1,14.5]:
			var base := X*(side*x)-Z*0.72
			_kit._block(base+U*7.0,Vector3(0.84,15,1.5),WALNUT)
			for k in 3:
				_kit._block(base+U*7.0+X*(k-1)*0.24-Z*0.76,Vector3(0.075,14,0.09),GOLD,METAL)
			for h: float in [1.0,5.5,12.1,12.5,13.1]:
				_kit._block(base+U*h,Vector3(1.22,0.26,1.75),GOLD if h==12.5 else OAK,METAL)
			_lantern(base+U*6.65-Z*1.02)
		for i in 10:
			var f := (i+0.5)*0.1
			var rise := 0.7*sin(f*2.34)
			var pos := Vector3(side*3.7*f,9.2+rise,-1.4)
			var tilt := Basis(Z,side*0.42*cos(f*2.34))
			_kit._block(pos,Vector3(0.401,2.45,0.24),GOLD,METAL,tilt)
			_kit._block(pos-Z*0.13,Vector3(0.39,2.25,0.13),OAK,0,tilt)
			_kit._block(pos+U*1.1-Z*0.21,Vector3(0.4,0.055,0.04),Color("dfad78"),LIGHT,tilt)
			var a := Vector3(side*i*0.8,10.1+0.034*i*i,-0.59)
			var b := Vector3(side*(i+1)*0.8,10.1+0.034*(i+1)*(i+1),-0.59)
			_kit._strut(a,b,0.26,GOLD,METAL)
	_kit._block(Vector3(0,9.05,-1.42),Vector3(0.15,2.5,0.57),GOLD,METAL)
	_kit._block(Vector3(0,15.7,-0.28),Vector3(37,4.25,0.86),WALNUT)
	for h: float in [13.65,14.12,16.4]:
		_kit._block(Vector3(0,h,-0.58),Vector3(37,0.21,1.02),GOLD,METAL)


func _lantern(p: Vector3) -> void:
	_kit._block(p,Vector3(0.32,0.91,0.32),Color("f2bb7c"),LIGHT)
	for s: float in [-1.0,1.0]:
		_kit._block(p+s*U*0.48,Vector3(0.49,0.1,0.49),GOLD,METAL)
		_kit._block(p+X*0.135*s-Z*0.18,Vector3(0.029,0.9,0.05),WALNUT)


## Each bay shares a chord with all seats on its tier. The nearest ellipse
## clears all four corners of the rectangular ward, even at the aisle steps.
func _gallery(theta: float, delta: float) -> void:
	for row in 6:
		var span := _bay(theta,delta,row)
		var y := 0.68*row
		_kit._block(U*(y*0.5-0.21),Vector3(span+0.3,y+0.57,1.51),SHADE)
		_kit._block(U*y-Z*0.68,Vector3(span+0.08,0.09,0.18),OAK)
		var spacing := span/5.0
		for seat in range(-2,3):
			var base := Vector3(seat*spacing,y,0)
			if seat == -2:
				_kit._block(base+U*0.23+Z*0.32,Vector3(spacing,0.37,0.62),STONE)
				continue
			_kit._block(base+U*0.49+Z*0.29,Vector3(spacing*0.88,0.19,0.56),WALNUT)
			_kit._block(base+U*0.78+Z*0.57,Vector3(spacing*0.75,0.9,0.17),ROSE)
			_kit._block(base+U*1.24+Z*0.57,Vector3(spacing*0.8,0.095,0.2),OAK)
			_kit._block(base+U*0.46-Z*0.44,Vector3(spacing,0.83,0.13),WALNUT)
			_kit._block(base+U*0.92-Z*0.38,Vector3(spacing,0.11,0.54),OAK)
			if sin(theta*13+seat*31.2+row*5.3) > 0.37:
				var tilt := Basis(U,0.27*cos(theta*14+seat))
				var book := base+U*1.005-Z*0.38
				_kit._block(book,Vector3(0.39,0.06,0.31),Color("b39a78"),0,tilt)
				_kit._block(book+U*0.04,Vector3(0.42,0.019,0.33),ROSE if row%2 else SHADE,0,tilt)
		if row%2 == 0:
			_kit._block(Vector3(-1.55*spacing,y+0.75,-0.4),Vector3(0.078,1.5,0.078),GOLD,METAL)
			_kit._block(Vector3(-1.55*spacing,y+1.49,-0.4),Vector3(0.25,0.22,0.24),Color("d79b62"),LIGHT)
	var w := _bay(theta,delta,6)
	_kit._block(U*8.5+Z*0.75,Vector3(w+0.34,18.1,1.15),STONE)
	_kit._block(U*7.46,Vector3(w,6.45,0.39),WALNUT)
	for j in 3:
		var panel := X*w*(j-1)*0.31+U*6.82
		_kit._block(panel-Z*0.24,Vector3(w*0.24,4.26,0.2),SHADE)
		_kit._block(panel-Z*0.3,Vector3(w*0.205,3.96,0.2),ROSE)
	for y: float in [4.54,9.1,9.58,15.1,16.28]:
		_kit._block(U*y,Vector3(w+0.2,0.24,1.31),OAK)
		_kit._block(U*(y+0.165),Vector3(w+0.24,0.105,1.42),GOLD,METAL)
	var post := X*(-w*0.5)-Z*0.4
	_kit._block(post+U*10.3,Vector3(0.72,14.6,0.88),WALNUT)
	_kit._block(post+U*10.3-Z*0.46,Vector3(0.1,14.6,0.08),GOLD,METAL)
	_lantern(post+U*7.34-Z*0.61)
	for i in range(-3,4):
		var h := 4.84-0.15*i*i
		var at := X*i*w*0.112+U*10.0
		_kit._block(at+U*h*0.5,Vector3(w*0.101,h,0.25),INK)
		for j in 4:
			var shade := Color("d9a167").lerp(Color("745574"),(h*(j+0.5))/19.4)
			_kit._block(at+U*h*(j+0.5)*0.25-Z*0.15,Vector3(w*0.092,h*0.25-0.09,0.056),shade,LIGHT)


func _bay(theta: float, delta: float, tier: int) -> float:
	var radii := Vector3(17.95+tier*1.28,0,14.85+tier*1.28)
	var a := Vector3(cos(theta),0,sin(theta))*radii
	var b := Vector3(cos(theta+delta),0,sin(theta+delta))*radii
	var axis := b.direction_to(a)
	_kit._frame = Transform3D(Basis(axis,U,axis.cross(U)),(a+b)*0.5)
	return a.distance_to(b)


## Fine chalk stays in shafts of light well outside the playable lane.
func _dust() -> void:
	var cloud := MultiMesh.new()
	cloud.transform_format = MultiMesh.TRANSFORM_3D
	var mote := BoxMesh.new()
	mote.size = Vector3(0.019,0.016,0.017)
	var chalk := ShaderMaterial.new()
	chalk.shader = preload("res://scripts/ordan/maps/lecture_hall_dust.gdshader")
	mote.material = chalk
	cloud.mesh = mote
	cloud.instance_count = 384
	var rng := RandomNumberGenerator.new()
	rng.seed = 315
	for i in cloud.instance_count:
		var p := Vector3(rng.randf_range(-11,11),rng.randf_range(2.9,11.0),rng.randf_range(9.4,15.0))
		if i%2:
			p.z = -p.z
		cloud.set_instance_transform(i,Transform3D(Basis.IDENTITY,p))
	var dust := MultiMeshInstance3D.new()
	dust.multimesh = cloud
	dust.extra_cull_margin = 1.0
	dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(dust)
