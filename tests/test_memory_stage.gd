extends "res://tests/duel_a_kit.gd"
## Rows use the runner's private save. The stage itself never writes to Save.
const Stage := preload("res://scripts/ordan/hub/memory_stage.gd")
const Art := preload("res://scripts/ordan/hub/memory_stage_art.gd")
const Course := preload("res://scripts/ordan/hub/academy_course.gd")
const Exam := preload("res://scripts/ordan/hub/exam_board.gd")
const Clock := preload("res://tests/duel_c_kit.gd")


func _records() -> Dictionary:
	var out := {}
	for key in Course.BOOK+[Course.MASTER,Course.KEY,Exam.STAMP,"hub_place","study_seals_v1"]:
		out[key] = Save.get_value(key,null)
	return out


func _restore(before: Dictionary) -> void:
	for key in before:
		Save.set_value(key,before[key])


func _fresh() -> void:
	for key in Course.BOOK:
		Save.set_value(key,0)
	Save.set_value(Exam.STAMP,"")


func test_programme_is_personal_even_for_late_shortcuts_and_a_stale_seal() -> void:
	var before := _records()
	_fresh()
	Save.set_value(Course.KEY,"completed")
	Save.set_value(Course.MASTER,"completed")
	Save.set_value(Exam.STAMP,"seal")
	t.eq(Stage.programme(),[0],"trial credit and a stale seal reveal no campaign scenes")
	Save.set_value(Course.BOOK[5],Course.pages(5))
	Save.set_value(Course.BOOK[3],Course.pages(3)-1)
	Save.set_value(Course.BOOK[6],77)
	Save.set_value(Course.BOOK[4],2.5)
	t.eq(Stage.programme(),[6,0],"partial, skipped and invalid books do not become victories")
	for chapter in Course.BOOK.size():
		Save.set_value(Course.BOOK[chapter],Course.pages(chapter))
	Save.set_value(Exam.STAMP,"")
	t.eq(Stage.programme(),[8,7,6,5,4,3,2,1,0],"Rector is waiting")
	Save.set_value(Exam.STAMP,"seal")
	t.eq(Stage.programme(),[9,8,7,6,5,4,3,2,1,0],"only a verified graduate gets the crane encore")
	_restore(before)


func test_ten_distinct_shows_recall_each_note_with_support_after_mistakes() -> void:
	var m := Stage.new()
	m.playlist.assign([9,8,7,6,5,4,3,2,1,0])
	m.scene_id = 9
	var mark := Stage.STAR+Vector3.UP
	var off := mark+Vector3.RIGHT*1.76
	for row in 10:
		t.eq(m.scene_id,9-row,"next chapter")
		m.step(off,0.21)
		m.step(mark,0.09)
		m.step(off,0.13)
		m.step(mark,0.17)
		t.check(m.phase=="rest" and not m.choose(0),"passing the star earns nothing")
		m.step(mark,Stage.ARRIVE)
		for pick: int in m.score():
			t.check(m.preview()==pick and m.phase=="show" and not m.choose(pick),"actual sequence and no early credit")
			m.step(mark,Stage.BEAT+0.001)
		m.step(mark,Stage.ASSIST+0.1)
		t.check(m.phase=="answer" and m.preview()==m.next(),"silent reminder")
		for i in m.score().size():
			var wanted := m.next()
			var wrong := (wanted+1)%3
			t.check(not m.choose(wrong) and m.assist and m.mistaken==wrong and m.progress==i,"mistake preserves earlier notes")
			t.check(not m.choose(wanted),"held confirmation cannot bypass cooldown")
			m.step(mark,0.34)
			t.check(m.choose(wanted) and m.progress==i+1,"one valid response")
			m.step(mark,0.34)
		t.check(m.phase=="bow" and m.next()==-1,"finale")
		m.step(mark,Stage.BOW+0.05)
		m.step(mark,1.0)
		t.eq(m.phase,"rest","no auto replay under a stationary player")
	t.eq(m.scene_id,9,"repertoire wraps")
	m.free()


