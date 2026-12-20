extends "res://tests/vfx_lab.gd"
## The NOVA lab (main.gd -- --probe vfx_nova; bible 4.6, 8.2): the caster stands in the middle of a ring of targets - a
## dummy wizard (the real body: the wave strikes it through HitQueue into Wrecksmith's flesh and bones), a stone pillar
## and a wood screen, all inside the medium radius - and casts each MVP school's Nova (the wave) and then its aura.
##   VFX_SCENE=matrix  per school, stills from the capture viewport: start (just after N), expand (the front at 55% of its
##                     radius), hit (the first strike), fade (the front dying, the aftermath), aura (the idle on the robe):
##                     nova_<school>_<beat>.png in SHOT_DIR, and NAMES / COST lines for the sheet (tools/vfx_nova_sheet.py)
##   VFX_SCENE=video   the window under --write-movie: per school the wave seen high from three-quarters, then its aura
##                     close; a caption with the spell's game name (Grammar.spell_name); CUT markers for the edit
## Captions are lab text for the team (never shown to a player): the names come from the game's own name builder.

const NOVA := "vfx.lab.nova"

var cap_vp: SubViewport = null
var cap_cam: Camera3D = null
var video := false
var moments: Array = []
var mi := -1
var ms := {}
var _nb: Dictionary = {}
var centre := Vector3.ZERO
var caption: Label = null
var sub: Label = null
var costs := {}


func _ready() -> void:
	super._ready()
	process_priority = 60
	_nb = VfxData.dict(NOVA)
	video = scene == "video"
	centre = Vector3(0.0, 0.0, float(_st.caster_z))   # (where the lab stands its caster; a Wizard node stays at the origin, its body is placed)
	# (the Bolt lab's targets 12 m away are moved round the caster; the Ward panel is not in this lab)
	ward.visible = false
	ward.position = Vector3(0, -50, 0)
	_clear_stage()
	for sc: String in VfxData.arr("vfx.mvp_schools"):
		moments.append({"school": sc, "kind": "wave"})
		moments.append({"school": sc, "kind": "aura"})
	var only := OS.get_environment("ONLY")
	if only != "":
		moments = moments.filter(func(m: Dictionary) -> bool: return only.split(",").has(String(m.school)))
	if video:
		_make_captions()
	else:
		_make_capture()
		get_viewport().disable_3d = true
	for sc: String in VfxData.arr("vfx.mvp_schools"):
		print("NAME %s %s" % [sc, spell_title(sc)])
	print("VFX NOVA scene=%s moments=%d" % [scene, moments.size()])


## The spell's name as the game writes it (school adjective + the ending's noun, medium size).
static func spell_title(sc: String) -> String:
	return Grammar.spell_name(sc, "", "nova", false, "", RecognitionResult.Size.MEDIUM)


func _make_capture() -> void:
	cap_vp = SubViewport.new()
	cap_vp.name = "Capture"
	var px: Array = _nb.cap_px
	cap_vp.size = Vector2i(int(px[0]), int(px[1]))
	cap_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	cap_vp.msaa_3d = Viewport.MSAA_DISABLED   # (the machine is short of memory: a lean capture)
	cap_vp.positional_shadow_atlas_size = 512
	add_child(cap_vp)
	cap_cam = Camera3D.new()
	cap_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cap_vp.add_child(cap_cam)
	cap_cam.current = true
	director.camera = cap_cam


func _make_captions() -> void:
	var cl := CanvasLayer.new()
	add_child(cl)
	var scale_k := minf(1.0, get_viewport().get_visible_rect().size.x / float(_nb.video.cap_px[0]))
	caption = Label.new()
	caption.position = Vector2(48, 36) * scale_k
	caption.add_theme_font_size_override("font_size", roundi(46 * scale_k))
	caption.add_theme_color_override("font_color", Color(0.96, 0.93, 0.85))
	caption.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	caption.add_theme_constant_override("outline_size", 10)
	cl.add_child(caption)
	sub = Label.new()
	sub.position = Vector2(50, 98) * scale_k
	sub.add_theme_font_size_override("font_size", roundi(26 * scale_k))
	sub.add_theme_color_override("font_color", Color(0.75, 0.78, 0.85))
	sub.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	sub.add_theme_constant_override("outline_size", 8)
	cl.add_child(sub)


# ------------------------------------------------------------------------------------------------ the stage

func _at(key: String) -> Vector3:
	var p: Array = _nb[key]
	return centre + Vector3(float(p[0]), 0.0, float(p[1]))


