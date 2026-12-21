extends "res://scripts/ordan/maps/garden_views.gd"
## Ornamental geometry is always beyond the ward or rides a breakable.
## Reuse the college's batched brass, stone, luminous and glass surfaces.
const U := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK
const SLATE := Color("43485f")
const INDIGO := Color("252941")
const LAPIS := Color("315787")
const TEAL := Color("31767c")
const AQUA := Color("84edff")
const IVORY := Color("ffeab5")
const FIRE := Color("ff9231")
const STARS := Color("bed8ff")
var _wheels: Array = []
var _fires: Array[Node3D] = []
var _clock := 0.0
var _batch_id := 0


func compose(court: Courtyard, radius: float) -> void:
	_rng.seed = 283023
	_dusk()
	_cliffs()
	_masonry(radius)
	_horizon()
	_canopy()
	_braziers(court)
	_inlay(court)


func _dusk() -> void:
	var dome := ShaderMaterial.new()
	dome.shader = preload("res://scripts/ordan/maps/env_sky.gdshader")
	for key in ["zenith","horizon","moon_side","cloud_color","moon_color"]:
		var palette := {"zenith":"070a26","horizon":"37255b","moon_side":"224b7d",
			"cloud_color":"222d5b","moon_color":"fff4dd"}
		dome.set_shader_parameter(key,Color(palette[key]))
	dome.set_shader_parameter("moon_radius_deg",3.05)
	dome.set_shader_parameter("sky_gain",0.53)
	dome.set_shader_parameter("moon_gain",2.15)
	dome.set_shader_parameter("star_gain",17.0)
	dome.set_shader_parameter("halo_gain",0.43)
	dome.set_shader_parameter("cloud_cover",0.18)
	dome.set_shader_parameter("cloud_drift",0.0006)
	var vault := Sky.new()
	vault.sky_material = dome
	vault.radiance_size = Sky.RADIANCE_SIZE_64
	var env := Environment.new()
	env.sky = vault
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("98abe1")
	env.ambient_light_energy = 0.37
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.13
	env.fog_enabled = true
	env.fog_light_color = Color("343965")
	env.fog_density = 0.0063
	env.fog_height = -8.0
	env.fog_height_density = 0.12
	env.fog_sky_affect = 0.0
	env.glow_enabled = true
	env.glow_intensity = 0.57
	env.glow_hdr_threshold = 1.19
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	var moon := DirectionalLight3D.new()
	moon.name = "Moon"
	moon.light_color = Color("c7dcff")
	moon.light_energy = 0.82
	moon.shadow_enabled = true
	moon.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	moon.directional_shadow_max_distance = 34.0
	add_child(moon)
	moon.look_at_from_position(Vector3(34,8.7,4),Vector3.ZERO)
	var warm := DirectionalLight3D.new()
	warm.name = "LanternFill"
	warm.light_color = Courtyard.TRIAL_FILL_COLOR
	warm.rotation_degrees = Vector3(-36,-104,0)
	warm.light_energy = Tuning.f("court.trial_fill_energy")
	add_child(warm)


## Every moving mechanism owns only a handful of meshes. Rotating a ring
## updates one transform, not hundreds of individual components.
func _commit(parent: Node3D = null) -> void:
	var first := get_child_count()
	_flush(_batch_id)
	_batch_id += 1
	if parent != null:
		while get_child_count() > first:
			get_child(first).reparent(parent,false)


func _gear(id: String, p: Vector3, axis: Basis, spin: float) -> Node3D:
	var n := Node3D.new()
	n.name = id
	n.transform = Transform3D(axis,p)
	n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(n)
	_wheels.append([n,axis,spin])
	return n


func _star(p: Vector3, size: float, col: Color, axes := Basis.IDENTITY) -> void:
	_block(p, Vector3(0.28,1.5,0.28)*size,col,Surface.LAMP,axes)
	_block(p, Vector3(1.20,0.23,0.29)*size,col,Surface.LAMP,axes)
	_block(p, Vector3.ONE*size*0.51,IVORY,Surface.LAMP,axes*Basis(Z,PI*0.25))


