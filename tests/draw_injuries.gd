extends "res://tests/pair_wave_kit.gd"
## The drawing of docs/tech/funny_injuries.md: the amusing injuries on the game's own wizard, in the game's own halls and their own light.
## Not a suite, and nothing of it is the game's yet: each row stands a living man in his hall, lets his own motors take the pose, stops the
## clock, and sets the injury up on him out of what the game has (the pieces of the real furniture, his hat's, beard's and robe's own cells,
## the large hand of growing_wizard.gd) and voxels of their size.
##   -- --probe draw_injuries     OUT=<folder>  ONLY_ROWS=table,hat,...   each row: <row>.png near, <row>_far.png at the true size of 10 m
## tools/injury_sheet.py lays the sheet out.
const Air := preload("res://scripts/fighter/air_body.gd")
const Furniture := preload("res://scripts/ordan/maps/party_furniture.gd")
const Growing := preload("res://scripts/ordan/growing_wizard.gd")
const SCREEN_H := 1080.0
const WHITE := Color(0.88, 0.86, 0.80)
## row: [hall, look, lens near [way round him from his front (deg, + his left), far, high, looks at (m over his feet), fov], light on him]
const ROWS := {
	"table": ["library", {"robe": "brick", "trim": "old_gold", "face": "middle_broad", "hat": "wide_fold", "frame": "soft", "hair_c": "brown", "beard_c": "grey_brown"}, [18.0, 2.7, 1.75, 1.02, 42.0]],
	"hat": ["courtyard", {"robe": "storm", "trim": "parchment"}, [24.0, 2.35, 1.5, 1.22, 42.0]],
	"pole": ["bell_market", {"robe": "moss", "trim": "copper"}, [8.0, 3.3, 1.35, 1.2, 44.0]],
	"print": ["courtyard", {"robe": "storm", "trim": "parchment"}, [0.0, 3.9, 1.45, 1.12, 44.0, 0.52]],
	"bump": ["graveyard", {"robe": "wine", "trim": "pewter"}, [22.0, 1.75, 1.62, 1.55, 42.0]],
	"beard": ["lake", {"robe": "deep_teal", "trim": "parchment", "face": "old_long", "hat": "crooked", "frame": "spare", "hair_c": "white", "beard_c": ""}, [8.0, 2.0, 1.5, 1.38, 42.0]],
	"seat": ["courtyard", {"robe": "storm", "trim": "parchment"}, [170.0, 2.5, 1.25, 1.02, 42.0]],
	"pot": ["greenhouse", {"robe": "wine", "trim": "old_gold"}, [-22.0, 2.1, 1.45, 1.22, 42.0]],
	"hand": ["alchemy_lab", {"robe": "moss", "trim": "old_gold", "face": "middle_broad", "hat": "wide_fold", "frame": "soft", "hair_c": "brown", "beard_c": "grey_brown"}, [20.0, 2.2, 1.5, 1.2, 42.0]],
	"pumpkin": ["bell_market", {"robe": "olive", "trim": "parchment"}, [16.0, 1.9, 1.5, 1.42, 42.0]],
}


## His own motors take him there, through the gate AirBody has already: each hand to a place on him, his head to a way.
class Pose extends Air:
	var to := {}               # side -> place (the trunk's frame: x his left, y up, z before him)
	var firm := 1.0
	var see: Variant = null    # the trunk's frame: where he looks
	var bow := Vector3.ZERO    # his trunk's lean (rad about its own axes)
	var elbow := {"L": Vector3(1, -0.5, 0.1), "R": Vector3(-1, -0.5, 0.1)}

	func drive_arm(side: String, dt: float) -> bool:
		if not to.has(side):
			return super(side, dt)
		var up: VoxelPart = f.arm[side].upper
		var fo: VoxelPart = f.arm[side].fore
		f.elbow_prev[side] = null
		var got := _bones((to[side] as Vector3) - f.shoulder[side], elbow[side])
		var line: Vector3 = got[0]
		var front := (got[1] as Vector3).normalized()
		var y := -line
		f.motor_rel(up, f.torso, PD.quat_from_axes(y.cross(front), y, front), float(c.arm_wn) * 2.2, float(c.arm_nm) * 5.0 * firm * f.MS * f.S, dt, 0.9)
		f.motor_rel(fo, up, Quaternion(Vector3(-1, 0, 0), float(got[2])), float(c.arm_wn) * 2.2, float(c.fore_nm) * 5.0 * firm * f.MS * f.S, dt, 0.9)
		return true

	func trunk(q: Quaternion) -> Quaternion:
		return super(q) * Quaternion.from_euler(bow)

	func head(q: Quaternion, t_rot: Quaternion) -> Quaternion:
		if see == null:
			return super(q, t_rot)
		var d: Vector3 = (see as Vector3).normalized()
		return Quaternion(UP, atan2(d.x, maxf(0.15, d.z))) * Quaternion(X, atan2(-d.y, Vector2(d.x, d.z).length()))


var m: DuelMatch
var f: Fighter
var w: Wizard
var pose: Pose
var lens: Camera3D
var out := OS.get_environment("OUT")
var bits: Array = []       # [Transform3D, Color]
var lights: Array = []     # the same, glowing
var cost := {}             # what -> ms it took this machine (script, no drawing)


func _ready() -> void:
	t = self
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 1000
	get_viewport().msaa_3d = Viewport.MSAA_4X
	get_viewport().disable_3d = true
	_run.call_deferred()


func check(ok: bool, what: String) -> bool:
	print("DRAW ", "ok " if ok else "BAD ", what)
	return ok


func _run() -> void:
	var names := OS.get_environment("ONLY_ROWS").split(",", false)
	if names.is_empty():
		names = PackedStringArray(ROWS.keys())
	var more := FileAccess.get_file_as_string(out.path_join("more_%s.txt" % names[0])).strip_edges()     # (added while it waited its turn)
	for id: String in names + more.split(",", false):
		await _row(id)
	get_tree().quit()


