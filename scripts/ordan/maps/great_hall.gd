extends Courtyard
## Rector's final exam. DuelMatch still owns both ordinary wizard bodies,
## input, rules and round rebuilds. Scenery beyond the ward never collides.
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
const JOIST := "ms_joist_wood_325x25x15_v0"
const BOARD := "ms_board_panel_wood_65x5x100_v0"
const GALLERY_Y := 3.25
const PILLAR_Z := 3.75
const INK := Color("202234")
const SHADE := Color("36384b")
const STONE := Color("686578")
const LIMESTONE := Color("928a83")
const IVORY := Color("bbac96")
const BRONZE := Color("927052")
const GOLD := Color("c09a63")
const LIGHT := Kit.Surface.LAMP
const METAL := Kit.Surface.COPPER
var _kit: Kit
var _silk: ShaderMaterial
var _raised := false
var _freed: Dictionary = {}


## Pass [null, GreatHall.rector_look()] to spawn_duelists(). Null preserves
## the local save for seat 0. Every setting for seat 1 is a catalogue id.
static func rector_look() -> Dictionary:
	return LookData.clean({"name":"Rector","frame":"spare","face":"old_fine","hat":"wide_fold",
		"skin":"s4","hair_c":"silver","iris":"grey","robe":"slate","trim":"old_gold",
		"lining":"indigo_grey","sash":"plum","boots":"tan","felt":"slate","band":"old_gold","wood":"walnut"})


## Once, on winning the match. The banners share one material per court.
func lift_banners() -> void:
	if _raised or _silk == null:
		return
	_raised = true
	var rise := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	rise.tween_method(_raise_cloth,0.0,1.0,1.15)


func _raise_cloth(f: float) -> void:
	_silk.set_shader_parameter("salute",f)


func build(headless_: bool) -> void:
	_stage_duel(headless_)
	name = "GreatHall"
	structure = Structure.attach(self,not headless)
	_mosaic()
	ward = AcademyWard.build(self,{"x0":-HALF_X,"x1":HALF_X,"z0":-HALF_Z,"z1":HALF_Z,
			"floor_y":-Tuning.f("floor.tile_t_m")},not headless)
	ward.wizards = wizards
	_spawns()
	_colonnade()
	_galleries()
	structure.finalize()
	cam = Camera3D.new()
	cam.name = "GreatHallOverview"
	add_child(cam)
	cam.position = Vector3(-10.45,3.35,2.7)
	cam.look_at(Vector3(2.6,2.25,0))
	cam.current = true
	if not headless:
		_illuminate()
		_nave()
	sound = SoundDirector.attach(self)


## A toppled wizard can start his rise against a vertical ward while
## the ground is still out of reach. Give either duellist one ordinary
## separation impulse per fall and let gravity finish the descent.
func _physics_process(dt: float) -> void:
	if not is_instance_valid(ward) or not is_instance_valid(rules) or rules.over:
		return
	for w: Wizard in wizards:
		if is_instance_valid(w) and is_instance_valid(w.f):
			_free_rise(w.f,dt)


func _free_rise(f: Fighter,dt: float) -> bool:
	var fid := f.get_instance_id()
	if f.on_ground or f.air_time < Tuning.f("knockback.flight_s"):
		_freed.erase(fid)
		return false
	if _freed.has(fid) or not f.alive or f.untouchable or f.petrified or f.jump_t > 0.0:
		return false
	if f.state != "rising" and (f.state != "down" or f.down_timer > dt or not f.can_stand()):
		return false
	if not is_instance_valid(f.torso) or f.torso.freeze or f.torso.gravity_scale <= 0.0 or f.gravity <= 0.0:
		return false
	if is_instance_valid(f.grabbed_by) or knock.flights.has(fid) or knock.gripped(f):
		return false
	if RuneTrap.has_status(f,"floating") or RuneTrap.has_status(f,"hung"):
		return false
	var pos := f.torso.global_position
	var wall := ward.nearest(pos)
	if not is_equal_approx(pos.y,wall.y) or pos.distance_to(wall) > f.torso_y:
		return false
	# Test actual support, including the breakable gallery and rubble.
	if not f._ground_ray(get_world_3d().direct_space_state,pos).is_empty():
		return false
	var speed := Tuning.f("knockback.rise_part_mps")
	var velocity := Knockback.com_velocity(f)
	if velocity.length() >= speed:
		return false
	var inward := (pos-wall).normalized()
	if inward.is_zero_approx() or inward.dot(pos) >= 0.0:
		return false
	var push := Knockback._cap(f,inward * minf(speed,speed-velocity.dot(inward)))
	if push.is_zero_approx():
		return false
	_freed[fid] = true
	f.fall(Tuning.f("knockback.rise_wait_s"),true)
	for part: VoxelPart in f.parts:
		if is_instance_valid(part) and not part.severed and not part.missing and not part.freeze:
			part.apply_central_impulse(push*part.mass)
	return true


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
		plate.shader = preload("res://scripts/ordan/maps/great_hall_floor.gdshader")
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



