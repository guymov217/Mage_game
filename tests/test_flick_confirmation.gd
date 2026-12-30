extends Node
## The ring describes the actual ending on the wire. No HUD frame may modify
## the pen, shorten the configured threshold or affect the authoritative cast.
const Replay := preload("res://tests/casting/glyph_replay.gd")
var t


func test_changing_wire_samples_cannot_commit_a_stale_ray() -> void:
	# A 500 Hz hand changes the compressed moving samples while the tip
	# settles. Before reconfirmation the player saw Ray, then fired Nova.
	var player := Replay.new(self)
	for cue in [false, true]:
		var options := {"beam_cue": cue}
		player.sample_ring = false
		var direct := player.draw("wave", "crescent", "beam", 1289048655, 1.0, options)
		player.sample_ring = true
		var live := player.draw("wave", "crescent", "beam", 1289048655, 1.0, options)
		t.check(int(live.get("live_frames", 0)) > 8 and live.has("read"), "observed the moving pen before release")
		t.eq(live.get("read"), direct.get("read"), "watching progress cannot change the drawing")
		t.eq(live.get("samples"), direct.get("samples"), "same input at either frame rate")
		if live.has("read"):
			t.eq(float(live.hold) >= 1.0, live.read[2] == "beam", "a Ray cue agrees with the final reading")
	player.close()
	await get_tree().process_frame


func test_the_last_mouse_report_can_change_the_ending() -> void:
	var player := Replay.new(self)
	player.sample_ring = true
	# Actual noisy releases, each of which used to disagree with the ring.
	for trial: Array in [["triangle", "", 3134862416, false], ["star", "triangle", 2609542352, false],
			["claws", "M", 2728746007, false], ["omega", "Z", 1170309779, false], ["omega", "Z", 1170309779, true]]:
		var row := player.draw(trial[0], trial[1], "beam", trial[2], 1.0, {"beam_cue": trial[3]})
		if t.check(row.has("read"), "the gesture was read by the live caster"):
			t.eq(float(row.hold) >= 1.0, row.read[2] == "beam", "last report agrees with the Ray cue for %s" % [trial])
	player.close()
	await get_tree().process_frame


func test_a_quick_flick_still_fires_bolt_and_the_same_flick_held_fires_ray() -> void:
	var player := Replay.new(self)
	player.sample_ring = true
	for form: String in ["bolt", "beam"]:
		var opts := {"gain": 1.0, "size": 0.23, "flick_deg": 45.0, "blend": false, "end_curl": false,
			"release_in_motion": false, "poll_hz": 125.0, "slip_px": 0.0, "drift_px_s": 0.0,
			"dwell_s": 0.4 if form == "bolt" else Tuning.f("casting.beam_hold_s") + 0.24}
		var result := player.draw("M", "", form, 5, 0.0, opts)
		t.check(result.sent == 1 and result.delivered, "exactly one intended Fire spell")
		t.eq(RuneCrosshair.release_form(float(result.hold)), form, "the pen announces the right ending")
		t.eq(float(result.first_full) >= 0.0, form == "beam", "only a full hold has a commitment")
	player.close()
	await get_tree().process_frame


func test_the_name_strip_fits_near_all_four_edges() -> void:
	t.eq(RuneCrosshair.release_form(-1.0), "", "no cue for a plain held glyph")
	t.eq(RuneCrosshair.release_form(0.999), "bolt", "almost full is still a Bolt")
	t.eq(RuneCrosshair.release_form(1.0), "beam", "full gives a Ray")
	for screen: Vector2 in [Vector2(640, 360), Vector2(1600, 900), Vector2(3440, 1440)]:
		var box := Vector2(235, 39)
		for side: Vector2 in [Vector2.ZERO, Vector2.RIGHT, Vector2.DOWN, Vector2.ONE]:
			var p := screen * side
			var rect := Rect2(RuneCrosshair.cue_origin(p, screen, box, 38.0), box)
			t.check(Rect2(Vector2.ZERO, screen).encloses(rect), "room for long translated names at the edge")


func test_current_school_strokes_reach_both_readers_in_order() -> void:
	# These are new mouse reports generated from today's symbols. Each
	# hand has one attempt. The original captures have their own tests.
	var player := Replay.new(self)
	var server := Recognizer.new(player.cs.symbols)
	var cases := [
		["X", "two_bars", "gravity", "space", "imbue"],
		["X", "two_bars", "gravity", "space", "rune"],
		["question", "two_bars", "illusion", "space", "imbue"],
		["question", "two_bars", "illusion", "space", "rune"],
		["star", "two_bars", "necromancy", "space", "rune"],
		["three_arcs", "two_bars", "sound", "space", "imbue"],
		["two_bars", "C", "space", "telekinesis", "burst"],
		["less_than", "triangle", "size", "ice", "burst"],
		["claws", "M", "beasts", "fire", "beam"],
	]
	for trial: Array in cases:
		var form := String(trial[4])
		var label := "%s + %s %s" % [trial[0], trial[1], form]
		var opts := {"gain": 1.0, "size": 0.23, "poll_hz": 125.0, "blend": false,
			"end_curl": false, "release_in_motion": false, "slip_px": 0.0, "drift_px_s": 0.0}
		if form == "imbue":
			opts.merge({"imbue_out": 0.38, "imbue_back": 0.75})
		elif form == "beam":
			opts.merge({"flick_deg": 45.0, "dwell_s": Tuning.f("casting.beam_hold_s") + 0.24})
		var row := player.draw(trial[0], trial[1], form, 36, 0.0, opts)
		t.eq(row.sent, 1, label + " sent once")
		t.check(row.read_ok and row.delivered, "%s reached the wand as drawn %s" % [label, row.get("read", row.status)])
		t.eq(row.get("actual", []), [trial[2], trial[3], form], label + " intended schools and ending")
		var ev: CastEvent = player._sent
		if ev == null:
			continue
		var wire := Stroke.from_net(ev.stroke.to_net(), Recognizer.READ_H)
		var remote := server.recognize(wire, player.cs.read_opts())
		t.eq(remote.glyphs.map(func(g): return g.symbol), [trial[0], trial[1]], label + " symbols in order")
		t.eq(remote.ending, form, label + " ending")
		t.eq(remote.to_dict(), ev.result.to_dict(), label + " client and server agree")
	player.close()
	await get_tree().process_frame
