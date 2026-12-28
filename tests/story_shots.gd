extends Node
## Rendered, 2D only. Use a fresh absolute ORDAN_STORY_SHOTS and -- --probe story_shots.
const Offer := preload("res://scripts/ordan/hub/quest_offer.gd")
const Page := preload("res://scripts/ordan/hub/story_glyph_panel.gd")
const Story := preload("res://scripts/ordan/hub/story_glyphs.gd")
const Route := preload("res://scripts/ordan/hub/academy_path.gd")
var _out := ""
var _images := 0
var _actions := []
var _learned := []


func _ready() -> void:
	_out = OS.get_environment("ORDAN_STORY_SHOTS").replace("\\", "/")
	if not Save._scratch or not OS.get_cmdline_user_args().has("--probe") or DisplayServer.get_name() == "headless":
		_fail("needs a rendered probe on a scratch save")
		return
	if not _out.is_absolute_path() or _out.contains("://") or DirAccess.make_dir_recursive_absolute(_out) != OK:
		_fail("needs a writable absolute output directory")
		return
	get_viewport().disable_3d = true
	RenderingServer.set_default_clear_color(Color("10192a"))
	Save.set_value("settings", {"camera_motion":"reduced", "swap_buttons":false})
	call_deferred("_start")


func _fail(reason: String) -> void:
	printerr("STORY_SHOTS FAILED ",reason)
	get_tree().quit(1)


func _shot(label: String) -> bool:
	var path := _out.path_join(label+".png")
	if FileAccess.file_exists(path):
		_fail("refusing to replace "+path)
		return false
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	if image == null or image.is_empty() or image.save_png(path) != OK:
		_fail("capture failed "+path)
		return false
	_images += 1
	print("STORY_SHOT ",label," ",image.get_size()," ",path)
	return true


func _press(panel: Control, point: Vector2, down: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = down
	ev.position = point
	panel.call("handle_input",ev)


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
		panel.handle_input(ev)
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
	var giver := Offer.new()
	add_child(giver)
	giver.finished.connect(func(action: String, chapter: int): _actions.append([action,chapter]))
	giver.setup(Route.find("chapter_0"))
	if not await _shot("01_offer"):
		return
	var at := giver.get_global_transform_with_canvas() * (giver.corner + Offer.LEARN.get_center()*giver.scale_ui)
	if giver.offered_school() != "fire" or giver.hit(at) != 4 or not _actions.is_empty():
		_fail("expected optional Fire button")
		return
	_press(giver,at,true)
	_press(giver,at,false)
	if _actions != [["story_glyph",0]]:
		_fail("unexpected offer result "+str(_actions))
		return
	giver.free()
	for school: String in ["fire","chaos"]:
		var panel := Page.new()
		add_child(panel)
		panel.learned.connect(func(id: String): _learned.append(id))
		if school == "fire":
			panel.setup(int(_actions[0][1]))
		else:
			# Review a later example directly. Do not advance any story bookmark.
			panel.setup(7,school)
		if panel.school != school or panel.leaving:
			_fail("unexpected page "+panel.school)
			return
		if not await _shot("02_fire" if school=="fire" else "05_chaos"):
			return
		if school=="fire":
			if not await _stroke(panel,"water"):
				return
			if not panel.retry or panel.passed or not _learned.is_empty() or Story.known().has("fire"):
				_fail("wrong symbol did not request a retry")
				return
			if not await _shot("03_fire_retry"):
				return
		if not await _stroke(panel,school,"06_chaos_drawing" if school=="chaos" else ""):
			return
		if not panel.passed or panel.retry or panel.drawing or _learned.count(school)!=1 or not Story.known().has(school):
			_fail("missing accepted stroke "+school)
			return
		if not await _shot("04_fire_learned" if school=="fire" else "07_chaos_learned"):
			return
		panel.free()
	if _images!=7 or _learned!=["fire","chaos"] or Route.Course.bookmark(0)!=0 or Route.Course.bookmark(7)!=0:
		_fail("unexpected notebook or chapter state")
		return
	print("STORY_SHOTS OK ",_images," ",_learned)
	get_tree().quit(0)
