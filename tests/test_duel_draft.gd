extends "res://tests/duel_a_kit.gd"
## A shared, simultaneous reveal followed by a host-side rule, even for
## remote pen strokes. A ban never changes how the hand is read.

const Draft := preload("res://scripts/duel/duel_draft.gd")


func test_first_choice_locks_and_neither_side_leaks_before_both_pick() -> void:
	var d := Draft.new()
	t.check(not d.ready() and d.reveal().is_empty(), "blind before any choice")
	t.check(not d.pick(-1, "fire") and not d.pick(2, "ice"), "only the two seats")
	t.check(not d.pick(1, "") and not d.pick(1, "M") and not d.pick(1, "blood"), "only playable school ids")
	t.check(d.pick(1, "blades") and not d.pick(1, "earth"), "guest locks first")
	t.check(not d.ready() and d.reveal().is_empty(), "no partial reveal")
	t.check(d.pick(0, "fire") and d.ready(), "both committed")
	var result := d.reveal()
	t.eq(result, ["fire", "blades"], "seat order, independent of arrival order")
	result.clear()
	t.check(not d.pick(0, "water") and not d.pick(1, "ice"), "final choices remain locked")
	t.eq(d.reveal(), ["fire", "blades"], "the caller cannot rewrite the reveal")
	var available := Draft.allowed(d.reveal())
	t.check(available.size() == 5 and "fire" not in available and "blades" not in available, "two shared bans")


func test_duplicate_picks_and_wire_validation() -> void:
	var all := Draft.allowed([])
	t.eq(all.size(), 7, "the seven playable schools")
	for school: String in all:
		var d := Draft.new()
		t.check(d.pick(0, school) and d.pick(1, school), "both players may choose " + school)
		var wire: Variant = bytes_to_var(var_to_bytes(d.reveal()))
		t.check(Draft.valid(wire), "a complete pair survives transit")
		t.check(Draft.allowed(wire).size() == 6 and school not in Draft.allowed(wire), "same choice removes only one school")
	for bad: Variant in [null, {}, 3, [], ["fire"], ["M", "wave"], ["water", "ice", "air"], ["fire", ""],
			["earth", 4], [["ice"], "earth"], ["blood", "air"], PackedStringArray(["ice", "fire"])]:
		t.check(not Draft.valid(bad), "malformed or unfinished message")


func test_bans_refuse_subject_payload_and_instant_without_remapping_or_payment() -> void:
	var c := court()
	await frames(40)
	var cs := c.casting
	var original := cs.symbols.duplicate()
	var picks := ["fire", "earth"]
	Draft.apply(cs, picks)
	picks.clear()
	Draft.apply(cs, ["bogus", "ice"])
	t.eq(cs.symbols, original, "the full recognizer remains active")
	var refused := []
	var fired := []
	cs.refused.connect(func(ev: CastEvent) -> void: refused.append(ev))
	cs.cast.connect(func(ev: CastEvent) -> void: fired.append(ev))
	await draw(c, stroke("M", "bolt"))
	await draw(c, stroke("square", "burst"))
	for pair: Array in [["M", "wave"], ["wave", "M"]]:
		var st := stroke(pair[0], "bolt", 0.23, 0.25, 12, {"symbols": pair, "speed": 1.2, "comma_s": 0.55})
		c.caster.stroke_released.emit(st, Vector3.FORWARD * 12.0)
	if t.check(refused.size() == 4, "every banned stroke is explicitly refused"):
		for i in refused.size():
			var ev: CastEvent = refused[i]
			t.eq(ev.get_meta("banned_school", ""), "earth" if i == 1 else "fire", "refusal reason for HUD")
			t.check(ev.mana_before == ev.mana_after and ev.focus_before == ev.focus_after, "no release cost")
		t.check(refused[0].spec.subject == "fire" and refused[1].spec.subject == "earth", "no substitution")
		t.check(refused[2].spec.subject == "fire" and refused[2].spec.payload == "water", "banned subject")
		t.check(refused[3].spec.subject == "water" and refused[3].spec.payload == "fire", "banned payload")
	t.check(cs.ctx.last_result == null and cs.ctx.recent_casts.is_empty(), "refusal never supplies an Echo")
	await tap(c)
	t.check(not cs.echo_pending() and cs.charge == null and fired.is_empty(), "no Echo, instant or charged spell escapes")
	await draw(c, stroke("wave", "bolt"))
	t.check(cs.charge != null and cs.charge.ev.spec.subject == "water", "legal glyph still charges")
	if cs.charge != null:
		await tap(c)
	t.check(fired.size() == 1 and fired[0].spec.subject == "water" and fired[0].mana_before > fired[0].mana_after, "legal shot pays and fires once")
	done(c)


