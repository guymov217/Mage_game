extends Node
## The regular test runner owns a disposable profile. Only fixtures write.
const Awards := preload("res://scripts/ordan/book/academy_awards.gd")
const Book := preload("res://scripts/ordan/book/grimoire.gd")
const Ink := preload("res://scripts/ordan/book/ink_scrolls.gd")
const View := preload("res://scripts/ordan/book/book_view.gd")
const Course := preload("res://scripts/ordan/hub/academy_course.gd")
const Students := preload("res://scripts/ordan/hub/lesson_panel.gd")
const Exam := preload("res://scripts/ordan/hub/exam_board.gd")
var t


func _counts(use_profile := true) -> Array:
	var out := []
	for medal in Awards._read(use_profile):
		out.append(medal.count)
	return out


func _find(view: View, caption: String) -> Button:
	for b in view.sheet.get_children():
		if b is Button and b.visible and b.text==Loc.t(caption):
			return b
	return null


func _press(view: View, caption: String) -> bool:
	var b := _find(view,caption)
	if not t.check(is_instance_valid(b) and not b.disabled, "button available: "+caption):
		return false
	b.pressed.emit()
	return true


func _record(subject: String, payload := "", outcome := "known") -> void:
	Book.record({"subject":subject,"payload":payload,"form":"bolt","outcome":outcome,
		"surface":"stone","trace":PackedVector2Array([Vector2.ZERO,Vector2.ONE])})


func _story() -> void:
	for i in Course.BOOK.size():
		Save.set_value(Course.BOOK[i],Course.pages(i))


func test_primer_and_locked_medals_do_not_write_the_profile() -> void:
	# Different backup and live bytes expose accidental writes of identical data.
	Save.set_value("settings",{"camera_motion":"reduced"})
	Save.set_value("settings",{"camera_motion":"full"})
	var before := Save.data.duplicate(true)
	var disk := FileAccess.get_file_as_string(Save.path)
	var backup := FileAccess.get_file_as_string(Save.path+".bak")
	var view := View.new()
	add_child(view)
	await get_tree().process_frame
	t.check(view.primer,"a new student sees just the four samples")
	_press(view,"Achievements")
	await get_tree().process_frame
	t.eq(_counts(),[0,0,0,0,0,0,0,0],"samples do not count")
	var visited := []
	for i in 8:
		for b in view.sheet.get_children():
			if b is Button and b.visible and b.has_meta("medal") and b.get_meta("medal")==i:
				b.pressed.emit()
				break
		await get_tree().process_frame
		visited.append(view._medal)
	t.eq(visited,[0,1,2,3,4,5,6,7],"all eight goals are readable before unlocking")
	_press(view,"Back")
	await get_tree().process_frame
	t.check(view.primer and view._medal<0,"back to the primer")
	t.eq(Save.data,before,"no new state")
	t.eq(FileAccess.get_file_as_string(Save.path),disk,"same save")
	t.eq(FileAccess.get_file_as_string(Save.path+".bak"),backup,"no backup rotation")
	view.queue_free()


func test_reject_malformed_and_incomplete_evidence() -> void:
	Save.set_value("first_lesson_done",1)
	Save.set_value(Students.KEY,17)
	Save.set_value(Exam.STAMP,"seal")
	Save.set_value(Course.BOOK[0],Course.pages(0)+1)
	Save.set_value(Course.BOOK[1],true)
	Save.set_value(Ink.SAVE,{"animation":true,"lightning":"true"})
	Save.set_value("ordan_bestiary",{"ink_drops":{"core":0,"chapter":1},
		"foldling_crane":{"core":false,"chapter":2},"unknown":{"core":true,"chapter":7}})
	var fake := []
	for subject: String in ["water","ice","earth","air","lightning"]:
		fake.append({"key":Book.key_for(subject,"fire","bolt"),"state":"known",
			"subject":subject,"payload":"fire","form":"bolt","surface":"stone","attempts":1,"hits":1})
	fake[0].hits = 1.5
	fake[1].surface = "sky"
	fake[2].erase("hits")
	fake[3].attempts = 0
	fake[4].key = "wrong"
	Save.set_value(Book.SAVE_KEY,fake)
	t.eq(_counts(),[0,0,0,0,0,0,0,0],"no repaired counts, forged keys or orphan seal")
	Save.set_value(Book.SAVE_KEY,{"water":true})
	Save.set_value("ordan_bestiary",["ink_drops"])
	t.eq(_counts(),[0,0,0,0,0,0,0,0],"wrong containers")


