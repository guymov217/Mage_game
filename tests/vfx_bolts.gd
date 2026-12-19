extends "res://tests/vfx_lab.gd"
## The BOLT lab (main.gd -- --probe vfx_bolts; bible 8.2, 4.1): the six MVP Bolts beat by beat, on the VFX lab's stage
## (a real caster, a real dummy wizard hit through HitQueue into Wrecksmith's flesh and bones, stone and wood Breakables,
## a Ward). Stills are taken by an off-screen capture viewport (the window can stay tiny), so one run gives every tile;
## videos are the window itself under --write-movie, with CUT markers printed for the edit.
##   VFX_SCENE=look      per school: the charged orb, the release, the body in flight, the impact on stone (and its
##                       aftermath), the impact on the dummy (and the wound): tiles <school>_<what>.png in SHOT_DIR
##   VFX_SCENE=lineup    the six bolts mid-flight from the side, one picture (vfx_bolts_lineup.png)
##   VFX_SCENE=foe       per school, from the foe's own magister camera (bible 6.9, 15.4 m from the caster): the charge, the
##                       release and the flight at +14/+26/+36: foe_<school>_<beat>.png (full) and _crop.png (1:1 pixels
##                       round the wand, or round the incoming bolt)
##   VFX_SCENE=impacts   per school, the impact on stone and on a wizard (medium, and great fully charged: the wound open
##                       onto flesh and bone): imp_<school>_<surface>.png (+ wounds)
##   VFX_SCENE=reel      (video) per school: charge -> fire -> impact on the dummy; then one in slow motion
##   VFX_SCENE=feel      (video, 60 fps) a great charged fire bolt hits a wizard: hitstop, the victim's kick and shake
## CAP_W, CAP_H: the capture size (default 1600 x 900). Run stills with SLOWMO=0.5 at --fixed-fps 30 (one effect frame per
## rendered frame: every beat is caught on its own frame).

const TILE := "vfx.lab.bolts"

var cap_vp: SubViewport = null
var cap_cam: Camera3D = null
var moments: Array = []
var mi := -1
var ms := {}                        # the moment's state: {t0, played, fx, caps_done, t_end}
var wizards: Array = []             # (Matter ticks these: burning and frost run on the lab's bodies)
var video := false
var _bd: Dictionary = {}


func _ready() -> void:
	super._ready()
	process_priority = 60           # (after the director: a picture shows this frame's beat)
	_bd = VfxData.dict(TILE)
	video = scene == "reel" or scene == "feel"
	# (the shots are posed per rendered frame, cut and shaken by hand: the camera must not be interpolated between ticks)
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	if video and OS.get_environment("SCALE3D") != "":
		# (Movie Maker records at the project's window size; on a slow software renderer draw the 3D smaller and upscale)
		get_viewport().scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR
		get_viewport().scaling_3d_scale = float(OS.get_environment("SCALE3D"))
	wizards = [caster, dummy]
	match scene:
		"look":
			moments = _look()
		"lineup":
			moments = _lineup()
		"foe":
			moments = _foe()
		"impacts":
			moments = _impacts()
		"reel":
			moments = _reel()
		"feel":
			moments = _feel()
	var only := OS.get_environment("ONLY")
	if only != "":
		# (ONLY=fire,ice_body: just the moments whose name starts with one of these; reruns pick up where a run stopped)
		var keep := []
		for m: Dictionary in moments:
			for o: String in only.split(","):
				if String(m.name).begins_with(o):
					keep.append(m)
					break
		moments = keep
	if not video:
		_make_capture()
		# (the window draws nothing in 3D: stills come from the capture viewport alone, half the render and the memory)
		get_viewport().disable_3d = true
	print("VFX BOLTS scene=%s moments=%d video=%s" % [scene, moments.size(), video])


func _make_capture() -> void:
	cap_vp = SubViewport.new()
	cap_vp.name = "Capture"
	var w := int(OS.get_environment("CAP_W")) if OS.get_environment("CAP_W") != "" else int((_bd.cap_px as Array)[0])
	var h := int(OS.get_environment("CAP_H")) if OS.get_environment("CAP_H") != "" else int((_bd.cap_px as Array)[1])
	cap_vp.size = Vector2i(w, h)
	cap_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	cap_vp.msaa_3d = Viewport.MSAA_2X
	cap_vp.positional_shadow_atlas_size = 2048
	add_child(cap_vp)
	cap_cam = Camera3D.new()
	cap_cam.name = "CapCam"
	cap_vp.add_child(cap_cam)
	cap_cam.current = true
	director.camera = cap_cam


