extends Node3D
## The academy hub's probe (main.gd -- --probe academy_hub; docs/style/hud_hub.md part B). Deterministic: seeded, the
## caster on the physics clock, fixed fps.
##   SHOT_DIR=dir   stills: hub_overview (the academy from above the south-west, the night look), hub_entrance (the
##                  player's own magister view at the spawn: the great hall's open doors the brightest warm area),
##                  hub_great_hall (inside: the duel arch, the daises, the seeing pool, the board); quits after them
##   MOVIE=walk     the player's view (the session: the real UI) from the spawn along the brass line at the hub stride into
##                  the great hall, onto the Duel dais: the cups light, the bell, the grille lifts, "[F] Enter the duel",
##                  the F key (a real key event) enters the duel; quits at 15 s
##   MOVIE=repair   in the practice yard: the player locks on a straw dummy and draws a stroke (the real caster, the
##                  recognizer): the stand-in bolt breaks it; the six quiet seconds run four times as fast (marked x4 on
##                  the frame), then the academy repairs it piece by piece; quits at 8 s
##   FRAMES_DIR=dir SEG_FROM=s SEG_TO=s   instead of --write-movie: the frames from SEG_FROM to SEG_TO (video seconds) saved
##                  as JPEGs named by frame number (the 3D is not drawn before SEG_FROM, so a long video renders in short
##                  runs that each replay the same deterministic world up to their start)
## Prints LOG lines and DONE.

var mode := OS.get_environment("MOVIE")
var shot_dir := OS.get_environment("SHOT_DIR")
var t := 0.0
var done := {}
var hub: AcademyHub
var session: AcademySession
var cam: Camera3D
var caption: Label
var dummy_rec: HubRepair.Rec
var stroke: Stroke
var stroke_t0 := -1.0
var stroke_i := 0
var _frames := 0
var frames_dir := OS.get_environment("FRAMES_DIR")
var seg_from := float(OS.get_environment("SEG_FROM")) if OS.get_environment("SEG_FROM") != "" else 0.0
var seg_to := float(OS.get_environment("SEG_TO")) if OS.get_environment("SEG_TO") != "" else INF

const WALK_END_S := 15.0
const REPAIR_END_S := 8.0
const FAST := 4.0
const VIDEO_FPS := 30.0          # the render's --fixed-fps


func _ready() -> void:
	seed(11)
	if OS.get_environment("MEMLOG") == "1":
		var fa := FileAccess.open("/proc/self/status", FileAccess.READ)
		for ln in fa.get_as_text().split("\n"):
			if ln.begins_with("VmRSS"):
				print("MEM ready-start ", ln)
	# Lean on memory (the render machine is shared): smaller shadow atlases than the defaults.
	get_viewport().positional_shadow_atlas_size = 2048
	RenderingServer.directional_shadow_atlas_set_size(2048, true)
	if mode == "walk":
		session = AcademySession.start(self, false)
		hub = session.scene as AcademyHub
		hub.caster.frame_clock = true
	elif mode == "repair":
		hub = AcademyHub.open(self, false, "yard")
		hub.caster.frame_clock = true
		hub.caster.capture_mouse = false
		for r: HubRepair.Rec in hub.repair.recs:
			if r.model == "hub_dummy" and Vector2(r.b.global_position.x, -r.b.global_position.z).distance_to(Vector2(-22.5, -11.0)) < 0.5:
				dummy_rec = r
		var synth := StrokeSynth.new(7)
		stroke = synth.draw({"symbol": "M", "ending": "bolt", "size": 0.26, "speed": 1.5, "noise": 0.6, "screen": Vector2(1600, 900)})
	else:
		hub = AcademyHub.open(self, false, "court")
		hub.caster.capture_mouse = false
		cam = Camera3D.new()
		add_child(cam)


func _physics_process(dt: float) -> void:
	t += dt
	if mode == "walk":
		_walk()
	elif mode == "repair":
		_repair(dt)
	else:
		_stills()


# ================================================================================================ stills

func _pose(eye: Vector3, look: Vector3, fov: float) -> void:
	cam.current = true
	cam.global_position = eye
	cam.look_at(look)
	cam.fov = fov


