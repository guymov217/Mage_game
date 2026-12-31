extends Node
## Films and stills of the social courtyard's furniture (scripts/ordan/maps/party_furniture.gd). Not a suite.
##   -- --probe film_furniture look     the two pieces close, and as a duellist sees them across the lane
##   -- --probe film_furniture film     throws into the table and the cabinet, a miss, a weak blow, a Ward (24 fps)
##   -- --probe film_furniture film     with ORDAN_FILM_ONLY=eyes_tea,eyes_lake,...: the same (EYES) through the thrower's own camera, each
##                                      drawn with the hand, paid for and let fly
##   -- --probe film_furniture stills   three moments of those throws
## Every throw is a solid Telekinesis Bolt from the thrower's wand and an ordinary aim packet in the grip; contact,
## breaking, flight and getting up are the game's own.
const Kit := preload("res://tests/duel_c_kit.gd")
const Commands := preload("res://scripts/duel/duel_commands.gd")
## Scenes through the thrower's eyes: name, arena, seats, where he stands, where the rival stands, how high over the
## piece the thrower looks (above his own eyes he throws a lob), seconds after the throw. ORDAN_FILM_EYES may give others (JSON rows).
const EYES := [
	["eyes_tea", "courtyard", 2, Vector3(3.7, 0, -2.7), Vector3(5.5, 0, -2.7), 2.7, 4.0],
	["eyes_study", "courtyard", 2, Vector3(3.9, 0, 2.4), Vector3(5.7, 0, 2.6), 2.5, 4.6],
	["eyes_lake", "lake", 4, Vector3(5.9, 0, 0.5), Vector3(8.1, 0, 1.5), 2.6, 4.2],
	["eyes_beacon", "lake", 4, Vector3(8.9, 0, 4.6), Vector3(7.0, 0, 4.4), 2.8, 4.4],
	["eyes_market", "bell_market", 2, Vector3(4.2, 0, 1.4), Vector3(6.3, 0, 1.5), 2.6, 4.2],
	["eyes_graves", "graveyard", 2, Vector3(3.9, 0, 1.4), Vector3(6.0, 0, 1.5), 2.4, 4.4],
	["eyes_still", "alchemy_lab", 2, Vector3(4.0, 0, -1.8), Vector3(6.2, 0, -1.9), 2.6, 4.0],
	["eyes_pots", "greenhouse", 2, Vector3(4.0, 0, 1.6), Vector3(6.2, 0, 1.7), 2.6, 4.0],
]
const TEA := Vector3(7.75, 0, -1.95)
const STUDY := Vector3(7.75, 0, 1.95)
var lens: Camera3D
var note: Label
var out := "/tmp"
var stills := false
var only := ""
var cam_at := Vector3.ZERO
var cam_to := Vector3.ZERO
var follow: Fighter = null
var follow_k := 0.0
var frame := 0
var drawn_from := 0
var from_frame := 0


## The drawn part of the film (building and settling are not drawn; ffmpeg cuts them out by these numbers).
func _roll(on: bool) -> void:
	if on:
		drawn_from = Time.get_ticks_msec()
	else:
		print("FILM s per drawn frame ", (Time.get_ticks_msec() - drawn_from) / 1000.0 / maxf(1.0, frame - from_frame))
	from_frame = frame
	get_viewport().disable_3d = not on or stills   # (a still turns it on shortly before: `_throw`)
	print("CUT ", "in " if on else "out ", frame)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 1000
	var args := OS.get_cmdline_user_args()
	if OS.has_environment("ORDAN_FILM_OUT"):
		out = OS.get_environment("ORDAN_FILM_OUT")
	if OS.has_environment("ORDAN_FILM_ONLY"):
		only = OS.get_environment("ORDAN_FILM_ONLY")
	stills = args.has("stills")
	if args.has("look"):
		_look.call_deferred()
	elif stills or args.has("film"):
		get_viewport().scaling_3d_scale = float(OS.get_environment("SCALE3D")) if OS.get_environment("SCALE3D") != "" else (1.0 if stills else 0.6)
		# (A software renderer draws these: what costs most and shows least is off.)
		if not stills:
			get_viewport().msaa_3d = Viewport.MSAA_DISABLED
			RenderingServer.directional_shadow_atlas_set_size(2048, true)
		RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW)
		RenderingServer.positional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW)
		Engine.max_physics_steps_per_frame = 8   # (24 frames a second of 120 steps: real time)
		_film.call_deferred()


