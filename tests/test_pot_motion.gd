extends Node
## Hold the base pose and breath at the same frame. Read the real skeleton
## endpoints in metres, varying only the boss state or the active floor mark.
const Ground := preload("res://scripts/creatures/boss_ground.gd")
var t


class Stand extends Creature:
	func follow_bones(_most := 0) -> void:
		pass


func _actor(id: String) -> Creature:
	var a := Stand.new()
	a.cid = id
	a.cfg = {"windup":1.0}
	a.memory = {"ground":Ground.new(),"stage":0}
	a.torso = VoxelPart.new()
	add_child(a.torso)
	a.visual = Creature.Art.new()
	add_child(a.visual)
	var rows: Array = JSON.parse_string(FileAccess.get_file_as_string(Creature.CATALOG))
	var size: Array = rows.filter(func(r): return r.id == id)[0].size_m
	a.extent = Vector3(size[0],size[1],size[2])
	a.visual.load_art(id,a.extent)
	return a


func _close(a: Creature) -> void:
	a.memory.ground.free()
	a.torso.queue_free()
	a.visual.queue_free()
	a.free()


func _mark(a: Creature, kind: String) -> Dictionary:
	var h: Dictionary = Ground.cfg(a.cid)[kind].duplicate()
	h.merge({"age":0.0,"phase":"tell","wait":0.0,"at":Vector3.ZERO,"dir":Vector3.RIGHT})
	a.memory.ground.list.append(h)
	return h


func _tips(a: Creature) -> Dictionary:
	var b: CreatureBones = a.visual.bones
	var m := CreatureMotion.of(a.cid,b)
	m.step(a,a.visual,1.0/60.0)
	var points := {}
	for i in b.ids.size():
		points[b.ids[i]] = b.now[i]*(b.at[i]+b.frame[i].z*b.length[i])
	return points


func test_pot_sweeps_its_free_claw_without_moving_the_jar() -> void:
	var a := _actor("pot_heart")
	var rest := _tips(a)
	var h := _mark(a,"lane")
	h.tell *= 1.8
	h.age = h.tell*0.75
	var raised := _tips(a)
	h.phase = "live"
	h.age = 0.0
	var hit := _tips(a)
	t.check(raised.arm_l2.y > rest.arm_l2.y+0.2 and hit.arm_l2.y < rest.arm_l2.y-0.2,"the claw falls at actual contact even with a longer warning")
	t.check(hit.jar.is_equal_approx(rest.jar) and raised.jar.is_equal_approx(rest.jar),"no drift in the supporting bough")
	h.age = h.active
	t.check(_tips(a).arm_l2.is_equal_approx(rest.arm_l2),"the arm recovers")
	h.phase = "gone"
	var fan := _mark(a,"fan")
	fan.age = fan.tell*0.75
	t.check(absf(_tips(a).arm_l2.z-raised.arm_l2.z) > 0.15,"a fan sweeps across the lane")
	a.memory.ground.cancel()
	t.check(_tips(a).arm_l2.is_equal_approx(rest.arm_l2),"a cancelled warning never slams")
	_close(a)
