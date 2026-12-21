extends Courtyard
## The apprentice's looking glass, a two-sided clock and a chamber for
## grinding prisms. Each half of the room is the image of the other.
## The gilt joint down x=0 marks the plane of the double's movement.
const Kit := preload("res://scripts/ordan/maps/garden_views.gd")
const GLASS := preload("res://scripts/ordan/maps/mirror_hall_glass.gdshader")
const CELL := 2.0
const COLS := 12
const ROWS := 10
const HALF_X := COLS*CELL*0.5
const HALF_Z := ROWS*CELL*0.5
const SLAB := "ms_slab_stone_200x20x200_v0"
const U := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK
const DARK := Color("112329")
const BLACK := Color("172627")
const TEAL := Color("23444a")
const JADE := Color("446965")
const DULL := Color("7c5940")
const COPPER := Color("b97950")
const GOLD := Color("d0a267")
const BONE := Color("e9ce9c")
const AQUA := Color("87bdbb")
const KEY := Color("ebc77d")
const METAL := Kit.Surface.COPPER
const GLOW := Kit.Surface.LAMP
const CENTRE := Vector3(0,8.00,2.1)
var _kit: Kit
var _stone: ShaderMaterial
var _silver: ShaderMaterial
var _panes := {}
var _movements: Array = []
var _elapsed := 0.0


func build(headless_: bool) -> void:
	trial_room = true
	_stage_duel(headless_)
	name = "MirrorHall"
	structure = Structure.attach(self,not headless)
	_obsidian()
	ward = AcademyWard.build(self,{"x0":-HALF_X,"x1":HALF_X,"z0":-HALF_Z,"z1":HALF_Z,
			"floor_y":-Tuning.f("floor.tile_t_m")},not headless)
	ward.wizards = wizards
	_spawns()
	_workbenches()
	structure.finalize()
	cam = Camera3D.new()
	cam.name = "ClockOverview"
	add_child(cam)
	cam.position = Vector3(-10.7,2.35,3.74)
	cam.look_at(Vector3(3.4,2.45,0))
	cam.current = true
	if not headless:
		_illuminate()
		_mechanism()
	set_process(not headless)
	sound = SoundDirector.attach(self)


## The silver seam travels with its actual stone tile. A hit can break the
## floor all the way to the bedrock without leaving a floating decal.
func _obsidian() -> void:
	var depth := Tuning.f("floor.tile_t_m")
	var extent := Vector2(HALF_X,HALF_Z)
	floor_body = FloorLayer.build(self,Rect2(-extent,extent*2),-depth,not headless)
	var tile := Vector3(CELL,depth,CELL)
	var mesh := BoxMesh.new()
	mesh.size = tile
	if not headless:
		_on_ground_layer(floor_body)
		_stone = ShaderMaterial.new()
		_stone.shader = GLASS
		_stone.set_shader_parameter("paving",true)
		mesh.material = _stone
		_silver = ShaderMaterial.new()
		_silver.shader = GLASS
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


func _workbenches() -> void:
	Breakable.warm("lib_table",true)
	Breakable.warm("hub_mirror",true)
	for sx: float in [-1.0,1.0]:
		for sz: float in [-1.0,1.0]:
			var table := Vector3(7.59*sx,0,9.04*sz)
			low_walls.append(_prop("lib_table",table,PI*0.5,Vector3(1.0,1.0,2.8)))
			var p := Vector3(sx*10.41,0,sz*8.99)
			var glass := _prop("hub_mirror",p,atan2(-sx*0.131,-sz),Vector3(2.4,2.5,0.3))
			columns.append(glass)
			if not headless and is_instance_valid(glass.visual):
				# The three glass leaves disappear with the broken frame.
				for i in [-1,0,1]:
					var height := 2.0 if i==0 else 1.75
					var loc := Vector3(i*0.86,0.2+height*0.5,0.025)
					var size := Vector2(0.70 if i==0 else 0.66,height)
					_pane(glass.visual, Transform3D(Basis(U,-i*deg_to_rad(20)),loc),size)


func _prop(model: String, p: Vector3, yaw: float, size: Vector3) -> Breakable:
	var b := Breakable.make(self,model,"wood",p,yaw,_box(size),U*size.y*0.5,[],{},not headless,Tuning.f("lib.cover_hp_mul"))
	b.solid_rubble = true
	b.add_to_group("flammable")
	b.set_meta("material","wood")
	return b


