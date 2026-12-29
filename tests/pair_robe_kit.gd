extends "res://tests/pair_wave_kit.gd"
## Complete the beast sweep with an Imbue drawn toward the player's
## own body on the room camera. Both paths use CreatureDirector.open and
## its live Caster, recognizer and projectile room, just as the campaign
## does. No headless-only glyph choices, direct launch or fake payment.


## Downburst drops from overhead. For a frontal Ward exercise require
## the same incoming physical carrier in both possible backstop pools.
## Only set the room seed. The real opposing caster still buys the roll.
func frontal_gust_seed() -> int:
	const Roll := preload("res://scripts/duel/pairs/gust_lots.gd")
	var fresh := Pairs.new()
	var turn: int = fresh.serial + 1
	fresh.free()
	var lane_open := Roll.choices(Pairs.table(), "bolt", true, false)
	var lane_wall := Roll.choices(Pairs.table(), "bolt", true, true)
	for pick in range(1, 8001):
		var card: String = Roll.draw(lane_open, turn, pick, true, "bolt").tickets[0].id
		if card in ["air", "metal", "ice", "earth"] and Roll.draw(lane_wall, turn, pick, true, "bolt").tickets[0].id == card:
			return pick
	t.check(false, "no frontal gust in both pools")
	return -1


func coat_in_room(d: CreatureDirector, a: Creature, symbols: Array, first_tick := false) -> Node:
	var ci := d.yard.caster
	look(d, a.pos())
	var recipe := {"symbols": symbols, "ending": "imbue", "noise": 0.0, "size": 0.16, "speed": 1.2,
		"comma_s": 0.55, "events": true, "hz": HZ, "screen": get_viewport().get_visible_rect().size}
	for i in 32:
		var pen := HookPen.new(first_hand + i)
		pen.body = ci.cam.unproject_position(d.wizard.f.torso.global_position)
		var path := pen.draw(recipe)
		var shift := path.crosshair - path.points[0]
		for j in path.points.size():
			path.points[j] += shift
		var preview := d.caster.recognizer.recognize(path, d.caster.read_opts())
		if preview.quality != RecognitionResult.Quality.CLEAN or preview.ending != "imbue" or preview.glyphs.map(func(g): return g.symbol) != symbols:
			continue
		if first_tick:
			# Use the same first qualified hand and the same mouse deltas.
			# An incorrect live stroke remains a failure.
			var cursor := d.caster.events.size()
			await draw_wall_grid([ci], [path])
			if not t.check(_grid_receipt(ci, path, symbols, first_hand+i, cursor, "imbue"), "first paid crowded Imbue"):
				return null
			await Kit.steps(self, 3)
			return pairs_in(d).last
		await draw(d.yard, path, ci.wand_hand())
		if ci.charged():
			d.caster.drop_charge("dropped")
		await Kit.steps(self, 3)
		if is_instance_valid(pairs_in(d).last) and pairs_in(d).last.spec.form == "imbue":
			return pairs_in(d).last
		await Kit.steps(self, 38)
	return null


# Blood replaces rather than supplements mana on a blood-first cast
# and on the two dedicated blood mantles. Verify the full arm charge
# from the actual receipt, independent of any visual activation.
func _story_receipt(c: Node, id: String, form: String) -> bool:
	if not is_instance_valid(c) or c.ev.stroke == null or c.spec.form != form or not c.home.room.spent(c.ev):
		return false
	if c.spec.subject != GlyphBank.school_of(BOOK[id][0]) or c.spec.payload != GlyphBank.school_of(BOOK[id][1]):
		return false
	var coating: bool = form == "imbue" and c.spec.subject in ["water", "earth"] and c.spec.payload == "blood"
	if c.spec.subject != "blood" and not coating:
		return c.ev.mana_after < c.ev.mana_before
	var ex := Grammar.extras(c.spec)
	var price := Tuning.f("blood.debt_rate")
	for factor: Variant in ex.cost_parts.values():
		price *= float(factor)
	if id == "blood_hound":
		var base := float(ex.cost_parts.base)
		var blood := price * float(Grammar.school("blood").base_cost) / base
		var mana := (price - blood) / Tuning.f("blood.debt_rate")
		return ex.paid_in_blood and ex.get("hound_price", false) and blood > 0.0 and mana > 0.0 \
			and is_equal_approx(float(c.ev.blood_debt), blood) and is_equal_approx(float(c.spec.blood_debt), blood) \
			and is_equal_approx(float(c.spec.mana_cost), mana) and is_equal_approx(float(c.ev.mana_before - c.ev.mana_after), mana) \
			and is_equal_approx(float(c.ev.wound_bleed), blood * Tuning.f("blood.debt_bleed_per_mana"))
	return ex.paid_in_blood and price > 0.0 and is_equal_approx(float(c.ev.blood_debt), price) \
		and is_equal_approx(float(c.spec.blood_debt), price) and is_zero_approx(float(c.spec.mana_cost)) \
		and is_equal_approx(float(c.ev.mana_before), float(c.ev.mana_after)) \
		and is_equal_approx(float(c.ev.wound_bleed), price * Tuning.f("blood.debt_bleed_per_mana"))


func beast_bolt_and_coat(id: String) -> void:
	for form: String in ["bolt", "imbue"]:
		if not _be_diagnostic_form(id, "toad", form):
			continue
		var d := await room("alchemy_toad")
		var a: Creature = d.active[0]
		var cells: int = a.visual.cell_count()
		var c := await coat_in_room(d, a, BOOK[id]) if form == "imbue" else await cast_at(d, a, BOOK[id])
		if t.check(_story_receipt(c, id, form), id + " paid " + form + " in a real creature room"):
			if form == "bolt":
				var marks: Dictionary = c.told
				# The creature director lands the hit before a queued material can
				# read its receipt. Require both observations within the same deadline.
				var accepted := await until(2 * HZ, func():
					return marks.has("paid_off") and (not is_instance_valid(a) or not a.alive or a.visual.cell_count() < cells))
				t.check(accepted, id + " must wound the moving toad and receive the director's reply, saw " + str(marks.keys()))
			else:
				t.check(c.coat > 0.0 and c.struck.is_empty(), id + " stays on the wizard until a blow")
		await shut(d)
