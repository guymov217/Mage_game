extends "res://tests/vfx_bolts.gd"
## The BEAM lab (main.gd -- --probe vfx_beam; bible 4.3, 8.2): every MVP school's Ray on the VFX lab's stage (a real caster
## whose wand arm follows the beam, stone and wood Breakables and a real dummy wizard that take every 0.1 s tick through
## their own damage paths). The contact is a real ray into the world, so the beam stops on whatever it meets.
##   VFX_SCENE=matrix   (stills, quick) per school, a Ray at the dummy: the same tiles as the reel's (reel_caps) but the
##                      contacts, from one held beam: beam_<school>_<what>.png in SHOT_DIR, beam_names.json (the game's
##                      names), beam_costs_<run>.json (measured cost) and beam_ladder_<run>.json (the gate, below)
##   VFX_SCENE=reel     (video) per school: foe_s of the foe's own view (his magister camera: the charge, the strike coming
##                      at him, the beam on his chest), then the side view: the beam follows the aim from the dummy across
##                      the wood to the stone, then the button comes up (or, for some schools, the mana runs out: the beam
##                      thins and the wand's glow flickers down), the retract and tail_s of dissipation; captioned with the
##                      spell's name. Its stills (the matrix and contact sheets) come from the same run.
## The gate (bible 1.1, 2.3; vfx.beam.gate): on the sustain still from the lab camera and from the foe's, the beam's own
## pixels (changed from the reference frame without it, and inside the bible's mask) are measured: median L* and the share
## over L* 95. A sustain frame over 5% fails the run (GATE FAIL, exit 1).
##   VFX_SCENE=costs    (headless) the matrix run without pictures: prints COST lines per school
## Names come from the grammar (Grammar.spell_name: school adjective + the form's noun), never written here.

const BEAM := "vfx.beam.lab"

var _bl: Dictionary = {}
var _names := {}
var _costs := {}
var _caption: Label = null
var _sub: Label = null
var _seg := -1
var _seg_start := 0
var _seg_fx: BeamFx = null
var _last_body_t := -100.0
var _last_wound_t := -100.0
var _last_blow_t := -100.0
var _blow_col: Object = null
var _reel_schools: Array = []
var _reel_caps: Array = []
## FRAMES_DIR: the reel writes its frames as PNGs there instead of through --write-movie, and a run that was cut short
## resumes: frames already on disk are simulated without drawing (the lab is seeded), drawing restarts at the first gap.
var _fdir := OS.get_environment("FRAMES_DIR")
var _resume_f := 0
var _ladder := {}                  # school -> {tile: {med_L, over95, n}}
var _gate_fail := false


func _ready() -> void:
	var wanted := scene
	if wanted == "costs":
		scene = "matrix"
	super._ready()
	_bl = BeamFx.dat(BEAM)
	_back_wall()
	for sc: String in VfxData.arr("vfx.mvp_schools"):
		_names[sc] = Grammar.spell_name(sc, "", "beam", false, "", RecognitionResult.Size.MEDIUM)
	match scene:
		"matrix":
			moments = _matrix()
		"reel":
			moments = []
			_make_captions()
			if shot_dir != "":
				_make_capture()
				director.camera = cam
			if _fdir != "":
				# (from the last frame on disk: it may be half written, so it is drawn again)
				_resume_f = _last_frame_on_disk()
				RenderingServer.frame_post_draw.connect(_save_frame)
				print("RESUME at frame %d" % _resume_f)
			_reel_schools = []
			for sc: String in VfxData.arr("vfx.mvp_schools"):
				if OS.get_environment("ONLY") == "" or (OS.get_environment("ONLY").split(",") as Array).has(sc):
					_reel_schools.append(sc)
	var only := OS.get_environment("ONLY")
	if only != "" and scene == "matrix":
		var keep := []
		for m: Dictionary in moments:
			for o: String in only.split(","):
				if String(m.name).begins_with(o):
					keep.append(m)
					break
		moments = keep
	if shot_dir != "":
		var fa := FileAccess.open(shot_dir.path_join("beam_names.json"), FileAccess.WRITE)
		fa.store_string(JSON.stringify(_names, " "))
	print("VFX BEAM scene=%s moments=%d names=%s" % [scene, moments.size(), _names])


