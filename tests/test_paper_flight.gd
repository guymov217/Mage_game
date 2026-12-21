extends Node
## Check the same schedule, gestures and Air seal that the player sees.
const Life := preload("res://scripts/ordan/hub/academy_life.gd")
const Flight := preload("res://scripts/ordan/hub/paper_flight.gd")
const Group := preload("res://scripts/ordan/hub/study_group.gd")
const Lesson := preload("res://scripts/ordan/hub/lesson_panel.gd")
var t


# The dummy renderer cannot read back per-instance transforms. Capture the
# actual boxes just before the study-group batch writes its draw buffers.
class Campus extends Life:
	var capture := false
	var geometry: Array[Transform3D] = []

	func _box(p: Vector3, size: Vector3, c: Color, energy := 0.14, rot := Basis.IDENTITY) -> void:
		if capture:
			geometry.append(Transform3D(rot.scaled_local(size), p))
		super._box(p, size, c, energy, rot)

	func frame_at(i: int, seconds: float, detail := true) -> Array[Transform3D]:
		_time = seconds
		geometry = []
		capture = true
		_paint_lesson(i, detail)
		capture = false
		return geometry


func _burst(g: Group) -> void:
	var slate := g.slate
	var path: PackedVector2Array = Transform2D(0.0, Vector2(340, 220)) * slate._path
	var mouse := InputEventMouseButton.new()
	mouse.button_index = MOUSE_BUTTON_LEFT
	mouse.position = path[0]
	mouse.pressed = true
	g.handle_input(mouse)
	for j in range(1, path.size()):
		var move := InputEventMouseMotion.new()
		move.button_mask = MOUSE_BUTTON_MASK_LEFT
		move.position = path[j]
		slate._origin = slate._clock() - 1.49 * j / (path.size() - 1)
		g.handle_input(move)
	mouse.position = path[-1]
	mouse.pressed = false
	g.handle_input(mouse)


func test_air_burst_teaches_both_groups_and_the_route_stays_clear() -> void:
	var old: Variant = Save.get_value(Lesson.KEY, 0)
	var place: Variant = Save.get_value("hub_place", "court")
	Save.set_value(Lesson.KEY, 0)
	var session := AcademySession.start(self, true)
	var hub := session.scene as AcademyHub
	# Headless hubs normally skip the art pass. Put just this one back.
	var life := Campus.new()
	life.name = "evening_classes"
	hub.add_child(life)
	life.set_process(false)
	life.set_motion_preference("normal")
	await get_tree().physics_frame
	await get_tree().physics_frame
	var old_flights := {}
	var space := hub.get_world_3d().direct_space_state
	for station: int in [Flight.GATE, Flight.TERRACE]:
		t.eq(Life.school_at(station), "air", "the stunt belongs to an Air lesson")
		var at := hub.study_spots[station].global_position
		t.check(at.is_equal_approx(life._class_feet[station] + Vector3.UP * 1.5), "existing student prompt reaches the event")
		var toward := Vector3.BACK if station == Flight.GATE else Vector3.FORWARD
		var probe := PhysicsShapeQueryParameters3D.new()
		var sphere := SphereShape3D.new()
		sphere.radius = 0.36
		probe.shape = sphere
		probe.collision_mask = VoxelPart.LAYER_WORLD
		probe.motion = toward * 3.0
		probe.transform.origin = at - probe.motion - Vector3.UP * 0.45
		t.check(space.cast_motion(probe)[0] > 0.999, "walk to the students at %s" % at)
		old_flights[station] = life.frame_at(station, 12.1)
	t.check(life.find_children("*", "CollisionObject3D", true, false).is_empty(), "no actors or targets to hit")
	hub.study_spots[Flight.GATE].action.call()
	var g := session.overlay as Group
	if t.check(g != null, "open the existing conversation"):
		t.eq(life._assignment, Flight.GATE, "the real assignment takes over")
		g.choose(1)
		t.check(g.hint and not life._air_mastered, "a Bolt cannot teach the Burst")
		g.choose(2)
		t.check(g.step == Group.Step.DRAW and not life._air_mastered, "choosing the answer is not enough")
		_burst(g)
		t.check(g.step == Group.Step.DONE and life._air_mastered and life._solved, "drawing Air Burst actually teaches the pupils")
		g.leave()
		t.eq(life._assignment, -1, "scheduled flight resumes after talking")
		for station: int in old_flights:
			t.check(life.frame_at(station, 12.1).size() > old_flights[station].size(), "both classes coordinate a second bird")
		var returning := Life.new()
		returning._read_air_seal()
		t.check(returning._air_mastered, "the earned Air seal survives a new visit")
		returning.free()
	session.queue_free()
	await get_tree().process_frame
	Save.set_value(Lesson.KEY, old)
	Save.set_value("hub_place", place)
	Breakable.quiet = false
	Physique.forced = ""


func test_paper_flight_timing_motion_and_budget() -> void:
	var old: Variant = Save.get_value(Lesson.KEY, 0)
	var prefs: Variant = Save.get_value("settings", {})
	Save.set_value(Lesson.KEY, 7)
	Save.set_value("settings", {"camera_motion": "off"})
	var life := Campus.new()
	add_child(life)
	life.set_process(false)
	Save.set_value("settings", prefs)
	Save.set_value(Lesson.KEY, old)
	t.check(life._paper_still and not life._air_mastered, "saved motion and only the Air seal count")
	var gate := Flight.GATE
	var quiet := life.frame_at(gate, 9.1)
	t.check(quiet == life.frame_at(gate, 15.8), "no spins, flight or flashing at rest")
	get_tree().call_group(&"ordan_motion_preferences", "set_motion_preference", "normal")
	var receiver: Node3D = life._people[life._desk_start + gate * 2][0]
	var crown: Vector3 = receiver.transform * Vector3(0.24, 2.32, 0.0) - life._class_feet[gate]
	var landed := false
	var perch := life.frame_at(gate, 12.1)
	for xf: Transform3D in perch:
		if xf.origin.distance_to(crown) < 0.003:
			landed = true
	t.check(landed and perch != life.frame_at(gate, 9.1), "the apprentice's escaped page perches on the real hat")
	var demo := life.frame_at(gate, 3.2)
	life.set_story_stage(1)
	t.check(life.frame_at(gate, 3.2).size() > demo.size(), "finishing the library brings a paper escort")
	t.check(life.frame_at(gate, 19.1).size() < demo.size(), "the shared bell still dismisses the class")
	t.check(life.frame_at(gate, 3.2, false).size() < demo.size(), "fewer moving pieces at distance")
	var nodes := life.get_child_count()
	var peak := 0
	var contained := true
	for station: int in [Flight.GATE, Flight.TERRACE]:
		for earned: bool in [false, true]:
			life._air_mastered = earned
			for tick in 85:
				var pose := life.frame_at(station, tick * 0.25)
				peak = maxi(peak, pose.size())
				var bounds := life._sky[station].multimesh.custom_aabb
				for piece: Transform3D in pose:
					contained = contained and bounds.has_point(piece.origin)
				t.eq(life._sky[station].multimesh.visible_instance_count, pose.size(), "nothing clipped from the group batch")
	t.check(contained, "paper flight stays inside the station's culling box")
	t.check(peak <= Life.FX_CAPACITY and life.get_child_count() == nodes, "no extra batches or scene churn")
	get_tree().call_group(&"ordan_motion_preferences", "set_motion_preference", "reduced")
	t.check(life.frame_at(gate, 9.1) == life.frame_at(gate, 15.8), "live reduction settles the practised pair too")
	life.queue_free()
	await get_tree().process_frame
