extends "res://tests/duel_a_kit.gd"
## No mode plays a recording by itself (Guy, 30 Dec: "take the replay down and leave the end pages"). Every kind of match
## is run as a player's own window runs it (opts.headless false): after a round is decided nobody's body is held or put
## back, nobody's eyes but a player's own are the camera, and nothing opens. The page at the match's end shows its
## recording only to a player who asks. The wait before the next round leaves the end of round its whole time.
const Kit := preload("res://tests/duel_c_kit.gd")
const View := preload("res://scripts/duel/replay_view.gd")
const MODES := {
	"a duel at home": {"full_replay": true},
	"a duel with a bot": {"mode": "bot", "foe": "bot", "full_replay": true},
	"a party for two": {"party": true, "arena": "lake", "full_replay": true},
	"the School Lab": {"mode": "bot", "foe": "bot", "party": true, "school_lab": true, "probe": true},
	"a networked duel, the host": {"mode": "net", "full_replay": true},
	"a networked party, the host": {"mode": "net", "party": true, "full_replay": true},
	"a networked duel, the guest": {"mode": "net", "replica": true, "local_slot": 1, "full_replay": true},
	"ranked": {"mode": "net", "ranked": true},
	"ranked, the server": {"mode": "net", "ranked": true, "dedicated": true},
	"the cup": {"mode": "net", "cup": true},
	"the rector's exam": {"mode": "bot", "foe": "bot", "rector": true, "arena": "library"},
	"a chapter's duel": {"mode": "bot", "foe": "bot", "arena": "library", "full_replay": false},
	"a party of four with bots": {"mode": "bot", "foe": "bot", "party": true, "training": true, "players": 4, "arena": "lake"},
	"a team match, the server": {"mode": "net", "teams": true, "party": true, "players": 4, "dedicated": true, "arena": "lake"},
}


func _start(o: Dictionary) -> DuelMatch:
	return Kit.start(self, {"headless": false, "drive_time_scale": false, "round_s": 60.0, "final_test_at_s": 50.0, "between_s": 1.0}.merged(o, true))


func _fight(m: DuelMatch) -> void:
	if m.opts.get("replica", false):
		m._fight()
		return
	var desk := m.court.get_node_or_null("SchoolPicker")
	if desk != null:     # (the lab opens on its page of schools: the player closes it)
		await get_tree().process_frame
		await get_tree().process_frame
		desk.close()
	for ci: CasterInput in m.inputs:
		ci.press(ci.wand_hand())
		ci.unpress(ci.wand_hand())
	t.check(await Kit.wait_phase(self, m, "fight", 400), "the fight is on")


func _held(m: DuelMatch) -> Dictionary:
	var out := {}
	for w: Wizard in m.court.wizards:
		for p: VoxelPart in w.f.parts:
			if is_instance_valid(p) and p.freeze:
				out[p] = true
	return out


## What gives a playback away, "" while there is none.
func _played(m: DuelMatch, held: Dictionary, trunks: Array) -> String:
	var cam := get_viewport().get_camera_3d()
	if cam != null and not cam is MagisterCam:
		return "a camera that is nobody's eyes: " + str(cam.name)
	if m.has_node("DuelReview"):
		return "a recording opened"
	for p: VoxelPart in _held(m):
		if not held.has(p):
			return "a body is held: " + p.part_name
	for s in trunks.size():
		var body := m.wizard(s).f.torso
		if is_instance_valid(body):
			if body.global_position.distance_to(trunks[s]) > 0.35:
				return "a body was put somewhere else"
			trunks[s] = body.global_position
	return ""


func test_no_mode_plays_a_round_back() -> void:
	for title: String in MODES:
		var m := _start(MODES[title])
		await _fight(m)
		await Kit.steps(self, 60)
		var n: int = m.court.wizards.size()
		var held := _held(m)
		var trunks := range(n).map(func(s: int) -> Vector3: return m.wizard(s).f.torso.global_position)
		if m.opts.get("replica", false):
			# (as DuelPair tells a guest: the verdict, then the poses of the bodies as they are)
			m.last = {"round": 1, "winner_slot": 0, "loser_slot": 1, "cause": "heart", "score": [1, 0]}
			m.rounds.append(m.last)
			m._stop_casting()
			m._set_phase("over")
			m.round_ended.emit(m.last)
		else:
			var half := n >> 1
			for s in range(half if m.opts.teams else 1, n):
				m.wizard(s).f.die("heart")
		if not t.check(await Kit.wait_phase(self, m, "over", 30), "%s: the round is over" % title):
			await Kit.close(self, m)
			continue
		var seen := ""
		var steps := 0
		while m.phase == "over" and not m._building and steps < 170 and seen == "":
			seen = _played(m, held, trunks)
			steps += 1
			await get_tree().physics_frame
		t.check(seen == "", "%s: nothing plays by itself (%s)" % [title, seen])
		t.check(steps > 60, "%s: watched past the slow beat (%d steps)" % [title, steps])
		await Kit.close(self, m)