func _process(dt: float) -> void:
	frame += 1
	if not is_instance_valid(lens) or cam_at == Vector3.ZERO:
		return
	var to := cam_to
	if is_instance_valid(follow):
		to = cam_to.lerp(follow.torso.global_position, follow_k)
	var now := lens.global_position - lens.global_basis.z * lens.global_position.distance_to(to)
	lens.global_position = cam_at
	lens.look_at(now.lerp(to, 1.0 - exp(-dt * 5.0)))
	lens.current = true


func _court(arena := "courtyard", players := 2) -> DuelMatch:
	get_viewport().disable_3d = not OS.get_cmdline_user_args().has("look")
	var m := Kit.start(self, {"mode": "net", "party": true, "dedicated": true, "headless": false, "probe": true, "arena": arena, "players": players, "round_s": 60.0, "final_test_at_s": 58.0})
	await Kit.wait_phase(self, m, "bow", 600)
	for ci: CasterInput in m.inputs:
		ci.press(ci.wand_hand())
		ci.unpress(ci.wand_hand())
	await Kit.wait_phase(self, m, "fight", 60)
	m.court.get_node("PartyRules").set_physics_process(false)   # (the room's own timed pulse would push both: not this film's subject)
	for overlay: CanvasLayer in m.find_children("*", "CanvasLayer", true, false):
		overlay.visible = false
	if not is_instance_valid(lens):
		lens = Camera3D.new()
		lens.near = 0.04
		lens.far = 45.0
		add_child(lens)
		var sheet := CanvasLayer.new()
		sheet.layer = 90
		add_child(sheet)
		note = Label.new()
		note.add_theme_font_size_override("font_size", 34)
		note.add_theme_color_override("font_color", Color(0.96, 0.9, 0.76))
		note.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.1))
		note.add_theme_constant_override("outline_size", 10)
		note.position = Vector2(40, 34)
		sheet.add_child(note)
	lens.current = true
	return m


func _see(at: Vector3, to: Vector3, fov := 45.0) -> void:
	lens.fov = fov
	lens.global_position = at
	lens.look_at(to)
	lens.current = true


func _shot(at: Vector3, to: Vector3, fov: float, who: Fighter = null, k := 0.0) -> void:
	_see(at, to, fov)
	cam_at = at
	cam_to = to
	follow = who
	follow_k = k


func _snap(label: String) -> void:
	for i in 4:
		await get_tree().process_frame
	await _save(label)


func _save(label: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out.path_join(label + ".png"))


func _look() -> void:
	var m := await _court()
	print("LOOK phase ", m.phase, " props ", m.court.find_children("Party*", "StaticBody3D", true, false).map(func(b): return [b.name, b.position]))
	_see(TEA + Vector3(-2.15, 1.75, -1.0), TEA + Vector3.UP * 0.75)
	await _snap("tea_close")
	_see(STUDY + Vector3(-2.9, 1.6, -0.9), STUDY + Vector3.UP * 1.1, 50.0)
	await _snap("study_close")
	_see(Vector3(-4.2, 2.6, 0.4), Vector3(7.75, 0.9, 0.0), 34.0)
	await _snap("both_12m")
	get_tree().quit()


static func _prop(m: DuelMatch, model: String) -> Breakable:
	for b: Breakable in Breakable.all:
		if m.court.is_ancestor_of(b) and b.model == model and b.global_position.x > 0.0:
			return b
	return null


