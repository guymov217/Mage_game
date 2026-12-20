extends "res://tests/vfx_bolts.gd"
## The RUNE lab (main.gd -- --probe vfx_rune; bible 8.2, 4.5): every MVP school's Snare (the Rune form) cast by a real
## wizard on the VFX lab's stage, dressed as the night academy (sky, halls and towers beyond the wall, columns, torches).
## The foe (the dummy wizard) stands on his duel spawn 12 m from the caster; the rune is carved 1.5 m in front of him; it
## waits a full breath (~2 s), then he steps onto it: his foot trips it and the school's burst goes up under him. Stills
## come from the bolt lab's off-screen capture viewport; the video is the window under --write-movie, with CUT markers.
##   VFX_SCENE=rune_matrix  per school: rune_<school>_<carve|wait|trigger|burst|aftermath> (the 3/4 lab view) and the
##                          read: foe_wait, foe_burst (the foe's own eye), wait_8m (8 m off), caster_wait (the caster's
##                          magister camera, ~14 m); a GLYPH line per still: the glyph's size on the screen
##   VFX_SCENE=rune_reel    (video) per school two takes of the same seeded rune: (1) over the caster's shoulder, his
##                          back in the frame: the cast, the carve, the wait (a full breath), the foe's walk, the trigger,
##                          the burst (hitstop) and his body's reaction, the aftermath; (2) a ~2 s replay from the foe's eye
##                          (1.6 m high where he stood, his body not drawn) from his first step through the trigger and the
##                          burst, his camera kicked and shaken (bible 6.2); its run-up is simulated with the 3D off (not
##                          drawn, not kept). Captioned with the spell's name (ONLY=fire ... telekinesis, TAKE=shoulder or
##                          pov for one take per run; joined by tools/vfx_rune_edit.py, every CUT in/out pair in order)
## Every scene writes rune_names.json (the names from the grammar's own builder) into SHOT_DIR, and prints per rune a COST
## line (its peak cubes, voxels, draw calls, lights, decals per beat; the overdraw at the foe's 12 m).
## The stills' glyph sizes (the GLYPH lines) are also written to SHOT_DIR/rune_glyph.json for the matrix sheet's labels.
## ONLY=fire,ice: just these moments. SKIP_EXISTING=1: tiles already in SHOT_DIR are not shot again.
## The burst's blow is an area HitEvent through HitQueue (the game's path). The body's reaction (the launch, the lift, the
## heave, the recoil) is the lab's stand-in until P3-2 and the knockback work wire the spell's own: rune.lab react.

const RL := "rune.lab"

var _rl: Dictionary = {}
var names := {}
var _cap_layer: CanvasLayer = null
var _cap_name: Label = null
var _cap_sub: Label = null
var _still_scale := 1.0
var _on_air := false            # (video) the take is on: its frames are kept
var _drawn := false             # (video) the 3D is drawn this frame (on the air and inside RANGE)
var _range: Array = []          # RANGE=a:b: draw only the movie's frames a..b-1, then quit (a take in chunks)


