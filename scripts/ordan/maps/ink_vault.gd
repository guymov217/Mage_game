extends Courtyard
## Chapter five. The flooded scriptorium under the Great Library.
## Winged bronze pens and the outer galleries are across the spell ward.
## Inside, wet ink pools in the joints of real, breakable paving. Keep
## both the whale's active gates and its moving wake out in the open.
const Kit := preload("res://scripts/ordan/maps/garden_views.gd")
const CELL := 2.0
const COLS := 12
# The boss's wall gate lies 9 cm inside the sixteen metre courtyard.
const ROWS := 8
const HALF_X := COLS*CELL*0.5
const HALF_Z := ROWS*CELL*0.5
const SLAB := "ms_slab_stone_200x20x200_v0"
const U := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK
const ROCK := Color("343952")
const BLUE := Color("445c70")
const LAPIS := Color("244059")
const DEPTH := Color("101d31")
const PATINA := Color("396271")
const METAL := Color("ad7447")
const GOLD := Color("e2ad68")
const FLAME := Color("ffbe66")
const WICK := Color("fff1c2")
const DEW := Color("90f3f0")
const BRASS := Kit.Surface.COPPER
const GLOW := Kit.Surface.LAMP
var _kit: Kit


func build(headless_: bool) -> void:
	trial_room = true
	_stage_duel(headless_)
	name = "InkVault"
	structure = Structure.attach(self,not headless)
	_ink_floor()
	ward = AcademyWard.build(self,{"x0":-HALF_X,"x1":HALF_X,"z0":-HALF_Z,"z1":HALF_Z,
			"floor_y":-Tuning.f("floor.tile_t_m")},not headless)
	ward.wizards = wizards
	_spawns()
	_dry_stores()
	structure.finalize()
	cam = Camera3D.new()
	cam.name = "VaultOverview"
	add_child(cam)
	cam.position = Vector3(-10.25,4.28,4.3)
	cam.look_at(Vector3(2.84,3.28,0))
	cam.current = true
	if not headless:
		_illuminate()
		_cistern()
	sound = SoundDirector.attach(self)


## The shallow film is part of each tile. Nothing remains suspended
## over a damaged slab and every patch of wet ground is walkable.
func _ink_floor() -> void:
	var depth := Tuning.f("floor.tile_t_m")
	var extent := Vector2(HALF_X,HALF_Z)
	floor_body = FloorLayer.build(self,Rect2(-extent,extent*2),-depth,not headless)
	var tile := Vector3(CELL,depth,CELL)
	var mesh := BoxMesh.new()
	mesh.size = tile
	if not headless:
		_on_ground_layer(floor_body)
		var plate := ShaderMaterial.new()
		plate.shader = preload("res://scripts/ordan/maps/ink_vault_floor.gdshader")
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


func _dry_stores() -> void:
	# Casks, high scroll racks and crates between the arches. Keep even the
	# widest side of the fittings outside the 16 m wide pool court.
	for sx: float in [-1.0,1.0]:
		for sz: float in [-1.0,1.0]:
			var row := Vector3(sx*9.8,0,sz*6.48)
			var yaw := -sx*PI*0.5
			var rack := Breakable.make(self,"lib_scroll_rack","wood",row,yaw+sx*sz*0.18,
					_box(Vector3(1.0,1.6,0.45)),U*0.8,[],{},not headless,Tuning.f("lib.prop_hp_mul"))
			rack.set_meta("burn_mul",Tuning.f("lib.paper_burn_mul"))
			rack.set_meta("material","paper")
			columns.append(rack)
			var cask := Breakable.make(self,"hub_barrel","wood",row-X*sx*0.85-Z*sz*0.33,
					yaw,_cyl(0.34,0.90),U*0.45,[],{},not headless)
			var crate := Breakable.make(self,"hub_crate","wood",row+X*sx*0.67-Z*sz*1.03,
					yaw+0.16,_box(Vector3.ONE*0.8),U*0.4,[],{},not headless)
			low_walls.append(cask)
			low_walls.append(crate)
			for prop: Breakable in [rack,cask,crate]:
				prop.add_to_group("flammable")
				prop.solid_rubble = true
	for model in ["lib_scroll_rack","hub_barrel","hub_crate"]:
		Breakable.warm(model,true)


