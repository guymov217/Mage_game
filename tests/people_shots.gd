extends Node
## Rendered probe in an isolated academy. No production save or desktop input.
const Offer := preload("res://scripts/ordan/hub/quest_offer.gd")
const Page := preload("res://scripts/ordan/hub/story_glyph_panel.gd")
const Story := preload("res://scripts/ordan/hub/story_glyphs.gd")
const Route := preload("res://scripts/ordan/hub/academy_path.gd")
const Course := preload("res://scripts/ordan/hub/academy_course.gd")
const Journal := preload("res://scripts/ordan/hub/academy_journal.gd")
const Teacher := preload("res://scripts/ordan/hub/study_group.gd")
const SkyTutor := preload("res://scripts/ordan/hub/sky_tutor.gd")
var _out := ""
var _images := 0
var _session: AcademySession
var _hub: AcademyHub


func _ready() -> void:
	_out = OS.get_environment("ORDAN_STORY_SHOTS").replace("\\", "/")
	if not Save._scratch or not OS.get_cmdline_user_args().has("--probe") or DisplayServer.get_name() == "headless":
		_fail("requires a rendered probe with a throwaway profile")
		return
	if not _out.is_absolute_path() or _out.contains("://") or DirAccess.make_dir_recursive_absolute(_out)!=OK:
		_fail("requires an absolute ORDAN_STORY_SHOTS folder")
		return
	get_viewport().scaling_3d_scale = 0.85
	get_viewport().positional_shadow_atlas_size = 1024
	Save.set_value("first_lesson_done",true)
	Save.set_value("settings",{"arrive":"court","camera_motion":"reduced","guidance":true})
	call_deferred("_start")


func _fail(reason: String) -> void:
	printerr("PEOPLE_SHOTS FAILED ",reason)
	get_tree().quit(1)


func _shot(label: String) -> bool:
	var file := _out.path_join(label+".png")
	if FileAccess.file_exists(file):
		_fail("refusing to overwrite "+file)
		return false
	for i in 3:
		await RenderingServer.frame_post_draw
	if _hub.magister == null or not _hub.magister.current or get_viewport().disable_3d:
		_fail("the player's academy camera must be live")
		return false
	if _session.overlay!=null and (_session.ui.shown_count()!=1 or _hub.magister.overlay.visible):
		_fail("unexpected overlapping hub UI "+label+" "+str(_session.ui.shown_count()))
		return false
	var image := get_viewport().get_texture().get_image()
	if image == null or image.is_empty() or image.save_png(file)!=OK:
		_fail("capture failed "+file)
		return false
	_images += 1
	print("PEOPLE_SHOT ",label," ",image.get_size()," ",file)
	return true


func _key(code: Key) -> void:
	for down: bool in [true,false]:
		var ev := InputEventKey.new()
		ev.keycode = code
		ev.physical_keycode = code
		ev.pressed = down
		get_viewport().push_input(ev,true)
	for i in 3:
		await get_tree().process_frame


func _look(spot: HubSpot) -> bool:
	for i in 14:
		var d := spot.global_position - _hub.magister.global_position
		_hub.magister.yaw = atan2(d.x,d.z)
		_hub.magister.pitch = clampf(atan2(d.y,Vector2(d.x,d.z).length()),-0.45,0.28)
		_hub.magister.place(0.0)
		await get_tree().process_frame
	print("PEOPLE_LOOK ",spot.who," at ",_hub.player_plan()," focused ",_session.focus==spot," prompt ",spot.verb)
	if _session.focus!=spot or _hub.pick_spot()!=spot or _hub.queued!="" or _session.overlay!=null:
		_fail("did not acquire real prompt for "+spot.who)
		return false
	return true


func _place(spot: HubSpot, offset: Vector3) -> bool:
	# Reposition the player between independent examples, never a pupil or a camera.
	_hub.wizard.f.teleport(spot.global_position.slide(Vector3.UP)+offset,true)
	for i in 16:
		await get_tree().physics_frame
	return await _look(spot)


func _talk(spot: HubSpot, kind: Script, label: String, chapter := -1) -> bool:
	if _session.focus!=spot or not spot.enabled:
		_fail("no use prompt at "+spot.who)
		return false
	await _key(KEY_E)
	var panel: Node = _session.overlay
	if not is_instance_valid(panel) or panel.get_script()!=kind or get_tree().paused:
		_fail("unexpected conversation at "+spot.who)
		return false
	if chapter>=0:
		var offer := panel as Offer
		if offer.step.chapter!=chapter or offer.step.who!=spot.who or offer.buttons.size()!=2 \
				or not offer.buttons.has(1) or not offer.buttons.has(3):
			_fail("expected only Start and Back for "+spot.who)
			return false
		await _key(KEY_1)
		await _key(KEY_G)
		if _session.overlay!=panel or offer.leaving:
			_fail("old alternate action still active")
			return false
	elif panel is Teacher and (panel as Teacher).station!=1:
		_fail("wrong teacher")
		return false
	if not await _shot(label):
		return false
	await _key(KEY_ESCAPE)
	if _session.overlay!=null or _session.state!="hub" or _hub.caster.drawing:
		_fail("did not return from "+label)
		return false
	return true


