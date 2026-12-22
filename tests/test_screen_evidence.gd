extends Node
## The real boot scenes, observed in memory only. No QA files in the gate.
const Screen := preload("res://scripts/qa/screen_evidence.gd")
var t


class Witness extends "res://scripts/qa/play_coverage.gd":
	var seen := []

	func _ready() -> void:
		_screens = true
		_observe()

	func _emit(event: String, attempt: int, details := {}) -> void:
		if event=="screen" and attempt==0:
			seen.append(details)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _close(s: AcademySession) -> void:
	if is_instance_valid(s.ui.book):
		s.close_book()
	get_tree().paused = false
	s.queue_free()
	await _frames(3)
	Physique.forced = ""


func test_fresh_ui_entries_wait_for_the_actual_screen() -> void:
	var observer := Witness.new()
	add_child(observer)
	var expected := {"boot":"language","first_run":"language","title":"title",
		"maker":"maker","hub":"hub","grimoire":"grimoire"}
	for route: String in expected:
		observer.seen.clear()
		var s := AcademySession.start(self,true,route)
		await _frames(1)
		t.check(observer.seen.is_empty(),"no immediate credit for "+route)
		await _frames(4)
		t.eq(observer.seen,[{"entry":route,"screen":expected[route]}],"one live screen: "+route)
		if route=="grimoire":
			s.close_book()
			t.eq(Screen.observe(s),{"entry":"grimoire","screen":"hub"},"an underlying hub is not a book")
		await _close(s)
	observer.free()


func test_local_demo_enters_the_language_grid_on_its_own_route() -> void:
	var observer := Witness.new()
	add_child(observer)
	var demo := preload("res://scripts/ordan/hub/local_demo.gd").new()
	demo.headless = true
	add_child(demo)
	await _frames(5)
	t.eq(observer.seen,[{"entry":"demo","screen":"language"}],"distinct demo route and complete language grid")
	demo.title.langs[0][1].hide()
	t.check(Screen.observe(demo).is_empty(),"demo also needs every language")
	await _close(demo)
	observer.free()


func test_hidden_menu_and_incomplete_grid_do_not_count() -> void:
	var observer := Witness.new()
	add_child(observer)
	var s := AcademySession.start(self,true,"boot")
	s.title.langs[0][1].hide()
	await _frames(4)
	t.check(observer.seen.is_empty(),"one missing language option invalidates the grid")
	s.title.langs[0][1].show()
	t.eq(Screen.observe(s),{"entry":"boot","screen":"language"},"restored grid")
	s.title.root.hide()
	t.check(Screen.observe(s).is_empty(),"hidden title root")
	await _close(s)
	observer.free()


func test_scene_removed_between_samples_never_gets_a_receipt() -> void:
	var observer := Witness.new()
	add_child(observer)
	var s := AcademySession.start(self,true,"title")
	await _frames(2)
	t.check(not Screen.observe(s).is_empty(),"menu initially ready")
	await _close(s)
	t.check(observer.seen.is_empty(),"deferred observer ignores stale references")
	observer.free()


func test_regular_qa_and_test_gate_keep_screen_tracing_off() -> void:
	var observer := preload("res://scripts/qa/play_coverage.gd").new()
	add_child(observer)
	t.check(not observer._screens and observer._sink==null,"opt-in only, never in the test gate")
	observer.free()