func _illuminate() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = DEPTH
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("a6bedf")
	env.ambient_light_energy = 0.43
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.96
	env.fog_enabled = true
	env.fog_light_color = Color("20456b")
	env.fog_density = 0.007
	env.glow_enabled = true
	env.glow_intensity = 0.57
	env.glow_hdr_threshold = 1.25
	env.glow_bloom = 0.018
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	var key := DirectionalLight3D.new()
	key.name = "ShaftLight"
	key.light_color = Color("ffe1bb")
	key.light_energy = 0.97
	key.shadow_enabled = true
	key.directional_shadow_max_distance = 34.0
	key.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	add_child(key)
	key.look_at_from_position(Vector3(-7,13,-5),Vector3.ZERO)
	var edge := DirectionalLight3D.new()
	edge.light_color = Color("98d9ff")
	edge.light_energy = 0.66
	add_child(edge)
	edge.look_at_from_position(Vector3(8,3.9,3.5),Vector3.ZERO)
	for side: float in [-1.0,1.0]:
		_lamp(Vector3(7.5*side,5.5,0),Color("92d6f2"),4.1,10.2)
		_lamp(Vector3(0,6.7,side*5.7),Color("ffddaf"),2.0,8.5)


func _lamp(at: Vector3, hue: Color, power: float, reach: float) -> void:
	var lamp := OmniLight3D.new()
	lamp.light_color = hue
	lamp.light_energy = power
	lamp.light_specular = 0.22
	lamp.omni_range = reach
	lamp.position = at
	add_child(lamp)


## Chambers use local XY coordinates; +Z runs away from the playable
## platform. Each elevation shares the college's batched masonry toolkit.
func _cistern() -> void:
	_kit = Kit.new()
	_kit.name = "DrownedArchive"
	add_child(_kit)
	var liquid := PlaneMesh.new()
	liquid.size = Vector2(73,63)
	var ink := ShaderMaterial.new()
	ink.shader = preload("res://scripts/ordan/maps/ink_vault_floor.gdshader")
	ink.set_shader_parameter("open_water",true)
	liquid.material = ink
	var pool := MeshInstance3D.new()
	pool.name = "FoundersInk"
	pool.mesh = liquid
	pool.position.y = -0.25
	pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_kit.add_child(pool)
	for i in 4:
		var axial := i%2==1
		var axes := Basis(U,i*PI*0.5)
		_kit._frame = Transform3D(axes,axes*Z*(HALF_X if axial else HALF_Z))
		if axial:
			_throat()
		else:
			_sluices()
		_kit._flush(i)
	_kit._frame = Transform3D.IDENTITY
	_roof_ribs()
	_kit._flush(4)


func _block(p: Vector3, size: Vector3, tint: Color, kind := 0, axes := Basis.IDENTITY) -> void:
	_kit._block(p,size,tint,kind,axes)


func _bar(a: Vector3,b: Vector3, width: float, tint: Color, kind := 0) -> void:
	_kit._strut(a,b,width,tint,kind)


func _pier(p: Vector3,h: float,w: float) -> void:
	_block(p+U*(h-0.65)*0.5,Vector3(w*0.83,h+0.65,w*0.83),ROCK)
	for i in 4:
		var a := X.rotated(U,TAU*i/4)
		var b := a.cross(U)
		_block(p+(a+b)*w*0.38+U*h*0.5,Vector3(0.22*w,h,0.22*w),BLUE)
		_block(p+(a+b)*w*0.48+U*h*0.5,Vector3(0.046*w,h,0.046*w),METAL,BRASS)
	for y: float in [0.23,0.78,h-0.73,h-0.25]:
		_block(p+U*y,Vector3(w*1.16,0.32,w*1.16),BLUE)
		_block(p+U*(y+0.18),Vector3(w*1.19,0.067,w*1.19),GOLD,BRASS)
	for i in 3:
		_block(p+U*(h*0.5+i*0.1),Vector3(w,0.05,w),METAL,BRASS)