func _clear_stage() -> void:
	# (taken away one frame, put back on a later one: the renderer must unpair the old lights first)
	for b: Variant in [stone, wood]:   # (untyped: a prop the wave broke is already freed, and a typed array refuses it)
		if is_instance_valid(b):
			(b as Node).queue_free()
	stone = null
	wood = null
	if dummy != null and is_instance_valid(dummy):
		if Combat.current != null:
			Combat.current.fighters.erase(dummy.f)
		dummy.queue_free()
	dummy = null


func _reset_props() -> void:
	var sp := _at("stone")
	stone = Breakable.make(self, "sp_wall_stone", "stone", sp, 0.0, Courtyard._box(Vector3(0.6, 2.4, 0.45)), Vector3(0, 1.2, 0), [], {}, not headless)
	var wp := _at("wood")
	# (the screen turned square to the caster: the front meets it flat)
	wood = Breakable.make(self, "ac_wood_screen", "wood", wp, atan2(centre.x - wp.x, centre.z - wp.z), Courtyard._box(Vector3(2.4, 1.82, 0.16)), Vector3(0, 0.91, 0), [], {}, not headless)


func _respawn_dummy() -> void:
	dummy = Wizard.spawn(self, _at("dummy"), centre, Color.hex(Tuning.i("look.robe_b_hex") << 8 | 0xff), 1, "ice", "Dummy", "scholar")


func _targets() -> Array:
	var out := []
	if dummy != null and is_instance_valid(dummy):
		var tp := dummy.f.torso.global_position if dummy.f != null and dummy.f.torso != null else _at("dummy")
		out.append({"name": "body", "pos": Vector3(tp.x, 0.0, tp.z), "radius": 0.22, "surface": "body"})
	if is_instance_valid(stone):
		out.append({"name": "stone", "pos": _at("stone"), "radius": 0.28, "surface": "stone"})
	if is_instance_valid(wood):
		# (the screen faces the caster: the front meets its near face)
		out.append({"name": "wood", "pos": _at("wood"), "radius": 0.08, "surface": "wood"})
	return out


func play_nova(sc: String, aura_ := false) -> NovaFx:
	var to := caster.tip() + Vector3(0, -0.4, -1.0)
	caster.aim_point = to
	return NovaFx.play(director, {"school": sc, "size": int(_nb.size), "charge": float(_nb.charge), "from": caster.tip(), "to": to,
		"origin": centre, "tip": caster.tip, "view": "caster", "aura": aura_, "wizard": caster, "targets": [] if aura_ else _targets(),
		"on_hit": func(fx: NovaFx, tg: Dictionary, at: Vector3, n: Vector3, J: float) -> void: _struck(fx, String(tg.name), at, n, J)})


# ------------------------------------------------------------------------------------------------ the run

func _process(dt: float) -> void:
	t += dt
	_frames += 1
	_report()
	if _capturing or t < WARMUP_S:
		return
	if mi < 0 or _over():
		if mi >= 0:
			_end_moment()
		mi += 1
		if mi >= moments.size():
			_done()
			return
		_begin(moments[mi])
		return
	var m: Dictionary = moments[mi]
	if int(ms.get("spawn_in", 0)) > 0:
		ms.spawn_in = int(ms.spawn_in) - 1
		if int(ms.spawn_in) == 0:
			_respawn_dummy()
			_reset_props()
			ms.t0 = t
		return
	if not bool(ms.played):
		if t - float(ms.t0) >= float(ms.settle):
			ms.played = true
			ms.fx = play_nova(String(m.school), String(m.kind) == "aura")
			ms.t_play = t
			if video and String(m.kind) == "wave":
				print("CUT in frame %d (%s)" % [_frames - int(float((_nb.video as Dictionary).pre_s) * 30.0), m.school])
		return
	_pose(m)
	if video:
		return
	var fx: NovaFx = ms.fx if is_instance_valid(ms.fx) else null
	if fx == null:
		return
	for c: Dictionary in ms.caps:
		if bool(c.get("done", false)):
			continue
		if _cap_due(fx, c):
			c.done = true
			_shoot("nova_%s_%s" % [m.school, c.tile])
		break


func _begin(m: Dictionary) -> void:
	var cp: Dictionary = _nb.caps
	ms = {"t0": t, "played": false, "fx": null, "settle": 0.0, "t_play": 0.0}
	_clear_stage()
	if String(m.kind) == "wave":
		ms.spawn_in = 3
		ms.settle = float(_nb.settle_s)
		ms.caps = [{"tile": "start", "a": int(cp.start)}, {"tile": "expand", "a": int(NovaRing.end_frame(NovaRing.radius_of(int(_nb.size))) * float(cp.expand))},
			{"tile": "hit", "hit": int(cp.hit_after)}, {"tile": "fade", "a": int(NovaRing.end_frame(NovaRing.radius_of(int(_nb.size)))) + int(cp.fade_after)}]
	else:
		ms.caps = [{"tile": "aura", "a": int(cp.aura_after)}]
	if video:
		caption.text = spell_title(String(m.school))
		sub.text = "Nova: the wave (8 m/s, medium)" if String(m.kind) == "wave" else "Nova held: the aura on the robe"
		director.feel.attach_camera(cam)
	_pose(m)   # frame the pre-roll as well, including the cut back from a close-up
	print("MOMENT %s %s at %.2f s frame %d" % [m.school, m.kind, t, _frames])


