extends "res://scripts/ordan/hub/lesson_panel.gd"
## A riddle at each tower door. Answer with a drawn glyph anywhere on the
## screen. The pen reads only shape and direction, like the book's scrolls.
## A stamp invites a rival but leaves combat and scroll records alone.
const Scrolls := preload("res://scripts/ordan/book/ink_scrolls.gd")
const RECORD := "academy_tower_glyphs_v1"
const WINGS := {
	"elements":["alchemy", "sound"],
	"forces":["gravity", "size"],
	"mind":["illusion", "light"],
	"lifedeath":["beasts", "animation", "nature"],
	"meta":["space", "chaos"]
}
# F2 at a solved door is practice, never a scroll exam or a permanent unlock.
# Both symbols can be used by themselves before trying the ordered pair.
const PARTNERS := {
	"alchemy":"levitation", "sound":"time", "gravity":"telekinesis", "size":"size",
	"illusion":"light", "light":"illusion", "beasts":"space", "animation":"animation",
	"nature":"nature", "space":"beasts", "chaos":"chaos"
}
# The tower adds one advanced glyph to the student's usual choices.
const RIVALS := {
	"elements":"lightning", "forces":"metal", "mind":"shadow",
	"lifedeath":"life", "meta":"arcane"
}
var allow_lab := false
var beam_lesson := false
const RED := Color("ff8879")
var door: HubSpot
var schools: Array
var pending: Array
var known: Dictionary
var question := ""
var passed := false
var retry := false
var attempt := ""
var pen := MOUSE_BUTTON_LEFT
var drawing := false
var stroke := PackedVector2Array()
var _time := 0.0
var _stencils := {}
var _pad_axis := JOY_AXIS_INVALID
var _pad_tip := Vector2.ZERO
var _latched := {}


static func record() -> Dictionary:
	var saved: Variant = Save.get_value(RECORD, {})
	var out := {}
	if saved is Dictionary:
		for row: Array in WINGS.values():
			for id: String in row:
				if is_same(saved.get(id),true):
					out[id] = true
	return out


## A small permanent light for each correct answer. One batch per door,
## no new light sources, colliders or per-frame work in the courtyard.
static func inscribe(spot: HubSpot) -> void:
	var panel := spot.get_node_or_null("Glyphs") as VoxelShape
	if panel == null:
		panel = VoxelShape.new()
		panel.name = "Glyphs"
		spot.add_child(panel)
	var ids: Array = WINGS[spot.get_meta("tower")]
	var lit := record()
	var cubes := []
	for i in ids.size():
		var center := Vector3(0.68*(i - (ids.size()-1)*0.5), 1.10, 0.04)
		var done := lit.has(ids[i])
		for v: Vector2 in Scrolls._unit(Scrolls.pattern(ids[i])):
			cubes.append(VoxelShape.cube(center+Vector3(v.x,-v.y,0)*0.47,0.047,
					MINT if done else GOLD,1.0 if done else 0.42))
		cubes.append(VoxelShape.cube(center+Vector3.DOWN*0.38,0.11 if done else 0.06,
				MINT if done else DIM,1.0 if done else 0.12))
	panel.set_cubes(cubes)


func lab_options() -> Dictionary:
	if not allow_lab or not passed or not is_instance_valid(door) or question not in schools \
			or question not in PARTNERS or not record().has(question):
		return {}
	var pair := [Grammar.school(question).symbol, Grammar.school(PARTNERS[question]).symbol]
	return {"mode":"bot", "party":true, "foe":"bot", "bot_tier":2, "school_lab":true,
		"school_symbols":pair, "rounds_to_win":1, "max_rounds":1, "full_replay":false,
		"arena":"courtyard", "tower_return":"tower_" + String(door.get_meta("tower"))}


func _rival(stamps: Dictionary) -> String:
	if not allow_lab or not is_instance_valid(door) or not door.enabled:
		return ""
	var wing := String(door.get_meta("tower",""))
	if wing in RIVALS:
		for id: String in WINGS[wing]:
			if stamps.has(id):
				return RIVALS[wing]
	return ""