func _illuminate() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = DARK
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("bcd9da")
	env.ambient_light_energy = 0.43
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.96
	env.fog_enabled = true
	env.fog_light_color = Color("1d393b")
	env.fog_density = 0.005
	env.glow_enabled = true
	env.glow_intensity = 0.53
	env.glow_hdr_threshold = 1.27
	env.glow_bloom = 0.014
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	var key := DirectionalLight3D.new()
	key.name = "WatchmakersLight"
	key.light_color = Color("ffe5c0")
	key.light_energy = 0.86
	key.shadow_enabled = true
	key.directional_shadow_max_distance = 32
	key.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	add_child(key)
	key.look_at_from_position(Vector3(-4.5,11,-7),Vector3.ZERO)
	var edge := DirectionalLight3D.new()
	edge.light_color = Color("a5dfeb")
	edge.light_energy = 0.58
	add_child(edge)
	edge.look_at_from_position(Vector3(8,3.2,4.9),Vector3.ZERO)
	for s: float in [-1.0,1.0]:
		_lamp(Vector3(0,5.19,s*7.4),Color("89ddda"),3.76,10.3)
		for e: float in [-1.0,1.0]:
			_lamp(Vector3(s*10.45,4.93,e*4.38),Color("ffd595"),3.85,8.73)


func _lamp(at: Vector3, color: Color, power: float, radius: float) -> void:
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = power
	light.light_specular = 0.29
	light.omni_range = radius
	light.position = at
	add_child(light)


func _mechanism() -> void:
	_kit = Kit.new()
	_kit.name = "SilverBack"
	add_child(_kit)
	for i in 4:
		var axial := i%2 == 1
		var turn := Basis(U,i*PI*0.5)
		_kit._frame = Transform3D(turn,turn*Z*(HALF_X if axial else HALF_Z))
		var w := 2.0*(HALF_Z if axial else HALF_X)
		_block(Vector3(0,-0.18,2.72),Vector3(w+10,0.36,5.47),BLACK)
		_block(Vector3(0,6.95,5.59),Vector3(w+11,15.0,0.45),DARK)
		if axial:
			_escapement()
		else:
			_gallery()
		_kit._flush(i)
	_kit._frame = Transform3D.IDENTITY
	_prism_roof()
	_kit._flush(4)


func _block(at: Vector3, size: Vector3, color: Color, surface := 0, basis_ := Basis.IDENTITY) -> void:
	_kit._block(at,size,color,surface,basis_)


func _bar(a: Vector3, b: Vector3, width: float, color: Color, surface := 0) -> void:
	_kit._strut(a,b,width,color,surface)


func _pane(holder: Node3D, tr: Transform3D, size: Vector2) -> void:
	if not _panes.has(size):
		var quad := QuadMesh.new()
		quad.size = size
		quad.material = _silver
		_panes[size] = quad
	var view := MeshInstance3D.new()
	view.mesh = _panes[size]
	view.transform = tr
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(view)


func _glass(at: Vector3, size: Vector2, yaw := 0.0) -> void:
	_pane(_kit,_kit._frame*Transform3D(Basis(U,PI+yaw),at),size)


## Radial bars, tangent to an axle parallel with wall-local Z. A wheel
## is one multi-mesh, independent of its tooth and spoke count.
func _ring(b: Kit, p: Vector3, r: float, width: float, thick: float, tint: Color, n: int) -> void:
	for i in n:
		var axis := Basis(Z,TAU*i/n)
		var length_ := (r+0.5*width)*2.0*tan(PI/n)+0.004
		b._block(p+axis.x*r,Vector3(width,length_,thick),tint,METAL,axis)


func _moving(at: Vector3, speed: float, offset: float, swing := false) -> Kit:
	var anchor := Node3D.new()
	anchor.transform = _kit._frame*Transform3D(Basis.IDENTITY,at)
	_kit.add_child(anchor)
	var b := Kit.new()
	anchor.add_child(b)
	_movements.append({"model":b,"speed":speed,"offset":offset,"swing":swing})
	b.rotation.z = sin(offset)*0.125 if swing else offset
	return b


