extends Node
## Sound twice in a friends' room: a corked wand. No drawing and no click; he walks, dashes and wards, and the Ward pops it,
## in the last seconds of a round too, because there the Wards are not sealed here.
const Kit := preload("res://tests/duel_c_kit.gd")
const Room := preload("res://tests/friends_kit.gd")
const World := preload("res://scripts/duel/duel_world.gd")
const Pose := preload("res://scripts/duel/duel_pose.gd")
const Commands := preload("res://scripts/duel/duel_commands.gd")
var t


func _put(m: DuelMatch) -> void:
	for w: Wizard in m.court.wizards:
		Room.put(m, w.slot, m.court.spawns[w.slot].position)
	Room.put(m, 1, Vector3(1.6, 0, 0.0))
	Room.put(m, 3, Vector3(1.6, 0, 4.6))
	Room.put(m, 2, Vector3(-2.6, 0, 1.0))
	await Kit.steps(self, 60)


func _cork(m: DuelMatch, seat: int) -> bool:
	var ev := await Room.cast(self, m, seat, ["sound", "sound"], "bolt", m.wizard(1).f.torso.global_position)
	if not t.check(ev != null and ev.spec.subject == "sound" and ev.spec.payload == "sound", "seat %d draws it" % seat):
		return false
	for i in 90:
		await Kit.steps(self, 1)
		if Room.home(m).cork_left(1) > 0.0:
			return true
	return false


func test_corked_he_moves_wards_and_is_free() -> void:
	var m := await Room.room(self, {"seed":61})
	await _put(m)
	var ci: CasterInput = m.inputs[1]
	var cs: Caster = m.casters[1]
	# He has a spell waiting at the tip.
	var st := Room.stroke(m, 1, ["fire"], "bolt")
	cs.pool.mana = Tuning.f("mana.max")
	await Room.draw(self, m, 1, st)
	cs.charge_max_s = 30.0
	t.check(cs.charge != null, "he has a spell waiting")
	if t.check(await _cork(m, 3), "his wand is corked"):
		var home := Room.home(m)
		var span: float = home.cork_left(1)
		t.check(not cs.fire() and cs.charge != null, "no click lets it out")
		t.check(not ci.can_begin(ci.wand_hand()) and span < 1.6, "and he cannot draw (%.2f s)" % span)
		m.cams[1].yaw = 0.0
		ci.move_axis = Vector2(1, 0)
		var at := m.wizard(1).f.torso.global_position
		await Kit.steps(self, 40)
		ci.move_axis = Vector2.ZERO
		t.check(m.wizard(1).f.torso.global_position.distance_to(at) > 0.2, "he walks")
		t.check(home.cork_left(1) > 0.0, "it is still in")
		ci.press(1 - ci.wand_hand())
		await Kit.steps(self, 4)
		t.check(DuelWard.held(m.wizard(1)) and home.cork_left(1) == 0.0, "his Ward pops it")
		ci.unpress(1 - ci.wand_hand())
		await Kit.steps(self, 6)
		t.check(cs.fire({"point":Vector3(4, 1, -6)}), "and his click is his own again")
		# Another foe's cork right after it finds him free of it.
		t.check(not await _cork(m, 2), "a second one does not follow the first")
	await Kit.close(self, m)


func test_the_stored_spell_still_leaves_by_itself() -> void:
	var m := await Room.room(self, {"seed":62})
	await _put(m)
	var cs: Caster = m.casters[1]
	var st := Room.stroke(m, 1, ["fire"], "bolt")
	cs.pool.mana = Tuning.f("mana.max")
	await Room.draw(self, m, 1, st)
	if t.check(cs.charge != null and await _cork(m, 3), "corked with a spell waiting"):
		var how := []
		cs.charge_ended.connect(func(_ev, h): how.append(h))
		cs.charge.duration_s = 0.0
		cs.charge_max_s = 0.1
		for i in 60:
			await Kit.steps(self, 1)
			if not how.is_empty():
				break
		t.check(how == ["auto"] and Room.home(m).cork_left(1) > 0.0, "it goes by its own time, cork or no cork (%s)" % [how])
	await Kit.close(self, m)


func test_the_last_seconds() -> void:
	for on: bool in [true, false]:
		var m := await Room.room(self, {"seed":63, "round_s":9.0, "final_test_at_s":3.0, "first_matches":true, "full_magic":on})
		t.check(await Kit.wait_phase(self, m, "final_test", 700), "the last seconds")
		await Kit.steps(self, 5)
		t.eq(DuelWard.of(m.wizard(1)).sealed, not on, "the Ward is %s" % ("open" if on else "sealed"))
		t.check(m.casters[1].pool.final_test, "the mana flows faster either way")
		var ci: CasterInput = m.inputs[1]
		ci.press(1 - ci.wand_hand())
		await Kit.steps(self, 4)
		t.eq(DuelWard.held(m.wizard(1)), on, "he raises it" if on else "he cannot raise it")
		ci.unpress(1 - ci.wand_hand())
		await Kit.close(self, m)


func test_the_guests_own_pen_waits_too() -> void:
	var g := Kit.start(self, {"mode":"net", "party":true, "replica":true, "full_magic":true, "players":3, "arena":"lake", "local_slot":1, "seed":64})
	Pose.new().freeze(g, 1)
	var world := World.new()
	world.bind(g, false)
	t.check(not g.wards_seal(), "the guest knows that the Wards stay open")
	var pen := Commands.new()
	var ci: CasterInput = g.inputs[1]
	pen.wand = ci.wand_hand()
	var down := InputEventMouseButton.new()
	for button in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		if ci.hand_of_button(button, pen.wand) == pen.wand:
			down.button_index = button
	down.pressed = true
	var up := down.duplicate()
	up.pressed = false
	t.check(world.apply([["cork", 1, 1.2]]), "the word comes")
	pen.input(down, ci)
	t.check(pen._pen < 0, "no line begins on his screen")
	pen.input(up, ci)
	t.check(world.apply([["cork", 1, 0.0]]), "and that it is out")
	pen.input(down, ci)
	t.check(pen._pen >= 0, "now it begins")
	# And moths that take the line take it here as well.
	t.check(world.apply([["pen", 1]]), "the moths have it")
	var move := InputEventMouseMotion.new()
	move.relative = Vector2(3, 0)
	pen.input(move, ci)
	t.check(pen._pen < 0, "the line ends on his own screen")
	pen.input(up, ci)
	pen.input(down, ci)
	t.check(pen._pen >= 0, "and he can begin again at once")
	pen.input(up, ci)
	await Kit.close(self, g)
