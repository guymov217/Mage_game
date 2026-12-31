extends "res://tests/duel_a_kit.gd"
## Live pictures of the boot grip, the slow hat and the straightened hat, through the thrower's own eyes in the furnished
## courtyard or from beside him (main.gd -- --probe film_boothat; not a gate suite). The spell is drawn through the recognizer and fired at
## the part; nothing is replayed and no camera is anybody's but the player's.
##   SHOT=shinR|torso|head   the same throw by that part, from the same places   |   SHOT=hat SEED=..  he throws, the hat
##   comes down, the man stands and straightens it (WITH=1: the hat stays on his head)
##   LOOK=side: a bystander's eyes at EYE, three steps to the side of him, instead of the thrower's; they turn after him
const Kit := preload("res://tests/duel_c_kit.gd")
const Grip := preload("res://tests/grip_part_kit.gd")
var m: DuelMatch


func _ready() -> void:
	t = self
	get_viewport().scaling_3d_scale = float(_env("SCALE3D", "1.0"))
	get_viewport().disable_3d = true
	_run.call_deferred()


func check(ok: bool, _what := "") -> bool:
	return ok


func _env(k: String, d: String) -> String:
	var v := OS.get_environment(k)
	return v if v != "" else d


func _vec(k: String, d: Vector3) -> Vector3:
	var a := _env(k, "").split_floats(",")
	return Vector3(a[0], 0, a[1]) if a.size() == 2 else d


## Seat `slot`'s eyes on `at`, in one frame or over `s` seconds.
func _face(slot: int, at: Vector3, s := 0.0) -> void:
	var cam: MagisterCam = m.cams[slot]
	var n := maxi(1, int(s * 120.0))
	for i in n:
		var to := at - cam.global_position
		var k := 1.0 / float(n - i)
		cam.yaw = wrapf(cam.yaw + wrapf(atan2(to.x, to.z) - cam.yaw, -PI, PI) * k, -PI, PI)
		cam.pitch += (asin(to.y / to.length()) - cam.pitch) * k
		if s <= 0.0:
			cam.place(0.0)
		else:
			await get_tree().physics_frame
	if s <= 0.0:
		for i in 3:
			var to := at - cam.global_position
			cam.yaw = atan2(to.x, to.z)
			cam.pitch = asin(to.y / to.length())
			cam.place(0.0)


func _cast(slot: int, st: Stroke) -> void:
	var ci: CasterInput = m.inputs[slot]
	ci.frame_clock = true
	ci.press(ci.wand_hand())
	var i := 1
	var n := 0
	while i < st.size() or n / 120.0 < st.released_at:
		n += 1
		while i < st.size() and st.times[i] <= n / 120.0:
			ci.look(st.points[i] - st.points[i - 1])
			i += 1
		await get_tree().physics_frame
	ci.unpress(ci.wand_hand())


var eyes: Camera3D
var looked := Vector3.ZERO
var stepping := false


func _bystander(f: Fighter) -> void:
	for l: Node in get_tree().root.find_children("*", "CanvasLayer", true, false):
		(l as CanvasLayer).visible = false
	eyes = Camera3D.new()
	eyes.fov = float(_env("FOV", "52"))
	m.court.add_child(eyes)
	eyes.global_position = _vec("EYE", Vector3(3.3, 0, -1.9)) + Vector3.UP * 1.55
	looked = f.torso.global_position.lerp(m.wizard(0).f.torso.global_position, 0.18)
	get_tree().physics_frame.connect(func() -> void:
		# (A man looking on has both in his eye: whoever flies and the hat that flew off him.)
		var man := f.torso.global_position + Vector3.UP * 0.15
		var hat := m.wizard(1).hat
		var both := man
		var wide := deg_to_rad(float(_env("FOV", "52")))
		if hat.flown and is_instance_valid(hat.body_):
			var h: Vector3 = hat.body_.global_transform * hat._middle
			var off := (eyes.global_position - h).slide(Vector3.UP)
			if off.length() < 2.6 and not stepping:   # (it comes down at his feet: he makes room)
				eyes.global_position += off.normalized() * minf(2.6 - off.length(), 1.6 / 120.0)
			both = eyes.global_position + ((man - eyes.global_position).normalized() + (h - eyes.global_position).normalized()) * 1.5
			var a := (man - eyes.global_position).angle_to(h - eyes.global_position)
			# (the picture is 16 : 9; upright room is the scarce one)
			var tall := absf(asin((man - eyes.global_position).normalized().y) - asin((h - eyes.global_position).normalized().y))
			wide = clampf(maxf(tall * 1.25 + 0.45, a * 0.7 + 0.4), wide, deg_to_rad(74.0))
		looked = looked.lerp(both, 0.2 if stepping else 0.045)   # (walking up to him he keeps him in his eye)
		eyes.fov = lerpf(eyes.fov, rad_to_deg(wide), 0.03)
		eyes.look_at(looked)
		eyes.make_current())


func _step_up(f: Fighter, near: float) -> Vector3:
	var to := (eyes.global_position - f.torso.global_position).slide(Vector3.UP)
	var hat := m.wizard(1).hat
	stepping = true
	if hat.flown and is_instance_valid(hat.body_):
		# Square to the line between him and his hat, on the side he already stands: both in the picture.
		var line := (hat.body_.global_position - f.torso.global_position).slide(Vector3.UP).normalized()
		var square := line.cross(Vector3.UP) * (1.0 if line.cross(Vector3.UP).dot(to) >= 0.0 else -1.0)
		to = (square + to.normalized() * 0.35).normalized() * maxf(near, to.length())
	var at := f.torso.global_position.slide(Vector3.UP) + to.normalized() * minf(near, to.length()) + Vector3.UP * eyes.global_position.y
	create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS).tween_property(eyes, "global_position", at, 0.9).set_trans(Tween.TRANS_SINE)
	return at


