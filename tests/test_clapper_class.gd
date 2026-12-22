extends Node
## Read each local box before the same MultiMesh write as the visual hub.
const Life := preload("res://scripts/ordan/hub/academy_life.gd")
const Bell := preload("res://scripts/ordan/hub/clapper_class.gd")
const Course := preload("res://scripts/ordan/hub/academy_course.gd")
const Lesson := preload("res://scripts/ordan/hub/lesson_panel.gd")
var t


class Campus extends Life:
	var trace := false
	var cells: Array[Transform3D] = []
	var tints: Array[Color] = []

	func _box(p: Vector3, size: Vector3, c: Color, energy := 0.14, rot := Basis.IDENTITY) -> void:
		if trace:
			cells.append(Transform3D(rot.scaled_local(size),p))
			tints.append(c)
		super._box(p,size,c,energy,rot)

	func render_at(seconds: float, detail := true) -> Array[Transform3D]:
		_time = seconds
		cells = []
		tints = []
		trace = true
		_paint_lesson(Bell.STATION,detail)
		trace = false
		return cells

	func center_at(point: Vector3) -> bool:
		for cell in cells:
			if cell.origin.distance_squared_to(point)<0.00001:
				return true
		return false


func test_east_class_requires_lecture_completion_and_yields_to_conversation() -> void:
	if not t.check(Save._scratch,"isolated progress only"):
		return
	var old := {}
	for key: String in [Course.BOOK[6],Course.BOOK[7],Course.KEY,"hub_place"]:
		old[key] = Save.get_value(key,"")
	var seals := Lesson.saved_seals()
	Save.set_value(Course.BOOK[6],0)
	Save.set_value(Course.KEY,"completed")
	Save.set_value(Course.BOOK[7],Course.pages(7)-1)
	var session := AcademySession.start(self,true)
	var hub := session.scene as AcademyHub
	var life := Campus.new()
	life.name = "evening_classes"
	hub.add_child(life)
	life.set_process(false)
	life.set_motion_preference("normal")
	var i := Bell.STATION
	var normal := life.render_at(4.24)
	t.check(not life._bell_pair(i) and not life.tints.has(Bell.BELL),"a later bestiary checkpoint and partial chapter do not count")
	Save.set_value(Course.BOOK[7],str(Course.pages(7)))
	life._read_air_seal()
	t.check(life.render_at(4.24)==normal,"a string is not an earned bookmark")
	Save.set_value(Course.BOOK[7],Course.pages(7))
	life._read_air_seal()
	t.check(life._bell_pair(i) and life.render_at(4.24)!=normal and life.tints.has(Bell.BELL),"finishing chapter eight directly starts the bell")
	for j in life._sky.size():
		t.eq(life._bell_pair(j),i==j,"only the Arcane walk Earth pair changes")
	var at := hub.study_spots[i].global_position
	t.check(at.is_equal_approx(Vector3(23,1.5,-41)) and Life.school_at(i)=="earth","the original Earth prompt")
	await get_tree().physics_frame
	await get_tree().physics_frame
	var space := hub.get_world_3d().direct_space_state
	var probe := PhysicsShapeQueryParameters3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.36
	probe.shape = sphere
	probe.collision_mask = VoxelPart.LAYER_WORLD
	probe.transform.origin = at+Vector3(0,-0.42,3.0)
	probe.motion = Vector3.FORWARD*3.0
	t.check(space.cast_motion(probe)[0]>0.999,"open approach from the south")
	t.check(life.find_children("*","CollisionObject3D",true,false).is_empty(),"no new physical targets")
	hub.study_spots[i].action.call()
	t.check(session.overlay!=null and life._assignment==i and not life._bell_pair(i),"the normal lesson takes priority")
	if session.overlay!=null:
		session.overlay.call("leave")
	t.check(life._bell_pair(i),"leaving the lesson restores the show")
	t.check(Course.bookmark(6)==0 and Course.bookmark(7)==Course.pages(7),"the demonstration cannot fill in a missing chapter")
	t.eq(Lesson.saved_seals(),seals,"no automatic class seal")
	session.queue_free()
	await get_tree().process_frame
	for key in old:
		Save.set_value(key,old[key])
	Breakable.quiet = false
	Physique.forced = ""


func test_clapper_locks_then_shatters_and_stays_inside_the_existing_batch() -> void:
	var life := Campus.new()
	add_child(life)
	life.set_process(false)
	life._steam.stamps = Bell.LECTURE
	life.set_motion_preference("normal")
	var nodes := life.get_child_count()
	var mm := life._sky[Bell.STATION].multimesh
	var ball := Bell.striker(0.0,1.0)
	life.render_at(1.73)
	var loose := Bell.striker(1.73,1.0)
	t.check(loose.x < -0.20 and life.center_at(loose) and Bell.recoil(1.73)<-0.1,"a free striker swings and both pupils flinch")
	t.check(Bell.hand(0.70,true)>Bell.hand(0.70,false) and Bell.hand(8.85,false)>Bell.hand(8.85,true),"partners swap the Earth gesture")
	life.render_at(3.16)
	t.check(life.tints.has(Bell.BLUE) and not life.tints.has(Bell.SEAM),"Ice comes separately")
	var held := life.render_at(Bell.STILL)
	var bolt := life.tints.find(Bell.SEAM)
	t.check(life.center_at(ball) and life.tints.has(Bell.BLUE) and bolt>=0 and held[bolt].origin.x>0.2,"second stone travels toward a locked snowflake")
	var other := life.render_at(8.0+Bell.STILL/0.8)
	bolt = life.tints.find(Bell.SEAM)
	t.check(bolt>=0 and other[bolt].origin.x< -0.2,"pupil repeats from the other book")
	var low := 0
	for cell in life.render_at(6.54):
		if cell.origin.y < 0.30:
			low += 1
	t.check(low>=6 and not life.center_at(ball),"falling chips leave an empty strap")
	life.render_at(7.80)
	t.check(life.center_at(ball) and not life.tints.has(Bell.BLUE),"the striker is restored before the next turn")
	t.check(life.render_at(Bell.STILL,false).size()<held.size(),"distant detail costs fewer cells")
	for mode: String in ["off","reduced"]:
		life.set_motion_preference(mode)
		var quiet := life.render_at(1.7)
		t.check(quiet==life.render_at(5.98) and quiet==life.render_at(19.0) and life.tints.has(Bell.BLUE),"motion preference holds the teaching pose through the break")
	life.set_motion_preference("normal")
	var intact := true
	var fits := true
	var peak := 0
	for j in 211:
		var pose := life.render_at(j*0.1)
		intact = intact and pose.size()==mm.visible_instance_count
		peak = maxi(peak,pose.size())
		for cell in pose:
			var half := (cell.basis.x.abs()+cell.basis.y.abs()+cell.basis.z.abs())*0.5
			fits = fits and mm.custom_aabb.has_point(cell.origin-half) and mm.custom_aabb.has_point(cell.origin+half)
	t.check(fits and intact and peak<=Life.FX_CAPACITY,"no clipped cells or dropped instances")
	t.eq(life.get_child_count(),nodes,"no per-frame nodes")
	life.queue_free()
	await get_tree().process_frame
