extends Node
## Probe: the lobby as a player meets it, for judging whether it is clear what to do: the court on arrival, the prompt beside the
## one the star is for, what they offer, and the signs over everything else.
##   SHOT_DIR=... BOOKS=<chapters read> xvfb-run ... --fixed-fps 24 -- --probe lobby_look
const Course := preload("res://scripts/ordan/hub/academy_course.gd")
var session: AcademySession
var hub: AcademyHub


func _ready() -> void:
	seed(5)
	Engine.max_physics_steps_per_frame = 8
	get_viewport().disable_3d = true           # (the world is drawn only for the pictures: this runs on software GL)
	Save.set_value("first_lesson_done", true)
	var books := int(OS.get_environment("BOOKS"))
	for i in books:
		Save.set_value(Course.BOOK[i], Course.pages(i))
	Save.set_value("settings", {"camera_motion": "reduced"})
	session = AcademySession.start(self, DisplayServer.get_name() == "headless", "hub")
	hub = session.scene as AcademyHub
	hub.caster.frame_clock = true
	hub.caster.capture_mouse = false
	await _frames(40)
	_face(0, 20, 1.6)
	await _shot("arrival")
	# Up to the one the star is for, the way the star goes.
	var goal: Vector3 = session.guide.goal_of(session.guide.step)
	await _go(session.guide.way, Vector2(goal.x, -goal.z), 2.2)
	await _shot("prompt")
	for down in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = KEY_E
		ev.physical_keycode = KEY_E
		ev.pressed = down
		Input.parse_input_event(ev)
	await _frames(12)
	await _shot("offer")
	if session.overlay != null:
		session.overlay.leave()
	await _frames(6)
	# And something beside the story: the trials' stand, with the teachers behind it.
	await _go(PackedVector2Array([hub.player_plan(), Vector2(-3.4, 3.4)]), Vector2(-4.5, 6.18), 0.0)
	await _shot("beside")
	_face(3.0, 13.0, 1.3)
	await _frames(12)
	await _shot("court")
	get_tree().quit()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


## Walk without drawing the world, stop `short` of the end, look at `at`.
func _go(way: PackedVector2Array, at: Vector2, short: float) -> void:
	hub.walk_path(Array(way), 0.45)
	for i in 700:
		if not hub.walking() or (short > 0.0 and hub.player_plan().distance_to(at) < short):
			break
		await get_tree().process_frame
	hub.walk_path([])
	hub.caster.keys.w = false
	await _frames(20)
	_face(at.x, at.y)
	await _frames(24)


func _face(px: float, py: float, h := 1.4) -> void:
	var d := HubKit.at(px, py, h) - hub.magister.global_position
	hub.magister.yaw = atan2(d.x, d.z)
	hub.magister.pitch = clampf(atan2(d.y, Vector2(d.x, d.z).length()), -0.5, 0.5)


func _shot(nm: String) -> void:
	get_viewport().disable_3d = false
	await _frames(2)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOT_DIR").path_join("%s_%s.png" % [OS.get_environment("BOOKS"), nm]))
	print("SAVED ", nm, " at ", Time.get_ticks_msec())
	get_viewport().disable_3d = true