# ------------------------------------------------------------------------------------------------ the scenes

## A moment: {name, setup ("" | "stone" | "dummy" | "both"), settle_s, play: [school, size, charge, variant, target, extra],
## caps: [{beat ("" = the effect's own frame), after (frames), cam, tile}], linger_s (after the last picture), cam (video)}

func _look() -> Array:
	var out := []
	for sc: String in VfxData.arr("vfx.mvp_schools"):
		out.append({"name": sc + "_stone", "setup": "stone", "settle_s": 0.1,
			"play": [sc, 1, 1.5, "", "stone", {"glyph_at": _glyph_at()}],
			"caps": [{"beat": "", "after": 5, "cam": "orb", "tile": sc + "_glyph"},
				{"beat": "orb", "after": 18, "cam": "orb", "tile": sc + "_orb"},
				{"beat": "release", "after": 2, "cam": "release", "tile": sc + "_release"},
				{"beat": "release", "after": 16, "cam": "travel", "tile": sc + "_travel"},
				{"beat": "impact", "after": 2, "cam": "close", "tile": sc + "_stone"},
				{"beat": "impact", "after": 30, "cam": "close", "tile": sc + "_stone_after"}]})
		out.append({"name": sc + "_body", "setup": "dummy", "settle_s": float(_bd.settle_s),
			"play": [sc, 1, 1.5, "", "body", {}],
			"caps": [{"beat": "impact", "after": 2, "cam": "body", "tile": sc + "_body"},
				{"beat": "impact", "after": 50, "cam": "body", "tile": sc + "_wound"}]})
	return out


func _lineup() -> Array:
	return [{"name": "lineup", "setup": "", "settle_s": 0.0, "lanes": true,
		"caps": [{"beat": "release", "after": int(_bd.lineup_after), "cam": "lineup", "tile": "lineup"}]}]


func _foe() -> Array:
	# The foe's real view (bible 6.9): his own magister camera behind him, the bolt aimed at his chest. The charge and the
	# release are cropped 1:1 round the caster's wand, the flight 1:1 round the incoming bolt (true size in play).
	var out := []
	for sc: String in VfxData.arr("vfx.mvp_schools"):
		out.append({"name": sc + "_foe", "setup": "dummy", "settle_s": float(_bd.settle_s),
			"play": [sc, 1, 1.5, "", "body", {"glyph_at": _glyph_at(), "threat": true, "view": "victim", "hold_frames": int(_bd.foe_hold)}],
			"caps": [{"beat": "orb", "after": 20, "cam": "victim", "tile": "foe_%s_charged" % sc, "crop": "tip"},
				{"beat": "release", "after": 3, "cam": "victim", "tile": "foe_%s_release" % sc, "crop": "tip"},
				{"beat": "release", "after": 14, "cam": "victim", "tile": "foe_%s_fly14" % sc, "crop": "bolt"},
				{"beat": "release", "after": 26, "cam": "victim", "tile": "foe_%s_fly26" % sc, "crop": "bolt"},
				{"beat": "release", "after": 36, "cam": "victim", "tile": "foe_%s_fly36" % sc, "crop": "bolt"}],
			"linger_s": 0.3})
	return out