## The Academy's wall behind the targets is drawn by the lab with no body: a beam swept between the targets must stop on
## it (the stage's wall art stands there), so the beam lab gives it one (stone), the same in headless runs.
func _back_wall() -> void:
	var bw: Dictionary = _bl.back_wall
	var body := StaticBody3D.new()
	body.name = "BackWall"
	body.collision_layer = VoxelPart.LAYER_WORLD
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(float(bw.width_m), float(bw.height_m), float(bw.depth_m))
	cs.shape = bs
	body.add_child(cs)
	body.position = Vector3(0, float(bw.height_m) * 0.5, float(_st.target_z) - float(bw.behind_m))
	add_child(body)


# ------------------------------------------------------------------------------------------------ the stills

func _matrix() -> Array:
	var out := []
	for sc: String in VfxData.arr("vfx.mvp_schools"):
		var caps := []
		for c: Dictionary in _bl.reel_caps:
			if c.has("surface"):
				continue
			var q := c.duplicate()
			q["beat"] = "" if String(c.beat) == "start" else String(c.beat)
			q["tile"] = "beam_%s_%s" % [sc, String(c.tile)]
			caps.append(q)
		caps.append({"beat": "impact", "after": int(_bl.contact_after_f), "cam": "contact", "tile": "beam_%s_contact_body" % sc})
		caps.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _cap_order(a) < _cap_order(b))
		out.append({"name": sc + "_body", "setup": "dummy", "settle_s": float(_bl.settle_s),
			"play": [sc, 1, 1.0, "", "body", {"hold_s": float(_bl.still_hold_s)}], "caps": caps})
	return out


## A still's place in time for ordering (the beats in their order, then its frames after it).
func _cap_order(c: Dictionary) -> int:
	var rank := {"": 0, "start": 0, "release": 1, "impact": 2, "stop": 3}
	return int(rank.get(String(c.beat), 0)) * 1000 + int(c.after)


func _play(m: Dictionary) -> void:
	ms.played = true
	var p: Array = m.play
	ms.fx = [play_beam(String(p[0]), String(p[4]), p[5])]


## One Ray from the caster's wand at `target`; `extra` overrides (hold_s, mana_s, aim_fn...).
func play_beam(school: String, target: String, extra := {}) -> BeamFx:
	var to := target_point(target)
	caster.aim_point = to
	var opts := {"school": school, "form": "beam", "size": 1, "charge": 1.0, "from": caster.tip(), "to": to,
		"surface": _surface_of(target), "tip": caster.tip, "hold_frames": int(_bl.hold_frames),
		"aim_fn": func(_t: float) -> Vector3: return to,
		"contact_fn": _ray,
		"on_impact": _beam_struck}
	opts.merge(extra, true)
	_last_body_t = -100.0
	_last_wound_t = -100.0
	_last_blow_t = -100.0
	_blow_col = null
	return BeamFx.play(director, opts)


## The world under the beam: a ray from its origin; the surface is what it meets (a Breakable's kind, a wizard's part,
## the floor). The caster's own body never stops his beam.
func _ray(origin: Vector3, dir: Vector3, max_m: float) -> Dictionary:
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(origin, origin + dir * max_m)
	var ex: Array[RID] = []
	if caster != null and caster.f != null:
		for p in caster.f.parts:
			if p is CollisionObject3D and is_instance_valid(p):
				ex.append((p as CollisionObject3D).get_rid())
	q.exclude = ex
	var hit := space.intersect_ray(q)
	for _i in int(_bl.ray_skips):
		# (loose chips and splinters flying through the beam do not stop it: it goes on to what they broke off)
		if hit.is_empty() or not (hit.collider is RigidBody3D) or hit.collider is VoxelPart:
			break
		ex.append((hit.collider as CollisionObject3D).get_rid())
		q.exclude = ex
		hit = space.intersect_ray(q)
	if hit.is_empty():
		return {"hit": false, "point": origin + dir * max_m, "normal": -dir, "surface": "none", "collider": null}
	var col: Object = hit.collider
	var surf := "floor"
	if col is Node and (col as Node).name == "BackWall":
		surf = "stone"
	elif col is Breakable:
		surf = String((col as Breakable).kind)
		if surf != "wood":
			surf = "stone"
	elif col is VoxelPart:
		surf = "body"
	return {"hit": true, "point": hit.position, "normal": hit.normal, "surface": surf, "collider": col}


