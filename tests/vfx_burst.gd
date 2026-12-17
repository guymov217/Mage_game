extends "res://tests/vfx_bolts.gd"
## The BURST lab (main.gd -- --probe vfx_burst; bible 8.2, 4.2): every MVP school's Burst cast by a real wizard on the VFX
## lab's stage, on a dummy wizard standing in his cone (hit through HitQueue into Wrecksmith's flesh and bones) with
## props beside him (a stone block, a crate, a small stone) that the cone strikes and pushes. Stills come from the bolt
## lab's off-screen capture viewport; the video is the window under --write-movie, with CUT markers for the edit.
##   VFX_SCENE=burst_matrix  per school (and the spark floor), the four beats: tiles burst_<row>_<gather|release|body|tail>.png
##   VFX_SCENE=burst_sizes   a fire Burst small, medium and great: burst_size<0|1|2>_<release|body>.png
##   VFX_SCENE=burst_reel    (video) per school: the cast in real time, then again slowed; the spark; the three sizes
##     (on a loaded machine record one clip per run, ONLY=fire_rt ... telekinesis_rt,spark, and join them with
##     tools/vfx_burst_edit.py; the _slow and size clips are there for a longer cut)
## Every scene writes burst_names.json (the spells' names from the grammar's own builder) into SHOT_DIR.
## ONLY=fire,ice: just these moments (names start with one of them). CAP_W, CAP_H: the capture size. SKIP_EXISTING=1:
## tiles already in SHOT_DIR are not shot again (a re-run after an interrupted one).
## The props' push is the lab's stand-in for the spell's physics (P3-2 wires the real cone hit); the effect never moves
## anything itself.

const BL := "burst.lab"

var _bl: Dictionary = {}
var props: Array = []               # RigidBody3D
var names := {}                     # row -> the spell's name
var _cap_layer: CanvasLayer = null
var _cap_name: Label = null
var _cap_sub: Label = null
var _still_scale := 1.0             # (SLOWMO for the stills runs only from the cast on: the wait before it runs at speed)


func _ready() -> void:
	_bl = BurstFx.dict(BL)
	super._ready()
	_still_scale = director.feel.base_time_scale
	_set_scale(1.0)
	match scene:
		"burst_matrix":
			moments = _matrix()
		"burst_sizes":
			moments = _sizes()
		"burst_reel":
			moments = _breel()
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
		# (a re-run after an interrupted one: the tiles already on disk are not shot again)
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
	print("VFX BURST scene=%s moments=%d video=%s" % [scene, moments.size(), video])


# ------------------------------------------------------------------------------------------------ names

## The spell's game name, built by the grammar from its parts (school adjective + form noun, a size word for a great one).
static func spell_name(sc: String, size: int) -> String:
	var sz: int = [RecognitionResult.Size.SMALL, RecognitionResult.Size.MEDIUM, RecognitionResult.Size.LARGE][clampi(size, 0, 2)]
	return Grammar.spell_name(sc, "", "burst", false, "", sz)


func _write_names() -> void:
	for sc: String in VfxData.arr("vfx.mvp_schools"):
		names[sc] = spell_name(sc, 1)
	names["spark"] = spell_name("fire", 0)
	for s in 3:
		names["size%d" % s] = spell_name("fire", s)
	if shot_dir != "":
		var fa := FileAccess.open(shot_dir.path_join("burst_names.json"), FileAccess.WRITE)
		if fa != null:
			fa.store_string(JSON.stringify(names, "  "))


# ------------------------------------------------------------------------------------------------ the scenes

func _beats_caps(row: String) -> Array:
	return [{"beat": "", "after": int(_bl.gather_at), "cam": "btip", "tile": "burst_%s_gather" % row},
		{"beat": "release", "after": int(_bl.release_after), "cam": "bside", "tile": "burst_%s_release" % row},
		{"beat": "release", "after": int(_bl.body_after), "cam": "bside", "tile": "burst_%s_body" % row},
		{"beat": "release", "after": int(_bl.tail_after), "cam": "bside", "tile": "burst_%s_tail" % row}]


