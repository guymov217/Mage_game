class_name CasterInput
extends Node
## The player's mouse and keys on his wizard (docs/DESIGN.md, "כיוון, מצלמה וידיים"): aim, then draw.
##   1. Aim: no button down, the mouse turns the magister camera and the crosshair marks a point in the world.
##   2. Lock: the primary button (left by default) locks the direction on the point under the crosshair (a ray against
##      the world and the bodies). A small rune stays there, seen by the caster only. The camera stops turning.
##   3. Draw: the pen appears at the crosshair and the mouse draws the glyph: every movement is a sample of the Stroke
##      (contract scripts/contracts/stroke.gd). He keeps walking, at casting.walk_speed_while_drawing of his pace. The
##      glyph glows in the world in front of his wand (WandTrace), facing the locked point, readable to the foe; his
##      wand arm points at the locked point.
##   4. Release: the stroke ends (released_at), `stroke_released` is emitted with it and the locked point (the Caster reads
##      it and composes the spell: scripts/ordan/caster.gd), the camera turns again and the trace fades.
##   Cancel (no spell): the middle button (the doc's cancel, "ביטול"), Esc (letting the mouse go: the same cancel, its
##      price included, or it would be a free feint) or the wand leaving the drawing hand (cut off, knocked away: no price,
##      nothing was chosen): `stroke_cancelled` instead of `stroke_released` (cancel_reason "button" / "esc" /
##      "wand_lost"), and the trace turns grey as it fades (doc "ביטול": the grey trace shows the foe it was a feint). The
##      Caster takes the cancel's mana and focus.
##   Tremor ("ריכוז נמוך מוסיף רעידה", "פציעות משנות את ההטלה"): the Caster sets tremor_frac every step (screen heights,
##      after the recognizer's filter) and each pen sample of the stroke is shaken by a seeded HandTremor (the cursor is not).
##   J ("J מחליף ידיים"): the wand goes over to the other hand in casting.hand_swap_s, never while drawing; no stroke begins
##      while it is on its way.
## An empty hand (no wand in it) does not draw: its button is the Ward's (ward_button, DuelWard), never a stroke.
## DRAW-THEN-AIM (DESIGN "צייר, ואז כוון", "שתי ידיים, שני כפתורים"; docs/tech/duel_core.md 4.1): every button, key and mouse
##   motion goes through the virtual controller below (press / unpress / look / dodge / jump), the same path a bot drives.
##   Each press is routed by the wizard's input state, in this order: bow (holds["bow"]), hold (any other hold), ward
##   (DuelWard.held), drawing, charged (the Caster holds a fired form at the tip), grace (casting.fire_grace_s after the
##   charge left) and idle. A press of the wand hand while charged FIRES (Caster.fire) and is CONSUMED until its release:
##   no stroke, no camera freeze, no Echo; a Beam streams while that button stays down (fire_held). A press in the grace
##   or under a hold is consumed too (the click a frame after an auto-fire is never a 60% Echo that costs mana).
## WASD moves him relative to the camera; standing or walking he turns to face where the camera looks (aim.turn_rate).
## Settings: `dominant_hand` (where the wand is; a left-hander's wand goes to his left hand) and `swap_buttons`
## (accessibility: exchange draw/fire and guard). A wand transfer does not change the player's controls.
## The mouse stays captured while drawing: the pen is the crosshair plus the mouse's movement since the lock (relative
## motion, never clipped by the window's edge, the same for a real mouse and a synthetic one), drawn as a glowing cursor
## by the camera's RuneCrosshair. Only the preview scales to fit the screen.

signal stroke_started(hand: int, lock_point: Vector3)
signal stroke_released(stroke: Stroke, lock_point: Vector3)
signal stroke_cancelled(stroke: Stroke, lock_point: Vector3)
signal hold_broken(k: float)            ## the held flick was let go before its ring closed, `k` of the way (cut_hold)
signal hold_committed()                 ## the held flick became a Beam: the hold ring closed (casting.beam_hold_s)
# (duel core, docs/tech/duel_core.md: the interface stub; package A owns this file and wires the mouse and keys onto it)
signal ward_button(down: bool)          ## the EMPTY hand's button went down / up (package B: DuelWard raises / lowers the Ward)
signal hat_pressed                       ## H: he straightens his hat (social rooms: HatGesture)
signal off_hand(down: bool)             ## the EMPTY hand's button, with the Ward or without one: what it holds makes room (OffHandBook)
signal book_key(down: bool)             ## F or the left shoulder, as pressed: the reader's own screen decides (CombatGlance)
signal book_leaf(way: int)              ## the wheel or the pad's left and right, while his book is open
signal book_page(slot: int)             ## F held and 1 to 4 (0 to 3 here): the book opens at that ribbon
signal book_asked(open: bool)           ## book(): he wants it open or put away (OffHandBook)
signal dodge_pressed(dir: Vector3)      ## Shift: a dash along his move (world, flat; zero: backwards) (package B: DuelDodge)
signal jump_pressed()                   ## Space (package B: Wizard.jump)
signal bow_pressed()                    ## either hand's button while holds["bow"] is set: he bows (package C: DuelMatch)

