extends "res://tests/duel_a_kit.gd"
## Feed relative mouse events to the human CasterInput. The recognizer
## decides the school, the current camera ray decides what actually gets hit.
## The only test configuration on the controller is its physics stamp clock.
var stopped := false
var current_beat := -1
var casts := 0
var _keys := {}
var _buttons := {}
var _n := 0
var _guard_warned := false
var gestures := 0
var walks := 0
var exam_round := 0


func attach(d: CreatureDirector) -> void:
	var ci := d.yard.caster
	ci.frame_clock = true
	ci.cam.frame_clock = true
	d.caster.cast.connect(_cast_event)
	_n = 0
	gestures = 0
	walks = 0


func exam_input(ci: CasterInput, round_no: int) -> void:
	if exam_round == 0:
		_n = 0
	exam_round = round_no
	ci.frame_clock = true
	ci.cam.frame_clock = true
	if not ci.caster.cast.is_connected(_cast_event):
		ci.caster.cast.connect(_cast_event)


func exam_gesture(symbol: String, target: Vector3, clock: float) -> void:
	_n += 1
	print("CAMPAIGN_EXAM_STROKE ",JSON.stringify({"beat":current_beat,"round":exam_round,"n":_n,
		"symbol":symbol,"aim":_xyz(target),"clock":snappedf(clock,0.01)}))


func _cast_event(ev: CastEvent) -> void:
	if ev.spec == null:
		return
	casts += 1
	print("CAMPAIGN_CAST ",JSON.stringify({"beat":current_beat, "n":_n, "school":ev.spec.subject,
		"payload":ev.spec.payload, "form":ev.spec.form, "backfire":ev.spec.backfire,
		"point":_xyz(ev.lock_point), "auto":ev.auto_fired, "round":exam_round,
		"mana_before":snappedf(ev.mana_before,0.01),"mana_after":snappedf(ev.mana_after,0.01),
		"debt":snappedf(ev.blood_debt,0.01), "samples":ev.stroke.size() if ev.stroke else 0}))


func _xyz(p: Vector3) -> Array:
	return [snappedf(p.x,0.01),snappedf(p.y,0.01),snappedf(p.z,0.01)] if p.is_finite() else []


func _key(code: Key, down: bool) -> void:
	if bool(_keys.get(code,false)) == down:
		return
	_keys[code] = down
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.keycode = code
	ev.pressed = down
	get_viewport().push_input(ev,true)


func hit_key(code: Key) -> void:
	_key(code,true)
	_key(code,false)


func _button(code: MouseButton, down: bool) -> void:
	if bool(_buttons.get(code,false)) == down:
		return
	_buttons[code] = down
	var ev := InputEventMouseButton.new()
	ev.button_index = code
	ev.position = get_viewport().get_visible_rect().size * 0.5
	ev.pressed = down
	get_viewport().push_input(ev,true)


func _motion(delta: Vector2) -> void:
	if not delta.is_finite() or delta.length_squared() < 1e-10:
		return
	var ev := InputEventMouseMotion.new()
	ev.position = get_viewport().get_visible_rect().size * 0.5
	ev.relative = delta
	get_viewport().push_input(ev,true)


func release_controls() -> void:
	for code in _keys.keys():
		_key(code,false)
	for code in _buttons.keys():
		_button(code,false)


func _move(axis: Vector2) -> void:
	_key(KEY_W,axis.y > 0.38)
	_key(KEY_S,axis.y < -0.38)
	_key(KEY_D,axis.x > 0.38)
	_key(KEY_A,axis.x < -0.38)


func _target(raw: Variant) -> Vector3:
	if raw is Callable and raw.is_valid():
		raw = raw.call()
	return raw if raw is Vector3 else Vector3.INF


func _point(ci: CasterInput, at: Vector3) -> bool:
	if ci.drawing or ci.cam.frozen or ci.held_from("turn") or not at.is_finite():
		return false
	var cam := ci.cam
	var to := at - cam.global_position
	var pitch := clampf(atan2(to.y,Vector2(to.x,to.z).length()),deg_to_rad(Tuning.f("camera.pitch_min_deg")),
		deg_to_rad(Tuning.f("camera.pitch_max_deg")))
	var correction := Vector2(wrapf(atan2(to.x,to.z)-cam.yaw,-PI,PI),pitch-cam.pitch)
	var limit := deg_to_rad(420.0)/Engine.physics_ticks_per_second
	_motion(-correction.limit_length(limit)/deg_to_rad(Tuning.f("camera.sensitivity_deg_per_px")))
	return correction.length() < 0.002


func _align(d: CreatureDirector, raw: Variant, limit: int) -> void:
	for i in limit:
		if stopped or d.finished:
			return
		var aligned := _point(d.yard.caster,_target(raw))
		await get_tree().physics_frame
		if i >= 4 and aligned:
			return


## Before the glyph, and while a charged spell waits for its moment: this hand keeps its eye on the mark.
func _ready_aim(d: CreatureDirector, plan: Dictionary) -> void:
	await _align(d,plan.aim,54)


func _wait_look(ci: CasterInput, plan: Dictionary) -> void:
	_point(ci,_target(plan.aim))


func _rest(d: CreatureDirector, seconds: float) -> void:
	for i in maxi(1, ceili(seconds*Engine.physics_ticks_per_second)):
		if stopped or d.finished:
			return
		await get_tree().physics_frame


