extends Node3D
## The VFX LAB (main.gd -- --probe vfx_lab; bible 8.2): a dark night-stone stage with a row of targets 12 m from the
## caster: a stone wall, a wood plank, a dummy wizard (the real wizard body: a hit goes through HitQueue and SpellHits into
## Wrecksmith's flesh and bones) and a Ward panel. A real wizard casts (his wand tip is where the orb forms; his wand arm
## points where he aims). Every spell is played through the VfxDirector, so lights, decals, hitstop, camera kick and sound
## cues are the game's own. Drawing only: the effects never move the physics (except the target's real damage).
##   VFX_SCENE=overview (default)  a fixed run of nine moments; with SHOT_DIR, saves vfx_lab_<moment>.png and the 3 x 3
##                                 contact sheet vfx_lab_overview.png; quits when done
##   VFX_SCENE=play                one spell: SCHOOL, FORM (bolt burst beam wall rune), SIZE (0 1 2), CHARGE (1..2.5),
##                                 VARIANT ("" perfect crumble backfire echo mix:<school>), TARGET (stone wood body ward
##                                 floor none), CAM (caster foe side close), SLOWMO (time scale), DUMP_DIR (every frame as
##                                 PNG), LOWGFX=1 (the low-graphics path); quits when the effect has ended
## Prints BEATS for every effect that ended (frames of its orb, release, impact) and the director's budgets.
## API: play(school, form, size, charge, variant, target) -> SpellFx

const STAGE := "vfx.lab.stage"

var headless := DisplayServer.get_name() == "headless"
var director: VfxDirector
var caster: Wizard
var dummy: Wizard
var stone: Breakable
var wood: Breakable
var ward: WardFx
var solid: SolidPieces
var cam: Camera3D
var t := 0.0
var shot_dir := OS.get_environment("SHOT_DIR")
var dump_dir := OS.get_environment("DUMP_DIR")
var scene := OS.get_environment("VFX_SCENE")
var tiles: Array = []              # [name, Image]
var _shots: Array = []
var _shot_t := 0.0
var _posed := -1                   # the moment the camera has gone to, waiting for its picture
var _posed_at := 0
var _frames := 0                   # rendered (processed) frames
var _state: Array = []             # per moment: {started, fx: Array, captured}
var _capturing := false
var _dump_n := 0
var _play_fx: SpellFx = null
var _play_started := false          # (once: a freed effect reads as null, and the spell must not be played again)
var _seen := 0
var _st: Dictionary = {}

const WARMUP_S := 1.0               # (the wizards settle on their feet before the first spell)
const POSE_FRAMES := 2             # (rendered frames between posing the camera and taking the picture)
const POSE_AHEAD_F := 4            # (the same, in the effects' 60 fps frames at the lab's 30 fps)
const STAGGER_S := 0.3             # (the moments overlap: each starts this long after the one before)
const PLAY_MAX_S := 12.0


func _ready() -> void:
	seed(11)
	if scene == "":
		scene = "overview"
	_st = VfxData.dict(STAGE)
	_stage()
	director = VfxDirector.attach(self, OS.get_environment("LOWGFX") == "1")
	director.camera = cam
	director.floor_y = 0.0
	director.feel.attach_camera(cam)
	var slow := OS.get_environment("SLOWMO")
	if slow != "":
		director.feel.base_time_scale = float(slow) if slow.is_valid_float() else VfxData.f("vfx.lab.slowmo")
		Engine.time_scale = director.feel.base_time_scale
	if scene == "overview":
		_shots = _overview()
	print("VFX LAB scene=%s headless=%s" % [scene, headless])


# ------------------------------------------------------------------------------------------------ the stage