func _wheel(at: Vector3, teeth: int, speed: float, offset: float) -> void:
	var b := _moving(at,speed,offset)
	var r := 0.08*teeth
	_ring(b,Vector3.ZERO,r-0.195,0.20,0.31,DULL,teeth)
	_ring(b,-Z*0.166,r-0.165,0.066,0.038,GOLD,teeth)
	_ring(b,Vector3.ZERO,r*0.23,r*0.12,0.48,COPPER,16)
	for j in teeth:
		var axis := Basis(Z,TAU*j/teeth)
		b._block(axis.x*(r-0.019),Vector3(0.212,0.218,0.30),GOLD if j%3==0 else COPPER,METAL,axis)
		if j%4==0:
			b._block(axis.x*(0.55*r),Vector3(0.63*r,0.16,0.21),JADE,METAL,axis)
			b._block(axis.x*(0.55*r)-Z*0.12,Vector3(0.63*r,0.047,0.046),GOLD,METAL,axis)
			b._block(axis.x*(r-0.207)-Z*0.214,Vector3(0.088,0.088,0.072),BONE,METAL,axis)
	b._flush(0)
	_block(at+Z*0.81,Vector3(0.39,0.39,2.54),TEAL,METAL,Basis(Z,PI*0.25))
	_ring(_kit,at-Z*0.32,r*0.14,0.128,0.12,DULL,16)


func _hand(at: Vector3, reach: float, width: float, speed: float, turn: float) -> void:
	var b := _moving(at,speed,turn)
	b._block(U*(reach*0.39),Vector3(width,reach*1.03,0.09),GOLD,METAL)
	for sign_x: float in [-1.0,1.0]:
		var knee := U*(reach*0.74)+X*sign_x*width*1.65
		b._strut(U*reach,knee,width*0.47,BONE,METAL)
		b._strut(U*(reach*0.52),knee,width*0.47,COPPER,METAL)
	_ring(b,-U*(reach*0.15),width*1.72,width*0.65,0.12,GOLD,16)
	b._flush(0)


func _pendulum(at: Vector3, phase: float) -> void:
	var b := _moving(at,1.26,phase,true)
	var center := Vector3(0,-5.41,0)
	for side in [-1,1]:
		b._block(center*0.48+X*side*0.093,Vector3(0.052,5.27,0.097),COPPER,METAL)
	_ring(b,center,0.64,0.15,0.32,GOLD,24)
	_ring(b,center,0.43,0.072,0.20,JADE,24)
	b._block(center,Vector3(0.46,0.46,0.29),BONE,METAL,Basis(Z,PI*0.25))
	b._flush(0)
	_ring(_kit,at,0.31,0.17,0.32,GOLD,16)
	_block(at+Z*0.58,Vector3(0.4,0.4,1.72),TEAL,METAL)


## Offset the driven wheel by half a tooth at the contact line. The
## opposite angular speeds keep the valley aligned throughout the turn.
func _mesh_angle(offset: Vector3, teeth_a: int, start_a: float, teeth_b: int) -> float:
	var alpha := atan2(offset.y,offset.x)
	return ((teeth_a+teeth_b)*alpha - teeth_a*start_a + (teeth_b-1)*PI)/teeth_b


