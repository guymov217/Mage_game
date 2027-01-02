extends Node
## Films of the academy's spells in a friends' room (not a suite): a real room of four, strokes drawn by the seats' own
## hands, wizards who walk on their own legs, seen from the side by somebody who stands there.
##   -- --probe film_friends march|doors|boots|moths|field|crush|cage ...   (several: one after the other)
## Prints "CUT in/out <frame>": building the court and settling are not drawn and are cut out by these numbers.
const Kit := preload("res://tests/duel_c_kit.gd")
const Room := preload("res://tests/friends_kit.gd")
const NOTES := {"stall": "Animation: the fruit stall gets up and comes for him", "march": "Animation twice: the furniture gets up", "doors": "Space: in by one door, out by the other",
	"boots": "Alchemy rune: boots of glass", "moths": "Beasts twice: moths eat a slow drawing",
	"field": "Levitation twice: a field without weight", "crush": "Gravity twice: everything falls to one point", "cage": "Necromancy twice: a cage of ribs",
	"geyser": "Water raised: a geyser under his boots", "pillar": "Ice raised: a pillar under his boots", "wind": "Air raised: the wind carries him"}
var lens: Camera3D
var note: Label
var frame := 0
var cam_at := Vector3.ZERO
var cam_to := Vector3.ZERO
var who: Array = []            # wizards the look goes with
var look_k := 0.8
var rolling := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 1000
	get_viewport().scaling_3d_scale = float(OS.get_environment("SCALE3D")) if OS.get_environment("SCALE3D") != "" else 0.7
	get_viewport().msaa_3d = Viewport.MSAA_DISABLED
	RenderingServer.directional_shadow_atlas_set_size(2048, true)
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW)
	RenderingServer.positional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW)
	Engine.max_physics_steps_per_frame = 8
	_film.call_deferred()


func _film() -> void:
	var args := OS.get_cmdline_user_args()
	for scene: String in args.slice(args.find("film_friends") + 1):
		if has_method("_" + scene):
			await call("_" + scene)
	get_tree().quit()


func _roll(on: bool) -> void:
	rolling = on
	get_viewport().disable_3d = not on
	print("CUT ", "in " if on else "out ", frame)


func _process(dt: float) -> void:
	frame += 1
	if not is_instance_valid(lens) or cam_at == Vector3.ZERO:
		return
	var to := cam_to
	var men := who.filter(func(f): return is_instance_valid(f))
	if not men.is_empty():
		var mid := Vector3.ZERO
		for f: Node3D in men:
			mid += (f as Fighter).torso.global_position if f is Fighter else f.global_position + Vector3.UP * 0.7
		to = cam_to.lerp(mid / men.size(), look_k)
	var now := lens.global_position - lens.global_basis.z * lens.global_position.distance_to(to)
	lens.global_position = lens.global_position.lerp(cam_at, 1.0 - exp(-dt * 4.0))
	lens.look_at(now.lerp(to, 1.0 - exp(-dt * 6.0)))
	lens.current = true


func _shot(at: Vector3, to: Vector3, fov: float, men: Array = [], k := 0.8) -> void:
	lens.fov = fov
	lens.global_position = at
	lens.look_at(to)
	lens.current = true
	cam_at = at
	cam_to = to
	who = men
	look_k = k


func _court(label: String, arena: String, o := {}) -> DuelMatch:
	get_viewport().disable_3d = true
	var opts := {"arena": arena, "headless": false, "probe": true, "players": 4, "seed": 5}
	opts.merge(o, true)
	var looks := []
	for q in int(opts.players):
		var look := LookData.random(90 + q)
		look.robe = ["storm", "wine", "forest", "oat"][q]
		look.trim = LookData.nearest_trim(look.robe, look.trim)
		looks.append(look)
	opts.room_looks = looks
	var m := await Room.room(self, opts)
	# (The boards and low walls in the lanes have been shot away already.)
	for b: Breakable in m.court.screens + m.court.low_walls:
		b.visible = false
		b.collision_layer = 0
	_map(m, label)
	print("FILM ", label, " ward ", m.court.ward.x0, " ", m.court.ward.x1, " ", m.court.ward.z0, " ", m.court.ward.z1)
	for overlay: CanvasLayer in m.find_children("*", "CanvasLayer", true, false):
		overlay.visible = false
	if not is_instance_valid(lens):
		lens = Camera3D.new()
		lens.near = 0.04
		lens.far = 60.0
		add_child(lens)
		var lamp := OmniLight3D.new()      # (the courtyard is at night: a little light goes with whoever films)
		lamp.light_energy = 0.7
		lamp.omni_range = 9.0
		lamp.light_color = Color(1.0, 0.93, 0.82)
		lens.add_child(lamp)
		var sheet := CanvasLayer.new()
		sheet.layer = 90
		add_child(sheet)
		note = Label.new()
		note.add_theme_font_size_override("font_size", 26)
		note.add_theme_color_override("font_color", Color(0.96, 0.9, 0.76))
		note.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.1))
		note.add_theme_constant_override("outline_size", 8)
		note.position = Vector2(28, 22)
		sheet.add_child(note)
	note.text = NOTES.get(label, "") if OS.get_environment("FILM_NOTES") != "" else ""
	return m


