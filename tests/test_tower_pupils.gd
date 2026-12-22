extends Node
## Stage only the two independent ledgers. Read the geometry as it goes
## into the visual hub's real MultiMeshes, even on a headless renderer.
const Life := preload("res://scripts/ordan/hub/academy_life.gd")
const Visitors := preload("res://scripts/ordan/hub/tower_pupils.gd")
const Tower := preload("res://scripts/ordan/hub/tower_lesson.gd")
const Ink := preload("res://scripts/ordan/book/ink_scrolls.gd")
const Pen := preload("res://tests/test_tower_lesson.gd")
const Spar := preload("res://tests/test_rival_lesson.gd")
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

	func clear_trace() -> void:
		trace = true
		cells.clear()
		tints.clear()


func test_five_door_readers_only_teach_their_rival_after_a_local_stamp() -> void:
	if not t.check(Save._scratch,"scratch academy"):
		return
	var stamps: Variant = Save.get_value(Tower.RECORD,{})
	var copied: Variant = Save.get_value(Ink.STUDY,{})
	var hub := AcademyHub.open(self,true,"court",false)
	var life := Campus.new()
	hub.add_child(life)
	life.set_process(false)
	life.set_motion_preference("normal")
	var seats := life._people.size()
	var visitors := Visitors.new()
	life.add_child(visitors)
	visitors.setup(life,hub.spots)
	visitors.set_process(false)
	t.eq(visitors.readers.size(),5,"one visitor at each real door")
	t.check(life._people.size()==seats and life._books.size()==seats,"class indices are stable")
	t.check(life.find_children("*","CollisionObject3D",true,false).is_empty(),"no physical targets")
	var now := 0.0
	for r in visitors.readers:
		var wing := String(r.door.get_meta("tower"))
		var id: String = Tower.WINGS[wing][0]
		var eye := r.door.position+r.door.basis.z*2.2
		var local := r.door.to_local(r.pupil.global_position)
		t.check(local.x< -1.86 and absf(local.z)<0.01,"beside the door, clear of the return path")
		var marks := {}
		marks["sound" if wing!="elements" else "gravity"] = true
		marks[id] = "true"
		Save.set_value(Tower.RECORD,marks.duplicate())
		Save.set_value(Ink.STUDY,{})
		life.clear_trace()
		visitors.sample(eye,now)
		t.check(r.stage==Visitors.READING and r.pupil.visible and life.cells.is_empty(),"no spoilers at "+wing)
		marks[id] = true
		Save.set_value(Tower.RECORD,marks.duplicate())
		visitors.sample(eye,now+0.5)
		life.clear_trace()
		visitors.sample(eye,now+1.6)
		t.check(r.stage==Visitors.TEACHING and life.cells.size() in range(3,46),"the pen is moving")
		life.clear_trace()
		visitors.sample(eye,now+3.5)
		var drawn := PackedVector2Array()
		for cell in life.cells:
			var point := r.door.to_local(r.chalk.to_global(cell.origin))
			drawn.append(Vector2(point.x,-point.y))
		t.check(drawn.size()==48 and life.tints[0]==Visitors.START and
			Ink.matches(Tower.RIVALS[wing],drawn),"unmirrored rival stroke at "+wing)
		t.check(not Ink.copied(r.school) and Tower.record().size()==2,"the display earns no ink or stamp")
		var learned := {}
		learned[r.school] = true
		Save.set_value(Ink.STUDY,learned)
		visitors.sample(eye,now+4.0)
		visitors.sample(eye,now+4.6)
		t.check(r.stage==Visitors.CHEERING and r.book.position.y>1.8,"winged book perches on the hat")
		visitors.sample(eye,now+6.5)
		t.check(r.book.position.y<1.1,"the book comes back")
		visitors.sample(Vector3.ZERO,now+7.0)
		t.check(not r.pupil.visible and not r.book.visible and not r.chalk.visible,"hidden at the courtyard")
		now += 8.0
	hub.queue_free()
	await get_tree().process_frame
	Save.set_value(Tower.RECORD,stamps)
	Save.set_value(Ink.STUDY,copied)
	Breakable.quiet = false
	Physique.forced = ""


## A headless court skips scenery. Attach just its actual class and
## seating pass, leaving the wizard, camera and door actions intact.
func _readers_at(hub: AcademyHub) -> Visitors:
	var life := Life.new()
	life.name = "evening_classes"
	hub.add_child(life)
	hub._seat_tower_readers(life)
	life.set_process(false)
	var guests := hub.get_node("evening_classes/TowerReaders") as Visitors
	guests.set_process(false)
	return guests


func _stages(guests: Visitors) -> Dictionary:
	var result := {}
	for r in guests.readers:
		guests.sample(r.door.global_position+r.door.basis.z*2.2,10.0)
		result[r.school] = r.stage
	return result


