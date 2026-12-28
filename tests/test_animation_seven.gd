extends Node
## Real CasterInput button replay. The noisy Animation burst regressed to
## Water + Light Bolt when the top bar was mistaken for a complete wave.
const Replay := preload("res://tests/casting/glyph_replay.gd")
const SEED := 1503497438
var t


func test_animation_downstroke_is_not_a_water_flick() -> void:
	var player := Replay.new(self)
	t.eq(player.cs.read_opts().symbols.size(),28,"all schools compete")
	for symbol: String in ["T","wave"]:
		for form: String in ["burst","bolt","beam"]:
			var opts := {"beam_cue":true} if form=="beam" else {"release_in_motion":false,"dwell_s":0.12}
			opts.merge({"gain":1.0, "poll_hz":250.0, "size":0.22, "flick_deg":45.0})
			if symbol == "wave":
				opts.tremor_px = 0.0
			var row := player.draw(symbol,"",form,SEED,0.5 if symbol=="T" else 0.0,opts)
			var ev: CastEvent = player._sent
			var paid := ev != null and (ev.mana_before > ev.mana_after or ev.blood_debt > 0.0)
			t.check(paid and row.sent==1 and row.read_ok and row.clean, "one clean paid %s %s %s" % [symbol,form,row])
	player.close()
	await get_tree().process_frame


func test_only_the_new_animation_has_two_unbroken_legs() -> void:
	var reader := Recognizer.new()
	for line: PackedVector2Array in [GlyphBank.legacy_path("T"), GlyphShapes.build("wave"), GlyphShapes.build("T")]:
		var cum := PackedFloat32Array([0.0])
		for i in range(1,line.size()):
			cum.append(cum[-1] + line[i].distance_to(line[i-1]))
		t.eq(reader._seven_elbow(line,cum)>=0,line==GlyphShapes.build("T"),"only the new seven")
