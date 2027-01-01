extends RefCounted
## How a boss dies (docs/bestiary/living_bosses.md, "Death"; REACTIONS.md 2.11). The light in it goes out first, then the body
## gives way in its own manner and the way the last blow sent it, and nothing of it idles again. The matter that killed it stays
## on it: char, rime, soaked. A dead boss has no will, so its own rules are gone; this file moves what is left of it.
## Creature.collapse makes one (a.memory.fall) and steps it until the remains are taken away.
const Ground := preload("res://scripts/creatures/boss_ground.gd")
const STAIN := {"fire": Color("1c1310"), "ice": Color("a9dcf0"), "water": Color("16283a"), "lightning": Color("20222e"),
	"nature": Color("2c4a24"), "earth": Color("6b6058")}
var a: Creature
var row: Dictionary
var age := 0.0
var way := Vector3.RIGHT       # the way it goes down (flat)
var school := ""
var landed_at := INF          # when its weight met the floor (what only drifts may still come down after it)
var down := false              # it lies: nothing more will happen but settling
var held := {}                 # section -> the global transform its drawing keeps (what stays standing)
var _from := Transform3D()
var _angle := 0.0
var _spin := 0.0
var _bounce := 0
var _step := 0


## Whether this creature dies in a manner of its own (living_bosses.json "death").
static func has(c: Creature) -> bool:
	return c.boss and Ground.cfg("death").has(c.cid)


## What falls off it keeps its own colour, however it was struck (living_bosses.json death.<id>.tone: a colour, and how much).
static func tone(c: Creature, tint: Color) -> Color:
	if not has(c):
		return tint
	var own: Array = Ground.cfg("death")[c.cid].get("tone",[])
	return tint if own.is_empty() else tint.lerp(Color(own[0]),float(own[1]))


## The cells one blow took, cut into lumps no wider than blow_piece_m; the biggest blow_pieces of them, the rest is dust.
static func lumps(voxels: Array) -> Array:
	var rules: Dictionary = Ground.cfg("rules")
	var side := float(rules.blow_piece_m)
	var box := AABB(voxels[0].p,Vector3.ZERO)
	for v: Dictionary in voxels:
		box = box.expand(v.p)
	if box.get_longest_axis_size() <= side*1.05:
		return [voxels]
	var by := {}
	for v: Dictionary in voxels:
		var spot := Vector3i((((v.p as Vector3)-box.position)/side).floor())
		if not by.has(spot):
			by[spot] = []
		by[spot].append(v)
	var out := by.values()
	out.sort_custom(func(x: Array, y: Array) -> bool: return x.size() > y.size())
	return out.slice(0,int(rules.blow_pieces))


func _init(c: Creature) -> void:
	a = c
	row = Ground.cfg("death")[c.cid]
	var d = a.director
	school = String(d._blow.spec.subject) if d._blow.get("spec") != null else ""
	var from: Vector3 = a.pos()-d.player()
	from.y = 0.0
	from = from.normalized() if from.length() > 0.1 else Vector3.RIGHT
	var v: Vector3 = a.last_knock.get("v",Vector3.ZERO)
	v.y = 0.0
	var side := from.cross(Vector3.UP)
	if v.length() > 0.05:
		side *= signf(v.dot(side)) if absf(v.dot(side)) > 0.001 else 1.0
	# Across the player's view, and away from him: a fall straight away from the eye does not read, one onto him is unfair.
	way = (side*0.8+from).normalized()
	_from = a.torso.global_transform


## The body's own weight and joints are put aside; the manner below carries it.
func take() -> void:
	for part: VoxelPart in a.parts:
		part.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
		part.freeze = true
		part.collision_layer = 0
		part.collision_mask = 0
	_from = a.torso.global_transform


func step(dt: float) -> void:
	age += dt
	_light()
	call("_"+String(row.manner),dt)
	if row.has("embers"):
		_embers()


