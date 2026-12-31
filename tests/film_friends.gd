extends Node
## Films of the academy's spells in a friends' room (not a suite): a real room of four, strokes drawn by the seats' own
## hands, wizards who walk on their own legs, seen from the side by somebody who stands there.
##   -- --probe film_friends march|doors|boots|moths|field|crush|cage ...   (several: one after the other)
## Prints "CUT in/out <frame>": building the court and settling are not drawn and are cut out by these numbers.
const Kit := preload("res://tests/duel_c_kit.gd")
const Room := preload("res://tests/friends_kit.gd")
const NOTES := {"march": "Animation twice: the furniture gets up", "doors": "Space: in by one door, out by the other",
	"boots": "Alchemy rune: boots of glass", "moths": "Beasts twice: moths eat a slow drawing",
	"field": "Levitation twice: a field without weight", "crush": "Gravity twice: everything falls to one point", "cage": "Necromancy twice: a cage of ribs"}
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
	var m := await Room.room(self, opts)
	for overlay: CanvasLayer in m.find_children("*", "CanvasLayer", true, false):
		overlay.visible = false
	if not is_instance_valid(lens):
		lens = Camera3D.new()
		lens.near = 0.04
		lens.far = 60.0
		add_child(lens)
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
	note.text = NOTES.get(label, "")
	return m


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


## The table and the cabinet of one seat get up and come after him. He backs away, stops, and gets the table.
func _march() -> void:
	var m := await _court("march", "courtyard", {"players": 2})
	var set_ := _pieces(m, Vector3(7.75, 0, 0))
	var mid: Vector3 = (set_[0].global_position + set_[1].global_position) * 0.5
	var prey := mid + Vector3(-3.0, 0, 0.3)
	_far(m, [0, 1])
	_stand(m, 1, prey, mid)
	_stand(m, 0, mid + Vector3(-3.6, 0, 3.4), mid)
	await Kit.steps(self, 90)
	_shot(mid + Vector3(-3.4, 1.7, -5.4), mid + Vector3(-1.2, 0.9, 0), 52.0, [m.wizard(1).f, set_[0], set_[1]], 0.75)
	var home := Room.home(m)
	_roll(true)
	await Kit.steps(self, 20)
	var ev := await Room.cast(self, m, 0, ["animation", "animation"], "bolt", mid + Vector3(-0.2, 0.0, 0))
	print("FILM march cast ", ev != null)
	for i in 160:
		await Kit.steps(self, 1)
		if home.march != null and not home.march.rows.is_empty():
			break
	print("FILM march awake ", home.march.rows.size() if home.march != null else -1)
	var f := m.wizard(1).f
	for i in 1400:
		if i == 110:   # (he has seen enough)
			_walk(m, 1, f.torso.global_position + Vector3(-1, 0, 0.1), mid)
		if i == 330:
			_stop(m, 1)
		if i > 110 and i < 330 and i % 12 == 0:
			_walk(m, 1, f.torso.global_position + Vector3(-1, 0, 0.1), mid)
		cam_at = Vector3(f.torso.global_position.x - 0.3, 1.7, mid.z - 5.0)
		await Kit.steps(self, 1)
		if f.state == "down":
			print("FILM march down at ", i)
			break
	await Kit.steps(self, 230)
	_roll(false)
	await Kit.close(self, m)


## A pair of doors; a man taken by telekinesis is thrown into the near one and flies out of the far one, into the tea table.
func _doors() -> void:
	var m := await _court("doors", "courtyard", {"players": 3})
	var home := Room.home(m)
	var table: Breakable = null
	for b: Breakable in _pieces(m, Vector3.ZERO):
		if b.get(&"style") == "tea" and table == null:
			table = b
	var front := table.global_basis.z.slide(Vector3.UP).normalized()
	var side := front.cross(Vector3.UP)
	var out := table.global_position + front * 2.3
	var into := out + side * 4.6 + front * 0.6
	_far(m, [])
	_stand(m, 0, out + front * 3.4 + side * 2.2, into)
	await Kit.steps(self, 90)
	var d: Node = home.doors(0)
	# (whoever comes through the first flies out along -front, at the table)
	print("FILM doors marks ", d.mark(into, side, false, m.wizard(0).f), " ", d.mark(out, -front, false, m.wizard(0).f), " denied ", d.denied)
	_stand(m, 1, into - side * 1.5, into - side * 4.0)
	_stand(m, 2, into - side * 4.6 + front * 0.4, into)
	await Kit.steps(self, 60)
	_shot(into + front * 4.4 - side * 2.0 + Vector3.UP * 1.9, (into + out) * 0.5 + Vector3.UP * 0.9, 62.0, [m.wizard(1).f], 0.35)
	_roll(true)
	await Kit.steps(self, 30)
	var f := m.wizard(1).f
	var crossed := []
	d.crossed.connect(func(slot, _p, _a, _b): crossed.append(slot))
	var ev := await Room.cast(self, m, 2, ["telekinesis"], "bolt", f.torso.global_position, {"size": 0.42})
	print("FILM doors tk ", ev != null)
	_face(m, 2, into + side * 4.0)
	for i in 700:
		await Kit.steps(self, 1)
		if not crossed.is_empty() and table.broken:
			break
	print("FILM doors crossed ", crossed, " table broken ", table.broken, " ", f.state)
	await Kit.steps(self, 260)
	_roll(false)
	await Kit.close(self, m)


## The rune under a runner's feet; he runs on, wants to stop, and cannot.
func _boots() -> void:
	var m := await _court("boots", "courtyard", {"players": 2})
	var home := Room.home(m)
	var table: Breakable = null
	for b: Breakable in _pieces(m, Vector3(7.75, 0, -2)):
		if b.get(&"style") == "tea" and table == null:
			table = b
	var front := table.global_basis.z.slide(Vector3.UP).normalized()
	var side := front.cross(Vector3.UP)
	var start := table.global_position + front * 5.2
	_far(m, [])
	_stand(m, 1, start, table.global_position)
	_stand(m, 0, start + side * 3.6, start)
	await Kit.steps(self, 90)
	var f := m.wizard(1).f
	_shot(start - side * 3.6 - front * 1.2 + Vector3.UP * 0.9, start + Vector3.UP * 0.6, 50.0, [f], 0.85)
	_roll(true)
	await Kit.steps(self, 20)
	var feet := RuneTrap.feet_of(f)
	var ev := await Room.cast(self, m, 0, ["alchemy"], "rune", ((feet[0] as Vector3) + (feet[1] as Vector3)) * 0.5)
	print("FILM boots cast ", ev != null)
	for i in 200:
		await Kit.steps(self, 1)
		if home.lab.glass != null and not home.lab.glass.boots.is_empty():
			print("FILM boots on at ", i)
			break
	await Kit.steps(self, 60)
	for i in 800:
		var gap := (f.torso.global_position - table.global_position).slide(Vector3.UP).length()
		if gap > 2.6:
			_walk(m, 1, table.global_position)
		else:
			# He stops, and then pulls back with all he has. The glass goes on.
			_walk(m, 1, f.torso.global_position + front, table.global_position)
			if f.torso.linear_velocity.dot(front) > 0.2:
				break
		cam_at = f.torso.global_position.slide(Vector3.UP) - side * 3.6 + Vector3.UP * 1.0
		await Kit.steps(self, 1)
	print("FILM boots gap ", (f.torso.global_position - table.global_position).slide(Vector3.UP).length(), " hp ", table.hp, "/", table.hp_max)
	_stop(m, 1)
	await Kit.steps(self, 150)
	_roll(false)
	await Kit.close(self, m)