func _ready() -> void:
	_rl = RuneFx.dict(RL)
	# (the dressing goes in BEFORE the lab's stage and wizards: added after them, Godot 4.7.2's light/geometry pairing
	# loses track of them and the renderer crashes at the first respawn ("indexing did not unpair geometries from light"))
	if DisplayServer.get_name() != "headless" and OS.get_environment("NO_DRESS") == "":
		_dress()
	super._ready()
	if not headless and OS.get_environment("NO_DRESS") == "":
		_sky()
	_still_scale = director.feel.base_time_scale
	_set_scale(1.0)
	# (the targets row is not this lab's: only the two wizards and the rune between them)
	for n: Node3D in [stone, wood, ward]:
		if is_instance_valid(n):
			n.visible = false
			if n is CollisionObject3D:
				(n as CollisionObject3D).collision_layer = 0
	match scene:
		"rune_matrix":
			moments = _matrix()
		"rune_reel":
			moments = _rreel()
			video = true
			if cap_vp != null:
				cap_vp.queue_free()
				cap_vp = null
			# (nothing before a take's CUT in is kept: the 3D is drawn from there on (_play, _video_step, _air))
			_on_air = false
			get_viewport().disable_3d = true
			director.camera = cam
			_captions()
	var rg := OS.get_environment("RANGE")
	if rg != "":
		_range = [int(rg.get_slice(":", 0)), int(rg.get_slice(":", 1))]
	# TAKE=shoulder or TAKE=pov: one take of the reel per run (shorter runs on a loaded machine)
	var take := OS.get_environment("TAKE")
	if take != "":
		moments = moments.filter(func(m: Dictionary) -> bool: return bool(m.get("pov", false)) == (take == "pov"))
	var only := OS.get_environment("ONLY")
	if only != "":
		var keep := []
		for m: Dictionary in moments:
			for o: String in only.split(","):
				if String(m.name).begins_with(o):
					keep.append(m)
					break
		moments = keep
	if OS.get_environment("SKIP_EXISTING") != "" and shot_dir != "":
		var left := []
		for m: Dictionary in moments:
			var todo := false
			for c: Dictionary in m.get("caps", []):
				c.done = FileAccess.file_exists(shot_dir.path_join(String(c.tile) + ".png"))
				todo = todo or not bool(c.done)
			if todo or not m.has("caps"):
				left.append(m)
		moments = left
	_write_names()
	print("VFX RUNE scene=%s moments=%d video=%s" % [scene, moments.size(), video])


# ------------------------------------------------------------------------------------------------ names

## The spell's game name, built by the grammar from its parts (school adjective + form noun).
static func spell_name(sc: String, form_: String, size: int) -> String:
	var sz: int = [RecognitionResult.Size.SMALL, RecognitionResult.Size.MEDIUM, RecognitionResult.Size.LARGE][clampi(size, 0, 2)]
	return Grammar.spell_name(sc, "", form_, false, "", sz)


func _write_names() -> void:
	for sc: String in VfxData.arr("vfx.mvp_schools"):
		names[sc] = spell_name(sc, "rune", 1)
	if shot_dir != "":
		var fa := FileAccess.open(shot_dir.path_join("rune_names.json"), FileAccess.WRITE)
		if fa != null:
			fa.store_string(JSON.stringify(names, "  "))


# ------------------------------------------------------------------------------------------------ the scenes

func _matrix() -> Array:
	var out := []
	var cp: Dictionary = _rl.caps
	var bc: Dictionary = _rl.burst_cap
	for sc: String in VfxData.arr("vfx.mvp_schools"):
		var caps := []
		for beat: String in cp:
			var c: Array = cp[beat]
			var after := int(c[1]) + (int(bc[sc]) if String(c[0]) == "burst" and beat != "aftermath" else 0)
			caps.append({"beat": String(c[0]), "after": after, "cam": String(c[2]), "tile": "rune_%s_%s" % [sc, beat]})
		out.append({"name": sc, "setup": "dummy", "settle_s": float(_rl.settle_s), "school": sc, "caps": caps, "linger_s": 0.1})
	return out


func _rreel() -> Array:
	var out := []
	var lb: Dictionary = _rl.labels
	for sc: String in VfxData.arr("vfx.mvp_schools"):
		var title := spell_name(sc, "rune", 1)
		out.append({"name": sc, "setup": "dummy", "settle_s": float(_rl.settle_s), "school": sc, "cam": "rshoulder",
			"cut_in": "play", "title": title, "sub": String(lb.rshoulder)})
		out.append({"name": sc + "_pov", "setup": "dummy", "settle_s": float(_rl.settle_s), "school": sc, "cam": "foe_eye",
			"pov": true, "title": title, "sub": String(lb.foe_eye)})
	return out


# ------------------------------------------------------------------------------------------------ the run

func _set_scale(k: float) -> void:
	if video:
		return
	director.feel.base_time_scale = k
	Engine.time_scale = k


## The foe on his duel spawn (duel.spawn_distance_m from the caster), the rune foe_start_m in front of him.
func foe_at() -> Vector3:
	return Vector3(float(_rl.foe_x), 0.0, float(_st.caster_z) - Tuning.f("duel.spawn_distance_m"))