## Its light flickers twice and is gone. What was lit is dull stone after that.
func _light() -> void:
	var out := float(row.light_s)
	var k := 1.0-age/out
	if age < out:
		k *= 1.6 if fmod(age,0.13) < 0.06 else 0.25
	var stain: Color = STAIN.get(school,Color("26222a"))
	var soak := clampf((age-out*0.5)/0.6,0.0,1.0)*float(row.stain)
	for i in a.visual._parts.size():
		var node: MeshInstance3D = a.visual._parts[i]
		if String(a.visual._names[i]) in row.get("sparks",[]) and age < float(row.embers_s):
			continue   # (the lightning still crawls on it, in its own light)
		node.set_instance_shader_parameter("effects",Vector4(0.0,maxf(0.0,1.0-age*9.0),0.0,k if k > 0.0 else -1.0))
		node.set_instance_shader_parameter("status",Vector4(stain.r,stain.g,stain.b,soak))
		node.set_instance_shader_parameter("react",Vector4.ZERO)
		node.set_instance_shader_parameter("rim",0.0)


func _sound(ev: String, at := Vector3.INF) -> void:
	if SoundDirector.current != null:
		SoundDirector.current.play(ev,at if at.is_finite() else a.pos())


## Loose cells of `sections` fall off as real pieces. Each piece is one lump (cells that lay side by side within piece_m), so
## it lies where it is seen to lie; `most` pieces at the most, and what is beyond them is dust in the puff. They are light:
## a dead thing's shards do not knock the winner down.
func shed(sections: Array, share: float, axis: Vector3, most := 0) -> void:
	var lumps := {}
	var side := maxi(1,roundi(float(Ground.cfg("rules").piece_m)/float(a.visual.voxel_m)))
	for k: Vector3i in a.visual.cells:
		if a.visual.part_name_at(k) in sections:
			var spot := Vector3i(floori(float(k.x)/side),floori(float(k.y)/side),floori(float(k.z)/side))
			if not lumps.has(spot):
				lumps[spot] = []
			lumps[spot].append(k)
	var spots := lumps.keys()
	var take_ := ceili(spots.size()*share)
	var n := mini(take_,most if most > 0 else int(row.get("pieces",5)))
	var had := a.get_tree().get_nodes_in_group(a.CHIP_GROUP)
	var dust := []
	for i in take_:
		var cells: Array = lumps[spots[i*spots.size()/take_]]
		# (every take_/n-th lump is a piece)
		if i*n/take_ != (i-1)*n/take_ or i == 0:
			a.erase_cells(cells,true,axis.rotated(Vector3.UP,TAU*i/take_)*0.4,school)
		else:
			dust.append_array(cells)
	a.erase_cells(dust,false)
	for piece in a.get_tree().get_nodes_in_group(a.CHIP_GROUP):
		if not piece in had and piece is RigidBody3D:
			piece.mass = minf(piece.mass,float(Ground.cfg("rules").piece_kg))


func puff(at: Vector3, colours: Array, wide: float, n := 46) -> void:
	if a.director.yard.headless:
		return
	var p := CPUParticles3D.new()
	a.add_child(p)
	p.top_level = true
	p.global_position = at
	p.one_shot = true
	p.explosiveness = 0.92
	p.amount = n
	p.lifetime = 1.3
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = wide
	p.direction = Vector3.UP
	p.spread = 80.0
	p.initial_velocity_min = 1.2
	p.initial_velocity_max = 4.6
	p.gravity = Vector3.DOWN*7.5
	p.scale_amount_min = 0.08
	p.scale_amount_max = 0.24
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	box.material = mat
	p.mesh = box
	var ramp := Gradient.new()
	ramp.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	ramp.set_color(0,colours[0])
	ramp.set_color(1,colours[colours.size()-1])
	for i in range(1,colours.size()-1):
		ramp.add_point(float(i)/(colours.size()-1),colours[i])
	p.color_initial_ramp = ramp
	p.emitting = true


