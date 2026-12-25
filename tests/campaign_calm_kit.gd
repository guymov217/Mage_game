extends "res://tests/campaign_hand.gd"
## A real course room for the reading suites: real mouse and key events, and the lines the view paints, headless too.
const Course := preload("res://scripts/ordan/hub/academy_course.gd")
const View := preload("res://scripts/creatures/trial_view.gd")
const Early := preload("res://tests/campaign_input_early.gd")
const Late := preload("res://tests/campaign_input_late.gd")
const LATER := [5,6,8,10,12,14,15,17,19,20,22,24,26,28,29,31,33]
var _hits := 0


func _room(beat: int, mode := "") -> Course:
	var chapter := Course.STARTS.bsearch(beat,false)-1
	Save.set_value(Course.BOOK[chapter],beat-int(Course.STARTS[chapter]))
	var c := Course.new()
	add_child(c)
	c.start(true,false,-1,Course.PATHS[chapter] if mode.is_empty() else ("" if mode=="trials" else mode))
	_ready_room(c)
	return c


func _ready_room(c: Course) -> void:
	attach(c.trial)
	_hits = 0
	c.trial.yard.hits.landed.connect(func(_ev, f: Fighter, _part, _res) -> void:
		if f == c.trial.wizard.f:
			_hits += 1)


## The same view the player sees, given to a room that has no screen.
func _screen(d: CreatureDirector) -> View:
	var view := View.new()
	view.d = d
	d._view = view
	d.add_child(view)
	return view


func _close(c: Course) -> void:
	stopped = false
	release_controls()
	c.queue_free()
	await frames(3)


func _step(seconds: float) -> void:
	for i in ceili(seconds*120.0):
		await get_tree().physics_frame
