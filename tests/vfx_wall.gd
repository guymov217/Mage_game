extends "res://tests/vfx_bolts.gd"
## The WALL lab (main.gd -- --probe vfx_wall; bible 8.2, 4.4): every MVP school's Wall raised by a real wizard on the VFX
## lab's stage, 4.5 m in front of him, while his foe (the dummy wizard, 12 m away) fires three small earth bolts through
## it: the wall takes them (water, earth and ice stop them on their face; fire lets them through burning; air throws them
## up; telekinesis slows and bends them), drops to 66% and 33%, and breaks its school's way. Stills come from the bolt
## lab's off-screen capture viewport; the video is the window under --write-movie, with CUT markers for the edit.
##   VFX_SCENE=wall_matrix  per school the four beats: wall_<school>_<rise|hold|damaged|break>.png (seen three-quarters
##                          from the foe's side). Three lighter shots leave 32.5% standing in this view. The wall
##                          then expires. The reel and motion sheets show fatal third blows. Additional *_tail.png
##                          captures show the aftermath at the same delay for all six schools.
##   VFX_SCENE=wall_lineup  the six walls side by side, risen, from the foe's own magister camera 12 m away:
##                          wall_lineup.png
##   VFX_SCENE=wall_reel    (video) per school about 5 s: raised, struck three times, broken; captioned with the spells'
##                          names; each clip ends wall.lab.cut.after_s after its break's last exit (the wall's tail, every
##                          emitter, the bolts' dust) and holds hold_s on the clean floor (on a loaded machine one clip per
##                          run, ONLY=fire ... telekinesis, joined by tools/vfx_wall_edit.py)
##   VFX_SCENE=wall_sheet   (debug) per school a frame sheet of the hold and the break: sheet_<school>_<beat>_<frame>.png
## Every scene stands on the night academy (wall.lab.academy: the courtyard's sky, its arcaded wall with torches behind the
## caster, halls and towers beyond), so a wall's value is read against the setting, not a void.
## Every scene writes wall_names.json (the names from the grammar's own builder) into SHOT_DIR, and prints per wall a
## COST line (its peak cubes, voxels, draw calls, the emissive area at the foe's 12 m).
## ONLY=fire,ice: just these moments. SKIP_EXISTING=1: tiles already in SHOT_DIR are not shot again.
## The lab sets the blow's impulse via wall.lab instead of changing the spell's in-game durability.

const WL := "wall.lab"

var _wl: Dictionary = {}
var names := {}
var _cap_layer: CanvasLayer = null
var _cap_name: Label = null
var _cap_sub: Label = null
var _still_scale := 1.0
var _walls: Array = []              # every wall SpellFx of the moment
var _shots_done := 0
var _fresh_dummy := false           # (the foe stood up in _ready serves the first moment)
var _backdrop: Array = []           # the night academy's nodes (wall.lab.academy)


func _ready() -> void:
	_wl = WallFx.dict(WL)
	super._ready()
	# This is the WallFx choreography lab. It drives wall.watch() and the missile's on_impact callback below.
	# The common lab also installs a free-flying SolidPieces solver. That path replaces the bolt destination
	# and suppresses on_impact, so the same missile would fall through water or be diverted twice. Remove only
	# this lab's unused solver and drawer before casting. The wall's own real Breakable panels and rubble remain.
	for child: Node in get_children():
		if child is SolidDraw and (child as SolidDraw).src == solid:
			child.queue_free()
	solid.queue_free()
	_still_scale = director.feel.base_time_scale
	_set_scale(1.0)
	# (the targets row stands where the foe's camera looks through: the wall lab keeps only the two wizards)
	for n: Node3D in [stone, wood, ward]:
		if is_instance_valid(n):
			n.visible = false
			if n is CollisionObject3D:
				(n as CollisionObject3D).collision_layer = 0
	match scene:
		"wall_matrix":
			moments = _matrix()
		"wall_lineup":
			moments = _wlineup()
		"wall_sheet":
			moments = _wsheet()
		"wall_reel":
			moments = _wreel()
			video = true
			if cap_vp != null:
				cap_vp.queue_free()
				cap_vp = null
			get_viewport().disable_3d = false
			director.camera = cam
			_captions()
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
	_academy()
	_respawn_dummy()
	if scene == "wall_lineup" and caster != null:
		# (the lineup's walls are cast from behind each, 4.5 m back: the lab's one caster would stand inside one of them)
		caster.visible = false
	_write_names()
	print("VFX WALL scene=%s moments=%d video=%s" % [scene, moments.size(), video])


