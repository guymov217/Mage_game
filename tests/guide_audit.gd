extends Node
## The academy-guidance audit probe (main.gd -- --probe guide_audit): what a NEW player sees in the hub, measured and
## photographed through the real AcademySession (its HubUI, HubInput, the journal and the pupils' panels), on the probe's
## own throwaway save. It is a measurement, not a pass/fail test: it prints MEASURE lines (JSON) and saves stills.
##   STAGE=fresh|mid|late   the save it plays: fresh (nothing done), mid (first lesson, library chapter at its break,
##                          three creature trials, one seal), late (all eight story chapters, every trial, four seals:
##                          the Rector is open)
##   SHOT_DIR=dir           stills (PNG) at the player's own view, the panels and a top view with every interactable
##                          projected (MEASURE top_spots gives each spot's pixel for annotation); without it the probe
##                          only measures
## Real key events (Input.parse_input_event) drive E, F4 and Esc, as a player would press them.

const Course := preload("res://scripts/ordan/hub/academy_course.gd")
const Life := preload("res://scripts/ordan/hub/academy_life.gd")

var stage := OS.get_environment("STAGE") if OS.get_environment("STAGE") != "" else "fresh"
var shot_dir := OS.get_environment("SHOT_DIR")
var session: AcademySession
var hub: AcademyHub


func _ready() -> void:
	seed(5)
	get_viewport().positional_shadow_atlas_size = 2048
	RenderingServer.directional_shadow_atlas_set_size(2048, true)
	Engine.max_physics_steps_per_frame = 8
	_prepare_save()
	session = AcademySession.start(self, DisplayServer.get_name() == "headless", "hub")
	# What a new player meets after the maker (the boot flow): the "[L] First lesson" prompt depends on it.
	session.boot = "boot"
	hub = session.scene as AcademyHub
	hub.caster.frame_clock = true
	hub.caster.capture_mouse = false
	_run()


func _prepare_save() -> void:
	if stage == "mid":
		Save.set_value("first_lesson_done", true)
		Save.set_value(Course.BOOK[0], Course.BREAK)
		Save.set_value(Course.KEY, Course.route()[3])
		Save.set_value("study_seals_v1", 1)
	elif stage == "late":
		Save.set_value("first_lesson_done", true)
		for i in Course.BOOK.size():
			Save.set_value(Course.BOOK[i], Course.pages(i))
		Save.set_value(Course.KEY, "completed")
		Save.set_value("study_seals_v1", 15)


func _wait(s: float) -> void:
	await get_tree().create_timer(s, true, true).timeout


func _key(k: Key, shift := false) -> void:
	for down in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = k
		ev.physical_keycode = k
		ev.shift_pressed = shift
		ev.pressed = down
		Input.parse_input_event(ev)
	await get_tree().process_frame
	await get_tree().process_frame


func _shot(nm: String) -> void:
	if shot_dir == "" or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img != null:
		img.save_png(shot_dir.path_join("%s_%s.png" % [stage, nm]))
		print("SAVED %s_%s" % [stage, nm])


func _measure(what: String, data: Variant) -> void:
	print("MEASURE ", JSON.stringify({"stage": stage, "what": what, "data": data}))


## Face a plan point from where the wizard stands (the mouse would).
func _face(px: float, py: float, h := 1.4) -> void:
	var d := HubKit.at(px, py, h) - hub.magister.global_position
	hub.magister.yaw = atan2(d.x, d.z)
	hub.magister.pitch = clampf(atan2(d.y, Vector2(d.x, d.z).length()), -0.5, 0.5)


func _walk(path: Array) -> void:
	hub.walk_path(path, 0.45)
	var limit := 12.0
	while hub.walking() and limit > 0.0:
		await _wait(0.1)
		limit -= 0.1
	hub.caster.keys.w = false
	await _wait(0.5)


## Every visible screen element of the hub layer (prompt, card, seal, guide, overlay): the "calm" count.
func _ui_state() -> Dictionary:
	var shown := []
	for c: Node in session.ui.get_children():
		if c is CanvasItem and (c as CanvasItem).visible:
			shown.append(String(c.name) if not (c is Control and c.get_script() != null) else str(c.get_script().resource_path.get_file()))
	var prompt := ""
	if session.focus != null:
		prompt = session.focus.prompt_verb()
	elif session.ui.prompt != null:
		prompt = "First lesson (no focus)"
	return {"elements": shown, "count": shown.size(), "focus_prompt": prompt}


## What the player's camera sees: every interactable on screen, its verb and distance; which pupils' groups.
func _in_view() -> Dictionary:
	var cam := hub.magister as Camera3D
	var vp := get_viewport().get_visible_rect().size
	var seen := []
	var groups := 0
	for s: HubSpot in hub.spots:
		if not s.enabled or cam.is_position_behind(s.global_position):
			continue
		var px := cam.unproject_position(s.global_position)
		if px.x < 0 or px.y < 0 or px.x > vp.x or px.y > vp.y:
			continue
		var d := hub.player_pos().distance_to(s.global_position)
		if d > 40.0:
			continue
		if s.verb == "Talk to the students":
			groups += 1
		seen.append({"verb": s.prompt_verb(), "title": s.title, "m": snappedf(d, 0.1)})
	return {"spots_on_screen": seen.size(), "student_groups_on_screen": groups, "spots": seen}


func _overlay_buttons() -> int:
	var ov: Node = session.overlay
	if ov == null or not is_instance_valid(ov):
		return -1
	var b: Variant = ov.get("buttons")
	return (b as Dictionary).size() if b is Dictionary else -1