func rival_options() -> Dictionary:
	if drawing:
		return {}
	var school := _rival(record())
	if school.is_empty():
		return {}
	return {"mode":"bot", "foe":"bot", "bot_tier":2, "party":false, "school_lab":false,
		"rival_lesson":school, "beam_lesson":beam_lesson, "rival_parry":Scrolls.copied(school), "arena":"courtyard", "rounds_to_win":1, "max_rounds":1,
		"full_replay":false, "tower_return":"tower_" + String(door.get_meta("tower"))}


func setup(spot: HubSpot, practice := false) -> void:
	allow_lab = practice
	if not Input.joy_connection_changed.is_connected(_connection):
		Input.joy_connection_changed.connect(_connection)
	door = spot
	schools = WINGS[door.get_meta("tower")]
	known = record()
	# Vary which side is correct at the first clue across towers. Returning
	# visitors resume at an unfinished clue and can replay a fully lit door.
	pending = schools.filter(func(id): return not known.has(id))
	if pending.is_empty():
		pending = schools.duplicate()
	if WINGS.keys().find(door.get_meta("tower")) % 2 == 1:
		pending.reverse()
	for id: String in schools:
		_stencils[id] = Scrolls._unit(Scrolls.pattern(id))
	var prefs: Variant = Save.get_value("settings",{})
	if prefs is Dictionary:
		if prefs.get("swap_buttons") == true:
			pen = MOUSE_BUTTON_RIGHT
		set_process(prefs.get("camera_motion") not in ["off","reduced"])
	_next()


func _next() -> void:
	if pending.is_empty():
		leave()
		return
	question = pending.pop_front()
	passed = false
	retry = false
	attempt = ""
	stroke.clear()
	_time = 0.0
	buttons.clear()
	queue_redraw()


func _sample(p: Vector2) -> void:
	if not p.is_finite() or (not stroke.is_empty() and p.distance_squared_to(stroke[-1]) < 1.0):
		return
	if stroke.size() >= 4096:
		stroke = QPointRecognizer.resample(stroke,512)
	stroke.append(p)
	queue_redraw()


func _judge() -> void:
	attempt = ""
	for id: String in schools:
		if Scrolls.matches(id,stroke):
			attempt = id
			break
	passed = attempt == question
	retry = not passed
	if passed and not known.has(question):
		known[question] = true
		Save.set_value(RECORD,known.duplicate())
		if door.has_node("Glyphs"):
			inscribe(door)
	if passed:
		Sfx.ui("tick",0.36)
	queue_redraw()


func _connection(device: int, connected: bool) -> void:
	if device==0 and not connected:
		_latched.clear()
		_cancel_pad()


func _cancel_pad() -> void:
	if _pad_axis!=JOY_AXIS_INVALID:
		_pad_axis = JOY_AXIS_INVALID
		drawing = false
		stroke.clear()
		queue_redraw()


func _trigger(ev: InputEventJoypadMotion) -> void:
	if ev.axis_value>=0.60 and not _latched.has(ev.axis):
		_latched[ev.axis] = true
		if not drawing and not passed:
			_pad_axis = ev.axis
			drawing = true
			stroke.clear()
			_pad_tip = get_viewport_rect().size*0.5
			_sample(_pad_tip)
	elif ev.axis_value<=0.30 and _latched.erase(ev.axis) and _pad_axis==ev.axis:
		_pad_axis = JOY_AXIS_INVALID
		drawing = false
		_judge()


# Physical samples are independent of the optional stencil animation.
func _physics_process(dt: float) -> void:
	if _pad_axis!=JOY_AXIS_INVALID and not leaving:
		_stick(Vector2(Input.get_joy_axis(0,JOY_AXIS_RIGHT_X),Input.get_joy_axis(0,JOY_AXIS_RIGHT_Y)),dt)


func _stick(axis: Vector2,dt: float) -> void:
	if _pad_axis==JOY_AXIS_INVALID or not axis.is_finite() or axis.length()<=Tuning.f("hub.pad_deadzone"):
		return
	_pad_tip += axis.limit_length()*get_viewport_rect().size.y*0.53*dt
	_sample(_pad_tip)