## Every 0.1 s tick: the thing under the contact takes it through its own path (stone and wood: Breakable.struck; the
## dummy: a HitEvent through HitQueue, at most every body_every_s, and the wound surface every wound_every_s).
func _beam_struck(fx: SpellFx, at: Vector3, n: Vector3, J: float) -> void:
	var bf := fx as BeamFx
	var table := VfxData.dict("vfx.lab.hit_J")
	# (a tick is vfx.beam.tick_J_k of a medium bolt's blow on that target: the share of the beam's own J it was given)
	var k := J / maxf(bf.J, 0.001)
	var col: Object = bf.contact.get("collider", null)
	match String(bf.contact.get("surface", "none")):
		"stone", "wood":
			# (a held beam chips its target once every blow_every_s, not every tick: a blow knocks a chunk out, and a
			# chunk a tick would drill a hole the beam then shines through)
			if col != _blow_col:
				_blow_col = col
				_last_blow_t = t
			if t - _last_blow_t < float(_bl.blow_every_s):
				return
			_last_blow_t = t
			if col is Breakable and is_instance_valid(col) and not (col as Breakable).broken:
				(col as Breakable).struck(at, float(table.get(String(bf.contact.surface), 40.0)) * k, bf.beam_dir)
		"body":
			if t - _last_body_t >= float(_bl.body_every_s):
				_last_body_t = t
				_hit_body_beam(bf, at, float(table.body) * k * float(_bl.body_every_s) / VfxData.f("vfx.form.beam.flower_every_s"))


func _hit_body_beam(fx: BeamFx, at: Vector3, J: float) -> void:
	if dummy == null or dummy.f == null or HitQueue.current == null:
		return
	var best: VoxelPart = null
	var bd := INF
	for p in dummy.f.parts:
		var vp := p as VoxelPart
		if vp == null or not is_instance_valid(vp):
			continue
		var d := vp.global_position.distance_to(at)
		if d < bd:
			bd = d
			best = vp
	if best == null:
		return
	var ev := HitEvent.new()
	ev.kind = {"fire": "burn", "ice": "stab", "air": "cut", "telekinesis": "push"}.get(fx.school, "blunt")
	ev.school = fx.school
	ev.spell_name = String(_names.get(fx.school, ""))
	ev.point = at
	ev.normal = -fx.beam_dir
	ev.velocity = fx.beam_dir * fx.speed
	ev.mass_kg = J / maxf(fx.speed, 0.001)
	var el: Dictionary = Grammar.element(fx.school)
	ev.heat = float(el.heat)
	ev.wet = float(el.wet)
	ev.charge_e = float(el.charge)
	HitQueue.current.push(ev, dummy.f, best, J, at)
	if t - _last_wound_t >= float(_bl.wound_every_s):
		_last_wound_t = t
		director.body_hit(fx, best, at, -fx.beam_dir)


func _surface_of(target: String) -> String:
	return {"stone": "stone", "wood": "wood", "body": "body", "floor": "floor"}.get(target, "none")


func _pose(c: Camera3D, which: String, m: Dictionary) -> void:
	var cams: Dictionary = _bl.cams
	match which:
		"wide", "strike", "reel":
			var cc: Dictionary = cams[which]
			var e: Array = cc.eye
			var l: Array = cc.look
			var eye := Vector3(float(e[0]), float(e[1]), float(e[2]))
			var look := Vector3(float(l[0]), float(l[1]), float(l[2]))
			if which != "reel" and m.has("play"):
				# (the wide shots look along the lane toward the struck target)
				var tp := target_point(String((m.play as Array)[4]))
				look.x = lerpf(look.x, tp.x, 0.35)
			c.position = eye
			c.look_at(look)
			c.fov = float(cc.fov)
		"contact":
			var cc: Dictionary = cams.contact
			var fx := (_seg_fx if scene == "reel" and is_instance_valid(_seg_fx) else _first_fx()) as BeamFx
			var at := target_point(String((m.play as Array)[4]))
			if fx != null and bool(fx.contact.get("hit", false)):
				at = fx.contact.point
			# (beside the beam, a step back along it from the contact: the beam comes in past the camera's shoulder)
			var bd: Vector3 = fx.beam_dir if fx != null else (at - caster.tip()).normalized()
			var side := bd.cross(Vector3.UP)
			side = side.normalized() if side.length() > 0.001 else Vector3.RIGHT
			var sgn := float((cc.side_sign as Dictionary).get(String((m.play as Array)[4]), 1.0))
			c.position = at - bd * float(cc.dist_m) + side * float(cc.side_m) * sgn + Vector3.UP * float(cc.up_m)
			c.look_at(at + Vector3(0, float(cc.look_up_m), 0))
			c.fov = float(cc.fov)
		_:
			super._pose(c, which, m)


