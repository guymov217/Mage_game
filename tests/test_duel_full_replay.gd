extends "res://tests/duel_a_kit.gd"
## Full-duel archive, independent of the short rolling defeat camera.
## The suite runs with ordinary headless courts. No GUI or server needed.
const Kit := preload("res://tests/duel_c_kit.gd")
const Archive := preload("res://scripts/duel/replay_archive.gd")
const Stage := preload("res://scripts/duel/replay_stage.gd")
const View := preload("res://scripts/duel/replay_view.gd")


func test_every_round_survives_rebuilding_the_court() -> void:
	var m := Kit.start(self, {"full_replay": true, "round_s": 0.5, "final_test_at_s": 0.4})
	var a: Archive = m.archive
	for i in 3:
		t.check(await Kit.fight(self, m), "bow for round %d" % (i+1))
		t.check(await Kit.wait_phase(self, m, "over", 180), "short round ends")
		t.eq(a.reels.size(), i+1, "a distinct reel per bout")
		var reel: Dictionary = a.reels[i]
		var samples: Array = reel.frames
		t.check(samples.size() >= 15 and samples.size() <= 16, "30 Hz for half a second, including the opening pose")
		t.check(float(samples[0].t) == 0.0 and Archive.duration(reel) >= 0.46, "both ends survive")
		var last: Dictionary = m.replay.tape[-1]
		for s in 2:
			var k: int = reel.torso[s]
			var live: Transform3D = last.bodies[s][k]
			var read := Archive.unpack(samples[-1].pose, s * int(reel.stride) + k)
			t.check(read.is_equal_approx(live), "slot %d has its actual torso pose" % s)
			var eye := Archive.unpack(samples[-1].pose, (s+1) * int(reel.stride) - Archive.EXTRA)
			t.check(eye.is_equal_approx(last.cams[s]), "slot %d has its actual camera" % s)
	t.check(await Kit.wait_phase(self, m, "match_over", 180), "three rounds resolved")
	t.check(a.complete(3) and not a.complete(2), "all and only the finished rounds are reviewable")
	t.check(not m.show_review(Callable()), "headless never opens a screen, even when explicitly recording")
	await Kit.close(self, m)
	t.check(a.complete(3) and a.reels[0].frames.size() >= 15, "pure samples outlive every court")


func test_a_real_cast_and_both_strokes_outlive_the_killcam() -> void:
	var m := Kit.start(self, {"full_replay": true, "round_s": 12.0, "final_test_at_s": 10.0})
	m.court.caster.frame_clock = true
	t.check(await Kit.fight(self, m), "both bow")
	await Kit.steps(self, 36)
	var other: CasterInput = m.inputs[1]
	other.press(other.wand_hand())
	for i in 16:
		other.look(Vector2(10, -4))
		await get_tree().physics_frame
	other.cancel()
	await draw(m.court, stroke("M", "bolt", 0.23, 0.25, 2))
	t.check(m.court.casting.fire({"point": Vector3(0, 8, 4)}), "a committed fire bolt")
	await Kit.steps(self, int((Tuning.f("duel.replay_s") + 0.35) * Engine.physics_ticks_per_second))
	var reel: Dictionary = m.archive.reels[0]
	for s in 2:
		var seen := false
		for frame: Dictionary in reel.frames:
			var line: Dictionary = frame.traces[s]
			if not line.is_empty():
				seen = line.pts.size() >= 2 and line.pts.size() <= Archive.MAX_POINTS
				break
		t.check(seen, "slot %d left a visible world trace" % s)
	t.check(reel.casts[1].is_empty(), "cancelling is not a spell")
	if t.check(reel.casts[0].size() == 1, "a successful release gives exactly one label"):
		var ev: Dictionary = reel.casts[0][0]
		t.eq(ev.title, m.court.casting.last_event.name_local, "the original localized title")
		t.check(ev.glyph.size() > 2 and ev.glyph.size() <= 64, "readable bounded glyph")
		t.check(float(m.replay.tape[0].t) > float(ev.t), "the release already left the short replay")
		t.eq(Archive.spell_at(reel, 0, ev.t, false), ev, "it can still be studied in the archive")
	t.check(m.replay.tape_s() <= Tuning.f("duel.replay_s") + 0.001, "the killcam remains short")
	await Kit.close(self, m)


