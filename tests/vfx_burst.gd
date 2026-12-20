extends "res://tests/vfx_bolts.gd"
## The BURST lab (main.gd -- --probe vfx_burst; bible 8.2, 4.2): every MVP school's Burst cast by a real wizard on the VFX
## lab's stage, on a dummy wizard standing in his cone (hit through HitQueue into Wrecksmith's flesh and bones) with
## props beside him (a stone block, a crate, a small stone) that the cone strikes and pushes. Stills come from the bolt
## lab's off-screen capture viewport; the video is the window under --write-movie, with CUT markers for the edit.
##   VFX_SCENE=burst_matrix  per school (and the spark floor), the four beats: tiles burst_<row>_<gather|release|body|tail>.png
##                           and the clean plate before the cast, burst_<row>_plate.png (the colour-vision gate's mask,
##                           tools/vfx_burst_gate.py)
##   VFX_SCENE=burst_sizes   a fire Burst small, medium and great: burst_size<0|1|2>_<release|body>.png
##   VFX_SCENE=burst_reel    (video) per school: <school>_rt (the cast in real time from the side), <school>_foe (the
##     same cast seen by a foe 12 m away through his magister camera, no dummy in the way), <school>_slow (x2 slow
##     motion: record these at 960x540 in their own run); the spark; the three sizes. On a loaded machine record one
##     school per run (ONLY=fire_rt,fire_foe ...) and join them with tools/vfx_burst_edit.py. 3D is drawn only inside
##     each clip (the rest of the movie is black frames the edit cuts away).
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
	_dress()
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
			get_viewport().disable_3d = true     # (drawn only inside a clip: _process)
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
	return [{"beat": "", "after": 1, "cam": "bside", "tile": "burst_%s_plate" % row},
		{"beat": "", "after": int(_bl.gather_at), "cam": "btip", "tile": "burst_%s_gather" % row},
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
	for sc: String in VfxData.arr("vfx.mvp_schools"):
		var nm := spell_name(sc, 1)
		out.append({"name": sc + "_rt", "setup": "dummy", "settle_s": float(_bl.settle_s), "play": [sc, 1, 1.0, "", {"glyph_at": _glyph_at()}],
			"cam": "bvideo", "linger_s": float(_bl.linger_s), "windup": true, "title": nm, "sub": "real time"})
		out.append({"name": sc + "_foe", "setup": "nodummy", "settle_s": float(_bl.settle_s), "play": [sc, 1, 1.0, "", {"glyph_at": _glyph_at()}],
			"target": "floor", "cam": "bfoe", "linger_s": float(_bl.foe_linger_s), "windup": true, "title": nm, "sub": "the foe's view, 12 m away"})
		out.append({"name": sc + "_slow", "setup": "dummy", "settle_s": float(_bl.settle_s), "play": [sc, 1, 1.0, "", {"glyph_at": _glyph_at()}],
			"cam": "bvideo", "linger_s": float(_bl.slow_linger_s), "windup": true, "slowmo": float(_bl.slow), "title": nm,
			"sub": "slowed x2: wind-up, gather, release, cone, tail"})
	out.append({"name": "spark", "setup": "dummy", "settle_s": float(_bl.settle_s), "play": ["fire", 0, 1.0, "spark", {"glyph_at": _glyph_at()}],
		"cam": "bvideo", "linger_s": float(_bl.spark_linger_s), "windup": true, "title": spell_name("fire", 0), "sub": "spark floor: zero mana, half size, no light"})
	for s_ in 3:
		out.append({"name": "size%d" % s_, "setup": "dummy", "settle_s": float(_bl.settle_s), "play": ["fire", s_, 1.0, "", {"glyph_at": _glyph_at()}],
			"cam": "bvideo", "linger_s": float(_bl.spark_linger_s), "windup": true, "title": spell_name("fire", s_), "sub": ["small stroke", "medium stroke", "large stroke"][s_]})
	return out


# ------------------------------------------------------------------------------------------------ the run

func _set_scale(k: float) -> void:
	if video:
		return
	director.feel.base_time_scale = k
	Engine.time_scale = k


func _process(dt: float) -> void:
	super._process(dt)
	if mi < 0 or mi >= moments.size() or ms.is_empty():
		return
	var m: Dictionary = moments[mi]
	if bool(m.get("windup", false)) and not bool(ms.played):
		var since := t - float(ms.t0)
		var wu: Dictionary = _bl.windup
		var w0 := float(m.get("settle_s", 0.0)) - float(wu.s)
		if video and not bool(ms.get("rec", false)) and since >= w0 - float(_bl.rec_lead_s):
			ms["rec"] = true
		if not bool(ms.get("wound", false)) and since >= w0:
			# (the wind-up: the wand raised over the target; the cast swings it down, so the Burst reads as a push)
			ms["wound"] = true
			caster.aim_point = target_point(String(m.get("target", "body"))) + Vector3.UP * float(wu.up_m)
			if video:
				print("CUT in frame %d (%s)" % [_frames, m.name])
	if video:
		get_viewport().disable_3d = not bool(ms.get("rec", false))


func _begin(m: Dictionary) -> void:
	_set_scale(1.0)
	if String(m.get("setup", "")) == "nodummy":
		_remove_dummy()
	super._begin(m)
	# (the bolt lab's row of targets stands between the foe's camera and the caster: hidden for the foe's view)
	for n: Node3D in [stone, wood, ward]:
		if n != null and is_instance_valid(n):
			n.visible = String(m.get("cam", "")) != "bfoe"
	_reset_props()
	if _cap_name != null:
		_cap_name.text = String(m.get("title", ""))
		_cap_sub.text = String(m.get("sub", ""))


func _play(m: Dictionary) -> void:
	ms.played = true
	_set_scale(_still_scale)
	var p: Array = m.play
	var fx := play(String(p[0]), "burst", int(p[1]), float(p[2]), String(p[3]), String(m.get("target", "body")), p[4])
	var cs := []
	for pr: RigidBody3D in props:
		if is_instance_valid(pr):
			var body := pr
			cs.append({"at": pr.global_position, "surface": "wood" if pr.has_meta("crate") else "stone",
				"on_hit": func(f_: SpellFx, at: Vector3, _n: Vector3, J: float) -> void: _push_prop(body, f_, at, J)})
	fx.set_meta("burst_contacts", cs)
	ms.fx = [fx]
	if String(m.get("cut_in", "")) == "play" or (video and not bool(m.get("windup", false))):
		print("CUT in frame %d (%s)" % [_frames, m.name])


func _end_moment() -> void:
	super._end_moment()
	# Each shot shows its own cast. A shard or stone from the previous
	# school must not follow a cut into a new matrix row or film clip.
	solid.clear()
	ms["rec"] = false
	if video:
		get_viewport().disable_3d = true


## The dummy takes the cone as a HitEvent, its kind, share and spread by the school (data burst.wounds, bible 6.4: fire
## burns, water wets, earth crushes, air pushes, ice stabs and rimes, telekinesis squeezes); only fire's is an area blow
## (its crater opens the robe and the flesh). The hit flash and the school's wound overlays ride the struck part.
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
	var wd: Dictionary = (BurstFx.dict("burst.wounds")).get(fx.school, {})
	var ev := HitEvent.new()
	ev.kind = String(wd.get("kind", "blunt"))
	ev.school = fx.school
	ev.spell_name = spell_name(fx.school, fx.size)
	ev.point = at
	ev.normal = -fx.aim
	ev.velocity = fx.aim * fx.speed
	var j := J * float(wd.get("J_k", 1.0))
	ev.mass_kg = j / maxf(fx.speed, 0.001)
	ev.radius_m = float(fx.burst.P.L) * tan(float(fx.burst.P.half)) * 0.25 if bool(wd.get("area", false)) and fx.burst != null else 0.0
	var el: Dictionary = Grammar.element(fx.school)
	ev.heat = float(el.heat)
	ev.wet = float(el.wet)
	ev.charge_e = float(el.charge)
	var d := at - best.global_position
	d.y = 0.0
	d = d.normalized() if d.length() > 0.01 else -fx.aim
	var face := best.global_position + d * (maxf(best.half_ext.x, best.half_ext.z) + 0.01)
	HitQueue.current.push(ev, dummy.f, best, j, face)
	print("WOUND %s: %s J=%.1f area=%s overlays=%s" % [fx.school, ev.kind, j, ev.radius_m > 0.0, wd.get("overlays", [])])
	var modes: Array = ["flash"] + (wd.get("overlays", []) as Array)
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
	if sc == "telekinesis":
		# (the mind's hand: the prop is lifted and hangs, g = 0, then drops: bible 2.2)
		pr.gravity_scale = 0.0
		pr.linear_velocity = out * dv * float(_bl.push_up.telekinesis) + Vector3.UP * float(_bl.tk_lift_mps)
		pr.angular_velocity = out.cross(Vector3.UP) * float(_bl.spin) * 0.1
		get_tree().create_timer(float(_bl.tk_hang_s)).timeout.connect(func() -> void:
			if is_instance_valid(pr):
				pr.gravity_scale = 1.0)
		print("LIFTED prop by telekinesis burst")
		return
	pr.apply_impulse((out + Vector3.UP * up).normalized() * dv * pr.mass, at - pr.global_position)
	pr.apply_torque_impulse(out.cross(Vector3.UP) * -float(_bl.spin) * pr.mass * 0.1 * dv)
	print("PUSHED prop by %s burst dv=%.1f" % [sc, dv])


# ------------------------------------------------------------------------------------------------ the stage

## The old dummy leaves the stage: hidden and out of the fight, never pulled from the scene while the courtyard's lights
## are paired with it (lavapipe's scene cull crashes on that: "indexing did not unpair geometries from light").
func _retire_dummy() -> void:
	if dummy != null and is_instance_valid(dummy):
		if Combat.current != null:
			Combat.current.fighters.erase(dummy.f)
		dummy.visible = false
		dummy.process_mode = Node.PROCESS_MODE_DISABLED
		dummy.position.y -= float(_bl.retire_dy_m)


func _remove_dummy() -> void:
	_retire_dummy()
	dummy = null
	wizards = [caster]


## The Duelling Courtyard at night round the lab's stage (its own models and tuning, drawing only): the walls of blind
## arches with torches, the four marble columns, the Academy's towers and halls beyond.
func _dress() -> void:
	if headless or OS.get_environment("NO_DRESS") != "":
		return
	var only := OS.get_environment("DRESS")
	var dr: Dictionary = (_bl.dress as Dictionary).duplicate()
	if only != "":
		for k: String in ["walls", "torches", "columns", "backdrop"]:
			if not k in only.split(","):
				dr[k] = []
	var walls := []
	for w: Array in dr.walls:
		var v := VoxelArt.make(String(w[0]))
		if v == null:
			continue
		var at: Array = w[1]
		var holder := Node3D.new()
		add_child(holder)
		holder.position = Vector3(float(at[0]), float(at[1]), float(at[2]))
		holder.rotation.y = deg_to_rad(float(w[2]))
		holder.add_child(v)
		walls.append(holder)
	for tc: Array in dr.torches:
		if int(tc[0]) >= walls.size():
			continue
		var mount := Node3D.new()
		(walls[int(tc[0])] as Node3D).add_child(mount)
		mount.position = Vector3(float(tc[1]), Tuning.f("court.torch_y_m"), 0.12)
		var tv := VoxelArt.make("ac_torch")
		if tv != null:
			mount.add_child(tv)
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.62, 0.3)
		l.light_energy = Tuning.f("court.torch_energy")
		l.omni_range = Tuning.f("court.torch_range_m")
		l.omni_attenuation = 1.4
		l.position = Vector3(0, 0.5, 0.3)
		mount.add_child(l)
	for c: Array in dr.columns:
		var cv := VoxelArt.make("ac_column")
		if cv != null:
			add_child(cv)
			cv.position = Vector3(float(c[0]), 0.0, float(c[1]))
	for b: Array in dr.backdrop:
		var bv := VoxelArt.make(String(b[0]))
		if bv != null:
			add_child(bv)
			var at: Array = b[1]
			bv.position = Vector3(float(at[0]), float(at[1]), float(at[2]))
			bv.rotation.y = deg_to_rad(float(b[2]))


