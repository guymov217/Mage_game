extends "res://tests/puzzle_kit.gd"
## docs/tech/campaign_puzzles.md, chapters 4 to 6: lift, seal, bones, sluice, eyes, loom.


func test_the_letter_is_made_light_and_pushed_from_its_far_side() -> void:
	var d := await open("lift")
	var m = d.mystery
	await cast(d, "telekinesis", m.HOME)
	t.check(m.grind_t > 0.0 and not m.light(), "as it stands, a push only grinds it in its plinth")
	await cast(d, "levitation", m.HOME, "bolt", "", 0.31, 160)
	t.check(m.light() and m.at.y > 2.2, "without its weight it rises to the height of the frame")
	await cast(d, "telekinesis", m.at, "bolt", "", 0.31, 84)
	t.check(m.push_t > 0.0 and m.completed < 0.0, "pushed from the front it drifts away")
	await frames(560)
	t.check(m.completed < 0.0 and Vector2(m.at.x - m.HOME.x, m.at.z - m.HOME.z).length() < 0.2, "and comes home")
	await walk(d, m.answer().from)
	await cast(d, "air", m.at, "bolt", "", 0.31, 200)
	t.check(m.completed >= 0.0, "any push from its far side sends it into the frame")
	await ends(d)
	await close(d)


func test_a_pillar_lifts_the_letter_as_well() -> void:
	var d := await open("lift")
	var m = d.mystery
	await cast(d, "earth", Vector3(m.HOME.x, 0.3, m.HOME.z), "raise", "", 0.31, 200)
	t.check(m.light(), "stone raised under the letter carries its weight")
	await close(d)
	d = await open("lift")
	m = d.mystery
	await cast(d, "size", m.HOME)
	t.check(m.small_t > 0.0 and not m.light(), "made small it is still stone, and grows back")
	await cast(d, "gravity", m.HOME)
	t.check(m.light(), "gravity takes hold of its weight too")
	await solve(d)
	t.check(m.completed >= 0.0, "")
	await close(d)


func test_what_lies_on_top_comes_off_first() -> void:
	var d := await open("seal")
	var m = d.mystery
	await cast(d, "blades", m._bare(2))
	t.check(m.knit == 2 and m.left.size() == 4, "cut under another, a ribbon is drawn tight and knits")
	await cast(d, "water", m._bare(0))
	t.eq(m.left.size(), 4, "water does nothing to silk")
	await cast(d, "blades", m._bare(0))
	t.eq(m.left, [1, 2, 3], "the ribbon over all the others comes off")
	await cast(d, "telekinesis", m._bare(1))
	t.eq(m.left, [2, 3], "a loose one can be pulled")
	await cast(d, "fire", m._bare(2))
	t.check(m.left.size() == 1 and m.burnt[2], "or burnt")
	await cast(d, "blades", m._bare(3))
	t.check(m.completed >= 0.0, "the book is free")
	await ends(d)
	await close(d)


func test_the_bones_the_feathers_and_the_wind() -> void:
	var d := await open("bones")
	var m = d.mystery
	await cast(d, "life", m.PERCH)
	t.check(m.state == m.PILE and m.moss_t > 0.0, "growth on loose bones is only moss")
	await cast(d, "telekinesis", m.PERCH)
	t.check(m.held() and m.state == m.PILE, "a grip holds them together for as long as it lasts")
	await cast(d, "necromancy", m.PERCH)
	t.eq(m.state, m.BARE, "awake, they stay together")
	await cast(d, "air", m.PERCH)
	t.check(m.state == m.BARE and m.fall_t > 0.0, "wind blows straight through bare ribs")
	await cast(d, "nature", m.PERCH)
	t.eq(m.state, m.FEATHERED, "anything that grows covers the wings")
	await frames(120)
	t.check(m.completed < 0.0, "there is no wind down here, so it waits")
	await cast(d, "air", m.PERCH)
	t.check(m.completed >= 0.0, "wind under real wings")
	await ends(d)
	await close(d)