func handle_input(ev: InputEvent) -> bool:
	if leaving:
		return true
	# HubInput updates the device before forwarding the event. A solved
	# card no longer animates, so refresh its key caps explicitly.
	if ev is InputEventJoypadButton or ev is InputEventKey or ev is InputEventMouseButton:
		queue_redraw()
	if ev is InputEventJoypadMotion and ev.device==0 and ev.axis in [JOY_AXIS_TRIGGER_LEFT,JOY_AXIS_TRIGGER_RIGHT]:
		_trigger(ev)
		return true
	if _pad_axis!=JOY_AXIS_INVALID:
		if ev is InputEventMouseButton or ev is InputEventMouseMotion:
			return true
		if ev is InputEventJoypadButton and ev.device==0 and ev.button_index==JOY_BUTTON_RIGHT_STICK and ev.pressed:
			_cancel_pad()
			return true
	if ev is InputEventMouseButton and ev.button_index == pen and not passed:
		if ev.pressed:
			if pen == MOUSE_BUTTON_LEFT and hit(ev.position) >= 0:
				return super.handle_input(ev)
			drawing = true
			stroke.clear()
			_sample(ev.position)
		elif drawing:
			drawing = false
			_sample(ev.position)
			_judge()
		return true
	if drawing and ev is InputEventMouseMotion:
		_sample(ev.position)
		return true
	if ev is InputEventJoypadButton and ev.pressed and ev.button_index == JOY_BUTTON_RIGHT_SHOULDER:
		choose(4)
		return true
	if ev is InputEventJoypadButton and ev.pressed and ev.button_index == JOY_BUTTON_X:
		choose(3)
		return true
	if ev is InputEventJoypadButton and ev.pressed and ev.button_index == JOY_BUTTON_Y:
		choose(2)
		return true
	if ev is InputEventJoypadButton and ev.pressed and ev.button_index == JOY_BUTTON_A:
		choose(1)
		return true
	return super.handle_input(ev)


func key_press(key: Key) -> void:
	if key in [KEY_ENTER,KEY_KP_ENTER]:
		choose(1)
	elif key == KEY_F2:
		choose(2)
	elif key == KEY_T:
		choose(3)
	elif key == KEY_R:
		choose(4)


func choose(id: int) -> void:
	if id == 0:
		leave()
	elif id == 1 and passed:
		_next()
	elif id == 2 and passed and allow_lab:
		leave("tower_lab")
	elif id in [3,4] and not rival_options().is_empty():
		beam_lesson = id==4
		leave("tower_rival")


func _process(dt: float) -> void:
	if passed or drawing:
		return
	var old := floori(_time*24)
	_time = fposmod(_time+dt,3.0)
	if floori(_time*24) != old:
		queue_redraw()


func _card(id: String, x: float) -> void:
	var key := id == question and (passed or retry)
	var tone := GlyphBank.color_of(Grammar.school(id).symbol).lerp(PAPER,0.42)
	var rim := MINT if key and passed else (GOLD if key else (RED if id == attempt else Color("52617a")))
	plate(Rect2(x-151,260,302,278), Color("1a2335ee"), rim)
	var points := PackedVector2Array()
	for v: Vector2 in _stencils[id]:
		points.append(Vector2(x,377)+v*162.0)
	draw_polyline(points,Color(tone,0.58),5.0,true)
	var n := clampi(2+int(_time*20.0),2,points.size()) if is_processing() else 10
	draw_polyline(points.slice(0,n),tone,5.5,true)
	draw_circle(points[0],10.0,INK)
	draw_circle(points[0],6.5,RED)
	if is_processing() and not passed:
		draw_circle(points[n-1],4.0,PAPER)
	line(Loc.t(id.capitalize()),Vector2(x-133,512),266,25,PAPER,true,true)
	if known.has(id):
		var p := Vector2(x+122,286)
		draw_circle(p,12,MINT)
		draw_polyline([p+Vector2(-6,-1),p+Vector2(-1,5),p+Vector2(7,-5)],INK,3.0,true)


