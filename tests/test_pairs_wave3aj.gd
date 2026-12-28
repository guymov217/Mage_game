extends "res://tests/pair_wave_kit.gd"
## Six ordered interactions. First releases have no retry.
const BATCH_AJ := ["ember_drop", "backdraft", "sinkdoor", "cascade", "rubble_rain", "side_crush"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_AJ)


func test_wall_outlines_at_twelve_metres() -> void:
	await distinct_walls(BATCH_AJ)


# One live drawing per fresh room. A preview can label the hook correctly
# even when the actual controller samples it as a downward stroke.
func test_water_gate_hooks_survive_the_first_live_release() -> void:
	for tag: String in ["cascade", "sinkdoor"]:
		await _gate_pen(tag, "imbue", true)
	await _gate_pen("sinkdoor", "imbue", false)


func test_water_gate_downstrokes_stay_runes_with_both_endings_enabled() -> void:
	for tag: String in ["cascade", "sinkdoor"]:
		await _gate_pen(tag, "rune", false)


func _gate_pen(tag: String, ending: String, clean: bool) -> void:
	var symbols: Array = BOOK[tag]
	var hook := ending == "imbue"
	var m: DuelMatch = await lab_match(symbols) if hook else await _pair_match(tag)
	if clean:
		await lane(m, 5.0, 5.0)
		aim_at(m, m.wizard(1).f.torso.global_position)
	else:
		await lane(m, 6.0)
	var ci: CasterInput = m.inputs[0]
	var cs: Caster = m.casters[0]
	# Second pair_first_draw sample, using the same arithmetic as the probe.
	var sample := 1
	var seed_id := 13 if clean else 12 + 12 * sample
	var pen: StrokeSynth = StrokeSynth.new(seed_id)
	if hook:
		var hook_pen := HookPen.new(seed_id)
		hook_pen.body = ci.cam.unproject_position(m.wizard(0).f.torso.global_position)
		pen = hook_pen
	var path := pen.draw({"symbols": symbols, "ending": ending, "events": true, "hz": HZ,
		"screen": get_viewport().get_visible_rect().size, "size": 0.16 if clean else (0.2 if hook else 0.21 + 0.02 * sample),
		"speed": 1.2 if clean else 1.12 + 0.12 * sample, "noise": 0.0 if clean else 0.16 + 0.12 * sample, "comma_s": 0.55})
	if clean:
		var shift := path.crosshair - path.points[0]
		for i in path.size():
			path.points[i] += shift
	var first := cs.events.size()
	var label := "%s %s hand %d" % [tag, ending, seed_id]
	await draw(m.court, path, ci.wand_hand())
	if ci.charged():
		await Kit.steps(self, 6)
		await tap(m.court, ci.wand_hand())
	var ev := cs.last_event
	var home := pairs_of(m)
	if t.check(cs.events.size() == first + 1 and ev != null and cs.events[first] == ev and ev.stroke != null
			and ev.spec != null and ev.mana_after < ev.mana_before, label + " exactly one paid release"):
		t.check(ev.spec.subject == GlyphBank.school_of(symbols[0]) and ev.spec.payload == GlyphBank.school_of(symbols[1])
			and ev.spec.form == ending and is_instance_valid(home) and is_instance_valid(home.last) and home.last.ev == ev,
			"%s launched the intended order, got %s+%s/%s" % [label, ev.spec.subject, ev.spec.payload, ev.spec.form])
		# Duel Runes normally lack an Imbue candidate. Replay their actual
		# packet with both available and move just the caster projection.
		var opts := cs.read_opts()
		var forms: Array = opts.get("forms", []).duplicate()
		if not forms.is_empty() and "imbue" not in forms:
			forms.append("imbue")
		opts["forms"] = forms
		var packet := ev.stroke.to_net()
		var offsets := [0.0] if hook else [-0.015, 0.0, 0.015]
		for offset: float in offsets:
			var wire := Stroke.from_net(packet, Recognizer.READ_H)
			wire.caster_screen.x += offset * Recognizer.READ_H
			var read := Recognizer.new(cs.symbols).recognize(wire, opts)
			t.eq(read.glyphs.map(func(g): return g.symbol), symbols, label + " keeps both signs")
			t.eq(read.ending, ending, "%s at lateral camera offset %.3f" % [label, offset])
	await Kit.close(self, m)