func _cliffs() -> void:
	# Night-blue mountains. Two overlapping ridges with irregular snowlines
	# leave a saddle facing east so the moon reads from the first spawn.
	for tier in 2:
		for i in 41:
			var a := TAU*(i+0.49*tier)/41.0
			var turn := Basis(U,a)
			var dist := 76.-tier*26.+_rng.randf_range(-4,5)
			var peak := _rng.randf_range(2.,18.)-tier*6.
			var opening := smoothstep(0.82,0.99,turn.z.dot(X))
			peak = lerpf(peak,2.0-tier*3.0,opening)
			var base := turn.z*dist
			var shade := INDIGO.lerp(Color("535f88"), _rng.randf_range(0.12,0.63))
			var fall := _rng.randf_range(-0.35,0.35)
			for band in 12:
				var span := (12.-band)*1.68
				var y := peak-(11-band)*2.55
				var pos := base + turn.x*(fall*band+_rng.randf_range(-0.65,0.65))
				var snow := band > 8 and peak > 7.0 and tier == 0
				var tone := shade.lightened(0.011*band)
				if snow:
					tone = Color("9babce").darkened(0.08*(11-band))
				_block(pos+U*y,Vector3(span*1.23+2.,2.84,span+1.8),tone,Surface.MASONRY,turn)
				_block(pos+U*(y-0.6)-turn.z*span*0.23,Vector3(span*0.74,2.86,span*0.76+1.0),
					tone.darkened(0.19),Surface.MASONRY,turn*Basis(U,0.26))
		_commit()


## The sloping base and the copper cornice are entirely below foot level.
func _masonry(radius: float) -> void:
	for i in 96:
		var axes := Basis(U,TAU*i/96.0)
		var p := axes.z*(radius-0.25)
		_block(p-U*0.27,Vector3(0.843,0.51,0.48),SLATE,Surface.MASONRY,axes)
		_block(p-U*0.52,Vector3(0.86,0.17,0.62),GOLD,Surface.COPPER,axes)
		_block(p-U*2.76-axes.z*0.76,Vector3(0.82,4.46,1.6),INDIGO,Surface.MASONRY,axes)
		_block(p-U*11.0-axes.z*2.35,Vector3(0.81,15.6,2.2),SLATE,Surface.MASONRY,axes)
		if i%4 == 0:
			_block(p-U*2.12,Vector3(0.58,3.42,0.54),COPPER,Surface.COPPER,axes)
			_block(p-U*1.48+axes.z*0.285,Vector3(0.16,0.75,0.12),CANDLE,Surface.LAMP,axes)
	_commit()


## A tall island with a lantern gallery and an accessible-looking summit.
## Islands are separated from the arena by open sky, outside the Ward.
func _tower(at: Vector3, r: float, roof: bool) -> void:
	var n := 24
	for i in n:
		var axes := Basis(U,TAU*i/n)
		var p := at+axes.z*r
		var w := TAU*r/n
		_block(p-U*14.,Vector3(w*1.08,27.6,0.7),SLATE.darkened(0.08*(i%3)),Surface.MASONRY,axes)
		for band in 3:
			var q := p - U*(0.25+3.73*band)
			_block(q,Vector3(w*1.19,0.28,1.15),PATINA,Surface.COPPER,axes)
			_block(q-U*0.18,Vector3(w*1.16,0.09,1.19),GOLD,Surface.COPPER,axes)
			_block(q-U*1.91+axes.z*0.36,Vector3(w*0.52,1.45,0.10),INDIGO,Surface.MASONRY,axes)
			if (i+2*band)%5 != 0:
				for k in [-1.0,1.0]:
					_block(q-U*1.86+axes.z*0.43+axes.x*w*0.105*k,Vector3(w*0.13,1.19,0.07),
						IVORY if (i+band)%3==1 else CANDLE,Surface.LAMP,axes)
		if roof:
			for band in 7:
				var u := sin(band*PI/14.)
				var span := sqrt(1.0-u*u)
				var q := at+axes.z*r*span+U*(u*r*0.81)
				_block(q,Vector3(w*span+0.21,r*0.23,0.59),TEAL.darkened(0.13*(i%2)),Surface.COPPER,axes)
				if i%3 == 0:
					_block(q+axes.z*0.31,Vector3(0.115,r*0.25,0.12),GOLD,Surface.COPPER,axes)
	if roof:
		_block(at+U*r*0.8,Vector3(r*0.52,0.29,r*0.52),GOLD,Surface.COPPER)
		_block(at+U*(r*0.8+1.14),Vector3(0.16,2.34,0.16),GOLD,Surface.COPPER)
		_star(at+U*(r*0.8+2.46),0.58,IVORY)
	else:
		for i in 4:
			_block(at-U*0.26,Vector3(r*1.86,0.54,r*1.86),SLATE,Surface.MASONRY,Basis(U,PI*i/8.0))