## What it was made of dies out on what is left of it: its own colours glimmer over the body and its shards for embers_s.
var _glims := []
func _embers() -> void:
	if a.director.yard.headless:
		return
	if _glims.is_empty():
		var bearers := [null]
		for piece in a.get_tree().get_nodes_in_group(a.CHIP_GROUP):
			if piece is Node3D:
				bearers.append(piece)
		for on in bearers:
			var p := CPUParticles3D.new()
			(a if on == null else on).add_child(p)
			p.top_level = on == null
			p.local_coords = false
			p.amount = 70 if on == null else 7
			p.lifetime = 0.7
			p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
			p.emission_sphere_radius = 1.3 if on == null else 0.2
			p.direction = Vector3.UP
			p.spread = 60.0
			p.initial_velocity_min = 0.2
			p.initial_velocity_max = 1.1
			p.gravity = Vector3.UP*0.6
			p.scale_amount_min = 0.03
			p.scale_amount_max = 0.075
			var box := BoxMesh.new()
			box.size = Vector3.ONE
			var mat := StandardMaterial3D.new()
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mat.vertex_color_use_as_albedo = true
			box.material = mat
			p.mesh = box
			var ramp := Gradient.new()
			ramp.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
			ramp.set_color(0,Color(row.embers[0]))
			ramp.set_color(1,Color(row.embers[row.embers.size()-1]))
			for i in range(1,row.embers.size()-1):
				ramp.add_point(float(i)/row.embers.size(),Color(row.embers[i]))
			p.color_initial_ramp = ramp
			_glims.append(p)
	for p in _glims:
		if is_instance_valid(p):
			p.emitting = age < float(row.embers_s)
			if p.top_level and not _loose.is_empty():
				p.global_position = _loose[0].at


# ---------------------------------------------------------------------------------------------------------- the manners

## A tree: the heart bursts, the trunk cracks over its root crown, the crown leans, goes and crashes. Its roots stay in the
## floor. It falls as a felled trunk does: a rod turning about its foot under its own weight.
func _fell(dt: float) -> void:
	_root_run()
	if _step == 0:
		_step = 1
		take()
		for id: String in ["roots"]:
			held[id] = (a.visual._parts[a.visual._names.find(id)] as Node3D).global_transform
		_sound("world.column_crack")
		_spin = float(row.push_rad)
	if not _burst:
		# One beat before it: the heart swells with all it has drunk.
		var b: Dictionary = row.heart
		var i: int = a.visual._names.find("heart")
		if age < float(b.swell_s) and i >= 0:
			var node: Node3D = a.visual._parts[i]
			if _heart == Transform3D():
				_heart = node.global_transform
				_core = a.part_target("heart")
				a.director.flash(_core,Color("ff4f86"),1.2)
			var big := 1.0+float(b.swell)*sin(PI*0.5*age/float(b.swell_s))
			held["heart"] = Transform3D(Basis.from_scale(Vector3.ONE*big),_core*(1.0-big))*_heart
		else:
			_burst = true
			held.erase("heart")
			_heart_bursts()
	if down:
		return
	if age < float(row.hold_s):
		# Its last breath: it draws itself up and trembles, and its lights go out.
		var u := age/float(row.hold_s)
		var foot0 := _foot()
		var sway := Basis(Vector3.UP.cross(way).normalized(),-float(row.breath_rad)*sin(PI*0.5*u)+0.006*sin(age*70.0)*(1.0-u))
		_carry(Transform3D(sway,foot0-sway*foot0))
		_angle = -float(row.breath_rad)*u
		return
	if _step == 1:
		_step = 2
		_sound("world.column_groan")
	var high := a.extent.y
	_spin += 1.5*9.81/high*sin(maxf(_angle,0.04))*dt
	_angle += _spin*dt
	if _angle >= float(row.rest_rad):
		_angle = float(row.rest_rad)
		_bounce += 1
		var at := _foot()+way*high*0.6+Vector3.UP*0.3
		if _bounce == 1:
			landed_at = age
			_sound("world.column_crash",at)
			_sound("world.rubble",at)
			a.director.cue(a,"hit")
			shed(["canopy"],0.012,Vector3.UP)
			for i in 3:
				puff(_foot()+way*high*(0.35+0.25*i)+Vector3.UP*0.2,[Color("6e9737"),Color("437340"),Color("e8b8c8"),Color("84726a")],1.0)
		if _spin < 0.35 or _bounce > 3:
			down = true
			_sound("world.wood_hit",at)
		_spin *= -float(row.bounce)
	var foot := _foot()
	var turn := Basis(Vector3.UP.cross(way).normalized(),_angle)
	var frame := Transform3D(turn,foot-turn*foot)
	_carry(frame)
	# What is soft on it (the crown) is crushed under it as it lands.
	for id: String in row.get("crush",[]):
		var node: MeshInstance3D = a.visual._parts[a.visual._names.find(id)]
		if not _soft.has(id):
			_soft[id] = node.global_transform
		if _bounce > 0:
			_flat = move_toward(_flat,float(row.crush_k),dt*2.6)
		held[id] = Transform3D(Basis.from_scale(Vector3(1.0,_flat,1.0)),Vector3.ZERO)*frame*(_soft[id] as Transform3D)


