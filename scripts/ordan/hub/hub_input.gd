class_name HubInput
extends Node
## The academy's own keys and buttons on top of CasterInput (docs/style/hud_hub.md B1, B3, B8):
##   E / F / gamepad A   use what the prompt shows (open the book, read a plaque, enter the found duel)
##   Esc / Start         the pause overlay (and back out of it, B too); arrows, the d-pad or the stick move its focus
##   M / View            the academy map
##   F4 / Y              the journal (Y stays free in the practice yard)
##   Shift               toggles walking; the hub stride (the Fighter's sprint pace, hub.stride_mps) is the default, no fatigue
##   left stick / right stick   walk and look on a gamepad
##   the wand's button outside the practice yard: sheathed, nothing is drawn; a faint shimmer at the wand tip says so
## It sits after the scene in the tree, so it sees every event before the scene's CasterInput (Godot hands _input to
## the last node first) and swallows what the academy uses.

var session: Node                # AcademySession
var walk := false                # Shift: walking instead of striding
var _sheath_t := 0.0
# LT and RT are physical hands. Keep the original press owner through a
# wand change, never through a new round, transition or pause.
var _trigger_down := {}
var _pad_hands := {}
var _pad_owner: CasterInput


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Input.joy_connection_changed.connect(_pad_link)
	process_physics_priority = 10      # after CasterInput's walk (it writes move_world; the gamepad's stick overrides it)


func _ui() -> HubUI:
	return session.get("ui") as HubUI


func _caster() -> CasterInput:
	var s: Node = session.get("scene")
	if s == null or not is_instance_valid(s):
		return null
	if s is DuelMatch:
		var seats := (s as DuelMatch).inputs
		return seats[0] as CasterInput if not seats.is_empty() and is_instance_valid(seats[0]) else null
	return s.get("caster") as CasterInput if s is AcademyHub else null


## Mouse releases now go to the menu. Cancel the line before releasing either button so nothing casts on pause.
func release_controls(caster: CasterInput = null) -> void:
	if caster == null:
		caster = _caster()
	if caster == null:
		return
	if caster==_pad_owner:
		_pad_hands.clear()
		_pad_owner = null
	if caster.drawing:
		caster.cancel("esc")
	caster.unpress(Stroke.Hand.LEFT)
	caster.unpress(Stroke.Hand.RIGHT)
	caster._pressed_hands.clear()
	for key in caster.keys:
		caster.keys[key] = false
	caster.wizard.move_world = Vector3.ZERO


func _pad_link(device: int, connected: bool) -> void:
	if device!=0 or connected:
		return
	_trigger_down.clear()
	if is_instance_valid(_pad_owner):
		if _pad_owner.drawing and _pad_hands.has(_pad_owner.stroke.hand):
			_pad_owner.cancel("esc")
		for hand: int in _pad_hands:
			_pad_owner.unpress(hand)
	_pad_hands.clear()
	_pad_owner = null


# Latch even while another screen owns the input. Holding a trigger through
# a menu must never start a fresh stroke on return.
func _trigger(ev: InputEvent) -> int:
	if not ev is InputEventJoypadMotion or ev.device!=0 or ev.axis not in [JOY_AXIS_TRIGGER_LEFT,JOY_AXIS_TRIGGER_RIGHT]:
		return -1
	var hand := Stroke.Hand.LEFT if ev.axis==JOY_AXIS_TRIGGER_LEFT else Stroke.Hand.RIGHT
	if ev.axis_value>=0.60 and not _trigger_down.has(hand):
		_trigger_down[hand] = true
		return hand
	if ev.axis_value<=0.30 and _trigger_down.erase(hand):
		return hand
	return -1