func _profile(chapter: int, progress: int, seals: int) -> void:
	# Model a later visit. Changes only affect Save's private --probe profile.
	for i in chapter:
		Save.set_value(Course.BOOK[i],Course.pages(i))
	Save.set_value(Course.BOOK[chapter],progress)
	var beat := int(Course.STARTS[chapter])+progress
	Save.set_value(Course.KEY,Course.route()[int(Course.ROOMS[beat])])
	Save.set_value("study_seals_v1",seals)
	_hub.get_node("evening_classes").call("set_story_stage",Course.hub_stage())
	_session.show_guidance()
	print("PEOPLE_PROFILE ",Course.resume_chapter()," ",Course.bookmark(chapter)," ",_session.guide.errand.get("id",""))


func _press(_panel: Control, point: Vector2, down: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = down
	ev.position = point
	get_viewport().push_input(ev,true)


func _stroke(panel: Page, school: String, capture := "") -> bool:
	# Raw school path, independent of the displayed, resampled stencil.
	var pts := GlyphBank.canonical_path(Grammar.school(school).symbol)
	if pts.size() < 8:
		_fail("missing example "+school)
		return false
	var bounds := Rect2(pts[0],Vector2.ZERO)
	for p in pts:
		bounds = bounds.expand(p)
	var transform := panel.get_global_transform_with_canvas()
	for i in pts.size():
		var wobble := 0.009 * Vector2(sin(0.73*i),cos(0.41*i))
		var local := Page.CENTRE + (pts[i]-bounds.get_center()+wobble)*Page.SPAN
		pts[i] = transform * (panel.corner + local*panel.scale_ui)
	_press(panel,pts[0],true)
	for i in range(1,pts.size()):
		var ev := InputEventMouseMotion.new()
		ev.button_mask = MOUSE_BUTTON_MASK_LEFT
		ev.position = pts[i]
		ev.relative = pts[i]-pts[i-1]
		get_viewport().push_input(ev,true)
		if not capture.is_empty() and i == floori(pts.size()*0.79):
			if not panel.drawing or panel.stroke.size()<8:
				_fail("drawing lost the pen")
				return false
			if not await _shot(capture):
				return false
	_press(panel,pts[-1],false)
	print("STORY_STROKE ",school," samples ",panel.stroke.size()," passed ",panel.passed," retry ",panel.retry)
	return true


func _start() -> void:
	_session = AcademySession.start(self,false,"hub")
	_hub = _session.scene as AcademyHub
	if _hub==null or not _hub.visuals or not _hub.has_node("evening_classes"):
		_fail("expected the populated academy")
		return
	_hub.caster.frame_clock = true
	_hub.magister.frame_clock = true
	for i in 20:
		await get_tree().physics_frame
	# The same player path used by test_living_classes, starting at the actual spawn.
	_hub.walk_path([Vector2(0,0),Vector2(3.9,5.1)])
	for i in 840:
		if not _hub.walking():
			break
		await get_tree().physics_frame
	if _hub.walking():
		_fail("could not walk to Nera")
		return
	var nera: HubSpot = _hub.study_spots[0]
	if not await _look(nera):
		return
	if not await _shot("01_nera_approach"):
		return
	if not await _talk(nera,Offer,"02_nera_offer",0):
		return
	var tavi: HubSpot = _hub.study_spots[1]
	if not await _place(tavi,Vector3(0.12,0.0,2.2)):
		return
	if not await _talk(tavi,Teacher,"03_tavi_class"):
		return
	var lio: HubSpot = _hub.astronomy_spot
	if not await _place(lio,Vector3(-2.05,0.0,0.45)):
		return
	if not await _talk(lio,SkyTutor,"04_lio_tutor"):
		return
	_profile(2,0,12)
	if not await _look(lio):
		return
	if not await _talk(lio,Offer,"05_lio_offer",2):
		return
	# Page three of the final chapter offers Chaos without forging a discovery.
	_profile(7,2,15)
	await _key(KEY_F4)
	await _key(KEY_RIGHT)
	var journal := _session.overlay as Journal
	if journal==null or journal.page!=Journal.Page.STORY or journal.chapter!=7 or not journal.buttons.has(49):
		_fail("expected final chapter in journal")
		return
	if not await _shot("06_journal"):
		return
	await _key(KEY_J)
	var page := _session.overlay as Page
	if page==null or page.school!="chaos" or Story.known().has("chaos"):
		_fail("expected a new Chaos lesson via J")
		return
	if not await _shot("07_chaos"):
		return
	if not await _stroke(page,"chaos","08_chaos_drawing"):
		return
	if not page.passed or page.retry or not Story.known().has("chaos"):
		_fail("Chaos was not learned")
		return
	if not await _shot("09_chaos_learned"):
		return
	await _key(KEY_ENTER)
	journal = _session.overlay as Journal
	if journal==null or journal.page!=Journal.Page.STORY or journal.chapter!=7 or Course.bookmark(7)!=2 or _images!=9:
		_fail("lesson must return to the same journal without advancing")
		return
	print("PEOPLE_SHOTS OK ",_images)
	get_tree().quit(0)