func _approach(d: CreatureDirector, plan: Dictionary) -> void:
	var cam := d.yard.magister
	var goal := _target(plan.toward)
	var distance := float(plan.get("stop",1.65))
	walks += 1
	print("CAMPAIGN_WALK ",JSON.stringify({"beat":current_beat,"n":_n,"goal":_xyz(goal),"stop":distance}))
	if not goal.is_finite():
		await _rest(d,0.10)
		return
	for i in ceili(float(plan.get("timeout",2.8))*Engine.physics_ticks_per_second):
		if stopped or d.finished:
			break
		var delta := goal - d.player()
		delta.y = 0.0
		if delta.length() <= distance:
			break
		var dir := delta.normalized()
		_move(Vector2(dir.dot(cam.flat_right()),dir.dot(cam.flat_forward())))
		await get_tree().physics_frame
	_move(Vector2.ZERO)
	await _rest(d,0.16)


## Reads the room's opening line to its end, or the tutorial's card and then says Enter.
func read_opening(d: CreatureDirector) -> void:
	while not stopped and d.guide.wait in [TrialGuide.STORY,TrialGuide.CARD]:
		if d.guide.wait == TrialGuide.CARD and d.guide.since > TrialGuide.num("arm_s")+0.1:
			hit_key(KEY_ENTER)
		await get_tree().physics_frame


func act(d: CreatureDirector, plan: Dictionary) -> void:
	_n += 1
	var ci := d.yard.caster
	var ward := MOUSE_BUTTON_LEFT if ci.swap_buttons else MOUSE_BUTTON_RIGHT
	_button(ward,bool(plan.get("guard",false)))
	if plan.has("toward"):
		await _approach(d,plan)
		return
	if plan.has("wait"):
		if plan.get("guard",false) and not d.warded() and not _guard_warned:
			print("CAMPAIGN_NOTE ",JSON.stringify({"beat":current_beat,"n":_n,"event":"ward_inactive",
				"captured":Input.mouse_mode == Input.MOUSE_MODE_CAPTURED}))
			_guard_warned = true
		if plan.has("move"):
			_move(plan.move)
		await _rest(d,float(plan.wait))
		_move(Vector2.ZERO)
		return
	if not plan.has("school") or not plan.has("aim"):
		push_error("Missing campaign move")
		await _rest(d,0.15)
		return
	# Let mana recover naturally. Never restore an arm, a shield or a pool.
	var needed := float(plan.get("mana",36.0 if plan.get("payload","") != "" else 21.0))
	if not ci.charged() and d.caster.pool.mana < needed:
		await _rest(d,0.18)
		return
	if ci.wand_hand() < 0:
		hit_key(KEY_J)
		await _rest(d,0.32)
		return
	await _ready_aim(d,plan)
	if d.finished or stopped:
		return
	if not ci.charged() and not ci.can_begin(ci.wand_hand()):
		await _rest(d,0.12)
		return
	var button := MOUSE_BUTTON_RIGHT if ci.swap_buttons else MOUSE_BUTTON_LEFT
	var at := _target(plan.aim)
	if not at.is_finite():
		await _rest(d,0.10)
		return
	var form := str(plan.get("form","bolt"))
	var started := casts
	print("CAMPAIGN_ACTION ",JSON.stringify({"beat":current_beat,"n":_n,"clock":snappedf(d.clock,0.01),
		"school":plan.school,"payload":plan.get("payload",""),"form":form,"aim":_xyz(at),
		"mana":snappedf(d.caster.pool.mana,0.1),"position":_xyz(d.player())}))
	if not ci.charged():
		gestures += 1
		await _trace(d,plan,button)
	if d.finished or stopped:
		return
	if ci.charged():
		var release_when: Callable = plan.get("release_when",Callable())
		if release_when.is_valid():
			for i in ceili(Tuning.f("casting.charge_max_s")*Engine.physics_ticks_per_second):
				if stopped or d.finished or not ci.charged() or release_when.call():
					break
				_wait_look(ci,plan)
				await get_tree().physics_frame
		await _align(d,plan.aim,30)
		if not stopped and not d.finished and ci.charged():
			_button(button,true)
			var hold := float(plan.get("hold",0.96 if form == "beam" else 0.0))
			if hold > 0.0:
				for i in ceili(hold * Engine.physics_ticks_per_second):
					if stopped or d.finished:
						break
					_point(ci,_target(plan.aim))
					await get_tree().physics_frame
			_button(button,false)
	if started == casts:
		print("CAMPAIGN_MISS ",JSON.stringify({"beat":current_beat,"n":_n,"state":ci.state(),
			"school":d.caster.last_reading.get("school","")}))
	await _rest(d,float(plan.get("delay",0.42)))


func _trace(d: CreatureDirector, plan: Dictionary, button: MouseButton) -> void:
	var ci := d.yard.caster
	var symbols := [d.glyph(plan.school)]
	if plan.get("payload","") != "":
		symbols.append(d.glyph(plan.payload))
	var spec := {"symbols":symbols,"ending":plan.get("form","bolt"),"events":true,"hz":120,
		"hand":ci.wand_hand(),"screen":get_viewport().get_visible_rect().size,
		"size":float(plan.get("size",0.29)),"noise":float(plan.get("noise",0.15))}
	for key in ["speed","charge_s","comma_s","beam_hold_s","arc"]:
		if plan.has(key):
			spec[key] = plan[key]
	var path := StrokeSynth.new(int(plan.get("seed",7181))).draw(spec)
	var end := maxf(path.released_at,path.times[path.size()-1])
	var stretch := maxf(1.0,(Tuning.f("casting.cast_time_min_s")+0.01)/maxf(end,0.001))
	_button(button,true)
	var cursor := 1
	while not stopped and not d.finished and ci.drawing:
		await get_tree().physics_frame
		var time := ci.stroke_time()/stretch
		while ci.drawing and cursor < path.size() and path.times[cursor] <= time+1e-6:
			_motion(path.points[cursor]-path.points[cursor-1])
			cursor += 1
		if time >= end and cursor == path.size():
			break
	_button(button,false)
	await _rest(d,0.025)