func _stage() -> void:
	name = "VfxLab"
	Breakable.quiet = headless
	Wizard.stage(self, headless)
	Matter.attach(self)
	HitQueue.attach(self)
	Knockback.attach(self)          # (every hit pushes him: the real hit path, docs/tech/knockback.md)
	solid = SolidPieces.attach(self)  # (spell matter is solid: docs/DESIGN.md "חומר של קסם הוא מוצק")
	if not headless:
		SolidDraw.attach(self, solid)
	var lt := VfxData.dict("vfx.lab.light")
	var env_node := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.012, 0.016, 0.03)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.3, 0.36, 0.58)
	e.ambient_light_energy = float(lt.ambient)
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.tonemap_exposure = float(lt.exposure)
	e.glow_enabled = true
	e.glow_intensity = float(lt.glow)
	e.glow_hdr_threshold = float(lt.glow_threshold)
	e.fog_enabled = true
	e.fog_light_color = Color(0.04, 0.05, 0.1)
	e.fog_density = float(lt.fog)
	e.fog_sky_affect = 0.0
	env_node.environment = e
	add_child(env_node)
	var moon := DirectionalLight3D.new()
	moon.light_color = Color(0.62, 0.7, 1.0)
	moon.light_energy = float(lt.moon)
	moon.shadow_enabled = not headless
	moon.rotation = Vector3(deg_to_rad(-48.0), deg_to_rad(-35.0), 0.0)
	add_child(moon)
	var torch := OmniLight3D.new()
	torch.light_color = Color(1.0, 0.7, 0.4)
	torch.light_energy = float(lt.torch)
	torch.omni_range = float(lt.torch_range)
	torch.position = Vector3(-7.0, 2.6, 1.0)
	add_child(torch)
	# The floor: the courtyard's night stone (its model), a wide dark ground beyond, the Academy's wall behind the targets.
	var fl := StaticBody3D.new()
	fl.name = "Floor"
	fl.collision_layer = VoxelPart.LAYER_WORLD
	fl.collision_mask = 0
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(60, 1, 60)
	cs.shape = bs
	cs.position = Vector3(0, -0.5, 0)
	fl.add_child(cs)
	add_child(fl)
	if not headless:
		var v := VoxelArt.make("ac_floor")
		if v != null:
			fl.add_child(v)
		var mi := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(200, 200)
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.05, 0.06, 0.08)
		m.roughness = 1.0
		pm.material = m
		mi.mesh = pm
		mi.position = Vector3(0, -0.12, 0)
		fl.add_child(mi)
		var wall := VoxelArt.make("ac_wall_long")
		if wall != null:
			wall.position = Vector3(0, 0, float(_st.target_z) - 3.5)
			add_child(wall)
	var tz := float(_st.target_z)
	stone = Breakable.make(self, "sp_wall_stone", "stone", Vector3(float(_st.stone_x), 0, tz), 0.0, Courtyard._box(Vector3(0.6, 2.4, 0.45)), Vector3(0, 1.2, 0), [], {}, not headless)
	wood = Breakable.make(self, "ac_wood_screen", "wood", Vector3(float(_st.wood_x), 0, tz), 0.0, Courtyard._box(Vector3(2.4, 1.82, 0.16)), Vector3(0, 0.91, 0), [], {}, not headless)
	var cz := float(_st.caster_z)
	caster = Wizard.spawn(self, Vector3(0, 0, cz), Vector3(0, 0, tz), Color.hex(Tuning.i("look.robe_a_hex") << 8 | 0xff), 0, "fire", "Caster", "adept")
	dummy = Wizard.spawn(self, Vector3(float(_st.body_x), 0, tz), Vector3(float(_st.body_x), 0, cz), Color.hex(Tuning.i("look.robe_b_hex") << 8 | 0xff), 1, "ice", "Dummy", "scholar")
	quiet_wand(dummy)
	ward = WardFx.new()
	ward.position = Vector3(float(_st.ward_x), float(_st.ward_y), tz)
	ward.rotation.y = PI          # (its face toward the caster)
	add_child(ward)
	cam = Camera3D.new()
	cam.name = "LabCam"
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(cam)
	cam.current = true
	_camera("caster", "stone")


## The dummy's wand light off (lab only): his ice wand's tip light (wizard.wand_glow_range_m 1.3 m) reached his own chest
## and turned every wound and every earth chunk on him teal (fix round 1). The wand itself stays.
func quiet_wand(w: Wizard) -> void:
	if w != null and w._tip_light != null:
		w._tip_light.light_energy = 0.0


