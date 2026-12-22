extends "res://scripts/ordan/hub/academy_course.gd"
## The classroom uses the normal trial inputs, travel and retry loop, with
## no campaign bookmark and no connection to the course's award handler.
const Relay := preload("res://scripts/ordan/hub/library_relay.gd")
const ENCOUNTERS := ["ink_drops","foldling_crane","foldling_crane"]


func prepare(silent: bool, _restart_all := false, _review := -1, _path := "") -> void:
	headless = silent
	mode = ""
	index = 0
	_end = ENCOUNTERS.size()


func destination() -> String:
	return "library"


func open_prepared() -> void:
	var encounter := CreatureDirector.index_of(ENCOUNTERS[index])
	trial = CreatureDirector.open(self,encounter,headless,index==2,AcademySession.saved_look(),"seminar")
	trial.caster.draw_then_aim = true
	trial.caster.ctx.wand_code = Parts.saved(Save)
	trial.wizard.show_wand_build(trial.caster.ctx.wand_code)
	trial.set_meta("course_step",index+1)
	trial.set_meta("course_total",_end)
	trial.set_meta("course_end",_end)
	trial.set_meta("seminar_stage",index)
	var relay := Relay.new()
	trial.add_child(relay)
	trial.mystery = relay
	relay.start(trial,index)
	_changing = false
	if not headless:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