func _impacts() -> Array:
	var out := []
	for sc: String in VfxData.arr("vfx.mvp_schools"):
		out.append({"name": sc + "_stone", "setup": "stone", "settle_s": 0.1,
			"play": [sc, 1, 1.5, "", "stone", {}],
			"caps": [{"beat": "impact", "after": 3, "cam": "close", "tile": "imp_%s_stone" % sc},
				{"beat": "impact", "after": 45, "cam": "close", "tile": "imp_%s_stone_after" % sc}]})
		out.append({"name": sc + "_body", "setup": "dummy", "settle_s": float(_bd.settle_s),
			"play": [sc, 1, 1.5, "", "body", {}],
			"caps": [{"beat": "impact", "after": 3, "cam": "body", "tile": "imp_%s_body" % sc},
				{"beat": "impact", "after": 60, "cam": "body", "tile": "imp_%s_wound" % sc}]})
		# (a great, fully charged bolt: its crater reaches flesh and bone, the wound the overlay must frame, never cover)
		out.append({"name": sc + "_great", "setup": "dummy", "settle_s": float(_bd.settle_s),
			"play": [sc, 2, float((VfxData.arr("vfx.charge.range"))[1]), "", "body", {}],
			"caps": [{"beat": "impact", "after": 3, "cam": "body", "tile": "imp_%s_great_body" % sc},
				{"beat": "impact", "after": 60, "cam": "wound", "tile": "imp_%s_great_wound" % sc}]})
	for v: Array in [["fire", "perfect"], ["fire", "crumble"], ["ice", "perfect"], ["ice", "crumble"]]:
		out.append({"name": "%s_%s" % v, "setup": "stone", "settle_s": 0.1,
			"play": [v[0], 1, 1.5, v[1], "stone", {"glyph_at": _glyph_at()}],
			"caps": [{"beat": "orb", "after": 12, "cam": "orb", "tile": "var_%s_%s_orb" % v},
				{"beat": "release", "after": 3, "cam": "release", "tile": "var_%s_%s_release" % v},
				{"beat": "release", "after": 16, "cam": "travel", "tile": "var_%s_%s_travel" % v},
				{"beat": "impact", "after": 3, "cam": "close", "tile": "var_%s_%s_stone" % v}]})
	return out


func _reel() -> Array:
	var out := []
	for sc: String in VfxData.arr("vfx.mvp_schools"):
		out.append({"name": sc + "_reel", "setup": "dummy", "settle_s": float(_bd.settle_s),
			"play": [sc, 1, 1.5, "", "body", {"glyph_at": _glyph_at(), "hold_frames": int(_bd.reel_hold)}],
			"cam": "shoulder", "cam2": "reel", "linger_s": float(_bd.reel_linger_s), "cut_in": "play"})
	out.append({"name": "slowmo", "setup": "dummy", "settle_s": float(_bd.settle_s),
		"play": ["fire", 2, 2.0, "perfect", "body", {"glyph_at": _glyph_at(), "hold_frames": int(_bd.reel_hold)}],
		"cam": "reel_slow", "linger_s": float(_bd.reel_linger_s), "cut_in": "release_before", "slowmo": float(_bd.reel_slowmo)})
	return out


func _feel() -> Array:
	return [
		{"name": "feel_victim", "setup": "dummy", "settle_s": float(_bd.settle_s),
			"play": ["fire", 2, 2.5, "", "body", {"glyph_at": _glyph_at(), "hold_frames": int(_bd.feel_hold), "view": "victim", "threat": true}],
			"cam": "victim", "linger_s": float(_bd.feel_linger_s), "cut_in": "play"},
		{"name": "feel_side", "setup": "dummy", "settle_s": float(_bd.settle_s),
			"play": ["fire", 2, 2.5, "", "body", {"glyph_at": _glyph_at(), "hold_frames": int(_bd.feel_hold)}],
			"cam": "feel_side", "linger_s": float(_bd.feel_linger_s), "cut_in": "release_before"},
	]


## Where the caster's drawn glyph hangs: in front of his chest, square to his aim.
func _glyph_at() -> Vector3:
	var g: Dictionary = VfxData.dict("vfx.glyph")
	return Vector3(caster.global_position.x + 0.2, float(g.lab_up_m), float(_st.caster_z) - float(g.lab_front_m))


# ------------------------------------------------------------------------------------------------ the run

func _process(dt: float) -> void:
	t += dt
	_frames += 1
	ward.step(dt)
	_report()
	if _capturing:
		return
	if t < WARMUP_S:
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
	if not bool(ms.played):
		if t - float(ms.t0) >= float(m.get("settle_s", 0.0)):
			_play(m)
		return
	if video:
		_video_step(m)
		return
	var caps: Array = m.get("caps", [])
	var next: Variant = null
	for c: Dictionary in caps:
		if not bool(c.get("done", false)):
			next = c
			break
	if next == null:
		return
	_pose(cap_cam, String(next.cam), m)
	if _cap_due(next):
		next.done = true
		_shoot(String(next.tile), String(next.get("crop", "")))


