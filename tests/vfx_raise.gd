extends "res://tests/vfx_lab.gd"
## The RAISE lab (main.gd -- --probe vfx_raise; bible 4.6, 8.2): every MVP school's Rising and the reversed Pit, cast by
## the lab's real caster and raised under the real dummy wizard 12 m away. Until P3-2 wires the spell, the lab plays its
## physics under the dummy (data/vfx_raise.json raise.lab.physics): a solid thing (stone pillar, ice spire, telekinesis
## slab) lifts him on a kinematic column that follows the effect's top; a spout or a fire column throws him; the updraft
## carries him; the Pit opens the floor's collision under him and lowers its floor with the effect's plug.
##   VFX_SCENE=matrix   per school the disc, the rise, the hold and the end; then the Pit: raise_<school>_<beat>.png and
##                      raise_pit_<beat>.png in SHOT_DIR, plus raise_names.json (the spells' names from the grammar's name
##                      builder, never hand-written) for the contact sheet (tools/raise_sheet.py)
##   VFX_SCENE=reel     (video) per school its Rising, then the Stone Pit, each captioned with its name; CUT markers
##   ONLY=earth,pit     just these moments
## Prints per spell its beats and its measured cost (peak effect voxels, emitters, lights, the rebuild's CPU time).

const LAB := "raise.lab"

var cap_vp: SubViewport = null
var cap_cam: Camera3D = null
var moments: Array = []
var mi := -1
var ms := {}
var video := false
var _rl: Dictionary = {}
var _col_body: AnimatableBody3D = null
var _col_h := 0.0
var _pit_frame: StaticBody3D = null
var _pit_plug: AnimatableBody3D = null
var _pushed := false
var _hit := false
var _caption: Label = null
var _names := {}
var _costs: Array = []
var _still_tip: Variant = null


func _tip() -> Vector3:
	return _still_tip if _still_tip is Vector3 else caster.tip()


func _ready() -> void:
	super._ready()
	process_priority = 60
	_rl = RaiseData.dict(LAB)
	# (the Raise needs no stone wall or wood plank: they go, which spares the loaded machine their memory and draws)
	var drop: Array = [stone, wood]
	if scene != "reel":
		# (the stills never see the caster: his wand tip is held where it is, and his body goes too)
		var tp: Dictionary = _rl.still_tip
		_still_tip = Vector3(float(tp.x), float(tp.y), float(_st.caster_z) + float(tp.dz))
		drop.append(caster)
	for n: Node in drop:
		if n != null and is_instance_valid(n):
			if n is Wizard and Combat.current != null:
				Combat.current.fighters.erase((n as Wizard).f)
			n.get_parent().remove_child(n)
			n.queue_free()
	video = scene == "reel"
	moments = _moments()
	var only := OS.get_environment("ONLY")
	if only != "":
		var keep := []
		for m: Dictionary in moments:
			for o: String in only.split(","):
				if String(m.name).begins_with(o):
					keep.append(m)
					break
		moments = keep
	if video:
		_make_caption()
	else:
		_make_capture()
		get_viewport().disable_3d = true
	print("VFX RAISE scene=%s moments=%d video=%s" % [scene, moments.size(), video])


func _moments() -> Array:
	var out := []
	var cp: Dictionary = _rl.caps
	for sc: String in VfxData.arr("vfx.mvp_schools"):
		out.append({"name": sc, "school": sc, "reversed": false, "end_after": int((cp.end as Dictionary)[sc])})
	out.append({"name": "pit", "school": "earth", "reversed": true, "end_after": int((cp.end as Dictionary).pit)})
	for m: Dictionary in out:
		var nm := Grammar.spell_name(String(m.school), "", "raise", bool(m.reversed))
		m["title"] = nm
		_names[String(m.name)] = nm
	return out


func _make_capture() -> void:
	cap_vp = SubViewport.new()
	cap_vp.name = "Capture"
	var px: Array = _rl.cap_px
	cap_vp.size = Vector2i(int(px[0]), int(px[1]))
	cap_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	cap_vp.msaa_3d = Viewport.MSAA_DISABLED
	cap_vp.positional_shadow_atlas_size = 2048
	add_child(cap_vp)
	cap_cam = Camera3D.new()
	cap_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cap_cam.name = "CapCam"
	cap_vp.add_child(cap_cam)
	cap_cam.current = true
	director.camera = cap_cam


func _make_caption() -> void:
	var cc: Dictionary = _rl.caption
	var layer := CanvasLayer.new()
	add_child(layer)
	_caption = Label.new()
	var ls := LabelSettings.new()
	ls.font = load(String(cc.font))
	ls.font_size = int(cc.size)
	ls.font_color = Color(0.96, 0.93, 0.86)
	ls.outline_size = 8
	ls.outline_color = Color(0, 0, 0, 0.85)
	_caption.label_settings = ls
	_caption.position = Vector2(float(cc.margin), get_viewport().get_visible_rect().size.y - float(cc.margin) - float(cc.size) * 1.4)
	layer.add_child(_caption)