func _escapement() -> void:
	# A forty-eight tooth center wheel drives two pinions each feeding
	# a sixteen tooth flywheel. The backdrop is recessed behind the brass.
	_glass(Vector3(0,6.98,4.37),Vector2(20.1,14.0))
	_wheel(CENTRE,48,0.043,0.0)
	for s: float in [-1.0,1.0]:
		var primary := Vector3(s*4.95,-2.94,0).normalized()*5.76
		var secondary := Vector3(s*2.97,1.185,0).normalized()*3.2
		var angle := _mesh_angle(primary,48,0.0,24)
		_wheel(CENTRE+primary,24,-0.086,angle)
		_wheel(CENTRE+primary+secondary,16,0.129,_mesh_angle(secondary,24,angle,16))
		_pendulum(Vector3(7.21*s,7.82,0.89),PI if s<0 else 0.0)
		_shaft(Vector3(9.47*s,0,1.07),13.5)
		for x: float in [3.18,5.85,8.13]:
			_scale_tube(Vector3(s*x,0.19,3.72),11.98-0.33*x)
		for i in 5:
			var y := 0.42+i*0.349
			var x := 7.6-i*0.198
			_block(Vector3(x*s,y,3.25),Vector3(4.81,0.24,1.64),TEAL if i%2 else BLACK)
			_block(Vector3(x*s,y+0.12,2.42),Vector3(4.81,0.046,0.063),DULL,METAL)
		for i in 7:
			var start := Vector3(s*(0.99+i*1.21),12.86,2.64)
			_bar(start,start+Vector3(s*1.02,-1.12-i*0.44,0),0.098,DULL,METAL)
	# The dial is layered in front of the wheel. The central silver
	# screen below it stays dark behind the double and spell telegraphs.
	var face := CENTRE-Z*0.66
	_ring(_kit,face,3.14,0.19,0.18,GOLD,56)
	_ring(_kit,face,2.78,0.54,0.10,DARK,56)
	_ring(_kit,face-Z*0.075,2.52,0.072,0.14,COPPER,56)
	_ring(_kit,face,1.61,0.044,0.12,JADE,40)
	for i in 60:
		var axis := Basis(Z,TAU*i/60.0)
		var major := i%5==0
		var shape := Vector3(0.348,0.123,0.046) if major else Vector3(0.136,0.032,0.034)
		_block(face+axis.x*2.811-Z*0.10,shape,BONE if major else GOLD,GLOW if major else METAL,axis)
		if major:
			_block(face+axis.x*2.337-Z*0.087,Vector3(0.129,0.129,0.038),KEY,GLOW,axis*Basis(Z,PI*0.25))
	_hand(face-Z*0.26,2.51,0.097,-0.107,-0.76)
	_hand(face-Z*0.44,1.87,0.152,-0.00892,1.12)
	_ring(_kit,face-Z*0.53,0.289,0.14,0.34,COPPER,18)
	_block(face-Z*0.73,Vector3(0.28,0.28,0.32),BONE,GLOW,Basis(Z,PI*0.25))
	_block(Vector3(0,0.21,1.23),Vector3(20,0.42,1.45),TEAL)
	_block(Vector3(0,0.43,0.57),Vector3(20,0.052,0.12),DULL,METAL)
	_glass(Vector3(0,2.11,2.47),Vector2(5.39,3.69))
	for s in [-1,1]:
		_block(Vector3(s*2.73,2.19,2.29),Vector3(0.14,3.92,0.32),DULL,METAL)
		_bar(Vector3(s*2.73,4.16,2.29),Vector3(0,4.62,2.29),0.137,DULL,METAL)
	_block(Vector3(0,12.95,1.67),Vector3(20.4,0.28,1.08),JADE)


func _shaft(p: Vector3, h: float) -> void:
	_block(p+U*h*0.5,Vector3(0.72,h,0.75),BLACK)
	for i in 5:
		var x := (i-2)*0.141
		_block(p+U*h*0.5+Vector3(x,0,-0.38),Vector3(0.097,h,0.18),TEAL if i%2==0 else DULL,METAL)
	for y: float in [0.194,0.68,h-0.71,h-0.19]:
		_block(p+U*y,Vector3(1.05,0.31,1.07),JADE)
		_block(p+U*(y+0.16),Vector3(1.09,0.059,1.08),COPPER,METAL)
	for s in [-1,1]:
		_bar(p+U*(h-1.99),p+U*h+X*s*1.26,0.18,TEAL)
		_bar(p+U*(h-2.29)-Z*0.15,p+U*h+X*s*1.54-Z*0.15,0.08,COPPER,METAL)


func _scale_tube(p: Vector3, h: float) -> void:
	# Calibrated rods in the alchemists' workshop.
	_block(p+U*h*0.5,Vector3(0.26,h,0.28),JADE,METAL)
	_block(p+U*h*0.5-Z*0.161,Vector3(0.087,h*0.96,0.055),AQUA,GLOW)
	for y: float in [0.22,h*0.23,h*0.73,h-0.15]:
		_block(p+U*y,Vector3(0.45,0.18,0.49),GOLD,METAL)
		_block(p+U*(y+0.15),Vector3(0.35,0.074,0.38),COPPER,METAL)