func _begin(m: Dictionary) -> void:
	ms = {"t0": t, "played": false, "fx": [], "t_end": -1.0}
	match String(m.get("setup", "")):
		"stone":
			_reset_stone()
		"dummy":
			_respawn_dummy()
	Engine.time_scale = director.feel.base_time_scale
	if video:
		m.erase("pose")
		_pose(cam, String(m.get("cam", "reel")), m)
		director.feel.attach_camera(cam)
	print("MOMENT %s at %.2f s frame %d" % [m.name, t, _frames])


func _play(m: Dictionary) -> void:
	ms.played = true
	if bool(m.get("lanes", false)):
		ms.fx = _play_lanes()
	else:
		var p: Array = m.play
		ms.fx = [play(String(p[0]), "bolt", int(p[1]), float(p[2]), String(p[3]), String(p[4]), p[5])]
	if String(m.get("cut_in", "")) == "play":
		print("CUT in frame %d (%s)" % [_frames, m.name])


func _play_lanes() -> Array:
	# Six lanes one above the other, seen from the side, each a bolt of its own school, all mid-flight together.
	var fxs := []
	var schools: Array = VfxData.arr("vfx.mvp_schools")
	var ln: Dictionary = _bd.lanes
	for i in schools.size():
		var y := float(ln.y0) + float(i) * float(ln.dy)
		var from := Vector3(0.0, y, float(ln.from_z))
		var to := Vector3(0.0, y, float(ln.to_z))
		fxs.append(director.play({"school": schools[i], "form": "bolt", "size": 1, "charge": 1.5, "from": from, "to": to,
			"surface": "none", "hold_frames": int(ln.hold) + i * int(ln.stagger)}))
	return fxs


func _first_fx() -> SpellFx:
	for v: Variant in ms.get("fx", []):
		if v != null and is_instance_valid(v):
			return v
	return null


func _cap_due(c: Dictionary) -> bool:
	var fx := _first_fx()
	if fx == null:
		return true
	var beat := String(c.beat)
	if beat == "":
		return fx.f >= int(c.after)
	if not fx.beats.has(beat):
		return fx.done
	return fx.f >= int((fx.beats[beat] as Dictionary).f) + int(c.after)


func _over() -> bool:
	var m: Dictionary = moments[mi]
	if not bool(ms.played):
		return false
	var fx := _first_fx()
	if video:
		if fx == null or fx.done or fx.beats.has("impact"):
			if float(ms.t_end) < 0.0:
				ms.t_end = t
			return t - float(ms.t_end) >= float(m.get("linger_s", 0.5))
		return false
	for c: Dictionary in m.get("caps", []):
		if not bool(c.get("done", false)):
			return false
	if float(ms.t_end) < 0.0:
		ms.t_end = t
	return t - float(ms.t_end) >= float(m.get("linger_s", 0.2))


func _end_moment() -> void:
	var m: Dictionary = moments[mi]
	if video:
		print("CUT out frame %d (%s)" % [_frames, m.name])
	for v: Variant in ms.get("fx", []):
		if v != null and is_instance_valid(v) and not (v as SpellFx).done:
			(v as SpellFx).finish_now()
	if float(m.get("slowmo", 0.0)) > 0.0:
		director.feel.base_time_scale = float(m.get("base_scale", 1.0))
		Engine.time_scale = director.feel.base_time_scale


