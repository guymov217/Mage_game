extends Area3D
## One counterattack in the greenhouse story. A seed telegraphs in front
## of the bough, then detaches. The aim locks before the throw. Hitting
## the seed itself or standing where it would sprout prevents cover.
const STORY := 6
const U := Vector3.UP
const GLOW := Color("c3ff42")
const BARK := Color("72402a")
const SAP := Color("ffbb47")
const LEAF := Color("388653")
const PETAL := Color("ff6c8b")
const SPAN := 3.18
const ARC := 1.5
const SPEED := 9.0
const CROWN := 1.24
var a: Creature
var start := 0.0
var duration := 0.0
var travel := 0.0
var lock_after := 0.0
var launch := Vector3.ZERO
var landing := Vector3.ZERO
var facing := Vector3.ZERO
var pod: VoxelShape
var trace: VoxelShape
var screen: Breakable
var airborne := true
var blocking := false
var still := false
var _last := -1
var _spec := {}


func toss(tree: Creature, attack: Dictionary) -> void:
	a = tree
	_spec = attack
	name = "GreenheartPod"
	start = a.age
	duration = float(attack.telegraph_s)
	lock_after = maxf(0.0,duration-float(attack.aim.lock_s))
	monitoring = false
	collision_layer = SpellLayers.LAYER_SPELL
	collision_mask = 0
	var ball := SphereShape3D.new()
	ball.radius = 0.43
	var shell := CollisionShape3D.new()
	shell.shape = ball
	add_child(shell)
	a.director.add_child(self)
	_commit()
	global_position = launch
	if not a.director.yard.headless:
		var prefs: Variant = Save.get_value("settings",{})
		set_motion_preference(str(prefs.get("camera_motion","normal")) if prefs is Dictionary else "normal")
		add_to_group(&"ordan_motion_preferences")
		pod = VoxelShape.new()
		add_child(pod)
		trace = VoxelShape.new()
		add_child(trace)
		trace.top_level = true
		_paint(0.0)
	a.director.cue(a,"windup")


func set_motion_preference(value: String) -> void:
	still = value in ["off","reduced"]


func _commit() -> void:
	var p: Vector3 = a.director.player().slide(U)
	var jar := a.part_target("heart")
	var dist := (jar.slide(U)-p).length()
	facing = jar.slide(U).direction_to(p)
	if facing.is_zero_approx():
		facing = Vector3.LEFT
	landing = p-facing*minf(SPAN,dist*0.48)
	launch = jar+facing*1.52+U*0.57
	travel = maxf(0.34,launch.distance_to(landing)/SPEED)


func focus() -> Vector3:
	return global_position if airborne else landing+U*1.41


func _retire() -> void:
	airborne = false
	blocking = false
	collision_layer = 0
	a.memory.erase("pod")
	queue_free()


func pop_seed(spec: SpellSpec) -> void:
	if not airborne or spec==null or spec.form!="bolt" or spec.backfire or spec.quality==RecognitionResult.Quality.CRUMBLE:
		return
	a.director.flash(global_position,SAP,0.44)
	a.director.cue(a,"weakness")
	_retire()


func tick() -> void:
	if not airborne:
		if not is_instance_valid(screen) or screen.broken:
			_retire()
			return
		# The prompt follows the real line of fire. After walking around
		# either end, immediately offer the next root or heart instruction.
		var hit: Dictionary = a.director.projectiles._ray(a.director.hand(),a.part_target("heart"))
		blocking = hit.get("collider")==screen
		return
	var t := a.age-start
	if t<lock_after:
		_commit()
	var k := clampf((t-duration)/travel,0.0,1.0)
	global_position = launch.lerp(landing+U*0.28,k)+U*ARC*4.0*k*(1.0-k)
	if k>=1.0:
		_land()
	elif pod and floori(t*24)!=_last:
		_last = floori(t*24)
		_paint(t)


func _space() -> bool:
	var p: Vector3 = a.director.player()
	if p.slide(U).distance_to(landing)<float(_spec.seed_clear_m) or a.memory.crown.distance_to(landing)<2.0:
		return false
	# Query the complete standing timber and its leafy crown, not just
	# the centre. Never grow into an old barricade, bed or raised Wall.
	var size: Array = _spec.screen_size_m
	var test := PhysicsShapeQueryParameters3D.new()
	var volume := BoxShape3D.new()
	volume.size = Vector3(float(size[0])+0.18,float(size[1])+CROWN,float(size[2])+0.14)
	test.shape = volume
	test.transform = Transform3D(Basis.looking_at(-facing),landing+U*(volume.size.y*0.5+0.06))
	test.collision_mask = VoxelPart.LAYER_WORLD
	return get_world_3d().direct_space_state.intersect_shape(test,1).is_empty()