func _horizon() -> void:
	for i in 8:
		var axes := Basis(U,(i+0.5)*TAU/8.)
		var station := axes.z*(26.5 if i%2 else 29.5)
		station.y = 1.0 if i%2 else -0.85
		_tower(station,3.0,false)
		if i%2:
			_telescope(station,-axes.z)
		else:
			_planetarium(station)
		_commit()
	for i in 12:
		var n := Basis(U,(i+0.33)*TAU/12.0)
		var p := n.z*_rng.randf_range(33.,44.)
		p.y = _rng.randf_range(-8.,-2.)
		_tower(p,_rng.randf_range(1.7,3.3),true)
		if i%3 == 2:
			_commit()


func _telescope(base: Vector3, face: Vector3) -> void:
	var center := base + U*3.25
	for i in 3:
		var foot := base+X.rotated(U,TAU*i/3.0)*2.06
		_strut(foot,center,0.36,COPPER,Surface.COPPER)
		_block(foot+U*0.09,Vector3(0.61,0.29,0.61),GOLD,Surface.COPPER)
	var axes := Basis(U,atan2(face.x,face.z)-0.28)*Basis(X,-0.53)
	# Flared barrel with narrow brass collars. The glass faces the court.
	for tier in 4:
		var r := 0.47+tier*0.22
		var p := center+axes.z*(tier-1.6)*1.61
		for j in 20:
			var shell := axes*Basis(Z,j*TAU/20.0)
			var q := p+shell.y*r
			_block(q,Vector3(r*0.352,0.19,1.64),LAPIS,Surface.COPPER,shell)
			_block(q+axes.z*0.77,Vector3(r*0.40,0.33,0.24),GOLD,Surface.COPPER,shell)
			if tier == 3:
				_block(q+axes.z*0.92,Vector3(r*0.37,0.081,0.07),AQUA,Surface.LAMP,shell)
		if tier == 3:
			for j in range(-7,8):
				var w := 1.92*r*sqrt(1.0-pow(j/7.9,2.0))
				var q := p+axes.y*0.145*j+axes.z*(0.83-0.002*j*j)
				_block(q,Vector3(w,0.151,0.07),TEAL.lerp(AQUA,0.3+j*0.035),Surface.GLASS,axes)
			_star(p+axes.z*0.95,0.45,IVORY,axes)


func _planetarium(at: Vector3) -> void:
	var center := at+U*4.38
	_block(at+U*0.57,Vector3(1.84,1.15,1.84),INDIGO)
	for s: float in [-1.0,1.0]:
		var d := Vector3(at.z,0,-at.x).normalized()*s
		var hinge := center+d*3.26
		_strut(at+U*0.9,hinge,0.24,GOLD,Surface.COPPER)
		_block(hinge,Vector3.ONE*0.64,COPPER,Surface.COPPER,Basis(Z,0.65))
	_commit()
	for tier in 3:
		var r := 3.22-0.55*tier
		var axis := Basis(U,atan2(at.x,at.z)+0.48*tier)*Basis(X,1.28-0.30*tier)
		var frame := _gear("Armillary",center,axis,0.15+0.13*tier)
		_arc(r,56,0.14,0.10,GOLD if tier%2==0 else TEAL)
		_block(X*r,Vector3.ONE*0.38,AQUA if tier%2 else CANDLE,Surface.LAMP,Basis(X,0.75))
		_commit(frame)
	for k in range(-5,6):
		var span := 1.85*sqrt(1.0-k*k/31.)
		for i in 3:
			_block(center+U*k*0.18,Vector3(span,0.19,span*0.64),CANDLE.lerp(IVORY,(k+5)/10.0),
				Surface.LAMP,Basis(U,i*PI/3))


func _arc(r: float, count: int, height: float, depth: float, hue: Color) -> void:
	for i in count:
		var axes := Basis(U,TAU*i/count)
		var w := (r+depth*0.5)*TAU/count
		var p := axes.z*r
		_block(p,Vector3(w+0.01,height,depth),hue,Surface.COPPER,axes)
		if i%4 == 0:
			_block(p-axes.z*depth*0.5,Vector3(w*0.24,height*1.64,depth*1.38),COPPER,Surface.COPPER,axes)
			_block(p-U*height*0.9,Vector3(w*0.17,height*0.33,depth*1.34),IVORY,Surface.LAMP,axes)


