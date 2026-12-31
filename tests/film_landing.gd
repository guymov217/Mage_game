extends "res://tests/duel_a_kit.gd"
## Three knockouts through the player's own eyes, live (main.gd -- --probe film_landing; not in the gate). SHOT=wall,basin,column
## (those alone). Each goes on until the loser has landed and lies still (scripts/duel/landing_beat.gd) and HOLD seconds more:
## the live court under the HUD's end of round, as the game shows it. The frame numbers it prints say where each one is in
## the movie. The spells are drawn through the recognizer; the blow that lands is the loser's last. wall: his foe goes head
## first over the low wall; basin: he is the one, thrown into the fountain; column: he is the one, blown into a column's foot.
const Kit := preload("res://tests/duel_c_kit.gd")
const SHOTS := {
	"wall": {"by": 0, "sym": "C", "late": 5, "me": Vector3(8.2, 0, -0.1), "him": Vector3(5.8, 0, -0.1), "to": Vector3(0.0, 1.2, 0.0)},
	"pool": {"by": 0, "sym": "C", "late": 5, "me": Vector3(1.0, 0, -6.2), "him": Vector3(0.6, 0, -3.9), "to": Vector3(0.0, 4.6, 0.0)},
	"basin": {"by": 1, "sym": "C", "late": 5, "me": Vector3(1.0, 0, -3.0), "him": Vector3(2.2, 0, -7.4)},
	"column": {"by": 1, "sym": "spiral", "end": "burst", "late": 5, "me": Vector3(1.0, 0, -4.6), "him": Vector3(-3.0, 0, -7.0), "at": Vector3(-0.8, 0.05, -0.2)}}
var m: DuelMatch
var cut_at := -1
var last_ := false


func _ready() -> void:
	t = self
	get_viewport().scaling_3d_scale = float(OS.get_environment("SCALE3D")) if OS.get_environment("SCALE3D") != "" else 0.6
	get_viewport().disable_3d = true
	_run.call_deferred()


func check(ok: bool, _what := "") -> bool:
	return ok


func _face(slot: int, at: Vector3) -> void:
	var cam: MagisterCam = m.cams[slot]
	for i in 4:
		var to := at - cam.global_position
		cam.yaw = atan2(to.x, to.z)
		cam.pitch = asin(to.y / to.length())
		cam.place(0.0)


## A flick of the wrist while the grip holds him: the look turns towards `at`, and the throw goes where he looks.
func _flick(slot: int, at: Vector3) -> void:
	var cam: MagisterCam = m.cams[slot]
	var to := at - cam.global_position
	cam.yaw = lerp_angle(cam.yaw, atan2(to.x, to.z), 0.09)
	cam.pitch = lerpf(cam.pitch, asin(to.y / to.length()), 0.09)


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


func _run() -> void:
	for nm: String in (OS.get_environment("SHOT").split(",") if OS.get_environment("SHOT") != "" else SHOTS.keys()):
		await _shot(nm)
		get_viewport().disable_3d = true
		await Kit.close(self, m)
	get_tree().quit()


func _shot(nm: String) -> void:
	print("FILM == ", nm)
	var shot: Dictionary = SHOTS[nm].duplicate()
	if OS.get_environment("POSE") != "":     # (try another place: a dictionary of Vector3s over the shot's own)
		shot.merge(str_to_var(OS.get_environment("POSE")), true)
	m = DuelMatch.start(self, {"seed": 5, "party": true, "mode": "bot", "foe": "dummy", "headless": false, "land_wait": true, "probe": true, "first_matches": false})
	await Kit.fight(self, m)
	m.inputs[0].human = false
	m.inputs[0].capture_mouse = false
	var by: int = shot.by
	m.wizard(0).f.teleport(shot.me)
	m.wizard(1).f.teleport(shot.him)
	await Kit.steps(self, 90)
	var loser: Fighter = m.wizard(1 - by).f
	_face(0, m.wizard(1).f.torso.global_position)
	_face(1, m.wizard(0).f.torso.global_position)
	m.casters[by].pool.mana = Tuning.f("mana.max")
	await _cast(by, stroke(shot.sym, shot.get("end", "bolt"), 0.45, 0.2, -1, {"charge_s": 1.25}))
	if m.casters[by].charge != null:
		print("FILM charge ", m.casters[by].charge.ev.spec.form, " size ", m.casters[by].charge.ev.spec.size_class, " x", m.casters[by].charge.ev.spec.charge)
	await Kit.steps(self, 40)
	_face(by, loser.torso.global_position)
	get_viewport().disable_3d = false
	print("FILM from %d" % Engine.get_frames_drawn())
	await Kit.steps(self, 30)
	if not shot.has("late"):
		loser.hit_taken.connect(func(_f: Fighter, _res: Dictionary) -> void: loser.die("heart"), CONNECT_ONE_SHOT)
	_face(by, Vector3(loser.torso.global_position.x, loser.ground_level, loser.torso.global_position.z) + shot.at if shot.has("at") else loser.torso.global_position)
	var ci: CasterInput = m.inputs[by]
	ci.press(ci.wand_hand())
	ci.unpress(ci.wand_hand())
	var n := 0
	var away := 0
	while m.phase != "over" and n < 240:
		await get_tree().physics_frame
		if shot.has("to") and m.court.knock.grips.any(func(g: Dictionary) -> bool: return is_same(g.f, loser)):
			_flick(by, shot.to)
		if shot.has("late") and m.court.knock.flights.has(loser.get_instance_id()):
			away += 1
			if away == int(shot.late):
				loser.die("heart")
		n += 1
	print("FILM over frame %d after %d steps, %s" % [Engine.get_frames_drawn(), n, m.last])
	if m.phase != "over":
		return
	while not (m._beat_over and not m._slowmo):
		await get_tree().physics_frame
		n += 1
		if n % 12 == 0:
			print("FILM   ", n, " ", snapped(loser.torso.global_position, Vector3.ONE * 0.01), " v ", snapped(loser.torso.linear_velocity, Vector3.ONE * 0.1))
	print("FILM lies frame %d %s %s walls %d" % [Engine.get_frames_drawn(), JSON.stringify(m.beat.falls[1 - by]), "on the floor" if load("res://scripts/duel/landing_beat.gd").on_floor(loser) else "in the air", m.beat.slams.size()])
	for g: Dictionary in m.court.knock.record.slice(-4):
		g.erase("f")
		print("FILM push ", g)
	print("FILM lies at ", loser.torso.global_position, " trunk ", snappedf(loser.torso.global_position.y - loser.ground_level, 0.01), " slams ", m.beat.slams)
	print("FILM eyes ", m.cams[0].global_position, " aside ", m.cams[0]._aside, " clear ", m.cams[0].arm_k)
	var hold := float(OS.get_environment("HOLD")) if OS.get_environment("HOLD") != "" else 1.5
	for i in int(hold * 24.0):
		await get_tree().process_frame
	print("FILM until %d, %.2f of him in sight" % [Engine.get_frames_drawn(), load("res://tests/landing_census.gd").seen(m.cams[0], loser, m.wizard(0).f if loser == m.wizard(1).f else loser)])
