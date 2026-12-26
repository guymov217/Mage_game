extends Node
## The moving demonstration is scenery. Walk the path against the actual
## hub, and capture rendered poses at the shared MultiMesh write boundary.
const CampusCheck := preload("res://tests/academy_lesson_kit.gd")
const Life := preload("res://scripts/ordan/hub/academy_life.gd")
const Timetable := preload("res://scripts/ordan/hub/steam_timetable.gd")
const Lesson := preload("res://scripts/ordan/hub/lesson_panel.gd")
var t


class Campus extends Life:
	var capture := false
	var geometry: Array[Transform3D] = []

	func _box(p: Vector3, size: Vector3, c: Color, energy := 0.14, rot := Basis.IDENTITY) -> void:
		if capture:
			geometry.append(Transform3D(rot.scaled_local(size),p))
		super._box(p,size,c,energy,rot)

	func frame_at(i: int, seconds: float, detail := true) -> Array[Transform3D]:
		_time = seconds
		geometry = []
		capture = true
		_paint_lesson(i, detail)
		capture = false
		return geometry


func test_visitor_and_two_distinct_steam_orders() -> void:
	var bell := Timetable.new()
	var west := Timetable.LIBRARY
	var east := Timetable.TOWER
	t.eq(Life.school_at(west),"water","the book belongs to the library Water pair")
	t.eq(Life.school_at(east),"fire","the flask belongs to the tower Fire pair")
	t.check(bell.visiting(west,0.0) and not bell.visiting(east,0.0),"one set of hosts")
	t.eq(bell.first_at(west,0.0),Timetable.WATER,"water goes first in the library")
	t.eq(bell.first_at(west,8.0),Timetable.FIRE,"swap hands on the practice beat")
	t.eq(bell.first_at(east,42.0),Timetable.FIRE,"fire goes first at the tower")
	t.check(not bell.visiting(west,18.0) and bell.visiting(east,42.0),"depart and dock at bells")
	t.check(bell.position_at(0.0).is_equal_approx(bell.position_at(84.0)),"continuous schedule")
	t.check(bell.position_at(30.0).distance_to(bell.position_at(72.0))<0.002,"shared path in reverse")
	t.check(bell.position_at(30.0).distance_to(bell.position_at(30.1))<0.13,"walk at student speed")
	t.check(bell.directing(east,true,43.1) < bell.directing(east,false,43.1),"left hand initiates Fire")
	t.check(bell.directing(west,true,1.1) > bell.directing(west,false,1.1),"right hand initiates Water")
	var fire := Timetable.Art.boat_pose(true,0.62).origin
	var water := Timetable.Art.boat_pose(false,0.62).origin
	t.check(fire.y>2.0 and absf(fire.x)<0.15,"rising steam lifts straight up")
	t.check(water.x>0.85 and water.y<1.8,"the horizontal jet sends the boat skimming")
	t.check(Timetable.Art.boat_pose(true,0.0).is_equal_approx(Timetable.Art.boat_pose(false,1.0)),"boat always returns")


func test_player_choice_while_the_visitor_is_away() -> void:
	var bell := Timetable.new()
	var west := Timetable.LIBRARY
	var p := Timetable.key_at(Timetable.FIRE)+Vector3.UP*1.12
	var q := Timetable.key_at(Timetable.WATER)+Vector3.UP*1.12
	t.check(not bell.step(west,p,19.0) and not bell.step(west,p,19.1),"don't react to a passing foot")
	t.check(not bell.step(west,q,19.14),"new key has its own dwell")
	t.check(bell.step(west,q,19.34),"deliberate step works during transit")
	t.check(bell.selected(west,20.0) and not bell.selected(Timetable.TOWER,20.0),"local response")
	t.eq(bell.first_at(west,20.0),Timetable.WATER,"first choice")
	bell.step(west,p,20.2)
	t.check(bell.step(west,p,20.4),"can immediately ask for the opposite order")
	t.eq(bell.first_at(west,20.5),Timetable.FIRE,"second choice")
	t.check(not bell.step(west,p,31.0) and not bell.selected(west,31.0),"holding position cannot loop launches")
	bell.step(-1,Vector3.ZERO,31.1)
	bell.step(west,p,31.2)
	t.check(bell.step(west,p,31.4),"step off and back to repeat")
	t.check(not bell.step(west,q+Vector3.UP*2.0,32.1) and not bell.step(west,q+Vector3.UP*2.0,32.7),"flying over a key does nothing")


