extends Node
## A real drawing in the courtyard, from the wand to a separate wooden screen.
const A := Vector3(6, 0, -7.5)
const B := Vector3(6, 0, 4.5)
var t


func _wait(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _bolt(c: Courtyard, symbol: String, point: Vector3, ignite: Breakable = null) -> void:
	var stroke := StrokeSynth.new(2).draw({"symbol": symbol, "ending": "bolt", "events": true, "hz": 120,
		"polarity": "reversed" if ignite != null else "normal",
		"size": 0.23, "speed": 1.2, "noise": 0.25, "screen": get_viewport().get_visible_rect().size})
	var ci := c.caster
	ci.begin(ci.wand_hand())
	ci.lock_point = point
	ci.wizard.aim_point = point
	for i in range(1, stroke.size()):
		while ci.stroke_time() < stroke.times[i]:
			await _wait(1)
		ci.pen_to(ci.stroke.crosshair + stroke.points[i] - stroke.points[0])
	while ci.stroke_time() < stroke.released_at:
		await _wait(1)
	if ignite != null:
		# Light only at release so the aimed chunk is still there at contact.
		c.matter.contact_prop(ignite, point, "fire")
		t.check(c.matter.prop_state(ignite).burning, "dry wood starts alight")
	ci.release()
	await _wait(107)


func test_fire_on_wood_then_water_makes_a_temporary_cloud() -> void:
	seed(11)
	var c := Courtyard.new()
	add_child(c)
	c.build(true)
	c.wizards.append(Wizard.spawn(c, A, B, Color.STEEL_BLUE, 0, "ice", "Caster", "adept"))
	c.wizards.append(Wizard.spawn(c, B, A, Color.INDIAN_RED, 1, "water", "Defender", "adept"))
	c.play()
	c.caster.frame_clock = true
	var spells := DuelSpells.attach(c)
	var board := c.add_wood_screen(Vector3(6,0,2), 0)
	var ps := c.matter.prop_state(board)
	await _wait(54)
	var point := board.global_position + Vector3.UP
	await _bolt(c, "M", point)
	print("WOOD lit ", ps, " hp ", board.hp)
	t.check(ps.burning and not board.broken, "a fire bolt leaves burning cover standing")
	var before := board.hp
	await _wait(99)
	t.check(board.hp < before and ps["char"] >= 1.0, "fire keeps consuming wood after the carrier is gone")
	if is_instance_valid(c.matter.surface.fires.get(board.pid, {}).get("body")):
		for q: Dictionary in board._chunks:
			if q.alive and (q.c as Vector3).y > 0.75:
				point = board.to_global(q.c)
				break
	await _bolt(c, "wave", point)
	print("WOOD doused ", ps, " clouds ", c.matter.clouds.size())
	t.eq(spells.casts, 2, "two individual drawings")
	t.check(not ps.burning and ps.wet > 0, "an independent water bolt quenches the board")
	if t.check(c.matter.clouds.size() == 1, "one rising steam cloud"):
		var at: Vector3 = c.matter.clouds[0].centre
		t.check(c.matter.obscures(at - Vector3.FORWARD, at + Vector3.FORWARD), "steam locally masks vision")
		t.check(not c.matter.obscures(at + Vector3.RIGHT * 3.0, at + Vector3.RIGHT * 4.0), "the rest of the arena stays clear")
	# The water impact can itself break the remaining cover.
	var consumed := float(ps["char"])
	await _wait(235)
	t.eq(c.matter.clouds.size(), 0, "the sight line clears")
	t.eq(float(ps["char"]), consumed, "no burning after quenching")
	c.queue_free()
	await _wait(4)


func test_reversed_fire_bolt_cools_a_burning_screen() -> void:
	var c := Courtyard.new()
	add_child(c)
	c.build(true)
	c.wizards.append(Wizard.spawn(c, A, B, Color.STEEL_BLUE, 0, "ice", "Caster", "adept"))
	c.play()
	c.caster.frame_clock = true
	DuelSpells.attach(c)
	var board := c.add_wood_screen(Vector3(6,0,2), 0)
	var point := board.global_position + Vector3.UP
	await _wait(54)
	var ps := c.matter.prop_state(board)
	await _bolt(c, "M", point, board)
	if t.check(c.casting.events.size() == 1, "one reversed Bolt"):
		var spec: SpellSpec = c.casting.events[0].spec
		t.check(spec.subject == "fire" and spec.form == "bolt" and spec.heat < 0.0, "read cold fire")
	t.check(not board.broken and not ps.burning and ps.heat == 0.0, "cold fire quenches standing wood")
	c.queue_free()
	await _wait(4)


func test_wet_fuel_and_stone_resist_ignition() -> void:
	var c := Courtyard.new()
	add_child(c)
	c.build(true)
	var b := c.add_wood_screen(Vector3(6,0,2), 0)
	var m := c.matter
	var wall: Breakable = c.low_walls[0]
	m.contact_prop(wall, wall.global_position, "fire")
	t.check(not m.prop_state(wall).burning, "stone never ignites")
	m.contact_prop(b, b.global_position, "water")
	m.contact_prop(b, b.global_position, "fire")
	t.check(not m.prop_state(b).burning, "wet fuel resists a fresh flame")
	t.eq(m.clouds.size(), 1, "the wet surface flashes to steam")
	c.queue_free()
	await _wait(4)