## Use the same whole-shaft collapse as the standard courtyard. A 4.5 m
## shaft reaches across the centre line when struck toward the lane.
func _colonnade() -> void:
	Breakable.warm("ac_column",true)
	for side: float in [-1.0,1.0]:
		for x: float in [-4.0,0.0,4.0]:
			var at := Vector3(x,0,side*PILLAR_Z)
			var pillar := Breakable.make(self,"ac_column","marble",at,0,_cyl(0.32,4.5),
				U*2.25,[],{},not headless,Tuning.f("cover.column_hp_mul"))
			pillar.name = "Column"
			pillar.solid_rubble = true
			pillar.topples = 4.5/0.64 >= Tuning.f("cover.topple_ratio")
			columns.append(pillar)


## Joists socketed in the side walls carry independent strips of oak.
## Breaking both neighbours drops a bay through Structure's normal creak,
## wake and fall sequence. Both flanking lanes stay open underneath.
func _galleries() -> void:
	Breakable.warm(JOIST,true)
	Breakable.warm(BOARD,true)
	for side: float in [-1.0,1.0]:
		var beams := PackedInt32Array()
		for i in 11:
			var p := Vector3(i-5,GALLERY_Y-0.175,side*(HALF_Z-1.625))
			beams.append(_timber(JOIST,p,Vector3(3.25,0.25,0.15),PackedInt32Array()))
		for i in 10:
			var supports := PackedInt32Array([beams[i],beams[i+1]])
			for course in 5:
				var z := side*(HALF_Z-(course+0.5)*0.65)
				var p := Vector3(i-4.5,GALLERY_Y-0.025,z)
				_timber(BOARD,p,Vector3(0.65,0.05,1.0),supports)
	if structure.draw != null:
		structure.draw.build()


func _timber(model: String, at: Vector3, size: Vector3, supports: PackedInt32Array) -> int:
	var volume := size.x*size.y*size.z
	var hp := clampf(volume/Tuning.f("masonry.hp_ref_m3"),Tuning.f("masonry.hp_scale_min"),Tuning.f("masonry.hp_scale_max"))
	var b := Breakable.make(self,model,"wood",at,PI*0.5,_box(size),Vector3.ZERO,[],{},false,hp)
	b.solid_rubble = true
	b.masonry = true
	b.family = "joist" if model == JOIST else "board_panel"
	b.litres_total = volume*1000.0
	b.local_box = AABB(-size*0.5,size)
	b.set_meta("tag","gallery")
	b.add_to_group("flammable")
	var id := structure.register(b,supports,1,-1,supports.is_empty(),PackedInt32Array(),PackedInt32Array(),b.family)
	if structure.draw != null:
		structure.draw.add(id,model,b.global_transform)
	return id


func _illuminate() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = INK
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("cad3ed")
	env.ambient_light_energy = 0.39
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.97
	env.fog_enabled = true
	env.fog_light_color = Color("36384b")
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
	key.light_color = Color("ffe5c5")
	key.light_energy = 0.94
	key.shadow_enabled = true
	key.directional_shadow_max_distance = 34.0
	key.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	add_child(key)
	key.look_at_from_position(Vector3(-3,10,-8),Vector3.ZERO)
	var rim := DirectionalLight3D.new()
	rim.light_color = Color("b3d3e8")
	rim.light_energy = 0.59
	add_child(rim)
	rim.look_at_from_position(Vector3(5,4,8),Vector3.ZERO)
	for sign_z: float in [-1.0,1.0]:
		for sign_x: float in [-1.0,1.0]:
			_sconce(Vector3(6.3*sign_x,4.7,sign_z*7.1),Color("ffd1a3"),3.45,7.8)
		_sconce(Vector3(sign_z*9.8,5.1,0),Color("ffcfa3"),3.6,10.2)