func _run() -> void:
	var shot := _env("SHOT", "shinR")
	for id: String in ["held_part", "slow_hat", "straight_hat"]:
		Grip.gag(id, _env("OFF", "").find(id) < 0)
	Tuning.entry("party.first_s").value = 80.0   # (none of the room's own events in the picture)
	m = DuelMatch.start(self, {"seed": int(_env("SEED", "5")), "party": true, "mode": "bot", "foe": "dummy", "headless": false, "probe": true,
		"first_matches": false, "round_s": 90.0, "final_test_at_s": 89.0, "arena": "courtyard"})
	await Kit.fight(self, m)
	m.inputs[0].human = false
	m.inputs[0].capture_mouse = false
	var me := _vec("ME", Vector3(3.6, 0, -5.8))
	var him := _vec("HIM", Vector3(5.7, 0, -3.7))
	m.wizard(0).f.teleport(me)
	m.wizard(1).f.teleport(him)
	await Kit.steps(self, 80)
	var f: Fighter = m.wizard(1).f
	_face(0, f.torso.global_position)
	_face(1, m.wizard(0).f.torso.global_position)
	await Kit.steps(self, 20)
	var part: VoxelPart = f.by_name[shot if f.by_name.has(shot) else "torso"]
	# He stands turned so that nothing of him is before that part from here.
	var line := m.wizard(0).f.torso.global_position
	for turn: float in ([1.2, 0.8, 1.6, -1.2, -0.8, 0.4, 0.0] if _env("TURN", "") == "" else [float(_env("TURN", "0"))]):
		_face(1, f.torso.global_position + (line - f.torso.global_position).rotated(Vector3.UP, turn))
		await Kit.steps(self, 50)
		var met := Grip.first(f, m.wizard(0).f.hand_world("R"), Grip.aim(part))
		print("FILM turned %.1f the way meets %s" % [turn, Grip._name(met)])
		if met == part:
			break
	_face(0, f.torso.global_position)
	m.casters[0].pool.mana = Tuning.f("mana.max")
	await _cast(0, stroke(_env("SIGN", "C"), "bolt", float(_env("SIZE", "0.45")), 0.3))
	await Kit.steps(self, 10)
	_face(0, f.torso.global_position)
	get_viewport().disable_3d = false
	if _env("LOOK", "me") == "side":
		_bystander(f)
	print("FILM from %d charge %s" % [Engine.get_frames_drawn(), m.casters[0].charge != null])
	await Kit.steps(self, 24)
	await _face(0, Grip.aim(part), 0.25)
	_face(0, Grip.aim(part))
	var ci: CasterInput = m.inputs[0]
	ci.press(ci.wand_hand())
	ci.unpress(ci.wand_hand())
	var knock: Knockback = m.court.knock
	for i in 90:
		await get_tree().physics_frame
		if not knock.grips.is_empty():
			break
	print("FILM bolt met %s" % [m.court.solid.blows])
	print("FILM grip frame %d by %s" % [Engine.get_frames_drawn(), Grip._name(knock.grips[0].get("part")) if not knock.grips.is_empty() else "NONE"])
	# He looks where he wants him to go: over the table.
	var goal := _vec("GOAL", Vector3(7.75, 0, -1.95)) + Vector3.UP * float(_env("GOALY", "1.1"))
	await _face(0, goal, 0.22)
	var n := 0
	while not knock.grips.is_empty() and n < 90:
		await get_tree().physics_frame
		n += 1
	print("FILM thrown frame %d pose %s" % [Engine.get_frames_drawn(), Grip.pose(f)])
	n = 0
	var hat := m.wizard(1).hat
	var said := false
	while n < int(float(_env("MOST", "4.0")) * 120.0):
		await get_tree().physics_frame
		n += 1
		if hat.flown and not said:
			said = true
			print("FILM hat off frame %d" % Engine.get_frames_drawn())
		if f.state == "stand" and n > 40 and _env("STAND", "0") == "1":
			break
	for h: Dictionary in knock.hits:
		print("FILM he met %s J %.0f speed %.1f part %s broken %s" % [h.what, h.J, h.get("speed", 0.0), Grip._name(h.get("part")), h.get("broken", "")])
	print("FILM end frame %d state %s hat %s" % [Engine.get_frames_drawn(), f.state, hat.flown])
	if _env("GESTURE", "0") == "1":
		if eyes != null:   # (the bystander steps up to him, and he looks round)
			await _face(1, _step_up(f, float(_env("NEAR", "2.1"))), 0.7)
		await Kit.steps(self, int(float(_env("WAIT", "0.35")) * 120.0))
		m.inputs[1].hat()
		print("FILM hand frame %d" % Engine.get_frames_drawn())
		await Kit.steps(self, int(float(_env("AFTER", "1.9")) * 120.0))
		print("FILM done frame %d %s" % [Engine.get_frames_drawn(), m.wizard(1).get_node("HatGesture_" + m.wizard(1).name).last])
	get_tree().quit()
