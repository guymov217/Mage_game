extends Node
## Practice gives the player the unranked forms and a replaceable screen.
var t


func test_practice_selects_real_carriers_and_resets_without_changing_the_duel() -> void:
	var c := Courtyard.open(self, true, true)
	var kit: Variant = preload("res://scripts/ordan/spell_practice.gd").attach(c)
	DuelSpells.attach(c)
	t.eq(c.casting.read_opts().symbols,GlyphShapes.all_symbols(),"no missing schools in direct practice")
	for n in 16:
		await get_tree().physics_frame
	t.eq(c.screens.size(), 1, "one practice board")
	t.check(c.has_node("SchoolMarks") and c.casting.has_meta(&"mark_gate"), "launcher practice can also place a Fire Mark")
	t.check(c.has_node("SchoolTether") and c.casting.has_meta(&"tether_gate"), "launcher accepts Earth Tether")
	t.check(c.has_node("SchoolOrbit") and c.casting.has_meta(&"orbit_gate"), "launcher accepts Ice Orbit")
	var slate := preload("res://scripts/ordan/book/lab_slate.gd")
	for i in slate.ENDING.size():
		var r := c.casting.recognizer.recognize(slate.example(i), c.casting.read_opts())
		t.eq(r.ending, slate.ENDING[i], "demonstrated ending")
		t.check(c.casting.form_allowed(r.ending, r), "the displayed path actually works")
	var ray := c.magister.aim_hit()
	t.check(ray.collider == c.screens[0], "the default view targets the wooden screen")
	t.check(absf(ray.point.y - 0.9) < 0.35, "the reticle starts near the centre of the wood")
	t.check(c.casting.forms_allowed.is_empty(), "practice permits Raise and Imbue")
	t.eq(c.wizards[0].get_meta("practice_imbue"), "body", "default body coating")
	var key := InputEventKey.new()
	key.keycode = KEY_V
	key.pressed = true
	kit._unhandled_key_input(key)
	t.eq(c.wizards[0].get_meta("practice_imbue"), "wand", "a wand can be selected")
	kit._unhandled_key_input(key)
	t.eq(c.wizards[0].get_meta("practice_imbue"), "item", "the free hand takes a practice weapon")
	t.check(is_instance_valid(kit.club) and kit.club == c.wizards[0].f.weapons.get("L"), "the real left hand carries it")
	c.queue_free()
	for n in 4:
		await get_tree().physics_frame
	var normal := Courtyard.open(self, true)
	t.check(normal.screens.is_empty() and not normal.wizards[0].has_meta("practice_imbue"), "a normal yard has no practice equipment")
	t.check("raise" not in Tuning.arr("duel.forms") and "imbue" not in Tuning.arr("duel.forms"), "duel rules unchanged")
	normal.queue_free()
	for n in 4:
		await get_tree().physics_frame


func test_left_handed_practice_temporarily_moves_the_wand_and_releases_the_club() -> void:
	var c := Courtyard.open(self, true, true)
	var kit: Variant = preload("res://scripts/ordan/spell_practice.gd").attach(c)
	var w: Wizard = c.wizards[0]
	c.caster.dominant_hand = Stroke.Hand.LEFT
	for n in 16:
		await get_tree().physics_frame
	var wand := w.held_wand()
	t.eq(w.wand_side(), "L", "left-handed preference applied")
	var key := InputEventKey.new()
	key.keycode = KEY_V
	key.pressed = true
	kit._unhandled_key_input(key)
	kit._unhandled_key_input(key)
	for n in 6:
		await get_tree().physics_frame
	t.check(w.f.weapons.R == wand and w.f.weapons.L == kit.club, "actual wand on R while the left hand trains")
	t.eq(c.caster.wand_hand(), Stroke.Hand.RIGHT, "the club never becomes the casting hand")
	t.eq(w._stance.off.y, Tuning.f("wizard.stance_main_y"), "club held up after changing hands")
	var club: Weapon = kit.club
	kit._unhandled_key_input(key)
	for n in 6:
		await get_tree().physics_frame
	t.check(not is_instance_valid(club) and w.f.weapons.R == null, "no loose training weapon")
	t.check(w.held_wand() == wand and w.wand_side() == "L", "return the same wand to the original hand")
	t.check(c.caster.swap_hand(), "J has a free hand again")
	kit._unhandled_key_input(key)
	t.eq(kit.index, 0, "V cannot change equipment midway through J")
	for n in ceili(Tuning.f("casting.hand_swap_s") * Engine.physics_ticks_per_second) + 4:
		await get_tree().physics_frame
	t.check(w.held_wand() == wand and w.wand_side() == "R", "manual hand swap completed")
	c.queue_free()
	for n in 4:
		await get_tree().physics_frame