func test_art_progress_motion_and_budget() -> void:
	var life := Campus.new()
	add_child(life)
	life.set_process(false)
	life.set_motion_preference("normal")
	var west := Timetable.LIBRARY
	var bell := life._steam
	bell.history(Lesson,1)
	t.check(not bell.mastered,"one seal cannot earn the gold wing")
	var plain := life.frame_at(west,4.8)
	bell.history(Lesson,5)
	t.check(bell.mastered and life.frame_at(west,4.8).size()>plain.size(),"Fire and Water seals gild the hull")
	var gilt := life.frame_at(west,4.8)
	life.set_story_stage(3)
	bell.stamps = 255
	t.check(life.frame_at(west,4.8).size()>gilt.size(),"library pennant, garden leaves and starlight")
	t.check(life.frame_at(west,4.8,false).size()<plain.size(),"simpler silhouette at range")
	life.set_motion_preference("reduced")
	t.check(life.frame_at(west,1.3)==life.frame_at(west,13.2),"reduction settles the repeated visit")
	life.set_motion_preference("normal")
	var nodes := life.get_child_count()
	var contained := true
	var intact := true
	var peak := 0
	for station: int in Timetable.HOSTS:
		var mm := life._sky[station].multimesh
		for j in 337:
			var pose := life.frame_at(station,j*0.25)
			peak = maxi(peak,pose.size())
			intact = intact and mm.visible_instance_count==pose.size()
			for piece: Transform3D in pose:
				contained = contained and mm.custom_aabb.has_point(piece.origin)
	t.check(peak<=Timetable.CAPACITY and intact,"no clipped instances across both full visits")
	t.check(contained,"keys, puffs and timetable fit their culling box")
	t.eq(life.get_child_count(),nodes,"no scene churn")
	# Story changes defer capsule visibility until the next physics step.
	await get_tree().physics_frame
	await get_tree().physics_frame
	CampusCheck.pupils_only(t, life)
	life.queue_free()
	await get_tree().process_frame


func test_library_arch_and_controls_stay_open() -> void:
	var place: Variant = Save.get_value("hub_place","court")
	var session := AcademySession.start(self,true)
	var hub := session.scene as AcademyHub
	var life := Campus.new()
	life.name = "evening_classes"
	hub.add_child(life)
	life.set_process(false)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var space := hub.get_world_3d().direct_space_state
	var probe := PhysicsShapeQueryParameters3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.33
	probe.shape = sphere
	probe.collision_mask = VoxelPart.LAYER_WORLD
	for j in range(1,Timetable.TRACK.size()):
		var start: Vector3 = Timetable.TRACK[j-1]
		probe.transform.origin = start+Vector3.UP*1.12
		probe.motion = Timetable.TRACK[j]-start
		t.check(space.cast_motion(probe)[0]>0.999,"open path at segment %d" % j)
	var camera := Camera3D.new()
	hub.add_child(camera)
	var bell := life._steam
	var now := 25.0
	for station: int in Timetable.HOSTS:
		var spot := hub.study_spots[station]
		for first in 2:
			var on_key := life._class_feet[station]+Timetable.key_at(first)+Vector3.UP*1.12
			probe.transform.origin = on_key
			probe.motion = Vector3.ZERO
			t.check(space.intersect_shape(probe,1).is_empty(),"key reachable on foot")
			now += 1.0
			life._time = now
			bell.update(life,on_key,camera)
			life._time += 0.2
			bell.update(life,on_key,camera)
			t.check(bell.selected(station,life._time) and bell.first_at(station,life._time)==first,"player position triggers correct order")
		spot.action.call()
		t.check(session.overlay!=null and life._assignment==station,"E still opens regular lesson")
		t.check(not bell._available(life),"no step interactions during the assignment")
		if session.overlay!=null:
			session.overlay.call("leave")
		t.eq(life._assignment,-1,"close conversation to resume the schedule")
	session.queue_free()
	await get_tree().process_frame
	Save.set_value("hub_place",place)
	Breakable.quiet = false
	Physique.forced = ""