var wizard: Wizard
var cam: MagisterCam
var trial_tremor := 0.0
var arm_load := 0.0               # 0..1: matter caked on the wand arm: pen and eye come round this much less for the same hand
var trial_walk := 1.0
var trial_guard := false
var dominant_hand := Stroke.Hand.RIGHT
const MouseSensitivity := preload("res://scripts/ordan/mouse_sensitivity.gd")
var _mouse_gains := Vector2.ONE
var swap_buttons := false
var _pressed_hands := {}
## The mouse is captured in play (Esc lets it go, a click takes it back without casting); off in probes and headless.
var capture_mouse := true
## Seconds by the physics clock (tests and probes: deterministic) instead of the wall clock (play: the mouse's own timing).
var frame_clock := false

var drawing := false
var stroke: Stroke                # the stroke being drawn (null between strokes)
var last_stroke: Stroke           # the last one released
var last_completed_line: Stroke   # Hindsight cannot read an abandoned stroke
var lock_point := Vector3.ZERO
var lock_normal := Vector3.UP
var pen := Vector2.ZERO
var hold_k := -1.0                # 0..1: a flick is held at the end of the stroke, this far to a Beam (set_hold); < 0: none
var trace: WandTrace              # the trace of the stroke being drawn (and fading after it: last_trace)
var last_trace: WandTrace:
	get:
		# Released trails delete themselves while ink, replays and charged
		# spells can still be active. Never hand a freed object to a typed local.
		return last_trace if is_instance_valid(last_trace) else null
var rune: Sprite3D                # the caster-only rune on the locked point
const DIRECTION_KEYS := {KEY_W: "w", KEY_A: "a", KEY_S: "s", KEY_D: "d"}
var keys := {"w": false, "a": false, "s": false, "d": false}
var cancel_reason := ""           # why the last stroke was dropped: "button" | "esc" | "wand_lost" | "held" (a rune's control)
var tremor_frac := 0.0            # the hand's shake on the line, RMS per axis in screen heights (the Caster sets it)
var tremor_seed := 0              # the match's seed for the hand's shake (with his slot and the stroke's count)
var tremor := HandTremor.new()
var strokes_begun := 0
var swap_t := -1.0                # >= 0: the wand is on its way to the other hand (J), this long so far
var can_cast := true              # false once both his hands are gone (the Caster): no stroke begins
## (duel core stub) false: a bot drives him through the virtual controller below (press / unpress / look / move_axis / dodge
## / jump / pen_to / cancel); the real mouse and keys never reach this input, and the mouse is never captured for it.
var human := true
## (duel core stub) name -> factor on his walk, multiplied together (A "charged" 0.7, B "ward" 0.7 and "limp" 0.85, C "bow" 0).
var walk_mods := {}
## (duel core stub) name -> true: no stroke begins and nothing fires while any is set (C "bow", "round_over").
var holds := {}
## (duel core stub) the bot's walk, as WASD would give it (x right, y forward, length <= 1); used when human is false.
var move_axis := Vector2.ZERO
var _party_run := false
## The Caster reading this input (set by Caster.attach): the charged spell's state routes the presses.
var caster: Caster
## The wand hand's button that fired the charged spell is still down (consumed until its release; a Beam lasts while it is).
var beam_circle: Callable
var fire_held := false
var fire_hand := -1
var _consumed := {}               # hand -> true: its press was consumed; its release does nothing else
var _ward_down := {}              # hand -> true: its press raised the Ward (ward_button(true)); its release lowers it
var _clock := 0.0
var _t0 := 0.0
var _swapped := false
## Play clock: the samples of the frame's event batch not yet spread over the frame (their first index; -1: none), and
## the stroke time of the previous frame's dispatch (the batch's samples were moved between it and their own dispatch).
var _batch_from := -1
var _prev_dispatch := 0.0


## The player's input on `w`, seen through `c`.
static func attach(w: Wizard, c: MagisterCam, human_ := true) -> CasterInput:
	var ci := CasterInput.new()
	ci.name = "CasterInput_" + w.name
	ci.wizard = w
	ci.cam = c
	ci.human = human_
	var venue := w.get_parent()
	ci._party_run = venue is Courtyard and venue.group_size >= 3
	if not human_:
		ci.capture_mouse = false
		ci.frame_clock = true   # (a bot's samples are stamped on the physics clock: deterministic)
	w.get_parent().add_child(ci)
	return ci


## Only movement continues across a return, and only while this window
## still has focus. Never synthesize a cast, dash or guard button.
func held_directions() -> Dictionary:
	var held := {}
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and get_window().has_focus():
		for code in DIRECTION_KEYS:
			held[code] = int(Input.is_physical_key_pressed(code))
	return held


