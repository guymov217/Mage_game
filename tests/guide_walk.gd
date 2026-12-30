extends "res://tests/campaign_practice.gd"
## A new player led by the academy (docs/tech/academy_guidance.md), played with real keys, mouse moves and wand strokes:
##   godot --path . -- --probe guide_walk
## Follow the compass, hold W and press E once the expected interaction is in focus.
##   STAGE=fresh   an empty save: the first lesson, the missing page (played to its last page), then the water class
##   STAGE=library three chapters done: Teo, in the library's vestibule. The journal can also ask for spoken directions.
##   STAGE=rector  the whole story done: the desk in the great hall
##   STAGE=journal no walk: Bram, the compass and the journal's four pages (SAVE=mid|fresh)
##   STAGE=map     M, a look over the sheet with the arrow keys, the great hall chosen, and the walk by its bearing (SAVE=mid)
##   STAGE=mid     the lesson and the first chapter done: the water class, then the dry canal
##   SHOT_DIR=dir  a still of each step (PNG; nothing else is drawn, so it is quick);  FILM=1  draw every frame
##                 (--write-movie), the 3D at a lower scale;   BRIEF=1  leave a lesson or a chapter as soon as it has opened, and
##                 write its result straight to the probe's own throwaway save (for a short film)
## Prints WALK lines (JSON) and quits 0 when every step was reached, 1 otherwise.
const Path := preload("res://scripts/ordan/hub/academy_path.gd")
const Group := preload("res://scripts/ordan/hub/study_group.gd")
const Offer := preload("res://scripts/ordan/hub/quest_offer.gd")
const Journal := preload("res://scripts/ordan/hub/academy_journal.gd")
const TURN_DEG_S := 150.0

var stage := OS.get_environment("STAGE") if OS.get_environment("STAGE") != "" else "fresh"
var shot_dir := OS.get_environment("SHOT_DIR")
var brief := OS.get_environment("BRIEF") == "1"
var film := OS.get_environment("FILM") == "1"
var _shots := 0
var _clock := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	seed(5)
	_mode = "careful"
	style = {"swap": false, "aim": 100, "draw": 100, "rate": 0.96, "scale": 1.03, "noise": 0.72, "degrees": 270.0,
		"settle": 0.86, "rhythm": 1.08, "seed": 3371}
	if film:
		get_viewport().scaling_3d_scale = 0.8
		get_viewport().positional_shadow_atlas_size = 1024
	elif shot_dir != "":
		get_viewport().disable_3d = true     # (the render loop still draws while buffers are pending)
	call_deferred("_start")


func _physics_process(dt: float) -> void:
	_clock += dt


func _start() -> void:
	if stage == "mid" or OS.get_environment("SAVE") == "mid":
		Save.set_value("first_lesson_done", true)
		Save.set_value(Course.BOOK[0], Course.BREAK)
		Save.set_value(Course.KEY, Course.route()[3])
		Save.set_value("study_seals_v1", 1)
	elif stage in ["library", "rector"]:
		Save.set_value("first_lesson_done", true)
		for i in (3 if stage == "library" else Course.BOOK.size()):
			Save.set_value(Course.BOOK[i], Course.pages(i))
		Save.set_value("study_seals_v1", 15)
	campaign = AcademySession.start(self, DisplayServer.get_name() == "headless", "hub")
	campaign.boot = "boot"
	_own()
	var done := false
	match stage:
		"journal": done = await _pages()
		"mid": done = await _mid()
		"map": done = await _map()
		"library": done = await _far("chapter_3")
		"rector": done = await _far("rector")
		_: done = await _fresh()
	release_controls()
	_log("end", {"ok": done, "seconds": snappedf(_clock, 0.1), "next": Path.next().get("id", "")})
	print("DONE guide_walk ", stage, " ", "ok" if done else "FAILED")
	get_tree().quit(0 if done else 1)


func _log(what: String, data: Dictionary) -> void:
	print("WALK ", JSON.stringify({"what": what, "t": snappedf(_clock, 0.1)}.merged(data)))


