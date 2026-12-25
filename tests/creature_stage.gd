extends Node
## One creature alone on a plain floor, filmed from its side: its rest, a blow, a hit, a run, and lying open. For judging how a
## body moves without the fight around it (docs/tech/creature_motion.md).
## Run: ONLY=ink_whale godot --path . --resolution 960x540 --fixed-fps 30 --write-movie x.avi -- --probe creature_stage   (FROM=0, SECS=20, CAM=yaw,height,distance k,aim height k)
## CUT=0.35: instead of that, six ordinary blows (2 s on), then a blade right through it at that share of its length (axis z; CUT=0.35,1: y).
## MOVES=1: a boss's own great moves instead, each twice, ten seconds.
class Told:      # (stands in for BossLife, which needs a whole fight round it)
	var act := ""
	var act_until := -INF
	var a: Creature
	func now(what: String, seconds: float) -> void:
		act = what
		act_until = a.age+seconds
	func step(_dt: float) -> void:
		pass
	func pose(_v: Node3D) -> void:
		pass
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
	var ground := StaticBody3D.new()
	ground.collision_layer = VoxelPart.LAYER_WORLD
	var slab_ := CollisionShape3D.new()
	slab_.shape = WorldBoundaryShape3D.new()
	ground.add_child(slab_)
	add_child(ground)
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
	cam.look_at(Vector3(0,a.extent.y*(c[3] if c.size() > 3 else 0.5),0))
	cam.current = true
	t = float(OS.get_environment("FROM"))   # (a piece of the tour, so pieces can be filmed side by side)
	tag.position = Vector2(16,10)
	tag.add_theme_font_size_override("font_size",24)
	add_child(tag)
	a.torso.reset_physics_interpolation()


var _blows := 0
func _cutting() -> void:
	var cut := OS.get_environment("CUT").split_floats(",")
	var axis := int(cut[1]) if cut.size() > 1 else 2
	if _blows < 6 and t > 1.0+_blows*0.7:
		var from := a.pos()+Vector3(1.0,0.35*sin(_blows*2.0),1.2*cos(_blows*1.9))*a.extent.length()
		var skin := a.cell_world(a._nearest(from))
		tag.text = "blow %d: %d cells of %d" % [_blows+1,a.chip(skin,a.pos()-skin,12.0,["earth","ice","fire"][_blows%3]),a._whole_cells]
		_blows += 1
	elif _blows == 6 and t > 6.0:
		_blows += 1
		var at := roundi(a._grid[axis]*cut[0])
		var slab: Array = a.visual.cells.keys().filter(func(k): return absi(k[axis]-at) <= 1)
		for part: Creature.Core in a.parts:
			if part.strikes == 0:
				a.note_floating(part)
			part.strikes += 2
		a.erase_cells(slab,true,Vector3.RIGHT)
		a.drop_cut(a.parts.duplicate(),Vector3.RIGHT,"")
		tag.text = "cut through"


## What the boss's own rules tell its body in a fight, told here on a clock. Returns the name of the move.
var _told := {}
func _once(key: String, at: float, what: Callable) -> void:
	if t >= at and not _told.has(key):
		_told[key] = true
		what.call()


func _moves(dt: float) -> String:
	var m := a.memory
	var u := fmod(t,5.0)
	var turn := int(t/5.0)
	if not m.has("life"):
		m.life = Told.new()
		m.life.a = a
	var life: Told = m.life
	match a.model_id:
		"mirror_double":
			for i in 4:
				_once("cut%d" % i,0.8+i*1.3,func(): life.now("glass_sweep",0.8))
			_once("stuck",5.55,func(): m.stuck_until = a.age+2.6)
			return "its staff is stuck" if a.age < float(m.get("stuck_until",-1.0)) else "cut"
		"forgotten_lecturer":
			for i in 2:
				_once("r%d" % i,0.8+i*4.5,func(): life.now("ruler",1.6))
			return "ruler"
		"moth_mother":
			for i in 2:
				_once("g%d" % i,0.8+i*4.8,func(): life.now("lamp_glare",1.6))
			return "glare"
		"open_tome":
			_once("c",0.8,func(): life.now("board_clap",1.7))
			_once("p",4.6,func(): life.now("page_turn",1.4))
			_once("c2",7.0,func(): life.now("board_clap",1.7))
			var since := t-2.5 if t < 6.0 else t-8.7
			var want := 1.2 if since >= 0.0 and since < 0.5 else (-0.5-0.08*sin(t*21.0) if since > -1.7 and since < 0.0 else 0.0)
			m.clap_k = move_toward(float(m.get("clap_k",0.0)),want,(16.0 if want > 1.0 else 2.4)*dt)
			return "page" if t > 4.4 and t < 6.2 else "clap"
		"pot_heart":
			m.stage = 1
			m.guard_sign = 1.0 if turn == 0 else -1.0
			m.guard = "tell" if u > 0.8 and u < 1.3 else "turn" if u >= 1.3 and u < 2.25 else ""
			m.crowned = u > 3.0
			return "its thorns close" if m.crowned else "turns its jar away"
		"ink_whale":
			m.mode = "leap" if u > 0.8 and u < 2.0 else "breach"
			m.crashes = turn+int(u >= 2.0)
			m.dazed_until = a.age+1.0 if u >= 2.0 and u < 4.2 else -1.0
			return "leap" if m.mode == "leap" else "it has hit the stone" if u >= 2.0 else "rest"
		"devouring_cloud":
			var moves := ["storm_bolt","downdraft","hail_return"]
			var i := mini(2,int(t/2.2))
			if t < 6.6:
				var w := t-i*2.2
				m.storm_move = moves[i] if w < 1.5 else ""
				a.telegraph = maxf(0.0,1.5-w) if w > 0.3 else 0.0
				return moves[i]
			_once("eye",7.0,func(): life.now("eye",2.0))
			return "eye"
	return "rest"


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
	if OS.has_environment("CUT"):
		now = "rest"
		goal = home+Vector3(0,a.extent.y*0.35,0)
		a.memory.mode = "breach"
		a.memory.stage = 0
		a.memory.dazed_until = -1.0
		a.telegraph = 0.0
		_cutting()
	elif OS.has_environment("MOVES"):
		goal = home
		a.telegraph = 0.0
		a.memory.stage = 0
		a.memory.mode = "breach"
		a.memory.dazed_until = -1.0
		now = _moves(dt)
		if a.memory.mode == "leap":
			var k := (fmod(t,5.0)-0.8)/1.2
			goal += Vector3(0.6*k*a.extent.x,a.extent.y*1.6*k*(1.0-k),0)
	mark = now
	if not OS.has_environment("CUT"):
		tag.text = now
	for part: VoxelPart in a.parts:
		if part == a.torso:
			part.linear_velocity = (goal-a.pos())*9.0
			part.angular_velocity = Vector3.ZERO
	a.visual.animate(a,dt)
	if t > (float(OS.get_environment("SECS")) if OS.get_environment("SECS") != "" else 20.0):
		get_tree().quit()