## Where a target is aimed at.
func target_point(target: String) -> Vector3:
	var tz := float(_st.target_z)
	var ay: Dictionary = _st.aim_y
	match target:
		"stone":
			return Vector3(float(_st.stone_x), float(ay.stone), tz + 0.23)
		"wood":
			return Vector3(float(_st.wood_x), float(ay.wood), tz + 0.08)
		"body":
			if dummy != null and is_instance_valid(dummy.f) and dummy.f.torso != null:
				# (on the robe over the chest, the side that faces the caster: the burst plays on cloth, not inside him)
				var tp := dummy.f.torso
				var toward := Vector3(0.0, 0.0, 1.0)
				return tp.global_position + toward * (tp.half_ext.z + float(ay.get("body_out", 0.04))) + Vector3(0, float(ay.get("body_up", 0.08)), 0)
			return Vector3(float(_st.body_x), float(ay.body), tz)
		"ward":
			return ward.global_position if ward.is_inside_tree() else ward.position
		"floor":
			return Vector3(0.0, float(ay.floor), float(_st.caster_z) - float(_st.rune_m))
		"caster":
			return caster.tip()
		"foe":
			# (a bolt at the foe: his chest, seen over his shoulder from his own camera)
			return target_point("body")
	return Vector3(0.0, float(ay.body), tz - 2.0)


## The foe camera: the dummy's own magister camera as the game places it (scripts/ordan/magister_cam.gd, tuning camera.*):
## pivot at his head, 3.4 m back along his look at the caster, 1.05 m up, 0.3 m to his wand side, pitched -6 deg, fov 62.
## This is how the foe sees an incoming spell in play (bible 6.9; fix round 1: it was a camera 0.4 m in front of his face).
func foe_eye() -> Vector3:
	return magister_pose(dummy, caster.global_position)[0]


## [eye, a point it looks at] of `w`'s magister camera, looking toward `toward`.
func magister_pose(w: Wizard, toward: Vector3) -> Array:
	var pivot := Vector3(float(_st.body_x), Tuning.f("camera.pivot_h_m"), float(_st.target_z))
	if w != null and is_instance_valid(w) and w.f != null and w.f.torso != null:
		# (as magister_cam.gd pivot(): over his trunk, as high as his head)
		var tp := w.f.torso.global_position
		pivot = Vector3(tp.x, tp.y - w.f.torso_y * w.f.S + Tuning.f("camera.pivot_h_m"), tp.z)
	var flat := Vector3(toward.x - pivot.x, 0.0, toward.z - pivot.z).normalized()
	var pitch := deg_to_rad(Tuning.f("camera.pitch_default_deg"))
	var look := flat * cos(pitch) + Vector3.UP * sin(pitch)
	var side := -1.0 if w != null and is_instance_valid(w) and w.wand_side() == "L" else 1.0
	var eye := pivot - look * Tuning.f("camera.distance_m") + Vector3.UP * Tuning.f("camera.height_m") + flat.cross(Vector3.UP) * Tuning.f("camera.side_m") * side
	return [eye, eye + look * 10.0]


func _surface_of(target: String) -> String:
	return {"stone": "stone", "wood": "wood", "body": "body", "ward": "ward", "floor": "floor"}.get(target, "none")


## Puts the lab camera at one of its four places: the caster's magister view, the foe's eye at 12 m, the side, a close-up.
func _camera(which: String, target: String) -> void:
	var cams: Dictionary = VfxData.dict("vfx.lab.cams")
	var cz := float(_st.caster_z)
	var tz := float(_st.target_z)
	var aim := target_point(target)
	var eye := Vector3.ZERO
	var look := aim
	var fov := 60.0
	match which:
		"foe":
			var mp := magister_pose(dummy, caster.global_position)
			eye = mp[0]
			look = mp[1]
			fov = Tuning.f("camera.fov_deg")
		"side":
			var c: Dictionary = cams.side
			eye = Vector3(float(c.x_m), float(c.up_m), (cz + tz) * 0.5)
			look = Vector3(0, float(c.up_m) - 0.3, (cz + tz) * 0.5)
			fov = float(c.fov)
		"close":
			var c: Dictionary = cams.close
			# (in front of what it looks at: toward the caster for a target, toward the targets for the caster's wand)
			var toward := -1.0 if target == "caster" else 1.0
			var outward := -1.0 if aim.x < -0.1 else 1.0     # (away from the lane the spells come down)
			eye = aim + Vector3(float(c.side_m) * outward, float(c.up_m), float(c.dist_m) * toward * (0.6 if target == "caster" else 1.0))
			fov = float(c.fov)
		_:
			var c: Dictionary = cams.caster
			eye = Vector3(float(c.side_m), float(c.up_m), cz + float(c.back_m))
			look = Vector3(aim.x * 0.6, aim.y, tz)
			fov = float(c.fov)
	cam.position = eye
	cam.look_at(look)
	cam.fov = fov
	if director != null:
		director.feel.attach_camera(cam)