func _stand(m: DuelMatch, slot: int, at: Vector3, toward: Vector3) -> void:
	var w := m.wizard(slot)
	w.f.teleport(at)
	var yaw := atan2(toward.x - at.x, toward.z - at.z)
	w.face_yaw = yaw
	m.cams[slot].yaw = yaw


## One throw: the thrower stands at `from`, the rival at `stand`; in the grip the thrower looks along `yaw`.
func _throw(m: DuelMatch, from: Vector3, stand: Vector3, yaw: float, hold_s: float, bolt := {}, label := "", snap_at := {}) -> void:
	var f := m.wizard(1).f
	_stand(m, 0, from, stand)
	_stand(m, 1, stand, from)
	await Kit.steps(self, 80)
	_roll(true)
	await Kit.steps(self, 22)
	var knock: Knockback = m.court.knock
	var to := f.torso.global_position
	var src := m.wizard(0).f.torso.global_position
	src += (to - src).normalized() * 0.75
	var spec := {"school": "telekinesis", "caster": m.wizard(0).f, "from": src, "to": to, "size": 2, "charge": 2.5, "J": 110.4, "speed": 18.0, "cast": 800200}
	spec.merge(bolt, true)
	SpellPhysics.bolt(spec)
	var sent := false
	var ticks := int(hold_s * 120.0)
	var smashed := -1
	var stood := -1
	for i in ticks:
		await Kit.steps(self, 1)
		if not sent and not knock.grips.is_empty():
			sent = true
			await Kit.steps(self, 8)
			var client := Commands.new()
			client.aim(yaw, 0.0)
			Commands.new().apply(m, client.sample(m.round_i), 0)
		if OS.has_environment("ORDAN_FILM_TRACE") and i % 12 == 0:
			var a := m.wizard(0).f
			print("TRACE ", i, " A ", a.torso.global_position.snappedf(0.01), " ", a.state, " v ", Knockback.com_velocity(a).snappedf(0.01), " floor ", snappedf(a.ground_level, 0.01), " held ", knock.grips.size(), " flights ", knock.flights.size(), " rec ", knock.record.size())
		var hit := knock.hits.filter(func(h): return h.get("furniture", false))
		if smashed < 0 and not hit.is_empty() and hit[0].get("broken", false):
			smashed = i
		if stills and smashed >= 0:
			for k: int in snap_at:
				if i - smashed == k - 40:
					get_viewport().disable_3d = false
		if smashed >= 0 and snap_at.has(i - smashed) and stills:
			await _save(snap_at[i - smashed])
			get_viewport().disable_3d = true
		if stood < 0 and sent and i > 120 and f.state == "stand" and knock.grips.is_empty():
			stood = i
	_roll(false)
	print("FILM thrower ", src, " -> ", m.wizard(0).f.torso.global_position, " ", m.wizard(0).f.state, " record ", knock.record.map(func(r): return [r.get("f"), r.get("why", r.get("school", ""))]).slice(-6))
	print("FILM ", label, " grip ", sent, " smashed ", smashed, " stood ", stood, " alive ", f.alive, " J ", knock.hits.filter(func(h): return h.get("furniture", false)).map(func(h): return [snappedf(h.J, 0.1), snappedf(h.speed, 0.01), h.broken]))