func test_only_distinct_resolved_recipes_and_distinct_schools_count() -> void:
	_record("water","fire","seen")
	_record("fire","water","tried")
	_record("fire","fire")
	_record("fire","fire")
	_record("air")
	Save.load_save()
	var rows: Array = Book._saved().duplicate(true)
	rows.append(rows[0].duplicate(true))
	Save.set_value(Book.SAVE_KEY,rows)
	t.eq(_counts(),[0,0,2,0,0,0,0,0],"one-school repetitions and duplicate rows")
	_record("fire","water")
	_record("fire","water","tried")
	t.eq(_counts(),[0,0,3,1,0,0,0,0],"one real paired discovery survives later misses")


func test_progress_uses_each_record_independently() -> void:
	Save.set_value(Students.KEY,10)
	Save.set_value(Course.BOOK[2],Course.pages(2))
	Save.set_value(Ink.SAVE,{"lightning":1,"animation":true})
	Save.set_value("ordan_bestiary",{"ink_drops":{"core":false,"chapter":1.0}})
	t.check(Ink.decipher("gravity",Ink.pattern("gravity")),"decipher one genuine unlocked scroll")
	t.eq(_counts(),[0,2,0,0,1,1,1,0],"counts only these two seals, one scroll, one creature and one chapter")
	_story()
	t.eq(_counts()[7],0,"eight chapters alone do not certify the Rector duel")
	Save.set_value(Exam.STAMP,true)
	t.check(not Awards.snapshot()[7].earned,"exact signing record required")


func test_existing_complete_profile_and_probe_suppression() -> void:
	_story()
	Save.set_value(Exam.STAMP,"seal")
	Save.set_value(Students.KEY,15)
	Save.set_value("first_lesson_done",true)
	var records := {}
	for row: Dictionary in CreatureDirector.encounters():
		records[row.id] = {"core":row.boss,"chapter":row.stats.chapter.value}
	Save.set_value("ordan_bestiary",records)
	var ink := {}
	for id in Ink.CLUES:
		ink[id] = true
	Save.set_value(Ink.SAVE,ink)
	for subject: String in ["earth","air","fire","water","lightning"]:
		_record(subject)
	_record("earth","fire")
	Save.load_save()
	var before := Save.data.duplicate(true)
	t.eq(_counts(),[1,4,5,1,21,19,8,1],"existing JSON profile and capped counts")
	for medal in Awards.snapshot():
		t.check(medal.earned and medal.count==medal.total,medal.title)
	t.eq(_counts(false),[0,0,0,0,0,0,0,0],"probes ignore even complete profile evidence")
	var view := View.new()
	add_child(view)
	await get_tree().process_frame
	_press(view,"Academy seal")
	_press(view,"Achievements")
	_press(view,"Back")
	await get_tree().process_frame
	t.check(view._show_seal and view._medal<0,"back to the Rector page")
	t.eq(Save.data,before,"no migration, grants or writes")
	view.queue_free()


func test_paging_filters_and_scroll_slot_survive_a_round_trip() -> void:
	Save.set_value(Course.BOOK[2],Course.pages(2))
	for subject: String in ["fire","water","earth","air","ice","lightning"]:
		_record(subject)
	var view := View.new()
	add_child(view)
	await get_tree().process_frame
	_press(view,"Next")
	await get_tree().process_frame
	var tab := _find(view,"Achievements")
	for caption: String in ["Previous","Next"]:
		var nav := _find(view,caption)
		t.check(tab!=null and nav!=null and not tab.get_rect().intersects(nav.get_rect()),"separate "+caption)
	_press(view,"Achievements")
	_press(view,"Back")
	t.check(view.active==5 and view._medal<0,"return to the same page and selected entry")
	_press(view,"Filter by school")
	var filter := view.school
	_press(view,"Achievements")
	_press(view,"Back")
	t.check(not filter.is_empty() and view.school==filter and view.rows.size()==1,"keep the filter")
	view._scroll_page(2,1)
	_press(view,"Achievements")
	_press(view,"Back")
	await get_tree().process_frame
	var pad: Ink
	for child in view.sheet.get_children():
		if child is Ink and child.visible:
			pad = child
	t.check(pad!=null and pad.scope=="gravity" and Ink.record().is_empty(),"return to the same unearned scroll")
	view.queue_free()