func _row(id: String) -> void:
	var row: Array = ROWS[id]
	bits = []
	lights = []
	cost = {}
	seed(7)
	var him := LookData.default_look()
	him.merge({"hat": "cone"}, true)
	him.merge(row[1], true)
	m = await plain({"book": wide(), "arena": row[0], "headless": false, "probe": true, "round_s": 90.0, "final_test_at_s": 89.0, "first_matches": false,
		"room_looks": [LookData.default_look(), him]})
	w = m.wizard(1)
	f = w.f
	for l: Node in get_tree().root.find_children("*", "CanvasLayer", true, false):
		(l as CanvasLayer).visible = false
	lens = Camera3D.new()
	lens.near = 0.03
	lens.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	m.court.add_child(lens)
	lens.current = true
	pose = Pose.new(f, w)
	f.air = pose
	await call("_stand_" + id)
	w.visible = true
	m.wizard(0).visible = false
	get_viewport().disable_3d = false
	_aim(row[2])
	for k in 4:
		await get_tree().process_frame
	get_tree().paused = true
	var t0 := Time.get_ticks_usec()
	await call("_paint_" + id)
	print("DRAW cost ", id, " ", (Time.get_ticks_usec() - t0) / 1000.0, " ms: ", cost)
	_flush()
	_aim(row[2])
	_fill(row[2])
	await _save(id)
	_aim(row[2], true)
	await _save(id + "_far")
	get_tree().paused = false
	get_viewport().disable_3d = true
	lens.queue_free()
	await Kit.close(self, m)
	m = null


func _save(name_: String) -> void:
	for k in 3:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out.path_join(name_ + ".png"))
	print("DRAW saved ", name_)


## His own front (level), where he stands.
func front() -> Vector3:
	return f.torso.global_basis.z.slide(UP).normalized()


func left() -> Vector3:
	return UP.cross(front())


func feet() -> Vector3:
	return Vector3(f.torso.global_position.x, f.ground_level, f.torso.global_position.z)


func _aim(L: Array, far := false) -> void:
	var at := feet() + left() * (float(L[5]) if L.size() > 5 else 0.0)
	var way := front().rotated(UP, deg_to_rad(float(L[0])))
	if far:       # (the pixels a metre a 1080p screen gives him at ten metres, drawn from three metres: nothing stands between)
		lens.fov = rad_to_deg(2.0 * atan(tan(deg_to_rad(Tuning.f("camera.fov_deg")) * 0.5) * 10.0 / 3.0 * get_viewport().get_visible_rect().size.y / SCREEN_H))
		lens.look_at_from_position(at + way * 3.0 + UP * 1.35, at + UP * 1.05)
	else:
		lens.fov = float(L[4])
		lens.look_at_from_position(at + way * float(L[1]) + UP * float(L[2]), at + UP * float(L[3]))
	lens.current = true


## A soft light beside the lens: the halls are night halls.
func _fill(L: Array) -> void:
	var o := OmniLight3D.new()
	o.light_color = Color(1.0, 0.93, 0.82)
	o.light_energy = float(OS.get_environment("FILL")) if OS.has_environment("FILL") else 0.7
	o.omni_range = 7.0
	o.shadow_enabled = false
	m.court.add_child(o)
	o.global_position = feet() + front().rotated(UP, deg_to_rad(float(L[0]) + 38.0)) * 2.2 + UP * 2.3


## He stands at `at` (or where he is), turned so many degrees from facing the other.
func stand(at: Variant, yaw: float, steps := 150) -> void:
	if at is Vector3:
		f.teleport(at, true)
	m.wizard(0).f.teleport(f.torso.global_position.slide(UP) + Vector3(sin(yaw), 0, cos(yaw)) * 3.5, true)
	await Kit.steps(self, 30)
	m.cams[1].yaw = yaw
	m.cams[1].pitch = 0.0
	await Kit.steps(self, steps)
	print("DRAW stands at ", f.torso.global_position, " front ", front())


# ------------------------------------------------------------------------------------------------ matter

func h(a: int, b := 0) -> float:
	return float(absi(hash(Vector2i(a, b))) % 10007) / 10007.0


func bit(at: Vector3, size: Variant, col: Color, turn := Basis(), glow := false) -> void:
	(lights if glow else bits).append([Transform3D(turn * Basis().scaled(size if size is Vector3 else Vector3.ONE * float(size)), at), col])


func _took(what: String, from: int) -> void:
	cost[what] = snappedf(float(cost.get(what, 0.0)) + (Time.get_ticks_usec() - from) / 1000.0, 0.01)


func _flush() -> void:
	for pack: Array in [[bits, false], [lights, true]]:
		if (pack[0] as Array).is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.vertex_color_is_srgb = true
		mat.roughness = 0.9
		if pack[1]:
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		var bm := BoxMesh.new()
		bm.material = mat
		mm.mesh = bm
		mm.instance_count = (pack[0] as Array).size()
		for k in mm.instance_count:
			mm.set_instance_transform(k, pack[0][k][0])
			mm.set_instance_color(k, pack[0][k][1])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		m.court.add_child(mi)


## One real piece of a piece of furniture, its middle at `at`, turned, `k` times its size.
func piece(kind_: String, joint: String, at: Vector3, turn := Basis(), k := 1.0) -> Node3D:
	Furniture.prepare(kind_)
	var i := (Furniture._joints[kind_] as Array).find(joint)
	var tpl := Breakable.template(Furniture.MODELS[kind_])
	var from := Time.get_ticks_usec()
	var mi := Breakable.piece_mesh(tpl, i)
	m.court.add_child(mi)
	_took("a piece", from)
	mi.global_transform = Transform3D(turn.scaled_local(Vector3.ONE * k), at) * Transform3D(Basis(), -(tpl.c[i] as Vector3)) * mi.transform
	return mi


## The same piece where it is in its model, whose foot and turn are `frame`.
func joined(kind_: String, joint: String, frame: Transform3D) -> Node3D:
	Furniture.prepare(kind_)
	var i := (Furniture._joints[kind_] as Array).find(joint)
	var mi := Breakable.piece_mesh(Breakable.template(Furniture.MODELS[kind_]), i)
	var own := mi.transform
	m.court.add_child(mi)
	mi.global_transform = frame * own
	return mi


