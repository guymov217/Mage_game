extends Node
## Film: the Heart of the Pot is opened too slowly, its glass grows back thin with amber seams, and the next root out bursts it.
## Run: --resolution 960x540 --fixed-fps 24 --quit-after 330 --write-movie x.avi -- --probe pot_thin
var t := 0.0
var d: CreatureDirector
var a: Creature
var cam := Camera3D.new()
var done := {}


func _ready() -> void:
	get_viewport().scaling_3d_scale = 0.6
	d = CreatureDirector.open(self,CreatureDirector.index_of("pot_heart"),false,false,AcademySession.saved_look(),"")
	a = d.active[0]
	add_child(cam)
	a.memory.beat = 1


func _once(id: String, at: float, what: Callable) -> void:
	if t >= at and not done.has(id):
		done[id] = true
		what.call()


func _physics_process(dt: float) -> void:
	t += dt
	var m := a.memory
	m.beat_at = a.age+99.0
	a.next_attack = a.age+99.0
	m.guard_at = a.age+99.0
	var Green = d.Boss.Green
	var jar: Vector3 = a.part_target("glass_pot")
	var out: Vector3 = (jar-m.crown).slide(Vector3.UP).normalized()
	cam.global_position = jar+out.rotated(Vector3.UP,0.5)*3.6+Vector3.UP*0.5
	cam.look_at(jar+Vector3.UP*0.1)
	cam.current = true
	var hit := func(part: String, school: String) -> void:
		a.last_part = part
		Green.hit(a,school,"bolt",a.part_target(part),"")
	_once("root",1.0,func() -> void: Green._lift(a,0))
	_once("glass",2.2,func() -> void: hit.call("glass_pot","earth"))
	_once("late",4.6,func() -> void:
		m.thirst_until = a.age
		m.regrow_until = a.age+0.5)
	_once("again",8.6,func() -> void: Green._lift(a,3))
	_once("heart",11.0,func() -> void: hit.call("heart","fire"))
