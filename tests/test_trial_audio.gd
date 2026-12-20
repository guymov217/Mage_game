extends Node
## Check all authored cues in the bank Godot actually loads. This does not
## replace listening to the positional mix at duel distance.
const Audio = preload("res://scripts/creatures/trial_audio.gd")
var t


func test_trial_cues_are_present_distinct_and_have_headroom() -> void:
	var seen := {}
	for row: Dictionary in CreatureDirector.encounters():
		var keys := ["windup", "hit", "weakness", "death"]
		if row.id in ["ink_drops", "foldling_crane"]:
			var file := "ink_drops" if row.id == "ink_drops" else "folding"
			var spec: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/creatures/%s.json" % file))
			keys = spec.sounds.keys()
			keys.erase("style")
		for key: String in keys:
			var id: String = row.id + "_" + key
			if not t.check(Audio.BANK.has_meta(id), id + " is present"):
				continue
			var stream: AudioStreamWAV = Audio.BANK.get_meta(id)
			var bytes := stream.data
			var digest := hash(bytes)
			t.check(not seen.has(digest), id + " has distinct PCM")
			seen[digest] = true
			t.check(not stream.stereo and stream.get_length() > 0.05, id + " is a spatial mono cue")
			var peak := 0
			for i in range(0, bytes.size(), 2):
				peak = maxi(peak, absi(bytes.decode_s16(i)))
			t.check(peak > 2000 and peak < 30000, id + " is audible with headroom")
	t.eq(seen.size(), Audio.BANK.get_meta_list().size(), "every bank key belongs to a creature")


func test_trial_audio_position_and_telegraph() -> void:
	var audio := Audio.new()
	add_child(audio)
	var actor := Creature.new()
	add_child(actor)
	actor.cid = "ink_drops"
	actor.home = Vector3(1, 2, 3)
	actor.telegraph = 0.7
	audio.play(actor, "coil")
	var voice: AudioStreamPlayer3D = audio._pool[0]
	if not t.check(voice.stream != null, "the coil reached an available voice"):
		return
	t.check(voice.global_position.is_equal_approx(actor.home), "sound starts at the creature")
	t.check(is_equal_approx(voice.stream.get_length() / voice.pitch_scale, actor.telegraph), "rising suction ends on the leap")