## The killing blow. The heart flies to pieces, its sap goes everywhere, the crown is shaken bare of its blossoms, and what it
## held in its roots runs out through all of them: they burst open one length after the other, from the trunk to the tips.
var _run := []        # [when, where, how much]
var _burst := false
var _heart := Transform3D()
var _core := Vector3.ZERO
func _heart_bursts() -> void:
	var b: Dictionary = row.heart
	var at := a.part_target("heart")
	var had := a.get_tree().get_nodes_in_group(a.CHIP_GROUP)
	shed(["heart","glass_pot"],1.0,Vector3.UP,int(row.jar_pieces))
	var n := 0
	for piece in a.get_tree().get_nodes_in_group(a.CHIP_GROUP):
		if piece in had or not piece is RigidBody3D:
			continue
		var turn := n*2.4   # (the golden angle: they go every way, and the same way every time)
		var out := Vector3(cos(turn),0.35+0.65*fmod(n*0.37,1.0),sin(turn)).normalized()
		piece.linear_velocity = (out+way*0.35)*float(b.piece_mps)*(0.6+0.4*fmod(n*0.61,1.0))
		piece.angular_velocity = Vector3(sin(turn*1.7),cos(turn),sin(turn*0.6))*9.0
		n += 1
	_sound("spell.water.impact",at)
	_sound("world.rubble",at)
	var c := Vector3(a.memory.crown.x,0.15,a.memory.crown.z) if a.memory.has("crown") else _foot()
	for i in 6:
		var dir := Vector3(sin(-PI*0.5+TAU*i/6.0),0.0,cos(-PI*0.5+TAU*i/6.0))
		for j in int(b.root_steps):
			var u := float(j+1)/float(b.root_steps)
			_run.append([float(b.root_from_s)+float(b.root_run_s)*u,c+dir*lerpf(1.1,float(b.root_m),u),u])
	if a.director.yard.headless:
		return
	spray(a,at,float(b.drops_mps),int(b.drops))
	a.director.flash(at,Color("ff4f86"),2.2)
	var lamp := OmniLight3D.new()
	a.add_child(lamp)
	lamp.top_level = true
	lamp.global_position = at
	lamp.light_color = Color("ff5a78")
	lamp.omni_range = float(b.light_m)
	lamp.light_energy = float(b.light)
	lamp.create_tween().tween_property(lamp,"light_energy",0.0,float(b.light_s)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	# Its blossoms let go, and are still coming down when it lies.
	var petals := _grains(a,a.pos()+Vector3.UP*a.extent.y*0.22,[Color("fbe9f0"),Color("e8b8c8"),Color("ffffff"),Color("8fbf4a")],int(b.petals),4.2)
	petals.explosiveness = 0.55
	petals.emission_sphere_radius = 1.7
	petals.direction = Vector3.DOWN
	petals.spread = 110.0
	petals.initial_velocity_min = 0.8
	petals.initial_velocity_max = 3.2
	petals.gravity = Vector3(0.25,-1.5,0.1)
	petals.damping_min = 0.6
	petals.damping_max = 1.2
	petals.scale_amount_min = 0.06
	petals.scale_amount_max = 0.14
	petals.emitting = true


func _root_run() -> void:
	while not _run.is_empty():
		var first := -1
		for i in _run.size():
			if age >= float(_run[i][0]):
				first = i
				break
		if first < 0:
			return
		var spot: Array = _run.pop_at(first)
		puff(spot[1],[Color("723b2b"),Color("8a5236"),Color("fcbc32"),Color("b0f000")],0.35,22)
		if float(spot[2]) >= 1.0:
			_sound("world.wood_hit",spot[1])
			a.director.flash(spot[1],Color("fcbc32"),0.9)


## Lit drops of sap that burst out of `at`, arc and fall.
static func spray(c: Creature, at: Vector3, mps: float, n: int) -> void:
	if c.director.yard.headless:
		return
	var p := _grains(c,at,[Color("ff2f63"),Color("e0306a"),Color("a8123c"),Color("ffb23e")],n,1.5)
	p.explosiveness = 0.97
	p.emission_sphere_radius = 0.25
	p.spread = 180.0
	p.initial_velocity_min = mps*0.25
	p.initial_velocity_max = mps
	p.gravity = Vector3.DOWN*9.81
	p.scale_amount_min = 0.07
	p.scale_amount_max = 0.26
	p.emitting = true


static func _grains(c: Creature, at: Vector3, colours: Array, n: int, last_s: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	c.add_child(p)
	p.top_level = true
	p.global_position = at
	p.emitting = false
	p.one_shot = true
	p.amount = n
	p.lifetime = last_s
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.direction = Vector3.UP
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	box.material = mat
	p.mesh = box
	var small := Curve.new()
	small.add_point(Vector2(0.0,1.0))
	small.add_point(Vector2(0.7,0.8))
	small.add_point(Vector2(1.0,0.0))
	p.scale_amount_curve = small
	var ramp := Gradient.new()
	ramp.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	ramp.set_color(0,colours[0])
	ramp.set_offset(1,float(colours.size()-1)/colours.size())
	ramp.set_color(1,colours[colours.size()-1])
	for i in range(1,colours.size()-1):
		ramp.add_point(float(i)/colours.size(),colours[i])
	p.color_initial_ramp = ramp
	c.get_tree().create_timer(last_s+0.5,false).timeout.connect(func() -> void:
		if is_instance_valid(p):
			p.queue_free())
	return p


var _soft := {}
var _flat := 1.0
func _foot() -> Vector3:
	return Vector3(_from.origin.x,float(row.get("foot_m",0.0)),_from.origin.z)


## Everything that was one body moves as one: `turn` is applied to where each part was when it died.
var _rest := {}
func _carry(turn: Transform3D) -> void:
	if _rest.is_empty():
		for part: VoxelPart in a.parts:
			_rest[part] = part.global_transform
	for part: VoxelPart in a.parts:
		if _rest.has(part):
			part.global_transform = turn*(_rest[part] as Transform3D)


## A body that comes apart: every section goes its own way (living_bosses.json death.<id>.fall, the longest name that fits).
##   wait how long it holds, drop its share of gravity, drag (1/s), out / up its first speed, spin (rad/s), rest how high its
##   middle lies, flat the axis that ends upright (a board lies on its face), shrink to what size in shrink_s, sway for paper,
##   sound where it lands, bits a puff there.
var _loose := []
func _scatter(dt: float) -> void:
	if _step == 0:
		_step = 1
		take()
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([a.cid,a.serial,"fall"])
		var mid := a.pos()
		for i in a.visual._parts.size():
			var id: String = a.visual._names[i]
			var node: MeshInstance3D = a.visual._parts[i]
			var rule: Dictionary = {}
			var best := -1
			for key: String in row.fall:
				if id.begins_with(key) and key.length() > best:
					best = key.length()
					rule = row.fall[key]
			var at: Vector3 = node.global_transform*node.get_aabb().get_center()
			var out := (at-mid).slide(Vector3.UP)
			out = out.normalized() if out.length() > 0.1 else way.rotated(Vector3.UP,rng.randf_range(-1.2,1.2))
			var axis := Vector3(rng.randf_range(-1,1),rng.randf_range(-0.4,0.4),rng.randf_range(-1,1)).normalized()
			_loose.append({"id":id,"rule":rule,"from":node.global_transform,"c0":at,"at":at,"wide":minf(1.6,node.get_aabb().size.length()*0.35*node.global_transform.basis.get_scale().x),"turn":Basis.IDENTITY,"axis":axis,"spin":float(rule.get("spin",0.0)),
				"v":(out*0.6+way*0.4)*float(rule.get("out",0.0))+Vector3.UP*float(rule.get("up",0.0)),"lies":false,"hops":0,"phase":rng.randf()*TAU})
			held[id] = node.global_transform
		_sound(String(row.get("sound","world.column_crack")))
		if row.has("shed"):
			shed(row.shed,float(row.get("shed_share",0.1)),Vector3.UP)
		if row.has("burst"):
			var tones := []
			for hex: String in row.burst:
				tones.append(Color(hex))
			puff(mid,tones,float(row.get("burst_m",0.8)),60)
	var still := true
	var him: Vector3 = Ground._flat(a.director.player())
	for p: Dictionary in _loose:
		var rule: Dictionary = p.rule
		var t := age-float(rule.get("wait",0.0))
		if t <= 0.0:
			still = false
			continue
		if not p.lies:
			still = false
			var drag := float(rule.get("drag",0.0))
			p.v += Vector3.DOWN*9.81*float(rule.get("drop",1.0))*dt
			p.v *= maxf(0.0,1.0-drag*dt)
			p.at += p.v*dt
			if float(rule.get("sway",0.0)) > 0.0:
				p.at += Vector3(cos(t*2.3+p.phase),0.0,sin(t*1.7+p.phase))*float(rule.sway)*dt
			p.turn = Basis(p.axis,p.spin*dt)*(p.turn as Basis)
			# Nothing big comes down on the winner or round him.
			var off := Ground._flat(p.at)-him
			var room: float = float(Ground.cfg("rules").clear_m)+float(p.wide)
			if off.length() < room:
				var aside := off.normalized() if off.length() > 0.2 else way
				p.at += aside*minf(room-off.length(),5.0*dt)
			var floor_ := float(rule.get("rest",0.3))
			if p.at.y <= floor_ and p.v.y < 0.0:
				p.at.y = floor_
				if p.hops == 0 and rule.has("sound"):
					_sound(rule.sound,p.at)
				if p.hops == 0 and rule.has("bits"):
					puff(p.at,[Color(rule.bits[0]),Color(rule.bits[1])],0.5,18)
				p.hops += 1
				if p.v.y > -1.2 or p.hops > 3:
					p.lies = true
				p.v = Vector3(p.v.x*0.45,-p.v.y*float(rule.get("bounce",0.22)),p.v.z*0.45)
				p.spin *= 0.4
		elif rule.has("flat"):
			# A board that landed on its edge tips over onto its face.
			var world: Basis = (p.turn as Basis)*(p.from as Transform3D).basis.orthonormalized()
			var up: Vector3 = world*{"x":Vector3.RIGHT,"y":Vector3.UP,"z":Vector3.BACK}[rule.flat]
			var goal := Vector3.UP*(1.0 if up.y >= 0.0 else -1.0)
			var gap := up.angle_to(goal)
			if gap > 0.02:
				still = false
				p.turn = Basis(up.cross(goal).normalized(),minf(gap,dt*(0.8+(PI*0.5-gap)*4.0)))*(p.turn as Basis)
		var size := 1.0
		if rule.has("shrink"):
			size = lerpf(1.0,float(rule.shrink),clampf(t/float(rule.get("shrink_s",1.0)),0.0,1.0))
		var frame := Transform3D((p.turn as Basis).scaled(Vector3.ONE*maxf(0.001,size)),p.at)
		held[p.id] = frame*Transform3D(Basis.IDENTITY,-(p.c0 as Vector3))*(p.from as Transform3D)
	if not is_finite(landed_at) and _loose.all(func(p: Dictionary) -> bool: return p.hops > 0 or p.lies or p.rule.has("sway")):
		landed_at = age
	if still and not down:
		down = true
	# What the fight's own rules ask about still lies where the body lies.
	if _loose.size() > 0 and is_instance_valid(a.torso):
		a.torso.global_position = a.torso.global_position.lerp(Vector3(_loose[0].at.x,maxf(0.4,_loose[0].at.y),_loose[0].at.z),minf(1.0,dt*6.0))
