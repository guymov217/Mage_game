extends Node
## Local geometry and timer regressions. Full victories are measured by pot_input.
const Hand := preload("res://tests/test_greenheart.gd")
const Green := preload("res://scripts/creatures/greenheart.gd")
const Acts := Green.Acts
var t


func _attached(a: Creature) -> void:
	var v := a.visual
	var s = v._stem
	if not t.check(s!=null and s.visible and s.sockets.size()==5,"the living stem is present"):
		return
	# The headless renderer cannot read GPU instance transforms back.
	# Check the actual voxel buffer given to the renderer and its size.
	var cubes: Array = s.shape()
	t.eq(s.matter_count,cubes.size(),"all stalk cubes submitted as matter")
	var i := 0
	for cell in [s.WOOD,s.HOOK,s.NECK,s.LEFT,s.RIGHT]:
		t.eq(v.part_name_at(cell),["bough","hanging_chain","glass_pot","heart","heart"][i],"solid art socket")
		var local: Vector3 = s.sockets[i]
		t.check((v.transform*local).distance_to(v.posed_point(cell))<0.001,"the stem follows the live pose")
		var touching := false
		for cube: Array in cubes:
			if Vector3(cube[0]).distance_to(local)<0.001:
				touching = true
				break
		t.check(touching,"a strand reaches its socket")
		i += 1


func test_stand_sees_the_marked_root_and_the_jar_aims_through_its_centre() -> void:
	var hand := Hand.new()
	hand.t = t
	add_child(hand)
	var d := await hand._open()
	var a := d.active[0]
	var m := a.memory
	var mark := Green.next(a)
	var stand := Acts._stand(a,m.crown,mark.at)
	var shot: Dictionary = d.projectiles.raycast(stand+Vector3.UP*1.2,mark.at)
	t.check(shot.get("collider")==m.anchors[mark.slot] and Acts._reaches_root(m,shot),
		"the suggested stance hits the intended shaft")
	t.check(not Acts._reaches_root(m,{"collider":m.anchors[(mark.slot+1)%m.anchors.size()],"position":mark.at}),
		"a different shaft touching the mark still blocks it")
	await hand._cast(d,"C",mark.at)
	if t.check(m.stage==1,"a real Telekinesis Bolt opens the glass step"):
		for i in 12:
			await get_tree().physics_frame
			_attached(a)
			var jar := Green.next(a)
			var at: Vector3 = jar.at
			t.check(jar.id.trim_suffix("_behind")=="jar" and jar.school=="earth"
				and at.is_equal_approx(a.part_target("heart")),
				"the mark stays centred inside the swinging jar")
			var front: Vector3 = at+(at-m.crown).slide(Vector3.UP).normalized()*1.5
			var line: Dictionary = d.projectiles.raycast(front,at)
			t.check(line.get("actor")==a and line.get("part") in ["heart","glass_pot"]
				and m.stage==1 and Green._glass(a).visible,
				"the closed jar protects both shell and heart cells, got %s" % str(line.get("part","miss")))
		# Isolate the shot geometry. The separate play probe walks the lane.
		var side: Vector3 = (a.part_target("heart") - m.crown).slide(Vector3.UP).normalized()
		d.wizard.f.teleport(Vector3(m.crown.x,d.player().y,m.crown.z)+side*6.0)
		await get_tree().create_timer(0.3).timeout
		await hand._cast(d,"square",a.part_target("heart"),"heart")
		t.check(m.stage==2 and m.heart_hits==0 and not Green._glass(a).visible,
			"Earth through the marked centre opens only the shell")
		for i in 8:
			await get_tree().physics_frame
			_attached(a)
	await hand._close(d)
	hand.queue_free()


func test_a_last_turn_cannot_leave_a_second_raised_root() -> void:
	var hand := Hand.new()
	hand.t = t
	add_child(hand)
	var d := await hand._open()
	var a := d.active[0]
	var m := a.memory
	Green._lift(a,0)
	Green._bare(a,a.part_target("glass_pot"))
	# Reproduce the last turn of a long opening, just before the glass heals.
	var guard: Dictionary = Green.Ground.cfg("pot_heart").guard
	m.guard = "tell"
	m.guard_from = a.age-float(guard.tell_s)-0.01
	m.guard_sign = 1.0
	m.thirst_until = m.regrow_until-float(guard.longer_s)*0.5
	var close_at: float = m.regrow_until
	Green.turn(a,1.0/120.0)
	t.check(m.guard=="turn" and m.thirst_until<=close_at and m.regrow_until==close_at,
		"the root cannot outlast its own glass opening")
	a.age = close_at+0.01
	Green.tick(a,0.0)
	t.check(m.stage==0 and m.lifted==-1 and is_zero_approx(m.anchors[0].get_meta("shaft").rotation.x),
		"the old shaft has settled before the next one can open")
	await get_tree().physics_frame
	_attached(a)
	await hand._close(d)
	hand.queue_free()