func _sconce(p: Vector3, tint: Color, power: float, radius: float) -> void:
	var light := OmniLight3D.new()
	light.position = p
	light.light_color = tint
	light.light_specular = 0.19
	light.light_energy = power
	light.omni_range = radius
	add_child(light)




## Cross ribs spring from the walls above the gallery. No decorative
## geometry is attached to the free-standing columns in the duel lane.
func _nave() -> void:
	_kit = Kit.new()
	_kit.name = "HighVault"
	add_child(_kit)
	_silk = ShaderMaterial.new()
	_silk.shader = preload("res://scripts/ordan/maps/great_hall_banner.gdshader")
	var rose := ShaderMaterial.new()
	rose.shader = preload("res://scripts/ordan/maps/great_hall_glass.gdshader")
	_kit._block(-U*0.45,Vector3(29,0.55,25),SHADE)
	_kit._block(U*18.5,Vector3(29,0.64,25),INK)
	for side: float in [-1.0,1.0]:
		_kit._frame = Transform3D(Basis(U,side*PI*0.5),X*side*HALF_X)
		_end_wall(rose)
		_kit._flush(0 if side<0 else 1)
		_kit._frame = Transform3D(Basis(U,0 if side>0 else PI),Z*side*HALF_Z)
		_side_wall()
		_kit._flush(2 if side<0 else 3)
	_kit._frame = Transform3D.IDENTITY
	for i in range(-2,3):
		var p := X*i*5.95+U*10.8
		for side: float in [-1.0,1.0]:
			for j in 12:
				var f := j/12.0
				var g := (j+1)/12.0
				var a := p+Z*side*(10.0-10.0*f*f)+U*6.8*f
				var b := p+Z*side*(10.0-10.0*g*g)+U*6.8*g
				_kit._strut(a,b,0.47,STONE)
				_kit._strut(a-U*0.26,b-U*0.26,0.105,GOLD,METAL)
		_kit._block(p+U*6.75,Vector3(0.72,1.1,0.72),BRONZE,METAL)
	_kit._flush(4)


func _backing(span: float) -> void:
	_kit._block(U*9.0+Z*1.32,Vector3(span,19,0.58),SHADE)
	for h: float in [0.28,3.16,11.78,12.44,16.9]:
		_kit._block(U*h+Z*0.69,Vector3(span,0.44,0.91),STONE)
		_kit._block(U*(h+0.21)+Z*0.57,Vector3(span,0.088,0.79),GOLD,METAL)


func _side_wall() -> void:
	_backing(27.0)
	for i in range(-2,3):
		var p := X*5.95*i
		_pier(p)
		if abs(i)<2:
			_banner(p+Vector3(0,8.82,0.23),1.82,6.55)
		if i<2:
			_lancet(p+X*2.975,4.54)
	# The wood returns into an unbroken course just outside the ward.
	_kit._block(Vector3(0,GALLERY_Y-0.19,0.19),Vector3(10.46,0.36,0.37),BRONZE)
	for i in 11:
		_kit._block(Vector3(i-5,GALLERY_Y-0.47,0.35),Vector3(0.28,0.64,0.69),LIMESTONE)


