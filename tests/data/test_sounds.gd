extends OrdanTest
## data/sounds.json (SoundBank, SoundDirector): every event resolves to files that exist and load (loops imported as
## loops); every pending slot falls back to a ready event or to silence; every wizard identity has its whole voice set;
## the human voices are real recordings (their sources in the manifest and art/CREDITS.md, never ElevenLabs, AI or
## text-to-speech, never Wrecksmith's gladiator takes); the buses exist; every tuning key the sound reads exists.

const VOICE_SET := ["voice.breath_in", "voice.mumble", "voice.mumble_charged", "voice.release_breath", "voice.exhale_small",
	"voice.exhale_medium", "voice.exhale_large", "voice.strain", "voice.pant", "voice.pain_light", "voice.pain_heavy",
	"voice.burn", "voice.cold", "voice.limb_lost", "voice.death"]
## Events the director plays by name (each must be in the file).
const USED := ["cast.lock", "cast.draw.core", "cast.draw.shimmer", "cast.draw.air", "cast.spark", "cast.release", "cast.cancel",
	"cast.perfect", "cast.misfire", "body.flesh_hit", "body.bone_crack", "body.sever", "world.step", "world.robe_move",
	"world.robe_turn", "world.robe_sudden", "world.column_crack", "world.column_groan", "world.column_crash", "world.rubble",
	"world.wood_hit", "amb.night", "amb.torch", "amb.fountain", "amb.owl"]


func _json(path: String) -> Variant:
	var f := FileAccess.open(path, FileAccess.READ)
	return JSON.parse_string(f.get_as_text()) if f != null else null


func _events() -> Dictionary:
	return SoundBank.config().get("events", {})


func test_every_event_resolves_to_files_that_exist() -> void:
	var evs := _events()
	at_least(evs.size(), 40, "events")
	var buses: Array = SoundBank.config().get("buses", [])
	var files := 0
	for ev: String in evs:
		var d: Dictionary = evs[ev]
		check(buses.has(String(d.get("bus", ""))), "%s: bus %s is one of %s" % [ev, d.get("bus"), buses])
		check(["2d", "3d"].has(String(d.get("space", ""))), "%s: space 2d or 3d" % ev)
		check(String(d.get("doc", "")) != "", "%s: says what it is" % ev)
		var status := String(d.get("status", ""))
		if status == "pending":
			var fb: Variant = d.get("fallback")
			check(fb == null or SoundBank.resolve(ev) != "", "%s: pending, its fallback %s plays a ready event" % [ev, fb])
			check(String(d.get("planned", "")) != "", "%s: pending, says how it will be made" % ev)
			continue
		eq(status, "ready", "%s status" % ev)
		eq(SoundBank.resolve(ev), ev, "%s resolves to itself" % ev)
		for k in ["db", "db_jitter", "pitch_jitter", "max_instances", "cooldown_s", "loop"]:
			check(d.has(k), "%s has %s" % [ev, k])
		if String(d.space) == "3d":
			check(float(d.get("ref_m", 0.0)) > 0.0 and float(d.get("max_m", 0.0)) > float(d.get("ref_m", 0.0)), "%s: ref_m and max_m" % ev)
		var list := SoundBank.files_of(ev)
		check(not list.is_empty(), "%s has files" % ev)
		for p: String in list:
			files += 1
			if not check(ResourceLoader.exists(p), "%s: %s exists" % [ev, p]):
				continue
			var st := load(p) as AudioStream
			if not check(st != null and st.get_length() > 0.01, "%s: %s loads as sound" % [ev, p]):
				continue
			var looped := false
			if st is AudioStreamWAV:
				looped = (st as AudioStreamWAV).loop_mode != AudioStreamWAV.LOOP_DISABLED
			elif st is AudioStreamOggVorbis:
				looped = (st as AudioStreamOggVorbis).loop
			eq(looped, bool(d.loop), "%s: %s imported as a loop" % [ev, p.get_file()])
	for ev: String in USED:
		check(evs.has(ev) and SoundBank.resolve(ev) != "", "the director's %s is in sounds.json and plays" % ev)
	var schools: Array = _json("res://data/schools.json").schools
	eq(schools.size(), 28, "every school in the spell book")
	var distinct := {}
	for row: Dictionary in schools:
		for stage in ["cast", "impact", "ray"]:
			var key := "spell.%s.%s" % [row.id, stage]
			eq(SoundBank.resolve(key), key, key + " has its own sound")
			var paths := SoundBank.files_of(key)
			eq(paths.size(), 1 if stage == "ray" else 3, key + " take count")
			for path in paths:
				check(not distinct.has(path), key + " owns " + path)
				distinct[path] = true
	for form in ["bolt", "beam", "burst", "wall", "nova", "rune", "raise", "imbue"]:
		eq(SoundBank.resolve("form." + form), "form." + form, form + " movement")
		eq(SoundBank.files_of("form." + form).size(), 3, form + " takes")
	eq(SoundBank.resolve("music.duel"), "", "music not made yet: silence")
	report("sounds.json: %d events, %d files" % [evs.size(), files])