func test_echo_of_banned_school_blocked_and_classic_court_unchanged() -> void:
	var c := court()
	await frames(40)
	var cs := c.casting
	Draft.apply(cs, ["fire", "fire"])
	var refused := []
	cs.refused.connect(func(ev: CastEvent) -> void: refused.append(ev))
	# Seed an earlier reading to exercise the Echo path even though a ban
	# normally predates all spell history in this court.
	cs.ctx.last_result = cs.recognizer.recognize(stroke("M", "bolt"), cs.read_opts())
	await tap(c)
	t.check(refused.size() == 1 and refused[0].result.echo and not cs.echo_pending(), "Echo cannot bypass a ban")
	var mixed := cs.recognizer.recognize(stroke("wave", "bolt"), cs.read_opts())
	mixed.quality = RecognitionResult.Quality.MIXTURE
	mixed.subject().runner_up = "M"
	cs.ctx.last_result = mixed
	await tap(c)
	if t.check(refused.size() == 2 and not cs.echo_pending(), "a mixture may generate a banned payload"):
		t.check(refused[1].spec.subject == "water" and refused[1].spec.payload == "fire", "runner-up is checked after composition")
	Draft.apply(cs, [])
	await charge_bolt(c)
	t.check(cs.charge != null and cs.charge.ev.spec.subject == "fire", "an undrafted round has its normal alphabet")
	done(c)


func test_selection_screen_keyboard_reveal_and_rejected_spell_caption() -> void:
	const View = preload("res://scripts/duel/draft_view.gd")
	var view := View.open(self, 1) as View
	var picks := []
	view.chosen.connect(func(k: String): picks.append(k))
	await frames(2)
	t.check(view.headline.position.y + view.headline.size.y < view.cards[0].position.y and
		view.status.position.y >= view.cards[0].position.y + view.cards[0].size.y, "text stays outside the glyph cards")
	t.check(view.submit.disabled and view.cards.size() == 7, "all choices available and no default is committed")
	for key in [KEY_2, KEY_1, KEY_ENTER, KEY_3, KEY_ENTER]:
		var event := InputEventKey.new()
		event.keycode = key
		event.pressed = true
		get_viewport().push_input(event)
		event = event.duplicate()
		event.pressed = false
		get_viewport().push_input(event)
		await frames(1)
	t.check(view.locked and picks == ["fire"] and not view.revealed, "changing selection before confirmation and locking only once")
	view.show_result(["ice"])
	t.check(not view.revealed, "no partial reveal")
	view.show_result(["ice", "fire"])
	t.check(view.revealed and not view.submit.visible, "both choices revealed together")
	for i in view.cards.size():
		t.eq(view.cards[i].get_meta("picked"), view.schools[i] in ["fire", "ice"], "only banned schools highlighted")
	view.queue_free()
	await frames(2)
	var ev := CastEvent.new()
	ev.set_meta("banned_school", "ice")
	t.eq(OrdanHud.duel_notice(ev, true), {"refused": true, "ban": "ice"}, "guest can distinguish the school ban from a form refusal")


func test_bot_draft_enters_an_enforced_match_and_remains_outside_human_sample() -> void:
	const Report = preload("res://scripts/duel/duel_report.gd")
	var launcher := Node.new()
	add_child(launcher)
	var launched := DuelEntry.maybe_start(launcher, PackedStringArray(["--duel-bot", "2", "39", "--duel-draft"]))
	var view: Variant = launcher.get_node_or_null("SchoolDraft")
	if not t.check(launched and is_instance_valid(view), "practice opens the actual draft"):
		launcher.queue_free()
		return
	view.select(0)
	view.confirm()
	t.check(view.revealed and launcher.get_node_or_null("DuelMatch") == null, "reveal precedes the first bow")
	for i in 580:
		if is_instance_valid(launcher.get_node_or_null("DuelMatch")):
			break
		await frames(1)
	var m := launcher.get_node_or_null("DuelMatch") as DuelMatch
	if t.check(m != null and m.bot != null, "a real academy bot is ready"):
		t.check(m.opts.bans[0] == "fire" and Draft.valid(m.opts.bans), "the player locked fire before the reveal")
		for caster: Caster in m.casters:
			t.eq(caster.schools_banned, m.opts.bans, "the same decision binds both duelists")
		t.eq(Report._source(m, "bot"), "bot", "no human sample from practice")
	launcher.queue_free()
	await frames(4)
	Physique.forced = ""