func rune_at() -> Vector3:
	return foe_at() + Vector3(0.0, 0.0, float(_rl.foe_start_m))


func target_point(target: String) -> Vector3:
	if target == "rune":
		return rune_at()
	return super.target_point(target)


func _begin(m: Dictionary) -> void:
	_set_scale(1.0)
	director.decals.clear()
	super._begin(m)
	ms["rune"] = null
	ms["last_f"] = -1
	ms["last_df"] = 0
	ms["lifted"] = false
	ms["react_t"] = -1.0
	ms["cut"] = false
	if video:
		# (the foe's-eye replay: his body is where the camera stands; its run-up is simulated but not drawn)
		var pov := bool(m.get("pov", false))
		_on_air = false
		if dummy != null and is_instance_valid(dummy):
			dummy.visible = not pov
	if _cap_name != null:
		_cap_name.text = String(m.get("title", ""))
		_cap_sub.text = String(m.get("sub", ""))


func _play(m: Dictionary) -> void:
	ms.played = true
	_set_scale(_still_scale)
	var d := dummy
	var feet := func() -> Array: return _feet(d)
	var fx := play(String(m.school), "rune", 1, 1.0, "", "rune", {"hold_frames": int(_rl.hold_frames), "surface": "stone"})
	fx.set_meta("rune_feet", feet)
	fx.set_meta("rune_auto", false)
	if bool(m.get("pov", false)):
		fx.view = "victim"
	ms.fx = [fx]
	if String(m.get("cut_in", "")) == "play":
		_on_air = true


## The foe's two feet (the lower ends of his shins): what trips the rune.
func _feet(w: Wizard) -> Array:
	var out := []
	if w == null or not is_instance_valid(w) or w.f == null:
		return out
	for sd: String in ["L", "R"]:
		var lg: Variant = w.f._legs.get(sd)
		if lg == null:
			continue
		var shin: VoxelPart = (lg as Array)[1]
		if shin == null or not is_instance_valid(shin) or shin.severed:
			continue
		out.append(shin.global_transform * Vector3(0.0, -shin.half_ext.y, 0.0))
	return out


## The burst's blow: an area HitEvent of the trigger radius under his feet, through HitQueue (the game's path).
func _struck(fx: SpellFx, target: String, at: Vector3, n: Vector3, J: float) -> void:
	if fx.form != "rune":
		super._struck(fx, target, at, n, J)
		return
	if dummy == null or dummy.f == null or HitQueue.current == null:
		return
	var ev := HitEvent.new()
	ev.kind = {"fire": "burn", "ice": "blunt", "air": "push", "telekinesis": "push", "earth": "stab"}.get(fx.school, "blunt")
	ev.school = fx.school
	ev.point = at
	ev.normal = n
	var hit := RuneFx.dict("rune.hit")
	ev.velocity = n * float(hit.mps)
	ev.mass_kg = J / float(hit.mps)
	ev.radius_m = float(fx.rune.P.R) + float(hit.below_m)
	var el: Dictionary = Grammar.element(fx.school)
	ev.heat = float(el.heat)
	ev.wet = float(el.wet)
	ev.charge_e = float(el.charge)
	ev.can_sever = false
	var k := HitQueue.current.push_area(ev, dummy.f)
	print("STRUCK foe by %s rune at f%d J=%.1f parts=%d" % [fx.school, fx.f, J, k])


func _process(dt: float) -> void:
	if mi >= 0 and mi < moments.size() and bool(ms.get("played", false)):
		var fx := _first_fx()
		if fx != null:
			if fx.rune != null:
				ms.rune = fx.rune
			ms.last_f = fx.f
			ms.last_df = director.frame
		_walk()
	super._process(dt)
	if video:
		_air()