## Preserve the device and button preferences, discard the previous
## hand's queued inputs. No held press can draw on a fresh life.
func reset_life(fresh: Wizard) -> void:
	wizard = fresh
	can_cast = true
	drawing = false
	fire_held = false
	fire_hand = -1
	_pressed_hands.clear()
	_consumed.clear()
	_ward_down.clear()
	_batch_from = -1
	_swapped = false
	swap_t = -1.0
	move_axis = Vector2.ZERO
	var held := held_directions() if human else {}
	for key in DIRECTION_KEYS:
		keys[DIRECTION_KEYS[key]] = bool(held.get(key, 0))
	holds.clear()
	walk_mods.clear()
	stroke = null
	last_stroke = null
	last_completed_line = null
	last_trace = null
	trace = null
	tremor_frac = 0.0
	if is_instance_valid(rune):
		rune.hide()


func _ready() -> void:
	# A guest's local replica also receives raw mouse events through DuelCommands.
	# The host, bots and replays feed look() directly, in already calibrated units.
	var save := get_node_or_null("/root/Save")
	var prefs: Variant = save.get_value("settings",{}) if save else {}
	set_mouse_preferences(prefs)
	add_to_group(&"ordan_mouse_preferences")
	add_to_group(&"ordan_button_preferences")
	if prefs is Dictionary and prefs.get("swap_buttons") is bool:
		swap_buttons = prefs.swap_buttons
	if not human:
		_make_rune()
		return
	Input.use_accumulated_input = false   # every mouse sample reaches the stroke, not one per frame
	capture_mouse = capture_mouse and DisplayServer.get_name() != "headless"
	if capture_mouse:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_make_rune()


## The wand's hand: where the wand is (a left-handed wizard's in his left hand); -1 when neither hand holds one (his
## buttons then draw nothing).
func wand_hand() -> int:
	if wizard != null and wizard.f != null:
		if wizard.f.weapons.get("R") != null:
			return Stroke.Hand.RIGHT
		if wizard.f.weapons.get("L") != null:
			return Stroke.Hand.LEFT
		var spare: String = preload("res://scripts/duel/pairs/pick_claim.gd").bare(wizard)
		if spare!="":
			return Stroke.Hand.LEFT if spare=="L" else Stroke.Hand.RIGHT
		return -1
	return dominant_hand


## Whether hand `h` holds a wand now.
func holds_wand(h: int) -> bool:
	if wizard == null or wizard.f == null:
		return false
	var w = wizard.f.weapons.get("L" if h == Stroke.Hand.LEFT else "R")
	if w==null and h in [Stroke.Hand.LEFT,Stroke.Hand.RIGHT]:
		return preload("res://scripts/duel/pairs/pick_claim.gd").bare(wizard)==("L" if h==Stroke.Hand.LEFT else "R")
	return w != null and is_instance_valid(w)


## Bind physical buttons to actions. The authoritative caster still receives a hand.
func hand_of_button(b: int, wand := -1) -> int:
	if wand < 0:
		wand = wand_hand()
	if wand < 0:
		wand = dominant_hand
	return wand if (b == MOUSE_BUTTON_LEFT) != swap_buttons else 1 - wand


## A swap or lost wand while a button is held must not redirect its release.
func mouse_hand(ev: InputEventMouseButton, wand := -1) -> int:
	var b := ev.button_index
	var h := hand_of_button(b, wand)
	if ev.pressed:
		_pressed_hands[b] = h
	elif _pressed_hands.has(b):
		h = _pressed_hands[b]
		_pressed_hands.erase(b)
	return h


func now() -> float:
	return _clock if frame_clock else Time.get_ticks_usec() / 1e6


## Seconds since the press of the stroke being drawn (0 between strokes): the same clock the samples are stamped with.
func stroke_time() -> float:
	return now() - _t0 if drawing else 0.0


func set_mouse_preferences(prefs: Variant) -> void:
	_mouse_gains = MouseSensitivity.gains(prefs)


func mouse_delta(relative: Vector2, pen_down: bool) -> Vector2:
	if pen_down and is_instance_valid(wizard) and is_instance_valid(wizard.f) and wizard.f.has_meta(&"ord_bark_joint"):
		var bark_hand: Variant = wizard.f.get_meta(&"ord_bark_joint")
		if is_instance_valid(bark_hand):
			var drawing_hand := stroke.hand if stroke!=null else wand_hand()
			if holds_wand(drawing_hand):
				relative *= float(bark_hand.quill_rate(wizard.f,drawing_hand))
	if pen_down and is_instance_valid(wizard) and is_instance_valid(wizard.f) and wizard.f.has_meta(&"ord_brace_joint"):
		var force_hand: Variant = wizard.f.get_meta(&"ord_brace_joint")
		if is_instance_valid(force_hand):
			var drawing_brace_hand := stroke.hand if stroke!=null else wand_hand()
			if holds_wand(drawing_brace_hand):
				relative *= float(force_hand.quill_rate(wizard.f,drawing_brace_hand))
	return relative * (_mouse_gains.y if pen_down else _mouse_gains.x)


