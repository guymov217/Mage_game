extends "res://scripts/ordan/hub/academy_course.gd"
## A side entrance to the Library. The first lesson's gestures, real
## room-scale contacts, then the chapter's mixed exam. No story recorder.
const Bindery := preload("res://scripts/ordan/hub/night_bindery.gd")
const TASK := ["night_river","night_wing","night_flock"]
const NOTES := [
	"Ink is leaking onto my map. Block the stream!",
	"Steam lifts the paper. Wind sends it home.",
	"Dry the ink first. The paper reads your strokes."
]


func prepare(silent: bool, _restart := false, _review := -1, _path := "") -> void:
	headless = silent
	mode = ""
	index = 0
	_end = TASK.size()


func destination() -> String:
	return TASK[index] if index<2 else "library"


func open_prepared() -> void:
	var slot := CreatureDirector.index_of("ink_drops" if index==0 else "foldling_crane")
	trial = CreatureDirector.open(self,slot,headless,index==2,AcademySession.saved_look(),TASK[index])
	trial.caster.draw_then_aim = true
	trial.caster.ctx.wand_code = Parts.saved(Save)
	trial.wizard.show_wand_build(trial.caster.ctx.wand_code)
	trial.set_meta("course_step",index+1)
	trial.set_meta("course_total",_end)
	trial.set_meta("course_end",_end)
	trial.set_meta("night_watch",NOTES[index])
	if index==2:
		trial.mystery = Bindery.new()
		trial.add_child(trial.mystery)
		trial.mystery.start(trial)
	_changing = false
	if not headless:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
