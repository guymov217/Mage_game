extends Node
## Sample the actual rigs at matching points in the idle cycle. Only the
## combat signal changes between samples. The engine still owns the torso.
var t
const DT := 1.0/60.0


func _open(id: String) -> Creature:
	# The generic trial yard does not load the chapter boss behaviour.
	var d := CreatureDirector.open(self,CreatureDirector.index_of(id),true,false,AcademySession.saved_look())
	d.set_physics_process(false)
	d.yard.hud.reduce_motion = false
	var a: Creature = d.active[0]
	a.age = 12.0
	return a


func _sample(a: Creature, move := "", act := "", wind := 0.0) -> CreatureMotion:
	var b: CreatureBones = a.visual.bones
	var anim := CreatureMotion.of(a.model_id,b)
	anim.a = a
	anim.wind = wind
	anim.t = 2.0
	anim.act = act
	anim.rise = 0.95
	a.memory.move = move
	_pose(anim)
	return anim


func _pose(anim: CreatureMotion) -> void:
	anim.b.rest()
	anim.pose(DT)
	anim.b.settle()


func _rotation(a: Creature, name_: String) -> Vector3:
	var b: CreatureBones = a.visual.bones
	return b.rot[b.index(name_)]


## Test the same points used to present aim targets. The world-space cell
## query must still find its own bent body, without moving its physics root.
func _contact(a: Creature, at: Vector3, before: Transform3D) -> void:
	var b: CreatureBones = a.visual.bones
	for tr: Transform3D in b.now:
		t.check(tr.is_finite() and tr.basis.determinant()>0.1,a.cid+" keeps its joints finite")
	a.follow_bones()
	t.eq(a.torso.global_transform,before,a.cid+" never drives the rigid body by pose")
	var point := a.flesh_at(at)
	var key := a._nearest(point)
	t.check(key.x >= 0,a.cid+" has a live contact")
	if key.x >= 0:
		var seen := a.cell_world(key)
		t.check(seen.distance_to(a.cell_world(a._nearest(seen))) < float(a.visual.voxel_m),a.cid+" still takes the blow where it bends")
	a.director.yard.queue_free()


func test_moth_gathers_before_the_light_and_banks_as_it_sweeps() -> void:
	var a := _open("moth_mother")
	var root := a.torso.global_transform
	var b: CreatureBones = a.visual.bones
	var i := b.index("moth_01")
	var h := {"age":1.0,"tell":1.1,"phase":"tell"}
	a.memory.orbit = {"h":h,"spin":0.0}
	_sample(a,"","long_glare")
	var folded := b.shift[i].x
	h.phase = "live"
	h.age = 0.15
	a.memory.orbit.spin = 0.8
	_sample(a,"","long_glare")
	t.check(folded-b.shift[i].x>0.45,"the swarm spreads when the glare actually strikes")
	var turn := _rotation(a,"handle")
	a.memory.orbit.spin = -0.8
	_sample(a,"","long_glare")
	t.check(_rotation(a,"handle").distance_to(turn)>0.14,"reverse the bank with the flight")
	a.memory.orbit = {}
	a.memory.gutter_until = a.age+1.0
	_sample(a)
	t.check(b.shift[b.index("handle")].y<0.0,"the lantern sags in the opening")
	_contact(a,Vector3(0.025,-0.26,0.54),root)
	await get_tree().process_frame


func test_double_alternates_and_replays_each_return() -> void:
	var a := _open("mirror_double")
	if not t.check(a.memory.has("copy_count") and a.director.yard.name == "MirrorHall","the story room tracks actual reflections"):
		a.director.yard.queue_free()
		return
	var root := a.torso.global_transform
	a.memory.cuts = 1
	_sample(a,"","glass_sweep")
	var windup := _rotation(a,"chest")
	a.memory.cuts = 0
	_sample(a,"","glass_sweep")
	t.check(_rotation(a,"chest").distance_to(windup)>0.65,"the last cut comes back the other way")
	var anim := _sample(a)
	var rest := _rotation(a,"chest")
	for i in 2:
		a.memory.copy_count += 1
		_pose(anim)
		anim.t += 0.075
		_pose(anim)
		var thrown := _rotation(a,"chest")
		t.check(thrown.distance_to(rest)>0.16,"a return moves the shoulder without a new windup")
		anim.t += 0.4
		_pose(anim)
		t.check(thrown.distance_to(_rotation(a,"chest"))>0.16,"the arm comes back between casts")
	_contact(a,Vector3(0.028,0.014,0.226),root)
	await get_tree().process_frame


func test_lecturer_changes_desks_accepts_answers_and_braces() -> void:
	var a := _open("forgotten_lecturer")
	var root := a.torso.global_transform
	a.memory.seat = a.torso.to_global(Vector3.LEFT*4.0)
	_sample(a,"lesson")
	var left := _rotation(a,"arm_r2")
	a.memory.seat = a.torso.to_global(Vector3.RIGHT*4.0)
	_sample(a,"lesson")
	t.check(_rotation(a,"arm_r2").distance_to(left)>0.45,"the pointing arm follows the new desk")
	var notes := _rotation(a,"notes")
	a.memory.flourish = a.age-0.14
	_sample(a,"lesson")
	t.check(_rotation(a,"notes").distance_to(notes)>0.30,"the teacher marks a correct answer")
	_sample(a)
	var base := _rotation(a,"easel")
	_sample(a,"easel_ram","",1.0)
	var brace := _rotation(a,"easel")-base
	var full := brace.length()
	a.director.yard.hud.reduce_motion = true
	_sample(a,"easel_ram","",1.0)
	var small := base.distance_to(_rotation(a,"easel"))
	t.check(full>0.08 and small>0.01 and small<full*0.5,"reduced motion retains the brace at lower amplitude")
	a.director.yard.hud.reduce_motion = false
	a.memory.ram_at = a.age-0.17
	_sample(a)
	t.check((_rotation(a,"easel")-base).dot(brace)<0.0,"the impact rocks forward")
	_contact(a,Vector3(-0.55,-0.39,0.48),root)
	await get_tree().process_frame
