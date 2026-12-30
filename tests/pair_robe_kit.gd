extends "res://tests/pair_wave_kit.gd"
## Complete the beast sweep with an Imbue drawn toward the player's
## own body on the room camera. Both paths use CreatureDirector.open and
## its live Caster, recognizer and projectile room, just as the campaign
## does. No headless-only glyph choices, direct launch or fake payment.


## This replay seed sends a frontal Cyclone in the open lane.
## Keep the actual wall query, draw and shield debit in both tests.
func frontal_gust_seed() -> int:
	return 43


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


# A Blood-led drawing with a split premium owes both parts of a
# single quote. Check independently against the drawn school prices.
const BLOOD_SPLIT := {"beasts":"hound_price","life":"gift_price","time":"rebate_price","space":"return_price",
	"lightning":"vein_spark_price","metal":"thorn_price","nature":"briar_price",
	"psychic":"frenzy_price","sound":"drum_price","levitation":"rush_price","arcane":"sigil_price",
	"gravity":"well_price","alchemy":"ruby_price","animation":"spring_price"}


func _split_receipt(s: SpellSpec,ev: CastEvent) -> bool:
	if s==null or ev==null:
		return false
	var reverse := s.subject=="gravity" and s.payload=="blood"
	var mind := s.subject=="chaos" and s.payload=="psychic" and s.has_meta(&"ord_mind_roll")
	if not reverse and not mind and (s.subject!="blood" or not BLOOD_SPLIT.has(s.payload)):
		return false
	var ex := Grammar.extras(s)
	var flag := "pool_price" if reverse else ("frenzy_price" if mind else String(BLOOD_SPLIT[s.payload]))
	if not ex.get("paid_in_blood",false) or not ex.get(flag,false):
		return false
	var base := float(Grammar.school("blood").base_cost)
	var tariff := maxf(base,float(Grammar.school(s.subject if reverse else s.payload).base_cost))
	if mind:
		var deal: Dictionary = s.get_meta(&"ord_mind_roll")
		if deal.get("origin","")!="chaos+psychic" or not deal.get("blood",false) or deal.get("form","")!=s.form or not is_instance_valid(ev.caster) or not is_instance_valid(ev.caster.f) or deal.get("payer",-1)!=ev.caster.f.get_instance_id():
			return false
		var highest := {}
		var found := false
		var price_book := preload("res://scripts/duel/pairs/grave_lots.gd")
		for card: Dictionary in deal.get("tickets",[]):
			if card.get("order","")!=String(card.get("id",""))+"+psychic":
				return false
			found = found or card.order=="blood+psychic"
			var bid: Dictionary = price_book.tariff(card.order)
			if highest.is_empty() or float(bid.total)>float(highest.total):
				highest = bid
		if not found or deal.price!=highest or not is_equal_approx(float(ex.cost_parts.tier),float(highest.tier)):
			return false
		tariff = float(highest.base)
	if base<=0.0 or not is_equal_approx(float(ex.cost_parts.base),tariff):
		return false
	var quote := 1.0
	for factor: Variant in ex.cost_parts.values():
		quote *= float(factor)
	var vein := quote*base/tariff
	var price := vein*Tuning.f("blood.debt_rate")
	var premium := maxf(0.0,quote-vein)
	var mana := minf(maxf(0.0,ev.mana_before),premium)
	var gross := price+maxf(0.0,premium-mana)
	if price<=0.0 or not is_equal_approx(float(ex.blood_price),price) or not is_equal_approx(s.mana_cost,premium):
		return false
	if not is_equal_approx(s.blood_debt,gross) or not is_equal_approx(ev.blood_debt,gross) or not is_equal_approx(ev.mana_before-ev.mana_after,mana):
		return false
	return is_equal_approx(ev.wound_bleed,gross*Tuning.f("blood.debt_bleed_per_mana"))


