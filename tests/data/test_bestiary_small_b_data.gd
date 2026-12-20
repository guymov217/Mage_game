extends OrdanTest
## The built group "small B" (Mana Leech, Lantern Eater, Glyph Moth, Wandering Echo, Alchemy Toad, Living Bell) on the creature framework
## (docs/bestiary/FRAMEWORK.md): pure checks of what the runtime reads, next to tests/data/test_bestiary_hand_group.gd (the designs):
## - each creature has its brain script, wired by the director, answering the trial's hits and casts itself (hit + cast + wire);
## - the Lantern Eater's new body: a low lantern cage on six wick-legs (wider and longer than tall), its parts in the catalog, its rig
##   (root cage, three neck segments, the flue door, six legs) and its reaction row (bronze cap and door, two-stage necks and legs);
## - the Living Bell's reaction row: a hit only shifts its ring (interrupt "shift"); its clapper is loose and severs in two stages;
## - every built creature has its gate suite listed in tests/GATE.txt.

const IDS := ["mana_leech", "lantern_eater", "glyph_moth", "wandering_echo", "alchemy_toad", "living_bell"]
const SUITES := {"mana_leech": "test_beast_leech", "lantern_eater": "test_beast_eater", "glyph_moth": "test_beast_moth",
	"wandering_echo": "test_beast_echo", "alchemy_toad": "test_beast_toad", "living_bell": "test_beast_bell"}
const EATER_PARTS := ["cage", "heart", "mantle", "neck_0", "neck_1", "neck_2", "cap", "flue_door",
	"leg_fl", "leg_ml", "leg_bl", "leg_fr", "leg_mr", "leg_br"]
const EATER_LEGS := ["leg_fl", "leg_ml", "leg_bl", "leg_fr", "leg_mr", "leg_br"]


func _json(path: String) -> Variant:
	return JSON.parse_string(FileAccess.get_file_as_string(path))


func test_brains_are_wired() -> void:
	var director := FileAccess.get_file_as_string("res://scripts/creatures/creature_director.gd")
	check(director.contains("res://scripts/creatures/bestiary/%s.gd"), "the director wires a creature's own brain script when it exists")
	for id: String in IDS:
		var path := "res://scripts/creatures/bestiary/%s.gd" % id
		check(FileAccess.file_exists(path), "%s has its brain script" % id)
		var src := FileAccess.get_file_as_string(path)
		check(src.contains("static func wire("), "%s: wire() builds its moves, animator and brain" % id)
		check(src.contains("\nfunc hit(") and src.contains("\nfunc cast("), "%s answers the trial's hits and casts itself (no fallback AI)" % id)
		check(FileAccess.file_exists("res://data/creatures/bestiary/%s.json" % id), "%s has its design data" % id)


func test_eater_body_and_rig() -> void:
	var row: Dictionary = {}
	for r: Dictionary in _json("res://art/creatures/catalog.json"):
		if r.id == "lantern_eater":
			row = r
	var s: Array = row.get("size_m", [0, 0, 0])
	check(s.size() == 3 and float(s[0]) > float(s[1]) and float(s[2]) > float(s[1]), "the eater is wider and longer than tall (%s)" % [s])
	for p: String in EATER_PARTS:
		check(p in row.get("parts", []), "the eater's model has its %s" % p)
	var rig: Dictionary = _json("res://data/creatures/joints.json").models.get("lantern_eater", {})
	eq(rig.get("root", ""), "cage", "the eater's rig root")
	var bodies: Dictionary = rig.get("bodies", {})
	eq(bodies.size(), 10, "three neck segments, the flue door and six legs")
	eq(String(bodies.get("neck_1", {}).get("parent", "")), "neck_0", "the neck is a chain (neck_1 on neck_0)")
	eq(String(bodies.get("neck_2", {}).get("parent", "")), "neck_1", "the neck is a chain (neck_2 on neck_1)")
	check("cap" in bodies.get("neck_2", {}).get("include", []), "the cap rides the last neck segment")
	for leg: String in EATER_LEGS:
		eq(String(bodies.get(leg, {}).get("axis", "")), "z", "%s swings on its own hinge" % leg)


func test_reaction_rows() -> void:
	var rx: Dictionary = _json("res://data/creatures/react.json").creatures
	var eater: Dictionary = rx.get("lantern_eater", {})
	eq(String(eater.get("section_matter", {}).get("cap", "")), "bronze", "the eater's cap is bronze")
	eq(String(eater.get("section_matter", {}).get("flue_door", "")), "bronze", "the eater's flue door is bronze")
	for p: String in EATER_LEGS + ["neck_0", "neck_1", "neck_2"]:
		eq(int(eater.get("sever", {}).get(p, 0)), 2, "the eater's %s comes off in two stages" % p)
		check(p in eater.get("loose", []), "the eater's %s swings loose" % p)
	eq(int(eater.get("sever", {}).get("flue_door", 0)), 1, "the flue door comes off at once")
	var bell: Dictionary = rx.get("living_bell", {})
	eq(String(bell.get("interrupt", "")), "shift", "a hit only shifts the bell's ring")
	check("clapper" in bell.get("loose", []), "the clapper swings loose")
	eq(int(bell.get("sever", {}).get("clapper", 0)), 2, "the clapper severs in two stages")
	for id: String in IDS:
		check(rx.has(id), "%s has a reaction row" % id)


func test_gate_lists_the_suites() -> void:
	var gate := FileAccess.get_file_as_string("res://tests/GATE.txt")
	for id: String in IDS:
		check(gate.contains(String(SUITES[id])), "%s's gate suite %s is in tests/GATE.txt" % [id, SUITES[id]])
		check(FileAccess.file_exists("res://tests/%s.gd" % SUITES[id]), "%s exists" % SUITES[id])