func _shot(nm: String) -> void:
	_shots += 1
	if shot_dir == "" or DisplayServer.get_name() == "headless":
		return
	get_viewport().disable_3d = false
	for i in 3:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(shot_dir.path_join("%s_%02d_%s.png" % [stage, _shots, nm]))
	get_viewport().disable_3d = not film


## Everything on the screen and in the air that leads the player now.
func _sees(when: String) -> void:
	var guide := campaign.guide
	_log("sees", {"when": when, "step": guide.step.get("id", ""), "led": guide.led, "on_screen": campaign.ui.shown_count(), "said": guide.said,
		"compass_points_to": "the goal" if guide.arrived else "a corner or a doorway", "porter": guide.porter.mood})


## A stretch the film leaves out (a loading page, a lesson): drawn cheaply, and its frames are named for the cutter.
func _cut(out: bool) -> void:
	if film:
		get_viewport().disable_3d = out
		_log("cut out" if out else "cut in", {"frame": Engine.get_frames_drawn()})


## Seconds of game time (frames() counts drawn frames, which a film has fewer of).
func _pause(s: float) -> void:
	for i in ceili(s * Engine.physics_ticks_per_second):
		await get_tree().physics_frame


## The hub's camera on the physics clock, as every scripted controller has it.
func _own() -> void:
	var hub := campaign.scene as AcademyHub
	hub.caster.frame_clock = true
	hub.magister.frame_clock = true


func _settled() -> bool:
	for i in 3600:
		if not campaign._busy:
			return true
		await get_tree().physics_frame
	return false


func _turn_to(at: Vector3) -> float:
	var cam: MagisterCam = campaign.scene.magister
	var to := at - cam.global_position
	var off := Vector2(wrapf(atan2(to.x, to.z) - cam.yaw, -PI, PI), clampf(atan2(to.y, Vector2(to.x, to.z).length()), -0.45, 0.28) - cam.pitch)
	var most := deg_to_rad(TURN_DEG_S) / Engine.physics_ticks_per_second
	super._motion(-(off * 0.14).limit_length(most) / deg_to_rad(Tuning.f("camera.sensitivity_deg_per_px")))
	return off.length()


## Follow the visible compass bearing. Only the prompt at the destination counts.
func follow_compass(id: String, photo := "") -> bool:
	var hub := campaign.scene as AcademyHub
	var guide := campaign.guide
	await frames(60)
	if String(guide.step.get("id", "")) != id:
		_log("wrong step", {"wanted": id, "got": guide.step.get("id", "")})
		return false
	var began := _clock
	var from := hub.player_plan()
	var photographed := photo == ""
	while _clock - began < 60.0:
		if not guide.led or not is_instance_valid(campaign.class_guide) or not campaign.class_guide.visible:
			_key(KEY_W,false)
			_log("compass unavailable", {"step":id})
			return false
		var bearing: Vector3 = guide.toward
		var gap := Vector2(bearing.x - hub.player_pos().x, bearing.z - hub.player_pos().z).length()
		var near: bool = guide.arrived and gap < 2.6
		var off := _turn_to(guide._goal if near else bearing + Vector3.UP * 1.35)
		_key(KEY_W, not near and off < 0.6)
		if near and off < 0.1 and campaign.focus != null and campaign.focus.global_position.is_equal_approx(guide._goal):
			break
		if not photographed and _clock - began > 1.6:
			photographed = true
			await _shot(photo)
		await get_tree().physics_frame
	_key(KEY_W, false)
	await frames(20)
	var there: bool = campaign.focus != null and campaign.focus.global_position.is_equal_approx(guide._goal)
	_log("followed the compass", {"step": id, "ok": there, "seconds": snappedf(_clock - began, 0.1), "from": str(from), "to": str(hub.player_plan()),
		"prompt": campaign.focus.verb if campaign.focus != null else ""})
	return there