# ------------------------------------------------------------------------------------------------ the API

## One spell from the caster's wand at `target` (stone, wood, body, ward, floor, none).
func play(school: String, form := "bolt", size := 1, charge := 1.0, variant := "", target := "stone", extra := {}) -> SpellFx:
	var to := target_point(target)
	caster.aim_point = to
	var from := caster.tip()
	var opts := {"school": school, "form": form, "size": size, "charge": charge, "variant": variant, "from": from, "to": to,
		"surface": _surface_of(target), "tip": caster.tip, "view": "caster", "caster_fighter": caster.f,
		"on_impact": func(fx: SpellFx, at: Vector3, n: Vector3, J: float) -> void: _struck(fx, target, at, n, J)}
	opts.merge(extra, true)
	return director.play(opts)


## A spell reached its target: the target takes the blow through its real path.
func _struck(fx: SpellFx, target: String, at: Vector3, n: Vector3, J: float) -> void:
	var table := VfxData.dict("vfx.lab.hit_J")
	var j_ref := VfxData.f("vfx.lab.bolt_kg") * float((Tuning.arr("spell.bolt_speed_mps"))[1])
	var k := J / maxf(j_ref, 0.001)
	# (a bigger, charged bolt's blast spreads over more of him: its blow by the blast's area over a medium bolt's x its
	# charge over the lab's; the great fully charged hit opens the robe onto flesh and bone. Lab stand-in until P3-2 wires
	# the spell's own damage)
	var rad: Array = Tuning.arr("spell.size_radius")
	k *= pow(float(rad[fx.size]) / float(rad[1]), 2.0) * pow(fx.charge / VfxData.f("vfx.lab.hit_charge_ref"), float(VfxData.f("vfx.lab.hit_charge_exp")))
	match target:
		"stone":
			if is_instance_valid(stone) and not stone.broken:
				stone.struck(at, float(table.stone) * k, fx.aim)
		"wood":
			if is_instance_valid(wood) and not wood.broken:
				wood.struck(at, float(table.wood) * k, fx.aim)
		"ward":
			ward.hit(at, director.palette.color(fx.school, "core"), float(table.ward) * k)
		"body":
			_hit_body(fx, at, float(table.body) * k)
	print("STRUCK %s by %s %s at f%d J=%.1f" % [target, fx.school, fx.form, fx.f, J])


## The dummy takes the spell as a HitEvent (the contract every spell hit goes through): the part nearest the point.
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
	ev.kind = {"fire": "burn", "ice": "stab", "air": "cut", "telekinesis": "push"}.get(fx.school, "blunt")
	ev.school = fx.school
	ev.point = at
	ev.normal = -fx.aim
	ev.velocity = fx.aim * fx.speed
	ev.mass_kg = J / maxf(fx.speed, 0.001)
	var el: Dictionary = Grammar.element(fx.school)
	ev.heat = float(el.heat)
	ev.wet = float(el.wet)
	ev.charge_e = float(el.charge)
	var d := at - best.global_position
	d.y = 0.0
	d = d.normalized() if d.length() > 0.01 else -fx.aim
	var face := best.global_position + d * (maxf(best.half_ext.x, best.half_ext.z) + 0.01)
	HitQueue.current.push(ev, dummy.f, best, J, face)
	director.body_hit(fx, best, at, -fx.aim)


# ------------------------------------------------------------------------------------------------ the overview