## The night academy behind the walls (the Duelling Courtyard's own kit and sky, scripts/ordan/courtyard.gd).
func _academy() -> void:
	if headless or OS.get_environment("NO_ACADEMY") != "":
		return
	var ac: Dictionary = _wl.academy
	var sk: Dictionary = ac.sky
	for c: Node in get_children() if OS.get_environment("NO_SKY") == "" else []:
		if c is WorldEnvironment:
			var e := (c as WorldEnvironment).environment
			var sky := Sky.new()
			var sm := ProceduralSkyMaterial.new()
			sm.sky_top_color = Color.html(String(sk.top))
			sm.sky_horizon_color = Color.html(String(sk.horizon))
			sm.ground_bottom_color = Color.html(String(sk.ground))
			sm.ground_horizon_color = Color.html(String(sk.horizon))
			sky.sky_material = sm
			e.background_mode = Environment.BG_SKY
			e.sky = sky
	# (the backdrop draws on its own render layer, which the lab's torch does not light: on the software renderer the
	# torch's light pairing with the backdrop crashed the capture when the dummy was respawned)
	var layer := int(ac.layer)
	for c: Node in get_children():
		if c is OmniLight3D:
			(c as OmniLight3D).light_cull_mask &= ~(1 << (layer - 1))
	var wz := float(_st.caster_z) + float(ac.wall_back_m)
	var wall := VoxelArt.make("ac_wall_long") if OS.get_environment("NO_BACKWALL") == "" else null
	if wall != null:
		wall.position = Vector3(0, 0, wz)
		wall.rotation.y = PI
		_on_layer(wall, layer)
		add_child(wall)
		_backdrop.append(wall)
	for tx: float in ac.torch_x_m if OS.get_environment("NO_TORCH") == "" else []:
		var t := VoxelArt.make("ac_torch")
		var mount := Node3D.new()
		add_child(mount)
		mount.position = Vector3(tx, Tuning.f("court.torch_y_m"), wz - float(ac.torch_out_m))
		mount.rotation.y = PI
		_backdrop.append(mount)
		if t != null:
			_on_layer(t, layer)
			mount.add_child(t)
		# (no light of their own: on the software renderer one more omni light in the lab's scenario crashed the
		# capture; the lab's own torch stands in for them)
	for spec: Array in ac.far if OS.get_environment("NO_FAR") == "" else []:
		var v := VoxelArt.make(String(spec[0]))
		if v == null:
			continue
		_on_layer(v, layer)
		add_child(v)
		_backdrop.append(v)
		var at: Array = spec[1]
		v.position = Vector3(float(at[0]), float(at[1]), wz + float(at[2]))
		v.rotation.y = float(spec[2])


## Set the layer before entering the world. Changing a paired mesh's layer can strand a Forward+ light pairing.
func _on_layer(n: Node, layer: int) -> void:
	if n is VisualInstance3D:
		(n as VisualInstance3D).layers = 1 << (layer - 1)
	for c: Node in n.get_children():
		_on_layer(c, layer)


# ------------------------------------------------------------------------------------------------ names

## The spell's game name, built by the grammar from its parts (school adjective + form noun).
static func spell_name(sc: String, form_: String, size: int) -> String:
	var sz: int = [RecognitionResult.Size.SMALL, RecognitionResult.Size.MEDIUM, RecognitionResult.Size.LARGE][clampi(size, 0, 2)]
	return Grammar.spell_name(sc, "", form_, false, "", sz)


func _write_names() -> void:
	for sc: String in VfxData.arr("vfx.mvp_schools"):
		names[sc] = spell_name(sc, "wall", 1)
	names["shot"] = spell_name(String(_wl.shot_school), "bolt", int(_wl.shot_size))
	if shot_dir != "":
		var fa := FileAccess.open(shot_dir.path_join("wall_names.json"), FileAccess.WRITE)
		if fa != null:
			fa.store_string(JSON.stringify(names, "  "))


# ------------------------------------------------------------------------------------------------ the scenes

