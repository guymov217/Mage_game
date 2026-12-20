extends "res://tests/ordan_sever_show.gd"
## The gore showcase (main.gd --probe ordan_gore_show; drawing, not a test): one demo of what a spell does to a wizard's
## body, in the courtyard at night, in four chapters (CHAPTER=1..4), each rendered twice from the same deterministic fight:
##   CAM=duel   the duel camera over the caster's shoulder, the foe 12 m away (duel.spawn_distance_m), as the player sees it;
##   CAM=close  a close camera on the victim so the wounds read (render it at --fixed-fps 90: every third frame plays at full
##              speed, all of them at 30 fps make the slow-motion repeats; the marks the log prints say where).
## 1 knockback: a medium hit staggers him, a great charged hit knocks him off his feet and throws him, a blast throws two.
## 2 limbs: a hand (an oblique cut), the other forearm (a level cut), a leg below the knee (from behind); each two stages.
## 3 the head: a slanted cut takes it off, it falls clear, the stump (flesh round the spine) and the head both read, the
##   round ends.
## 4 the body cut in two: great cuts through his trunk at the waist split him (Fighter._bisect), the halves come apart and
##   fall, both cut faces read (flesh, spine, organs, blood), the round ends.
## Every hit goes the real way (HitEvent -> HitQueue / SpellHits.apply -> Knockback, HitChips, Fighter.apply_hit); the
## spells are stand-ins drawn here (a glowing orb for a bolt, a pale air blade for a cut: the executors' VFX are P3-2).
## The cut helpers (_setup, _world, _faces, _ends, _open_view, _frame_on) are the sever probe's.

const LANE_Z := [-6.4, -5.6, -6.4, -6.4]   # each chapter's lane (z): between the columns and the long wall, no low wall or
										   # fountain in the duel camera's way (the limbs a little further off the wall: he
										   # staggered into it and the camera with him)
const CAM_WALL_M := 0.25     # the close camera keeps this far in front of a wall between it and what it watches
const CUT_SCHOOL := "air"
const CUT_J := 60.0          # a large cut (as test_ordan_bisect / the sever probe)
const BLOW_GAP_S := 0.6      # between cuts
const TRUNK_J := 60.0       # a great cut on the trunk (wizard.bisect_min_J is 50)
const FLY_S := 0.3
const TRAIL := 4             # the blade's fading copies behind it           # a blade's flight from the wand

var chapter := int(OS.get_environment("CHAPTER")) if OS.get_environment("CHAPTER") != "" else 1
var view := OS.get_environment("CAM") if OS.get_environment("CAM") != "" else "close"
var caster: Wizard
var C := Vector3(-7.0, 0.0, -6.4)   # the caster
var V := Vector3(5.0, 0.0, -6.4)    # the victim, 12 m from him (duel.spawn_distance_m)
var _last_look := Vector3.ZERO
var victims: Array = []
var shot := {}
var _tick := 0
var sim := 0.0          # the fight's own clock (s): slow motion runs it slower, the waits are on it
var _slow := false
const DUEL_WINDOW := [[3.1, 6.6], [11.6, 14.6], [2.4, 5.7], [6.9, 11.2]]
const SLOW_RATE := 1.0 / 3.0   # slow motion: a third of the speed (the movie at 30 fps holds 90 a second of the fight)
const SLOW_HOLD := 1.3         # this long of the fight (s) played slow at a moment that matters
var _over := ""


func _ready() -> void:
	seed(23 + chapter)
	C.z = float(LANE_Z[clampi(chapter - 1, 0, 3)])
	V.z = C.z
	court = Courtyard.new()
	add_child(court)
	court.build(DisplayServer.get_name() == "headless")
	if Fx.current == null:
		add_child(Fx.new(DisplayServer.get_name() == "headless"))
	cam = Camera3D.new()
	add_child(cam)
	cam.current = true
	key = OmniLight3D.new()
	key.light_color = Color(1.0, 0.95, 0.88)
	key.light_energy = 0.0 if view == "duel" else 0.7
	key.omni_range = 5.0
	add_child(key)
	caster = Wizard.spawn(court, C, V, Color.hex(Tuning.i("look.robe_a_hex") << 8 | 0xff), 0, "fire", "Caster", "adept")
	var cl := CanvasLayer.new()
	add_child(cl)
	caption = _label(cl, 38, Vector2(56, 36))
	sub = _label(cl, 28, Vector2(56, 92))
	if view == "duel":
		var tag := _label(cl, 24, Vector2(56, 900 - 70))
		tag.text = "duel view: the caster's camera, the foe 12 m away"
	court.rules.round_over.connect(func(_w: int, _l: int, cause: String) -> void:
		_over = cause
		print("GORE round_over %s frame %d" % [cause, Engine.get_process_frames()]))
	_duel_cam()
	_run()