func _duel_pad(ev: InputEvent, hand: int) -> bool:
	var ci := _caster()
	if ci==null or not ci.human:
		return false
	if ci!=_pad_owner:
		_pad_owner = ci
		_pad_hands.clear()
	if hand>=0:
		if _trigger_down.has(hand):
			if hand not in ci._pressed_hands.values():
				_pad_hands[hand] = true
				ci.press(hand)
		elif _pad_hands.erase(hand):
			ci.unpress(hand)
		return true
	if _pad_hands.is_empty():
		return false
	if ev is InputEventMouseButton and ev.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
		return _pad_hands.has(ci.hand_of_button(ev.button_index))
	if ev is InputEventMouseMotion:
		return (ci.drawing and _pad_hands.has(ci.stroke.hand)) or (ci.fire_held and _pad_hands.has(ci.fire_hand))
	if ev is InputEventJoypadButton and ev.device==0 and ev.button_index==JOY_BUTTON_RIGHT_STICK and ev.pressed:
		if ci.drawing and _pad_hands.has(ci.stroke.hand):
			ci.cancel("button")
			return true
	return false


func _input(ev: InputEvent) -> void:
	if session == null:
		return
	var edge := _trigger(ev)
	var ui := _ui()
	if ev is InputEventJoypadButton or (ev is InputEventJoypadMotion and absf((ev as InputEventJoypadMotion).axis_value) > 0.5):
		if ui != null and not ui.pad:
			ui.pad = true
	elif (ev is InputEventKey or ev is InputEventMouseButton) and ui != null and ui.pad:
		ui.pad = false
	var esc := (ev is InputEventKey and (ev as InputEventKey).pressed and not (ev as InputEventKey).echo and (ev as InputEventKey).keycode == KEY_ESCAPE)
	var start := ev is InputEventJoypadButton and (ev as InputEventJoypadButton).pressed and (ev as InputEventJoypadButton).button_index == JOY_BUTTON_START
	var back := ev is InputEventJoypadButton and (ev as InputEventJoypadButton).pressed and (ev as InputEventJoypadButton).button_index == JOY_BUTTON_B
	var use := _is_use(ev)
	# The title or the maker (the session's overlay) holds everything while it is up (the pause pages over the title's
	# Settings excepted: they fall through to the pause below). What it does not use goes to the Controls.
	var ov: Node = session.get("overlay")
	if ov != null and is_instance_valid(ov) and not (ui != null and ui.paused):
		if bool(ov.call("handle_input", ev)):
			get_viewport().set_input_as_handled()
		return
	# The pause overlay holds everything while it is open.
	if ui != null and ui.paused:
		if esc or start or back:
			session.call("pause_back")
		elif (ev is InputEventKey and ev.pressed and not ev.echo and ev.keycode == KEY_E) \
				or (ev is InputEventJoypadButton and ev.pressed and ev.button_index == JOY_BUTTON_A):
			# The title and the paused academy both advertise A for Select.
			# Consume the press before the menu can rebuild under the button.
			var f := get_viewport().gui_get_focus_owner()
			if f is Button:
				(f as Button).pressed.emit()
		else:
			return   # Buttons handle the arrows, the d-pad and Enter.
		get_viewport().set_input_as_handled()
		return
	var key := KEY_NONE
	if ev is InputEventKey and ev.pressed and not ev.echo:
		key = ev.physical_keycode if ev.physical_keycode != KEY_NONE else ev.keycode
	if ui != null and ui.book != null:
		# The text editor owns letters, including the book shortcut.
		# (the open book's page has a viewport of its own)
		var page: Viewport = (ui.book as Control).get_viewport()
		if page.gui_get_focus_owner() is LineEdit:
			if esc or back:
				page.gui_release_focus()
				get_viewport().set_input_as_handled()
			return
		if key == KEY_F4 and session.get("state") == "hub" and not session.get("_busy"):
			session.call("close_book")
			session.call("open_class")
			get_viewport().set_input_as_handled()
			return
		if esc or start or back or key in [KEY_B, KEY_E]:
			session.call("close_book")
			get_viewport().set_input_as_handled()
		return
	if session.get("_busy"):
		return
	if session.get("state") == "course":
		if key == KEY_B:
			var course: Node = session.get("scene")
			var trial: Variant = course.get("trial")
			if not course.get("_changing") and is_instance_valid(trial) and is_instance_valid(trial.yard) and not get_tree().paused:
				release_controls(trial.yard.caster)
				trial.guard_button = 0
				trial.squeezing = false
				session.call("_on_book",true)
			get_viewport().set_input_as_handled()
			return
		if key != KEY_NONE and session.get("scene").press(key):
			get_viewport().set_input_as_handled()
		return
	if session.get("state") == "hub" and (key == KEY_M or (ev is InputEventJoypadButton and ev.pressed and ev.button_index == JOY_BUTTON_BACK)):
		session.call("open_map")
		get_viewport().set_input_as_handled()
		return
	if session.get("state") == "hub" and key in [KEY_I,KEY_F3,KEY_F4,KEY_F5,KEY_F6,KEY_F7,KEY_F8,KEY_F9,KEY_F10,KEY_F11,KEY_F12]:
		if key == KEY_F5:
			session.call("enter_course",false,-1,"garden" if ev.shift_pressed else "story")
		elif key == KEY_F12:
			session.call("enter_course",false,-1,"lecture" if ev.shift_pressed else "mirror")
		elif key == KEY_F11:
			session.call("enter_course",false,-1,"moth")
		elif key == KEY_F10:
			session.call("enter_course",false,-1,"ink")
		elif key == KEY_F9:
			session.call("enter_course",false,-1,"atlas")
		elif key == KEY_F8:
			session.call("enter_course",false,-1,"sky")
		elif key == KEY_F7:
			session.call("enter_course",ev.shift_pressed,-1,"expert")
		elif key == KEY_F6:
			session.call("enter_course",false,-1,"visitors")
		elif key == KEY_F4:
			session.call("open_class")
		elif key == KEY_I:
			session.call("open_workshop")
		else:
			session.call("enter_course",ev.shift_pressed)
		get_viewport().set_input_as_handled()
		return
	var lab: bool = session.get("state") == "lab"
	if lab or session.get("state") == "hub":
		if key == KEY_B:
			session.call("_on_book", true)
			get_viewport().set_input_as_handled()
			return
		if lab:
			if key == KEY_F5 and session.get("scene").story_shortcut() and not session.get("scene").court.caster.drawing:
				session.call("enter_course", false, -1, "story")
				get_viewport().set_input_as_handled()
				return
			if esc or back or start:
				session.call("leave_lab")
				get_viewport().set_input_as_handled()
			return
		if key == KEY_L:
			session.call("enter_lab", true)
			get_viewport().set_input_as_handled()
			return
	# A school picker already owns the pause. Its Escape must not leave
	# an Academy pause menu behind when the court resumes.
	if session.get("state") == "duel" and get_tree().paused:
		return
	if esc or start:
		session.call("open_pause")
		get_viewport().set_input_as_handled()
		return
	if session.get("state")=="duel" and _duel_pad(ev,edge):
		get_viewport().set_input_as_handled()
		return
	if not bool(session.get("in_hub")):
		return
	var hub: AcademyHub = session.get("scene")
	if hub == null:
		return
	if hub.book_open:
		if use or back or esc:
			hub._toggle_book()
		if not (ev is InputEventMouseMotion):
			get_viewport().set_input_as_handled()
		elif hub.book_open:
			get_viewport().set_input_as_handled()
		return
	if ev is InputEventJoypadButton and ev.pressed and ev.button_index == JOY_BUTTON_Y:
		# Overlays, the book and the pause already own their controls above.
		if session.get("state") == "hub" and not hub.in_yard() and hub.queued.is_empty() and not hub.found:
			session.call("open_class")
			get_viewport().set_input_as_handled()
		return
	if use:
		session.call("use")
		get_viewport().set_input_as_handled()
		return
	if ev is InputEventKey and (ev as InputEventKey).pressed and not (ev as InputEventKey).echo and (ev as InputEventKey).keycode == KEY_SHIFT:
		walk = not walk
		get_viewport().set_input_as_handled()
		return
	# The wand is sheathed outside the practice yard.
	if ev is InputEventMouseButton and not hub.in_yard():
		var mb := ev as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT or mb.button_index == MOUSE_BUTTON_RIGHT:
			if mb.pressed and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
				_sheathed(hub)
			if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
				get_viewport().set_input_as_handled()