func _arch(center: Vector3,r: float,stretch: float,depth: float,accent: bool) -> void:
	var n := 24
	for j in n:
		var a := PI*j/n
		var b := PI*(j+1)/n
		var dir := Vector3(cos(a),sin(a)*stretch,0)
		var dir2 := Vector3(cos(b),sin(b)*stretch,0)
		var p := center+dir*r
		var q := center+dir2*r
		var slope := atan2(q.y-p.y,q.x-p.x)
		var axis := Basis(Z,slope)
		_block((p+q)*0.5,Vector3(p.distance_to(q)+0.03,0.58,depth),BLUE if j%3 else ROCK,0,axis)
		var near := center-Z*(depth*0.5+0.026)
		for k: float in [-0.32,0.32]:
			_bar(near+dir*(r+k),near+dir2*(r+k),0.069,GOLD if accent else PATINA,BRASS)
		if accent and j%3==0:
			_block(near+dir*r-Z*0.056,Vector3(0.15,0.15,0.09),FLAME,GLOW,Basis(Z,PI*0.25))


func _throat() -> void:
	# The central series of arches steps down to a distant gilded weir.
	# Keep a bank of shadow between the paper-white whale eye and the falling ink.
	_block(Vector3(0,8.3,19.5),Vector3(21,19,1.0),DEPTH)
	for i in 4:
		var z: float = [1.42,5.4,10.5,16.0][i]
		var r := 6.32-0.75*i
		var h := 5.94-0.43*i
		_arch(Vector3(0,h,z),r,1.12,1.07,i<2)
		for s: float in [-1.0,1.0]:
			_pier(Vector3(s*r,0,z),h,1.36)
			_block(Vector3(s*(r+2.77),7.1,z+0.77),Vector3(5.21,16.6,1.32),LAPIS)
			_lantern(Vector3(s*(r-0.44),3.56-i*0.38,z-0.84),0.91-i*0.085,i==0)
	_block(Vector3(0,15.47,2.55),Vector3(18,6.0,1.4),ROCK)
	for s: float in [-1.0,1.0]:
		_quill(s)
		_lamp(_kit._frame*Vector3(s*3.8,3.55,1.1),Color("9accdf"),3.25,8.6)
		_fall(Vector3(s*5.28,2.74,6.2),Vector2(0.72,6.0))
		_chain(Vector3(s*6.4,6,1.2),s*X,6.6,0.09)
	_fall(Vector3(0,3.93,17.85),Vector2(4.1,8.64))
	_block(Vector3(0,8.33,17.9),Vector3(4.7,0.29,0.53),GOLD,BRASS)
	_nib(Vector3(0,8.36,14.8),2.16)


func _sluices() -> void:
	# A dark non-luminous seal seat behind the +Z wall blot. The only bright
	# mark at its centre is the spell target belonging to the encounter.
	_block(Vector3(0,4.4,0.83),Vector3(5.0,9.32,1.05),LAPIS)
	for s: float in [-1.0,1.0]:
		for h in 4:
			_block(Vector3(s*(1.88+h*0.12),3.8,0.29),Vector3(0.058,7.9,0.16),
					METAL if h%2 else PATINA,BRASS)
		for x: float in [2.69,7.78,12.94]:
			_pier(Vector3(s*x,0,1.0),6.5,1.38)
			if x<10:
				_lantern(Vector3(s*(x+0.92),3.78,0.54),0.83,true)
		for i in 2:
			var x := s*(5.24+i*5.14)
			_arch(Vector3(x,6.44,0.93),2.53,1.31,1.05,true)
			_arch(Vector3(x,5.38,5.5),2.21,1.12,1.05,false)
			_fall(Vector3(x,3.16,5.3),Vector2(1.08,6.97))
			for j in [-1,1]:
				_pier(Vector3(x+2.1*j,0,5.5),5.4,0.78)
		_block(Vector3(s*7.1,5.7,7.56),Vector3(13.75,13.0,1.2),DEPTH)
		_block(Vector3(s*7.3,12.7,1.83),Vector3(14.3,6.0,1.6),BLUE)
	_arch(Vector3(0,6.44,0.93),2.65,1.31,1.05,true)
	_nib(Vector3(0,7.23,0.23),0.91)