func _stills() -> void:
	if shot_dir == "":
		if t > 1.0:
			print("DONE (no SHOT_DIR)")
			get_tree().quit(0)
		return
	# The magister view first (the camera has settled behind the wizard), then the free views.
	_still("hub_entrance", 2.1, func() -> void: hub.magister.current = true)
	_still("hub_overview", 2.4, func() -> void: _pose(HubKit.at(-34.0, -40.0, 46.0), HubKit.at(-2.0, 26.0, 0.0), 50.0))
	_still("hub_great_hall", 2.7, func() -> void: _pose(HubKit.at(7.5, 27.6, 4.6), HubKit.at(-2.5, 47.0, 2.2), 62.0))
	_still("hub_court", 3.0, func() -> void: _pose(HubKit.at(-9.5, -1.0, 2.4), HubKit.at(4.0, 18.0, 3.5), 64.0))
	_still("hub_yard", 3.3, func() -> void: _pose(HubKit.at(-16.4, -13.0, 2.6), HubKit.at(-30.0, -15.5, 0.8), 64.0))
	if t > 3.5:
		print("DONE stills")
		get_tree().quit(0)


func _still(nm: String, at_t: float, pose: Callable) -> void:
	if done.has(nm):
		return
	if t >= at_t - 0.2 and not done.has(nm + "_pose"):
		done[nm + "_pose"] = true
		pose.call()
	if t >= at_t:
		done[nm] = true
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		if img == null:
			print("NO IMAGE ", nm)
			return
		img.save_png(shot_dir.path_join(nm + ".png"))
		print("SAVED ", nm)


# ================================================================================================ the walk to the duel

func _key(k: Key, down: bool) -> void:
	var ev := InputEventKey.new()
	ev.keycode = k
	ev.physical_keycode = k
	ev.pressed = down
	Input.parse_input_event(ev)


func _walk() -> void:
	if session.scene != hub:
		# Entered the duel: the courtyard under the fade.
		if not done.has("duel"):
			done["duel"] = true
			print("LOG %.2f the duel opened (the Duelling Courtyard)" % t)
	elif not done.has("go") and t >= 0.25:
		done["go"] = true
		hub.walk_path(AcademyHub.PATH_TO_DAIS, 0.5)
	elif done.has("go") and not hub.walking() and not done.has("on_dais"):
		done["on_dais"] = true
		print("LOG %.2f on the Duel dais (queued: %s)" % [t, hub.queued])
		# Turn to face the arch (the mouse), as a player would.
		var d := HubKit.at(0, 48.0, 1.0) - hub.player_pos()
		hub.magister.yaw = atan2(d.x, d.z)
	if hub != null and is_instance_valid(hub) and hub.found and not done.has("found"):
		done["found"] = true
		print("LOG %.2f the duel is found: the bell, the grille lifts" % t)
	if done.has("found") and not done.has("press") and session.focus != null and session.focus.verb == "Enter the duel" and t >= float(done.get("found_t", 0.0)):
		if not done.has("found_t"):
			done["found_t"] = t + 0.6
		elif t >= float(done["found_t"]):
			done["press"] = true
			print("LOG %.2f [F] Enter the duel" % t)
			_key(KEY_F, true)
			_key(KEY_F, false)
	if t >= WALK_END_S:
		print("DONE walk queued=%s found=%s in_hub=%s" % [hub.queued if is_instance_valid(hub) else "-", done.has("found"), session.in_hub])
		get_tree().quit(0)


# ================================================================================================ the yard: break and repair