## The video's kept frames: drawn (the 3D on) only while a take is on the air and inside RANGE; every switch is a CUT
## line for the edit. RANGE renders one chunk of a take: the run is seeded and its physics fixed-step, so chunks rendered
## by separate runs join frame for frame (a run killed on a loaded machine loses one chunk, not the take).
func _air() -> void:
	var inside := _range.is_empty() or (_frames >= int(_range[0]) and _frames < int(_range[1]))
	var drawn := _on_air and inside
	if drawn != _drawn:
		_drawn = drawn
		var nm := String(moments[mi].name) if mi >= 0 and mi < moments.size() else ""
		print("CUT %s frame %d (%s)" % ["in" if drawn else "out", _frames, nm])
	get_viewport().disable_3d = not drawn
	if not _range.is_empty() and _frames >= int(_range[1]):
		print("DONE vfx_bolts chunk %d:%d frames=%d" % [int(_range[0]), int(_range[1]), _frames])
		set_process(false)
		get_tree().quit(0)


func _physics_process(dt: float) -> void:
	if mi < 0 or mi >= moments.size() or not bool(ms.get("played", false)):
		return
	var r: RuneFx = ms.get("rune")
	if r == null or dummy == null or not is_instance_valid(dummy) or dummy.f == null or r.burst_f < 0:
		return
	var parts: Array = []
	for p in dummy.f.parts:
		var vp := p as VoxelPart
		if vp != null and is_instance_valid(vp) and not vp.severed:
			parts.append(vp)
	# (the lab's stand-in for the body's reaction, per body part, against his support spring: P3-2 and the knockback work
	# wire the spell's own. Held for `s` seconds after the burst: air and telekinesis raise him, water and earth heave him,
	# fire makes him recoil, ice barely moves him)
	var rc: Dictionary = (_rl.react as Dictionary).get(r.school, {})
	if float(ms.react_t) < 0.0:
		ms.react_t = 0.0
		ms["y0"] = dummy.f.torso.global_position.y
		ms["ymax"] = ms.y0
		# (a launch or a lift takes him off his feet first: standing, his legs' support spring holds the trunk at its height)
		if float(rc.get("fall_s", 0.0)) > 0.0:
			dummy.f.fall(float(rc.fall_s), true)
	ms.react_t = float(ms.react_t) + dt
	ms.ymax = maxf(float(ms.ymax), dummy.f.torso.global_position.y)
	if float(ms.react_t) <= float(rc.get("s", 0.0)):
		for vp: VoxelPart in parts:
			var away := vp.global_position - r.C
			away.y = 0.0
			away = away.normalized() if away.length() > 0.01 else Vector3.ZERO
			vp.apply_central_force((Vector3.UP * float(rc.up) + away * float(rc.out)) * vp.mass)
	elif not bool(ms.lifted) and float(ms.react_t) > float(rc.get("s", 0.0)) + float(_rl.react_watch_s):
		ms.lifted = true
		print("REACT %s up=%.0f out=%.0f for %.2f s: the trunk rose %.2f m" % [r.school, float(rc.up), float(rc.out), float(rc.s), float(ms.ymax) - float(ms.y0)])
	if r.school == "telekinesis" and r.holding():
		var g := float(ProjectSettings.get_setting("physics/3d/default_gravity"))
		# (held at lift_m over where his trunk stood: a damped spring on every part, his weight carried)
		var ft: Dictionary = _rl.float_tk
		var tr: VoxelPart = dummy.f.torso
		var a := g + float(ft.k) * (float(ms.y0) + float(ft.lift_m) - tr.global_position.y) - float(ft.c) * tr.linear_velocity.y
		for vp: VoxelPart in parts:
			vp.apply_central_force(Vector3.UP * vp.mass * a)


## The foe walks onto the rune once it is carved, and stops when it trips.
func _walk() -> void:
	if dummy == null or not is_instance_valid(dummy):
		return
	var r: RuneFx = ms.get("rune")
	if r == null or r.carved_f <= 0:
		dummy.move_world = Vector3.ZERO
		return
	var f := int(ms.last_f) + director.frame - int(ms.last_df)
	var go := f >= r.carved_f + int(round(float(_rl.walk_after_carved_s) * SpellFx.FPS)) and r.trig_f < 0 and not r.expired
	dummy.move_world = (Vector3(0.0, 0.0, 1.0) * float(_rl.walk)) if go else Vector3.ZERO


## The effect's frame, also after the director has freed it (the aftermath decal outlives the effect in the pool).
func _fx_f() -> int:
	var fx := _first_fx()
	if fx != null:
		return fx.f
	return int(ms.last_f) + director.frame - int(ms.last_df)