func _is_use(ev: InputEvent) -> bool:
	if ev is InputEventKey:
		var k := ev as InputEventKey
		return k.pressed and not k.echo and (k.keycode == KEY_E or k.keycode == KEY_F)
	if ev is InputEventJoypadButton:
		var b := ev as InputEventJoypadButton
		return b.pressed and b.button_index == JOY_BUTTON_A
	return false


## The wand's button outside the yard: the ward's shimmer at the tip, once per press (no stroke, no crosshair).
func _sheathed(hub: AcademyHub) -> void:
	if _sheath_t > 0.0 or hub.wizard == null:
		return
	_sheath_t = 0.6
	if hub.visuals and Fx.current != null:
		Fx.current.burst("goldmote", hub.wizard.tip(), 10, Vector3.UP, 0.4, Color(0.7, 0.8, 1.0))
		if SoundBank.enabled and OS.get_environment("ORDAN_SOUND") != "0":
			Sfx.play("ward_touch", hub.wizard.tip(), 0.12)


func _physics_process(dt: float) -> void:
	_sheath_t = maxf(0.0, _sheath_t - dt)
	if session == null:
		return
	var s: Node = session.get("scene")
	if s == null or not is_instance_valid(s):
		return
	var w: Wizard = s.get("wizard") if s is AcademyHub else null
	var caster := _caster()
	var ui := _ui()
	var ov: Node = session.get("overlay")
	var blocked := (ui != null and ui.paused) or (s is AcademyHub and (s as AcademyHub).book_open) or (ov != null and is_instance_valid(ov))
	if blocked:
		if caster != null:
			for key in caster.keys:
				caster.keys[key] = false
			if caster.wizard != null:
				caster.wizard.move_world = Vector3.ZERO
		return
	if w != null and w.f != null:
		# The hub stride: the Fighter's sprint without fatigue (Shift walks).
		w.sprint = not walk
		w.f.stamina = maxf(w.f.stamina, 100.0)
	# The gamepad: the left stick walks (relative to the camera), the right stick looks.
	if caster == null or caster.wizard == null or session.get("_busy") or get_tree().paused:
		return
	var dz := Tuning.f("hub.pad_deadzone")
	var lx := Input.get_joy_axis(0, JOY_AXIS_LEFT_X)
	var ly := Input.get_joy_axis(0, JOY_AXIS_LEFT_Y)
	if Vector2(lx, ly).length() > dz and caster.holds.is_empty():
		var v := caster.cam.flat_forward() * -ly + caster.cam.flat_right() * lx
		var speed := Tuning.f("casting.walk_speed_while_drawing") if caster.drawing else 1.0
		for key in caster.walk_mods:
			speed *= float(caster.walk_mods[key])
		caster.wizard.move_world = v.limit_length(1.0) * speed
	var rx := Input.get_joy_axis(0, JOY_AXIS_RIGHT_X)
	var ry := Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y)
	_stick(caster,Vector2(rx,ry),dt)


func _stick(ci: CasterInput,axis: Vector2,dt: float) -> void:
	if not axis.is_finite() or axis.length()<=Tuning.f("hub.pad_deadzone"):
		return
	# Don't splice a drifting stick into a mouse stroke or a mouse duel.
	if ci.drawing and (ci!=_pad_owner or not _pad_hands.has(ci.stroke.hand)):
		return
	if ci.fire_held and ci.beam_circle.is_valid() and (ci!=_pad_owner or not _pad_hands.has(ci.fire_hand)):
		return
	var speed := Tuning.f("hub.pad_look_px_s")
	if ci.drawing or (ci.fire_held and ci.beam_circle.is_valid()):
		speed = ci.cam.get_viewport().get_visible_rect().size.y*1.15
	# One virtual controller path for drawing, turning and a locked Ray.
	ci.look(axis.limit_length()*speed*dt)