func _matrix() -> Array:
	var out := []
	for sc: String in VfxData.arr("vfx.mvp_schools"):
		out.append({"name": sc, "setup": "dummy", "settle_s": float(_bl.settle_s), "play": [sc, 1, 1.0, "", {"glyph_at": _glyph_at()}],
			"caps": _beats_caps(sc), "linger_s": 0.1})
	out.append({"name": "spark", "setup": "dummy", "settle_s": float(_bl.settle_s), "play": ["fire", 0, 1.0, "spark", {"glyph_at": _glyph_at()}],
		"caps": _beats_caps("spark"), "linger_s": 0.1})
	return out


func _sizes() -> Array:
	var out := []
	for s in 3:
		out.append({"name": "size%d" % s, "setup": "dummy", "settle_s": float(_bl.settle_s), "play": ["fire", s, 1.0, "", {"glyph_at": _glyph_at()}],
			"caps": [{"beat": "release", "after": int(_bl.release_after) + 2, "cam": "bside", "tile": "burst_size%d_release" % s},
				{"beat": "release", "after": int(_bl.body_after), "cam": "bside", "tile": "burst_size%d_body" % s}], "linger_s": 0.1})
	return out


func _breel() -> Array:
	var out := []
	var lg := float(_bl.linger_s)
	for sc: String in VfxData.arr("vfx.mvp_schools"):
		var nm := spell_name(sc, 1)
		out.append({"name": sc + "_rt", "setup": "dummy", "settle_s": float(_bl.settle_s), "play": [sc, 1, 1.0, "", {"glyph_at": _glyph_at()}],
			"cam": "bvideo", "linger_s": lg, "cut_in": "play", "title": nm, "sub": "real time"})
		out.append({"name": sc + "_slow", "setup": "dummy", "settle_s": float(_bl.settle_s), "play": [sc, 1, 1.0, "", {"glyph_at": _glyph_at()}],
			"cam": "bvideo", "linger_s": lg * 0.4, "cut_in": "play", "slowmo": float(_bd.reel_slowmo), "title": nm, "sub": "slowed x4: gather, release, cone, tail"})
	out.append({"name": "spark", "setup": "dummy", "settle_s": float(_bl.settle_s), "play": ["fire", 0, 1.0, "spark", {"glyph_at": _glyph_at()}],
		"cam": "bvideo", "linger_s": float(_bl.spark_linger_s), "cut_in": "play", "title": spell_name("fire", 0), "sub": "spark floor: zero mana, half size, no light"})
	for s in 3:
		out.append({"name": "size%d" % s, "setup": "dummy", "settle_s": float(_bl.settle_s), "play": ["fire", s, 1.0, "", {"glyph_at": _glyph_at()}],
			"cam": "bvideo", "linger_s": float(_bl.spark_linger_s), "cut_in": "play", "title": spell_name("fire", s), "sub": ["small stroke", "medium stroke", "large stroke"][s]})
	return out


# ------------------------------------------------------------------------------------------------ the run

func _set_scale(k: float) -> void:
	if video:
		return
	director.feel.base_time_scale = k
	Engine.time_scale = k


func _begin(m: Dictionary) -> void:
	_set_scale(1.0)
	super._begin(m)
	_reset_props()
	if _cap_name != null:
		_cap_name.text = String(m.get("title", ""))
		_cap_sub.text = String(m.get("sub", ""))


func _play(m: Dictionary) -> void:
	ms.played = true
	_set_scale(_still_scale)
	var p: Array = m.play
	var fx := play(String(p[0]), "burst", int(p[1]), float(p[2]), String(p[3]), "body", p[4])
	var cs := []
	for pr: RigidBody3D in props:
		if is_instance_valid(pr):
			var body := pr
			cs.append({"at": pr.global_position, "surface": "wood" if pr.has_meta("crate") else "stone",
				"on_hit": func(f_: SpellFx, at: Vector3, _n: Vector3, J: float) -> void: _push_prop(body, f_, at, J)})
	fx.set_meta("burst_contacts", cs)
	ms.fx = [fx]
	if String(m.get("cut_in", "")) == "play":
		print("CUT in frame %d (%s)" % [_frames, m.name])