func _draw() -> void:
	if question.is_empty() or size.x <= 0.0 or size.y <= 0.0:
		return
	begin()
	draw_rect(Rect2(-corner/scale_ui,size/scale_ui),Color("070d18a8"))
	var rival := _rival(known)
	var pad: bool = get_parent() is HubUI and (get_parent() as HubUI).pad
	plate(Rect2(145,69,1110,656 if rival.is_empty() else 687))
	line(Loc.t(door.title),Vector2(198,129),750,31,GOLD,true)
	line("%s   %d / 11" % [Loc.t("Completed"),known.size()],Vector2(948,129),256,21,MINT,true,true)
	draw_line(Vector2(196,152),Vector2(1204,152),Color("635541"),1.0)
	line(Loc.t(Scrolls.CLUES[question]),Vector2(206,217),988,36,PAPER,true,true)
	for i in schools.size():
		var x := 700.0+(i-(schools.size()-1)*0.5)*344.0
		_card(schools[(i+1)%schools.size()],x)
	var y := 643 if rival.is_empty() else 637
	var h := 53 if rival.is_empty() else 46
	button(0,Rect2(197,y,208,h),("B   " if pad else "Esc   ")+Loc.t("Back"))
	if passed:
		var counter := String(Grammar.school(question).counter)
		line(Loc.t("Lesson complete")+"    ·    "+Loc.t(question.capitalize()),Vector2(205,585),990,26,MINT,true,true)
		line(Loc.t("Counter glyph")+"    "+Loc.t(counter.capitalize()),Vector2(205,619),990,21,PAPER,false,true)
		if allow_lab:
			button(2,Rect2(423,y,490,h),("Y   " if pad else "F2   ")+Loc.t("Spell laboratory"))
		button(1,Rect2(931,y,272,h),("A   " if pad else "Enter   ")+(Loc.t("Completed") if pending.is_empty() else Loc.t("Next")),true)
	else:
		var hint := Loc.t("Start at the red dot")
		if retry:
			hint = Loc.t("Try again")+"    ·    "+Loc.t(question.capitalize())+"    ·    "+hint
		line(hint,Vector2(205,587),990,23,GOLD,true,true)
		var hand := Loc.t("right") if pen==MOUSE_BUTTON_RIGHT else Loc.t("left")
		var draw_tip := ("LT / RT   +   RS     "+Loc.t("Draw")) if pad else Loc.t("Hold the %s mouse button and copy the glyph in one stroke.") % hand
		line(draw_tip,Vector2(431,y+h*0.5+7),774,22,PAPER,false,true)
	if not rival.is_empty():
		var label := ("X   " if pad else "T   ")+Loc.t("Optional duel")+"   ·   "+Loc.t(rival.capitalize())
		if Scrolls.copied(rival):
			label = ("X   " if pad else "T   ")+Loc.t("Ward")+"   ·   "+Loc.t(rival.capitalize())
		button(3,Rect2(197,695,354,46),label)
		button(4,Rect2(975,695,228,46),("RB   " if pad else "R   ")+Loc.t("Ray duel"))
		if Scrolls.copied(rival):
			var hint := Loc.t("Hold your Ward and draw the counter glyph before the Bolt hits.")
			if Scrolls.returned(rival):
				hint = Loc.t("Bolt reflected!")+"   ·   "+Loc.t("Counter glyph")+"   "+Loc.t(String(Grammar.school(rival).counter).capitalize())
			var tall := HubFonts.face().get_string_size(hint,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x>398
			paragraph(hint,Vector2(567,712 if tall else 724),398,45,17,MINT)
		else:
			var tip := Loc.t("Watch your rival cast. Draw and fire the same glyph this round to learn it.")
			var tall := HubFonts.face().get_string_size(tip,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x>398
			paragraph(tip,Vector2(567,712 if tall else 724),398,45,17,PAPER)
	if drawing and not stroke.is_empty():
		draw_set_transform_matrix(get_global_transform_with_canvas().affine_inverse())
		if stroke.size()>1:
			draw_polyline(stroke,INK,9.0,true)
			draw_polyline(stroke,GOLD,4.0,true)
		draw_circle(stroke[0],5.0,RED)
		if _pad_axis!=JOY_AXIS_INVALID:
			draw_circle(_pad_tip,7.0,INK)
			draw_circle(_pad_tip,4.5,MINT)
