extends Node
## The Lantern Eater on the framework (docs/bestiary/lantern_eater.md 9; scripts/creatures/bestiary/lantern_eater.gd), its new body
## (a lantern cage on six wick-legs with a chimney-neck) in the real trial room:
## - test_eater_body: the model is wider than tall and never upright; the rig has the cage root, three neck segments, the flue door and
##   six legs; the react row lists the legs and the neck as severable in two stages
## - test_eater_snuff: after the 0.8 s tell the lights within 7 m go to 0.1 (the "dark" status) for snuff_s; a light spell inside ends
##   the dark and exposes it 4 s
## - test_eater_gulp: a charged orb held within 2.4 m is gulped after >= 0.3 s; a glyph being drawn is never touched; a fire orb exposes it
## - test_eater_damage: the light rule: the same blow wears it x0.35 in its dark, x0.7 lit, x1.5 exposed; it dies by plain damage lit
## - test_eater_anim: every attack's track: the last anticipation key equals its tell on every tier; only the hold stretches

var t


func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _room() -> CreatureDirector:
	var d := CreatureDirector.open(self, CreatureDirector.index_of("lantern_eater"), true)
	d.yard.caster.frame_clock = true
	d.caster.show_placeholder = false
	await _steps(3)
	return d


func test_eater_body() -> void:
	var cat: Array = JSON.parse_string(FileAccess.get_file_as_string("res://art/creatures/catalog.json"))
	var row: Dictionary = {}
	for r: Dictionary in cat:
		if r.id == "lantern_eater":
			row = r
	var s: Array = row.get("size_m", [0, 0, 0])
	t.check(float(s[0]) > float(s[1]) and float(s[2]) > float(s[1]), "wider and longer than tall (%s): never upright" % [s])
	for p: String in ["cage", "heart", "neck_0", "neck_1", "neck_2", "cap", "flue_door", "leg_fl", "leg_ml", "leg_bl", "leg_fr", "leg_mr", "leg_br"]:
		t.check(p in row.get("parts", []), "the model has its %s" % p)
	for p: String in ["cowl", "cloak", "shroud", "reaching", "snuffed_lantern", "hood_tip"]:
		t.check(not p in row.get("parts", []), "no %s (no cloak, hood or robe)" % p)
	var j: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/creatures/joints.json"))
	var rig: Dictionary = j.models.lantern_eater
	t.eq(rig.root, "cage", "the cage is the rig's root")
	t.eq((rig.bodies as Dictionary).size(), 10, "three neck segments, the flue door and six legs are its jointed bodies")
	var rx: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/creatures/react.json")).creatures.lantern_eater
	t.eq(int(rx.sever.get("leg_fl", 0)), 2, "a leg comes off in two stages")
	t.eq(int(rx.sever.get("neck_1", 0)), 2, "a neck segment comes off in two stages")


func test_eater_snuff() -> void:
	var d := await _room()
	var a: Creature = d.active[0]
	var tell := -1.0
	var dark_at := -1.0
	for i in 120 * 3:
		await get_tree().physics_frame
		if tell < 0.0 and not a.moves.cur.is_empty() and String(a.moves.cur.id) == "snuff":
			tell = a.age
		if tell >= 0.0 and d.has_effect("dark"):
			dark_at = a.age
			break
	t.check(tell >= 0.0 and dark_at >= 0.0, "it snuffs the lights")
	t.check(absf(dark_at - tell - 0.8) <= 0.03, "after the 0.8 s tell (%.3f s)" % (dark_at - tell))
	t.check(bool(a.brain.call("in_dark")), "its own dark")
	a.brain.call("cast", a, "light", "bolt", 1.0, a.pos(), "")
	t.check(not d.has_effect("dark"), "a light spell inside ends the dark")
	t.check(float(a.memory.get("exposed_until", -1.0)) - a.age > 3.9, "and exposes it 4 s")
	d.yard.queue_free()