func _process(dt: float) -> void:
	_aim_arm()
	if scene == "reel":
		_reel_process(dt)
		return
	super._process(dt)


## The caster's casting pose: his wand arm raised and held along the aim for the whole beam (the hand on the line from his
## shoulder to what the beam touches, so the wand points down the beam), or at the orb's aim while it charges.
func _aim_arm() -> void:
	for v: Variant in director.effects:
		if v is BeamFx and is_instance_valid(v) and not (v as BeamFx).done:
			var bf := v as BeamFx
			caster.aim_point = bf.to
			return


func _end_moment() -> void:
	var fx := _first_fx() as BeamFx
	if fx != null:
		_note_cost(fx)
	super._end_moment()


func _note_cost(fx: BeamFx) -> void:
	var prev: Dictionary = _costs.get(fx.school, {})
	var p := fx.peak.duplicate()
	for k: String in prev:
		p[k] = maxi(int(p.get(k, 0)), int(prev[k]))
	_costs[fx.school] = p
	print("COST %s %s" % [fx.school, JSON.stringify(p)])


func _done() -> void:
	if shot_dir != "":
		# (one file per run: a run may cover one school; the sheets tool merges them)
		var tag := OS.get_environment("ONLY").replace(",", "_") if OS.get_environment("ONLY") != "" else "all"
		var fa := FileAccess.open(shot_dir.path_join("beam_costs_%s.json" % tag), FileAccess.WRITE)
		fa.store_string(JSON.stringify({"budget": BeamFx.dat("vfx.beam.budget"), "schools": _costs}, " "))
		var fl := FileAccess.open(shot_dir.path_join("beam_ladder_%s.json" % tag), FileAccess.WRITE)
		fl.store_string(JSON.stringify({"gate": BeamFx.dat("vfx.beam.gate"), "schools": _ladder}, " "))
	var failed := _gate_fail
	super._done()
	if failed:
		print("GATE FAIL: a sustain frame has more than %.0f%% of the beam's pixels over L* 95 (bible 1.1)" % (float((BeamFx.dat("vfx.beam.gate") as Dictionary).over95_max) * 100.0))
		get_tree().quit(1)


# ------------------------------------------------------------------------------------------------ the reel

func _make_captions() -> void:
	var cl := CanvasLayer.new()
	add_child(cl)
	var cp: Dictionary = _bl.caption
	_caption = Label.new()
	_caption.add_theme_font_size_override("font_size", int(cp.size_px))
	_caption.add_theme_color_override("font_color", Color(0.96, 0.93, 0.86))
	_caption.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	_caption.add_theme_constant_override("outline_size", 8)
	_caption.position = Vector2(float(cp.margin_px), float(cp.margin_px))
	cl.add_child(_caption)
	_sub = Label.new()
	_sub.add_theme_font_size_override("font_size", int(cp.sub_px))
	_sub.add_theme_color_override("font_color", Color(0.75, 0.78, 0.85))
	_sub.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	_sub.add_theme_constant_override("outline_size", 6)
	_sub.position = Vector2(float(cp.margin_px), float(cp.margin_px) + float(cp.size_px) * 1.3)
	cl.add_child(_sub)


## The sweep: on the dummy (the foe's view looks at it coming), then across the wood to the stone (bible 4.3: the beam follows the aim within
## beam.follow_deg_per_s). `tt`: the effect's time; `fire_s`: when it fired.
func _sweep_at(tt: float, fire_s: float) -> Vector3:
	var sw: Dictionary = _bl.sweep
	var pts: Array = []
	for tg: String in sw.targets:
		pts.append(target_point(tg))
	var a := tt - fire_s - float(sw.start_hold_s)
	if a <= 0.0:
		return pts[0]
	var leg := float(sw.move_s) + float(sw.mid_hold_s)
	for i in range(1, pts.size()):
		if a < leg:
			var u := clampf(a / float(sw.move_s), 0.0, 1.0)
			u = u * u * (3.0 - 2.0 * u)
			return (pts[i - 1] as Vector3).lerp(pts[i], u)
		a -= leg
	return pts.back()