func _matrix() -> Array:
	var out := []
	var cp: Dictionary = _wl.caps
	for sc: String in VfxData.arr("vfx.mvp_schools"):
		out.append({"name": sc, "setup": "dummy", "settle_s": float(_wl.settle_s), "school": sc, "shots": true,
			"caps": [{"beat": "impact", "after": int(cp.rise), "cam": "three_q", "tile": "wall_%s_rise" % sc},
				{"beat": "risen", "after": int(cp.hold), "cam": "three_q", "tile": "wall_%s_hold" % sc},
				{"beat": "hit3", "after": int(cp.damaged), "cam": "three_q", "tile": "wall_%s_damaged" % sc},
				{"beat": "break", "after": int(cp.break), "cam": "three_q", "tile": "wall_%s_break" % sc},
				{"beat": "break", "after": int(cp.tail), "cam": "three_q", "tile": "wall_%s_tail" % sc}],
			"linger_s": 0.1})
	return out


func _wlineup() -> Array:
	return [{"name": "lineup", "setup": "dummy", "settle_s": float(_wl.settle_s), "lanes": true,
		"caps": [{"beat": "risen", "after": int(_wl.lineup.after_risen), "cam": "wfoe", "tile": "wall_lineup"}], "linger_s": 0.1}]


## (debug) The hold and the break frame by frame, per school (VFX_SCENE=wall_sheet): the motion the video shows, as stills.
func _wsheet() -> Array:
	var out := []
	var sh: Dictionary = _wl.sheet
	for sc: String in VfxData.arr("vfx.mvp_schools"):
		var caps := []
		for k: int in sh.hold:
			caps.append({"beat": "risen", "after": int(_wl.caps.hold) + k, "cam": "three_q", "tile": "sheet_%s_hold_%02d" % [sc, k]})
		for k: int in sh["break"]:
			caps.append({"beat": "break", "after": k, "cam": "three_q", "tile": "sheet_%s_break_%02d" % [sc, k]})
		out.append({"name": sc, "setup": "dummy", "settle_s": float(_wl.settle_s), "school": sc, "shots": true, "caps": caps, "linger_s": 0.1})
	return out


func _wreel() -> Array:
	var out := []
	var shot := spell_name(String(_wl.shot_school), "bolt", int(_wl.shot_size))
	for sc: String in VfxData.arr("vfx.mvp_schools"):
		out.append({"name": sc, "setup": "dummy", "settle_s": float(_wl.settle_s), "school": sc, "shots": true,
			"cam": "three_q", "cut_in": "play", "title": spell_name(sc, "wall", 1), "sub": "%s x3" % shot})
	return out


# ------------------------------------------------------------------------------------------------ the run

func _set_scale(k: float) -> void:
	if video:
		return
	director.feel.base_time_scale = k
	Engine.time_scale = k


func wall_at() -> Vector3:
	return Vector3(0.0, 0.0, float(_st.caster_z) - float(_wl.wall_m))


func target_point(target: String) -> Vector3:
	if target == "wall":
		return wall_at()
	return super.target_point(target)


func _begin(m: Dictionary) -> void:
	_set_scale(1.0)
	_clear_rubble()
	_shots_done = 0
	if not _fresh_dummy and String(m.get("setup", "")) == "dummy":
		# (the first moment's foe was stood up before the first frame was drawn: respawning a wizard the renderer has
		# already paired with the lights crashed the software renderer once the academy stood behind him)
		_fresh_dummy = true
		m = m.duplicate()
		m.erase("setup")
	super._begin(m)
	if _cap_name != null:
		_cap_name.text = String(m.get("title", ""))
		_cap_sub.text = String(m.get("sub", ""))


func _play(m: Dictionary) -> void:
	ms.played = true
	_set_scale(_still_scale)
	if bool(m.get("lanes", false)):
		ms.fx = _play_walls()
	else:
		ms.fx = [play(String(m.school), "wall", 1, 1.0, "", "wall", {"hold_frames": int(_wl.hold_frames)})]
	_walls = ms.fx.duplicate()
	if String(m.get("cut_in", "")) == "play":
		print("CUT in frame %d (%s)" % [_frames, m.name])