func _video_step(m: Dictionary) -> void:
	_pose(cam, String(m.get("cam", "reel")), m)
	var fx := _first_fx()
	if fx == null:
		return
	var sm := float(m.get("slowmo", 0.0))
	if sm > 0.0:
		# (slow motion from a little before the release to well after the impact; the hitstop dips on top of it)
		if not m.has("base_scale"):
			m["base_scale"] = director.feel.base_time_scale
		var rel := fx.fire_f - int(_bd.slow_before_frames)
		director.feel.base_time_scale = sm if fx.f >= rel else float(m.base_scale)
		if not director.feel.frozen:
			Engine.time_scale = director.feel.base_time_scale
	if m.has("cam2") and not m.has("cam2_on") and fx.fire_f > 0 and fx.f >= fx.fire_f + int(_bd.cam2_after_frames):
		# (the reel's cut: from the caster's shoulder to the target once the bolt is on its way)
		m["cam2_on"] = true
		m["cam"] = m.cam2
		m.erase("pose")
		_pose(cam, String(m.cam), m)
		print("CAM %s at frame %d: %s looking %s" % [m.cam, _frames, cam.global_position, -cam.global_basis.z])
	if String(m.get("cut_in", "")) == "release_before" and not m.has("cut_done") and fx.f >= fx.fire_f - int(_bd.side_lead_frames):
		m["cut_done"] = true
		print("CUT in frame %d (%s)" % [_frames, m.name])


func _shoot(tile: String, crop: String) -> void:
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
		if crop != "":
			var cp: Array = _bd.crop_px
			var centre := caster.tip() + Vector3(0, float(_bd.crop_up_m), 0)
			var fx0 := _first_fx()
			if crop == "bolt" and fx0 != null and fx0._body != null and is_instance_valid(fx0._body):
				centre = fx0._body.global_position
			var at := cap_cam.unproject_position(centre)
			var w := int(cp[0])
			var h := int(cp[1])
			var x := clampi(int(at.x) - w / 2, 0, img.get_width() - w)
			var y := clampi(int(at.y) - h / 2, 0, img.get_height() - h)
			img.get_region(Rect2i(x, y, w, h)).save_png(shot_dir.path_join(tile + "_crop.png"))
	print("SAVED %s frame %d fx.f=%d" % [tile, _frames, _first_fx().f if _first_fx() != null else -1])


func _done() -> void:
	set_process(false)
	var g := director.governor
	print("BUDGET lights_refused=%d stolen=%d evicted=%d scaled=%d refused=%d decals=%d emitters_live=%d" % [
		director.lights.refused, director.lights.stolen, g.evicted, g.scaled, g.refused, director.decals.count(), VoxelEmitter.live])
	print("CUES fired=%d gaps=%s" % [director.cues.fired.size(), director.cues.gaps.keys()])
	for f: Dictionary in director.cues.fired:
		print("CUE %s frame %d want %d %s" % [f.cue, int(f.frame), int(f.want), String(f.file).get_file()])
	# (the edit's A/V check maps a cue's director frame to the movie's frame through this pair)
	print("FRAMES lab %d director %d" % [_frames, director.frame])
	print("DONE vfx_bolts t=%.2f frames=%d" % [t, _frames])
	Engine.time_scale = 1.0
	Physique.forced = ""
	get_tree().quit(0)


# ------------------------------------------------------------------------------------------------ the stage's resets

func _reset_stone() -> void:
	if is_instance_valid(stone):
		stone.get_parent().remove_child(stone)
		stone.queue_free()
	var tz := float(_st.target_z)
	stone = Breakable.make(self, "sp_wall_stone", "stone", Vector3(float(_st.stone_x), 0, tz), 0.0, Courtyard._box(Vector3(0.6, 2.4, 0.45)), Vector3(0, 1.2, 0), [], {}, not headless)


func _respawn_dummy() -> void:
	if dummy != null and is_instance_valid(dummy):
		if Combat.current != null:
			Combat.current.fighters.erase(dummy.f)
		dummy.get_parent().remove_child(dummy)
		dummy.queue_free()
	var tz := float(_st.target_z)
	var cz := float(_st.caster_z)
	dummy = Wizard.spawn(self, Vector3(float(_st.body_x), 0, tz), Vector3(float(_st.body_x), 0, cz), Color.hex(Tuning.i("look.robe_b_hex") << 8 | 0xff), 1, "ice", "Dummy", "scholar")
	quiet_wand(dummy)
	wizards = [caster, dummy]


# ------------------------------------------------------------------------------------------------ the cameras