func _input(ev: InputEvent) -> void:
	if wizard == null or cam == null or not human:
		return
	if capture_mouse and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		# Let go with Esc: the mouse is the desktop's until a click takes it back (that click casts nothing).
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			get_viewport().set_input_as_handled()
		return
	if ev is InputEventKey and (ev as InputEventKey).pressed and (ev as InputEventKey).keycode == KEY_ESCAPE:
		if drawing:
			cancel("esc")   # (letting the mouse go casts nothing; it is the cancel, at the cancel's price)
		if not book_asked.get_connections().is_empty():
			book(false)
		if capture_mouse:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		get_viewport().set_input_as_handled()
		return
	if ev is InputEventMouseMotion:
		var relative := mouse_delta((ev as InputEventMouseMotion).relative, drawing)
		if relative.is_finite():
			look(relative)
		get_viewport().set_input_as_handled()
	elif ev is InputEventMouseButton:
		var mb := ev as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_MIDDLE:
			if mb.pressed and drawing:
				cancel("button")
				get_viewport().set_input_as_handled()
			return
		if mb.button_index != MOUSE_BUTTON_LEFT and mb.button_index != MOUSE_BUTTON_RIGHT:
			if read_book(ev):
				get_viewport().set_input_as_handled()
			return
		var h := mouse_hand(mb)
		# (The wand hand's button is this input's own; the empty hand's is left to others too: the trials read it as
		# their guard button, creature_director.gd.)
		var mine := h == wand_hand() or drawing
		if mb.pressed:
			press(h)
		else:
			unpress(h)
		if mine:
			get_viewport().set_input_as_handled()
	elif read_book(ev):
		get_viewport().set_input_as_handled()
	elif ev is InputEventKey:
		var k := ev as InputEventKey
		var code := k.physical_keycode if k.physical_keycode != KEY_NONE else k.keycode
		if DIRECTION_KEYS.has(code) and not k.echo:
			keys[DIRECTION_KEYS[code]] = k.pressed
		elif code == KEY_J and k.pressed and not k.echo:
			swap_hand()
		elif code == KEY_SHIFT and k.pressed and not k.echo:
			dodge()
		elif code == KEY_SPACE and k.pressed and not k.echo:
			jump()
		elif code == KEY_H and k.pressed and not k.echo:
			hat()


## Whether a stroke may begin with hand `h` now: he can cast, the wand is in that hand and not on its way to the other, and
## no rune's control takes his drawing (data/runes.json statuses "takes": telekinesis's hang, DESIGN rules 9 and 14).
func can_begin(h: int) -> bool:
	return can_cast and holds.is_empty() and not trial_guard and swap_t < 0.0 and h == wand_hand() and holds_wand(h) and not held_from("draw") \
		and not ward_held() and not charged() and not in_grace()


## The state the input table (docs/tech/duel_core.md 4.1) routes by, in its order: "bow", "hold", "ward", "drawing",
## "charged", "grace", "idle".
func state() -> String:
	if holds.has("bow"):
		return "bow"
	if not holds.is_empty():
		return "hold"
	if ward_held():
		return "ward"
	if drawing:
		return "drawing"
	if charged():
		return "charged"
	if in_grace():
		return "grace"
	return "idle"


## His Ward is up (DuelWard, package B; never in the trials).
func ward_held() -> bool:
	return wizard != null and DuelWard.held(wizard)


## A fired form waits charged at his wand's tip.
func charged() -> bool:
	return caster != null and caster.charge != null


## Within casting.fire_grace_s after his charged spell left the wand (fired or by itself).
func in_grace() -> bool:
	return caster != null and caster.in_grace()


## Whether a rune's control on him takes `what` now (RuneTrap.takes: "draw", "turn", "step"...).
func held_from(what: String) -> bool:
	# The insulated dart only takes drawing from the hand it caught.
	# Passing the wand to the free hand is a live counter.
	if what == "draw" and is_instance_valid(wizard) and is_instance_valid(wizard.f):
		if wizard.f.has_meta("palm_pin_" + wizard.wand_side()):
			return true
		if wizard.f.arm.has(wizard.wand_side()):
			var elbow: VoxelPart = wizard.f.arm[wizard.wand_side()].fore
			if is_instance_valid(elbow) and elbow.has_meta(&"ord_tide_elbow"):
				return true
		if wizard.f.has_meta("insulated_" + wizard.wand_side()):
			return true
	return wizard != null and wizard.f != null and RuneTrap.takes(wizard.f).has(what)


## Lock and start drawing with hand `h` (refused while a rune's control takes his drawing: can_begin).
func begin(h: int) -> void:
	if held_from("draw"):
		return
	var hit := cam.aim_hit()
	lock_point = hit.point
	lock_normal = hit.normal
	drawing = true
	cam.frozen = true
	var vs := cam.get_viewport().get_visible_rect().size
	stroke = Stroke.new()
	stroke.screen_size = vs
	stroke.crosshair = vs * 0.5
	stroke.hand = h
	stroke.dominant_hand = dominant_hand
	if wizard.f != null and wizard.f.torso != null and not cam.is_position_behind(wizard.f.torso.global_position):
		stroke.caster_screen = cam.unproject_position(wizard.f.torso.global_position)
	_t0 = now()
	strokes_begun += 1
	tremor.reseed(hash([tremor_seed, wizard.slot, strokes_begun]))
	_batch_from = -1
	_prev_dispatch = 0.0
	pen = stroke.crosshair
	stroke.add(pen, 0.0)
	wizard.aim_point = lock_point
	trace = WandTrace.start(wizard, lock_point, stroke)
	last_trace = trace
	rune.global_position = lock_point + lock_normal * 0.03
	rune.visible = true
	cam.overlay.begin_pen(vs, stroke, trace)
	stroke_started.emit(h, lock_point)