## Cells of a shape (fn(p in its frame, in metres) -> Color or null) in a box of `half`, only those one can see.
func cells(frame: Transform3D, half: Vector3, s: float, fn: Callable) -> void:
	var from := Time.get_ticks_usec()
	var has := {}
	var n := Vector3i((half / s).ceil())
	for x in range(-n.x, n.x + 1):
		for y in range(-n.y, n.y + 1):
			for z in range(-n.z, n.z + 1):
				var c: Variant = fn.call(Vector3(x, y, z) * s)
				if c != null:
					has[Vector3i(x, y, z)] = c
	for q: Vector3i in has:
		for d: Vector3i in [Vector3i.LEFT, Vector3i.RIGHT, Vector3i.UP, Vector3i.DOWN, Vector3i.FORWARD, Vector3i.BACK]:
			if not has.has(q + d):
				var c: Color = has[q]
				bit(frame * (Vector3(q) * s), s * 1.01, c.darkened(0.05 * h(q.x * 131 + q.y * 17, q.z * 7 + q.y)), frame.basis.orthonormalized())
				break
	_took("a shape of %d cells" % has.size(), from)


# ------------------------------------------------------------------------------------------------ his face, hat, robe

const EYES := {"adept": [9.5, 19.5, 20.0, 14.5, 8.0], "scholar": [9.5, 18.5, 20.0, 14.0, 8.0], "master": [9.5, 19.5, 20.6, 14.0, 8.0]}

## What his face does, in its own cells. eyes: wide, shut, half; look: where the pupils go (cells); mouth: o, wry, teeth, wave; brows: up, worried.
func face(eyes: String, mouth: String, look := Vector2.ZERO, brows := "up", who := "adept") -> void:
	var from := Time.get_ticks_usec()
	var fine: Dictionary = f.head.fine
	var mm: MultiMesh = fine.mm
	var top := {}
	var skin := Color(f.get_meta("head_tint", {}).get("skin_to", Color(0.85, 0.7, 0.6)))
	for s in (fine.cells as Array).size():
		var c: Array = fine.cells[s]
		var key := Vector2i(int(c[0]), int(c[1]))
		if int(c[2]) > 14 and (not top.has(key) or int(c[2]) > int(fine.cells[top[key]][2])):
			top[key] = s
	var E: Array = EYES[who]
	var put := func(x: int, y: int, col: Color) -> void:
		if top.has(Vector2i(x, y)):
			var s: int = top[Vector2i(x, y)]
			mm.set_instance_color(s, Color(col.r, col.g, col.b, (fine.own[s] as Color).a))
	var hair := mm.get_instance_color(top.get(Vector2i(roundi(E[0]), roundi(E[2] + 2.6)), 0))
	for side in 2:
		var cx: float = E[side]
		for x in range(int(cx) - 5, int(cx) + 7):
			for y in range(int(E[2]) - 4, int(E[2]) + 6):
				var d := Vector2(x - cx, y - float(E[2]))
				if d.length() > 5.0 or x < 5 or x > 24:
					continue
				var mirror := d.x * (-1.0 if side == 0 else 1.0)    # (+ outward)
				match eyes:
					"wide":
						if d.length() < 2.75:
							put.call(x, y, Color(0.97, 0.96, 0.92))
							if absf(d.x - look.x * (1.0 if look.x == 0.0 or brows != "cross" else -signf(d.x + 0.01))) < 1.05 and absf(d.y - look.y) < 1.05:
								put.call(x, y, Color(0.06, 0.05, 0.06))
						elif d.length() < 3.5 and d.y > -3.0:
							put.call(x, y, skin.darkened(0.42))
						else:
							put.call(x, y, skin)
					"shut":
						put.call(x, y, skin)
						if absf(d.y + 0.5 - 0.16 * d.x * d.x * 0.6) < 0.55 and absf(d.x) < 3.2:
							put.call(x, y, skin.darkened(0.75))
				var by := float(E[2]) + (4.7 if eyes == "wide" else 3.4) + (0.42 * -mirror if brows == "worried" else -0.12 * absf(mirror))
				if absf(y - by) < 0.8 and absf(d.x) < 3.3:
					put.call(x, y, hair)
	var mx: float = E[3]
	var my: float = E[4]
	for x in range(int(mx) - 5, int(mx) + 8):
		for y in range(int(my) - 3, int(my) + 5):
			var d := Vector2(x - mx, y - my)
			match mouth:
				"o":
					var r := Vector2(d.x / 2.6, (d.y - 0.3) / 2.3).length()
					if r < 1.0:
						put.call(x, y, Color(0.16, 0.05, 0.05))
					elif r < 1.45:
						put.call(x, y, skin.lerp(Color(0.66, 0.33, 0.30), 0.55))
				"wry", "wave":
					var line := 0.5 - 0.11 * d.x * d.x if mouth == "wave" else 0.38 * d.x
					if absf(d.x) < 4.2:
						put.call(x, y, Color(0.30, 0.10, 0.10) if absf(d.y - line) < 0.6 else mm.get_instance_color(top.get(Vector2i(int(mx) - 5, int(my)), 0)))
				"teeth":
					if absf(d.x) < 4.2 and absf(d.y) < 1.6:
						put.call(x, y, Color(0.95, 0.93, 0.86) if absf(d.y) < 1.1 and absf(d.x) < 3.6 and int(x) % 3 != 0 else Color(0.25, 0.08, 0.08))
	_took("his face", from)


## Every cell of his hat, moved: fn(height over the brim (0) to the tip (1), place in the hat's frame from the brim's middle) -> that place.
func hat(fn: Callable, tint: Variant = null) -> void:
	var s := ClothLayer.hat_surface(f)
	var from := Time.get_ticks_usec()
	var mm := s.mi.multimesh
	var y0 := INF
	var y1 := -INF
	for c in s.n:
		var o := mm.get_instance_transform(c).origin
		y0 = minf(y0, o.y)
		y1 = maxf(y1, o.y)
	for c in s.n:
		var t0 := mm.get_instance_transform(c)
		var p := Vector3(t0.origin.x, t0.origin.y - y0, t0.origin.z)
		var q: Variant = fn.call(p.y / (y1 - y0), p)
		if q is Transform3D:
			mm.set_instance_transform(c, Transform3D((q as Transform3D).basis * t0.basis, (q as Transform3D).origin + UP * y0))
		elif q is Vector3:
			mm.set_instance_transform(c, Transform3D(t0.basis, q + UP * y0))
		if tint is Callable:
			var col: Variant = (tint as Callable).call(p.y / (y1 - y0), p, c)
			if col is Color:
				var was := mm.get_instance_color(c)
				var k: float = (col as Color).a
				mm.set_instance_color(c, Color(lerpf(was.r, col.r, k), lerpf(was.g, col.g, k), lerpf(was.b, col.b, k), was.a))
	s.mi.custom_aabb = AABB(Vector3.ONE * -2.0, Vector3.ONE * 4.0)
	mm.custom_aabb = s.mi.custom_aabb
	_took("hat of %d cells" % s.n, from)