func _last_frame_on_disk() -> int:
	var last := -1
	for fn: String in DirAccess.get_files_at(_fdir):
		if fn.begins_with("f_") and fn.ends_with(".png"):
			last = maxi(last, int(fn.substr(2, 5)))
	return maxi(last, 0)


func _save_frame() -> void:
	if _seg < 0 or _frames < _resume_f or not RenderingServer.render_loop_enabled:
		return
	var img := get_viewport().get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	img.save_png(_fdir.path_join("f_%05d.png" % _frames))
	if _frames % 10 == 0:
		print("FRAME %d" % _frames)


func _reel_process(dt: float) -> void:
	t += dt
	_frames += 1
	if _fdir != "":
		RenderingServer.render_loop_enabled = (_frames >= _resume_f and t >= WARMUP_S) or _capturing   # (the warm-up is not drawn)
	ward.step(dt)
	_report()
	if t < WARMUP_S:
		return
	var schools: Array = _reel_schools
	if _seg < 0 or _seg_over():
		if _seg >= 0:
			print("COST %s %s" % [String(schools[_seg]), JSON.stringify(_costs.get(String(schools[_seg]), {}))])
		_seg += 1
		if _seg >= schools.size():
			print("CUT out frame %d" % _frames)
			_done()
			return
		_begin_seg(String(schools[_seg]))
	# (the foe's own view first: the charge, the strike coming at him and the beam on his chest; then the side view)
	var foe := float(_frames - _seg_start) < float(_bl.foe_s) * float(_bl.movie_fps)
	_pose(cam, "victim" if foe else "reel", {})
	_sub.text = _sub_text(foe)
	director.feel._apply_camera()
	if _seg_fx != null and is_instance_valid(_seg_fx):
		_costs[_seg_fx.school] = _seg_fx.peak.duplicate()
	if OS.get_environment("BEAM_DBG") != "" and _seg_fx != null and is_instance_valid(_seg_fx) and _frames % 3 == 0:
		# (BEAM_DBG=1: what the beam touches, every third frame)
		print("CONTACT frame %d f=%d hit=%s on %s at %s front=%.2f" % [_frames, _seg_fx.f, _seg_fx.contact.get("hit"), _seg_fx.contact.get("surface"), _seg_fx.contact.get("point"), _seg_fx.front])
	_reel_stills()


## A segment ends tail_s after the beam has retracted into the wand (the dissipation plays; no dead time after it).
func _seg_over() -> bool:
	if _seg_fx == null or not is_instance_valid(_seg_fx) or _seg_fx.done:
		return true
	var ret := int(VfxData.dict("vfx.form.beam.frames").retract)
	return _seg_fx.f >= _seg_fx.stop_f + ret + int(round(float(_bl.tail_s) * 60.0))


var _mana_out := false
var _foe_centre := Vector2.ZERO


func _sub_text(foe: bool) -> String:
	if foe:
		return "the foe's view, 12 m"
	return "beam: the mana runs out" if _mana_out else "beam: the button comes up"