func test_every_identity_has_its_whole_voice_set() -> void:
	var ids: Array = (_json("res://data/wizard_identities.json") as Dictionary).get("order", [])
	eq(ids.size(), 3, "three identities")
	var evs := _events()
	for ev: String in VOICE_SET:
		var d: Dictionary = evs.get(ev, {})
		if not check(d.has("identities"), "%s is per identity" % ev):
			continue
		var per: Dictionary = d.identities
		eq(per.keys().size(), ids.size(), "%s: no identity more or less" % ev)
		for id: String in ids:
			var list := SoundBank.files_of(ev, id)
			var need := 8 if ev.begins_with("voice.mumble") else 3
			at_least(list.size(), need, "%s %s takes" % [ev, id])
			var md5s := {}
			for p: String in list:
				check(p.get_file().begins_with(id + "_"), "%s: %s is %s's" % [ev, p.get_file(), id])
				var h := FileAccess.get_md5(p)
				check(not md5s.has(h), "%s %s: %s is not a copy of another take" % [ev, id, p.get_file()])
				md5s[h] = true


func test_the_human_voices_are_real_recordings() -> void:
	var cfg := SoundBank.config()
	var srcs: Dictionary = cfg.get("voice_sources", {})
	var credits := FileAccess.get_file_as_string("res://art/CREDITS.md")
	var a := credits.find("## Wizard voices")
	var b := credits.find("\n## ", a + 5)
	check(a >= 0, "CREDITS has the Wizard voices section")
	var section := credits.substr(a, (b - a) if b > a else -1)
	check(section.to_lower().find("elevenlabs") < 0, "no ElevenLabs in the wizard voices' credits")
	var manifest: Dictionary = _json("res://art/audio/wizard_voices/manifest.json")
	var listed := {}
	for e: Dictionary in manifest.get("files", []):
		listed[String(e.file)] = true
	var bad_words := ["elevenlabs", "text-to-speech output", "synthesised voice", "ai voice"]
	for k: String in srcs:
		var s: Dictionary = srcs[k]
		eq(String(s.get("origin", "")), "human_recording", "source %s: a human recording" % k)
		var text := JSON.stringify(s).to_lower()
		for w: String in bad_words:
			check(text.find(w) < 0, "source %s does not name %s" % [k, w])
		for r: String in s.get("repos", []):
			var repo := r.get_slice("@", 0)
			var commit := r.get_slice("@", 1)
			check(section.find(repo) >= 0 and section.find(commit) >= 0, "CREDITS names %s at %s" % [repo, commit])
	var evs := _events()
	var n := 0
	for ev: String in evs:
		var d: Dictionary = evs[ev]
		if String(d.get("bus", "")) != "Voices":
			continue
		check(srcs.has(String(d.get("source", ""))), "%s names its source" % ev)
		for p: String in SoundBank.files_of(ev):
			n += 1
			check(p.begins_with("res://art/audio/wizard_voices/"), "%s: %s is one of the wizard voices" % [ev, p])
			check(listed.has(p.get_file()), "%s: %s is in the voices' manifest" % [ev, p.get_file()])
	# Nothing outside the Voices bus plays a voice, and nothing plays Wrecksmith's gladiator takes (audio/voices/man_*).
	for ev: String in evs:
		for p: String in SoundBank.files_of(ev):
			check(not p.contains("/audio/voices/"), "%s: %s is not a Wrecksmith voice" % [ev, p])
			if p.contains("/wizard_voices/"):
				eq(String((evs[ev] as Dictionary).get("bus", "")), "Voices", "%s: a voice plays on the Voices bus" % ev)
	at_least(n, 200, "voice files checked")


func test_the_buses_exist() -> void:
	var layout := load("res://default_bus_layout.tres") as AudioBusLayout
	check(layout != null, "default_bus_layout.tres loads")
	var src := FileAccess.get_file_as_string("res://default_bus_layout.tres")
	for b: String in SoundBank.BUSES:
		check(src.contains('name = &"%s"' % b), "the layout has the %s bus" % b)
	check(src.contains("AudioEffectHardLimiter") and src.contains("AudioEffectReverb") and src.contains("AudioEffectDelay"), "limiter, stone slaps and tail")
	for b: String in SoundBank.config().get("buses", []):
		check(b == "Master" or SoundBank.BUSES.has(b), "sounds.json's bus %s is built" % b)


func test_every_tuning_key_the_sound_reads_exists() -> void:
	var re := RegEx.create_from_string("Tuning\\.(?:f|i|arr|value)\\(\"([a-z0-9_.]+)\"\\)")
	var n := 0
	for path: String in ["res://scripts/ordan/sound_director.gd", "res://scripts/ordan/sound_bank.gd"]:
		for m in re.search_all(FileAccess.get_file_as_string(path)):
			n += 1
			check(Tuning.keys().has(m.get_string(1)), "%s: tuning has %s" % [path.get_file(), m.get_string(1)])
	at_least(n, 30, "tuning reads found")