## The pen to screen point `p` (a sample of the stroke now). The mouse's path; also for a bot or a replay that draws by hand.
func pen_to(p: Vector2) -> void:
	if not p.is_finite():
		return
	# Preserve the full relative path, including reversals outside the viewport.
	# The recognizer uses its true distances, speed and gesture size.
	pen = p
	var t := maxf(now() - _t0, stroke.times[stroke.times.size() - 1])
	if not frame_clock and _batch_from < 0:
		_batch_from = stroke.size()
	# the hand shakes the line, not the cursor (the shake never walks the pen away)
	var at := pen
	if tremor_frac + trial_tremor > 0.0:
		at += tremor.offset(t, (tremor_frac + trial_tremor) * stroke.screen_height())
	# A pinch belongs to this stroke only. Keep the pointer, aim and later samples untouched.
	if stroke.has_meta(&"palm_kink") and stroke.size() > 0:
		var previous: Vector2 = stroke.points[-1]
		var step := at - previous
		if step.length_squared() > 0.25:
			var kink := step.rotated(float(stroke.get_meta(&"palm_kink"))) - step
			at += kink.limit_length(stroke.screen_height() * 0.008)
			stroke.remove_meta(&"palm_kink")
	# The active oscillation moves the sampled wand line, never the pen.
	if is_instance_valid(wizard) and is_instance_valid(wizard.f) and wizard.f.has_meta(&"ord_resounding_grip"):
		var grip: Node = wizard.f.get_meta(&"ord_resounding_grip")
		if is_instance_valid(grip):
			at += grip.sample_offset(wizard.f,stroke.hand,t,stroke.screen_height())
	stroke.add(at, t)
	if trace != null and is_instance_valid(trace):
		trace.add_point(at)
	cam.overlay.move_pen(pen)


## The held flick on its way to a Beam (the Caster reads it; a guest's from the host): the ring in the world and at the pen.
func set_hold(k: float) -> void:
	k = minf(k, 1.0) if k >= 0.0 else -1.0
	if k == hold_k:
		return
	var committed := k >= 1.0 and hold_k < 1.0
	hold_k = k
	if trace != null and is_instance_valid(trace):
		trace.hold_ring(k)
	if cam != null and is_instance_valid(cam) and cam.overlay != null:
		cam.overlay.hold = k
	if committed:
		hold_committed.emit()


## A flick was held, and let go before the ring closed: the ring breaks where it was, as full as it got, so he sees that
## the hold was cut short (and why he has a Bolt). A hold shorter than casting.hold_cut_min_frac is only a release.
func cut_hold(held: float, pen_at: Vector2) -> void:
	if held < Tuning.f("casting.hold_cut_min_frac") or held >= 1.0:
		return
	if last_trace != null and is_instance_valid(last_trace):
		last_trace.break_ring(held)
	if cam != null and is_instance_valid(cam) and cam.overlay != null:
		cam.overlay.break_hold(held, pen_at)
	hold_broken.emit(held)


## Play clock: the OS hands a frame's mouse samples over in one batch, all stamped at nearly the same instant; the
## mouse moved them over the frame, so they are spread evenly from the previous frame's dispatch to their own (the
## recognizer's speed and pauses read these times). A frame with no samples still moves the start of the next batch
## on (a pause stays a pause). The physics clock (frame_clock: tests, probes, bots) stamps each sample itself.
func _spread_batch() -> void:
	if frame_clock or stroke == null:
		return
	var tb := now() - _t0
	if _batch_from >= 0 and _batch_from < stroke.size():
		var n := stroke.size() - _batch_from
		var last := stroke.times[stroke.size() - 1]
		var floor_t := stroke.times[_batch_from - 1] if _batch_from > 0 else 0.0
		var ta := maxf(_prev_dispatch, floor_t)
		if last > ta:
			for j in n:
				stroke.times[_batch_from + j] = ta + (last - ta) * float(j + 1) / float(n)
		tb = maxf(tb, last)
	_batch_from = -1
	_prev_dispatch = tb


func _process(_dt: float) -> void:
	if drawing:
		_spread_batch()


## The button came up: the stroke is done.
func release() -> void:
	if not drawing:
		return
	_spread_batch()
	var last := stroke.times[stroke.times.size() - 1]
	stroke.released_at = maxf(now() - _t0, last)
	var held := hold_k
	var pen_at := pen
	var s := _end_stroke(false)
	caster.read_as = ""
	stroke_released.emit(s, lock_point)
	if caster.read_as != "beam":
		cut_hold(held, pen_at)