func _end_wall(rose: ShaderMaterial) -> void:
	_backing(23.0)
	for side: float in [-1.0,1.0]:
		_lancet(X*side*7.25,3.82)
		_pier(X*side*4.92)
		_banner(Vector3(side*4.91,7.02,0.23),2.03,7.16)
		_sunlamp(Vector3(side*3.36,2.34,0.64))
	# The pale, quiet ashlar below the rose keeps the Rector legible at 12 m.
	for i in 8:
		for j in range(-3,4):
			var p := Vector3(j*1.52+0.38*(1 if i%2 else -1),0.23+i*0.55,0.86)
			_kit._block(p,Vector3(1.511,0.542,0.35),LIMESTONE.lerp(IVORY,0.14+0.09*cos(i*19+j)))
	_kit._block(Vector3(0,4.38,0.71),Vector3(9.95,0.26,0.54),IVORY)
	_kit._block(Vector3(0,4.22,0.72),Vector3(9.91,0.06,0.46),GOLD,METAL)
	var centre := Vector3(0,8.14,0.82)
	_fabric(rose,centre,Vector2(7.08,7.08),1)
	for j in 48:
		var a := Vector3(cos(TAU*j/48),sin(TAU*j/48),0)
		var b := Vector3(cos(TAU*(j+1)/48),sin(TAU*(j+1)/48),0)
		_kit._strut(centre+a*3.53-Z*0.11,centre+b*3.53-Z*0.11,0.23,IVORY)
		_kit._strut(centre+a*3.41-Z*0.25,centre+b*3.41-Z*0.25,0.071,GOLD,METAL)
		if j%3 == 0:
			_kit._strut(centre+a*3.52-Z*0.21,centre+a*3.76-Z*0.21,0.15,BRONZE,METAL)


func _pier(p: Vector3) -> void:
	for i in range(-1,2):
		_kit._block(p+Vector3(i*0.34,8.45,0.7),Vector3(0.33,17.7,0.54),LIMESTONE if i==0 else STONE)
	for h: float in [0.32,3.11,11.72,12.27,16.85]:
		_kit._block(p+Vector3(0,h,0.68),Vector3(1.34,0.44,0.99),LIMESTONE)
		_kit._block(p+Vector3(0,h+0.19,0.67),Vector3(1.39,0.087,1.04),GOLD,METAL)


func _lancet(base: Vector3, w: float) -> void:
	_kit._block(base+Vector3(0,6.37,0.875),Vector3(w,13.47,0.24),INK)
	for i in range(-3,4):
		var p := base+Vector3(i*w/7.0,3.72,0.709)
		var h := 7.92-0.19*i*i
		for j in 6:
			var tint := Color("f0c293").lerp(Color("597b9c"),(j+0.5)/6.0)
			_kit._block(p+U*h*(j+0.5)/6,Vector3(w/7.0-0.083,h/6.0-0.065,0.073),tint,LIGHT)
		_kit._block(p+U*h*0.5+X*w/14.0-Z*0.035,Vector3(0.031,h,0.073),BRONZE,METAL)
	for side: float in [-1.0,1.0]:
		var cornice := base+Vector3(side*w*0.49,6.52,0.57)
		_kit._block(cornice,Vector3(0.15,6.32,0.17),IVORY)
		for j in 8:
			var f := j/8.0
			var g := (j+1)/8.0
			var a := Vector3(w*side*0.49*(1-f*f),2.54*f,0)
			var b := Vector3(w*side*0.49*(1-g*g),2.54*g,0)
			_kit._strut(base+Vector3(0,9.65,0.56)+a,base+Vector3(0,9.65,0.56)+b,0.153,IVORY)
	_sunlamp(base+Vector3(0,1.86,0.6))


func _sunlamp(p: Vector3) -> void:
	_kit._block(p,Vector3(0.31,0.78,0.32),Color("f7c679"),LIGHT)
	for side: float in [-1.0,1.0]:
		_kit._block(p+U*side*0.424,Vector3(0.48,0.118,0.46),GOLD,METAL)
		_kit._block(p+X*side*0.125-Z*0.16,Vector3(0.03,0.78,0.044),BRONZE,METAL)
		_kit._strut(p+U*side*0.43,p+U*side*0.91,0.12,BRONZE,METAL)


func _banner(p: Vector3, w: float, h: float) -> void:
	_kit._block(p+U*h*0.5,Vector3(w+0.42,0.094,0.105),GOLD,METAL)
	_fabric(_silk,p,Vector2(w,h),28)


func _fabric(material: ShaderMaterial, p: Vector3, size: Vector2, density: int) -> void:
	var canvas := QuadMesh.new()
	canvas.size = size
	canvas.subdivide_width = density
	canvas.subdivide_depth = density
	canvas.material = material
	var view := MeshInstance3D.new()
	view.mesh = canvas
	view.transform = _kit._frame*Transform3D(Basis(U,PI),p)
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	view.extra_cull_margin = 1.4
	add_child(view)
