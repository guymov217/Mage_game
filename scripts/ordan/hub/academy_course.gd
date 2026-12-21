extends Node
## Campaign route through the real bestiary encounters. A loss or an exit
## never advances the student's record. Free bestiary practice is separate.
const KEY := "academy_trials_v1"
const Parts := preload("res://scripts/duel/wand_parts.gd")
signal returned
var index := 0
var trial: CreatureDirector
var _changing := false
var headless := true


static func route() -> Array:
	var list := []
	for row: Dictionary in CreatureDirector.encounters():
		list.append(String(row.id))
		if row.id == "foldling_crane":
			list.append("ink_and_paper")
	return list


static func checkpoint() -> int:
	var value: Variant = Save.get_value(KEY, "")
	if value is String and value == "completed":
		return route().size()
	return maxi(0,route().find(value)) if value is String else 0


func start(silent: bool, restart := false) -> void:
	headless = silent
	index = checkpoint()
	if restart or index >= route().size():
		index=0
	_open()


func _open() -> void:
	var step := String(route()[index])
	var mixed := step=="ink_and_paper"
	trial = CreatureDirector.open(self,CreatureDirector.index_of("foldling_crane" if mixed else step),headless,mixed)
	trial.caster.ctx.wand_code = Parts.saved(Save)
	trial.wizard.show_wand_build(trial.caster.ctx.wand_code)
	trial.set_meta("course_step",index+1)
	trial.set_meta("course_total",route().size())
	trial.resolved.connect(_record,CONNECT_ONE_SHOT)
	_changing=false
	if not headless:
		Input.mouse_mode=Input.MOUSE_MODE_CAPTURED


func _record(won: bool) -> void:
	if not won or index < checkpoint():
		return
	var path := route()
	Save.set_value(KEY,"completed" if index+1==path.size() else path[index+1])


func press(key: Key) -> bool:
	if _changing or not is_instance_valid(trial):
		return true
	if key in [KEY_ESCAPE,KEY_B]:
		_changing=true
		returned.emit.call_deferred()
	elif key==KEY_HOME or (key in [KEY_ENTER,KEY_KP_ENTER] and trial.finished):
		_changing=true
		if key!=KEY_HOME and trial.victory:
			index+=1
		if index>=route().size():
			returned.emit.call_deferred()
		else:
			_restart.call_deferred()
	else:
		return false
	return true


func _restart() -> void:
	trial.yard.queue_free()
	await get_tree().process_frame
	await get_tree().physics_frame
	_open()