func _cap_due(c: Dictionary) -> bool:
	var r: RuneFx = ms.get("rune")
	if r == null:
		return super._cap_due(c)
	var at := -1
	match String(c.beat):
		"strike":
			at = r.strike_f
		"carved":
			at = r.carved_f
		"trigger":
			at = r.trig_f
		"burst":
			at = r.burst_f
		_:
			return super._cap_due(c)
	if at <= 0:
		return false
	return _fx_f() >= at + int(c.after)


func _over() -> bool:
	if not bool(ms.played):
		return false
	if not video:
		return super._over()
	var r: RuneFx = ms.get("rune")
	if bool(moments[mi].get("pov", false)):
		return r != null and r.trig_f > 0 and _fx_f() >= r.trig_f + int(round(float((_rl.pov as Dictionary).after_s) * SpellFx.FPS))
	if r == null or r.burst_f <= 0:
		return false
	return _fx_f() >= r.burst_f + RuneFx.burst_life(r.school, r.P, not r.grips.is_empty()) + int(_rl.after_hold_frames)


func _end_moment() -> void:
	_cost()
	if dummy != null and is_instance_valid(dummy):
		dummy.move_world = Vector3.ZERO
	super._end_moment()


## Per rune: its peak per beat (cubes, voxels, draw calls, lights, decals), the overdraw at the foe's 12 m (bible 6.11).
func _cost() -> void:
	var r: RuneFx = ms.get("rune")
	if r == null:
		return
	var line := "COST %s" % r.school
	for ph: String in ["preview", "carve", "wait", "burst", "after"]:
		var p: Dictionary = r.peak[ph]
		line += " | %s cubes=%d voxels=%d draws=%d lights=%d decals=%d overdraw=%.3f%%" % [ph, int(p.cubes), int(p.voxels),
			int(p.draws), int(p.lights), int(p.decals), RuneFx.overdraw_pct(float(p.emissive_m2))]
	print(line)


# ------------------------------------------------------------------------------------------------ the stage

func _respawn_dummy() -> void:
	if dummy != null and is_instance_valid(dummy):
		if Combat.current != null:
			Combat.current.fighters.erase(dummy.f)
		dummy.get_parent().remove_child(dummy)
		dummy.queue_free()
	var cz := float(_st.caster_z)
	var at := foe_at()
	dummy = Wizard.spawn(self, at, Vector3(at.x, 0, cz), Color.hex(Tuning.i("look.robe_b_hex") << 8 | 0xff), 1, "ice", "Dummy", "scholar")
	quiet_wand(dummy)
	wizards = [caster, dummy]


# ------------------------------------------------------------------------------------------------ cameras and captions

