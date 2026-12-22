extends Node

const Bench := preload("res://tests/ink_balance_kit.gd")
const Ex := preload("res://tests/casting/spell_examples.gd")
var t


func test_manifest_and_spell_prices_cover_both_orders_and_blood() -> void:
	var names := {}
	for i in range(1, Bench.TOTAL + 1):
		var ids := Bench.plan(i)
		var glyphs := []
		for symbol: String in ids:
			glyphs.append(Ex.glyph(symbol, GlyphBank.school_of(symbol)))
		var ev := CastEvent.new()
		ev.result = Ex.result(glyphs, "bolt")
		var pool := ManaPool.new()
		pool.mana = 9.0
		var ctx := pool.sync(CastContext.new())
		ev.spec = Grammar.compose(ev.result, ctx)
		ev.mana_before = pool.mana
		ev.focus_before = pool.focus
		ev.blood_debt = pool.spend(ev.spec)
		ev.mana_after = pool.mana
		ev.focus_after = pool.focus
		var key := ev.spec.subject + ">" + ev.spec.payload
		t.check(Bench.Ledger.matches(ev, ids) and not names.has(key), "recipe " + key)
		names[key] = true
		t.check(Bench.Ledger.payment(ev).ok, "real pool price " + key)
		if i == 174:
			ev.blood_debt += 1.0
			t.check(not Bench.Ledger.payment(ev).ok, "inconsistent receipt fails")
			ev.result.glyphs[0].polarity = RecognitionResult.Polarity.REVERSED
			t.check(not Bench.Ledger.matches(ev, ids), "do not credit a reversal")
	t.eq(names.size(), 812, "28 singles and 784 pairs")
	t.eq(Bench.plan(174), ["Z", "Z"], "stable sweep IDs")
	t.check(Bench.plan(0).is_empty() and Bench.plan(813).is_empty(), "no invalid recipe")


func test_specialist_obeys_the_loadout_and_waits_for_mana() -> void:
	var rank := BotBrain.tier(Tuning.value("bot.tiers"), 3)
	var bot := Bench.Specialist.new(rank, Tuning.value("bot.tactics"), 7)
	bot.chosen = ["Z", "M"]
	var target := {"pos":Vector3.RIGHT}
	t.check(bot.attack({"mana":100}, target, ["Z"]).is_empty(), "obeys allowed glyphs")
	t.check(bot.attack({"mana":0}, target, bot.chosen).is_empty(), "no mana refill")
	t.check(bot.attack({"mana":100}, {}, bot.chosen).is_empty(), "no hidden target")
	var intent := bot.attack({"mana":100}, target, bot.chosen)
	t.eq(intent.symbols, ["Z", "M"], "glyph order")
	t.eq(intent.noise, rank.noise, "keeps tier noise")


func test_cancelled_strokes_keep_the_reason_including_round_end() -> void:
	var ledger := Bench.Ledger.new()
	for reason: String in ["dash", "round", "dash"]:
		ledger._cancelled(null, {"reason":reason})
	ledger._cancelled(null, {})
	t.eq(ledger.cancels, 4, "one count per signal")
	t.eq(ledger.cancel_reasons, {"dash":2, "round":1, "unknown":1}, "distinct interruptions")


func test_short_round_exercises_both_live_controllers_without_becoming_evidence() -> void:
	var row := await Bench.play(self, 174, 17, 3, 10.0)
	t.check(row.complete and row.smoke and row.lab and row.hz == 120, "real offline test round")
	t.eq(row.bowed, [true, true], "both controllers bow")
	t.check(row.draws > 0 and row.issued[1] > 0, "both bots act")
	t.check(row.exact > 0 and row.unlinked == 0, "a correctly read two-school release uses the lab")
	var counted := 0
	for reason in row.cancel_reasons:
		counted += int(row.cancel_reasons[reason])
	t.eq(counted, row.cancelled, "all cancellations are accounted for")
	var timed := 0
	for bill: Dictionary in row.bills:
		if bill.has("release"):
			t.check(bill.release.round_s >= 0 and bill.release.round_s <= row.elapsed + 0.02,
				"exact release uses the fight clock")
			timed += 1
	t.eq(timed, row.exact, "one timestamp per exact release")
	t.check(not row.bills.is_empty() and row.bills.all(func(b): return b.ok), "paid casts under pressure")
	t.check(absf(row.total_debt - row.pool_debt) <= 0.001, "pool and event debt agree")