## The fine cells of his head over `y` (its frame) are inside something now.
func tuck(y: float) -> void:
	var fine: Dictionary = f.head.fine
	for s in (fine.xf as Array).size():
		var o: Vector3 = (fine.xf[s] as Transform3D).origin
		if o.y > y:
			fine.mm.set_instance_transform(s, Transform3D(Basis().scaled(Vector3.ZERO), o))
	var own := f.head.mmi as MultiMeshInstance3D
	for s in own.multimesh.instance_count:
		if own.multimesh.get_instance_transform(s).origin.y > y:
			own.multimesh.set_instance_transform(s, Transform3D(Basis().scaled(Vector3.ZERO), Vector3.ZERO))


const ALL := ["torso", "upperArmL", "upperArmR", "forearmL", "forearmR", "thighL", "thighR", "shinL", "shinR"]

## Every cloth cell of `names`: fn(world place, cell) -> {} or {col, mix, open, char, frost, go (m, world)}.
func cloth(names: Array, fn: Callable) -> void:
	for nm: String in names:
		var s := ClothLayer.surface(f.by_name[nm]) if nm != "hat" else ClothLayer.hat_surface(f)
		if s == null or s.mi == null:
			continue
		var mm := s.mi.multimesh
		var gt := s.mi.global_transform
		for c in s.n:
			if not s.is_cloth(c):
				continue
			var t0 := mm.get_instance_transform(c)
			var got: Dictionary = fn.call(gt * t0.origin, c)
			if got.is_empty():
				continue
			if got.get("open", false):
				s.open_cell(c)
				mm.set_instance_transform(c, Transform3D(t0.basis.scaled_local(Vector3.ONE * 1.2), t0.origin))
			if got.has("char"):
				s.set_char(c, got.char)
			if got.has("frost"):
				s.set_frost(c, got.frost)
			if got.has("col"):
				var was := mm.get_instance_color(c)
				var k := float(got.get("mix", 1.0))
				mm.set_instance_color(c, Color(lerpf(was.r, got.col.r, k), lerpf(was.g, got.col.g, k), lerpf(was.b, got.col.b, k), was.a))
			if got.has("go"):
				mm.set_instance_transform(c, Transform3D(t0.basis, t0.origin + gt.basis.inverse() * (got.go as Vector3)))
		if s.lin_dirty:
			s.linen_sync()
		s.upload()


## His head's own fine cells recoloured: fn(world place, cell's own [x, y, z]) -> Color with alpha as the share, or null.
func skin_cells(fn: Callable) -> void:
	var fine: Dictionary = f.head.fine
	var gt := (fine.mi as Node3D).global_transform
	for s in (fine.cells as Array).size():
		var got: Variant = fn.call(gt * (fine.xf[s] as Transform3D).origin, fine.cells[s])
		if got is Color:
			var was: Color = fine.mm.get_instance_color(s)
			var k: float = got.a
			fine.mm.set_instance_color(s, Color(lerpf(was.r, got.r, k), lerpf(was.g, got.g, k), lerpf(was.b, got.b, k), was.a))


func smoke(at: Vector3, n: int, big := 0.05, col := Color(0.55, 0.54, 0.55), way := UP) -> void:
	for k in n:
		var u := float(k) / n
		bit(at + way * (0.05 + 0.10 * k) * (big / 0.05) + left() * 0.07 * sin(k * 1.3) * u + front() * 0.05 * cos(k * 1.9) * u, big * (0.55 + 0.8 * u) * (0.8 + 0.4 * h(k)), col.lightened(0.25 * u), Basis.from_euler(Vector3(h(k, 1), h(k, 2), h(k, 3)) * 1.5))


func litter(around: Vector3, n: int, wide_: float, col: Color, big := 0.05, flat := 0.5) -> void:
	for k in n:
		var a := h(k, 91) * TAU
		var r := wide_ * sqrt(h(k, 92))
		var s := big * (0.35 + h(k, 93))
		bit(around + Vector3(cos(a) * r, s * flat * 0.5, sin(a) * r), Vector3(s, s * flat, s * (0.5 + h(k, 94))), col.darkened(0.35 * h(k, 95)), Basis(UP, h(k, 96) * 3.0))


# ------------------------------------------------------------------------------------------------ the rows

## He came down through the round table and wears its top.
func _stand_table() -> void:
	pose.to = {"L": Vector3(0.50, -0.14, 0.24), "R": Vector3(-0.50, -0.14, 0.24)}
	pose.see = Vector3(0.45, -0.42, 0.9)
	await stand(null, -PI * 0.5)


func _paint_table() -> void:
	face("wide", "o", Vector2(1, -1), "up", "scholar")
	var waist := f.torso.global_transform * Vector3(0, -0.25, 0)
	var turn := Basis(front(), -0.10) * Basis(left(), 0.07) * Basis(UP, atan2(front().x, front().z) + 0.35)
	var frame := Transform3D(turn, waist - turn.y * 0.86)
	for j in ["disc0a", "disc0b", "disc1a", "disc1b", "disc2a", "disc2b", "disc3a", "disc3b"]:
		joined("round", j, frame)
	for k in 34:     # the torn hole: splinters up round his waist
		var a := k * TAU / 34.0
		var d := (turn * Vector3(cos(a), 0, sin(a))).normalized()
		var long := 0.07 + 0.10 * h(k, 3)
		var lean := (turn.y + d * (0.35 + 0.5 * h(k, 4))).normalized()
		bit(waist + turn.y * 0.05 + d * (0.235 + 0.02 * h(k)) + lean * long * 0.4, Vector3(0.022 + 0.02 * h(k, 5), long, 0.016), Color(0.80, 0.62, 0.40).darkened(0.25 * h(k, 6)), Basis(d.cross(lean), lean, d))
	var on := func(x: float, z: float) -> Vector3: return frame * Vector3(x, 0.90, z)
	piece("tea", "pot", (on.call(-0.47, 0.22) as Vector3) + turn.y * 0.17, turn * Basis(UP, 0.5))
	piece("tea", "cup", (on.call(0.50, 0.20) as Vector3) + turn.y * 0.07, turn)
	smoke((on.call(0.50, 0.20) as Vector3) + UP * 0.12, 4, 0.018, Color(0.9, 0.9, 0.9))
	piece("round", "post", feet() + left() * 0.75 + front() * 0.15 + UP * 0.10, Basis(front(), 1.5) * Basis(UP, 0.4))
	piece("round", "foot1", feet() - left() * 0.62 + front() * 0.35 + UP * 0.07, Basis(UP, 1.2) * Basis(Vector3.RIGHT, 1.4))
	litter(feet() + front() * 0.25, 26, 0.85, Color(0.62, 0.44, 0.27), 0.07)


