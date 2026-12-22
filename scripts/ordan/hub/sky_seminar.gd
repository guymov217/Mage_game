extends "res://scripts/ordan/hub/academy_course.gd"
## Optional Observatory rescue. Keep the journal, normal movement and retry
## loop, without connecting the campaign recorder or changing exam state.
const Music := preload("res://scripts/ordan/hub/sky_instruments.gd")
const Gust := preload("res://scripts/ordan/hub/sky_gust.gd")
const TASK := ["wind_harp","sky_signal","sky_kite"]
const LINES := ["Lio lost his kite. Tune the harps to find it.",
	"The mirrors stole its call. Make the chimes answer.",
	"The cloud swallowed the kite. Wait for its eye to open."]


func prepare(silent: bool, _restart := false, _review := -1, _path := "") -> void:
	headless = silent
	mode = ""
	index = 0
	_end = TASK.size()


func destination() -> String:
	return "storm" if index==2 else "observatory"


func open_prepared() -> void:
	var slot := CreatureDirector.index_of("devouring_cloud" if index==2 else "mirror_shard")
	trial = CreatureDirector.open(self,slot,headless,false,AcademySession.saved_look(),TASK[index])
	trial.caster.draw_then_aim = true
	trial.caster.ctx.wand_code = Parts.saved(Save)
	trial.wizard.show_wand_build(trial.caster.ctx.wand_code)
	trial.set_meta("course_step",index+1)
	trial.set_meta("course_total",_end)
	trial.set_meta("course_end",_end)
	trial.set_meta("sky_seminar",LINES[index])
	if index==1:
		# Do not place any puzzle fixture between a mirror and its caster.
		trial.mystery = Music.new()
		trial.add_child(trial.mystery)
		trial.mystery.start(trial)
	elif index==2:
		trial.challenge = Gust.new()
		trial.add_child(trial.challenge)
		trial.challenge.start(trial)
	_changing = false
	if not headless:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
