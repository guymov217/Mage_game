extends RefCounted
## Keep the terminal arena as a backdrop, including its final damage.
## Only draw meshes change pose. No writes to physics transforms,
## spell execution, network state, score, the save or Engine.time_scale.
const Archive := preload("res://scripts/duel/replay_archive.gd")
const SPEEDS := [0.25, 0.5, 1.0, 2.0]
const WIDE := 2

var reels: Array = []
var index := 0
var clock := 0.0
var speed := 2
var camera := WIDE
var playing := false
var pair := {}

var eye: Camera3D
var _duel: DuelMatch
var _old_camera: Camera3D
var _previous_mode := Node.PROCESS_MODE_INHERIT
var _hidden: Array[Node] = []
var _stored: Array = []


func attach(m: DuelMatch) -> void:
	_duel = m
	reels = m.archive.reels
	_old_camera = m.get_viewport().get_camera_3d()
	_previous_mode = m.court.process_mode
	m.court.process_mode = Node.PROCESS_MODE_DISABLED
	for layer: CanvasLayer in m.court.find_children("*", "CanvasLayer", true, false):
		if layer.visible:
			_hidden.append(layer)
			layer.hide()
	_hide(m.court.get_node_or_null("VfxDirector") as Node3D)
	for s in 2:
		var w := m.wizard(s)
		_hide(w._tip_light)
		_hide(w._tip_orb)
		var ci: CasterInput = m.inputs[s]
		_hide(ci.trace)
		_hide(ci.last_trace)
		for n in [w._wand_draw, w.hat.mi if is_instance_valid(w.hat) else null]:
			if is_instance_valid(n):
				_stored.append([n, n.global_transform, n.visible])
	eye = Camera3D.new()
	eye.name = "ReviewCamera"
	eye.near = Tuning.f("camera.near_m")
	eye.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	m.add_child(eye)
	eye.current = true
	seek(0.0)


func _hide(n: Variant) -> void:
	if is_instance_valid(n) and n.visible:
		_hidden.append(n)
		n.hide()


func restore() -> void:
	if not is_instance_valid(_duel) or not is_instance_valid(_duel.court):
		return
	for s in 2:
		var book := DuelMatch.Book.of(_duel.wizard(s))
		if book != null and is_instance_valid(book.volume):
			book.volume.replay(false)
		for p: VoxelPart in _duel.wizard(s).f.parts:
			if is_instance_valid(p) and p.is_inside_tree():
				p._draw_at(p.global_transform)
	for item: Array in _stored:
		if is_instance_valid(item[0]):
			item[0].global_transform = item[1]
			item[0].visible = item[2]
	for n in _hidden:
		if is_instance_valid(n):
			n.call("show")
	_duel.court.process_mode = _previous_mode
	if is_instance_valid(_old_camera):
		_old_camera.current = true
	if is_instance_valid(eye):
		eye.queue_free()
	_stored.clear()
	_hidden.clear()


func reel() -> Dictionary:
	return reels[index]


func length_s() -> float:
	return Archive.duration(reel())


func seek(seconds: float) -> void:
	clock = clampf(seconds, 0.0, length_s())
	pair = Archive.at(reel(), clock)
	if is_instance_valid(eye):
		_paint()


func choose_round(i: int) -> void:
	index = clampi(i, 0, reels.size() - 1)
	seek(0.0)


func toggle() -> void:
	if not playing and clock >= length_s():
		choose_round((index + 1) % reels.size())
	playing = not playing


func advance(dt: float) -> void:
	if not playing:
		return
	var dest := clock + dt * float(SPEEDS[speed])
	while dest >= length_s() and index + 1 < reels.size():
		dest -= length_s()
		index += 1
	if dest >= length_s():
		playing = false
	seek(dest)


func torso(s: int) -> Vector3:
	return Archive.pose(pair, s * int(reel().stride) + int(reel().torso[s])).origin


func _paint_book(s: int, on: bool, base: int, stride: int) -> void:
	var w := _duel.wizard(s)
	var book := DuelMatch.Book.of(w)
	if book == null or (not on and not is_instance_valid(book.volume)):
		return
	var wand := Archive.pose(pair, base + stride - 2).origin
	var at := {}
	for side: String in ["L", "R"]:
		var i: int = w.f.parts.find(w.f.arm[side].fore)
		at[side] = Archive.pose(pair, base + i) * w.f.hand_point if i >= 0 and i < stride - Archive.EXTRA else Vector3.INF
	var free := "L" if (at.R as Vector3).distance_to(wand) < (at.L as Vector3).distance_to(wand) else "R"
	var trunk := Archive.pose(pair, base + int(reel().torso[s]))
	book._body().replay(on and (at[free] as Vector3).is_finite(), at[free], trunk.basis.z.slide(Vector3.UP).normalized(), free)


func _paint() -> void:
	var stride: int = reel().stride
	var flags: int = pair.a.flags
	for s in 2:
		var w := _duel.wizard(s)
		var base := s * stride
		for i in mini(w.f.parts.size(), stride - Archive.EXTRA):
			var p: VoxelPart = w.f.parts[i]
			if not is_instance_valid(p) or not p.is_inside_tree():
				continue
			# VoxelPart puts the visual model on top-level meshes. Undo
			# the last live joint correction before posing those meshes.
			var x := Archive.pose(pair, base + i)
			x.origin -= p.draw_shift
			p._draw_at(p.draw_turn.affine_inverse() * x)
		var accessories := [w._wand_draw, w.hat.mi if is_instance_valid(w.hat) else null]
		for j in 2:
			var n: Variant = accessories[j]
			if is_instance_valid(n):
				n.visible = (flags & ((2 << j) << (s * Archive.EXTRA))) != 0
				if n.visible:
					n.global_transform = Archive.pose(pair, base + stride - 2 + j)
		_paint_book(s, (flags & (Archive.BOOK << s)) != 0, base, stride)
	if camera != WIDE and (flags & (1 << (camera * Archive.EXTRA))) != 0:
		eye.fov = Tuning.f("camera.fov_deg")
		eye.cull_mask = _duel.cams[camera].cull_mask
		eye.global_transform = Archive.pose(pair, (camera + 1) * stride - Archive.EXTRA)
		return
	# A broad cross-court view. Keep a stable side even if the two
	# duelists exchange ends. The arena's authored camera sets the angle.
	var a := torso(0)
	var b := torso(1)
	eye.cull_mask = _duel.cams[0].cull_mask & _duel.cams[1].cull_mask
	var focus := (a + b) * 0.5 + Vector3.UP * 0.35
	var distance := a.distance_to(b)
	var offset := Vector3(0.15, 0.65, 1.0)
	if is_instance_valid(_duel.court.cam):
		offset = _duel.court.cam.global_transform.basis.z
	offset.y = maxf(0.6, offset.y)
	var reach := clampf(distance * 0.72 + 3.0, 5.5, 14.5)
	eye.global_position = focus + offset.normalized() * reach
	eye.fov = clampf(rad_to_deg(2.0 * atan((distance * 0.5 + 2.2) / reach)), 52.0, 92.0)
	eye.look_at(focus, Vector3.UP)