## Crown first into a wall: the hat is down to his moustache.
func _stand_hat() -> void:
	pose.to = {"L": Vector3(0.30, 0.20, 0.52), "R": Vector3(-0.34, 0.12, 0.50)}
	pose.see = Vector3(0.05, 0.10, 1.0)
	pose.bow = Vector3(-0.08, 0, 0)
	await stand(Vector3(5.0, 0, 2.6), -PI * 0.5)


func _paint_hat() -> void:
	face("wide", "wave")
	var hy: float = f.head.half_ext.y
	_ram(-hy * 0.44)
	tuck(hy * 0.10)


## The hat `down` metres lower: as wide as his head as far as that reaches, and what was the tall cone is folds over it.
func _ram(down: float) -> void:
	hat(func(u: float, p: Vector3) -> Variant:
		var r := Vector2(p.x, p.z)
		if u < 0.035:
			return Vector3(p.x * 1.06, p.y + down - 0.02 * sin(atan2(p.x, p.z) * 2.0) * r.length() / 0.2, p.z * 1.06)
		var y := p.y * 0.74
		var need := 0.128 * sqrt(maxf(0.0, 1.0 - pow(y / 0.25, 2.4)))
		var fold := 0.016 * sin(y * 105.0) * clampf((u - 0.1) * 8.0, 0.0, 1.0)
		r = r.normalized() * (maxf(r.length() * 1.05, need) + fold) if r.length() > 0.004 else r
		return Vector3(r.x + 0.16 * u * u, y + down, r.y + 0.02 * sin(u * 9.0)),
	func(u: float, p: Vector3, _c: int) -> Variant:
		return Color(0, 0, 0, 0.45 * maxf(0.0, -sin(p.y * 0.74 * 105.0))) if u > 0.10 else null)


## The stall's post went in at one sleeve and came out at the other.
func _stand_pole() -> void:
	pose.to = {"L": Vector3(0.86, 0.30, 0.02), "R": Vector3(-0.86, 0.30, 0.02)}
	pose.elbow = {"L": Vector3(0, -0.3, -1), "R": Vector3(0, -0.3, -1)}
	pose.firm = 5.0
	pose.see = Vector3(-0.5, 0.02, 1.0)
	await stand(null, -PI * 0.5)


func _paint_pole() -> void:
	face("wide", "wave", Vector2(-1, 0), "worried")
	var a := f.hand_world("R")
	var b := f.hand_world("L")
	var way := (b - a).normalized()
	var mid := (a + b) * 0.5
	print("DRAW hands ", f.torso.to_local(a), f.torso.to_local(b), " shoulders ", f.shoulder)
	var turn := Basis(way.cross(front()).cross(way).normalized(), way, Vector3.ZERO)
	turn.z = turn.x.cross(turn.y)
	for k in 110:
		var s := lerpf(-1.30, 1.28, k / 109.0)
		var at := mid + way * s - front() * 0.02 - UP * 0.045
		if absf(s) > (b - a).length() * 0.5 - 0.06:
			bit(at, Vector3(0.085, 0.024, 0.085), Color(0.66, 0.44, 0.24).darkened(0.22 * h(int(k / 3.0), 2)), turn)
	for k in 9:
		bit(mid + way * (-1.33 - 0.05 * h(k, 1)) - UP * (0.045 + 0.06 * (h(k, 2) - 0.5)) - front() * (0.02 + 0.06 * (h(k, 3) - 0.5)), Vector3(0.018, 0.10 + 0.08 * h(k, 4), 0.018), Color(0.80, 0.62, 0.40), turn)
	# The stall's own awning still hangs from it, and its lantern.
	piece("stall", "candle", mid + way * 1.02 - UP * 0.27, Basis(front(), 0.12))
	for k in 5:
		bit(mid + way * 1.02 - UP * (0.085 + 0.02 * k), 0.012, Color(0.25, 0.2, 0.16))
	for x in 15:
		for y in 15 - int(5.0 * h(x, 5)):
			var col := Color(0.66, 0.20, 0.17) if int(x / 3.0) % 2 == 0 else Color(0.86, 0.80, 0.66)
			bit(mid + way * (-1.20 + x * 0.027) - UP * (0.09 + y * 0.027) + front() * (0.02 * sin(x * 0.8 + y * 0.15)), Vector3(0.028, 0.028, 0.012), col.darkened(0.12 * h(x, y)), Basis(turn.y, turn.x, turn.z) if false else Basis(way, UP, way.cross(UP)))
	piece("stall", "melon1", feet() - left() * 0.55 + front() * 0.35 + UP * 0.14)
	for j in [["fruit1", 0.5, 0.45], ["fruit3", 0.75, 0.1], ["fruit7", -0.95, 0.1]]:
		piece("stall", j[0], feet() + left() * float(j[1]) + front() * float(j[2]) + UP * 0.07)
	litter(feet() + front() * 0.2, 16, 0.95, Color(0.60, 0.43, 0.27), 0.07)


## He left himself in the wall, hat and all, and the wall is on him.
func _stand_print() -> void:
	pose.to = {"L": Vector3(0.36, -0.30, 0.16), "R": Vector3(-0.38, -0.28, 0.20)}
	pose.see = Vector3(0.55, 0.0, 1.0)
	await stand(Vector3(8.57, 0, -3.57), -PI * 0.5)