func _physics_process(dt: float) -> void:
	_tick += 1
	sim += dt
	if view != "duel" and OS.get_environment("RFROM") != "":
		# (RFROM / RTO: only this stretch of the fight drawn (s), the rest skipped: a piece of a render done again.)
		var r_on := sim >= float(OS.get_environment("RFROM")) and (OS.get_environment("RTO") == "" or sim <= float(OS.get_environment("RTO")))
		if r_on != RenderingServer.render_loop_enabled:
			RenderingServer.render_loop_enabled = r_on
			print("RENDER %s frame %d sim %.3f" % ["on" if r_on else "off", Engine.get_process_frames(), sim])
	if view == "duel":
		# (The duel camera's shot is one moment of the chapter (DUEL_WINDOW, s of the fight): the rest is not drawn, for the
		# time a frame takes here; the movie repeats the last frame there, and those frames are cut.)
		var w: Array = DUEL_WINDOW[clampi(chapter - 1, 0, 3)]
		var on := sim >= float(w[0]) and sim <= float(w[1])
		if on != RenderingServer.render_loop_enabled:
			RenderingServer.render_loop_enabled = on
			print("DUEL %s frame %d sim %.3f" % ["on" if on else "off", Engine.get_process_frames(), sim])


## Slow motion on / off (Engine.time_scale: the fight runs at SLOW_RATE; its steps are smaller, the same fight). The marks say
## which frames of the movie are slow: every third of them plays at full speed, all of them make the slow repeat.
func _slow_mo(on: bool) -> void:
	if on == _slow or view == "duel":
		return
	_slow = on
	Engine.time_scale = SLOW_RATE if on else 1.0
	print("SLOW %s frame %d sim %.3f" % ["on" if on else "off", Engine.get_process_frames(), sim])


## Slow motion from now for SLOW_HOLD of the fight (or `s`), then full speed again (not waited for).
func _slow_for(s := SLOW_HOLD) -> void:
	_slow_mo(true)
	var end := sim + s
	while sim < end:
		await get_tree().physics_frame
	_slow_mo(false)


func _process(dt: float) -> void:
	print("F %d %.4f" % [Engine.get_process_frames(), sim])   # (each movie frame's time in the fight: the cut list)
	if view == "duel":
		_duel_cam()
	else:
		_close_cam(dt)
		_keep_clear()


func _frame_on(look: Vector3, from_dir: Vector3, dist: float, rate: float, dt: float) -> void:
	_last_look = look
	super._frame_on(look, from_dir, dist, rate, dt)


## The close camera never behind a wall: a ray from what it watches back to it; a wall (the world) on the way brings it in
## to CAM_WALL_M in front of the wall (he staggered against the courtyard's wall and the camera looked at its back side).
func _keep_clear() -> void:
	if _last_look == Vector3.ZERO:
		return
	var rq := PhysicsRayQueryParameters3D.create(_last_look, cam.global_position, VoxelPart.LAYER_WORLD)
	var hit := get_world_3d().direct_space_state.intersect_ray(rq)
	if hit.is_empty():
		return
	var hp: Vector3 = hit.position
	var back := (_last_look - hp)
	if back.length() < CAM_WALL_M * 2.0:
		return
	cam.global_position = hp + back.normalized() * CAM_WALL_M
	cam.look_at(_last_look)


func _mark(what: String) -> void:
	print("MARK %s frame %d tick %d sim %.3f" % [what, Engine.get_process_frames(), _tick, sim])


func _say(a: String, b := "") -> void:
	caption.text = a
	sub.text = b
	print("GORE say %d %s | %s" % [Engine.get_process_frames(), a, b])