## As the thrower sees it, and as he does it: his own camera, a C drawn with the hand, the charged bolt let fly, the look
## turned in the grip to where the rival is to go. Nothing is placed but the two of them.
func _eyes(m: DuelMatch, from: Vector3, stand: Vector3, goal: Vector3, over: float, after_s: float) -> void:
	var ci: CasterInput = m.inputs[0]
	var cam: MagisterCam = ci.cam
	var f := m.wizard(1).f
	_stand(m, 0, from, stand)
	_stand(m, 1, stand, from)
	cam_at = Vector3.ZERO
	cam.current = true
	await Kit.steps(self, 80)
	await _gaze(cam, func(): return f.torso.global_position, 30)
	_roll(true)
	cam.current = true
	await Kit.steps(self, 30)
	var syn := StrokeSynth.new(hash("Cbolt") & 0xffff)
	var st := syn.draw({"symbol": "C", "ending": "bolt", "noise": 0.3, "size": 0.42, "events": true, "hz": 120, "screen": get_viewport().get_visible_rect().size})
	var h := ci.wand_hand()
	ci.press(h)
	var i := 1
	for fr in range(1, 600):
		var tt := fr / 120.0
		while i < st.size() and st.times[i] <= tt:
			ci.look(st.points[i] - st.points[i - 1])
			i += 1
		await Kit.steps(self, 1)
		if i >= st.size() and tt >= maxf(st.released_at, st.times[st.size() - 1]):
			break
	ci.unpress(h)
	await Kit.steps(self, 26)
	await _gaze(cam, func(): return f.torso.global_position, 8)
	print("FILM charged ", ci.charged())
	ci.press(h)
	ci.unpress(h)
	var knock: Knockback = m.court.knock
	for k in 120:
		await Kit.steps(self, 1)
		if not knock.grips.is_empty():
			break
	print("FILM grip ", knock.grips.size(), " rec ", knock.record.slice(-1))
	await _gaze(cam, func(): return goal + Vector3.UP * over, 34)
	var broke := -1
	var path := []
	for k in int(after_s * 120.0):
		await Kit.steps(self, 1)
		if k % 12 == 0 and k < 240:
			path.append(f.torso.global_position.snappedf(0.01))
		if knock.grips.is_empty():   # (thrown: he watches where it lands, between the man and the wreck)
			var d := f.torso.global_position.lerp(goal + Vector3.UP * 0.9, 0.45) - cam.global_position
			cam.yaw = lerp_angle(cam.yaw, atan2(d.x, d.z), 0.012)
			cam.pitch = lerpf(cam.pitch, atan2(d.y, Vector2(d.x, d.z).length()), 0.012)
		var hit := knock.hits.filter(func(x): return x.get("furniture", false))
		if broke < 0 and not hit.is_empty():
			broke = k
			print("FILM furniture ", hit.map(func(x): return [snappedf(x.J, 0.1), snappedf(x.speed, 0.01), x.broken]))
	_roll(false)
	var into := knock.hits.filter(func(x): return x.get("slam", false))
	print("FILM slams ", into.map(func(x): return [x.what.name, snappedf(x.speed, 0.01)]))
	print("FILM path ", path)
	print("FILM broke ", broke, " alive ", f.alive, " ", f.state, " at ", f.torso.global_position.snappedf(0.01))


## Turn the look onto what `at` says, over `ticks` steps, as a hand on a mouse does.
func _gaze(cam: MagisterCam, at: Callable, ticks: int) -> void:
	var y0 := cam.yaw
	var p0 := cam.pitch
	for i in ticks:
		var d: Vector3 = at.call() - cam.global_position
		var k := smoothstep(0.0, 1.0, (i + 1.0) / ticks)
		cam.yaw = lerp_angle(y0, atan2(d.x, d.z), k)
		cam.pitch = lerpf(p0, atan2(d.y, Vector2(d.x, d.z).length()), k)
		await Kit.steps(self, 1)


func _scene(label: String) -> bool:
	return only == "" or only == "eyes" or label in only.split(",")