func _cap_due(fx: NovaFx, c: Dictionary) -> bool:
	if fx.f < fx.fire_f:
		return false
	var a := fx.f - fx.fire_f
	if c.has("hit"):
		if fx.hits.is_empty():
			return a > int(NovaRing.end_frame(fx.r_max)) + 4
		return fx.f >= int((fx.hits[0] as Dictionary).f) + int(c.hit)
	return a >= int(c.a)


func _over() -> bool:
	var m: Dictionary = moments[mi]
	if not bool(ms.played):
		return false
	var fx: NovaFx = ms.fx if is_instance_valid(ms.fx) else null
	if fx != null and not fx.done and fx.f > fx.fire_f:
		var c: Dictionary = costs.get(m.school, {})
		var key := "aura" if String(m.kind) == "aura" else "wave"
		c[key] = [maxi(int((c.get(key, [0, 0, 0, 0]) as Array)[0]), fx.peak_voxels), maxi(int((c.get(key, [0, 0, 0, 0]) as Array)[1]), fx.peak_draws),
			maxi(int((c.get(key, [0, 0, 0, 0]) as Array)[2]), fx.peak_shape), maxi(int((c.get(key, [0, 0, 0, 0]) as Array)[3]), fx.build_us)]
		costs[m.school] = c
	var vd: Dictionary = _nb.video
	if video:
		var span := float(vd.nova_s) if String(m.kind) == "wave" else float(vd.aura_s)
		return t - float(ms.t_play) >= span
	for c: Dictionary in ms.caps:
		if not bool(c.get("done", false)):
			return fx == null and t - float(ms.t_play) > 6.0
	return true


func _end_moment() -> void:
	var m: Dictionary = moments[mi]
	if video and String(m.kind) == "aura":
		print("CUT out frame %d (%s)" % [_frames, m.school])
	var fx: NovaFx = ms.fx if is_instance_valid(ms.fx) else null
	if fx != null and not fx.done:
		fx.finish_now()


func _pose(m: Dictionary) -> void:
	var cc: Dictionary = _nb.cam if String(m.kind) == "wave" else _nb.cam_aura
	var e: Array = cc.eye
	var l: Array = cc.look
	var c := cap_cam if not video else cam
	var offset := Vector3(float(e[0]), float(e[1]), float(e[2]))
	if String(m.kind) == "aura":
		# From behind, the wooden screen is out of the sightline and the wand
		# no longer hides the robe plates or ice crystals. Leave room for the hat.
		offset = Vector3(offset.x * -0.5, offset.y * 1.2, offset.z * -1.3)
	c.position = centre + offset
	c.look_at(centre + Vector3(float(l[0]), float(l[1]), float(l[2])))
	c.fov = float(cc.fov)
	if video:
		director.feel._apply_camera()


func _shoot(tile: String) -> void:
	_capturing = true
	cap_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	var img := cap_vp.get_texture().get_image()
	_capturing = false
	if img == null:
		print("NO IMAGE ", tile)
		return
	img.convert(Image.FORMAT_RGB8)
	if shot_dir != "":
		img.save_png(shot_dir.path_join(tile + ".png"))
	print("SAVED %s frame %d" % [tile, _frames])


func _done() -> void:
	set_process(false)
	for sc: String in costs:
		var c: Dictionary = costs[sc]
		for key: String in c:
			var v: Array = c[key]
			print("COST %s %s peak_voxels=%d peak_draws=%d peak_shape=%d build_ms=%.2f" % [sc, key, v[0], v[1], v[2], float(v[3]) / 1000.0])
	var g := director.governor
	print("BUDGET lights_refused=%d stolen=%d evicted=%d scaled=%d refused=%d decals=%d emitters_live=%d" % [
		director.lights.refused, director.lights.stolen, g.evicted, g.scaled, g.refused, director.decals.count(), VoxelEmitter.live])
	print("CUES fired=%d gaps=%s" % [director.cues.fired.size(), director.cues.gaps.keys()])
	print("DONE vfx_nova t=%.2f frames=%d" % [t, _frames])
	Engine.time_scale = 1.0
	Physique.forced = ""
	get_tree().quit(0)