func test_the_end_page_waits_for_the_player() -> void:
	var m := _start({"full_replay": true, "round_s": 0.6, "final_test_at_s": 0.5, "max_rounds": 1})
	await _fight(m)
	t.check(await Kit.wait_phase(self, m, "match_over", 300), "the match is over")
	t.check(m.show_review(Callable()), "its page opens, with a recording")
	var view: View = m.get_node("DuelReview/Review")
	for i in 240:
		await get_tree().process_frame
		if view.reviewing or view.stage.playing or view.stage.clock != 0.0:
			break
	t.check(not view.reviewing and not view.stage.playing and view.stage.clock == 0.0, "the page stands still by itself")
	t.check(view._hit.has("play") or DisplayServer.get_name() == "headless", "and offers its button")
	view._act("play")
	for i in 12:
		await get_tree().process_frame
	t.check(view.reviewing and view.stage.playing and view.stage.clock > 0.0, "only the player's own click plays it")
	view._act("back")
	await Kit.close(self, m)


## The clock of the wait, the verdict's line and the win or lose cue: the same step offline and over the network (there the
## host's phase leads and the guest only follows).
func test_the_wait_leaves_the_end_of_round_whole() -> void:
	var beat := Tuning.f("duel.round_end_slowmo_s")
	var wait := beat + Tuning.f("duel.between_rounds_s")
	var cue := 0.0
	for map: String in ["courtyard", "library"]:
		for part: String in ["win", "lose"]:
			cue = maxf(cue, OrdanScore.track(map + "_" + part + "_own").get_length())
	t.check(cue > 1.0 and Tuning.f("music.sting_delay_s") + cue <= wait, "the whole cue is heard (%.2f of %.2f s)" % [Tuning.f("music.sting_delay_s") + cue, wait])
	var slow := beat * (1.0 - Tuning.f("duel.round_end_slowmo_scale"))
	t.check(Tuning.f("hud.verdict_s") + slow <= wait, "the whole verdict is read")
	for o: Dictionary in [{}, {"mode": "net"}, {"mode": "net", "ranked": true, "dedicated": true}]:
		var m := _start(o.merged({"round_s": 0.6, "final_test_at_s": 0.5}))
		m.opts.erase("between_s")
		await _fight(m)
		t.check(await Kit.wait_phase(self, m, "over", 200), "time")
		var hud := m.court.hud
		var line := 0
		var n := 0
		while m.phase == "over" and not m._building and n < 1400:
			await get_tree().physics_frame
			n += 1
			if hud != null and is_instance_valid(hud) and hud.caption_text() != "":
				line += 1
		t.check(absi(n - roundi(wait * 120.0)) <= 1, "%s: the next round is built %.2f s after the verdict" % [str(o), n / 120.0])
		t.check(hud == null or line >= int(Tuning.f("hud.verdict_s") * 120.0) - 2, "%s: the line stood %.2f s" % [str(o), line / 120.0])
		await Kit.close(self, m)


## Nothing in Ordan can start one: the recorder has no player, only the page's own controls run the film, and the old arena's
## kill cam is built for nobody.
func test_nothing_else_can_start_one() -> void:
	var tape := DuelReplay.new()
	t.check(not tape.has_method("play"), "the recorder only records")
	tape.free()
	var starts := {}
	var stack := ["res://scripts"]
	while not stack.is_empty():
		var dir: String = stack.pop_back()
		for d in DirAccess.get_directories_at(dir):
			stack.append(dir + "/" + d)
		for f in DirAccess.get_files_at(dir):
			if not f.ends_with(".gd"):
				continue
			var text := FileAccess.get_file_as_string(dir + "/" + f)
			for word: String in ["KillCam.new(", "replay.play(", "stage.playing = true", "replay_view.gd\").open(", "Match.new()"]:
				if text.replace("DuelMatch.new()", "").contains(word):
					starts[word] = starts.get(word, []) + [f]
	t.eq(starts, {"KillCam.new(": ["match.gd"], "Match.new()": ["match.gd"], "stage.playing = true": ["replay_view.gd"], "replay_view.gd\").open(": ["duel_match.gd"]},
		"who can start a recording")
