extends "res://tests/vfx_bolts.gd"
## The RUNE lab (main.gd -- --probe vfx_rune; bible 8.2, 4.5): every MVP school's Snare (the Rune form) cast by a real
## wizard on the VFX lab's stage onto the floor 5 m in front of him; the foe (the dummy wizard) stands beyond it and, once
## it is carved, walks onto it: his foot trips it and the school's burst goes up under him. Stills come from the bolt lab's
## off-screen capture viewport; the video is the window under --write-movie, with CUT markers for the edit.
##   VFX_SCENE=rune_matrix  per school the five beats: rune_<school>_<carve|wait|trigger|burst|aftermath>.png
##   VFX_SCENE=rune_reel    (video) per school 5 s: carved, waiting, tripped, burst, aftermath; captioned with the spell's
##                          name (on a loaded machine one clip per run, ONLY=fire ... telekinesis, joined by
##                          tools/vfx_rune_edit.py)
## Every scene writes rune_names.json (the names from the grammar's own builder) into SHOT_DIR, and prints per rune a COST
## line (its peak cubes, voxels, draw calls, lights, decals per beat; the overdraw at the foe's 12 m).
## ONLY=fire,ice: just these moments. SKIP_EXISTING=1: tiles already in SHOT_DIR are not shot again.
## The burst's blow is an area HitEvent through HitQueue (the game's path). The launch (air) and the lift (telekinesis) are
## the lab's stand-in until P3-2 and the knockback work wire the spell's own: rune.lab lift_*.

const RL := "rune.lab"

var _rl: Dictionary = {}
var names := {}
var _cap_layer: CanvasLayer = null
var _cap_name: Label = null
var _cap_sub: Label = null
var _still_scale := 1.0


func _ready() -> void:
	_rl = RuneFx.dict(RL)
	super._ready()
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
		for beat: String in ["carve", "wait", "trigger", "burst", "aftermath"]:
			var c: Array = cp[beat]
			var after := int(bc[sc]) if beat == "burst" else int(c[1])
			caps.append({"beat": String(c[0]), "after": after, "cam": "rq", "tile": "rune_%s_%s" % [sc, beat]})
		out.append({"name": sc, "setup": "dummy", "settle_s": float(_rl.settle_s), "school": sc, "caps": caps, "linger_s": 0.1})
	return out


func _rreel() -> Array:
	var out := []
	for sc: String in VfxData.arr("vfx.mvp_schools"):
		out.append({"name": sc, "setup": "dummy", "settle_s": float(_rl.settle_s), "school": sc, "cam": "rq_wide",
			"cut_in": "play", "title": spell_name(sc, "rune", 1), "sub": ""})
	return out


# ------------------------------------------------------------------------------------------------ the run

func _set_scale(k: float) -> void:
	if video:
		return
	director.feel.base_time_scale = k
	Engine.time_scale = k


func rune_at() -> Vector3:
	return Vector3(0.0, 0.0, float(_st.caster_z) - float(_rl.rune_m))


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
	ms.fx = [fx]
	if String(m.get("cut_in", "")) == "play":
		print("CUT in frame %d (%s)" % [_frames, m.name])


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
	if not bool(ms.lifted):
		# (the lab's stand-in for the launch and the lift, per body part: P3-2 and the knockback work wire the spell's own)
		ms.lifted = true
		var up := 0.0
		var out := 0.0
		match r.school:
			"air":
				up = float(_rl.lift_air_Ns)
				out = float(_rl.lift_air_out_Ns)
			"telekinesis":
				up = float(_rl.lift_tk_Ns)
		for vp: VoxelPart in parts:
			var away := vp.global_position - r.C
			away.y = 0.0
			away = away.normalized() if away.length() > 0.01 else Vector3.ZERO
			if up > 0.0 or out > 0.0:
				vp.apply_central_impulse(Vector3.UP * up + away * out)
		print("LIFT %s parts=%d mass=%.1f up=%.1f" % [r.school, parts.size(), parts.reduce(func(acc: float, v: VoxelPart) -> float: return acc + v.mass, 0.0), up])
	if r.school == "telekinesis" and r.holding():
		var g := float(ProjectSettings.get_setting("physics/3d/default_gravity"))
		for vp: VoxelPart in parts:
			vp.apply_central_force(Vector3.UP * vp.mass * g * float(_rl.float_tk_g_k))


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
	return _fx_f() >= int(_rl.end_frames)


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
	var x := float(_rl.foe_x)
	var z := rune_at().z - float(_rl.foe_start_m)
	dummy = Wizard.spawn(self, Vector3(x, 0, z), Vector3(x, 0, cz), Color.hex(Tuning.i("look.robe_b_hex") << 8 | 0xff), 1, "ice", "Dummy", "scholar")
	quiet_wand(dummy)
	wizards = [caster, dummy]


# ------------------------------------------------------------------------------------------------ cameras and captions

func _pose(c: Camera3D, which: String, m: Dictionary) -> void:
	if not which in ["rq", "rq_wide"]:
		super._pose(c, which, m)
		return
	var cc: Dictionary = (_rl.cams as Dictionary)[which]
	var o := rune_at()
	# (three-quarters from the caster's side of the rune, his wand side: the glyph reads upright for him)
	var eye := o + Vector3(float(cc.side_m), float(cc.up_m), float(cc.front_m))
	var look := o + Vector3(0, float(cc.look_up_m), float(cc.get("look_back_m", 0.0)))
	var fov := float(cc.fov)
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