func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _secs(s: float) -> void:
	var end := sim + s - 0.5 / 120.0
	while sim < end:
		await get_tree().physics_frame


func _victim(at: Variant = null) -> Fighter:
	var w := Wizard.spawn(court, at if at != null else V, C, Color.hex(Tuning.i("look.robe_b_hex") << 8 | 0xff), 1, "ice", "Victim", "master")
	victims.append(w)
	return w.f


func _clear() -> void:
	for w in victims:
		if is_instance_valid(w):
			if Combat.current != null:
				Combat.current.fighters.erase((w as Wizard).f)
			(w as Node).queue_free()
	victims.clear()
	await _steps(2)


func _run() -> void:
	await _secs(1.0)
	match chapter:
		1:
			await _knockback()
		2:
			await _limbs()
		3:
			await _head()
		_:
			await _halves()
	_mark("end")
	Physique.forced = ""
	get_tree().quit(0)


# ------------------------------------------------------------------------------------------------ cameras

## Over the caster's right shoulder, down the 12 m lane to the foe (fov 30: the foe stands near a quarter of the screen).
func _duel_cam() -> void:
	cam.fov = 30.0
	cam.position = C + Vector3(-1.6, 2.5, -0.75)
	cam.look_at(V + Vector3(0.5, 0.9, 0.5))


func _close_cam(dt: float) -> void:
	var kind := String(shot.get("kind", "side"))
	match kind:
		"side":
			var look: Vector3 = shot.get("look", V + Vector3(1.2, 0.9, 0.0))
			var fo: Variant = shot.get("follow")
			if fo is Fighter and is_instance_valid(fo) and is_instance_valid((fo as Fighter).torso):
				# (Along the lane with him as he is thrown: he left the frame flying.)
				var tx: float = (fo as Fighter).torso.global_position.x
				shot["fx"] = lerpf(float(shot.get("fx", look.x)), maxf(look.x, tx), 1.0 - exp(-3.0 * dt))
				look.x = float(shot.fx)
			var from: Vector3 = shot.get("from", Vector3(0.0, 0.25, 1.0))
			cam.fov = float(shot.get("fov", 45.0))
			_frame_on(look, from, float(shot.get("dist", 4.8)), 3.0 if shot.has("moved") else 0.0, dt)
			shot["moved"] = true
		"cut":
			_cut_cam(dt)
		"halves":
			_halves_cam(dt)
		"view":
			# (A still look at one end, chosen once: _open_view)
			cam.fov = 40.0
			var nd: Node3D = shot.node
			if not is_instance_valid(nd):
				return
			var look: Vector3 = nd.global_transform * (shot.lp as Vector3)
			if not shot.has("way"):
				shot["way"] = _open_view(look, shot.from, float(shot.dist), shot.get("mine") as VoxelPart)
			_frame_on(look, shot.way, float(shot.dist), 0.0, dt)
			key.position = look + (cam.position - look).normalized() * 1.6 + Vector3(0, 0.9, 0)


## On a cut (the sever probe's video camera): from his front and the part's outer side, against the blade's way, the cut
## point in the middle; once off, back off until both ends are in the frame, never inside him or under the floor.
func _cut_cam(dt: float) -> void:
	cam.fov = 40.0
	var s: Dictionary = shot.s
	var f: Fighter = s.f
	var p: VoxelPart = s.p
	if not is_instance_valid(p) or not is_instance_valid(f.torso):
		return
	var wv := _world(s)
	var tb := f.torso.global_transform.basis.orthonormalized()
	var front: Vector3 = tb * Vector3(0, 0, 1)
	var out: Vector3 = p.global_position - f.torso.global_position
	out.y = 0.0
	out = out.normalized() if out.length() > 0.05 else tb * Vector3(1, 0, 0)
	var way: Vector3 = wv[1]
	way.y = 0.0
	var leg := String(s.slot) in ["thigh", "shin", "foot"]
	var from := front * 0.7 + out * 0.6 - way * 0.35 + Vector3.UP * (0.15 if leg else 0.35)
	if shot.has("from"):
		from = shot.from
	var dist := float(shot.get("dist", 1.5 if leg else 1.2))
	if not p.severed:
		_frame_on((wv[0] as Vector3) + Vector3.UP * float(shot.get("lift", 0.0)), from, dist, 4.0, dt)
		return
	var ends := _ends(s)
	_both(ends[0], ends[1], f, front, dist, dt)


