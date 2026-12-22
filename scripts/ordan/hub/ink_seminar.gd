extends "res://scripts/ordan/hub/academy_course.gd"
## A field trip into chapter five, separate from the campaign recorder.
## The two live duels must end before the mirrors can catch projectiles.
const Route := preload("res://scripts/ordan/hub/koi_route.gd")
const TASK := ["koi_pool","koi_eater","koi_whale"]
const ROLES := ["mana_leech","lantern_eater","ink_whale"]
const LINES := ["Guide the koi through the arch of pearls.",
	"The lantern eater has trapped the second koi.",
	"The last koi is hiding beneath the whale."]


func prepare(silent: bool, _restart := false, _review := -1, _path := "") -> void:
	headless = silent
	mode = ""
	index = 0
	_end = TASK.size()


func destination() -> String:
	return ["koi","eater","whale"][index]


func open_prepared() -> void:
	var slot := CreatureDirector.index_of(ROLES[index])
	trial = CreatureDirector.open(self,slot,headless,false,AcademySession.saved_look(),TASK[index])
	trial.caster.draw_then_aim = true
	trial.caster.ctx.wand_code = Parts.saved(Save)
	trial.wizard.show_wand_build(trial.caster.ctx.wand_code)
	trial.set_meta("course_step",index+1)
	trial.set_meta("course_total",_end)
	trial.set_meta("course_end",_end)
	trial.set_meta("ink_seminar",LINES[index])
	if index>0:
		trial.mystery = Route.new()
		trial.add_child(trial.mystery)
		trial.mystery.start(trial)
	_changing = false
	if not headless:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