func _pose(c: Camera3D, which: String, m: Dictionary) -> void:
	if not which in ["rq", "rq_wide", "rshoulder", "foe_eye", "eye_8m", "caster_mag"]:
		super._pose(c, which, m)
		return
	var cams: Dictionary = _rl.cams
	var o := rune_at()
	var eye := Vector3.ZERO
	var look := Vector3.ZERO
	var fov := Tuning.f("camera.fov_deg")
	if dummy != null and is_instance_valid(dummy) and not video:
		# (the foe's own eye: his body is where the camera stands, so it is not drawn for that picture)
		dummy.visible = which != "foe_eye"
	match which:
		"rq", "rq_wide":
			var cc: Dictionary = cams[which]
			# (three-quarters from the caster's side of the rune, his wand side: the glyph reads upright for him)
			eye = o + Vector3(float(cc.side_m), float(cc.up_m), float(cc.front_m))
			look = o + Vector3(0, float(cc.look_up_m), float(cc.get("look_back_m", 0.0)))
			fov = float(cc.fov)
		"rshoulder":
			# over the caster's wand shoulder, a long lens down the lane: the rune ~15% of the frame's width
			var cc: Dictionary = cams.rshoulder
			var cp := caster.global_position
			eye = Vector3(cp.x + float(cc.side_m), float(cc.up_m), cp.z + float(cc.back_m))
			look = o + Vector3(0, float(cc.look_up_m), 0)
			fov = float(cc.fov)
		"foe_eye":
			# the foe's eye where he stands (1.6 m), looking at the caster, pitched down to hold the rune in front of him
			var cc: Dictionary = cams.foe_eye
			var at := foe_at()
			eye = Vector3(at.x, float(cc.eye_h_m), at.z)
			var flat := Vector3(caster.global_position.x - at.x, 0.0, caster.global_position.z - at.z).normalized()
			var pitch := deg_to_rad(float(cc.pitch_deg))
			look = eye + flat * cos(pitch) + Vector3.UP * sin(pitch)
			fov = float(cc.fov)
		"eye_8m":
			# an eye 1.6 m high, 8 m from the rune on the caster's line (bible 4.5: readable within 8 m; 8 m beyond the
			# rune on the foe's side is behind the academy wall)
			var cc: Dictionary = cams.eye_8m
			var back := (caster.global_position - o)
			back.y = 0.0
			eye = o + back.normalized() * float(cc.dist_m) + Vector3.UP * float(cc.eye_h_m)
			look = o
			fov = float(cc.fov)
		"caster_mag":
			# the caster's own magister camera (the player's view): the rune ~14 m from it
			var mp := magister_pose(caster, dummy.global_position if dummy != null and is_instance_valid(dummy) else o)
			eye = mp[0]
			look = mp[1]
	if c == cam and video:
		if not m.has("pose"):
			m["pose"] = [Transform3D(Basis.looking_at(look - eye, Vector3.UP), eye), fov]
		c.transform = m.pose[0]
		c.fov = float(m.pose[1])
		director.feel._apply_camera()
		return
	c.position = eye
	c.look_at(look)
	c.fov = fov


## The foe's-eye replay goes on the air (the 3D drawn, CUT in) when he takes his first step onto the rune (at the
## trigger at the latest); it ends pov.after_s after the trigger (_over).
func _video_step(m: Dictionary) -> void:
	var r: RuneFx = ms.get("rune")
	if bool(m.get("pov", false)) and not bool(ms.cut) and r != null and r.carved_f > 0:
		var walking := dummy != null and is_instance_valid(dummy) and dummy.move_world.length() > 0.0
		if walking or r.trig_f > 0:
			ms.cut = true
			_on_air = true
	super._video_step(m)


## The glyph's size on the screen of a still (bible 4.5 readable within 8 m; 10.1: a drawn glyph at 15% of the foe's
## screen height): its cells' extent projected through the capture camera.
func _shoot(tile: String, crop: String) -> void:
	var r: RuneFx = ms.get("rune")
	if r != null and cap_cam != null and not r.cells.is_empty():
		var lo := Vector2(INF, INF)
		var hi := Vector2(-INF, -INF)
		var cell := float(r.P.cell)
		for c: Dictionary in r.cells:
			var q: Vector2 = c.p
			for d: Vector2 in [Vector2(-0.5, -0.5), Vector2(0.5, 0.5), Vector2(-0.5, 0.5), Vector2(0.5, -0.5)]:
				var w := r.C + r.basis * Vector3(q.x + d.x * cell, 0.0, q.y + d.y * cell)
				if cap_cam.is_position_behind(w):
					continue
				var s := cap_cam.unproject_position(w)
				lo = Vector2(minf(lo.x, s.x), minf(lo.y, s.y))
				hi = Vector2(maxf(hi.x, s.x), maxf(hi.y, s.y))
		var h := float(cap_vp.size.y)
		_glyph_json(tile, {"w_px": int(hi.x - lo.x), "h_px": int(hi.y - lo.y), "h_pct": 100.0 * (hi.y - lo.y) / h,
			"w_pct": 100.0 * (hi.x - lo.x) / float(cap_vp.size.x), "dist_m": cap_cam.global_position.distance_to(r.C)})
		print("GLYPH %s w=%d px h=%d px (%.1f%% of the screen height, %.1f%% of its width) at %.1f m" % [tile, int(hi.x - lo.x), int(hi.y - lo.y),
			100.0 * (hi.y - lo.y) / h, 100.0 * (hi.x - lo.x) / float(cap_vp.size.x), cap_cam.global_position.distance_to(r.C)])
	await super._shoot(tile, crop)