func _land() -> void:
	collision_layer = 0
	if not _space():
		a.director.flash(landing+U*0.18,GLOW,0.28)
		_retire()
		return
	airborne = false
	if pod:
		pod.queue_free()
		trace.queue_free()
	var size: Array = _spec.screen_size_m
	var board := BoxShape3D.new()
	board.size = Vector3(size[0],size[1],size[2])
	var d = a.director
	screen = Breakable.make(d,"ac_wood_screen","wood",landing,atan2(facing.x,facing.z),board,U*board.size.y*0.5,[],{},not d.yard.headless)
	preload("res://scripts/creatures/pot_trellis.gd").dress(screen,true)
	screen.set_meta("greenheart_screen",true)
	screen.solid_rubble = true
	# At the jar's height the wood alone is too low. A second matching
	# collider keeps the woven canopy solid when the bottom board chips.
	var crown := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(board.size.x,CROWN,board.size.z)
	crown.shape = box
	crown.position = U*(board.size.y+CROWN*0.5)
	screen.add_child(crown)
	if not d.yard.headless:
		var vine := VoxelShape.new()
		screen.add_child(vine)
		vine.set_cubes(canopy())
	var list: Array = a.memory.seeds
	list.append(screen)
	if list.size()>int(_spec.max_screens[0]):
		var first: Variant = list.pop_front()
		if is_instance_valid(first):
			first.away()
	screen.broke.connect(_broken,CONNECT_ONE_SHOT)
	d.flash(focus(),GLOW,0.48)
	blocking = true


func _broken(_wood: Breakable) -> void:
	if not is_queued_for_deletion():
		_retire()


static func _dot(out: Array, at: Vector3, size: float, color: Color, shine := 0.2) -> void:
	out.append(VoxelShape.cube(at,size,color,shine))


static func _flower(out: Array, center: Vector3, side: float) -> void:
	for j in 5:
		var angle := TAU*j/5.0+side
		_dot(out,center+Vector3(cos(angle),sin(angle),0)*0.132,0.154,PETAL,0.7)
	_dot(out,center+Vector3.BACK*0.088,0.156,SAP,1.28)


static func canopy() -> Array:
	var out := []
	for s: float in [-1.0,1.0]:
		for i in 15:
			var f := i/14.0
			var p := Vector3(s*(0.92-0.42*f+0.08*sin(12.0*f)),0.11+2.74*f,0.13)
			_dot(out,p,0.207,BARK)
			_dot(out,p+Vector3.BACK*0.096,0.077,SAP,0.72)
			if i%3==0:
				_dot(out,p+Vector3(s*0.16,0.115,0),0.188,LEAF)
		_flower(out,Vector3(s*0.91,1.81,0.32),s)
		for y in 6:
			for x in 6:
				var q := Vector3(s*(x+0.5)*0.196,1.90+y*0.196,0.018*sin(x+y))
				_dot(out,q,0.219,LEAF.lightened(0.032*((x*3+y*5)%8)),0.41)
		_flower(out,Vector3(s*0.47,2.67,0.21),s*1.43)
	# The M is on the same face the player can actually burn.
	for i in 17:
		var x := (i-8)*0.056
		var y := 0.79+minf(1.0-absf(x)/0.47,0.16+absf(x)/0.48)*1.63
		_dot(out,Vector3(x,y,0.226),0.125,SAP,1.37)
	return out


func _paint(t: float) -> void:
	var out := []
	var clock := 0.0 if still else t
	_dot(out,Vector3.ZERO,0.52,GLOW,1.24)
	for j in 6:
		var axis := Vector3(cos(TAU*j/6),0,sin(TAU*j/6))
		for i in 5:
			var p := axis*(0.22+0.098*sin(PI*i/4))+U*(i-2)*0.159
			_dot(out,p,0.164,SAP if i in [0,4] else BARK,0.47)
		_dot(out,axis*0.281+U*(0.39+0.047*sin(clock*6+j)),0.194,LEAF,0.75)
		_dot(out,axis*0.35+U*0.44,0.12,GLOW,1.28)
	pod.set_cubes(out)
	out = []
	trace.global_transform = Transform3D(Basis.looking_at(-facing),landing)
	for j in 17:
		var p := Vector3((j-8)*0.147,0.06,0)
		_dot(out,p,0.144,BARK)
		for s: float in [-1.0,1.0]:
			_dot(out,p+Vector3.BACK*s*0.12,0.081,SAP if t>=lock_after else GLOW,1.2)
		if j%2==0:
			_dot(out,p+U*0.143,0.155,LEAF)
			_dot(out,p+U*(0.241+0.05*sin(8.0*clock+j)),0.089,GLOW,1.19)
	trace.set_cubes(out)