func _paint_print() -> void:
	_plaster(1.0)
	face("wide", "wave", Vector2(1, 0), "worried")
	_hollow(feet() + left() * 1.08, 1.0)


func _plaster(k: float) -> void:
	var F := front()
	var mid := f.torso.global_position
	for what: String in ALL + ["hat"]:
		var own: Vector3 = f.by_name[what].global_position if what != "hat" else f.head.global_position
		var from := maxf(-0.02, (own - mid).dot(F) - 0.02)
		cloth([what], func(p: Vector3, c: int) -> Dictionary:
			var d := (p - mid).dot(F) - from
			var n := 0.018 * sin(p.y * 37.0 + p.x * 11.0) + 0.016 * sin(p.z * 53.0 + p.y * 17.0)
			return {"col": WHITE.darkened(0.10 + 0.20 * h(c, 3)), "mix": 0.95 * k} if d + n > 0.0 else {})
	skin_cells(func(_p: Vector3, c: Array) -> Variant:
		if int(c[2]) < 14 + 3 * sin(int(c[1]) * 0.9):
			return null
		if int(c[1]) in range(16, 26) and int(c[2]) > 20:
			return null      # (his eyes were screwed shut: they are clean)
		return Color(WHITE.r, WHITE.g, WHITE.b, 0.85 * k))


## A man's shape pressed into the wall behind him.
func _hollow(foot: Vector3, _k: float) -> void:
	var into := -front()
	var side := left()
	var space := f.get_world_3d().direct_space_state
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(foot + UP * 1.3 + front() * 0.4, foot + UP * 1.3 + into * 4.0, VoxelPart.LAYER_WORLD))
	print("DRAW wall ", hit.get("position", "none"))
	var face_ := (hit.position as Vector3).slide(UP) if not hit.is_empty() else foot + into * 0.9
	var base := face_ - side * (face_ - foot).dot(side)
	var s := 0.032
	var shape := func(u: float, v: float) -> float:       # < 0 inside him
		var d := 9.0
		for e: Array in [[Vector2(0, 0.95), Vector2(0, 1.33), 0.19, 0.20], [Vector2(0, 0.95), Vector2(0, 0.22), 0.17, 0.31], [Vector2(0, 1.56), Vector2(0, 1.62), 0.115, 0.115],
				[Vector2(0, 1.70), Vector2(0.03, 2.16), 0.135, 0.02], [Vector2(-0.20, 1.69), Vector2(0.20, 1.69), 0.035, 0.035],
				[Vector2(0.17, 1.36), Vector2(0.62, 1.62), 0.075, 0.13], [Vector2(-0.17, 1.36), Vector2(-0.60, 1.52), 0.075, 0.13],
				[Vector2(0.62, 1.62), Vector2(0.78, 1.72), 0.05, 0.05], [Vector2(-0.60, 1.52), Vector2(-0.76, 1.60), 0.05, 0.05], [Vector2(-0.76, 1.60), Vector2(-0.93, 1.90), 0.014, 0.012],
				[Vector2(0.13, 0.2), Vector2(0.17, 0.03), 0.06, 0.05], [Vector2(-0.13, 0.2), Vector2(-0.17, 0.03), 0.06, 0.05]]:
			var a: Vector2 = e[0]
			var b: Vector2 = e[1]
			var k := clampf((Vector2(u, v) - a).dot(b - a) / (b - a).length_squared(), 0.0, 1.0)
			d = minf(d, Vector2(u, v).distance_to(a.lerp(b, k)) - lerpf(e[2], e[3], k))
		return d
	for i in range(-36, 37):
		for j in range(0, 74):
			var u := i * s
			var v := (j + 0.5) * s
			var d: float = shape.call(u, v)
			var at := base + side * u + UP * v
			if d > 0.1:
				continue
			var met := space.intersect_ray(PhysicsRayQueryParameters3D.create(at - into * 0.45, at + into * 0.6, VoxelPart.LAYER_WORLD))
			if not met.is_empty():
				at = met.position
			if d < 0.0:
				var deep := clampf(-d / 0.09, 0.0, 1.0)
				# (Lit where the plaster's lower lip catches the light, black under the upper one: that is its depth.)
				var col := Color(0.016, 0.015, 0.022).lerp(Color(0.003, 0.003, 0.005), deep)
				if float(shape.call(u, v - 0.045)) > 0.0:
					col = Color(0.72, 0.70, 0.66)
				elif float(shape.call(u, v + 0.06)) > 0.0:
					col = Color(0.002, 0.002, 0.003)
				bit(at - into * 0.012, Vector3(s * 1.002, s * 1.002, 0.024), col, Basis(side, UP, into))
			elif d < 0.05 + 0.05 * h(i * 7, j):
				bit(at - into * (0.02 + 0.03 * h(i, j)), Vector3(s, s, 0.06), Color(0.78, 0.76, 0.72).darkened(0.25 * h(i, j)), Basis(side, UP, into) * Basis.from_euler(Vector3(h(i, j) - 0.5, h(j, i) - 0.5, 0) * 0.5))
	for k in 9:       # cracks out of it
		var a := k * TAU / 9.0 + 0.3
		var p := Vector2(0.55 * cos(a), 1.15 + 0.85 * sin(a))
		for q in 12:
			p += Vector2(cos(a), sin(a)).rotated((h(k, q) - 0.5) * 1.6) * 0.032
			if p.y > 0.05 and float(shape.call(p.x, p.y)) > 0.02:
				bit(base + side * p.x + UP * p.y - into * 0.004, Vector3(0.022, 0.022, 0.012), Color(0.20, 0.19, 0.22), Basis(side, UP, into))
	litter(foot + into * 0.35, 46, 0.75, Color(0.76, 0.74, 0.70), 0.11, 0.7)


## Head first against a gravestone: the bump lifts his hat.
func _stand_bump() -> void:
	pose.to = {"L": Vector3(0.44, -0.02, 0.30), "R": Vector3(-0.40, -0.16, 0.26)}
	pose.see = Vector3(0.0, 0.10, 1.0)
	await stand(null, -PI * 0.5)