## The lineup: six walls in a row 12 m in front of the foe's eye, each cast from 4.5 m behind it (its face to the foe).
func _play_walls() -> Array:
	var fxs := []
	var schools: Array = VfxData.arr("vfx.mvp_schools")
	var lu: Dictionary = _wl.lineup
	var L := float((VfxData.arr("vfx.form.wall.size_m"))[0])
	var pitch := L + float(lu.gap_m)
	var eye := foe_eye()
	var z := eye.z + float(lu.dist_m)
	# (the foe's own body stands in the middle of his view: the row parts round his sightline by foe_gap_m, so no wall
	# hides behind him; fix round 1)
	var tp := dummy.f.torso.global_position if dummy != null and dummy.f != null and dummy.f.torso != null else Vector3(float(_wl.foe_x), 0.0, float(_st.target_z))
	var xc := eye.x + (tp.x - eye.x) * (z - eye.z) / maxf(tp.z - eye.z, 0.01)
	var half := schools.size() / 2
	for i in schools.size():
		var side := -1.0 if i < half else 1.0
		var kk := float(half - 1 - i) if i < half else float(i - half)
		var x := xc + side * (float(lu.foe_gap_m) * 0.5 + L * 0.5 + kk * pitch)
		var to := Vector3(x, 0.0, z)
		var from := to + Vector3(0.0, caster.tip().y, float(_wl.wall_m))
		fxs.append(director.play({"school": schools[i], "form": "wall", "size": 1, "charge": 1.0, "from": from, "to": to,
			"surface": "none", "hold_frames": int(lu.hold_frames)}))
	return fxs


## The foe fires a small earth bolt at the caster through the wall (the lab's blow: a share of the wall's durability).
func _fire_at_wall(m: Dictionary, k: int) -> void:
	var w := _wall()
	if w == null or dummy == null or not is_instance_valid(dummy):
		return
	var to_a: Array = (_wl.shot_to as Array)[k % (_wl.shot_to as Array).size()]
	var to := Vector3(float(to_a[0]), float(to_a[1]), float(to_a[2]))
	dummy.aim_point = to
	var share := float(_wl.matrix_blow_share) if scene == "wall_matrix" else float(_wl.blow_share)
	var J := w.hp_max / WallFx.f("wall.damage_per_J") * share
	var wf := w
	var bolt := director.play({"school": String(_wl.shot_school), "form": "bolt", "size": int(_wl.shot_size), "charge": 1.0,
		"from": dummy.tip(), "to": to, "surface": "none", "hold_frames": int(_wl.shot_hold), "J": J,
		"on_impact": func(b: SpellFx, at: Vector3, _n: Vector3, J_: float) -> void:
			if is_instance_valid(wf.fx) and wf.school in ["water", "earth", "ice"] and at.distance_to(wf.origin) < float(wf.P.L):
				wf.hit(at, J_, b.school, b.aim)})
	w.watch(bolt)
	print("SHOT %d at wall frame %d (%s)" % [k, w.fx.f, m.name])


func _wall() -> WallFx:
	for v: Variant in _walls:
		if v != null and is_instance_valid(v) and (v as SpellFx).wall != null:
			return (v as SpellFx).wall
	return null


func _process(dt: float) -> void:
	if mi >= 0 and mi < moments.size() and bool(ms.get("played", false)) and bool(moments[mi].get("shots", false)):
		var w := _wall()
		var sh: Array = _wl.shots
		if w != null and _shots_done < sh.size() and w.fx.f >= int(sh[_shots_done]):
			_fire_at_wall(moments[mi], _shots_done)
			_shots_done += 1
	super._process(dt)


## The base lab lets a missed beat through at the end of a spell. Never label an empty floor as a damaged wall.
func _cap_due(c: Dictionary) -> bool:
	if not super._cap_due(c):
		return false
	if scene == "wall_matrix" and String(c.beat) == "hit3":
		var w := _wall()
		if w == null or w.hits.size() != 3 or w.state != 2 or w.break_f >= 0:
			push_error("Wall matrix needs three hits and a standing 33% wall at " + String(c.tile))
			set_process(false)
			get_tree().quit(1)
			return false
		print("WALL DAMAGED %s blows=%d hp=%.2f frame=%d" % [w.school, w.hits.size(), w.hp, w.fx.f])
	return true


## Keep the whole break and every emitter's tail. The hold starts after the final exit even if the effect outlives
## the expected duration (a clip that exceeds the exporter's time limit must fail rather than cut a visible tail).
func _over() -> bool:
	if not video:
		return super._over()
	if not bool(ms.played):
		return false
	var fx := _first_fx()
	var clear := (fx == null or fx.done) and _nothing_drawn()
	if clear:
		if float(ms.t_end) < 0.0:
			ms.t_end = t
			print("EXITS done frame %d (%s)" % [_frames, moments[mi].name])
		var cu: Dictionary = _wl.cut
		return t - float(ms.t_end) >= float(cu.after_s) + float(cu.hold_s)
	return false


