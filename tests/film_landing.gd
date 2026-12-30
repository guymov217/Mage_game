extends "res://tests/duel_a_kit.gd"
## Three knockouts through the player's own eyes, live (main.gd -- --probe film_landing; not in the gate). SHOT=wall|gust|me,
## WAIT=0: the round as it was cut, WAIT=1: as it is now (scripts/duel/landing_beat.gd). Both runs are the same fight. The
## spells are drawn through the recognizer; the blow that lands is the loser's last. It quits at the cut itself:
## nothing after the live picture is in the film.
const Kit := preload("res://tests/duel_c_kit.gd")
const SHOTS := {
	"wall": {"by": 0, "sym": "C", "me": Vector3(5.3, 0, -6.9), "him": Vector3(8.0, 0, -4.9)},
	"gust": {"by": 0, "sym": "spiral", "me": Vector3(2.0, 0, 3.4), "him": Vector3(1.0, 0, -0.6)},
	"me": {"by": 1, "sym": "C", "me": Vector3(1.0, 0, -3.0), "him": Vector3(2.2, 0, -7.4)}}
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
	var shot: Dictionary = SHOTS[OS.get_environment("SHOT")]
	var wait := OS.get_environment("WAIT") != "0"
	m = DuelMatch.start(self, {"seed": 5, "party": true, "mode": "bot", "foe": "dummy", "headless": false, "land_wait": wait, "probe": true, "first_matches": false})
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
	await _cast(by, stroke(shot.sym, "bolt", 0.25, 0.3))
	print("FILM charge ", m.casters[by].charge != null)
	await Kit.steps(self, 20)
	_face(by, loser.torso.global_position)
	get_viewport().disable_3d = false
	print("FILM from %d" % Engine.get_frames_drawn())
	await Kit.steps(self, 50)
	loser.hit_taken.connect(func(_f: Fighter, _res: Dictionary) -> void: loser.die("heart"), CONNECT_ONE_SHOT)
	_face(by, loser.torso.global_position)
	var ci: CasterInput = m.inputs[by]
	ci.press(ci.wand_hand())
	ci.unpress(ci.wand_hand())
	var n := 0
	while m.phase != "over" and n < 240:
		await get_tree().physics_frame
		n += 1
	print("FILM over frame %d after %d steps, %s" % [Engine.get_frames_drawn(), n, m.last])
	if m.phase != "over":
		get_tree().quit()
		return
	while not (m._beat_over and not m._slowmo):
		await get_tree().physics_frame
	print("FILM cut frame %d %s %s walls %d" % [Engine.get_frames_drawn(), JSON.stringify(m.beat.falls[1 - by]), "on the floor" if load("res://scripts/duel/landing_beat.gd").on_floor(loser) else "in the air", m.beat.slams.size()])
	get_tree().quit()