func test_only_the_copied_rival_gets_wings_on_a_real_return_to_the_door() -> void:
	if not t.check(Save._scratch,"scratch academy"):
		return
	var old := {}
	for key in [Tower.RECORD,Ink.STUDY,"settings","hub_place"]:
		old[key] = Save.get_value(key,null)
	Save.set_value("settings",{"arrive":"court","camera_motion":"off"})
	Save.set_value(Tower.RECORD,{"gravity":true})
	Save.set_value(Ink.STUDY,{})
	var hand := Pen.new()
	add_child(hand)
	var s := AcademySession.start(self,true)
	await get_tree().process_frame
	var first := _readers_at(s.scene as AcademyHub)
	for r in first.readers:
		if r.school=="lightning":
			s.focus = r.door
			break
	hand._key(KEY_E)
	hand._draw_glyph("alchemy",MOUSE_BUTTON_LEFT)
	var before := _stages(first)
	t.eq(before,{"lightning":Visitors.TEACHING,"metal":Visitors.TEACHING,
		"shadow":Visitors.READING,"life":Visitors.READING,"arcane":Visitors.READING},"two doors stamped")
	hand._key(KEY_T)
	for i in 360:
		if not s._busy:
			break
		await get_tree().process_frame
	var duel := s.scene as DuelMatch
	if t.check(duel!=null and duel.opts.get("rival_lesson","")=="lightning","same visitor's bout"):
		# This headless academy omits the observer that a visible duel
		# installs. Feed it the same live hand, sight and release events.
		if not duel.court.has_node("CastRecord"):
			Spar.Study.attach(duel.court, duel.casters)
		var student: CasterInput = duel.inputs[0]
		student.human = false
		student.frame_clock = true
		student.cam.frame_clock = true
		var lesson := Spar.new()
		lesson.t = t
		add_child(lesson)
		if t.check(await Spar.Kit.fight(self,duel),"bow in the academy") and await lesson._wait_for_example(duel,"lightning"):
			await lesson._answer(duel,"lightning")
		lesson.queue_free()
		await s.back_to_academy()
		await get_tree().physics_frame
		var hub := s.scene as AcademyHub
		var again := _readers_at(hub)
		var door := hub.pick_spot()
		again._process(0.0)
		var visible := []
		for r in again.readers:
			if r.pupil.visible and r.door==door and r.book.visible and r.chalk.visible:
				visible.append(r.school)
		t.eq(visible,["lightning"],"actual return camera sees the right reader beside the active door")
		before["lightning"] = Visitors.CHEERING
		t.eq(_stages(again),before,"the other four doors keep their previous lessons")
		t.eq(Tower.record(),{"alchemy":true,"gravity":true},"no extra answers from the display")
		t.check(Ink.copied("lightning") and not Ink.copied("metal"),"only one copy")
	s.queue_free()
	hand.queue_free()
	await get_tree().process_frame
	for key in old:
		Save.set_value(key,old[key])
	Breakable.quiet = false
	Physique.forced = ""


func test_wings_stay_in_one_batch_and_reduced_motion_keeps_a_complete_example() -> void:
	if not t.check(Save._scratch,"scratch academy"):
		return
	var stamps: Variant = Save.get_value(Tower.RECORD,{})
	var copied: Variant = Save.get_value(Ink.STUDY,{})
	Save.set_value(Tower.RECORD,{"alchemy":true})
	Save.set_value(Ink.STUDY,{"lightning":true})
	var life := Campus.new()
	add_child(life)
	life.set_process(false)
	life.set_motion_preference("normal")
	var spot := HubSpot.new()
	spot.set_meta("tower","elements")
	life.add_child(spot)
	var visitors := Visitors.new()
	life.add_child(visitors)
	visitors.setup(life,[spot])
	visitors.set_process(false)
	var r := visitors.readers[0]
	var eye := Vector3(0,1.4,2.2)
	var count := life.get_child_count()
	var fits := true
	var intact := true
	for frame in 121:
		life.clear_trace()
		visitors.sample(eye,frame/20.0)
		intact = intact and life._painted==life.cells.size() and life.cells.size()<=Visitors.CELLS
		for cell in life.cells:
			var half := (cell.basis.x.abs()+cell.basis.y.abs()+cell.basis.z.abs())*0.5
			var bounds := r.chalk.multimesh.custom_aabb
			fits = fits and bounds.has_point(cell.origin-half) and bounds.has_point(cell.origin+half)
	t.check(intact and fits and life.get_child_count()==count,"no dropped chalk, clipped wings or new nodes")
	for mode in ["reduced","off"]:
		life.set_motion_preference(mode)
		visitors.sample(eye,7.0)
		var book := r.book.transform
		var body := r.pupil.transform
		t.check(life._painted==56 and r.book.position.y<1.1,"complete stroke and eight still feathers")
		life.clear_trace()
		visitors.sample(eye,11.0)
		t.check(life.cells.is_empty() and r.book.transform==book and r.pupil.transform==body,
			"still visitors do not flutter or repaint")
		life.set_motion_preference("normal")
		visitors.sample(eye,11.1)
	life.queue_free()
	await get_tree().process_frame
	Save.set_value(Tower.RECORD,stamps)
	Save.set_value(Ink.STUDY,copied)