func _point() -> Vector3:
	var p: Dictionary = _rl.point
	return Vector3(float(p.x), 0.0, float(p.z))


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
		if t - float(ms.t0) >= float(_rl.settle_s):
			_play(m)
		return
	if video:
		_video_step(m)
		return
	var fx := _fx()
	if fx == null:
		return
	for c: Dictionary in ms.caps:
		if bool(c.get("done", false)):
			continue
		_pose(cap_cam, m, fx)
		if fx.f >= int(c.f):
			c.done = true
			_shoot(String(c.tile))
		break


func _fx() -> RaiseFx:
	var v: Variant = ms.get("fx", null)
	if v != null and is_instance_valid(v):
		return v
	return null


func _begin(m: Dictionary) -> void:
	ms = {"t0": t, "played": false, "fx": null, "caps": [], "t_play": -1.0}
	_respawn_raise_dummy()
	_pushed = false
	_hit = false
	if video:
		m.erase("pose")
		_caption.text = ""
	print("MOMENT %s at %.2f s frame %d" % [m.name, t, _frames])


func _play(m: Dictionary) -> void:
	ms.played = true
	ms.t_play = t
	var to := _point()
	if _still_tip == null:
		caster.aim_point = to + Vector3.UP * 0.6
	var fl := get_node_or_null("Floor")
	var opts := {"school": m.school, "size": 1, "charge": 1.0, "from": _tip(), "to": to, "tip": _tip, "view": "caster",
		"hold_frames": int(_rl.hold_frames), "reversed": m.reversed, "floor_nodes": [fl] if fl != null else []}
	var fx := RaiseFx.play(director, opts)
	ms.fx = fx
	var cp: Dictionary = _rl.caps
	var tag := "pit" if bool(m.reversed) else String(m.school)
	ms.caps = [
		{"f": fx.strike_f + int(cp.disc), "tile": "raise_%s_disc" % tag},
		{"f": fx.rise_f + int(float(fx.top_f - fx.rise_f) * float(cp.rise_k)), "tile": "raise_%s_rise" % tag},
		{"f": fx.top_f + int(cp.hold), "tile": "raise_%s_hold" % tag},
		{"f": fx.hold_end_f + int(m.end_after), "tile": "raise_%s_end" % tag}]
	if video:
		_caption.text = String(m.title)
		print("CUT in frame %d (%s)" % [_frames, m.name])


func _over() -> bool:
	if not bool(ms.played):
		return false
	var fx := _fx()
	if video:
		return t - float(ms.t_play) >= float(_rl.video_s)
	for c: Dictionary in ms.caps:
		if not bool(c.get("done", false)):
			return fx == null
	return true


func _end_moment() -> void:
	var m: Dictionary = moments[mi]
	var fx := _fx()
	if video:
		print("CUT out frame %d (%s)" % [_frames, m.name])
	if fx != null:
		var b := ""
		for k: String in fx.beats:
			b += " %s=f%d" % [k, int(fx.beats[k].f)]
		var cost := {"name": m.name, "title": m.title, "voxels": fx.peak_voxels, "emitters": fx.peak_emitters, "lights": fx.peak_lights,
			"cpu_us_max": fx.cpu_us_max, "rows": fx.rows_total, "radius_m": snappedf(fx.radius, 0.01), "height_m": fx.height}
		_costs.append(cost)
		print("RAISE %s '%s'%s" % [m.name, m.title, b])
		print("COST %s" % JSON.stringify(cost))
		if fx._pit != null:
			fx._pit.restore()
		if not fx.done:
			fx.finish_now()
	_clear_physics()


func _video_step(m: Dictionary) -> void:
	var fx := _fx()
	if fx == null:
		return
	if not m.has("cut2") and fx.f >= fx.strike_f - int(_rl.cut_to_reel_f):
		m["cut2"] = true
		m.erase("pose")
	_pose(cam, m, fx)


func _shoot(tile: String) -> void:
	if headless:
		print("CAPTURE %s frame %d" % [tile, _frames])
		return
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
	print("SAVED %s frame %d fx.f=%d" % [tile, _frames, _fx().f if _fx() != null else -1])