## Adds a still's glyph size to SHOT_DIR/rune_glyph.json (kept across runs: ONLY= runs fill it school by school).
func _glyph_json(tile: String, g: Dictionary) -> void:
	if shot_dir == "":
		return
	var path := shot_dir.path_join("rune_glyph.json")
	var all: Dictionary = {}
	if FileAccess.file_exists(path):
		var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if v is Dictionary:
			all = v
	all[tile] = g
	var fa := FileAccess.open(path, FileAccess.WRITE)
	if fa != null:
		fa.store_string(JSON.stringify(all, "  ", true))


# ------------------------------------------------------------------------------------------------ the set

## The night academy round the lab's stage (bible 8.2: shot in the academy, not a bare floor): a night sky, halls and
## towers beyond the wall, marble columns by the lane (drawing only), torches on the wall's pilasters.
func _dress() -> void:
	var st: Dictionary = _rl.set
	for pr: Array in st.props:
		var v := VoxelArt.make(String(pr[0]))
		if v == null:
			continue
		add_child(v)
		var p: Array = pr[1]
		v.position = Vector3(float(p[0]), float(p[1]), float(p[2]))
		v.rotation.y = float(pr[2])
	for cl: Array in st.columns:
		var v := VoxelArt.make("ac_column")
		if v != null:
			add_child(v)
			v.position = Vector3(float(cl[0]), 0.0, float(cl[1]))
	var wz := float(VfxData.dict(STAGE).target_z) - float(st.wall_back_m)
	for x: float in st.torch_x:
		for sgn: float in [-1.0, 1.0]:
			var mount := Node3D.new()
			add_child(mount)
			mount.position = Vector3(x * sgn, Tuning.f("court.torch_y_m"), wz + float(st.torch_out_m))
			var t := VoxelArt.make("ac_torch")
			if t != null:
				mount.add_child(t)
			var l := OmniLight3D.new()
			l.light_color = Color(String(st.torch_color))
			l.light_energy = Tuning.f("court.torch_energy")
			l.omni_range = Tuning.f("court.torch_range_m")
			l.position = Vector3(0, float(st.torch_light_up_m), float(st.torch_light_out_m))
			mount.add_child(l)


## The night sky over the academy (on the lab's own environment, made by the lab's stage).
func _sky() -> void:
	var st: Dictionary = _rl.set
	for n: Node in get_children():
		if n is WorldEnvironment:
			var e: Environment = (n as WorldEnvironment).environment
			var sky := Sky.new()
			var sm := ProceduralSkyMaterial.new()
			sm.sky_top_color = Color(String(st.sky_top))
			sm.sky_horizon_color = Color(String(st.sky_horizon))
			sm.ground_bottom_color = Color(String(st.ground_bottom))
			sm.ground_horizon_color = Color(String(st.ground_horizon))
			sky.sky_material = sm
			e.background_mode = Environment.BG_SKY
			e.sky = sky


## The video's caption: the rune's game name.
func _captions() -> void:
	var cp: Dictionary = _rl.caption
	_cap_layer = CanvasLayer.new()
	add_child(_cap_layer)
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	box.offset_top = -float(cp.bottom_px) - float(cp.size) - float(cp.sub_size) - 12.0
	box.offset_bottom = -float(cp.bottom_px) + float(cp.sub_size)
	_cap_layer.add_child(box)
	_cap_name = Label.new()
	_cap_sub = Label.new()
	for l: Label in [_cap_name, _cap_sub]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
		box.add_child(l)
	_cap_name.add_theme_font_override("font", load(String(cp.font)) as FontFile)
	_cap_name.add_theme_font_size_override("font_size", int(cp.size))
	_cap_name.add_theme_constant_override("outline_size", 8)
	_cap_name.add_theme_color_override("font_color", Color("#f3ead2"))
	_cap_sub.add_theme_font_override("font", load(String(cp.sub_font)) as FontFile)
	_cap_sub.add_theme_font_size_override("font_size", int(cp.sub_size))
	_cap_sub.add_theme_constant_override("outline_size", 6)
	_cap_sub.add_theme_color_override("font_color", Color("#c9c2b0"))