# The remaining Blood-first draws and two dedicated coats pay the
# full arm charge. Ordinary forms keep their existing mana gate.
func _story_receipt(c: Node, id: String, form: String) -> bool:
	if not is_instance_valid(c) or c.ev.stroke == null or c.spec.form != form or not c.home.room.spent(c.ev):
		return false
	if c.spec.subject != GlyphBank.school_of(BOOK[id][0]) or c.spec.payload != GlyphBank.school_of(BOOK[id][1]):
		return false
	var coating: bool = form == "imbue" and c.spec.subject in ["water", "earth"] and c.spec.payload == "blood"
	if c.spec.subject=="gravity" and c.spec.payload=="blood":
		return _split_receipt(c.spec,c.ev)
	if c.spec.subject=="chaos" and c.spec.payload=="psychic":
		var deal: Dictionary = c.spec.get_meta(&"ord_mind_roll",{})
		if deal.get("blood",false) or Grammar.extras(c.spec).get("frenzy_price",false):
			return _split_receipt(c.spec,c.ev)
	var red_veil := false
	if c.spec.subject=="chaos" and c.spec.payload=="light" and c.spec.has_meta(&"ord_spectrum_roll"):
		var receipt: Dictionary = c.spec.get_meta(&"ord_spectrum_roll")
		if receipt.get("blood",false):
			if receipt.get("payer",-1)!=c.source.get_instance_id() or receipt.get("tickets",[]).size()!=1 or receipt.tickets[0].get("order","")!="blood+light":
				return false
			red_veil = true
	if c.spec.subject != "blood" and not coating and not red_veil:
		return c.ev.mana_after < c.ev.mana_before
	if c.spec.subject=="blood" and BLOOD_SPLIT.has(c.spec.payload):
		return _split_receipt(c.spec,c.ev)
	var ex := Grammar.extras(c.spec)
	var price := Tuning.f("blood.debt_rate")
	for factor: Variant in ex.cost_parts.values():
		price *= float(factor)
	if id in ["blood_hound", "blood_gift", "red_rebate", "blood_return"]:
		var base := float(ex.cost_parts.base)
		var blood := price * float(Grammar.school("blood").base_cost) / base
		var mana := (price - blood) / Tuning.f("blood.debt_rate")
		return ex.paid_in_blood and ex.get({"blood_gift":"gift_price", "blood_hound":"hound_price", "red_rebate":"rebate_price", "blood_return":"return_price"}[id], false) and blood > 0.0 and mana > 0.0 \
			and is_equal_approx(float(c.ev.blood_debt), blood) and is_equal_approx(float(c.spec.blood_debt), blood) \
			and is_equal_approx(float(c.spec.mana_cost), mana) and is_equal_approx(float(c.ev.mana_before - c.ev.mana_after), mana) \
			and is_equal_approx(float(c.ev.wound_bleed), blood * Tuning.f("blood.debt_bleed_per_mana"))
	return ex.paid_in_blood and price > 0.0 and is_equal_approx(float(c.ev.blood_debt), price) \
		and is_equal_approx(float(c.spec.blood_debt), price) and is_zero_approx(float(c.spec.mana_cost)) \
		and is_equal_approx(float(c.ev.mana_before), float(c.ev.mana_after)) \
		and is_equal_approx(float(c.ev.wound_bleed), price * Tuning.f("blood.debt_bleed_per_mana"))


func beast_bolt_and_coat(id: String) -> void:
	for form: String in ["bolt", "imbue"]:
		var d := await room("alchemy_toad")
		var a: Creature = d.active[0]
		if id=="springpost" and form=="bolt":
			# Use the same open five-metre approach as the other travelling
			# forms. The toad keeps its own movement throughout the draw.
			var approach := (d.player()-a.pos()).slide(UP).normalized()
			_arc_stance(d.wizard.f,a.pos().slide(UP)+approach*5.0)
			await Kit.steps(self,20)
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