## Hanging copper links alternate open and edge-on, like real chain.
func _chain(p: Vector3,axis: Vector3,h: float,w: float) -> void:
	var count := maxi(2,roundi(h/(w*3.76)))
	var step := h/count
	for i in count:
		var a := p+U*(i*step)
		var b := a+U*(step+w*0.33)
		var d := (axis if i%2==0 else axis.cross(U))*w*1.24
		_bar(a+d,b+d,w,METAL,BRASS)
		_bar(a-d,b-d,w,METAL,BRASS)
		_bar(a-d,a+d,w,GOLD,BRASS)
		_bar(b-d,b+d,w,METAL,BRASS)


func _lantern(p: Vector3,s: float,lit: bool) -> void:
	var span := Vector3(0.42,0.78,0.42)*s
	_block(p,span,FLAME,GLOW)
	for side: float in [-1.0,1.0]:
		_block(p+U*side*0.42*s,Vector3(0.61,0.08,0.61)*s,METAL,BRASS)
		_block(p+U*side*0.49*s,Vector3(0.44,0.06,0.44)*s,GOLD,BRASS)
		_block(p+U*side*0.56*s,Vector3(0.27,0.13,0.27)*s,ROCK)
		for edge: float in [-1.0,1.0]:
			_block(p+Vector3(side*0.21,0,edge*0.21)*s,Vector3(0.049,0.81,0.049)*s,DEPTH)
		_block(p+U*side*0.23*s,Vector3(0.45,0.036,0.45)*s,METAL)
	_block(p-Z*0.224*s,Vector3(0.20,0.20,0.039)*s,WICK,GLOW,Basis(Z,PI*0.25))
	_block(p-U*0.71*s,Vector3(0.133,0.133,0.133)*s,GOLD,BRASS,Basis(Z,PI*0.25))
	_chain(p+U*0.60*s,X,2.91*s,0.071*s)
	if lit:
		_lamp(_kit._frame*(p-Z*1.34),Color("ffb15b"),3.4,6.8)


## The seal above the spillway is the tip of a fountain pen cut in gilt
## bronze. Its split and breathing hole must read against the far tunnel.
func _nib(p: Vector3,s: float) -> void:
	var tip := p-U*0.87*s
	var top := p+U*0.75*s
	_bar(tip,tip+U*0.74*s,0.045*s,FLAME,GLOW)
	for sign_x: float in [-1.0,1.0]:
		var shoulder := p+X*sign_x*0.53*s+U*0.13*s
		_bar(tip,shoulder,0.088*s,GOLD,BRASS)
		_bar(shoulder,top+X*(sign_x*0.28*s),0.091*s,GOLD,BRASS)
		_bar(top+X*(sign_x*0.28*s),top,0.11*s,GOLD,BRASS)
		_bar(p+U*0.24*s,p+X*(sign_x*0.18*s)+U*0.04*s,0.056*s,WICK,GLOW)
		_bar(p-U*0.14*s,p+X*(sign_x*0.18*s)+U*0.04*s,0.056*s,WICK,GLOW)
	_block(p+U*0.56*s,Vector3(0.66,0.077,0.09)*s,GOLD,BRASS)


func _spine(t: float,s: float) -> Vector3:
	var x := 2.57+1.15*t+1.55*t*t
	return Vector3(x*s,0.99+t*9.43,1.13+0.11*cos(t*PI))