## The nine moments of the contact sheet: [name, camera, camera target, plays, when to capture].
## plays: [school, form, size, charge, variant, target, extra]; capture: [play index, beat ("" = the effect's frame), frames after];
## a sixth entry: the moment that must be taken before this one starts (its spells would cross that picture).
func _overview() -> Array:
	var lanes := []
	var schools: Array = VfxData.arr("vfx.mvp_schools")
	for i in schools.size():
		lanes.append([schools[i], "bolt", 1, 1.0, "", "lane%d" % i, {}])
	return [
		["rune", "side", "floor", [["air", "rune", 1, 1.0, "", "floor", {}]], [0, "trigger", 8]],
		["orb", "close", "caster", [["fire", "bolt", 2, 2.0, "", "none", {"hold_frames": 44}]], [0, "orb", 30]],
		["flight", "side", "none", lanes, [0, "release", 14]],
		["foe", "foe", "none", [["water", "bolt", 2, 1.6, "", "foe", {"threat": true, "view": "victim"}]], [0, "release", 26]],
		["earth_stone", "close", "stone", [["earth", "bolt", 2, 2.0, "", "stone", {}]], [0, "impact", 9]],
		["fire_wood", "close", "wood", [["fire", "bolt", 1, 1.5, "", "wood", {}]], [0, "impact", 4]],
		["ice_body", "close", "body", [["ice", "bolt", 1, 1.5, "", "body", {}]], [0, "impact", 7]],
		["tk_ward", "close", "ward", [["telekinesis", "bolt", 1, 1.5, "", "ward", {}]], [0, "impact", 6]],
		["beam", "side", "stone", [["fire", "beam", 1, 1.0, "", "stone", {}]], [0, "", 56], "earth_stone"],
	]


func _start_shot(k: int) -> void:
	var s: Array = _shots[k]
	var fxs: Array = []
	var schools: Array = VfxData.arr("vfx.mvp_schools")
	for p: Array in s[3]:
		var target := String(p[5])
		if target.begins_with("lane"):
			# Six lanes one above the other (seen from the side), each a bolt of its own school, fired a few frames apart.
			var i := int(target.substr(4))
			var y := 0.45 + float(i) * 0.42
			var from := Vector3(0.0, y, float(_st.caster_z) - 1.0)
			var to := Vector3(0.0, y, float(_st.target_z) - 2.0)
			fxs.append(director.play({"school": p[0], "form": "bolt", "size": p[2], "charge": p[3], "from": from, "to": to,
				"surface": "none", "hold_frames": 2 + i * 3}))
		else:
			fxs.append(play(String(p[0]), String(p[1]), int(p[2]), float(p[3]), String(p[4]), target, p[6]))
	_state[k] = {"started": true, "fx": fxs, "captured": false}
	print("SHOT %s at %.2f s" % [s[0], t])


func _due(k: int, ahead := 0) -> bool:
	var s: Array = _shots[k]
	var c: Array = s[4]
	var fxs: Array = _state[k].fx
	var v: Variant = fxs[int(c[0])] if fxs.size() > int(c[0]) else null
	if v == null or not is_instance_valid(v):
		return true
	var fx := v as SpellFx
	if fx.done:
		return true
	var beat := String(c[1])
	if beat == "":
		return fx.f >= int(c[2]) - ahead
	if not fx.beats.has(beat):
		return false
	return fx.f >= int((fx.beats[beat] as Dictionary).f) + int(c[2]) - ahead


func _capture(nm: String) -> void:
	_capturing = true
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	_capturing = false
	if img == null:
		print("NO IMAGE ", nm)
		return
	if shot_dir != "":
		img.save_png(shot_dir.path_join("vfx_lab_%s.png" % nm))
	tiles.append([nm, img])
	print("SAVED ", nm)