## The stroke is dropped, no spell (the middle button, Esc, the wand lost from the drawing hand): the trace greys and fades.
func cancel(reason := "button") -> void:
	if not drawing:
		return
	cancel_reason = reason
	_spread_batch()
	var last := stroke.times[stroke.times.size() - 1]
	stroke.released_at = maxf(now() - _t0, last)
	var s := _end_stroke(true)
	stroke_cancelled.emit(s, lock_point)


func _end_stroke(grey: bool) -> Stroke:
	set_hold(-1.0)
	drawing = false
	cam.frozen = false
	wizard.aim_point = null
	if trace != null and is_instance_valid(trace):
		if grey:
			# (ash, not a glow: the shader lifts any colour to full energy, so the dullness is the energy)
			trace.ash(Color.hex((Tuning.i("trace.cancel_hex") << 8) | 0xff), Tuning.f("trace.cancel_energy"))
		trace.release()
	trace = null
	rune.visible = false
	cam.overlay.end_pen()
	last_stroke = stroke
	if not grey and stroke!=null and stroke.size()>1:
		last_completed_line = stroke
	var s := stroke
	stroke = null
	_batch_from = -1
	return s


func _physics_process(dt: float) -> void:
	_clock += dt
	if wizard == null or cam == null or wizard.f == null:
		return
	if not _swapped:
		_swapped = true
		# A left-handed wizard holds his wand in his left hand.
		if dominant_hand == Stroke.Hand.LEFT and wizard.f.weapons.get("R") != null and wizard.f.weapons.get("L") == null:
			wizard.f.swap_hands()
	# The wand left the drawing hand (cut off, knocked away): nothing to cast from, the stroke is dropped.
	if drawing and stroke != null and not holds_wand(stroke.hand):
		cancel("wand_lost")
	# Caught by a rune that takes his drawing (telekinesis's hang): the stroke is dropped, nothing chosen, no price.
	if drawing and held_from("draw"):
		cancel("held")
	if swap_t >= 0.0:
		swap_t += dt
		if swap_t >= Tuning.f("casting.hand_swap_s"):
			swap_t = -1.0
			_finish_swap()
	var fwd := cam.flat_forward()
	var right := cam.flat_right()
	var axis := Vector2(float(keys.d) - float(keys.a), float(keys.w) - float(keys.s)) if human else move_axis
	var v := fwd * axis.y + right * axis.x
	if v.length() > 1.0:
		v = v.normalized()
	if drawing:
		v *= Tuning.f("casting.walk_speed_while_drawing")
	for k: String in walk_mods:
		v *= float(walk_mods[k])
	wizard.move_world = v * trial_walk
	# A forward step in a group game asks Fighter for its ordinary run.
	# Keep the same stamina, direction, wound and root checks as elsewhere.
	# Re-evaluate each step, including while a movement key stays down.
	if _party_run:
		wizard.sprint = axis.y > 0.0 and not wizard.move_world.is_zero_approx() and state() == "idle" \
			and not fire_held and wizard.dash_v.is_zero_approx() and (caster == null or caster.beam_state().is_empty())
	# He faces where the camera looks; drawing, the locked point.
	var want := cam.yaw
	if drawing and wizard.f.torso != null:
		var d := lock_point - wizard.f.torso.global_position
		if Vector2(d.x, d.z).length() > 0.3:
			want = atan2(d.x, d.z)
	if not held_from("turn"):   # (a rune's control that takes his turning: Wizard holds his facing)
		var turn_rate := deg_to_rad(Tuning.f("aim.turn_rate_deg_s"))
		if wizard.f.has_meta(&"ord_poppy") and not wizard.f.has_meta(&"ord_clear_mind"):
			turn_rate *= Tuning.f("combo.poppy.slow_mult")
		if wizard.f.has_meta(&"frost_turn_rps"):
			turn_rate = minf(turn_rate,float(wizard.f.get_meta(&"frost_turn_rps")))
		wizard.face_yaw = rotate_toward(wizard.face_yaw, want, turn_rate * dt)


# ------------------------------------------------------------------------------------------------ the virtual controller
# (duel core stub, docs/tech/duel_core.md section 4: package A owns these and routes the mouse and keys through them, so a
# bot and a player press the very same buttons; package D's bot calls them, never begin() or the Caster directly)

## A hand's button went down (Stroke.Hand), routed by state() (docs/tech/duel_core.md 4.1, one row of the table each):
## the wand hand begins a stroke (idle), fires the charged spell (charged), or is consumed (bow: the bow; hold, ward, grace);
## the empty hand raises the Ward (ward_button) unless a stroke is being drawn (no Ward mid-stroke) or a hold is set.
func press(h: int) -> void:
	var st := state()
	if st == "bow":
		_consumed[h] = true
		bow_pressed.emit()   # (the bow phase: a press is the bow, nothing else)
		return
	if drawing and stroke != null and h == stroke.hand:
		return   # (already down)
	var wand := h == wand_hand()
	if st == "hold" or (st == "drawing"):
		_consumed[h] = true   # (a hold: nothing begins or fires; drawing: the other hand raises no Ward mid-stroke)
		return
	if not wand:
		_ward_down[h] = true
		off_hand.emit(true)
		ward_button.emit(true)   # (with a charge waiting: the Ward rises, the charge waits; only the auto-fire leaves)
		return
	match st:
		"charged":
			_consumed[h] = true
			fire_held = true
			fire_hand = h
			caster.fire()        # (refused under the Ward: then it was only consumed)
		"idle":
			if can_begin(h):
				if wizard!=null and is_instance_valid(wizard.f) and wizard.f.has_meta(&"ord_false_wand"):
					var bluff: Variant = wizard.f.get_meta(&"ord_false_wand")
					if is_instance_valid(bluff) and bluff.consume_image(wizard.f):
						_consumed[h] = true
						return
				begin(h)
			else:
				_consumed[h] = true
		_:
			_consumed[h] = true  # (ward: R-B1's counter stroke when B builds the deflect; grace: the click a frame late)