## What stands where, seen from above (for whoever places the next shot).
func _map(m: DuelMatch, label: String) -> void:
	if OS.get_environment("FILM_MAP") == "":
		return
	for w: Wizard in m.court.wizards:
		print("MAP ", label, " seat ", w.slot, " ", m.court.spawns[w.slot].position.snappedf(0.1))
	for b: Breakable in _pieces(m, Vector3.ZERO):
		print("MAP ", label, " ", b.get(&"style"), " ", b.global_position.snappedf(0.01), " front ", b.global_basis.z.snappedf(0.01))
	for z in range(-12, 13):
		var line := ""
		for x in range(-12, 13):
			var q := PhysicsRayQueryParameters3D.create(Vector3(x, 3, z), Vector3(x, 0.15, z), VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE)
			var h := m.court.get_world_3d().direct_space_state.intersect_ray(q)
			line += "." if h.is_empty() else ("#" if h.position.y > 1.0 else "o")
		print("MAP %s z %3d %s" % [label, z, line])


func _stand(m: DuelMatch, slot: int, at: Vector3, toward: Vector3) -> void:
	Room.put(m, slot, at)
	_face(m, slot, toward)
	m.wizard(slot).face_yaw = m.cams[slot].yaw


func _face(m: DuelMatch, slot: int, toward: Vector3) -> void:
	var from := m.wizard(slot).f.torso.global_position
	m.cams[slot].yaw = atan2(toward.x - from.x, toward.z - from.z)
	m.cams[slot].pitch = 0.0


## He walks toward a place on his own legs (looking there), or stops.
func _walk(m: DuelMatch, slot: int, toward: Vector3, look := Vector3.INF) -> void:
	_face(m, slot, look if look.is_finite() else toward)
	var way := (toward - m.wizard(slot).f.torso.global_position).slide(Vector3.UP).normalized()
	var yaw: float = m.cams[slot].yaw
	var ahead := Vector3(sin(yaw), 0, cos(yaw))
	m.inputs[slot].move_axis = Vector2(-way.dot(ahead.cross(Vector3.DOWN)), way.dot(ahead))


func _stop(m: DuelMatch, slot: int) -> void:
	m.inputs[slot].move_axis = Vector2.ZERO


func _far(m: DuelMatch, keep: Array) -> void:
	for w: Wizard in m.court.wizards:
		if w.slot not in keep:
			Room.put(m, w.slot, Vector3(-7.5, 0, -2.0 + 4.0 * (w.slot % 2)))


func _pieces(m: DuelMatch, near: Vector3) -> Array:
	var out: Array = []
	for b: Breakable in Breakable.all:
		if b.is_in_group(&"party_furniture") and m.court.is_ancestor_of(b) and not b.broken:
			out.append(b)
	out.sort_custom(func(a, b): return a.global_position.distance_to(near) < b.global_position.distance_to(near))
	return out