func _respawn_dummy() -> void:
	_retire_dummy()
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


# ------------------------------------------------------------------------------------------------ the matte (the gate's mask)

const MATTE_LAYER := 20             # (a render layer no stage node uses: the effects' own, for the matte camera)

var matte_vp: SubViewport = null
var matte_cam: Camera3D = null


## A second capture viewport on the same world, the same frame, whose camera sees only the effects: its picture is the
## exact mask of the effect's own pixels in the beat's tile (tools/vfx_burst_gate.py; bible 2.3 on engine renders).
func _make_capture() -> void:
	super._make_capture()
	if scene != "burst_matrix":
		return
	matte_vp = SubViewport.new()
	matte_vp.name = "Matte"
	matte_vp.size = cap_vp.size
	# Warm the render target before the first release. The colour frame
	# keeps the full glow. Its coverage mask must exclude illuminated air
	# and the light pool around a shape (bible 2.3).
	matte_vp.msaa_3d = cap_vp.msaa_3d
	matte_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(matte_vp)
	matte_cam = Camera3D.new()
	# This camera jumps between the gather and side views on the
	# capture frame. Interpolating it lags the colour view by one pose.
	matte_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	matte_cam.cull_mask = 1 << (MATTE_LAYER - 1)
	matte_vp.add_child(matte_cam)
	matte_cam.current = true
	var env := get_viewport().world_3d.environment
	if env != null:
		matte_cam.environment = env.duplicate()
		matte_cam.environment.glow_enabled = false
	director.camera = cap_cam


