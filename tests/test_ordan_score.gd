extends Node
## The map clock, authorized music files and the sound player's lifetime.
var t


func test_only_the_ordan_recordings_and_loop_points() -> void:
	var keys := ["theme_own"]
	for arena: String in OrdanScore.MAPS:
		for part: String in OrdanScore.PARTS:
			keys.append(arena + "_" + part + "_own")
	t.eq(keys.size(), 13, "one theme and six pieces per playable map")
	for key: String in keys:
		var clip := OrdanScore.track(key)
		if not t.check(clip != null, "imported " + key):
			continue
		var data := OrdanScore.metadata(key)
		t.eq(data.path, "res://art/music/ours/" + key + ".ogg", "the authorized directory")
		t.eq(clip.get_meta("ordan_piece"), key, "same piece")
		t.eq(clip.beat_count, int(data.beat_count), "length in beats")
		t.eq(clip.bar_beats, int(data.bar_beats), "beats per bar")
		t.check(clip.loop == bool(data.loop) and is_equal_approx(clip.loop_offset, float(data.loop_offset)), "loop and entry bar")
		t.check(clip.get_length() > clip.loop_offset, "loop inside file")
	for bad in ["fight", "boss", "menu", "res://art/audio/music/menu.ogg", "../theme_own", "library_fight_own", "unknown_a_own", ""]:
		t.check(OrdanScore.track(bad) == null, "refuse " + bad)
	t.check(OrdanScore.track("theme_own") != OrdanScore.track("theme_own"), "each player owns its loop settings")


func test_contact_and_final_test_follow_each_map_grid() -> void:
	for arena: String in OrdanScore.MAPS:
		var bar := 1.875 if arena == "courtyard" else 2.5
		var s := OrdanScore.attach(self, arena)
		s.begin(60.0)
		t.eq(s.layer, "a", "opening at the end of the bow")
		s.advance(0.2)
		s.exchange()
		s.advance(4.0 * bar - 0.001)
		t.eq(s.layer, "a", "leave four bars for the opening")
		s.advance(4.0 * bar)
		t.eq(s.layer, "b", "the fifth bar")
		s.advance(60.0 - bar)
		t.eq(s.layer, "prefinal", "the last bar before the seal")
		s.advance(60.0)
		t.eq(s.layer, "final", "the Ward goes out")
		t.check(is_equal_approx(s._player.stream.loop_offset, bar), "play the opening hit only once")
		s.finish(0, true)
		t.eq(s.layer, "win", "timeout sting")
		t.check(not s._player.stream.loop, "the sting ends")
		s.advance(91.0)
		t.eq(s.layer, "win", "a finished round stays finished")
		s.free()


func test_exchange_is_quantized_and_a_draw_is_silent() -> void:
	var s := OrdanScore.attach(self, "courtyard")
	s.begin(60.0)
	s.advance(8.0)
	s.exchange()
	s.advance(9.374)
	t.eq(s.layer, "a", "wait for the next downbeat")
	s.advance(9.375)
	t.eq(s.layer, "b", "switch on the downbeat")
	s.finish(-1, true)
	t.check(s.layer == "" and s._player == null, "neither player wins a draw")
	var other := OrdanScore.attach(self, "library")
	other.begin()
	other.advance(19.99)
	t.eq(other.layer, "a", "quiet library")
	other.advance(20.0)
	t.eq(other.layer, "b", "switch even without a hit")
	other.advance(91.0)
	t.eq(other.layer, "b", "practice does not invent a final test")


func test_the_room_owns_its_music() -> void:
	var room := Node.new()
	add_child(room)
	var s := OrdanScore.attach(room, "courtyard")
	s.begin(20.0)
	s.advance(18.125)
	t.eq(s.layer, "prefinal", "the probe's own clock")
	s.advance(20.0)
	t.eq(s._player.bus, &"Music", "route battle through music")
	s.finish(1, false)
	t.eq(s.layer, "", "give the deciding hit room")
	await get_tree().create_timer(Tuning.f("music.sting_delay_s") + 0.1).timeout
	t.eq(s.layer, "lose", "a delayed loss for this listener")
	var voice := s._player
	room.free()
	t.check(not is_instance_valid(voice), "no music leaks into the academy")
	var leaving := OrdanScore.attach(self, "library")
	leaving.begin()
	leaving.finish(1, false)
	leaving.leave(Tuning.f("music.end_fade_s"))
	await get_tree().create_timer(Tuning.f("music.sting_delay_s") + 0.1).timeout
	t.check(leaving._player == null and leaving.get_child_count() == 0, "no late sting after a forfeit")