## Puts `c` where a picture of kind `which` is taken (bible 8.2: caster, foe, side, close; and the bolt's own close-ups).
func _pose(c: Camera3D, which: String, m: Dictionary) -> void:
	var cams: Dictionary = _bd.cams
	var fx := _first_fx()
	var eye := Vector3.ZERO
	var look := Vector3.ZERO
	var fov := 50.0
	var target := String((m.get("play", ["", 0, 0, "", "stone"]) as Array)[4]) if m.has("play") else "stone"
	match which:
		"orb", "release":
			var cc: Dictionary = cams[which]
			var tip := caster.tip()
			eye = tip + Vector3(float(cc.side_m), float(cc.up_m), -float(cc.front_m))
			look = tip + Vector3(0, float(cc.look_up_m), -float(cc.look_ahead_m))
			fov = float(cc.fov)
		"travel":
			var cc: Dictionary = cams.travel
			var p := caster.tip() + Vector3(0, 0, -2.0)
			if fx != null and fx._body != null and is_instance_valid(fx._body):
				p = fx._body.global_position
			eye = p + Vector3(float(cc.side_m), float(cc.up_m), float(cc.back_m))
			look = p + Vector3(0, 0, -float(cc.lead_m))
			fov = float(cc.fov)
		"close":
			var cc: Dictionary = cams.close_target
			var aim := target_point(target)
			var outward := -1.0 if aim.x < -0.1 else 1.0
			eye = aim + Vector3(float(cc.side_m) * outward, float(cc.up_m), float(cc.dist_m))
			look = aim + Vector3(0, float(cc.look_up_m), 0)
			fov = float(cc.fov)
		"body":
			var cc: Dictionary = cams.body
			var aim := target_point("body")
			eye = aim + Vector3(float(cc.side_m), float(cc.up_m), float(cc.dist_m))
			look = aim + Vector3(0, float(cc.look_up_m), 0)
			fov = float(cc.fov)
		"foe":
			var mp := magister_pose(dummy, caster.global_position)
			eye = mp[0]
			look = mp[1]
			fov = Tuning.f("camera.fov_deg")
		"wound":
			# (the aftermath: over his trunk wherever the blow has thrown him, so a great hit's wound is still seen)
			var cc: Dictionary = cams.wound
			var aim := target_point("body")
			if dummy != null and is_instance_valid(dummy) and dummy.f != null and dummy.f.torso != null:
				aim = dummy.f.torso.global_position
			eye = aim + Vector3(float(cc.side_m), float(cc.up_m), float(cc.dist_m) * signf(caster.global_position.z - aim.z))
			look = aim
			fov = float(cc.fov)
		"lineup":
			var cc: Dictionary = cams.lineup
			eye = Vector3(float(cc.x_m), float(cc.up_m), float(cc.z_m))
			look = Vector3(0, float(cc.up_m), float(cc.z_m))
			fov = float(cc.fov)
		"reel", "reel_slow", "feel_side":
			var cc: Dictionary = cams[which]
			var chest := target_point("body")
			var tip := caster.tip()
			# (beside the target, a little toward the caster; the aim point leads the chest toward the incoming bolt)
			eye = chest + Vector3(float(cc.side_m), float(cc.up_m), float(cc.front_m))
			look = chest + (tip - chest).normalized() * float(cc.lead_m)
			fov = float(cc.fov)
		"shoulder":
			# the caster's own magister camera: behind and above his shoulder, looking down the lane at his foe
			var cc: Dictionary = cams.shoulder
			var tip := caster.tip()
			eye = Vector3(caster.global_position.x + float(cc.side_m), tip.y + float(cc.up_m), tip.z + float(cc.back_m))
			look = tip.lerp(target_point(target), float(cc.look_k))
			fov = float(cc.fov)
		"victim":
			# the dummy's own magister camera: behind and above him, looking at his foe over his shoulder
			# (the dummy's own magister camera, as the game places it: vfx_lab.gd magister_pose, tuning camera.*)
			var mp := magister_pose(dummy, caster.global_position)
			eye = mp[0]
			look = mp[1]
			fov = Tuning.f("camera.fov_deg")
	if c == cam and video:
		# (a video shot holds the pose it took when the moment began; the feel service puts its kick and shake on top)
		if not m.has("pose"):
			m["pose"] = [Transform3D(Basis.looking_at(look - eye, Vector3.UP), eye), fov]
		c.transform = m.pose[0]
		c.fov = float(m.pose[1])
		director.feel._apply_camera()
		return
	c.position = eye
	c.look_at(look)
	c.fov = fov

