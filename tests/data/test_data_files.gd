extends OrdanTest
## The data files parse, every number points to a doc section, and the MVP set matches the doc's MVP table.


func _json(path: String) -> Variant:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return null
	return JSON.parse_string(f.get_as_text())


func test_tuning_has_doc_refs() -> void:
	var keys := Tuning.keys()
	at_least(keys.size(), 50, "tuning entries")
	for k: String in keys:
		var e := Tuning.entry(k)
		check(e.has("value"), "%s has no value" % k)
		check(String(e.get("doc", "")) != "", "%s has no doc section" % k)


func test_doc_numbers() -> void:
	near(Tuning.f("casting.comma_pause_s"), 0.4, 1e-6, "comma pause")
	near(Tuning.f("quality.clean_min"), 0.65, 1e-6, "clean cast")
	near(Tuning.f("quality.perfect_min"), 0.85, 1e-6, "perfect cast")
	near(Tuning.f("casting.full_charge_s"), 1.2, 1e-6, "full charge")
	eq(Tuning.i("duel.spawn_distance_m"), 12, "spawn distance")


func test_mvp_schools() -> void:
	var d: Dictionary = _json("res://data/schools.json")
	var mvp: Array = []
	var all_ids: Array = []
	for s: Dictionary in d["schools"]:
		all_ids.append(s["id"])
		if s.get("mvp", false):
			mvp.append(s["id"])
	mvp.sort()
	eq(mvp, ["air", "earth", "fire", "ice", "telekinesis", "water"], "MVP schools")
	eq(all_ids.size(), 27, "16 launch + 11 academy schools")


func test_mvp_endings() -> void:
	var d: Dictionary = _json("res://data/endings.json")
	var mvp: Array = []
	for e: Dictionary in d["endings"]:
		if e.get("mvp", false):
			mvp.append(e["id"])
	mvp.sort()
	eq(mvp, ["beam", "bolt", "burst", "rune", "wall"], "MVP endings")
