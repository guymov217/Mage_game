extends "res://tests/mouth_kit.gd"
## The coat must answer a second player's genuinely paid Bolt.
## Existing synthetic contacts remain useful for the re-entry checks.


func test_sail_vs_wizard_bolt() -> void:
	await _wizard_vs_coat("sail_gate")


func test_flank_vs_wizard_bolt() -> void:
	await _wizard_vs_coat("flank_draught")


func test_frozen_vs_wizard_bolt() -> void:
	await _wizard_vs_coat("frozen_gate")


func test_knee_vs_wizard_bolt() -> void:
	await _wizard_vs_coat("kneecap")


func test_pass_vs_wizard_bolt() -> void:
	await _wizard_vs_coat("cover_pass")


func test_edge_vs_wizard_bolt() -> void:
	await _wizard_vs_coat("rear_edge")


func _wizard_vs_coat(id: String) -> void:
	var m := await lab_match(BOOK[id], {"foe": "still", "pairs_both_seats": true})
	await lane(m, 1.61, 5.0)
	var owner := m.wizard(0).f
	var enemy := m.wizard(1).f
	var witness := _watch_sweep(pairs_of(m), m.casters[0], enemy, id, "imbue")
	var c := await cast_pair(m, BOOK[id], "imbue", enemy.torso.global_position, 0.16)
	if t.check(not witness.is_empty() and _story_receipt(c, id, "imbue") and c.source == owner
			and c.lasting and c.coat > 0.0, id + " live paid coat"):
		if not _paid_sweep(witness, m.casters[0], c, id + " Imbue"):
			await Kit.close(self, m)
			return
		await _attack_wearer(m, c, id, witness)
	await Kit.close(self, m)


func _attack_wearer(m: DuelMatch, c: Node, id: String, witness: Dictionary) -> void:
	var ci: CasterInput = m.inputs[1]
	var rival: Caster = m.casters[1]
	var wearer := m.wizard(0).f
	var enemy := m.wizard(1).f
	var previous := rival.events.size()
	var order := GlyphBank.school_of(BOOK[id][0]) + "+" + GlyphBank.school_of(BOOK[id][1])
	var notes: Dictionary = c.told
	var debits: Dictionary = c._given
	var cap: float = c.budget
	var impacts := []
	var returns := []
	var taps := []
	c.body_affected.connect(func(body: Fighter): taps.append(body.get_instance_id()))
	m.court.hits.landed.connect(func(h: HitEvent, body: Fighter, _part: VoxelPart, _res: Dictionary):
		if body == wearer and h.caster_id == enemy.slot and h.school == "earth" and h.momentum() > 0.0:
			impacts.append(Engine.get_physics_frames())
		if body == enemy and h.caster_id == wearer.slot and h.get_meta(&"pair", "") == order:
			returns.append({"at":Engine.get_physics_frames(), "J":h.momentum()}))
	# Prepare exactly one rival input with its own recognizer and hand.
	rival.symbols = ["square"]
	var pen := Guide.GuidePen.new(12)
	pen.direction = Picker.flick("square")
	var how := {"symbols":["square"], "ending":"bolt", "noise":0.0, "size":0.16,
		"speed":1.2, "events":true, "hz":HZ, "screen":get_viewport().get_visible_rect().size}
	var st := practised(rival, ["square"], "bolt", how, pen)
	aim_at(m, wearer.torso.global_position, 1)
	ci.press(ci.wand_hand())
	var point := 1
	var ticks := 0
	while true:
		ticks += 1
		var elapsed := float(ticks) / HZ
		while point < st.size() and st.times[point] <= elapsed:
			ci.look(st.points[point] - st.points[point - 1])
			point += 1
		await frames(1)
		if elapsed >= maxf(st.released_at, st.times[-1]) and point == st.size():
			break
	ci.unpress(ci.wand_hand())
	await Kit.steps(self, 6)
	if not t.check(ci.charged() and is_instance_valid(c) and c.coat > 0.0
			and impacts.is_empty() and returns.is_empty() and taps.is_empty(), id + " quiet until attack"):
		return
	var ev: CastEvent = rival.charge.ev
	aim_at(m, wearer.torso.global_position, 1)
	ci.press(ci.wand_hand())
	await frames(2)
	ci.unpress(ci.wand_hand())
	await Kit.steps(self, 2 * HZ)
	t.check(rival.events.size() == previous + 1 and rival.events.back() == ev
			and ev.stroke != null and ev.slot == enemy.slot and ev.mana_before > ev.mana_after
			and not ev.auto_fired and ev.spec.subject == "earth" and ev.spec.payload == ""
			and ev.spec.form == "bolt" and ev.spec.quality == RecognitionResult.Quality.CLEAN,
			id + " one charged Earth Bolt released by that opponent")
	var target := enemy.get_instance_id()
	var debit := float(debits.get(target, 0.0))
	t.check(not impacts.is_empty() and not returns.is_empty() and int(returns[0].at) > int(impacts[0])
			and float(returns[0].J) > 0.0 and witness.landed and witness.affected and witness.struck.has(target)
			and debit > 0.0 and debit <= cap + 0.001, id + " real landed attack before its own bounded reply")
	t.check(notes.has("shed") and notes.get("returned") == target and notes.get("paid_off") == enemy
			and taps == [target], id + " a single reply to the actual wizard")