## No effect still draws anything: every live effect (the bolts after their impact wait out their own end beat with
## nothing on screen) has no part left and none pending (fix round 2: the clip is not held on an empty floor for them).
func _nothing_drawn() -> bool:
	for e: Variant in director.effects:
		if e != null and is_instance_valid(e) and not (e as SpellFx).done:
			var sf := e as SpellFx
			if not sf.parts.is_empty() or not sf._pending.is_empty():
				return false
	return true


func _end_moment() -> void:
	_cost()
	if scene == "wall_lineup" and cap_cam != null and shot_dir != "":
		# (where each wall stands in the lineup picture, for its label: the foe's view mirrors the cast order)
		var px := {}
		for v: Variant in _walls:
			if v != null and is_instance_valid(v) and (v as SpellFx).wall != null:
				var w: WallFx = (v as SpellFx).wall
				var at := cap_cam.unproject_position(w.origin + Vector3.UP * float(w.P.H) * 0.5)
				px[w.school] = [at.x, at.y]
		var fa := FileAccess.open(shot_dir.path_join("wall_lineup_px.json"), FileAccess.WRITE)
		if fa != null:
			fa.store_string(JSON.stringify(px))
	super._end_moment()
	for v: Variant in _walls:
		if v != null and is_instance_valid(v) and (v as SpellFx).wall != null:
			(v as SpellFx).wall.dispose()
	for v: Variant in director.live_fx() if director.has_method("live_fx") else []:
		if is_instance_valid(v):
			(v as SpellFx).finish_now()


## Per wall: its peak cubes, voxels and draw calls, and its emissive area as the foe sees it at 12 m (bible 6.11).
func _cost() -> void:
	for v: Variant in _walls:
		if v == null or not is_instance_valid(v) or (v as SpellFx).wall == null:
			continue
		var w: WallFx = (v as SpellFx).wall
		print("COST %s cubes=%d voxels=%d draws=%d emissive_m2=%.3f overdraw_pct=%.2f" % [w.school, int(w.peak.cubes), int(w.peak.voxels),
			int(w.peak.draws), float(w.peak.emissive_m2), WallFx.overdraw_pct(float(w.peak.emissive_m2))])


func _clear_rubble() -> void:
	for p: Variant in Breakable.pieces.duplicate():
		if p != null and is_instance_valid(p):
			(p as Node).queue_free()
	Breakable.pieces.clear()
	for b: Variant in Breakable.all.duplicate():
		if b != null and is_instance_valid(b) and b != stone and b != wood:
			(b as Node).queue_free()
			Breakable.all.erase(b)


# ------------------------------------------------------------------------------------------------ the stage

func _respawn_dummy() -> void:
	if dummy != null and is_instance_valid(dummy):
		if Combat.current != null:
			Combat.current.fighters.erase(dummy.f)
		dummy.get_parent().remove_child(dummy)
		dummy.queue_free()
	var tz := float(_st.target_z)
	var cz := float(_st.caster_z)
	var x := float(_wl.foe_x)
	dummy = Wizard.spawn(self, Vector3(x, 0, tz), Vector3(x, 0, cz), Color.hex(Tuning.i("look.robe_b_hex") << 8 | 0xff), 1, "ice", "Dummy", "scholar")
	quiet_wand(dummy)
	wizards = [caster, dummy]


# ------------------------------------------------------------------------------------------------ cameras and captions

func _pose(c: Camera3D, which: String, m: Dictionary) -> void:
	if not which in ["three_q", "wfoe"]:
		super._pose(c, which, m)
		return
	var cams: Dictionary = _wl.cams
	var eye := Vector3.ZERO
	var look := Vector3.ZERO
	var fov := 50.0
	match which:
		"three_q":
			# (three-quarters from the foe's side: the face the foe sees, and the caster beyond it)
			var cc: Dictionary = cams.three_q
			var o := wall_at()
			eye = o + Vector3(float(cc.side_m), float(cc.up_m), -float(cc.foe_m))
			look = o + Vector3(0, float(cc.look_up_m), float(cc.look_back_m))
			fov = float(cc.fov)
		"wfoe":
			# the foe's own magister camera (the game's rig) looking at the row of walls 12 m from his eye
			var mp := magister_pose(dummy, caster.global_position)
			eye = mp[0]
			look = mp[1]
			fov = Tuning.f("camera.fov_deg")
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


## The video's caption: the wall's game name, and under it the name of the bolt that strikes it.
func _captions() -> void:
	var cp: Dictionary = _wl.caption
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
