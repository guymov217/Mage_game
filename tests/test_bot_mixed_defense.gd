extends Node
## Live coloured traces and trails go through the eyes' reaction queue.
## Force a successful read only in this controller test. The pure suite
## checks the real probability on every tier.

const Kit := preload("res://tests/duel_c_kit.gd")
var t


func test_seen_colours_are_a_clue_only_while_visible() -> void:
	var m := Kit.start(self)
	await Kit.fight(self, m)
	var watcher: CasterInput = m.inputs[0]
	var foe: CasterInput = m.inputs[1]
	var eyes := BotEyes.new(0.0)
	eyes.enemy_input = foe
	var red := Caster.school_color("fire")
	var blue := Caster.school_color("water")
	t.eq(eyes.ink_pair([red, red]), "", "a repeated flick colour alone is ambiguous")
	t.eq(eyes.ink_pair([red, red, blue]), "fire+water", "first distinct colours in order")
	# Lift the trace above the fountain. The watcher has a clear line to
	# the drawn marks without gaining access to the opponent's stroke.
	var tr := WandTrace.new()
	foe.trace = tr
	foe.add_child(tr)
	tr.global_position = foe.wizard.tip() + Vector3.UP
	tr.part_starts.append(1)
	tr.part_colors.append_array([blue, red])
	tr.hide()
	eyes.see(m.court, watcher, 0.0)
	var hidden: Dictionary = eyes.buffer.back().foe
	t.check(not hidden.get("drawing", false) and hidden.get("pair", "") == "", "no tell from hidden ink")
	tr.show()
	eyes.see(m.court, watcher, 0.01)
	var shown: Dictionary = eyes.buffer.back().foe
	t.eq(shown.get("pair", ""), "water+fire", "visible trace order")
	tr.part_colors.reverse()
	t.eq(shown.get("pair", ""), "water+fire", "later colours do not change a queued sighting")
	foe.trace = null
	tr.queue_free()
	await Kit.close(self, m)


func test_mixed_trail_causes_one_delayed_evasion() -> void:
	var m := Kit.start(self)
	await Kit.fight(self, m)
	var rank := BotBrain.tier(Tuning.value("bot.tiers"), 5)
	rank.merge({"read_p": 1.0, "ward_p": 0.0, "dodge_p": 0.0}, true)
	var b := DuelBot.drive(m.court, m.inputs[1].caster, 5, 204, rank)
	b.set_physics_process(false)
	b._next_walk = INF
	b._next_attack = INF
	var at := b.wizard.f.torso.global_position
	var dir := m.wizard(0).f.torso.global_position.direction_to(at)
	# On this side of the fountain. Slow the live missile to keep it in
	# view for several frames beyond the decision, checking for rerolls.
	var vd := SpellPresenter.director(m.court)
	var fx := SpellPresenter.play(vd, "bolt", {"school": "fire", "variant": "mix:water",
		"from": at - dir * 3.0, "to": at, "caster_fighter": m.wizard(0).f})
	await Kit.steps(self, 4)
	if not t.check(fx.piece != null and fx.piece.in_flight(), "a moving, visible Bolt"):
		await Kit.close(self, m)
		return
	fx.piece.vel = dir * 3.0
	t.eq(BotEyes._trail_pair(fx.piece), "fire+water", "matching visible trailer")
	fx.hide()
	t.eq(BotEyes._trail_pair(fx.piece), "", "hidden trail reveals no second school")
	fx.show()
	b.set_physics_process(true)
	var hz := Engine.physics_ticks_per_second
	var delay := float(rank.reaction_s)
	await Kit.steps(self, ceili(delay * hz))
	t.check(b.history.is_empty() and b.input.move_axis == Vector2.ZERO, "no early reaction")
	await Kit.steps(self, 12)
	var changes := b.history.filter(func(entry: Dictionary): return entry.what == "evade")
	if t.check(changes.size() == 1, "one escape for a sustained visible threat"):
		var action: Dictionary = changes[0]
		t.check(float(action.t) >= float(action.seen_at) + delay - 1e-6, "delayed snapshot")
		t.eq(action.pair, "fire+water", "the trail's order reached the controller")
		t.check(b.input.move_axis.y < 0.0 and absf(b.input.move_axis.x) > 0.0, "retreat diagonally from the cloud")
		t.check(b.wizard.move_world.dot(b.cam.flat_forward()) < 0.0, "real backwards movement command")
	await Kit.close(self, m)