func test_transport_interpolation_seeking_and_end_of_match() -> void:
	var reel := {"frames": [], "casts": [[], []]}
	for i in 3:
		var packed := PackedFloat32Array()
		packed.resize(7)
		Archive._put(packed, 0, Transform3D(Basis(Vector3.UP, float(i)), Vector3.RIGHT * i))
		reel.frames.append({"pose": packed, "t": float(i)})
	var p := Stage.new()
	p.reels = [reel, reel]
	p.choose_round(0)
	p.advance(1.0)
	t.eq(p.clock, 0.0, "paused")
	p.toggle()
	p.speed = 1
	p.advance(1.0)
	var middle := Archive.pose(p.pair, 0)
	t.check(middle.origin.is_equal_approx(Vector3.RIGHT * 0.5), "half speed interpolates position")
	t.check(middle.basis.is_equal_approx(Basis(Vector3.UP, 0.5)), "rotation follows the short arc")
	p.seek(-10.0)
	t.eq(p.clock, 0.0, "rewind clamps")
	p.speed = 3
	p.advance(1.125)
	t.check(p.index == 1 and is_equal_approx(p.clock, 0.25), "continuous playback carries exact overshoot")
	p.advance(30.0)
	t.check(not p.playing and p.clock == 2.0 and p.index == 1, "hold the last image")
	p.toggle()
	t.check(p.playing and p.clock == 0.0 and p.index == 0, "play restarts after the final round")
	p.seek(1.75)
	p.seek(0.25)
	t.check(is_equal_approx(Archive.pose(p.pair, 0).origin.x, 0.25), "backward seek does not inherit future poses")


func test_packed_budget_and_overflow_fail_closed() -> void:
	var per_frame := 2 * (Archive.MAX_PARTS + Archive.EXTRA) * 7 * 4 + 2 * Archive.MAX_POINTS * 12 \
			+ Archive.MAX_SHOTS * Archive.SHOT_SIZE * 4
	var per_event := Archive.MAX_NAME * 4 + Archive.MAX_POINTS * 8
	var total := Archive.MAX_FRAMES * per_frame + 2 * Archive.MAX_ROUNDS * Archive.MAX_EVENTS * per_event
	t.check(total < 30 * 1024 * 1024, "bounded packed poses, strokes, labels and projectiles (%d bytes)" % total)
	t.check(Archive.MAX_FRAMES >= 3 * (90 * 30 + 1), "the longest standard duel fits including initial poses")
	var m := Kit.start(self, {"full_replay": true})
	await Kit.fight(self, m)
	var a: Archive = m.archive
	var long_line := PackedVector2Array()
	long_line.resize(300)
	for i in Archive.MAX_EVENTS + 2:
		a.add_spell(1, i / 30.0, "A".repeat(200), Color.WHITE, long_line)
	var entries: Array = a.reels[0].casts[1]
	t.eq(entries.size(), Archive.MAX_EVENTS, "event cap per player")
	t.check(entries[0].title.length() == Archive.MAX_NAME and entries[0].glyph.size() == Archive.MAX_POINTS, "per-event caps")
	t.check(Archive.spell_at(a.reels[0], 0, 0, true).is_empty(), "another player's release never labels this stroke")
	# Exercise the boundary without allocating an entire padded duel.
	a.frames = Archive.MAX_FRAMES - 1
	m.replay.record(1.0)
	t.check(a.frames == Archive.MAX_FRAMES and not a.exhausted, "last legal sample")
	m.replay.record(1.1)
	t.check(a.exhausted and a.frames == 0 and a.reels.is_empty() and not a.complete(1), "never offer a truncated match")
	t.check(not m.replay.tape.is_empty(), "overflow does not affect the ordinary replay")
	await Kit.close(self, m)


func test_review_moves_rendering_only_and_back_returns_to_score() -> void:
	var m := Kit.start(self, {"full_replay": true, "max_rounds": 1, "round_s": 0.5, "final_test_at_s": 0.4})
	await Kit.fight(self, m)
	t.check(await Kit.wait_phase(self, m, "match_over", 300), "the review is local and terminal")
	var before := m.wizard(0).f.torso.global_transform
	var score := m.score.duplicate()
	var mode := m.court.process_mode
	var count := [0]
	# Open explicitly to exercise the controller headless. Production
	# show_review() deliberately skips all headless clients.
	var view: View = View.open(m, func() -> void: count[0] += 1)
	view._act("play")
	view._act("cam1")
	view._act("skip")
	view._act("cam0")
	view._act("home")
	t.check(view.reviewing and view.stage.clock == 0.0 and view.stage.camera == 0, "controls reach each camera and both ends")
	view._act("back")
	t.check(not view.reviewing and count[0] == 0, "back returns to results and keeps the player here")
	t.eq(m.score, score, "no score changes")
	t.check(m.wizard(0).f.torso.global_transform.is_equal_approx(before), "no physics rewrites")
	view._act("enter")
	await get_tree().process_frame
	await get_tree().process_frame
	t.check(count[0] == 1 and m.court.process_mode == mode, "continue restores the stage and exits once")
	await Kit.close(self, m)


func test_no_archive_without_an_opt_in_or_on_servers() -> void:
	for options: Dictionary in [{}, {"full_replay": true, "probe": true}, {"full_replay": true, "mode": "net", "dedicated": true}]:
		var m := Kit.start(self, options)
		t.check(m.archive == null, "no archive for %s" % str(options))
		await Kit.close(self, m)
