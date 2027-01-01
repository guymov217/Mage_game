extends "res://tests/pair_kit.gd"
## THE GALLERY OF SPELLS (main.gd -- --probe spell_gallery). Not in the gate: a camera, it judges nothing.
## One process plays many unique pairs, one after another. Each is a fresh ordinary duel in the courtyard: the pair is drawn, paid and
## fired at a standing man about five metres away, and four stills are kept: in flight, at the contact, half a second and more than a
## second after it. tools/spell_gallery.py runs it in batches and makes the named strips and the sheets.
##   PAIRS=air+fire,...   which, in this order       FORM=bolt        the ending
##   OUT=folder           <pair>_<0..4>.png (0: the moment before the release) and <pair>.json; a pair with a json is skipped
##   FOR_S=1200           stop taking new pairs after this many real seconds
## The sparks live on the graphics card and stand still in a frame that is not drawn, so every frame from the release on is drawn; but in
## one that nobody keeps the lens sees the sparks alone, without lights' shadows. A kept picture is the game's own, nothing left out.
const LANE_X := 6.0                    # the open walk east of the fountain
const FROM_Z := 1.6
const GAP_M := 5.0
const WALL_X := 10.8                   # nearer to the east wall its hangings are in the picture
const NO_CONTACT_S := 1.6              # nothing touched him by then: the four moments are taken by the clock
const AFTER := [0.07, 0.5, 1.2]        # after the contact
const BY_CLOCK := [0.12, 0.45, 0.9, 1.6]
const FLIGHT := [0.09, 0.16, 0.26, 0.45, 0.65, 0.9, 1.25, 1.6]   # nobody knows yet when it arrives: pictures of the flight to choose from
const SMALL := 0.2
const SPARKS := 1 << 19                # a layer of the sparks' own

var out := OS.get_environment("OUT")
var form := OS.get_environment("FORM") if OS.get_environment("FORM") != "" else "bolt"
var m: DuelMatch
var lens: Camera3D
var live := {}                         # the take in hand
var _tick := 0
var _still: Image                      # the lane before the release, the same for every pair of a run
var _lights: Array = []                # those that throw shadows


func _ready() -> void:
	t = self
	process_priority = 1000
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_viewport().disable_3d = true
	if OS.get_environment("CLOCK") != "":
		RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	get_tree().node_added.connect(_came)
	_run.call_deferred()


func _came(n: Node) -> void:
	if n is GPUParticles3D:
		n.layers |= SPARKS
	elif n is Light3D:
		_lights.append(n)


## `whole`: the picture a player sees. Otherwise only what keeps the sparks alive.
func _pose(whole: bool) -> void:
	get_viewport().scaling_3d_scale = 1.0 if whole else SMALL
	lens.cull_mask = 0xFFFFF if whole else SPARKS
	_lights = _lights.filter(func(l) -> bool: return is_instance_valid(l))
	for l: Light3D in _lights:
		if whole and l.has_meta("gallery_dark"):
			l.shadow_enabled = true
			l.remove_meta("gallery_dark")
		elif not whole and l.shadow_enabled:
			l.shadow_enabled = false
			l.set_meta("gallery_dark", true)


func check(ok: bool, what: String) -> bool:
	if not ok:
		print("GALLERY note ", what)
	return ok


## (the kit's own steps are drawn frames; here a drawn frame holds four of the physics steps)
func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(out)
	var for_s := float(OS.get_environment("FOR_S")) if OS.get_environment("FOR_S") != "" else 1e9
	for id: String in OS.get_environment("PAIRS").split(",", false):
		if FileAccess.file_exists("%s/%s.json" % [out, id]):
			continue
		if Time.get_ticks_msec() / 1000.0 > for_s:
			break
		print("GALLERY begin ", id)
		await _take(id)
	print("GALLERY done")
	get_tree().quit()