func _film() -> void:
	var m: DuelMatch
	if only.contains("eyes"):
		var rows: Array = EYES
		if OS.has_environment("ORDAN_FILM_EYES"):
			rows = (JSON.parse_string(OS.get_environment("ORDAN_FILM_EYES")) as Array).map(func(r): return [r[0], r[1], int(r[2]), Vector3(r[3][0], 0, r[3][1]), Vector3(r[4][0], 0, r[4][1]), r[5], r[6]])
		for row: Array in rows:
			if _scene(row[0]):
				m = await _court(row[1], row[2])
				note.text = ""
				var goal := Vector3.INF
				for b: Breakable in Breakable.all:   # the piece he stands before
					if b.is_in_group(&"party_furniture") and m.court.is_ancestor_of(b) and b.position.distance_to(row[4]) < goal.distance_to(row[4]):
						goal = b.position
				print("FILM scene ", row)
				await _eyes(m, row[3], row[4], goal, row[5], row[6])
				await Kit.close(self, m)
		get_tree().quit()
		return
	if _scene("tea"):
		m = await _court()
		note.text = "Telekinesis: aimed at the tea table"
		_shot(Vector3(5.5, 1.65, -6.1), Vector3(6.7, 1.1, -1.95), 49.0, m.wizard(1).f, 0.35)
		await _throw(m, Vector3(3.1, 0, -2.3), Vector3(5.6, 0, -1.95), PI / 2.0, 6.6, {}, "tea", {41: "still_tea_smash", 96: "still_tea_pot"})
		await Kit.close(self, m)
	if _scene("study"):
		m = await _court()
		note.text = "Aimed at the study cabinet"
		_shot(Vector3(4.9, 1.75, 6.0), Vector3(6.7, 1.2, 1.95), 50.0, m.wizard(1).f, 0.3)
		await _throw(m, Vector3(3.1, 0, 2.3), Vector3(5.6, 0, 1.95), PI / 2.0, 7.4, {}, "study", {66: "still_cabinet_pages"})
		await Kit.close(self, m)
	if stills:
		get_tree().quit()
		return
	if _scene("miss"):
		m = await _court()
		note.text = "The same force, aimed past it: the table stands"
		_shot(Vector3(5.0, 1.95, 0.7), Vector3(7.2, 0.9, -3.4), 50.0, m.wizard(1).f, 0.3)
		await _throw(m, Vector3(3.3, 0, -4.4), Vector3(5.6, 0, -4.3), PI / 2.0, 4.6, {}, "miss")
		await Kit.close(self, m)
	if _scene("weak"):
		m = await _court()
		note.text = "A weak blow: it costs one cup"
		_shot(Vector3(5.6, 1.6, -4.3), TEA + Vector3(-0.2, 0.7, 0), 45.0)
		var tea := _prop(m, "party_tea")
		_stand(m, 0, Vector3(3.6, 0, -1.7), TEA)
		m.wizard(1).f.teleport(Vector3(-6, 0, 0))
		await Kit.steps(self, 80)
		_roll(true)
		await Kit.steps(self, 22)
		SpellPhysics.bolt({"school": "earth", "caster": m.wizard(0).f, "from": Vector3(4.4, 1.15, -1.75), "to": tea.to_global(Vector3(0.1, 0.89, 0.42)), "size": 0, "charge": 1.0, "J": 18.0, "speed": 20.0, "cast": 800300})
		await Kit.steps(self, 330)
		_roll(false)
		print("FILM weak hp ", tea.hp, " of ", tea.hp_max, " broken ", tea.broken, " off ", range(14).filter(func(i): return not tea._chunks[i].alive).map(func(i): return tea.joint(i)) if tea._assembled else [])
		await Kit.close(self, m)
	if _scene("ward"):
		m = await _court()
		note.text = "A raised Ward stops the Bolt: no throw"
		_shot(Vector3(4.7, 1.7, -6.8), Vector3(5.4, 1.0, -1.95), 42.0)
		var ward := DuelWard.of(m.wizard(1))
		var guard: CasterInput = m.inputs[1]
		guard.press(1 - guard.wand_hand())   # (his empty hand's button)
		await _throw(m, Vector3(3.1, 0, -2.3), Vector3(5.6, 0, -1.95), PI / 2.0, 3.4, {}, "ward")
		print("FILM ward up ", ward.up, " left ", ward.hp, " table ", _prop(m, "party_tea").hp, "/", _prop(m, "party_tea").hp_max)
		await Kit.close(self, m)
	get_tree().quit()