func _quill(s: float) -> void:
	_nib(_spine(0,s),0.78)
	for k in 4:
		var t := 0.05+0.045*k
		_block(_spine(t,s),Vector3(0.38,0.084,0.39),GOLD,BRASS,Basis(Z,-0.15*s))
	for i in 35:
		var t := i/35.0
		var p := _spine(t,s)
		var q := _spine(t+1.0/35,s)
		_bar(p,q,0.165,METAL,BRASS)
		_bar(p-Z*0.092,q-Z*0.092,0.054,FLAME,GLOW)
		if i<8:
			continue
		for edge: float in [-1.0,1.0]:
			var f := (i-7)/28.0
			var spread: float = pow(sin(PI*f),0.68)*(1.04 if edge<0 else 0.77)
			if (i==17 or i==28) and edge>0:
				spread *= 0.29
			if (i==12 or i==23) and edge<0:
				spread *= 0.36
			var tangent := X*edge*s+U*(0.94-0.43*edge-0.46*f)
			var a := p+Z*0.039
			var b := a+tangent*spread
			var vane := PATINA.lerp(DEW,f*0.79+0.12*cos(i*1.84))
			_bar(a,b,0.208,vane if i%5 else GOLD,BRASS)
			_bar(a-Z*0.107,b-Z*0.107,0.035,DEW if edge<0 else GOLD,GLOW if i%4==0 else BRASS)
	var tie := _spine(0.57,s)
	_chain(tie+X*s*0.16,X,7.38,0.085)
	_chain(_spine(0.91,s)+X*s*0.17,X,3.62,0.097)
	# The inkwell, inside the pool beneath the split nib.
	for i in 16:
		var a := X.rotated(U,TAU*i/16)
		var b := X.rotated(U,TAU*(i+1)/16)
		var at := _spine(0,s)-U*0.96
		_bar(at+a*0.61,at+b*0.61,0.21,ROCK)
		_bar(at+a*0.59+U*0.105,at+b*0.59+U*0.105,0.057,GOLD,BRASS)


func _fall(p: Vector3,size: Vector2) -> void:
	var sheet := QuadMesh.new()
	sheet.size = size
	sheet.subdivide_width = 6
	sheet.subdivide_depth = 19
	var flow := ShaderMaterial.new()
	flow.shader = preload("res://scripts/ordan/maps/ink_vault_fall.gdshader")
	sheet.material = flow
	var view := MeshInstance3D.new()
	view.mesh = sheet
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_kit.add_child(view)
	view.transform = _kit._frame*Transform3D(Basis(U,PI),p)
	var source := p+U*(size.y*0.5)
	_block(source,Vector3(size.x+0.38,0.29,0.74),BLUE)
	_block(source-U*0.156,Vector3(size.x+0.22,0.046,0.68),GOLD,BRASS)
	_block(source-U*0.229,Vector3(size.x,0.079,0.44),DEW,GLOW)


func _roof_ribs() -> void:
	# Vault high enough to let a full breach read against the ceiling.
	for i in 20:
		var a := i*PI/20
		var b := (i+1)*PI/20
		var p := Vector3(0,11.89+sin(a)*5.8,9.54*cos(a))
		var q := Vector3(0,11.89+sin(b)*5.8,9.54*cos(b))
		var tilt := Basis(X,-atan2(q.y-p.y,q.z-p.z))
		_block((p+q)*0.5,Vector3(28.5,0.33,p.distance_to(q)+0.046),LAPIS if i%2 else DEPTH,0,tilt)
		for x in range(-12,13,4):
			var shift := X*x-U*0.18
			_bar(p+shift,q+shift,0.32,BLUE)
			_bar(p+shift-U*0.17,q+shift-U*0.17,0.068,METAL,BRASS)
		if i%5==0:
			_block(p-U*0.21,Vector3(27.8,0.17,0.16),METAL,BRASS)
	for side: float in [-1.0,1.0]:
		_lantern(Vector3(side*6,13.55,0),1.32,false)