func _fresh() -> bool:
	await _pause(1.6)
	await _shot("arrival")
	await _pause(2.6)
	await _shot("porter_points")
	_sees("new player")
	if not await follow_compass("lesson", "to_the_lab"):
		return false
	await _shot("lab_door")
	hit_key(KEY_E)
	await frames(4)
	await _pause(0.3)
	_cut(true)
	if not await _settled() or campaign.state != "lab" or not campaign.scene.lesson:
		return false
	campaign.scene.court.caster.frame_clock = true
	await _pause(1.5)
	await _shot("first_lesson")
	if brief:
		Save.set_value("first_lesson_done", true)
	elif not await play_lesson():
		_log("lesson not finished", {})
		return false
	hit_key(KEY_ESCAPE)
	await frames(4)
	if not await _settled() or campaign.state != "hub":
		return false
	_own()
	_cut(false)
	await _pause(1.4)
	await _shot("back_with_a_check")
	await _pause(4.0)
	await _shot("next_is_nera")
	if not await follow_compass("chapter_0", "to_nera"):
		return false
	await _shot("nera_calls")
	if not await _take_errand(0):
		return false
	return await _water_class()


## A destination out of sight of the court. Ask in the journal, then follow the compass through each turn.
func _far(id: String) -> bool:
	await _pause(1.6)
	_sees("past the first chapter")
	await _shot("arrival")
	hit_key(KEY_F4)
	await _pause(0.5)
	hit_key(KEY_ENTER)
	await _pause(1.0)
	_sees("asked in the journal")
	await _shot("asked")
	await _pause(1.0)
	_watch_compass()
	var there := await follow_compass(id)
	await _shot("there")
	hit_key(KEY_E)
	await _pause(1.0)
	await _shot("panel")
	return there and campaign.overlay != null


func _watch_compass() -> void:
	var at: Vector3 = campaign.guide.toward
	while is_instance_valid(campaign.guide) and not campaign.guide.arrived:
		await get_tree().physics_frame
		if not is_instance_valid(campaign.guide):
			return
		if campaign.guide.toward.distance_to(at) > 2.0:
			at = campaign.guide.toward
			await _shot("next_corner")


func _pages() -> bool:
	await _pause(1.6)
	await _shot("arrival")
	hit_key(KEY_F4)
	await _pause(0.4)
	for i in Journal.PAGES.size():
		await _shot("journal_%d" % i)
		hit_key(KEY_RIGHT)
		await _pause(0.2)
	hit_key(KEY_ESCAPE)
	await _pause(0.3)
	return campaign.overlay == null


func _map() -> bool:
	await _pause(1.0)
	hit_key(KEY_M)
	await _pause(1.5)
	await _shot("open")
	for id: String in ["library", "tower_forces", "hall"]:
		for key: Key in _keys_to(id):
			hit_key(key)
			await _pause(0.3)
		await _pause(0.6)
		await _shot("on_" + id)
	hit_key(KEY_ENTER)
	await _pause(0.5)
	var guide := campaign.guide
	_sees("a place chosen on the map")
	var ok: bool = campaign.overlay == null and guide.step.get("place_id", "") == "hall"
	var began := _clock
	while guide.visiting() and _clock - began < 40.0:
		_key(KEY_W, _turn_to(guide.toward + Vector3.UP * 1.35) < 0.6)
		await get_tree().physics_frame
	_key(KEY_W, false)
	_log("walked to the great hall", {"seconds": snappedf(_clock - began, 0.1), "to": str(campaign.scene.player_plan())})
	await _pause(1.0)
	return ok and not guide.visiting()


## The arrow keys that lead over the map to a place.
func _keys_to(id: String) -> Array:
	var m: Control = campaign.overlay
	var from: int = m.sel
	var way := {from: []}
	var open := [from]
	var found := []
	while not open.is_empty() and found.is_empty():
		var at: int = open.pop_front()
		for row: Array in [[KEY_LEFT, Vector2.LEFT], [KEY_RIGHT, Vector2.RIGHT], [KEY_UP, Vector2.UP], [KEY_DOWN, Vector2.DOWN]]:
			m.sel = at
			m._move(row[1])
			if not way.has(m.sel):
				way[m.sel] = way[at] + [row[0]]
				open.append(m.sel)
				if m.items[m.sel].id == id:
					found = way[m.sel]
	m.sel = from
	return found


func _mid() -> bool:
	await _pause(1.6)
	await _shot("arrival")
	await _pause(4.0)
	return await _water_class()