func _repair(dt: float) -> void:
	# Aim: the camera onto the dummy's chest (the mouse).
	if t < 0.6 and dummy_rec != null:
		var p := dummy_rec.b.global_position + Vector3(0, 1.15, 0)
		var d := p - hub.magister.global_position
		hub.magister.yaw = atan2(d.x, d.z)
		hub.magister.pitch = atan2(d.y, Vector2(d.x, d.z).length())
	# Draw the stroke with the real caster: lock, the pen along the synthetic M and its flick, release.
	if t >= 0.6 and stroke_t0 < 0.0:
		stroke_t0 = t
		hub.caster.begin(Stroke.Hand.RIGHT)
		print("LOG %.2f lock at %s" % [t, hub.caster.lock_point])
	if stroke_t0 >= 0.0 and hub.caster.drawing:
		var st := t - stroke_t0
		var off := hub.caster.stroke.crosshair - stroke.points[0]
		while stroke_i < stroke.points.size() and stroke.times[stroke_i] <= st:
			hub.caster.pen_to(stroke.points[stroke_i] + off)
			stroke_i += 1
		if stroke_i >= stroke.points.size() and st >= stroke.released_at:
			hub.caster.release()
			print("LOG %.2f released (%d samples)" % [t, stroke.points.size()])
	# A stroke that did not read: the bolt by hand (the recognizer is not this probe's subject).
	if t >= 2.4 and not done.has("fallback") and not done.has("broke") and dummy_rec != null and not dummy_rec.hurt:
		done["fallback"] = true
		print("LOG %.2f the stroke did not cast: the stand-in bolt by hand" % t)
		hub.practice_bolt(dummy_rec.b.global_position + Vector3(0, 1.1, 0))
	if dummy_rec != null and dummy_rec.hurt and not done.has("broke") and (not is_instance_valid(dummy_rec.b) or dummy_rec.b.broken):
		done["broke"] = t
		print("LOG %.2f the dummy broke" % t)
	# The quiet wait, four times as fast (marked on the frame).
	if done.has("broke") and not done.has("fast") and t >= float(done["broke"]) + 1.3:
		done["fast"] = true
		Engine.time_scale = FAST
		_caption("x4")
	if done.has("fast") and not done.has("slow") and hub.repair.repairing() > 0:
		done["slow"] = true
		Engine.time_scale = 1.0
		_caption("")
		print("LOG %.2f the repair starts" % t)
	if done.has("slow") and not done.has("whole") and hub.repair.repairing() == 0:
		done["whole"] = true
		print("LOG %.2f whole again (repairs done %d)" % [t, hub.repair.done_count])
	if _video_t() >= REPAIR_END_S:
		Engine.time_scale = 1.0
		print("DONE repair broke=%s whole=%s" % [done.has("broke"), done.has("whole")])
		get_tree().quit(0)


## The video's own clock (frames drawn at the render's --fixed-fps): the sped-up wait is shorter on film than in the world.
func _video_t() -> float:
	return float(_frames) / VIDEO_FPS


func _process(_dt: float) -> void:
	_frames += 1
	if OS.get_environment("MEMLOG") == "1" and _frames % 5 == 1:
		var rss := ""
		var fa := FileAccess.open("/proc/self/status", FileAccess.READ)
		if fa != null:
			for ln in fa.get_as_text().split("\n"):
				if ln.begins_with("VmRSS") or ln.begins_with("VmHWM"):
					rss += ln.replace("\t", " ").replace("  ", "") + " "
		print(rss)
		print("MEM f%d static=%dMB pipelines mesh=%d surface=%d draw=%d spec=%d" % [_frames, OS.get_static_memory_usage() / 1000000,
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_MESH),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SURFACE),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SPECIALIZATION)])
	if frames_dir == "":
		return
	var vt := _video_t()
	get_viewport().disable_3d = vt < seg_from - 0.25
	if vt >= seg_to:
		print("DONE segment %.2f..%.2f" % [seg_from, seg_to])
		get_tree().quit(0)
		return
	if vt >= seg_from:
		var n := _frames
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		if img != null:
			img.save_jpg(frames_dir.path_join("f_%05d.jpg" % n), 0.93)


func _caption(text: String) -> void:
	if caption == null:
		var layer := CanvasLayer.new()
		layer.layer = 30
		add_child(layer)
		caption = Label.new()
		caption.add_theme_font_size_override("font_size", 30)
		caption.add_theme_color_override("font_color", Color(1, 1, 1, 0.85))
		caption.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
		caption.add_theme_constant_override("outline_size", 6)
		caption.position = Vector2(36, 28)
		layer.add_child(caption)
	caption.text = text