func _gallery() -> void:
	# Each standing pane is flanked by two angled mirrors. Broken
	# reflections reveal both clocks as one walks along the bevels.
	for j in 4:
		var x := (j-1.5)*6
		_glass(Vector3(x,5.53,2.41),Vector2(3.54,10.1))
		for s: float in [-1.0,1.0]:
			var offset := x+s*2.24
			_glass(Vector3(offset,5.53,2.13),Vector2(1.11,10.1),s*0.514)
			for edge: float in [1.76,2.73]:
				var at := Vector3(x+s*edge,5.51,2.24-(edge-1.76)*0.536)
				_block(at,Vector3(0.069,10.31,0.15),GOLD,METAL)
			_scale_tube(Vector3(x+s*2.06,0.47,1.06),7.46)
			for i in 4:
				var base := Vector3(x+s*(0.35+i*0.415),0.51,1.58)
				var h := 0.73+i*0.317
				_block(base+U*h*0.5,Vector3(0.37,h,0.33),TEAL)
				_block(base+U*h,Vector3(0.39,0.085,0.37),COPPER,METAL)
				_block(base+U*(h*0.5)-Z*0.18,Vector3(0.037,h*0.78,0.042),DULL,METAL)
			_bar(Vector3(x+s*1.74,8.7,1.86),Vector3(x,10.48,1.86),0.13,COPPER,METAL)
			_bar(Vector3(x+s*1.74,8.1,1.86),Vector3(x,9.88,1.86),0.05,COPPER,METAL)
		for i in 7:
			var top := Vector3(x+(i-3)*0.69,11.56,2.39)
			_block(top,Vector3(0.51,1.47,0.25),JADE)
			_block(top-Z*0.18,Vector3(0.16,1.32,0.13),KEY if i%2==0 else AQUA,GLOW)
	for i in 5:
		var x := (i-2)*6.0
		_shaft(Vector3(x,0,1.19),13.05)
	for y: float in [0.24,10.56,12.67]:
		_block(Vector3(0,y,1.55),Vector3(24.26,0.51,2.4),BLACK)
		_block(Vector3(0,y+0.26,0.428),Vector3(24.34,0.082,0.18),GOLD,METAL)
		_block(Vector3(0,y-0.12,0.29),Vector3(24.27,0.067,0.19),JADE)


func _prism_roof() -> void:
	# A long skylight through triangular cut glass. Do not cast any
	# false moving shadows onto the two halves of the puzzle.
	_block(Vector3(0,14.38,0),Vector3(29,0.34,25),DARK)
	for side: float in [-1.0,1.0]:
		for i in 12:
			var a := Vector3(0,13.21+0.84*sin(i*0.23),side*(0.49+i*0.955))
			var tone := JADE if i%2==0 else TEAL
			_block(a,Vector3(27.3,0.41,0.95),tone)
			_block(a-U*0.25,Vector3(27.4,0.096,0.137),AQUA if i%4==0 else DULL,GLOW if i%4==0 else METAL)
		for j in 5:
			var x := (j-2)*6.0
			_bar(Vector3(x,12.8,0),Vector3(x,12.8,11.59*side),0.41,BLACK)
			for i in 4:
				var base := Vector3(x,12.49,i*side*2.7)
				_bar(base,base+Z*side*2.67,0.088,COPPER,METAL)
				_bar(base,base+Z*side*1.33+U*0.66,0.097,JADE)


## Only the observer's local drawing changes here. The shaft bearings,
## creatures, guard and duel clock do not depend on render cadence.
func _process(dt: float) -> void:
	if _stone == null:
		return
	_elapsed += dt
	for movement: Dictionary in _movements:
		var angle := _elapsed*float(movement.speed)+float(movement.offset)
		movement.model.rotation.z = sin(angle)*0.125 if movement.swing else angle
	_stone.set_shader_parameter("clock_s",_elapsed)
	_silver.set_shader_parameter("clock_s",_elapsed)
	if not wizards.is_empty():
		var w: Wizard = wizards[0]
		if is_instance_valid(w) and is_instance_valid(w.f) and is_instance_valid(w.f.torso):
			_stone.set_shader_parameter("student",w.f.torso.get_global_transform_interpolated().origin)
	var other := Vector3(0,-50,0)
	var d := get_node_or_null("CreatureDirector") as CreatureDirector
	if d != null:
		for a: Creature in d.active:
			if a.cid=="mirror_double" and a.alive and is_instance_valid(a.torso):
				other = a.torso.get_global_transform_interpolated().origin
				break
	_stone.set_shader_parameter("double_at",other)