## Two men exchange shots in front of somebody's table and bookcase. One of them aims past the other, at the furniture
## behind his back; he goes on drawing, turns round too late, backs away and gets it on the head.
func _march() -> void:
	var m := await _court("march", "courtyard", {"players": 2})
	var set_ := _pieces(m, Vector3(7.75, 0, 0))
	var mid: Vector3 = (set_[0].global_position + set_[1].global_position) * 0.5
	var prey := mid + Vector3(-3.0, 0, 0.3)
	var foe := prey + Vector3(-3.8, 0, 2.0)
	_far(m, [0, 1])
	_stand(m, 1, prey, foe)
	_stand(m, 0, foe, prey)
	await Kit.steps(self, 90)
	var f := m.wizard(1).f
	_shot(prey + Vector3(-0.4, 1.5, -3.2), prey + Vector3(0.6, 0.9, 0), 62.0, [f, f, set_[0], set_[1]], 0.7)
	var home := Room.home(m)
	(lens.get_child(0) as OmniLight3D).light_energy = 1.3      # (a dark corner)
	_roll(true)
	await Kit.steps(self, 12)
	var first := await Room.cast(self, m, 1, ["fire"], "bolt", foe + Vector3(-1.5, 1.6, 0.9))
	await Kit.steps(self, 10)
	var ev := await Room.cast(self, m, 0, ["animation", "animation"], "bolt", mid + Vector3(-0.2, 0.0, 0))
	print("FILM march casts ", first != null, " ", ev != null)
	var again := Room.stroke(m, 1, ["fire"], "bolt", {"size": 0.4, "speed": 0.5})
	if again != null:
		Room.draw(self, m, 1, again)      # (he answers, his back to it: not waited for)
	for i in 160:
		await Kit.steps(self, 1)
		if home.march != null and not home.march.rows.is_empty():
			break
	print("FILM march awake ", home.march.rows.size() if home.march != null else -1)
	for i in 1400:
		if i == 170:   # (something creaks behind him)
			_face(m, 1, mid)
		if i > 210 and i < 400 and i % 12 == 0:
			_walk(m, 1, f.torso.global_position + Vector3(-1, 0, 0.1), mid)
		if i == 400:
			_stop(m, 1)
		cam_at = Vector3(f.torso.global_position.x - 0.4, 1.5, mid.z - 2.9)
		await Kit.steps(self, 1)
		if f.state == "down":
			print("FILM march down at ", i)
			break
	await Kit.steps(self, 290)
	_roll(false)
	await Kit.close(self, m)


## The market's own fruit stall gets up behind a man who is busy with his foe, and comes after him.
func _stall() -> void:
	var m := await _court("stall", "bell_market", {"players": 2})
	var it := _piece(m, "stall", Vector3(8, 0, 0))
	var stall: Breakable = it[0]
	var front: Vector3 = it[1]
	var side: Vector3 = it[2] * signf((it[2] as Vector3).dot(stall.global_position))
	var at := stall.global_position + front * 3.2
	_far(m, [])
	_stand(m, 1, at, at + front * 5.0)
	_stand(m, 0, at + front * 1.3 - side * 2.7, at)
	await Kit.steps(self, 90)
	var f := m.wizard(1).f
	var home := Room.home(m)
	_shot(at + side * 3.6 - front * 0.9 + Vector3.UP * 1.1, at - front * 1.3 + Vector3.UP * 1.05, 58.0, [f, f, stall], 0.7)
	_roll(true)
	await Kit.steps(self, 12)
	var ev := await Room.cast(self, m, 0, ["animation"], "bolt", stall.global_position + front * 0.36 - side * 0.3 + Vector3.UP * 0.5)      # (the cloth of its front)
	print("FILM stall cast ", ev != null)
	var again := Room.stroke(m, 1, ["fire"], "bolt", {"size": 0.4, "speed": 0.5})
	if again != null:
		Room.draw(self, m, 1, again)      # (his back to it, his mind on a spell: not waited for)
	for i in 160:
		await Kit.steps(self, 1)
		if home.march != null and not home.march.rows.is_empty():
			break
	print("FILM stall awake ", home.march.rows.size() if home.march != null else -1, " at ", frame)
	for i in 1400:
		if i == 130:
			_face(m, 1, stall.global_position)
		if i > 180 and i < 420 and i % 12 == 0:
			_walk(m, 1, f.torso.global_position + front, stall.global_position)
		if i == 420:
			_stop(m, 1)
		cam_at = f.torso.global_position.slide(Vector3.UP) + side * 3.3 - front * 0.9 + Vector3.UP * 1.1
		await Kit.steps(self, 1)
		if f.state == "down":
			print("FILM stall down at ", frame)
			break
	await Kit.steps(self, 260)
	_roll(false)
	await Kit.close(self, m)