func test_real_glyphs_all_puppets_reduced_motion_and_draw_budget() -> void:
	var m := Stage.new()
	var art := Art.new()
	var courier := Art.new()
	m.add_child(art)
	m.add_child(courier)
	art.position = Stage.STAGE
	courier.position = Stage.POSTS[0]
	var mesh := BoxMesh.new()
	art.build(mesh,-1)
	courier.build(mesh,0)
	for id in Stage.NOTES.size():
		m.scene_id = id
		for i in 3:
			t.check(GlyphShapes.has(Grammar.school(m.school(i)).symbol),"real school glyph")
		for mode in ["normal","reduced","off"]:
			m.set_motion_preference(mode)
			m.phase = "bow"
			m.progress = m.score().size()
			m.step(Stage.STAR+Vector3.UP,0.05)
			var eye := Stage.STAR+Vector3(0,2.03,2.31)
			t.check(art.view(Stage.STAR+Vector3.UP,eye,Vector3.FORWARD,m,id),"near theatre")
			t.check(art.fixed_count>100 and art.fixed_count<=Art.FIXED,"three enamel glyphs and one stage")
			t.check(art.written>100 and art.written<=Art.MOVING,"theatre bound")
			courier.view(Stage.POSTS[0]+Vector3.UP,Stage.POSTS[0]+Vector3.UP*2.0,Vector3.RIGHT,m,id)
			t.check(courier.written>35 and courier.written<=courier.cast_frame.instance_count,"apprentice, book and chapter puppet")
			t.eq(m.still,mode!="normal","motion preference")
	t.check(not art.view(Vector3.ZERO,Vector3.UP,Vector3.FORWARD,m,0) and not art.visible,"hidden at arrival")
	m.free()


func _point(h: AcademyHub, p: Vector3) -> void:
	var camera := h.magister
	for attempt in 4:
		var dir := camera.global_position.direction_to(p)
		camera.yaw = atan2(dir.x,dir.z)
		camera.pitch = asin(dir.y)
		camera.place(0.0)
	await frames(3)


func test_hub_walking_focus_and_use_are_isolated_from_queues_and_progress() -> void:
	var before := _records()
	_fresh()
	var s := AcademySession.start(self,true)
	var hub := s.scene as AcademyHub
	var m := hub.get_node("memory_stage") as Stage
	var snapshot := _records()
	t.check(m.scene_id==0 and m.art==null,"fresh account, no visuals headless")
	t.check(m.find_children("*","CollisionObject3D",true,false).is_empty(),"no scenery collision")
	await Clock.steps(self,15)
	hub.wizard.f.teleport(Vector3(0,0.06,-61.58),true)
	await Clock.steps(self,40)
	hub.walk_path([Vector2(Stage.STAR.x,-Stage.STAR.z)],0.34)
	for i in 640:
		if m.phase=="answer":
			break
		await get_tree().physics_frame
	t.check(not hub.walking() and m.phase=="answer","walk from the rear hall door and watch the demonstration")
	if m.phase=="answer":
		for i in m.score().size():
			var target := m.next()
			await _point(hub,Stage.seat(target))
			if not t.check(s.focus==m._choice[target],"real camera picks "+m.school(target)):
				break
			if i==0:
				hub.book_open = true
				s.use()
				t.eq(m.progress,0,"stale prompt cannot pick a note while book is open")
				hub.book_open = false
			for down in [true,false]:
				var key := InputEventKey.new()
				key.keycode = KEY_E
				key.pressed = down
				get_viewport().push_input(key)
			await Clock.steps(self,32)
		t.check(m.phase=="bow" and hub.queued=="" and not hub.caster.drawing,"whole show with actual E actions")
	var after := _records()
	snapshot.erase("hub_place")
	after.erase("hub_place")
	t.eq(after,snapshot,"no campaign, seal or Master progress")
	s.queue_free()
	await frames(3)
	_restore(before)
	Physique.forced = ""
	Breakable.quiet = false