## The dummy takes the cone as a HitEvent (an area hit: radius > 0), its kind by the school (bible 6.4: burn, push, crush,
## stab); the hit flash and the Burst's wound surfaces (data burst.wound_modes) ride the struck part.
func _hit_body(fx: SpellFx, at: Vector3, J: float) -> void:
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
	ev.kind = {"fire": "burn", "water": "push", "earth": "blunt", "air": "push", "ice": "stab", "telekinesis": "push"}.get(fx.school, "blunt")
	ev.school = fx.school
	ev.spell_name = spell_name(fx.school, fx.size)
	ev.point = at
	ev.normal = -fx.aim
	ev.velocity = fx.aim * fx.speed
	ev.mass_kg = J / maxf(fx.speed, 0.001)
	ev.radius_m = float(fx.burst.P.L) * tan(float(fx.burst.P.half)) * 0.25 if fx.burst != null else 0.3
	var el: Dictionary = Grammar.element(fx.school)
	ev.heat = float(el.heat)
	ev.wet = float(el.wet)
	ev.charge_e = float(el.charge)
	var d := at - best.global_position
	d.y = 0.0
	d = d.normalized() if d.length() > 0.01 else -fx.aim
	var face := best.global_position + d * (maxf(best.half_ext.x, best.half_ext.z) + 0.01)
	HitQueue.current.push(ev, dummy.f, best, J, face)
	var modes: Array = ["flash"] + ((BurstFx.dict("burst.wound_modes")).get(fx.school, []) as Array)
	for md: String in modes:
		var o := BodyOverlay.make(best, at, -fx.aim, md, fx.school, fx.hero_k * fx.size_k, VfxSeed.of(fx.id, "burst_body_" + md), fx.aim)
		director.add_child(o)
		director.overlays.append(o)


func _push_prop(pr: RigidBody3D, fx: SpellFx, at: Vector3, _J: float) -> void:
	if not is_instance_valid(pr):
		return
	var sc := fx.school
	var spark_k := float(BurstFx.dict("burst.spark").size) if fx.variant == "spark" else 1.0
	var out := pr.global_position - fx.tip()
	out.y = 0.0
	out = out.normalized() if out.length() > 0.01 else fx.aim
	var dv := float((_bl.push_mps as Dictionary).get(sc, 1.0)) * spark_k
	var up := float((_bl.push_up as Dictionary).get(sc, 0.1))
	pr.sleeping = false
	pr.apply_impulse((out + Vector3.UP * up).normalized() * dv * pr.mass, at - pr.global_position)
	pr.apply_torque_impulse(out.cross(Vector3.UP) * -float(_bl.spin) * pr.mass * 0.1 * dv)
	print("PUSHED prop by %s burst dv=%.1f" % [sc, dv])


# ------------------------------------------------------------------------------------------------ the stage

func _respawn_dummy() -> void:
	if dummy != null and is_instance_valid(dummy):
		if Combat.current != null:
			Combat.current.fighters.erase(dummy.f)
		dummy.get_parent().remove_child(dummy)
		dummy.queue_free()
	var cz := float(_st.caster_z)
	var at := Vector3(float(_bl.dummy_x), 0, cz - float(_bl.dummy_m))
	dummy = Wizard.spawn(self, at, Vector3(float(_bl.dummy_x), 0, cz), Color.hex(Tuning.i("look.robe_b_hex") << 8 | 0xff), 1, "ice", "Dummy", "scholar")
	wizards = [caster, dummy]


