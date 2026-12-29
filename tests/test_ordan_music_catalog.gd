extends Node
## Static acceptance guard for the Stage 6–9 audio requirement.
## It does not claim that a human listened to the mix; it prevents a
## non-Ordan or paid fallback from entering the catalog unnoticed.
var t

const EXPECTED := [
	"music.courtyard",
	"music.defeat",
	"music.duel",
	"music.final_exam",
	"music.victory",
]
const FORBIDDEN := ["wrecksmith", "fbi_game", "fbi", "elevenlabs", "tts"]


func _catalog() -> Dictionary:
	var file := FileAccess.open("res://data/sounds.json", FileAccess.READ)
	if not t.check(file != null, "Ordan sound catalog opens"):
		return {}
	var parsed = JSON.parse_string(file.get_as_text())
	if not t.check(parsed is Dictionary and parsed.get("events") is Dictionary, "Ordan sound catalog has events"):
		return {}
	return parsed.events


func test_stage6_to_9_music_catalog_is_ordan_only_and_balanced() -> void:
	var events := _catalog()
	if not t.check(not events.is_empty(), "catalog contains events"):
		return
	var music := events.keys().filter(func(key): return String(key).begins_with("music."))
	music.sort()
	t.eq(music, EXPECTED, "the five declared Ordan music states are explicit")
	for key: String in EXPECTED:
		var entry: Dictionary = events.get(key, {})
		t.eq(entry.get("bus", ""), "Music", key + " uses the Music bus")
		t.eq(entry.get("space", ""), "2d", key + " is a room-state track, not a physics cue")
		var db := float(entry.get("db", 0.0))
		t.check(db <= 0.0 and db >= -18.0, key + " has a non-boosted, bounded trim")
		var files: Array = entry.get("files", [])
		if files.is_empty():
			t.eq(entry.get("status", ""), "pending", key + " has no hidden fallback while its Ordan track is pending")
		for path: String in files:
			var lower := path.to_lower()
			t.check(lower.begins_with("music/"), key + " asset is under the Ordan music namespace")
			t.check(FORBIDDEN.all(func(word): return not lower.contains(word)),
				key + " asset contains no forbidden source marker")
		var fallback = entry.get("fallback")
		t.check(fallback == null or (fallback is String and fallback.is_empty()), key + " has no fallback outside the Ordan catalog")