func _paint_bump() -> void:
	face("wide", "wave", Vector2(0, 1), "worried")
	var he := f.head
	var hy := he.half_ext.y
	var skin := Color(f.get_meta("head_tint", {}).get("skin_to", Color(0.85, 0.7, 0.6)))
	var lift := 0.155
	var tilt := Basis(Vector3.BACK, 0.22)
	hat(func(_u: float, p: Vector3) -> Variant:
		return Transform3D(tilt, tilt * p + Vector3(-0.01, lift, 0.03)))
	var fr := Transform3D(he.global_basis.orthonormalized(), he.global_transform * Vector3(0.0, hy * 0.98, 0.02))
	cells(fr, Vector3(0.12, 0.24, 0.12), 0.0105, func(p: Vector3) -> Variant:
		var y := p.y + 0.02
		if y < 0.0 or y > 0.20:
			return null
		var u := y / 0.20
		var r := 0.088 * sqrt(maxf(0.0, 1.0 - pow(u, 2.6)))
		if Vector2(p.x - 0.012 * sin(u * 3.0), p.z).length() > r:
			return null
		return skin.lerp(Color(0.90, 0.30, 0.28), clampf(u * 1.05 - 0.05, 0.0, 0.85)) if p.x < 0.03 or p.z < 0.02 or u < 0.3 else skin.lerp(Color(0.98, 0.55, 0.50), clampf(u, 0.0, 0.9)))


## The lake's breath over his beard: it froze the way it blew.
func _stand_beard() -> void:
	pose.to = {"R": Vector3(-0.30, -0.08, 0.34), "L": Vector3(0.30, 0.12, 0.34)}
	pose.see = Vector3(0.10, -0.02, 1.0)
	await stand(null, -PI * 0.5)


func _paint_beard() -> void:
	face("wide", "none", Vector2(1, -1), "up", "master")
	var fine: Dictionary = f.head.fine
	var fsz := f.head.vf * f.head.part_scale / 3.0
	var root := Vector3(0, INF, 0)
	var gt := (fine.mi as Node3D).global_transform
	var low := INF
	for s in (fine.cells as Array).size():
		if int(fine.cells[s][1]) == 5 and int(fine.cells[s][2]) > 20:
			root = (fine.xf[s] as Transform3D).origin
			root.x = 0.0
		low = minf(low, (fine.xf[s] as Transform3D).origin.y)
	# It hangs no more: from the chin out to his left, and a little up.
	for s in (fine.cells as Array).size():
		var c: Array = fine.cells[s]
		if int(c[1]) > 9 or int(c[11]) != 2 or int(c[2]) < 12:
			continue
		var x0: Transform3D = fine.xf[s]
		var l := root.y - x0.origin.y
		if l > 0.0:
			var a := minf(1.72, l * 11.0)
			var R := 1.0 / 11.0
			var way := Vector3(sin(a), -cos(a), 0)
			var mid := root + Vector3(R * (1.0 - cos(a)), -R * sin(a), 0) + (way * (l - a * R) if l > a * R else Vector3.ZERO)
			var across := Vector3(cos(a), sin(a), 0) * x0.origin.x * 1.15
			fine.mm.set_instance_transform(s, Transform3D(Basis(Vector3.BACK, a) * x0.basis.scaled_local(Vector3.ONE * 1.25), mid + across + Vector3(0, 0, x0.origin.z - root.z + 0.01)))
		var k := clampf(l / 0.16 + 0.35, 0.0, 0.92)
		fine.mm.set_instance_color(s, Color(lerpf(0.9, 0.62, k), lerpf(0.92, 0.84, k), lerpf(0.94, 0.95, k), (fine.own[s] as Color).a))
	(fine.mi as MultiMeshInstance3D).custom_aabb = AABB(Vector3.ONE * -2.0, Vector3.ONE * 4.0)
	(fine.mm as MultiMesh).custom_aabb = AABB(Vector3.ONE * -2.0, Vector3.ONE * 4.0)
	var hb := f.head.global_basis.orthonormalized()
	for k in 13:        # icicles under it
		var l := 0.10 + 0.027 * k
		var at := gt * (root + Vector3(l + 0.03, -0.075 + 0.03 * l / 0.4, 0.02))
		var long := 0.03 + 0.075 * h(k, 2)
		for q in 4:
			bit(at - UP * long * (q + 0.5) / 4.0, Vector3(0.016 - 0.0034 * q, long / 4.0, 0.016 - 0.0034 * q), Color(0.66, 0.88, 0.97), hb)
	cloth(["torso", "upperArmL", "upperArmR", "forearmL", "hat"], func(p: Vector3, c: int) -> Dictionary:
		var d := (p - f.head.global_position).dot(left()) + 0.04 * sin(p.y * 40.0)
		return {"frost": clampf(0.35 + d * 2.2, 0.0, 0.9)} if d > -0.05 and h(c, 2) > 0.12 else {})


## He sat down in the coals.
func _stand_seat() -> void:
	pose.to = {"L": Vector3(0.26, -0.34, -0.26), "R": Vector3(-0.44, -0.12, -0.30)}
	pose.elbow = {"L": Vector3(1, 0.2, -0.6), "R": Vector3(-1, 0.2, -0.6)}
	pose.see = Vector3(-0.95, -0.12, 0.28)
	pose.bow = Vector3(0.16, 0, 0)
	await stand(Vector3(5.2, 0, 2.0), PI * 0.5)