## Both ends in the frame (a part and its stump, or the two halves): the camera stays on the side it watched from, backs off
## while either end is near the frame's edge, never inside him nor under the floor.
func _both(e0: Vector3, e1: Vector3, f: Fighter, front: Vector3, dist: float, dt: float) -> void:
	if not shot.has("cam0"):
		shot["cam0"] = cam.position
	var mid := e0.lerp(e1, 0.5)
	var side: Vector3 = (shot.cam0 as Vector3) - e0
	side.y = maxf(side.y, 0.25 * side.length())
	var vp := get_viewport().get_visible_rect().size
	var edge := false
	for e: Vector3 in [e0, e1]:
		var sp := cam.unproject_position(e)
		if cam.is_position_behind(e) or sp.x < vp.x * 0.12 or sp.x > vp.x * 0.88 or sp.y < vp.y * 0.15 or sp.y > vp.y * 0.85:
			edge = true
	shot["extra"] = minf(2.0, float(shot.get("extra", 0.0)) + (1.2 * dt if edge else 0.0))
	var want := e0 + side.normalized() * (clampf(e0.distance_to(e1) * 1.4 + 0.8, dist, 3.4) + float(shot.extra))
	if is_instance_valid(f.torso):
		var off := want - f.torso.global_position
		off.y = 0.0
		if off.length() < CAM_CLEAR:
			want += off.normalized() * (CAM_CLEAR - off.length()) if off.length() > 0.001 else front * CAM_CLEAR
	want.y = maxf(want.y, CAM_FLOOR)
	cam.position = cam.position.lerp(want, 1.0 - exp(-2.5 * dt))
	_last_look = mid
	if cam.position.distance_to(mid) > 0.05:
		cam.look_at(mid)
	key.position = cam.position + Vector3(0, 0.6, 0) + (mid - cam.position) * 0.3


func _halves_cam(dt: float) -> void:
	cam.fov = 40.0
	var torso: VoxelPart = shot.torso
	var piece: Node3D = shot.piece
	if not is_instance_valid(torso) or not is_instance_valid(piece):
		return
	var f: Fighter = (shot.s as Dictionary).f
	var e0: Vector3 = torso.global_transform * (shot.face_t as Vector3)
	var e1: Vector3 = piece.global_transform * _chunk_centre(piece)
	_both(e0, e1, f, torso.global_transform.basis.orthonormalized() * Vector3(0, 0, 1), 2.0, dt)


## The camera to a still look at `node`'s point `lp` (its own frame) from `from`, `dist` away.
func _view(node: Node3D, lp: Vector3, from: Vector3, dist: float, mine: VoxelPart = null) -> void:
	shot = {"kind": "view", "node": node, "lp": lp, "from": from.normalized(), "dist": dist, "mine": mine}


# ------------------------------------------------------------------------------------------------ the spells (stand-ins)