func test_eater_gulp() -> void:
	var d := await _room()
	var a: Creature = d.active[0]
	# the wizard's wand tip 1.5 m from its cap
	var cap := a.part_target("cap")
	var w := d.wizard.f
	var off := cap + (d.hand() - cap).normalized() * 1.5 - d.hand()
	off.y = 0.0
	for p: VoxelPart in w.parts:
		if is_instance_valid(p):
			p.global_position += off
	a.moves.interrupt("test")
	a.moves.cur = {}
	a.moves.ready_at["snuff"] = 1e9
	a.moves.ready_at["cage_drop"] = 1e9
	d.set_meta("held_orb", {"school": "fire", "charge": 2.0, "size": "medium"})
	var tell_at := -1.0
	var gone_at := -1.0
	for i in 120 * 3:
		await get_tree().physics_frame
		if tell_at < 0.0 and not a.moves.cur.is_empty() and String(a.moves.cur.id) == "orb_gulp":
			tell_at = a.age
		if (d.get_meta("held_orb") as Dictionary).is_empty():
			gone_at = a.age
			break
	t.check(gone_at > 0.0 and tell_at >= 0.0, "a held orb within 2.4 m is gulped")
	t.check(gone_at - tell_at >= 0.3, "after a tell of >= 0.3 s (%.2f s)" % (gone_at - tell_at))
	t.check(float(a.memory.get("exposed_until", -1.0)) > a.age, "a fire orb poisons it: exposed")
	# a glyph being drawn is never touched (it only takes held orbs)
	if a.moves.busy():
		a.moves.interrupt("test")   # (the first gulp's recovery ends: only a new gulp counts)
	a.moves.cur = {}
	a.moves.ready_at["orb_gulp"] = 0.0
	a.memory.exposed_until = -1.0
	d.yard.caster.begin(d.yard.caster.wand_hand())
	var gulped := false
	for i in 120:
		await get_tree().physics_frame
		if not a.moves.cur.is_empty() and String(a.moves.cur.id) == "orb_gulp":
			gulped = true
	t.check(d.drawing() and not gulped, "a glyph being drawn is never gulped (drawing %s, gulped %s)" % [str(d.drawing()), str(gulped)])
	d.yard.caster.release()
	d.yard.queue_free()


func test_eater_damage() -> void:
	var d := await _room()
	var a: Creature = d.active[0]
	a.stagger = 600.0
	var k_dark: float
	var k_lit: float
	var k_exp: float
	a.brain.set("dark_until", a.age + 100.0)
	k_dark = float(a.brain.call("light_k"))
	a.brain.set("dark_until", -1.0)
	k_lit = float(a.brain.call("light_k"))
	a.memory.exposed_until = a.age + 100.0
	k_exp = float(a.brain.call("light_k"))
	t.eq([k_dark, k_lit, k_exp], [0.35, 0.7, 1.5], "damage x0.35 in its dark, x0.7 lit, x1.5 exposed")
	a.memory.exposed_until = -1.0
	a.brain.call("_take")
	var w0 := float(a.memory.wear)
	d.impact(a, "earth", "bolt", 1.0, a.part_target("cage"), Vector3.RIGHT, "", "cage", 41)
	t.check(float(a.memory.wear) > w0, "a lit hit wears it (no immunity)")
	var lit := float(a.memory.wear) - w0
	for i in 40:
		if not a.alive:
			break
		d.impact(a, "earth", "bolt", 1.0, a.part_target("cage"), Vector3.RIGHT, "", "cage", 50 + i)
	await _steps(2)
	t.check(not a.alive, "it dies by plain damage in lit air (wear %.2f, one lit blow %.3f)" % [float(a.memory.wear), lit])
	d.yard.queue_free()


func test_eater_anim() -> void:
	var Kit := load("res://scripts/creatures/bestiary/beast_kit_b.gd")
	var d := await _room()
	var a: Creature = d.active[0]
	for tier: String in ["trials", "easy", "normal", "hard"]:
		a.memory.difficulty = tier
		for id: String in ["snuff", "orb_gulp", "soot_breath", "cage_drop"]:
			var T: float = Kit.tell_for(a, id)
			var tr: Dictionary = Kit.stretch(Kit.dig(a.def.raw, "attacks.%s.anim" % id), T)
			t.check(T >= 0.3 and absf(float((tr.anticipation as Array).back().t) - T) < 0.0001 and float(tr.hold[1]) >= float(tr.hold[0]),
				"%s %s: the last anticipation key equals its tell %.2f s and the hold survives" % [tier, id, T])
	t.check(absf(Kit.tell_for(a, "orb_gulp") - 0.45) < 0.0001, "hard's gulp tell is 0.45 s")
	d.yard.queue_free()