## The props in the cone: voxel stone blocks and a crate on the floor (rigid bodies the push moves; shaded, bevelled).
func _reset_props() -> void:
	for pr: Node in props:
		if is_instance_valid(pr):
			pr.get_parent().remove_child(pr)
			pr.queue_free()
	props = []
	var cz := float(_st.caster_z)
	for spec: Dictionary in _bl.props:
		var s := float(spec.size_m)
		var rb := RigidBody3D.new()
		rb.name = "Prop_%s" % String(spec.kind)
		rb.mass = float(spec.kg)
		rb.collision_layer = VoxelPart.LAYER_DEBRIS
		rb.collision_mask = VoxelPart.LAYER_WORLD | VoxelPart.LAYER_BODY | VoxelPart.LAYER_DEBRIS
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3.ONE * s
		cs.shape = bs
		rb.add_child(cs)
		var vis := VoxelShape.new()
		vis.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		vis.set_cubes(_prop_cubes(String(spec.kind), s))
		rb.add_child(vis)
		if String(spec.kind) == "crate":
			rb.set_meta("crate", true)
		add_child(rb)
		rb.global_position = Vector3(float(spec.x), s * 0.5, cz - float(spec.m))
		rb.rotation.y = 0.0
		props.append(rb)


## A prop's voxels (the world's half-size voxel, shaded and bevelled): a stone block of two greys with a darker chipped
## edge, or a crate of planks with dark seams and corner posts.
static func _prop_cubes(kind: String, s: float) -> Array:
	var v := float(VfxData.arr("vfx.voxel_m")[1])
	var n := int(round(s / v))
	var out := []
	var r := RandomNumberGenerator.new()
	r.seed = VfxSeed.fnv("prop|" + kind)
	for i in n:
		for j in n:
			for k in n:
				var edge := int(i == 0 or i == n - 1) + int(j == 0 or j == n - 1) + int(k == 0 or k == n - 1)
				if edge == 0:
					continue
				var p := (Vector3(i, j, k) - Vector3.ONE * float(n - 1) * 0.5) * v
				var c := Color()
				if kind == "crate":
					var post := edge >= 2
					var seam := j % 3 == 0
					c = Color("#4a3220") if post else (Color("#5e4129") if seam else Color("#7d5a38").darkened(r.randf() * 0.12))
				else:
					if edge >= 3 and r.randf() < 0.5:
						continue
					c = Color("#6f6b64") if r.randf() < 0.55 else Color("#5f5b55")
					if edge >= 2:
						c = c.darkened(0.18)
				out.append(VoxelShape.cube(p, v, c, 0.0, 1.0))
	return out


# ------------------------------------------------------------------------------------------------ cameras and captions

func _pose(c: Camera3D, which: String, m: Dictionary) -> void:
	var cams: Dictionary = _bl.cams
	if not which in ["bside", "btip", "bvideo"]:
		super._pose(c, which, m)
		return
	var eye := Vector3.ZERO
	var look := Vector3.ZERO
	var fov := 50.0
	match which:
		"btip":
			var cc: Dictionary = cams.tip
			var tp := caster.tip()
			eye = tp + Vector3(float(cc.side_m), float(cc.up_m), -float(cc.front_m))
			look = tp + Vector3(0, 0, -float(cc.look_ahead_m))
			fov = float(cc.fov)
		_:
			var cc: Dictionary = cams.side if which == "bside" else cams.video
			var cz := float(_st.caster_z)
			var mid := Vector3(0, 0, cz).lerp(Vector3(float(_bl.dummy_x), 0, cz - float(_bl.dummy_m)), float(cc.look_k))
			eye = mid + Vector3(float(cc.side_m), float(cc.up_m), float(cc.back_m))
			look = mid + Vector3(0, float(cc.look_up_m), 0)
			fov = float(cc.fov)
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


## The video's caption: the spell's game name, and a small line under it saying what the clip shows.
func _captions() -> void:
	var cp: Dictionary = _bl.caption
	_cap_layer = CanvasLayer.new()
	add_child(_cap_layer)
	var font: FontFile = load(String(cp.font))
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
	_cap_name.add_theme_font_override("font", font)
	_cap_name.add_theme_font_size_override("font_size", int(cp.size))
	_cap_name.add_theme_constant_override("outline_size", 8)
	_cap_name.add_theme_color_override("font_color", Color("#f3ead2"))
	_cap_sub.add_theme_font_size_override("font_size", int(cp.sub_size))
	_cap_sub.add_theme_constant_override("outline_size", 6)
	_cap_sub.add_theme_color_override("font_color", Color("#c9c2b0"))
