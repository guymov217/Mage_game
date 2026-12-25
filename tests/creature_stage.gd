extends Node
## One creature alone on a plain floor, filmed from its side: its rest, a blow, a hit, a run, and lying open. For judging how a
## body moves without the fight around it (docs/tech/creature_motion.md).
## Run: ONLY=ink_whale godot --path . --resolution 960x540 --fixed-fps 30 --write-movie x.avi -- --probe creature_stage   (FROM=0, SECS=20, CAM=yaw,height,distance k)
var a: Creature
var t := 0.0
var mark := ""
var tag := Label.new()


func _ready() -> void:
	var id := OS.get_environment("ONLY")
	CreatureDirector.encounters()
	get_viewport().scaling_3d_scale = 0.5
	a = Creature.new()
	add_child(a)
	a.setup(null,id,0,CreatureDirector._profiles[id],Vector3(0,20,0),"")
	a.memory = {"mode":"breach","dazed_until":-1.0}
	for part: VoxelPart in a.parts:
		part.gravity_scale = 0.0
		part.collision_layer = 0
		part.collision_mask = 0
	var size: float = a.extent.length()
	a.set_pose(Transform3D(Basis.IDENTITY,Vector3(0,a.extent.y*0.5+0.02,0)))
	var floor_ := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE*size*8.0
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("5b6270")
	plane.material = mat
	floor_.mesh = plane
	add_child(floor_)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48,-35,0)
	sun.shadow_enabled = true
	sun.light_energy = 1.3
	add_child(sun)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("aab4c4")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("c8d2e4")
	env.environment.ambient_light_energy = 0.8
	add_child(env)
	var cam := Camera3D.new()
	add_child(cam)
	var c := OS.get_environment("CAM").split_floats(",") if OS.get_environment("CAM") != "" else PackedFloat64Array([20.0,0.12,0.72])
	var way := Vector3(sin(deg_to_rad(c[0])),c[1],cos(deg_to_rad(c[0])))
	cam.position = Vector3(0,a.extent.y*0.5,0)+way*size*c[2]
	cam.look_at(Vector3(0,a.extent.y*0.5,0))
	cam.current = true
	t = float(OS.get_environment("FROM"))   # (a piece of the tour, so pieces can be filmed side by side)
	tag.position = Vector2(16,10)
	tag.add_theme_font_size_override("font_size",24)
	add_child(tag)
	a.torso.reset_physics_interpolation()


func _physics_process(dt: float) -> void:
	t += dt
	a.age += dt
	var home := Vector3(0,a.extent.y*0.5+0.02,0)
	var goal := home
	var now := "rest"
	a.telegraph = 0.0
	a.memory.mode = "breach"
	a.memory.dazed_until = -1.0
	a.memory.stage = 0
	if t > 5.0 and t < 9.0:
		now = "blow"
		a.telegraph = maxf(0.0,6.2-t) if t < 6.2 else maxf(0.0,8.0-t) if t > 7.0 and t < 8.0 else 0.0
	elif t >= 9.0 and t < 11.0:
		now = "hit"
		if mark != now:
			a.visual.bones.strike(Vector3(0,a.extent.y*0.25,a.extent.z*0.2),Vector3(-0.6,0.1,-0.8),7.0) if a.visual.bones else null
	elif t >= 11.0 and t < 15.0:
		now = "move"
		a.memory.mode = "leap"
		goal += Vector3(sin((t-11.0)*TAU/2.0)*a.extent.x*0.45,0.12*a.extent.y,0)
	elif t >= 15.0 and t < 20.0:
		now = "open"
		a.memory.dazed_until = a.age+1.0
		a.memory.stage = 2
	mark = now
	tag.text = now
	for part: VoxelPart in a.parts:
		if part == a.torso:
			part.linear_velocity = (goal-a.pos())*9.0
			part.angular_velocity = Vector3.ZERO
	a.visual.animate(a,dt)
	if t > (float(OS.get_environment("SECS")) if OS.get_environment("SECS") != "" else 20.0):
		get_tree().quit()
