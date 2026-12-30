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


func test_cloud_snaps_the_bolt_once_per_volley_and_releases_the_hail() -> void:
	var a := _actor("devouring_cloud")
	var rest := _tips(a)
	var h := _mark(a,"walk")
	h.age = h.tell*0.75
	var charged := _tips(a)
	h.phase = "live"
	h.age = 0.0
	var hit := _tips(a)
	t.check(charged.bolt_1.distance_to(hit.bolt_1) > 0.3 and hit.eye.is_equal_approx(rest.eye),"the bolt lashes independently of its eye")
	var later := _mark(a,"walk")
	later.wait = later.gap_s
	later.tell += later.wait
	later.age = h.tell
	h.phase = "gone"
	t.check(_tips(a).bolt_1.is_equal_approx(rest.bolt_1),"the rest of a walking volley does not fake a fresh cast")
	var hail := _mark(a,"eye")
	hail.age = hail.tell*0.75
	t.check(_tips(a).lobe_4.distance_to(rest.lobe_4) > 0.07,"the lower lobe swells before hail")
	hail.phase = "live"
	hail.age = hail.active+1.0
	t.check(_tips(a).lobe_4.is_equal_approx(rest.lobe_4),"the standing hail wall does not hold the charge")
	_close(a)


func test_tome_rolls_the_marked_page_and_spares_the_ribbon() -> void:
	var a := _actor("open_tome")
	var rest := _tips(a)
	var h := _mark(a,"turn")
	h.at = Vector3.BACK*6.0
	h.age = h.tell*0.75
	var near := _tips(a)
	h.at = -h.at
	var far := _tips(a)
	t.check(near.leaf_r2.distance_to(far.leaf_r2) > 0.25,"the two marked halves turn in opposite directions")
	h.phase = "live"
	h.age = 0.0
	var hit := _tips(a)
	t.check(hit.leaf_r2.is_equal_approx(near.leaf_r2) and hit.mark_3.is_equal_approx(rest.mark_3),"the turn reverses on contact without displacing the bookmark")
	h.age = h.active
	t.check(_tips(a).leaf_r2.is_equal_approx(rest.leaf_r2),"the page uncurls")
	_close(a)


func test_whale_braces_for_a_delayed_rim_but_never_strikes_when_beached() -> void:
	var a := _actor("ink_whale")
	a.age = 4.0
	var m := a.memory
	m.merge({"mode":"surface","move":"rim","since":1.0,"rise_at":3.8})
	var held := _tips(a)
	m.move = ""
	var surface := _tips(a)
	t.check(held.fin_near_1.y > surface.fin_near_1.y+0.15,"it stays braced when a late arrival delays the rim blow")
	m.mode = "breach"
	m.since = a.age-0.1
	var hit := _tips(a)
	m.since = a.age-0.6
	var free := _tips(a)
	t.check(hit.fin_near_1.y < free.fin_near_1.y-0.15 and hit.fin_far_1.y < free.fin_far_1.y-0.15,"both fins punch down, then recover")
	m.dazed_until = a.age+1.0
	var dazed := _tips(a)
	m.since = a.age-0.1
	t.check(_tips(a).fin_near_1.is_equal_approx(dazed.fin_near_1),"a dazed landing cannot masquerade as a strike")
	_close(a)
