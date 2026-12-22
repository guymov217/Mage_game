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


func test_ordan_cues_survive_room_overlap_and_obey_mute() -> void:
	var previous := Sfx.backdrop_mul
	var saved := Sfx.volume
	var prior := SoundDirector.current
	var room := Node3D.new()
	add_child(room)
	var a := SoundDirector.attach(room)
	var b := SoundDirector.attach(room)
	var actor := Creature.new()
	room.add_child(actor)
	actor.cid = "ink_drops"
	actor.telegraph = 0.6
	var audio := Audio.new()
	room.add_child(audio)
	t.check(a != null and b != null and SoundDirector.current == b, "two real live room soundtracks")
	Sfx.volume = 0.0
	audio.play(actor, "coil")
	t.check(audio._pool[0].stream == null, "effects slider mutes the warning")
	Sfx.volume = 0.65
	audio.play(actor, "coil")
	t.check(audio._pool[0].stream == Audio.BANK.get_meta("ink_drops_coil"), "authored warning plays during combat")
	t.check(is_equal_approx(audio._pool[0].volume_db, -8.0 + linear_to_db(0.65)), "uses the effects slider")
	t.check(Sfx.backdrop_mul == 0.0 and Sfx.music == null, "procedural sound remains off")
	Sfx.volume = saved
	if a != null:
		a.free()
	t.check(Sfx.backdrop_mul == 0.0 and SoundDirector.current == b, "first exit must not unmute legacy audio")
	if b != null:
		b.free()
	t.check(Sfx.backdrop_mul == previous and SoundDirector.current == prior, "last exit restores the prior mix")
	room.free()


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