## The matrix's stills, taken from the reel's own run (one render per school gives the video and every tile): each when
## the effect reaches its frame (60-fps frames from the beam's own beats), through the capture viewport.
func _reel_stills() -> void:
	if cap_vp == null or _capturing or _seg_fx == null or not is_instance_valid(_seg_fx):
		return
	var fx := _seg_fx
	for c: Dictionary in _reel_caps:
		if bool(c.get("done", false)):
			continue
		var base := -1
		match String(c.beat):
			"start":
				base = 0
			"release":
				base = fx.fire_f
			"impact":
				base = fx.reach_f
			"stop":
				base = fx.stop_f
		if base < 0 or fx.f < base + int(c.after):
			return
		if c.has("surface") and not (bool(fx.contact.get("hit", false)) and String(fx.contact.get("surface", "")) == String(c.surface)):
			# (a contact still waits for the beam to be on its surface: the sweep may be between targets)
			if fx.f > base + int(c.after) + int(_bl.cap_wait_f):
				c.done = true
				print("MISSED %s: the beam was not on %s" % [String(c.tile), String(c.surface)])
			return
		c.done = true
		var tile := "beam_%s_%s" % [fx.school, String(c.tile)]
		if not RenderingServer.render_loop_enabled:
			if FileAccess.file_exists(shot_dir.path_join(tile + ".png")):
				return
			RenderingServer.render_loop_enabled = true   # (a still the cut-short run never took: draw this one frame)
		var look := String(_bl.wide_look) if String(c.cam) == "wide" else String(fx.contact.get("surface", "stone"))
		var m := {"play": [fx.school, 1, 1.0, "", look, {}]}
		_pose(cap_cam, String(c.cam), m)
		director.camera = cap_cam
		fx._beam_draw(cap_cam.global_position if cap_cam.is_inside_tree() else cap_cam.position)
		_shoot(tile, String(c.get("crop", "")))
		director.camera = cam
		return


func _begin_seg(sc: String) -> void:
	director.clear()
	_reset_stone()
	_respawn_dummy()
	Engine.time_scale = 1.0
	_seg_start = _frames
	_mana_out = (_bl.reel_mana_schools as Array).has(sc)
	var extra := {"hold_s": float(_bl.reel_hold_s), "hold_frames": int(_bl.hold_frames)}
	if _mana_out:
		extra["mana_s"] = float(_bl.reel_mana_s)
		extra["hold_s"] = Tuning.f("spell.duration_s.beam")
	var fire_s := float(VfxData.at("vfx.size.form_frames", 1) + int(_bl.hold_frames)) / 60.0
	extra["aim_fn"] = func(tt: float) -> Vector3: return _sweep_at(tt, fire_s)
	_seg_fx = play_beam(sc, String((_bl.sweep as Dictionary).targets[0]), extra)
	_reel_caps = []
	for c: Dictionary in _bl.reel_caps:
		_reel_caps.append(c.duplicate())
	_caption.text = String(_names[sc])
	_sub.text = _sub_text(true)
	print("CUT in frame %d (%s) %s" % [_frames, sc, _names[sc]])


func _shoot(tile: String, crop: String) -> void:
	if headless:
		# (the costs run: no pictures, the moments still play out beat by beat)
		print("CAPTURE %s fx.f=%d" % [tile, _first_fx().f if _first_fx() != null else -1])
		return
	# (a SubViewport left at UPDATE_ONCE after its one draw ignores a second UPDATE_ONCE: two stills on following frames
	# would get the first one's picture; DISABLED first makes every request a change)
	cap_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	if not headless:
		# (the capture view shows the pose of the frame before: it is drawn once with the new pose, then taken)
		_capturing = true
		cap_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw
		cap_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	if OS.get_environment("BEAM_DBG") != "":
		print("SHOT %s cam=%s fwd=%s" % [tile, cap_cam.global_position, -cap_cam.global_basis.z])
	var fx := (_seg_fx if scene == "reel" else _first_fx()) as BeamFx
	await super._shoot(tile, "")
	var centre := Vector2.ZERO
	if fx != null and tile.contains("_foe_"):
		# (the foe's crop: 1:1 pixels from the caster's wand down the beam to his own shoulders. Beam fix round 3: centred
		# on the beam's midpoint the window fell off his screen's edge (the contact is right in front of his camera) and,
		# for earth, onto the stone block beside him; it was also projected before super._shoot had put the capture
		# camera on him, through the previous still's camera. The wand tip at crop_tip_at of the window frames the
		# caster, the beam and him)
		var cp0: Array = _bl.crop_px
		var at: Array = _bl.crop_tip_at
		var tip_px := cap_cam.unproject_position(fx.tip())
		centre = tip_px + Vector2((0.5 - float(at[0])) * float(cp0[0]), (0.5 - float(at[1])) * float(cp0[1]))
	if shot_dir == "":
		return
	if tile.contains("_foe_") and fx != null:
		var img := Image.load_from_file(shot_dir.path_join(tile + ".png"))
		if tile.ends_with("_foe_strike"):
			_foe_centre = centre
		elif tile.ends_with("_foe_sustain") and _foe_centre != Vector2.ZERO:
			# (beam fix round 2: his camera and the caster are where they were at the strike (the sweep holds on him), so
			# the sustain is cropped in the strike's window and the two foe columns frame the same place)
			centre = _foe_centre
		if img != null:
			var cp: Array = _bl.crop_px
			var w := int(cp[0])
			var h := int(cp[1])
			var x := clampi(int(centre.x) - w / 2, 0, img.get_width() - w)
			var y := clampi(int(centre.y) - h / 2, 0, img.get_height() - h)
			img.get_region(Rect2i(x, y, w, h)).save_png(shot_dir.path_join(tile + "_crop.png"))
	# (beam fix round 2: the foe's camera follows him, and he is pushed by the beam, so his reference frame no longer lines
	# up with his sustain still and the diff measured the floor; the gate is taken from the fixed lab camera only)
	for pair: Array in [["_sustain", "_ref"]]:
		if tile.ends_with(String(pair[0])) and not tile.contains("_foe_"):
			_measure(tile, tile.trim_suffix(String(pair[0])) + String(pair[1]), fx)
			break


