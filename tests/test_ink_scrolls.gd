extends Node
const Ink := preload("res://scripts/ordan/book/ink_scrolls.gd")
const View := preload("res://scripts/ordan/book/book_view.gd")
const Book := preload("res://scripts/ordan/book/grimoire.gd")
const Course := preload("res://scripts/ordan/hub/academy_course.gd")
var t


func test_scrolls_require_their_own_chapter_even_for_existing_profiles() -> void:
	Save.set_value(Course.BOOK[0], Course.pages(0)-1)
	Save.set_value(Course.BOOK[2], Course.pages(2))
	Save.set_value(Course.BOOK[5], true)
	t.check(not Ink.earned(0) and not Ink.earned(1) and Ink.earned(2) and not Ink.earned(5), "a later bookmark does not award missing chapters")
	t.eq(Ink.next_page(), Vector2i(2,0), "open the first unsolved earned page")
	t.check(not Ink.decipher("sound", Ink.pattern("sound")), "hidden drawing cannot be stamped")
	Save.set_value(Ink.SAVE, {"sound":true,"lightning":1,"gravity":"true","unknown":true})
	t.check(Ink.record().is_empty(), "invalid entries ignored")
	t.check(Ink.decipher("lightning", Ink.pattern("lightning")), "the storm opens its own page")
	Save.load_save()
	t.eq(Ink.next_page(), Vector2i(2,1), "resume at the second storm scroll")
	t.eq(Ink.record(), {"lightning":true}, "save and reload preserve only valid ink")
	t.check(Book.entries().is_empty(), "no discoveries or combat data were created")


func test_all_advanced_schools_can_be_traced_at_different_sizes() -> void:
	var schools := {}
	for ch in Ink.PAGES.size():
		Save.set_value(Course.BOOK[ch], Course.pages(ch))
		for id: String in Ink.PAGES[ch]:
			var school := Grammar.school(id)
			t.check(not school.is_empty() and not school.mvp and not schools.has(id), "distinct school " + id)
			schools[id] = true
			var pts := Ink.pattern(id)
			t.check(not Ink.CLUES[id].is_empty() and pts.size() >= 3 and not Grammar.school(school.counter).is_empty(),"clue and counter " + id)
			for i in pts.size():
				pts[i] = pts[i]*435 + Vector2(802, -112) + Vector2(sin(i*0.7),cos(i*0.7))*0.6
			t.check(Ink.decipher(id,pts), "translated scaled freehand " + id)
			t.check(Ink.decipher(id,Ink.pattern(id)), "repeat " + id)
	t.eq(schools.size(),21,"entire advanced catalogue")
	t.eq(Ink.record().size(),21,"one stamp per school")
	t.eq(Ink.CLUES.size(),21,"exact clue coverage")
	t.check(Book.entries().is_empty(), "no exercise becomes a live cast")


func test_order_and_shape_matter_without_an_input_timer() -> void:
	var copy := Ink.pattern("lightning")
	copy.reverse()
	t.check(not Ink.matches("lightning", copy), "start at the red end")
	t.check(not Ink.matches("lightning", Ink.pattern("life")), "wrong school")
	t.check(not Ink.matches("lightning", PackedVector2Array([Vector2.ZERO,Vector2.ZERO,Vector2.ZERO])), "tap")
	copy[0] = Vector2(NAN,0)
	t.check(not Ink.matches("lightning",copy), "corrupt")
	t.check(not Ink.matches("unknown",copy), "unrecognised school")


func test_book_copy_uses_swapped_pen_and_can_return_to_field_notes() -> void:
	Save.set_value(Course.BOOK[2],Course.pages(2))
	Save.set_value("settings",{"swap_buttons":true,"camera_motion":"reduced"})
	var view := View.new()
	add_child(view)
	await get_tree().process_frame
	view._open_scrolls()
	await get_tree().process_frame
	var pad: Ink
	for child in view.sheet.get_children():
		if child is Ink and child.visible:
			pad = child
	if not t.check(is_instance_valid(pad),"scroll pad drawn"):
		view.queue_free()
		return
	t.check(not pad.is_processing() and pad.pen==MOUSE_BUTTON_RIGHT, "accessibility settings respected")
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	event.position = pad.stencil[0]
	pad._gui_input(event)
	t.check(not pad.active, "other hand ignored")
	event.button_index = MOUSE_BUTTON_RIGHT
	pad._gui_input(event)
	for point in pad.stencil:
		var motion := InputEventMouseMotion.new()
		motion.position = point
		pad._gui_input(motion)
	event.pressed = false
	event.position = pad.stencil[-1]
	pad._gui_input(event)
	await get_tree().process_frame
	t.eq(Ink.record(), {"lightning":true},"real button samples decipher the selected page")
	view._select(0)
	await get_tree().process_frame
	t.check(view.primer and view.active==0, "unchanged book")
	view.queue_free()