## The nearest piece of that kind to `near`, its front and its side.
func _piece(m: DuelMatch, style: String, near: Vector3) -> Array:
	for b: Breakable in _pieces(m, near):
		if b.get(&"style") == style:
			var front := b.global_basis.z.slide(Vector3.UP).normalized()
			return [b, front, front.cross(Vector3.UP)]
	return []


## Seat `seat` looks there and goes on looking there (the throw goes where he looks).
func _gaze(m: DuelMatch, seat: int, at: Vector3, n := 1) -> void:
	for i in n:
		var v: Vector3 = at - m.cams[seat].global_position
		m.cams[seat].yaw = atan2(v.x, v.z)
		m.cams[seat].pitch = atan2(v.y, Vector2(v.x, v.z).length())
		await Kit.steps(self, 1)


## Two doors stand in the market. A man taken by telekinesis is thrown into the near one and flies out of the far one, into the
## fruit stall.
func _doors() -> void:
	var m := await _court("doors", "bell_market", {"players": 2})
	var home := Room.home(m)
	var it := _piece(m, "stall", Vector3(8, 0, 0))
	var table: Breakable = it[0]
	var front: Vector3 = it[1]
	var side: Vector3 = it[2] * signf((it[2] as Vector3).dot(table.global_position))    # (away from the flower bed)
	var out := table.global_position + front * 2.1
	var into := out + side * 4.4 + front * 0.5
	_far(m, [])
	_stand(m, 1, into + side * 1.7, into)
	_stand(m, 0, into + side * 4.2 + front * 0.5, into)
	await Kit.steps(self, 90)
	var d: Node = home.doors(0)
	# (whoever comes through the first flies out along -front, at the stall)
	print("FILM doors marks ", d.mark(into, -side, false, m.wizard(0).f), " ", d.mark(out, -front, false, m.wizard(0).f), " denied ", d.denied)
	var f := m.wizard(1).f
	_shot(into + front * 3.5 + side * 1.9 + Vector3.UP * 1.3, into + side * 0.9 + Vector3.UP * 1.0, 50.0, [f], 0.5)
	_roll(true)
	await Kit.steps(self, 20)
	var crossed := []
	d.crossed.connect(func(slot, _p, _a, _b): crossed.append([slot, frame]))
	var ev := await Room.cast(self, m, 0, ["telekinesis"], "bolt", f.torso.global_position, {"size": 0.42})
	print("FILM doors tk ", ev != null, " at ", frame)
	var broke := -1
	var through := -1
	for i in 620:
		await _gaze(m, 0, into - side * 6.0 + Vector3.UP * 1.3)
		if not crossed.is_empty() and through < 0:
			# (a cut: the same man comes out of the other door)
			through = i
			_shot(out - front * 0.5 + side * 3.5 + Vector3.UP * 1.25, out - front * 0.9 + Vector3.UP * 0.9, 56.0, [f], 0.35)
		if broke < 0 and (not is_instance_valid(table) or table.broken):
			broke = i
			print("FILM doors stall gone at ", frame)
		if through >= 0 and i > maxi(through, broke) + 270:
			break
	print("FILM doors crossed ", crossed, " stall gone ", broke, " ", f.state, " phase ", m.phase)
	_roll(false)
	await Kit.close(self, m)