func test_weight_that_stays_in_the_pan() -> void:
	var d := await open("sluice")
	var m = d.mystery
	await cast(d, "water", m.PAN)
	t.check(m.wet_t > 0.0 and m.completed < 0.0, "water weighs the pan down")
	await frames(400)
	t.check(m.load_now() == 0.0, "and runs out through the holes")
	await cast(d, "ice", m.PAN)
	await cast(d, "fire", m.PAN)
	t.eq(m.stones.size(), 0, "ice melts out of it")
	await cast(d, "air", m.GATE)
	t.check(m.push_t > 0.0 and m.completed < 0.0, "a push only rattles the gate")
	await cast(d, "metal", m.PAN)
	t.eq(m.stones.size(), 2, "metal is heavy")
	await cast(d, "earth", m._pan.position)
	await frames(200)
	t.check(m.completed >= 0.0, "enough weight that stays lifts the gate")
	await ends(d)
	await close(d)


func test_a_lighter_gate_or_a_pillar_under_it() -> void:
	var d := await open("sluice")
	var m = d.mystery
	await cast(d, "earth", m.PAN)
	await cast(d, "levitation", m.GATE)
	t.check(m.completed >= 0.0, "one stone outweighs a gate made light")
	await close(d)
	d = await open("sluice")
	m = d.mystery
	await cast(d, "earth", Vector3(m.GATE.x - 0.4, 0.05, m.GATE.z), "raise", "", 0.31, 200)
	t.check(m.completed >= 0.0, "stone raised under the gate carries it up")
	await close(d)


func test_the_moth_goes_to_the_brightest_light() -> void:
	var d := await open("eyes")
	var m = d.mystery
	var seen := {}
	for i in 90:
		await frames(8)
		seen[m.goal] = true
	t.check(seen.has(0) and seen.has(1) and not seen.has(3), "left alone, it leaves the guttering lamp for the next brightest and comes back")
	await cast(d, "fire", m.BOWL)
	await frames(240)
	t.check(m.bowl > 0.0 and m.completed < 0.0, "one flame in the bowl is dimmer than the lamps")
	await cast(d, "air", m.moth)
	t.check(m.completed < 0.0, "chasing the moth only scares it")
	for school in ["water", "shadow", "earth"]:
		for i in 3:
			if m.bright[i] > 0.0:
				await cast(d, school, m.LAMPS[i])
				break
	t.eq(m.bright, [0.0, 0.0, 0.0], "water, shadow and stone put lamps out")
	await frames(500)
	t.check(m.completed >= 0.0, "the bowl is the brightest light left, and the moth comes to the eye")
	await ends(d)
	await close(d)


func test_a_light_that_outshines_every_lamp() -> void:
	var d := await open("eyes")
	await cast(d, "light", d.mystery.BOWL, "bolt", "", 0.31, 480)
	t.check(d.mystery.completed >= 0.0, "nothing has to go out if the bowl is bright enough")
	await close(d)


func test_silk_stops_what_is_thrown() -> void:
	var d := await open("loom")
	var m = d.mystery
	await cast(d, "fire", m.BRAZIERS[0])
	t.check(m.back_t[0] > 0.0 and not m.lit[0], "a bolt from outside is flung back")
	await cast(d, "fire", d.player() + Vector3.RIGHT * 2.0, "imbue")
	t.check(m.carrying() and not m.lit[0], "a mantle far away lights nothing")
	await walk(d, m.BRAZIERS[0] * Vector3(1, 0, 1) + Vector3.LEFT * 0.85)
	t.check(m.lit[0], "worn through the threads, it does")
	await walk(d, m.BRAZIERS[1] * Vector3(1, 0, 1) + Vector3.LEFT * 0.85)
	if not m.lit[1]:
		await cast(d, "fire", m.BRAZIERS[1])
	t.check(m.completed >= 0.0, "inside the veil any flame will do")
	await ends(d)
	await close(d)


func test_a_living_flame_passes_the_silk() -> void:
	var d := await open("loom")
	var m = d.mystery
	await cast(d, "beasts", m.BRAZIERS[0], "bolt", "fire")
	t.check(m.lit[0], "the silk lets the living through, and this fire is alive")
	await close(d)