## A hand's button came up. A consumed press's release does nothing else (it only ends a Beam's hold); the drawing hand's
## releases the stroke; the empty hand's lowers the Ward (but in the bow).
func unpress(h: int) -> void:
	if h == fire_hand:
		fire_held = false
		fire_hand = -1
	if _consumed.has(h):
		_consumed.erase(h)
		return
	if drawing and stroke != null and h == stroke.hand:
		release()
		return
	if _ward_down.has(h) or h != wand_hand():
		_ward_down.erase(h)
		if not holds.has("bow"):
			ward_button.emit(false)
			off_hand.emit(false)


## The mouse moved `rel` px: the pen's motion while a stroke is drawn, else the camera turns (free aim, a charge waiting
## included). The bot's only pen path (pen_to stays internal).
func look(rel: Vector2) -> void:
	rel *= 1.0 - arm_load
	if is_instance_valid(wizard) and is_instance_valid(wizard.f) and wizard.f.has_meta(&"ord_poppy") and not wizard.f.has_meta(&"ord_clear_mind"):
		rel *= Tuning.f("combo.poppy.slow_mult")
	if fire_held and not drawing and beam_circle.is_valid() and beam_circle.call(rel):
		return
	if drawing:
		pen_to(pen + rel)
	elif cam != null:
		if is_instance_valid(cam.wizard) and is_instance_valid(cam.wizard.f) and cam.wizard.f.has_meta(&"psychic_step"):
			var turn: Variant = cam.wizard.f.get_meta(&"psychic_step")
			if is_instance_valid(turn) and turn.valid() and turn.invert and turn.pair in ["necromancy+psychic","psychic+necromancy"]:
				rel = -rel
		cam.turn(rel)


## Shift: a dash (package B decides whether he can; it cancels a stroke free, keeps a charge). Nothing in a bow or a hold.
func dodge() -> void:
	if not holds.is_empty():
		return
	var fwd := cam.flat_forward() if cam != null else Vector3.FORWARD
	var right := cam.flat_right() if cam != null else Vector3.RIGHT
	var ax := move_axis if not human else Vector2(float(keys.d) - float(keys.a), float(keys.w) - float(keys.s))
	var d := fwd * ax.y + right * ax.x
	dodge_pressed.emit(d.normalized() if d.length() > 1e-3 else Vector3.ZERO)


## Space: a jump (package B; a charge is kept). Nothing in a bow or a hold.
func jump() -> void:
	if not holds.is_empty():
		return
	jump_pressed.emit()


## H: he straightens his hat (social rooms: HatGesture; nobody listens anywhere else).
func hat() -> void:
	hat_pressed.emit()


## J: the wand goes over to the other hand ("J מחליף ידיים"), in casting.hand_swap_s; not while drawing ("אי אפשר להחליף
## באמצע ציור"), not to a hand that is gone. A broken arm may give it up (that is what J is for: "אפשר לעבור ליד השנייה").
## Returns whether the swap began.
func swap_hand() -> bool:
	if trial_guard or drawing or swap_t >= 0.0 or wizard == null or wizard.f == null:
		return false
	if not holds.is_empty() or ward_held() or charged():
		return false   # (docs/tech/duel_core.md 4.1: a bow, a hold, the Ward up, a charge waiting: the wand stays where it is)
	var from := wand_hand()
	if from < 0:
		return false
	var to := CastBody.other(CastBody.side_of(from))
	if not CastBody.hand_there(wizard, to) or wizard.f.arm_broken(to) or wizard.f.weapons.get(to) != null:
		return false
	swap_t = 0.0
	return true


func _finish_swap() -> void:
	var from := wand_hand()
	if from < 0:
		return
	var fs := CastBody.side_of(from)
	var to := CastBody.other(fs)
	if not CastBody.hand_there(wizard, to) or wizard.f.weapons.get(to) != null:
		return
	var w: Weapon = wizard.f.release(fs)
	if w == null:
		return
	w.own_t = 0.0
	if not wizard.f.pick_up(to, w):
		wizard.f.pick_up(fs, w)   # (never dropped on the way)