## Glass under his boots: the first step runs away with him and he windmills; at the stall he wants to stop, and sits down.
func _boots() -> void:
	var m := await _court("boots", "bell_market", {"players": 2})
	var home := Room.home(m)
	var it := _piece(m, "stall", Vector3(8, 0, 0))
	var table: Breakable = it[0]
	var front: Vector3 = it[1]
	var side: Vector3 = it[2]
	var start := table.global_position + front * 5.4
	_far(m, [])
	_stand(m, 1, start, table.global_position)
	_stand(m, 0, start + front * 2.4 - side * 1.2, start)
	await Kit.steps(self, 90)
	var f := m.wizard(1).f
	_shot(start + side * 3.0 - front * 1.0 + Vector3.UP * 0.9, start + Vector3.UP * 0.75, 48.0, [f], 0.85)
	_roll(true)
	await Kit.steps(self, 16)
	var feet := RuneTrap.feet_of(f)
	var ev := await Room.cast(self, m, 0, ["alchemy"], "rune", ((feet[0] as Vector3) + (feet[1] as Vector3)) * 0.5, {"size": 0.14})
	for i in 240:
		await Kit.steps(self, 1)
		if home.boots_left(1) > 0.0:
			print("FILM boots on at ", frame, " cast ", ev != null)
			break
	var slips := []
	home.lab.glass.slipped.connect(func(_f, sat):
		slips.append(sat)
		print("FILM boots slip, sat ", sat, " at ", frame))
	var ready := 0
	var walked := 0
	var after := -1
	for i in 1100:
		ready = ready + 1 if f.state == "stand" and f.reel_t <= 0.0 else 0
		if after < 0 and (walked > 0 or ready > 75):
			walked += int(not slips.is_empty())
			var gap := (f.torso.global_position - table.global_position).slide(Vector3.UP).length()
			if walked > 120 and not Knockback.guarded(f) or gap < 1.9:
				_stop(m, 1)
			else:
				_walk(m, 1, table.global_position)
		cam_at = f.torso.global_position.slide(Vector3.UP) + side * 3.0 - front * 0.7 + Vector3.UP * 0.9
		await Kit.steps(self, 1)
		if after < 0 and true in slips:
			after = i
		if after >= 0 and i > after + 175:
			break
	print("FILM boots ", slips, " ", f.state, " ", (f.torso.global_position - table.global_position).slide(Vector3.UP).length())
	_stop(m, 1)
	_roll(false)
	await Kit.close(self, m)


# ------------------------------------------------------------------------------------------------ the doubles and what rises

## One man in the open of the market, his foe four steps off, the camera from the side. `near`: beside the stall.
func _duo(label: String, near := false) -> DuelMatch:
	var m := await _court(label, "bell_market", {"players": 2})
	var at := Vector3(3.4, 0, -2.6)
	var toward := Vector3(-1, 0, 0)
	if near:
		var it := _piece(m, "stall", Vector3(8, 0, 0))
		toward = it[1]
		at = (it[0] as Node3D).global_position + toward * 1.6
	var side := toward.cross(Vector3.UP)
	_far(m, [])
	_stand(m, 1, at, at + toward * 5.0)
	_stand(m, 0, at + toward * 4.2 - side * 0.5, at)
	await Kit.steps(self, 90)
	_shot(at + side * 3.7 + toward * 0.8 + Vector3.UP * 1.0, at + toward * 0.3 + Vector3.UP * 1.3, 52.0, [m.wizard(1).f], 0.6)
	_roll(true)
	await Kit.steps(self, 24)
	return m


func _double(label: String, id: String, near := false, watch := 420, form := "bolt") -> void:
	var m := await _duo(label, near)
	var f := m.wizard(1).f
	var at := f.torso.global_position
	if form == "raise":
		at.y = 0.0
	var ev := await Room.cast(self, m, 0, [id, id] if form == "bolt" else [id], form, at)
	print("FILM ", label, " cast ", ev != null)
	var top := 0.0
	var eye := cam_at
	for i in watch:
		if form == "raise":      # (up goes the camera with him)
			look_k = 0.85
			lens.fov = lerpf(lens.fov, 44.0, 0.02)
			cam_at = eye + Vector3.UP * 0.5 * (f.torso.global_position.y - at.y - 1.1)
		await Kit.steps(self, 1)
		top = maxf(top, f.torso.global_position.y)
	print("FILM ", label, " top %.2f state %s" % [top, f.state])
	_roll(false)
	await Kit.close(self, m)


func _crush() -> void:
	await _double("crush", "gravity", true)


func _cage() -> void:
	await _double("cage", "necromancy")


func _field() -> void:
	await _double("field", "levitation", true)


func _geyser() -> void:
	await _double("geyser", "water", false, 400, "raise")


func _pillar() -> void:
	await _double("pillar", "ice", false, 360, "raise")


func _wind() -> void:
	await _double("wind", "air", false, 420, "raise")


## He takes his time over a large drawing; the moths come for the light of it.
func _moths() -> void:
	var m := await _duo("moths")
	var f := m.wizard(1).f
	var st := Room.stroke(m, 1, ["fire"], "bolt", {"size": 0.42, "speed": 0.35})
	print("FILM moths slow drawing ", st.duration() if st != null else -1.0)
	var ev := await Room.cast(self, m, 0, ["beasts", "beasts"], "bolt", f.torso.global_position)
	print("FILM moths cast ", ev != null)
	if st != null:
		Room.draw(self, m, 1, st)     # (his own time: not waited for)
	for i in 480:
		await Kit.steps(self, 1)
	_roll(false)
	await Kit.close(self, m)