func _shoot(tile: String, crop: String) -> void:
	if matte_vp == null:
		await super._shoot(tile, crop)
		return
	for n: Node in director.get_children():
		if n is SpellFx:
			_matte_layer(n)
	# After physical matter landed, stone and ice moved out of
	# SpellFx and into a shared batch. Include that batch too.
	var batch := get_node_or_null("SolidDraw")
	if batch != null:
		_matte_layer(batch)
	matte_cam.global_transform = cap_cam.get_camera_transform()
	matte_cam.fov = cap_cam.fov
	matte_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	# (both viewports draw in the same frame: the tile and its matte are the same instant)
	await super._shoot(tile, crop)
	if not (tile.ends_with("_release") or tile.ends_with("_body")):
		return
	var img := matte_vp.get_texture().get_image()
	if img != null and shot_dir != "":
		img.convert(Image.FORMAT_RGB8)
		img.save_png(shot_dir.path_join(tile + "_matte.png"))


func _matte_layer(n: Node) -> void:
	# The floor cracks and frost trail are decals (bible 2.3).
	if n.name.begins_with("BurstFan_"):
		return
	if n is VisualInstance3D:
		(n as VisualInstance3D).set_layer_mask_value(MATTE_LAYER, true)
	for c: Node in n.get_children():
		_matte_layer(c)


# ------------------------------------------------------------------------------------------------ cameras and captions

func _pose(c: Camera3D, which: String, m: Dictionary) -> void:
	var cams: Dictionary = _bl.cams
	if not which in ["bside", "btip", "bvideo", "bfoe"]:
		super._pose(c, which, m)
		return
	var eye := Vector3.ZERO
	var look := Vector3.ZERO
	var fov := 50.0
	match which:
		"bfoe":
			# (the foe's magister camera: 12 m away down the caster's aim, 3.4 m behind the foe, looking back at him)
			var cc: Dictionary = cams.foe
			var cz := float(_st.caster_z)
			eye = Vector3(float(cc.side_m), float(cc.up_m), cz - float(cc.dist_m))
			look = Vector3(0.0, float(cc.look_up_m), cz)
			fov = float(cc.fov)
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