func _run() -> void:
	await _wait(2.0)
	# ---- the inventory: every interactable in the hub, by verb, with its distance from the spawn
	var verbs := {}
	var rows := []
	for s: HubSpot in hub.spots:
		var v := s.prompt_verb() + ("" if s.title == "" else " / " + s.title)
		verbs[v] = int(verbs.get(v, 0)) + 1
		var plan := Vector2(s.global_position.x, -s.global_position.z)
		rows.append({"verb": s.prompt_verb(), "title": s.title, "kind": s.kind, "enabled": s.enabled,
			"plan": [snappedf(plan.x, 0.1), snappedf(plan.y, 0.1)], "from_spawn_m": snappedf(plan.length(), 0.1)})
	_measure("spot_inventory", {"total": hub.spots.size(), "by_verb": verbs})
	_measure("spot_rows", rows)
	_measure("progress", {"story": Course.story_completed(), "story_of": Course.ROOMS.size(), "trials": Course.checkpoint(),
		"trials_of": Course.route().size(), "resume_chapter": Course.TITLES[Course.resume_chapter()], "hub_stage": Course.hub_stage()})
	# ---- the spawn: what he sees and what the screen says
	_measure("spawn_ui", _ui_state())
	_measure("spawn_view", _in_view())
	await _shot("01_spawn")
	var yaw0 := hub.magister.yaw
	hub.magister.yaw = yaw0 + PI * 0.5
	await _wait(0.4)
	_measure("spawn_west_view", _in_view())
	await _shot("02_spawn_west")
	hub.magister.yaw = yaw0 - PI * 0.5
	await _wait(0.4)
	_measure("spawn_east_view", _in_view())
	await _shot("03_spawn_east")
	hub.magister.yaw = yaw0
	await _wait(0.3)
	# ---- the nearest pupils (station 0: Nera, the story's first page)
	var g0: Vector3 = Life.class_spots()[0]
	var g0p := Vector2(g0.x, -g0.z)
	await _walk([Vector2(1.5, 2.0), g0p + Vector2(-1.6, -1.8)])
	_face(g0p.x, g0p.y)
	await _wait(0.5)
	_measure("near_pupils_ui", _ui_state())
	await _shot("04_pupils_prompt")
	await _key(KEY_E)
	await _wait(0.5)
	_measure("pupils_panel", {"overlay": str(session.overlay.get_script().resource_path.get_file()) if session.overlay else "", "buttons": _overlay_buttons()})
	await _shot("05_pupils_panel")
	await _key(KEY_ESCAPE)
	await _wait(0.5)
	# ---- the class journal (F4): every list at once
	await _key(KEY_F4)
	await _wait(0.5)
	_measure("journal", {"buttons": _overlay_buttons()})
	await _shot("06_journal")
	await _key(KEY_ESCAPE)
	await _wait(0.5)
	# ---- the Waystand (the trials' only spot in the court)
	await _walk([Vector2(-2.6, 4.3)])
	_face(-4.5, 6.18)
	await _wait(0.5)
	_measure("waystand_ui", _ui_state())
	await _shot("07_waystand_prompt")
	# ---- the pause overlay
	await _key(KEY_ESCAPE)
	await _wait(0.4)
	_measure("pause", {"items": session.ui.get("pause_list") if session.ui.get("pause_list") != null else "n/a"})
	await _shot("08_pause")
	await _key(KEY_ESCAPE)
	await _wait(0.4)
	# ---- a tower door (the Elements) and its panel
	hub.respawn_player(AcademySession.saved_look(), "tower_elements")
	hub.caster.frame_clock = true
	hub.caster.capture_mouse = false
	await _wait(1.2)
	_measure("tower_ui", _ui_state())
	await _shot("09_tower_door")
	await _key(KEY_E)
	await _wait(0.6)
	_measure("tower_panel", {"overlay": str(session.overlay.get_script().resource_path.get_file()) if session.overlay else "", "buttons": _overlay_buttons()})
	await _shot("10_tower_panel")
	await _key(KEY_ESCAPE)
	await _wait(0.5)
	# ---- inside the great hall
	hub.respawn_player(AcademySession.saved_look(), "hall")
	hub.caster.frame_clock = true
	hub.caster.capture_mouse = false
	await _wait(1.2)
	_measure("hall_ui", _ui_state())
	_measure("hall_view", _in_view())
	await _shot("11_hall")
	# ---- the top view: every interactable's pixel, for the annotated map
	if shot_dir != "" and DisplayServer.get_name() != "headless":
		var cam := Camera3D.new()
		add_child(cam)
		cam.global_position = HubKit.at(-6.0, 25.0, 150.0)
		cam.look_at(HubKit.at(-6.0, 25.0, 0.0), Vector3(0, 0, -1))
		cam.fov = 46.0
		cam.current = true
		await _wait(0.4)
		var pix := []
		for s: HubSpot in hub.spots:
			var p := cam.unproject_position(s.global_position)
			pix.append({"verb": s.prompt_verb(), "title": s.title, "x": roundi(p.x), "y": roundi(p.y), "enabled": s.enabled})
		var spawn_px := cam.unproject_position(HubKit.at(0, 0))
		_measure("top_spots", {"spawn": [roundi(spawn_px.x), roundi(spawn_px.y)], "spots": pix})
		await _shot("12_top")
	print("DONE guide_audit ", stage)
	get_tree().quit(0)
