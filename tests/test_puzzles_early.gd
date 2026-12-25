extends "res://tests/puzzle_kit.gd"
## docs/tech/campaign_puzzles.md, chapters 1 to 3: scribe, canal, frost, prism.


func test_the_lamp_and_the_cracked_clasp() -> void:
	var d := await open("scribe")
	var m = d.mystery
	await cast(d, "fire", m.BOOK)
	t.check(not m.loose and m.hot_t > 0.0 and m.remark != "", "heat makes the brass glow, and it holds")
	await cast(d, "earth", m.LAMP)
	t.check(not m.lit and m.tries == 2, "a stone lights no lamp")
	await cast(d, "fire", m.LAMP)
	t.check(m.lit and m.completed < 0.0, "the lamp burns, the book is still shut")
	await cast(d, "earth", m.BOOK)
	t.check(m.loose and m.completed >= 0.0, "a hard blow breaks the cracked clasp and the lit page shows")
	await ends(d)
	await close(d)


func test_the_book_opened_in_the_dark() -> void:
	var d := await open("scribe")
	var m = d.mystery
	await cast(d, "fire", m.BOOK)
	await cast(d, "ice", m.BOOK)
	t.check(m.loose and m.completed < 0.0, "chilled while it is red, the brass cracks; the page stays black")
	await frames(200)
	await cast(d, "water", m.LAMP)
	t.check(m.completed < 0.0, "water lights nothing")
	await cast(d, "lightning", m.LAMP)
	t.check(m.completed >= 0.0, "any heat lights the wick, and the open book needs no second blow")
	await close(d)


func test_a_light_over_the_open_page() -> void:
	var d := await open("scribe")
	var m = d.mystery
	await cast(d, "blades", m.BOOK)
	t.check(m.loose and m.completed < 0.0, "an edge breaks the clasp too")
	await cast(d, "light", m.BOOK)
	t.check(m.completed >= 0.0, "a light held over the page is as good as the lamp")
	await close(d)


func test_the_ink_is_stopped_at_its_source() -> void:
	var d := await open("canal")
	var m = d.mystery
	await cast(d, "water", m.SEED)
	t.check(m.perk_t > 0.0 and m.completed < 0.0, "watered by hand it lifts its head, and droops again")
	await cast(d, "air", m.WHEEL)
	t.check(m.foul_t > 0.0 and m.completed < 0.0, "the wheel pours ink on the seedling while the canal is foul")
	await cast(d, "earth", Vector3(2.3, 0.05, -1.55), "wall")
	t.check(m.blocked and m.plug == "wall", "a wall across the runner stops the ink")
	await cast(d, "telekinesis", m.WHEEL)
	t.check(m.completed >= 0.0, "any push frees the wheel")
	await ends(d)
	await close(d)


func test_the_runner_is_dammed_with_ice_and_a_wall_in_the_clean_canal_dries_it() -> void:
	var d := await open("canal")
	var m = d.mystery
	await cast(d, "ice", m.GRATE)
	t.check(m.blocked and m.plug == "ice", "ice in the grate stops the ink as well as stone")
	await cast(d, "earth", Vector3(0.3, 0.05, -0.6), "wall")
	t.check(m.dry() and m.completed < 0.0, "a wall across the clean canal leaves the bed dry")
	await frames(700)
	await solve(d)
	t.check(m.completed >= 0.0, "then the wheel waters the plant")
	await close(d)


func test_the_circuit_is_closed_before_the_storm_is_called() -> void:
	var d := await open("frost")
	var m = d.mystery
	await cast(d, "lightning", m.ROD)
	t.check(m.surge_t > 0.0 and not m.surge_through and m.completed < 0.0, "a great spark dies in the same dry gap")
	await cast(d, "ice", m.TROUGH)
	t.check(m.fill == "ice" and not m.closed(), "a spark skids off ice")
	await cast(d, "fire", m.TROUGH)
	t.check(m.fill == "wet" and m.closed(), "melted, the ice is the water that was missing")
	await cast(d, "earth", m.ROD)
	t.check(m.completed < 0.0, "a stone carries no charge")
	await cast(d, "lightning", m.ROD)
	t.check(m.completed >= 0.0, "the charge reaches the dial")
	await ends(d)
	await close(d)


func test_metal_across_the_gap_and_a_boiled_trough() -> void:
	var d := await open("frost")
	var m = d.mystery
	await cast(d, "water", m.TROUGH)
	await cast(d, "fire", m.TROUGH)
	t.check(m.fill == "dry" and m.steam_t > 0.0, "fire boils the trough dry again, and nothing is lost")
	await cast(d, "lightning", m.DIAL)
	t.check(m.jump_t > 0.0 and m.completed < 0.0, "struck itself, the dial only jumps")
	await cast(d, "metal", m.TROUGH)
	t.check(m.closed(), "metal lies across the gap")
	await cast(d, "lightning", m.ROD)
	t.check(m.completed >= 0.0, "and carries the charge")
	await close(d)


func test_two_mirrors_bring_the_moon_to_the_jar() -> void:
	var d := await open("prism")
	var m = d.mystery
	await cast(d, "earth", m.JAR)
	t.check(m.stir_t > 0.0 and m.completed < 0.0, "a blow on the jar turns the cloud over, and it sleeps on")
	await cast(d, "fire", m.LEFT)
	t.eq(m.notch, [0, 0], "heat turns no mirror")
	await cast(d, "earth", m.RIGHT)
	t.eq(m.notch, [0, 2], "a heavy blow turns a mirror two notches")
	await cast(d, "air", m.LEFT)
	t.check(m.notch[0] == 1 and m.completed >= 0.0, "wind is a push as well, and the light is home")
	await ends(d)
	await close(d)


func test_a_light_of_ones_own_through_the_open_side() -> void:
	var d := await open("prism")
	await walk(d, Vector3(-0.6, 0, 4.2))
	await walk(d, Vector3(2.4, 0, 3.6))
	await cast(d, "light", d.mystery.WINDOW)
	t.check(d.mystery.completed >= 0.0, "the jar only wants light, and its right side is open")
	await close(d)