func _sheet() -> void:
	var tp: Array = VfxData.arr("vfx.lab.tile_px")
	var tw := int(tp[0])
	var th := int(tp[1])
	var sheet := Image.create(tw * 3, th * 3, false, Image.FORMAT_RGB8)
	sheet.fill(Color(0, 0, 0))
	var order := _shots.map(func(x: Array) -> String: return String(x[0]))
	tiles.sort_custom(func(a: Array, b: Array) -> bool: return order.find(a[0]) < order.find(b[0]))
	for i in tiles.size():
		var img: Image = (tiles[i][1] as Image).duplicate()
		img.convert(Image.FORMAT_RGB8)
		img.resize(tw, th, Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(img, Rect2i(0, 0, tw, th), Vector2i((i % 3) * tw, (i / 3) * th))
	sheet.save_png(shot_dir.path_join("vfx_lab_overview.png"))
	print("SAVED overview %dx%d (%d tiles)" % [sheet.get_width(), sheet.get_height(), tiles.size()])


# ------------------------------------------------------------------------------------------------ the run

func _process(dt: float) -> void:
	t += dt
	_frames += 1
	ward.step(dt)
	_report()
	if _capturing:
		return
	if dump_dir != "" and t >= WARMUP_S:
		_dump()
	if t < WARMUP_S:
		return
	if scene == "play":
		_run_play()
		return
	if _state.is_empty():
		for k in _shots.size():
			_state.append({"started": false, "fx": [], "captured": false})
		_shot_t = t
	var left := 0
	for k in _shots.size():
		var st: Dictionary = _state[k]
		var wait := String(_shots[k][5]) if (_shots[k] as Array).size() > 5 else ""
		var free: bool = wait == "" or _state[_shots.map(func(x: Array) -> String: return String(x[0])).find(wait)].captured
		if not st.started and t - _shot_t >= STAGGER_S * float(k) and free:
			_start_shot(k)
		if not st.captured:
			left += 1
	if left == 0:
		_finish()
		return
	# One moment at a time: the camera goes to its place a little ahead (the renderer draws a frame behind the scene),
	# and the picture is taken POSE_FRAMES rendered frames later, when the moment itself is on the screen.
	if _posed >= 0:
		if _frames >= _posed_at + POSE_FRAMES:
			var s: Array = _shots[_posed]
			(_state[_posed] as Dictionary).captured = true
			_posed = -1
			if not headless:
				_capture(String(s[0]))
			else:
				print("CAPTURE %s at %.2f s" % [s[0], t])
		return
	for k in _shots.size():
		var st: Dictionary = _state[k]
		if st.started and not st.captured and _due(k, POSE_AHEAD_F):
			var s: Array = _shots[k]
			_camera(String(s[1]), String(s[2]) if String(s[2]) != "none" else "body")
			_posed = k
			_posed_at = _frames
			break


func _run_play() -> void:
	if not _play_started:
		_play_started = true
		var target := OS.get_environment("TARGET") if OS.get_environment("TARGET") != "" else "stone"
		_camera(OS.get_environment("CAM") if OS.get_environment("CAM") != "" else "caster", target if target != "none" else "body")
		var sc := OS.get_environment("SCHOOL")
		var fm := OS.get_environment("FORM")
		var sz := OS.get_environment("SIZE")
		var ch := OS.get_environment("CHARGE")
		_play_fx = play(sc if sc != "" else "fire", fm if fm != "" else "bolt", int(sz) if sz != "" else 1,
			float(ch) if ch != "" else 1.0, OS.get_environment("VARIANT"), target)
		_shot_t = t
		return
	if director.live() == 0 or t - _shot_t > PLAY_MAX_S:
		_finish()


func _dump() -> void:
	_capturing = true
	await RenderingServer.frame_post_draw
	_capturing = false
	var img := get_viewport().get_texture().get_image()
	if img != null:
		img.save_png(dump_dir.path_join("frame_%04d.png" % _dump_n))
	_dump_n += 1


func _report() -> void:
	while _seen < director.history.size():
		var h: Dictionary = director.history[_seen]
		var b := ""
		for k in h.beats:
			b += " %s=f%d" % [k, int(h.beats[k].f)]
		print("BEATS %s %s%s" % [h.school, h.form, b])
		_seen += 1
	if director.history.size() >= VfxDirector.HISTORY_KEEP:
		_seen = mini(_seen, director.history.size())


func _finish() -> void:
	set_process(false)
	if scene == "overview" and shot_dir != "" and not tiles.is_empty():
		_sheet()
	var g := director.governor
	print("BUDGET lights_refused=%d stolen=%d evicted=%d scaled=%d refused=%d decals=%d emitters_live=%d" % [
		director.lights.refused, director.lights.stolen, g.evicted, g.scaled, g.refused, director.decals.count(), VoxelEmitter.live])
	print("CUES fired=%d gaps=%s" % [director.cues.fired.size(), director.cues.gaps.keys()])
	print("DUMMY torso voxels %d/%d" % [dummy.f.torso.alive_count, dummy.f.torso.fx.size()] if dummy != null and dummy.f != null else "DUMMY gone")
	print("DONE vfx_lab t=%.2f" % t)
	Engine.time_scale = 1.0
	Physique.forced = ""
	get_tree().quit(0)
