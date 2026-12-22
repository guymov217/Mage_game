extends "res://tests/duel_a_kit.gd"
## These checks collect evidence in memory only. They never produce QA files.
const Course = preload("res://scripts/ordan/hub/academy_course.gd")


class Recorder extends "res://scripts/qa/play_coverage.gd":
	var rows := []

	func _ready() -> void:
		_observe()

	func _emit(event: String, attempt: int, details := {}) -> void:
		rows.append({"event":event,"attempt":attempt,"details":details})

	func events(kind: String) -> Array:
		return rows.filter(func(row: Dictionary): return row.event==kind)


func test_stroke_must_reach_the_local_wand_once() -> void:
	var view := Recorder.new()
	add_child(view)
	var c := court()
	await frames(40)
	await draw(c,stroke("M","bolt"))
	t.check(c.caster.charged() and view.events("release").is_empty(),"an orb at the tip is not a release")
	await tap(c)
	var spells := view.events("release")
	t.check(view.events("script").size()==1,"the controller uses the simulation clock")
	t.check(view.events("draw").size()==1 and spells.size()==1,"one observed gesture and release")
	if not spells.is_empty():
		t.check(spells[0].details=={"subject":"fire","order":["fire"],"form":"bolt"},"only catalogue IDs")
	if c.casting.last_event:
		view._cast(c.casting.last_event,c.casting)
		t.check(view.events("unmatched").size()==1 and view.events("release").size()==1,
			"a duplicate event cannot earn another release")
		c.caster.human = false
		view._cast(c.casting.last_event,c.casting)
		t.check(view.events("unmatched").size()==1,"bot event ignored")
	done(c)
	await frames(3)
	view.free()


func test_seminar_keeps_its_room_number_and_separate_ledger() -> void:
	var view := Recorder.new()
	add_child(view)
	var route := preload("res://scripts/ordan/hub/library_seminar.gd").new()
	add_child(route)
	route.prepare(true)
	route.index = 2
	route.open_prepared()
	await frames(5)
	var starts := view.events("start")
	if t.eq(starts.size(),1,"one masterclass room"):
		var info: Dictionary = starts[0].details
		t.check(info.mode=="seminar" and info.arena=="library" and info.get("stage",-1)==2 and info.beat==-1,
			"the mixed encounter never counts towards a story chapter")
	route.queue_free()
	await frames(3)
	view.free()


func test_exiting_a_real_story_room_is_not_a_win() -> void:
	var view := Recorder.new()
	add_child(view)
	var course := Course.new()
	add_child(course)
	course.start(true,false,-1,"story")
	await frames(5)
	var starts := view.events("start")
	t.check(starts.size()==1 and starts[0].details.mode=="story" and starts[0].details.beat==course.beat,
		"room identity assigned after the journal sets the bookmark")
	course.queue_free()
	await frames(3)
	var outcomes := view.events("result")
	t.check(outcomes.size()==1 and outcomes[0].details.outcome=="left","no completion on room exit")
	view.free()


func test_observer_disabled_in_test_gate() -> void:
	var observer := preload("res://scripts/qa/play_coverage.gd").new()
	add_child(observer)
	t.check(observer._sink==null and not observer.is_processing(),"the suite never writes playtest evidence")
	observer.free()
