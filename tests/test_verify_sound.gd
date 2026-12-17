extends Node
## Independent verification of the first sound pass (data/sounds.json, art/audio/wizard_voices/manifest.json):
## - no event offers the same take twice (two byte-identical files make a "round robin" repeat itself);
## - the murmur is quiet next to the efforts and pains, per wizard (manifest: max momentary loudness);
## - each wizard's murmur has its own pitch, in a man's speaking range, the three apart (no chipmunk, no demon);
## - the voice credits name no AI / text-to-speech service.
## Pure data: no physics, no scene.

var t

const VOICE := "res://art/audio/wizard_voices/manifest.json"
const LOUD_KINDS := ["pain_light", "pain_heavy", "burn", "limb_lost", "exhale_large"]


func _json(path: String) -> Variant:
	var f := FileAccess.open(path, FileAccess.READ)
	return JSON.parse_string(f.get_as_text()) if f != null else null


func _manifest() -> Array:
	var m: Variant = _json(VOICE)
	return (m as Dictionary).get("files", []) if m is Dictionary else []


func _kind(e: Dictionary, ident: String, kind: String) -> Array:
	return _manifest().filter(func(f): return String(f.identity) == ident and String(f.kind) == kind)


func _median(xs: Array) -> float:
	if xs.is_empty():
		return 0.0
	var s := xs.duplicate()
	s.sort()
	return float(s[s.size() / 2])


func test_no_event_offers_the_same_take_twice() -> void:
	var evs: Dictionary = SoundBank.config().get("events", {})
	var dups := []
	for ev: String in evs:
		var d: Dictionary = evs[ev]
		var lists := []
		if d.has("identities"):
			for ident: String in d.identities:
				lists.append(d.identities[ident])
		elif d.has("files"):
			lists.append(d.files)
		for l: Array in lists:
			var seen := {}
			for f: String in l:
				var md5 := FileAccess.get_md5(SoundBank.AUDIO + f)
				if seen.has(md5):
					dups.append("%s: %s == %s" % [ev, seen[md5], f])
				else:
					seen[md5] = f
	t.check(dups.is_empty(), "byte-identical takes offered as different variants: %s" % [dups])


func test_the_murmur_is_quiet_next_to_the_efforts() -> void:
	t.check(not _manifest().is_empty(), "the voice manifest is there")
	for ident: String in ["adept", "scholar", "master"]:
		var mum := _median(_kind({}, ident, "mumble").map(func(f): return float(f.lufs_momentary_max)))
		for k: String in LOUD_KINDS:
			var loud := _median(_kind({}, ident, k).map(func(f): return float(f.lufs_momentary_max)))
			t.check(mum <= loud - 4.0, "%s: the murmur (%.1f LUFS) at least 4 LU under %s (%.1f)" % [ident, mum, k, loud])


func test_each_wizard_murmurs_in_his_own_mans_pitch() -> void:
	var f0 := {}
	for ident: String in ["adept", "scholar", "master"]:
		f0[ident] = _median(_kind({}, ident, "mumble").map(func(f): return float(f.f0_median)))
		t.check(float(f0[ident]) >= 75.0 and float(f0[ident]) <= 165.0, "%s murmurs at %.0f Hz (a man's speaking range)" % [ident, float(f0[ident])])
	var st := func(a: float, b: float) -> float: return 12.0 * log(a / b) / log(2.0)
	t.check(st.call(float(f0.adept), float(f0.scholar)) >= 1.5, "adept above scholar (%.1f / %.1f Hz)" % [float(f0.adept), float(f0.scholar)])
	t.check(st.call(float(f0.scholar), float(f0.master)) >= 1.5, "scholar above master (%.1f / %.1f Hz)" % [float(f0.scholar), float(f0.master)])


func test_the_voice_credits_name_no_ai_voice() -> void:
	var f := FileAccess.open("res://art/CREDITS.md", FileAccess.READ)
	if not t.check(f != null, "art/CREDITS.md"):
		return
	var txt := f.get_as_text()
	var a := txt.find("## Wizard voices")
	t.check(a >= 0, "CREDITS has the wizard voices section")
	var b := txt.find("\n## ", a + 5)
	var sec := txt.substr(a, (b - a) if b > a else -1).to_lower()
	for word: String in ["elevenlabs", "text-to-speech engine", "tts model", "voice clone"]:
		t.check(not sec.contains(word), "the voice section does not name '%s'" % word)