func _take(id: String) -> void:
	var t0 := Time.get_ticks_msec()
	var symbols := Array(id.split("+")).map(func(s): return Grammar.school(s).symbol)
	live = {"id": id, "form": form}
	m = await lab_match([], {"school_lab": false, "party": false, "foe": "still", "book": symbols, "headless": false, "probe": true,
		"clear_lane": true, "drive_time_scale": false})
	var t1 := Time.get_ticks_msec()
	for layer: Node in get_tree().root.find_children("*", "CanvasLayer", true, false):
		layer.visible = false
	for i in 2:
		m.wizard(i).f.teleport(Vector3(LANE_X, 0.0, FROM_Z - i * GAP_M), true)
	lens = Camera3D.new()
	lens.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	lens.fov = 44.0
	add_child(lens)
	await Kit.steps(self, 40)
	aim_at(m, m.wizard(0).f.torso.global_position, 1)
	var foe := m.wizard(1).f
	live.voxels = _voxels(foe)
	live.stood = foe.torso.global_position
	m.court.hits.landed.connect(_landed)
	pairs_of(m).said.connect(_said)
	var c := await _cast(symbols)
	var t2 := Time.get_ticks_msec()
	if c == null:
		live.failed = "no cast"
	else:
		c.body_affected.connect(func(f: Fighter) -> void: _touch(f, "affected"))
		while live.has("cast") and not live.has("over"):
			await get_tree().process_frame
	_save(foe, [t1 - t0, t2 - t1, Time.get_ticks_msec() - t2])
	live = {}
	get_viewport().disable_3d = true
	lens.queue_free()
	await Kit.close(self, m)


func _at_once(id: String) -> bool:
	return "light" in id or id.begins_with("chaos")


## Drawn like any player's, then a still moment of the lane, then the release (the picture before is the measure of what became visible).
func _cast(symbols: Array) -> Node:
	var ci := m.court.caster
	var home := pairs_of(m)
	m.casters[0].pool.mana = Tuning.f("mana.max")
	aim_at(m, m.wizard(1).f.torso.global_position)
	await draw_until(m.court, m.casters[0], symbols, form, func(first: int) -> Stroke: return pair_stroke(m, symbols, form, 0.23, first))
	live.mana = m.casters[0].pool.mana
	if ci.charged():
		get_viewport().disable_3d = false
		_look(true)
		_pose(true)
		aim_at(m, m.wizard(1).f.torso.global_position)
		# (light and lightning are there at once: for them it is a picture of the strip, with their own drawing in it)
		if _still == null or _at_once(live.id):
			_still = await _photo()
		live.before = _still
		live.cast = Engine.get_physics_frames()
		live.reel = []
		await tap(m.court, ci.wand_hand())
	elif is_instance_valid(home.last):     # (the endings that leave with the pen)
		get_viewport().disable_3d = false
		live.cast = Engine.get_physics_frames()
		live.reel = []
	for i in 6:
		if is_instance_valid(home.last):
			return home.last
		await Kit.steps(self, 1)
	return null


## The stroke on the physics clock, a sample in the step its time falls in.
func draw(c: Courtyard, st: Stroke, h := R) -> void:
	var ci := c.caster
	ci.press(h)
	var end_t := maxf(st.released_at, st.times[st.size() - 1])
	var i := 1
	var fr := 0
	while fr / 120.0 < end_t or i < st.size():
		fr += 1
		while i < st.size() and st.times[i] <= fr / 120.0:
			ci.look(st.points[i] - st.points[i - 1])
			i += 1
		await get_tree().physics_frame
	ci.unpress(h)
	await get_tree().physics_frame


func _landed(ev: HitEvent, f: Fighter, p: VoxelPart, _res: Dictionary) -> void:
	if live.has("cast") and f == m.wizard(1).f:
		live.hits = int(live.get("hits", 0)) + 1
		_touch(f, "%s %s" % [ev.kind, p.part_name if is_instance_valid(p) else "?"])


func _said(_c: Node, what: String) -> void:
	if live.has("cast"):
		var told: Array = live.get_or_add("said", [])
		if told.size() < 24:
			told.append("%s@%.2f" % [what, _since()])


func _touch(f: Fighter, what: String) -> void:
	if live.has("cast") and not live.has("contact") and f == m.wizard(1).f:
		live.contact = Engine.get_physics_frames()
		live.how = what
		live.met = f.torso.global_position


func _since() -> float:
	return float(Engine.get_physics_frames() - int(live.cast)) / HZ


func _photo() -> Image:
	await RenderingServer.frame_post_draw
	return get_viewport().get_texture().get_image()