func _orb(school: String, r: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	mi.mesh = sm
	var mat := StandardMaterial3D.new()
	var col := Wizard.school_color(school)
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 3.0
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mi.material_override = mat
	add_child(mi)
	var l := OmniLight3D.new()
	l.light_color = col
	l.light_energy = 1.6
	l.omni_range = 2.5
	mi.add_child(l)
	return mi


## The impact: a flash in the school's colour, swelling and gone in 0.2 s, and sparks.
func _flash(at: Vector3, school: String, J: float) -> void:
	var col := Wizard.school_color(school)
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.5
	sm.height = 1.0
	mi.mesh = sm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(col.r, col.g, col.b, 0.7)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 2.5
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mi.material_override = mat
	add_child(mi)
	mi.global_position = at
	var l := OmniLight3D.new()
	l.light_color = col
	l.light_energy = 3.0
	l.omni_range = 3.0
	mi.add_child(l)
	var big := clampf(0.12 + J / 900.0, 0.14, 0.4)
	if Fx.current != null:
		Fx.current.burst("sparks", at, int(clampf(J / 6.0, 8.0, 40.0)), Vector3.UP, 1.0, col)
	var t0 := sim
	while true:
		if not is_instance_valid(mi):
			return
		var u := minf(1.0, (sim - t0) / 0.2)
		mi.scale = Vector3.ONE * big * (0.6 + 1.4 * u)
		mat.albedo_color.a = 0.7 * (1.0 - u)
		l.light_energy = 3.0 * (1.0 - u)
		if u >= 1.0:
			break
		await get_tree().physics_frame
	mi.queue_free()


## A bolt of `J` N s from the caster's wand to `part` (0.25 s), landing as a blunt hit along `dir`.
func _bolt(f: Fighter, part: VoxelPart, J: float, school: String, r: float, dir := Vector3(1, 0, 0)) -> void:
	var start := caster.tip()
	var orb := _orb(school, r)
	Sfx.play("whoosh", start, 0.25)
	var t0 := sim
	while true:
		var u := minf(1.0, (sim - t0 + 1.0 / 120.0) / 0.25)
		var to := part.global_position - dir * (maxf(part.half_ext.x, part.half_ext.z) + 0.01)
		orb.global_position = start.lerp(to, u)
		await get_tree().physics_frame
		if u >= 1.0:
			break
	var ev := HitEvent.new()
	ev.school = school
	ev.kind = "blunt"
	ev.velocity = dir * 22.0
	ev.mass_kg = J / 22.0
	ev.point = part.global_position - dir * (maxf(part.half_ext.x, part.half_ext.z) + 0.01)
	court.hits.push(ev, f, part)
	_flash(ev.point, school, J)
	await _secs(4.0 / 120.0)
	orb.queue_free()


func _air_blade(alpha := 0.6) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.5, 0.004, 0.035)
	mi.mesh = bm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.82, 0.83, 0.85, alpha)   # (air: pale grey-white, unsaturated, no glow)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


## A cut spell from the caster's wand: an air blade flies (FLY_S) on a curve that ends along the cut's own way and edge
## line, and lands at the cut point (`strike` does the hit). Returns what the hit did.
func _cut(s: Dictionary, strike: Callable) -> Dictionary:
	var bl := _air_blade()
	var trail: Array = []   # (fainter copies where it was: a streak, not a card)
	for k in TRAIL:
		trail.append(_air_blade(0.4 * (1.0 - float(k + 1) / float(TRAIL + 1))))
	var past: Array = []
	var p0 := caster.tip()
	Sfx.play("whoosh", p0, 0.3)
	var t0 := sim
	while true:
		var wv := _world(s)
		var b: Vector3 = wv[0]
		var a: Vector3 = b - (wv[1] as Vector3) * 2.2 + Vector3.UP * 0.3
		var u := minf(1.0, (sim - t0 + 1.0 / 120.0) / FLY_S)
		var q := p0.lerp(a, u).lerp(a.lerp(b, u), u)
		var tg := (2.0 * (1.0 - u) * (a - p0) + 2.0 * u * (b - a)).normalized()
		var x: Vector3 = wv[2]
		x = (x - tg * x.dot(tg)).normalized()
		bl.global_basis = Basis(x, tg.cross(x).normalized(), tg)
		bl.global_position = q
		past.push_front(bl.global_transform)
		for k in TRAIL:
			var at := mini((k + 1) * 3, past.size() - 1)
			(trail[k] as MeshInstance3D).global_transform = past[at]
		await get_tree().physics_frame
		if u >= 1.0:
			break
	bl.queue_free()
	for tb: MeshInstance3D in trail:
		tb.queue_free()
	return strike.call(s)


func _strike_air(s: Dictionary) -> Dictionary:
	var f: Fighter = s.f
	var p: VoxelPart = s.p
	p.hp = 1000.0
	f.torso.hp = 1000.0
	if p != f.head:
		f.head.hp = 1000.0
	f.blood = 100.0
	var w := _world(s)
	var ev := HitEvent.new()
	ev.kind = "cut"
	ev.school = CUT_SCHOOL
	ev.point = w[0]
	ev.velocity = (w[1] as Vector3) * SPEED
	SpellHits.set_edge(ev, w[2])
	ev.mass_kg = CUT_J / SPEED
	var host: VoxelPart = s.host
	var np_w: Vector3 = (w[2] as Vector3).cross(w[1]).normalized()
	var res := SpellHits.apply(ev, f, p)
	s.blows = int(s.blows) + 1
	if p.severed and int(s.off) < 0:
		s.off = s.blows
		if host != null and is_instance_valid(host):
			s.np_host = host.global_transform.basis.orthonormalized().inverse() * np_w
		s.np_part = (s.e as Vector3).cross(s.v as Vector3).normalized()
	return res