func _done() -> void:
	set_process(false)
	set_physics_process(false)
	if shot_dir != "":
		var fa := FileAccess.open(shot_dir.path_join("raise_names.json"), FileAccess.WRITE)
		if fa != null:
			fa.store_string(JSON.stringify({"names": _names, "costs": _costs}, "  "))
	var g := director.governor
	print("BUDGET lights_refused=%d stolen=%d evicted=%d scaled=%d refused=%d decals=%d emitters_live=%d" % [
		director.lights.refused, director.lights.stolen, g.evicted, g.scaled, g.refused, director.decals.count(), VoxelEmitter.live])
	print("CUES fired=%d gaps=%s" % [director.cues.fired.size(), director.cues.gaps.keys()])
	print("DONE vfx_raise t=%.2f frames=%d" % [t, _frames])
	Engine.time_scale = 1.0
	Physique.forced = ""
	get_tree().quit(0)


# ------------------------------------------------------------------------------------------------ the dummy's physics

func _respawn_raise_dummy() -> void:
	_clear_physics()
	if dummy != null and is_instance_valid(dummy):
		if Combat.current != null:
			Combat.current.fighters.erase(dummy.f)
		dummy.get_parent().remove_child(dummy)
		dummy.queue_free()
	var p := _point()
	dummy = Wizard.spawn(self, p, Vector3(0, 0, float(_st.caster_z)), Color.hex(Tuning.i("look.robe_b_hex") << 8 | 0xff), 1, "ice", "Dummy", "scholar")


func _clear_physics() -> void:
	for n: Node in [_col_body, _pit_frame, _pit_plug]:
		if n != null and is_instance_valid(n):
			n.get_parent().remove_child(n)
			n.queue_free()
	_col_body = null
	_pit_frame = null
	_pit_plug = null
	var fl := get_node_or_null("Floor")
	if fl != null:
		for c in fl.get_children():
			if c is CollisionShape3D:
				(c as CollisionShape3D).disabled = false


func _physics_process(dt: float) -> void:
	if mi < 0 or mi >= moments.size() or not bool(ms.get("played", false)):
		return
	var fx := _fx()
	if fx == null or fx.f < fx.rise_f:
		return
	if fx.reversed:
		_pit_physics(fx)
		return
	var ph: Dictionary = (_rl.physics as Dictionary)[fx.school]
	match String(ph.mode):
		"solid":
			if _col_body == null and fx.f < fx.end_done_f:
				_col_body = AnimatableBody3D.new()
				_col_body.collision_layer = VoxelPart.LAYER_WORLD
				_col_body.collision_mask = 0
				var cs := CollisionShape3D.new()
				var cy := CylinderShape3D.new()
				cy.radius = fx.radius
				_col_h = fx.height + 0.4
				if fx.school == "telekinesis":
					_col_h = float(int(fx.sh.slab_rows)) * fx.row_m
				cy.height = _col_h
				cs.shape = cy
				_col_body.add_child(cs)
				add_child(_col_body)
				_col_body.global_position = fx.at + Vector3.UP * (-_col_h * 0.5)
			if _col_body != null:
				var top := fx.top_y
				if fx.school == "telekinesis":
					top = maxf(fx._slab_y, 0.0) + _col_h
				_col_body.global_position = fx.at + Vector3.UP * (top - _col_h * 0.5)
				if ph.has("fling") and not _pushed and fx.f >= fx.top_f:
					# (the pillar stops dead: whoever rides it flies on, DESIGN "ומעיף את מי שעליו")
					_pushed = true
					_lift_parts(fx, float(ph.fling), 0.0, dt)
				if fx.f >= fx.end_done_f or (fx.school == "ice" and fx._shattered):
					_col_body.get_parent().remove_child(_col_body)
					_col_body.queue_free()
					_col_body = null
		"push":
			if not _pushed and fx.f >= fx.rise_f + int(ph.after_f):
				_pushed = true
				_lift_parts(fx, float(ph.v_up), 0.0, dt)
		"updraft":
			if fx.f < fx.hold_end_f:
				_lift_parts(fx, float(ph.v_up), float(ph.accel), dt)
	var hj: Dictionary = _rl.hit_J
	if not _hit and hj.has(fx.school) and fx.f >= fx.rise_f + 4:
		_hit = true
		var best := _part_near(fx.at + Vector3.UP * 0.9)
		if best != null:
			_hit_body(fx, best.global_position, float(hj[fx.school]))


## Throws (accel 0: at once) or carries (toward v_up at accel) the dummy's parts that stand over the column.
func _lift_parts(fx: RaiseFx, v_up: float, accel: float, dt: float) -> void:
	if dummy == null or dummy.f == null:
		return
	for p in dummy.f.parts:
		var vp := p as VoxelPart
		if vp == null or not is_instance_valid(vp) or vp.severed:
			continue
		var d := Vector2(vp.global_position.x - fx.at.x, vp.global_position.z - fx.at.z).length()
		if d > fx.radius * 1.6:
			continue
		var lv := vp.linear_velocity
		lv.y = maxf(lv.y, v_up) if accel <= 0.0 else move_toward(lv.y, v_up, accel * dt)
		vp.linear_velocity = lv