func _process(_dt: float) -> void:
	if not live.has("cast") or live.has("over") or not is_instance_valid(m):
		return
	_look(false)
	if OS.get_environment("CLOCK") != "":
		var tick := Time.get_ticks_usec()
		print("GALLERY clock %.2f scale %.2f last %d ms, cpu %.0f, setup %.0f, draw %.0f, emitters %d" % [_since(), get_viewport().scaling_3d_scale, (tick - _tick) / 1000,
			Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0 + Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, RenderingServer.get_frame_setup_time_cpu(),
			RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid()), VoxelEmitter.live])
		_tick = tick
	var now := _since()
	if live.has("contact"):
		var after := float(Engine.get_physics_frames() - int(live.contact)) / HZ
		var kept: Array = live.get_or_add("kept", [])
		var wanted: bool = kept.size() < AFTER.size() and after >= float(AFTER[kept.size()])
		_pose(wanted)
		if wanted:
			var row := [snappedf(now, 0.01), null]
			kept.append(row)
			row[1] = await _photo()
			if kept.size() == AFTER.size():
				live.over = true
	else:
		var wanted: bool = live.reel.size() < FLIGHT.size() and now >= float(FLIGHT[live.reel.size()])
		_pose(wanted)
		if wanted:
			var row := [snappedf(now, 0.01), null]
			live.reel.append(row)
			row[1] = await _photo()
		if now >= NO_CONTACT_S and not live.has("contact"):
			live.over = true


## From the side of the lane: the whole flight before the contact, afterwards the man and the place where he was hit.
func _look(cut: bool) -> void:
	var a := m.wizard(0).f.torso.global_position
	var foe := m.wizard(1).f
	var b := foe.torso.global_position if is_instance_valid(foe.torso) else live.stood as Vector3
	var way := (live.stood - Vector3(LANE_X, live.stood.y, FROM_Z)).slide(UP).normalized() as Vector3
	var side: Vector3 = way.cross(UP)
	var eye := Vector3.ZERO
	var spot := Vector3.ZERO
	if not live.has("contact"):
		spot = a.lerp(live.stood, 0.64)
		eye = 4.8 * side + UP * 1.35
	else:
		var apart := ((live.met as Vector3) - b).slide(UP).length()
		spot = b.lerp(live.met, 0.35 if apart > 0.4 else 0.0)
		spot -= way * 0.45                 # (what a spell leaves standing stands on the caster's side of him)
		spot.y = clampf(spot.y, 0.75, 2.2)
		eye = side * 3.4 - way * 1.0 + UP * 0.85
		lens.fov = 44.0 + minf(apart, 5.0) * 4.0   # (thrown far: a wider lens, a step back would stand in the wall)
	# (never behind a pillar: the lens comes nearer)
	for k: float in [1.0, 0.8, 0.62]:
		lens.global_position = spot + eye * k
		lens.global_position.x = minf(lens.global_position.x, WALL_X)
		if _open(lens.global_position, spot):
			break
	lens.look_at(spot)
	lens.current = true
	if cut:
		lens.reset_physics_interpolation()


func _open(from: Vector3, to: Vector3) -> bool:
	return m.court.get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(from, to, VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE)).is_empty()


func _voxels(f: Fighter) -> int:
	var n := 0
	for p: VoxelPart in f.parts:
		if is_instance_valid(p) and not p.severed:
			n += p.alive_count
	return n


func _save(foe: Fighter, took: Array) -> void:
	var stem := "%s/%s_" % [out, live.id]
	var shots := []
	var reel: Array = live.get("reel", [])
	if live.has("contact"):
		if not reel.is_empty():
			# (the one nearest to two thirds of the way)
			var due := float(int(live.contact) - int(live.cast)) / HZ * 0.66
			var best: Array = reel[0]
			for row: Array in reel:
				if absf(row[0] - due) < absf(best[0] - due):
					best = row
			shots.append(best)
		shots += live.get("kept", [])
	else:
		for at: float in BY_CLOCK:
			for row: Array in reel:
				if row[0] >= at - 0.001 or row == reel[-1]:
					shots.append(row)
					break
	if live.has("before"):
		live.before.save_png(stem + "0.png")
	for i in shots.size():
		(shots[i][1] as Image).save_png(stem + "%d.png" % (i + 1))
	var row := {"id": live.id, "form": form, "at": shots.map(func(s): return s[0]), "contact": snappedf(float(int(live.contact) - int(live.cast)) / HZ, 0.01) if live.has("contact") else -1.0,
		"how": live.get("how", ""), "hits": live.get("hits", 0), "said": live.get("said", []), "failed": live.get("failed", ""),
		"voxels_lost": int(live.voxels) - (_voxels(foe) if is_instance_valid(foe) else 0),
		"moved": snappedf((foe.torso.global_position - live.stood).slide(UP).length(), 0.01) if is_instance_valid(foe.torso) else -1.0,
		"alive": foe.alive, "state": foe.state, "ms": took}
	var file := FileAccess.open("%s/%s.json" % [out, live.id], FileAccess.WRITE)
	file.store_string(JSON.stringify(row))
	print("GALLERY took ", JSON.stringify(row))