func _what(p: VoxelPart, res: Dictionary) -> String:
	if p.severed:
		return "off"
	if res.get("stage_one", false):
		return "held on: the first stage (deep cut, bone broken)"
	if p.hanging:
		return "hanging by a strip"
	return "bone broken" if p.fracture >= 2 else "cut deeper"


## Cuts on `s` until the part is off (at most 8), a caption a blow. Returns the blow it came off on (or -1).
func _cut_off(s: Dictionary, title: String, slow_at := 99) -> int:
	var p: VoxelPart = s.p
	var f: Fighter = s.f
	var slowed := false
	for k in 8:
		if int(s.blows) + 1 >= slow_at and not slowed:
			slowed = true
			_slow_for(FLY_S + SLOW_HOLD)   # (the blow it comes off on, slow: as the headless run of this fight found it)
		var res := await _cut(s, _strike_air)
		var what := _what(p, res)
		if f.state == "dead" and not p.severed and not s.has("dead"):
			s["dead"] = true
			what += " - he is dead"
		if p.severed and not slowed:
			slowed = true
			_slow_for()
		_say(title, "cut %d: %s" % [int(s.blows), what])
		print("GORE %s%s cut %d: %s" % [s.slot, s.side, int(s.blows), what])
		if p.severed:
			_mark("off_" + String(s.slot) + String(s.side))
			return int(s.blows)
		await _secs(BLOW_GAP_S)
	return -1


# ------------------------------------------------------------------------------------------------ 1 knockback

func _knockback() -> void:
	var f := _victim()
	shot = {"kind": "side", "look": V + Vector3(1.0, 0.85, 0.0), "from": Vector3(0.05, 0.22, 1.0), "dist": 5.6, "fov": 44.0, "follow": f}
	_say("1. Knockback", "a medium hit (31 N s): he staggers a step")
	await _secs(0.4)
	_mark("medium")
	await _bolt(f, f.torso, 31.0, "fire", 0.1)
	await _secs(1.8)
	_say("1. Knockback", "a great charged hit (138 N s): off his feet and thrown")
	_mark("great")
	_slow_for(0.25 + SLOW_HOLD)
	await _bolt(f, f.torso, 0.5 * 3.2 * 30.0 * 2.875, "fire", 0.16)
	await _secs(2.6)
	await _clear()
	var a := _victim(V + Vector3(0.0, 0.0, -0.7))
	var b := _victim(V + Vector3(0.0, 0.0, 0.7))
	shot = {"kind": "side", "look": V + Vector3(0.6, 0.8, 0.0), "from": Vector3(0.35, 0.3, 1.0), "dist": 6.0, "fov": 46.0}
	_say("1. Knockback", "a blast between two wizards: both thrown away from its centre")
	await _secs(0.8)
	var centre := V + Vector3(-0.2, 0.9, 0.0)
	var orb := _orb("fire", 0.14)
	var p0 := caster.tip()
	_slow_for(0.25 + SLOW_HOLD)
	var t0 := sim
	while true:
		var u := minf(1.0, (sim - t0 + 1.0 / 120.0) / 0.25)
		orb.global_position = p0.lerp(centre, u)
		await get_tree().physics_frame
		if u >= 1.0:
			break
	_mark("blast")
	var ev := HitEvent.new()
	ev.school = "fire"
	ev.kind = "blunt"
	ev.point = centre
	ev.radius_m = 2.4
	ev.velocity = Vector3(12.0, 0, 0)
	ev.mass_kg = 40.0 / 12.0
	Sfx.play("boom", centre, 0.8)
	court.hits.push_area(ev, a)
	court.hits.push_area(ev, b)
	if Fx.current != null:
		Fx.current.burst("sparks", centre, 40, Vector3.UP, 1.4, Wizard.school_color("fire"))
	var mat := orb.material_override as StandardMaterial3D
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var t1 := sim
	while true:
		var k := minf(1.0, (sim - t1 + 1.0 / 120.0) / 0.25)
		orb.scale = Vector3.ONE * (1.0 + 9.0 * k)
		mat.albedo_color.a = 0.8 * (1.0 - k)
		await get_tree().physics_frame
		if k >= 1.0:
			break
	orb.queue_free()
	await _secs(2.4)