## The rune on the locked point: a small ring with three strokes in it, always facing the camera, the same size on screen
## at any distance (aim.lock_rune_px), drawn over what is in front of it, on the caster's own layer (MagisterCam).
func _make_rune() -> void:
	rune = Sprite3D.new()
	rune.name = "LockRune"
	rune.texture = ImageTexture.create_from_image(rune_image(64))
	rune.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	rune.fixed_size = true
	rune.no_depth_test = true
	rune.shaded = false
	rune.double_sided = true
	rune.modulate = Color(1.0, 0.88, 0.55, 0.95)
	# fixed_size: a pixel is pixel_size at 1 m: aim.lock_rune_px tall on a 900-high screen at camera.fov_deg.
	var tan_h := tan(deg_to_rad(Tuning.f("camera.fov_deg")) * 0.5)
	rune.pixel_size = Tuning.f("aim.lock_rune_px") / 900.0 * 2.0 * tan_h / 64.0
	rune.layers = MagisterCam.caster_layer(wizard.slot if wizard != null else 0)
	rune.visible = false
	rune.top_level = true
	add_child(rune)


## The locked rune's picture (white on clear; tinted by the sprite): a ring, a stroke down its middle, two short strokes out.
static func rune_image(n: int) -> Image:
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var c := Vector2(n, n) * 0.5
	var r_out := n * 0.44
	var w := n * 0.055
	var segs := [[Vector2(0.0, -0.3), Vector2(0.0, 0.3)], [Vector2(0.0, -0.05), Vector2(0.2, -0.22)], [Vector2(0.0, 0.08), Vector2(-0.2, -0.1)]]
	for y in n:
		for x in n:
			var p := Vector2(x + 0.5, y + 0.5)
			var a := clampf(1.0 - absf(p.distance_to(c) - r_out) / w, 0.0, 1.0)
			# (a gap in the ring at the top and the bottom: a rune, not a target)
			var ang := absf((p - c).angle())
			if absf(ang - PI * 0.5) < 0.22:
				a = 0.0
			for sg: Array in segs:
				var s0: Vector2 = c + (sg[0] as Vector2) * n
				var s1: Vector2 = c + (sg[1] as Vector2) * n
				var dd := Geometry2D.get_closest_point_to_segment(p, s0, s1).distance_to(p)
				a = maxf(a, clampf(1.0 - dd / w, 0.0, 1.0))
			if a > 0.0:
				img.set_pixel(x, y, Color(1, 1, 1, a))
	return img


## The book's keys, his own hand's or a guest's (DuelCommands): F or the left shoulder held, with it 1 to 4 for a ribbon, the wheel or the pad's
## left and right to leaf while it is open. True: it was one of them. Nobody listens where there is no book (the academy's halls).
func read_book(ev: InputEvent) -> bool:
	if book_key.get_connections().is_empty() or ev.is_echo():
		return false
	if ev is InputEventKey:
		var code: Key = ev.physical_keycode if ev.physical_keycode != KEY_NONE else ev.keycode
		# (With F down the digits are the ribbons'. Without it they stay whoever's they are: the School Lab's targets.)
		var slot := [KEY_1, KEY_2, KEY_3, KEY_4].find(code) if code < KEY_SPECIAL else [KEY_KP_1, KEY_KP_2, KEY_KP_3, KEY_KP_4].find(code)
		if slot >= 0 and Input.is_physical_key_pressed(KEY_F) and _reads():
			if ev.pressed:
				book_page.emit(slot)
			return true
		if code != KEY_F or ev.alt_pressed or ev.ctrl_pressed or ev.meta_pressed:
			return false
		book_key.emit(ev.pressed)
		return true
	if ev is InputEventJoypadButton and ev.button_index == JOY_BUTTON_LEFT_SHOULDER:
		book_key.emit(ev.pressed)
		return true
	if not _reads():
		return false
	var way := 0
	if ev is InputEventMouseButton:
		way = int(ev.button_index == MOUSE_BUTTON_WHEEL_DOWN) - int(ev.button_index == MOUSE_BUTTON_WHEEL_UP)
	elif ev is InputEventJoypadButton:
		way = int(ev.button_index == JOY_BUTTON_DPAD_RIGHT) - int(ev.button_index == JOY_BUTTON_DPAD_LEFT)
	if way == 0:
		return false
	if ev.pressed:
		book_leaf.emit(way)
	return true


func _reads() -> bool:
	return is_instance_valid(wizard) and wizard.f != null and wizard.f.has_meta(&"ord_book")


## He opens his book, or puts it away (the virtual controller's: the reader's screen, a guest's packet, a bot).
func book(open: bool) -> void:
	book_asked.emit(open)


## (A guest's screen, DuelCommands: press() is the host's.) The empty hand's button went down for a Ward, or came up.
func off_hand_down(h: int, down: bool) -> void:
	if down:
		_ward_down[h] = true
	else:
		_ward_down.erase(h)
	off_hand.emit(down)


## (A guest's.) The mouse was lost: its release will never come.
func off_hand_gone() -> void:
	_ward_down.clear()


## Whether the empty hand's button is down now (a Ward raised, broken or sealed: the hand is taken all the same).
func guarding() -> bool:
	return not _ward_down.is_empty()