## The gate on a sustain still (bible 1.1, 2.3; vfx.beam.gate): the beam's own pixels, those changed from the reference
## frame without it by more than diff_min and inside the bible's mask (L* > mask_L, or chroma > mask_C with L* > mask_C_L);
## their median L* and the share over L* 95. Over over95_max fails the run.
func _measure(tile: String, ref_tile: String, fx: BeamFx) -> void:
	var a := Image.load_from_file(shot_dir.path_join(tile + ".png"))
	var b := Image.load_from_file(shot_dir.path_join(ref_tile + ".png"))
	if a == null or b == null or a.get_size() != b.get_size():
		print("LADDER %s: no reference %s" % [tile, ref_tile])
		return
	var res := ladder(a, b, BeamFx.dat("vfx.beam.gate"))
	var sc := fx.school if fx != null else tile
	if not _ladder.has(sc):
		_ladder[sc] = {}
	(_ladder[sc] as Dictionary)[tile] = res
	var g: Dictionary = BeamFx.dat("vfx.beam.gate")
	var bad := float(res.over95) > float(g.over95_max)
	if bad:
		_gate_fail = true
	print("LADDER %s med_L=%.1f over95=%.1f%% px=%d %s" % [tile, float(res.med_L), float(res.over95) * 100.0, int(res.n), "FAIL" if bad else "ok"])


static func _lin(c: float) -> float:
	return c / 12.92 if c <= 0.04045 else pow((c + 0.055) / 1.055, 2.4)


static func _lab_f(x: float) -> float:
	return pow(x, 1.0 / 3.0) if x > 0.008856 else 7.787 * x + 16.0 / 116.0


## CIELAB (D65) of an sRGB colour.
static func lab_of(c: Color) -> Vector3:
	var r := _lin(c.r)
	var gg := _lin(c.g)
	var bb := _lin(c.b)
	var x := (r * 0.4124 + gg * 0.3576 + bb * 0.1805) / 0.95047
	var y := r * 0.2126 + gg * 0.7152 + bb * 0.0722
	var z := (r * 0.0193 + gg * 0.1192 + bb * 0.9505) / 1.08883
	var fx := _lab_f(x)
	var fy := _lab_f(y)
	var fz := _lab_f(z)
	return Vector3(116.0 * fy - 16.0, 500.0 * (fx - fy), 200.0 * (fy - fz))


static func ladder(img: Image, ref: Image, g: Dictionary) -> Dictionary:
	var ls: PackedFloat32Array = []
	var dmin := float(g.diff_min) / 255.0
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			var r := ref.get_pixel(x, y)
			if absf(c.r - r.r) + absf(c.g - r.g) + absf(c.b - r.b) <= dmin:
				continue
			var lab := lab_of(c)
			var ch := Vector2(lab.y, lab.z).length()
			if lab.x > float(g.mask_L) or (ch > float(g.mask_C) and lab.x > float(g.mask_C_L)):
				ls.append(lab.x)
	if ls.is_empty():
		return {"med_L": 0.0, "over95": 0.0, "n": 0}
	ls.sort()
	var over := 0
	for l in ls:
		if l > 95.0:
			over += 1
	return {"med_L": ls[ls.size() / 2], "over95": float(over) / float(ls.size()), "n": ls.size()}
