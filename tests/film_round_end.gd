extends "res://tests/duel_a_kit.gd"
## The end of a round and the start of the next, as a player sees it (main.gd -- --probe film_round_end; not in the gate).
## A two-seat duel, the game's own bots in both seats, his own camera and HUD, nothing staged. SEED; FROM: the second of the
## first round from which the picture is drawn (the first run finds it: nothing is drawn, the log says when he fell);
## AFTER: seconds of the second round. STILLS: a folder for the pages (round end, match end). ROUNDS=1: to the match's end.
var m: DuelMatch
var hands: Node
var stills := OS.get_environment("STILLS")


func _ready() -> void:
	t = self
	get_viewport().scaling_3d_scale = float(OS.get_environment("SCALE3D")) if OS.get_environment("SCALE3D") != "" else 0.6
	get_viewport().disable_3d = true
	_run.call_deferred()


func check(ok: bool, _what := "") -> bool:
	return ok


func _seats(_p := "", _r := 0) -> void:
	if m.phase == "bow":
		hands = DuelBot.drive(m.court, m.casters[0], 4, DuelMatch.round_seed(int(OS.get_environment("SEED")), m.round_i) + 9, {})
		m.inputs[0].human = false
	elif m.phase == "over" and is_instance_valid(hands):
		hands.process_mode = Node.PROCESS_MODE_DISABLED     # (his mouse lies still: the picture is the game's own)


func _still(nm: String) -> void:
	if stills != "":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [stills, nm])


func _run() -> void:
	var one := OS.get_environment("ROUNDS") == "1"
	var from := float(OS.get_environment("FROM")) if OS.get_environment("FROM") != "" else INF
	var o := {"seed": int(OS.get_environment("SEED")), "mode": "bot", "party": true, "foe": "bot", "bot_tier": 2, "headless": false, "full_replay": true, "first_matches": false}
	if one:
		o.max_rounds = 1
	m = DuelMatch.start(self, o)
	m.match_ended.connect(m.review_standalone, CONNECT_ONE_SHOT)
	_seats()
	m.phase_changed.connect(_seats)
	while m.phase not in ["over", "match_over"]:
		await get_tree().physics_frame
		if m.phase != "bow" and m.clock >= from and get_viewport().disable_3d:
			get_viewport().disable_3d = false
			print("FILM from frame %d" % Engine.get_frames_drawn())
	get_viewport().disable_3d = from == INF
	print("FILM over frame %d, clock %.2f, %s" % [Engine.get_frames_drawn(), m.clock, m.last])
	if from == INF:
		get_tree().quit()
		return
	var t0 := Engine.get_frames_drawn()
	if one:
		while Engine.get_frames_drawn() < t0 + 36:
			await get_tree().process_frame
		await _still("match_end_word")
		while not m.has_node("DuelReview"):
			await get_tree().process_frame
		for i in 24:
			await get_tree().process_frame
		await _still("match_end_page")
		print("FILM page, playing ", m.get_node("DuelReview/Review").stage.playing)
		get_tree().quit()
		return
	while Engine.get_frames_drawn() < t0 + 48:
		await get_tree().process_frame
	await _still("round_end_page")
	while m.round_i == 1 or m._building or m.phase == "bow":
		await get_tree().process_frame
	print("FILM round 2 fights, frame %d" % Engine.get_frames_drawn())
	while m.clock < float(OS.get_environment("AFTER")):
		await get_tree().process_frame
	print("FILM end frame %d" % Engine.get_frames_drawn())
	get_tree().quit()