func _canopy() -> void:
	# Spinning meridians sit above the Ward's lid even at maximum tilt.
	var center := U*(Tuning.f("ward.lid_m")+4.2)
	for tier in 3:
		var radius := 15.-tier*3.2
		var tilt := Basis(Z,0.18-0.15*tier)*Basis(X,0.074*tier)
		var ring := _gear("Meridian",center,tilt,0.048*(tier+1)*(-1. if tier%2 else 1.))
		_arc(radius,144,0.40,0.36,GOLD if tier!=1 else TEAL)
		if tier == 1:
			for i in 12:
				var axes := Basis(U,i*TAU/12)
				var p := axes.z*radius
				_strut(p-U*0.2,p-U*1.14,0.061,GOLD,Surface.COPPER)
				_star(p-U*1.69,0.87,AQUA,axes)
		_commit(ring)
	# The lens at the oculus is protected by a cage of radial spokes.
	var crown := _gear("Oculus",center,Basis.IDENTITY,0.081)
	_arc(3.1,64,0.32,0.3,COPPER)
	for i in 12:
		var n := X.rotated(U,TAU*i/12)
		_strut(n*3.05,n*8.65,0.11,TEAL,Surface.COPPER)
		_strut(n*3.05,n*7.8+U*1.07,0.06,GOLD,Surface.COPPER)
		_star(n*6.2,0.49,IVORY,Basis(X,PI*0.5))
	for i in range(-11,12):
		var w := 5.86*sqrt(1.-i*i/135.)
		_block(Vector3(i*0.25,0.005*i*i,0),Vector3(0.25,0.124,w),AQUA,Surface.GLASS)
	_commit(crown)


func _braziers(court: Courtyard) -> void:
	for body: Breakable in court.columns:
		if not is_instance_valid(body.visual):
			continue
		for j in 12:
			var axes := Basis(U,TAU*j/12)
			for y: float in [0.6,3.92,4.47]:
				_block(axes.z*0.34+U*y,Vector3(0.20,0.098,0.085),GOLD,Surface.COPPER,axes)
			_block(axes.z*0.365+U*4.57,Vector3(0.22,0.24,0.078),COPPER,Surface.COPPER,axes*Basis(X,0.35))
		_commit(body.visual)
		var flame := Node3D.new()
		body.visual.add_child(flame)
		flame.position.y = 4.54
		for i in 9:
			var p := X.rotated(U,i*2.4)*0.215
			_block(p+U*0.24,Vector3(0.17,0.46+0.24*sin(i*1.5),0.16),FIRE,Surface.LAMP,Basis(U,i*1.17))
		_block(U*0.41,Vector3(0.21,0.82,0.21),IVORY,Surface.LAMP,Basis(Z,0.1))
		_commit(flame)
		_fires.append(flame)


func _inlay(court: Courtyard) -> void:
	for globe: Breakable in court.get("instruments"):
		if is_instance_valid(globe.visual):
			_star(U*1.02,0.20,AQUA)
			_star(U*1.02,0.20,AQUA,Basis(U,PI/2))
			_commit(globe.visual)
	for wall: Breakable in court.low_walls:
		if not is_instance_valid(wall.visual):
			continue
		for side: float in [-1.0,1.0]:
			for sign_x: float in [-1.0,1.0]:
				_block(Vector3(sign_x*1.18,0.46,side*0.31),Vector3(0.105,0.86,0.076),COPPER,Surface.COPPER)
				_block(Vector3(sign_x*0.55,0.46,side*0.31),Vector3(0.81,0.048,0.045),GOLD,Surface.COPPER)
			_star(Vector3(0,0.48,side*0.31),0.31,AQUA)
		_commit(wall.visual)


func _process(dt: float) -> void:
	_clock += dt
	for row: Array in _wheels:
		var n: Node3D = row[0]
		n.basis = (row[1] as Basis)*Basis(U,_clock*float(row[2]))
	for i in _fires.size():
		var flame := _fires[i]
		if is_instance_valid(flame):
			flame.scale.y = 0.93+0.17*cos(7.1*_clock+i)+0.077*cos(13.*_clock+3.5*i)
			flame.rotation.y = _clock*2.94+i