# ------------------------------------------------------------------------------------------------ 2 limbs

func _limbs() -> void:
	var f := _victim()
	var plan := [["hand", "L", "obl30", "2. Limbs: a hand off at the wrist (an oblique cut)", 2],
		["fore", "R", "across", "2. Limbs: the other forearm off (a level cut)", 4],
		["shin", "L", "behind", "2. Limbs: a leg off below the knee (a cut from behind)", 4]]
	for ph: Array in plan:
		var s := _setup(f, ph[0], ph[1], ph[2])
		shot = {"kind": "cut", "s": s}
		_say(ph[3], "")
		await _secs(0.5)
		await _cut_off(s, ph[3], ph[4])
		if (s.p as VoxelPart).severed:
			sub.text += " - flesh and bone at both ends"
		await _secs(1.6)


# ------------------------------------------------------------------------------------------------ 3 the head

func _head() -> void:
	var f := _victim()
	court.rules.watch(victims[0])
	var s := _setup(f, "head", "", "tilt30")
	shot = {"kind": "cut", "s": s, "dist": 1.35}
	var title := "3. The head: a slanted cut at the neck"
	_say(title, "")
	await _secs(0.5)
	var off := await _cut_off(s, title, 3)
	if off < 0:
		return
	sub.text += " - he is dead, the round is over"
	await _secs(1.8)
	# (Both cut ends, still: the stump on his shoulders seen down along its cut, then the head where it lies.)
	var fc := _faces(s)
	var host: VoxelPart = s.host
	if is_instance_valid(host):
		var st: Vector3 = (fc[0] as Array)[0]
		var n: Vector3 = (fc[0] as Array)[1]
		var from := n.normalized()
		from.y = maxf(from.y, 0.0)
		from = (from + Vector3.UP * 0.9).normalized()
		_view(host, host.global_transform.affine_inverse() * st, from, 0.75, host)
		_say(title, "the stump on his shoulders: flesh round the top of the spine" + ("  (round over: %s)" % _over if _over != "" else ""))
		_mark("stump")
		await _secs(1.8)
	var p: VoxelPart = s.p
	var hf: Vector3 = (fc[1] as Array)[0]
	var hn: Vector3 = (fc[1] as Array)[1]
	var hfrom := hn.normalized()
	if hfrom.y < 0.2:
		hfrom.y = 0.0
		hfrom = (hfrom.normalized() if hfrom.length() > 0.1 else Vector3(0, 0, 1)) + Vector3.UP * 0.4
	_view(p, p.global_transform.affine_inverse() * hf, hfrom, 0.65, p)
	_say(title, "the head: its cut face, flesh and the spine")
	_mark("head")
	await _secs(1.8)


# ------------------------------------------------------------------------------------------------ 4 the body cut in two

func _trunk_case(f: Fighter, y: float, from_left := true) -> Dictionary:
	var p := f.torso
	var v := Vector3(1, 0, 0) if from_left else Vector3(-1, 0, 0)
	var e := Vector3(0, 0, 1)
	var np := e.cross(v).normalized()
	var vfs := p.vf * p.part_scale
	var c := Vector3(0.0, y, 0.0)
	var lps := p.local_positions()
	var best := INF
	var at := c
	for i in lps.size():
		var d: Vector3 = lps[i] - c
		if absf(d.dot(np)) < vfs and absf(d.dot(e)) < 0.6 * vfs and d.dot(v) < best:
			best = d.dot(v)
			at = lps[i]
	return {"f": f, "p": p, "slot": "trunk", "side": "", "v": v, "e": e, "lp": at - v * 0.5 * vfs, "blows": 0, "off": -1, "host": null}