## [E], the giver's line, Enter, the chapter by real play, and home.
func _take_errand(chapter: int) -> bool:
	hit_key(KEY_E)
	await _pause(1.8)
	if not campaign.overlay is Offer:
		return false
	await _shot("offer")
	await _pause(0.6)
	hit_key(KEY_ENTER)
	await frames(4)
	await _pause(0.3)
	_cut(true)
	if not await _settled() or campaign.state != "course":
		return false
	_cut(false)
	await _pause(1.2)
	await _shot("chapter_begins")
	_cut(true)
	if chapter > 0:
		return true
	if brief:
		Save.set_value(Course.BOOK[0], Course.BREAK)
	elif not await _play_first_chapter():
		return false
	hit_key(KEY_ESCAPE)
	for i in 1800:
		if campaign.state == "hub" and not campaign._busy:
			break
		if i % 240 == 239:
			hit_key(KEY_ESCAPE)
		await get_tree().physics_frame
	if campaign.state != "hub":
		_log("not home", {"state": campaign.state})
		return false
	_own()
	_cut(false)
	await _pause(1.4)
	await _shot("home_with_a_check")
	await _pause(3.5)
	_sees("past the first chapter")
	await _shot("the_quiet_mark")
	return true


## The missing page's rooms, with the campaign tests' own hand.
func _play_first_chapter() -> bool:
	var tries := 0
	var previous := 0
	while Course.bookmark(0) < Course.pages(0):
		var expected := Course.bookmark(0)
		while campaign._busy or not campaign.scene is Course or not is_instance_valid(campaign.scene.trial) \
				or campaign.scene.trial.get_instance_id() == previous or campaign.scene._changing:
			await get_tree().physics_frame
		var d: CreatureDirector = campaign.scene.trial
		previous = d.get_instance_id()
		current_beat = expected
		attach(d)
		var start := d.clock
		var n := 0
		while not d.finished:
			await act(d, early.next(expected, d, n, d.clock - start))
			n += 1
		release_controls()
		_log("page", {"page": expected, "won": d.victory})
		tries = 0 if d.victory else tries + 1
		if tries > 3:
			return false
		await frames(20)
		if Course.bookmark(0) < Course.pages(0):
			hit_key(KEY_ENTER)
	return true


func _water_class() -> bool:
	# Water is optional now. Ask for the third class from the journal
	# rather than assuming it interrupts the story after the first book.
	hit_key(KEY_F4)
	await _pause(0.5)
	hit_key(KEY_3)
	await _pause(0.75)
	if not await follow_compass("class_2", "to_liri"):
		return false
	await _shot("liri_waves")
	hit_key(KEY_E)
	await _pause(1.0)
	var g := campaign.overlay as Group
	if g == null:
		return false
	await _shot("class_question")
	hit_key(KEY_1)
	await _pause(0.5)
	await _draw_answer(g)
	await _pause(0.8)
	await _shot("class_done")
	if g.step != Group.Step.DONE:
		return false
	hit_key(KEY_ENTER)
	await _pause(1.6)
	await _shot("the_compass_moves_on")
	if not await follow_compass("chapter_1"):
		return false
	if not await _take_errand(1):
		return false
	return Path.next().id == "chapter_1"


## The glyph on the slate, a mouse move at a time.
func _draw_answer(g: Group) -> void:
	var pen := g.slate
	var offset := Vector2(340, 220)
	var path: PackedVector2Array = Transform2D(0.0, offset) * pen._path
	var end := path[-1]
	_pen(path[0], true, true)
	for i in 18:
		path.append(end.lerp(pen._arrow + offset, (i + 1) / 18.0))
	for i in range(1, path.size()):
		pen._origin = pen._clock() - minf(i / 160.0, 1.0) * 1.49 - maxf(0.0, i - 160.0) * 0.22 / 18.0
		_pen(path[i], false, true)
		if i % 2 == 0:
			await get_tree().physics_frame
	_pen(path[-1], true, false)


func _pen(at: Vector2, press: bool, down: bool) -> void:
	if press:
		var b := InputEventMouseButton.new()
		b.button_index = MOUSE_BUTTON_LEFT
		b.pressed = down
		b.position = at
		get_viewport().push_input(b)
		return
	var m := InputEventMouseMotion.new()
	m.position = at
	m.button_mask = MOUSE_BUTTON_MASK_LEFT
	get_viewport().push_input(m)