func _part_near(p: Vector3) -> VoxelPart:
	if dummy == null or dummy.f == null:
		return null
	var best: VoxelPart = null
	var bd := INF
	for q in dummy.f.parts:
		var vp := q as VoxelPart
		if vp == null or not is_instance_valid(vp):
			continue
		var d := vp.global_position.distance_to(p)
		if d < bd:
			bd = d
			best = vp
	return best


## The Pit: the floor's collision opens (a square frame round the hole) and the hole's floor (a kinematic plug) goes down
## with the effect's plug, then comes back up level; the floor's own collision returns when it is done.
func _pit_physics(fx: RaiseFx) -> void:
	var fl := get_node_or_null("Floor")
	if _pit_frame == null and fx.f < fx.end_done_f:
		var r := fx.radius
		_pit_frame = StaticBody3D.new()
		_pit_frame.collision_layer = VoxelPart.LAYER_WORLD
		_pit_frame.collision_mask = 0
		var big := 30.0
		for b: Array in [[Vector3(0, -0.5, -(big + r) * 0.5 - r * 0.5), Vector3(big * 2.0, 1.0, big - r)],
				[Vector3(0, -0.5, (big + r) * 0.5 + r * 0.5), Vector3(big * 2.0, 1.0, big - r)],
				[Vector3(-(big + r) * 0.5 - r * 0.5, -0.5, 0), Vector3(big - r, 1.0, r * 2.0)],
				[Vector3((big + r) * 0.5 + r * 0.5, -0.5, 0), Vector3(big - r, 1.0, r * 2.0)]]:
			var cs := CollisionShape3D.new()
			var bs := BoxShape3D.new()
			bs.size = b[1]
			cs.shape = bs
			cs.position = b[0]
			_pit_frame.add_child(cs)
		add_child(_pit_frame)
		_pit_frame.global_position = Vector3(fx.at.x, 0, fx.at.z)
		_pit_plug = AnimatableBody3D.new()
		_pit_plug.collision_layer = VoxelPart.LAYER_WORLD
		_pit_plug.collision_mask = 0
		var pcs := CollisionShape3D.new()
		var pbs := BoxShape3D.new()
		pbs.size = Vector3(r * 2.0, 1.0, r * 2.0)
		pcs.shape = pbs
		_pit_plug.add_child(pcs)
		add_child(_pit_plug)
		_pit_plug.global_position = fx.at + Vector3.DOWN * 0.5
		if fl != null:
			for c in fl.get_children():
				if c is CollisionShape3D:
					(c as CollisionShape3D).disabled = true
	if _pit_plug != null:
		_pit_plug.global_position = fx.at + Vector3.DOWN * (fx.pit_depth + 0.5)
	if fx.f >= fx.end_done_f and _pit_frame != null:
		_clear_physics()


# ------------------------------------------------------------------------------------------------ the cameras

func _pose(c: Camera3D, m: Dictionary, fx: RaiseFx) -> void:
	var cams: Dictionary = _rl.cams
	var p := _point()
	var eye := Vector3.ZERO
	var look := Vector3.ZERO
	var fov := 50.0
	var which := "pit" if bool(m.reversed) else ("matrix" if not video else ("reel" if m.has("cut2") else "shoulder"))
	if video and bool(m.reversed) and not m.has("cut2"):
		which = "shoulder"
	var cc: Dictionary = cams[which]
	if which == "shoulder":
		var tip := caster.tip()
		eye = Vector3(caster.global_position.x + float(cc.side_m), tip.y + float(cc.up_m), tip.z + float(cc.back_m))
		look = tip.lerp(p + Vector3.UP * 0.6, float(cc.look_k))
	else:
		eye = p + Vector3(float(cc.side_m), float(cc.up_m), float(cc.dist_m))
		look = p + Vector3(0, float(cc.look_up_m), 0)
		# Keep the rider and the base in frame as the column reaches full height.
		if which == "pit":
			look.y = p.y + 0.48
			eye = p + (eye - p) * 1.10
		elif String(_rl.physics[m.school].mode) == "solid":
			look.y = p.y + 2.05
			if which == "matrix":
				eye = p + (eye - p) * 1.25
	fov = float(cc.fov)
	if video:
		if not m.has("pose"):
			m["pose"] = [Transform3D(Basis.looking_at(look - eye, Vector3.UP), eye), fov]
		c.transform = m.pose[0]
		c.fov = float(m.pose[1])
		director.feel._apply_camera()
		return
	c.position = eye
	c.look_at(look)
	c.fov = fov