func _strike_trunk(s: Dictionary) -> Dictionary:
	var f: Fighter = s.f
	var p: VoxelPart = s.p
	p.hp = 1000.0
	f.head.hp = 1000.0
	f.blood = 100.0
	var w := _world(s)
	var ev := HitEvent.new()
	ev.kind = "cut"
	ev.school = CUT_SCHOOL
	ev.point = w[0]
	ev.velocity = (w[1] as Vector3) * SPEED
	SpellHits.set_edge(ev, w[2])
	ev.mass_kg = TRUNK_J / SPEED
	var res := SpellHits.apply(ev, f, p)
	s.blows = int(s.blows) + 1
	return res


func _halves() -> void:
	var f := _victim()
	court.rules.watch(victims[0])
	# (Blades from both his sides in turn, as a duel's: the slots meet in his middle, and the pushes do not walk him off.)
	var sides := [_trunk_case(f, -0.12, true), _trunk_case(f, -0.12, false)]
	var s: Dictionary = sides[0]
	var tb := f.torso.global_transform.basis.orthonormalized()
	shot = {"kind": "cut", "s": s, "dist": 2.7, "lift": 0.2, "from": (tb * Vector3(0, 0, 1)) * 0.8 + (tb * Vector3(1, 0, 0)) * 0.5 + Vector3.UP * 0.3}
	var title := "4. The body cut in two: great cuts through the trunk at the waist"
	_say(title, "")
	await _secs(0.5)
	var res := {}
	var blows := 0
	for k in 10:
		s = sides[k % 2]
		shot.s = s
		if blows + 1 == 8:
			_slow_for(FLY_S + SLOW_HOLD + 0.4)   # (the blow that halves him, slow: as the headless run of this fight found it)
		res = await _cut(s, _strike_trunk)
		blows += 1
		s.blows = blows
		if res.has("half_piece"):
			break
		var what := "held on: the first stage (cut deep, the halves still held)" if res.get("stage_one", false) else "cut deeper"
		_say(title, "cut %d: %s" % [int(s.blows), what])
		print("GORE trunk cut %d: %s state %s torso_y %.2f removed %d" % [int(s.blows), what, f.state, f.torso.global_position.y, (res.get("removed", []) as Array).size()])
		await _secs(BLOW_GAP_S)
	if not res.has("half_piece"):
		print("GORE trunk never split")
		return
	_mark("halves")
	print("GORE trunk split on cut %d (bisected %s, state %s)" % [int(s.blows), str(res.get("bisected", [])), f.state])
	_say(title, "cut %d: in two - the halves come apart, flesh, spine and guts at both faces; dead, the round is over" % int(s.blows))
	var piece: Node3D = res.half_piece
	var torso := f.torso
	var face_t: Vector3 = torso.get_meta("cut_face") if torso.has_meta("cut_face") else torso.ca
	var face_w := torso.global_transform * face_t
	var face_h := piece.global_transform.affine_inverse() * face_w
	# (Both halves in the frame while they fall: the same backing-off camera, the two ends the trunk's face and the half.)
	shot = {"kind": "halves", "s": s, "torso": torso, "piece": piece, "face_t": face_t, "cam0": cam.position}
	await _secs(2.2)
	# (Both faces, still: the lower half's (hips and legs), then the upper's (his trunk, the spine), from where no body is
	# in the way.)
	var up_w := torso.global_transform * face_t
	var tc := _centre(torso)
	var nu := (up_w - tc).normalized()
	var lo_w := piece.global_transform * face_h
	var pc := piece.global_transform * _chunk_centre(piece)
	var nl := (lo_w - pc).normalized()
	_view(piece, face_h, nl + Vector3.UP * 0.9, 1.15, null)
	_say(title, "the lower half: hips and legs, the cut face - flesh, the spine, the guts" + ("  (round over: %s)" % _over if _over != "" else ""))
	_mark("face_lower")
	await _secs(1.9)
	_view(torso, face_t, nu + Vector3.UP * 0.9, 1.15, torso)
	_say(title, "the upper half: his trunk, the cut face - flesh, the spine, blood")
	_mark("face_upper")
	await _secs(1.9)


## The middle of a Chunk (its drawn cells), in its own frame.
func _chunk_centre(piece: Node3D) -> Vector3:
	var cells := piece.get_node_or_null("cells") as MultiMeshInstance3D
	if cells != null and cells.multimesh != null:
		return cells.multimesh.get_aabb().get_center()
	return Vector3.ZERO