# ------------------------------------------------------------------------------------------------ on a guest's screen

## The host's room plays unseen and says what it would say over the network; then the guest's own room plays that back and
## is filmed through his own eyes: doors, glass boots and the table that comes for him.
func _guest() -> void:
	var net := {"mode": "net", "foe": "dummy", "dedicated": true, "training": false, "bot_tier": 0, "players": 3, "seed": 21, "arena": "courtyard"}
	get_viewport().disable_3d = true
	var m := await Room.room(self, net)
	var home := Room.home(m)
	var world := preload("res://scripts/duel/duel_world.gd").new()
	world.bind(m, true)
	var pose := preload("res://scripts/duel/duel_pose.gd").new()
	var tape: Array = []
	var write := func() -> void:
		var line := {"clock": m.clock, "rows": var_to_bytes(world.drain())}
		if tape.size() % 4 == 0:
			line.pose = var_to_bytes(pose.capture(m, 1))
		tape.append(line)
	get_tree().physics_frame.connect(write)
	var set_ := _pieces(m, Vector3(7.75, 0, 0))
	var mid: Vector3 = (set_[0].global_position + set_[1].global_position) * 0.5
	var me := m.wizard(1).f
	_far(m, [])
	_stand(m, 1, mid + Vector3(-5.6, 0, 0.4), mid)
	_stand(m, 0, mid + Vector3(-3.4, 0, 3.6), mid)
	_stand(m, 2, mid + Vector3(-1.6, 0, -3.4), mid + Vector3(-4, 0, 0))
	await Kit.steps(self, 80)
	var begin := tape.size()
	# Seat 2 puts up a pair and walks through it before his eyes.
	var d: Node = home.doors(2)
	var a := mid + Vector3(-1.9, 0, -2.2)
	var b := mid + Vector3(-1.9, 0, 2.6)
	print("FILM guest marks ", d.mark(a, Vector3.LEFT, false, m.wizard(2).f), " ", d.mark(b, Vector3.LEFT, false, m.wizard(2).f), " ", d.denied)
	Room.put(m, 2, a + Vector3(-1.6, 0, 0))
	await Kit.steps(self, 60)
	for i in 160:
		if i % 10 == 0:
			_walk(m, 2, a + Vector3(1, 0, 0))
		await Kit.steps(self, 1)
	_stop(m, 2)
	# And the table is woken for him.
	var ev := await Room.cast(self, m, 0, ["animation", "animation"], "bolt", mid)
	print("FILM guest woken ", ev != null)
	for i in 1300:
		m.cams[1].yaw = atan2(mid.x - me.torso.global_position.x, mid.z - me.torso.global_position.z)
		await Kit.steps(self, 1)
		if me.state == "down":
			print("FILM guest down at ", i)
			break
	await Kit.steps(self, 200)
	get_tree().physics_frame.disconnect(write)
	var dropped: int = m.court.get_node("FriendsWire").dropped
	await Kit.close(self, m)
	net.merge({"replica": true, "dedicated": false, "local_slot": 1, "full_magic": true, "party": true, "headless": false, "probe": true}, true)
	var g := Kit.start(self, net)
	pose = preload("res://scripts/duel/duel_pose.gd").new()
	pose.freeze(g, 1)
	world = preload("res://scripts/duel/duel_world.gd").new()
	world.bind(g, false)
	if is_instance_valid(note):
		note.text = ""
	cam_at = Vector3.ZERO
	var good := true
	var shown := false
	for i in tape.size():
		var line: Dictionary = tape[i]
		if line.has("pose"):
			var snap: Dictionary = bytes_to_var(line.pose)
			good = pose.apply(g, snap) and good
			g.cams[1].yaw = snap.fighters[1].yaw
			g.cams[1].pitch = snap.fighters[1].pitch
		good = world.apply(bytes_to_var(line.rows)) and good
		g.clock = line.clock
		if i == begin and not shown:
			shown = true
			g.cams[1].current = true
			_roll(true)
		await Kit.steps(self, 1)
	print("FILM guest took everything ", good, ", host dropped ", dropped)
	_roll(false)
	await Kit.close(self, g)