func _paint_seat() -> void:
	face("wide", "o", Vector2(-1, 0))
	var B := -front()
	var at := f.torso.global_transform * Vector3(0.0, -0.36, 0.0)
	at = at.slide(UP) + UP * (f.torso.global_position.y - 0.36)
	var R := func(u: float, v: float) -> float:
		var th := atan2(v, u)
		return 0.150 + 0.008 * sin(th * 3.0 + 1.0) + 0.010 * sin(th * 7.0 + 2.0) + 0.006 * sin(th * 13.0)
	var rim := []
	cloth(ALL, func(p: Vector3, c: int) -> Dictionary:
		var d := p - at
		if d.dot(B) < 0.0:
			return {}
		var u := d.dot(left())
		var r := Vector2(u, d.y * 0.92).length()
		var rr: float = R.call(u, d.y)
		if r < rr:
			return {"open": true}
		if r < rr + 0.012:
			rim.append(p)
		if r < rr + 0.035:
			return {"char": 1.0}
		return {"char": 0.55 * (1.0 - (r - rr - 0.035) / 0.10) * (0.6 + 0.6 * h(c))} if r < rr + 0.13 else {})
	# His drawers: stout linen, a darned patch, and a button.
	for i in range(-12, 13):
		for j in range(-12, 13):
			var u := i * 0.0135
			var v := j * 0.0135
			if Vector2(u, v * 0.92).length() > float(R.call(u, v)) + 0.01:
				continue
			var bulge := 0.07 * cos(u * 7.5) * cos(v * 5.0) - 0.022 * exp(-u * u / 0.0006) * (1.0 if v < 0.05 else 0.3)
			var pat := absf(u + 0.07) < 0.045 and absf(v - 0.01) < 0.05
			var seam := pat and (absf(absf(u + 0.07) - 0.045) < 0.009 or absf(absf(v - 0.01) - 0.05) < 0.009)
			var col := Color(0.90, 0.85, 0.74)
			if pat:
				col = Color(0.93, 0.89, 0.8) if seam and (i + j) % 2 == 0 else Color(0.70, 0.30, 0.25)
			elif (i + 30) % 6 == 0:
				col = Color(0.62, 0.68, 0.76)
			bit(at + left() * u + UP * v + B * (0.115 + bulge), Vector3(0.0137, 0.0137, 0.05), col.darkened(0.08 * h(i, j)), Basis(left(), UP, left().cross(UP)))
	for k in rim.size():
		if h(k, 2) > 0.62:
			bit((rim[k] as Vector3) + B * 0.008, 0.008 + 0.006 * h(k), Color(1.0, 0.42 + 0.25 * h(k, 7), 0.10), Basis(), true)
	for k in 7:
		var a := -0.3 + k * 0.62
		var p := at + left() * cos(a) * 0.17 + UP * sin(a) * 0.17 + B * 0.11
		for q in 5:
			bit(p + UP * (0.02 + 0.026 * q) + left() * 0.008 * sin(q * 1.7 + k), Vector3.ONE * (0.032 - 0.0055 * q) * (0.8 + 0.5 * h(k, 3)), Color(1.0, 0.45 + 0.11 * q, 0.08 + 0.07 * q), Basis(UP, 0.5 * q), true)
	smoke(at + B * 0.20 + left() * 0.05 + UP * 0.13, 9, 0.026, Color(0.42, 0.41, 0.43), (UP + B * 0.35).normalized())


## A plant pot has his wand hand, and the wand has found the hole in its bottom.
func _stand_pot() -> void:
	pose.to = {"R": Vector3(-0.34, 0.14, 0.44), "L": Vector3(0.28, -0.26, 0.26)}
	pose.see = Vector3(-0.55, -0.10, 0.9)
	await stand(null, -PI * 0.5)


func _paint_pot() -> void:
	face("wide", "wry", Vector2(-1, -1))
	var fo: VoxelPart = f.by_name["forearmR"]
	var hand := f.hand_world("R")
	var along := (hand - fo.global_position).normalized()
	var turn := Basis(along.cross(front()).normalized(), -along, Vector3.ZERO)
	turn.z = turn.x.cross(turn.y)
	# (His hand went in at the top: the pot's mouth is at his sleeve.)
	piece("pots", "pot2", hand + along * 0.05, turn, 1.15)
	litter(feet() + front() * 0.3 - left() * 0.3, 30, 0.5, Color(0.28, 0.19, 0.13), 0.05)
	litter(feet() + front() * 0.2 + left() * 0.1, 12, 0.7, Color(0.70, 0.38, 0.26), 0.09)


## The bell's rim came down on it.
func _stand_hand() -> void:
	pose.to = {"L": Vector3(0.50, 0.30, 0.32), "R": Vector3(-0.26, -0.20, 0.24)}
	pose.see = Vector3(0.50, -0.02, 0.9)
	var man := Growing.hand(w, "L", 3.4, {"by": self})
	print("DRAW hand ", man, " ", Growing.why if man == null else "")
	await stand(null, -PI * 0.5, 260)


func _paint_hand() -> void:
	face("wide", "o", Vector2(1, 0), "worried", "scholar")
	for mi: Node in f.by_name["forearmL"].find_children("*", "VisualInstance3D", true, false):
		if "Large" in str(mi.get_path()):
			var red := StandardMaterial3D.new()      # (it throbs: red over its own skin)
			red.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			red.albedo_color = Color(0.95, 0.10, 0.08, 0.42)
			(mi as GeometryInstance3D).material_overlay = red


## Head first into the pumpkins.
func _stand_pumpkin() -> void:
	pose.to = {"L": Vector3(0.22, 0.34, 0.20), "R": Vector3(-0.34, -0.20, 0.26)}
	pose.see = Vector3(0.05, 0.02, 1.0)
	await stand(null, -PI * 0.5)


func _paint_pumpkin() -> void:
	face("wide", "wave", Vector2(0, -1), "worried")
	var he := f.head
	var c0 := he.global_transform * Vector3(0, he.half_ext.y * 0.12, 0.0)
	var fr := Transform3D(he.global_basis.orthonormalized(), c0)
	cells(fr, Vector3(0.30, 0.24, 0.30), 0.0135, func(p: Vector3) -> Variant:
		var a := atan2(p.x, p.z)
		var rib := 0.014 * absf(sin(a * 5.0))
		var r := Vector3(p.x, p.y * 1.22, p.z).length()
		var R := 0.232 + rib
		if r > R or r < R - 0.032 or p.y < -0.155:
			return null
		if p.z > 0.0:       # the hole his face looks out of
			var q := Vector2(p.x, p.y + 0.012)
			if q.length() < 0.128 + 0.016 * sin(atan2(q.y, q.x) * 9.0):
				return null
		if r < R - 0.014:
			return Color(0.96, 0.74, 0.36)
		return Color(0.86, 0.42, 0.10).darkened(0.35 * (1.0 - clampf(rib / 0.010, 0.0, 1.0))))
	hat(func(_u: float, p: Vector3) -> Variant:
		return Transform3D(Basis(Vector3.BACK, -0.16), Basis(Vector3.BACK, -0.16) * p + Vector3(0.0, 0.075, -0.01)))
