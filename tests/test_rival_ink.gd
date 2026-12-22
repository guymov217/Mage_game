extends Node
const Kit := preload("res://tests/duel_c_kit.gd")
const Observer := preload("res://scripts/ordan/book/cast_record.gd")
const Study := preload("res://scripts/ordan/book/rival_ink.gd")
const Ink := preload("res://scripts/ordan/book/ink_scrolls.gd")
const Glimpse := preload("res://scripts/ordan/book/rival_glimpse.gd")
const Book := preload("res://scripts/ordan/book/grimoire.gd")
const Page := preload("res://scripts/ordan/book/book_view.gd")
const Guest := preload("res://scripts/duel/duel_pair.gd")
var t


func _start(relay := false) -> DuelMatch:
	var m := Kit.start(self, {"mode":"net", "probe":true, "clear_lane":true, "round_s":90.0, "final_test_at_s":80.0})
	Observer.attach(m.court, m.casters, relay)
	t.check(await Kit.fight(self, m), "fight open")
	await Kit.steps(self, 52)
	for slot in 2:
		var ci: CasterInput = m.inputs[slot]
		ci.frame_clock = true
		ci.cam.frame_clock = true
		ci.human = false
		BotAim.turn(ci, m.wizard(1-slot).f.torso.global_position, Vector2.ZERO, 720.0, 1.0)
	return m


func _draw(m: DuelMatch, seat: int, glyph: String) -> bool:
	var ci: CasterInput = m.inputs[seat]
	var recipe := {"symbols":[glyph], "ending":"bolt", "size":0.23, "speed":1.2, "noise":0.0,
		"feint":false, "comma_s":0.55, "echo":false}
	var hand := BotHand.new(12)
	if not t.check(hand.start(ci, recipe, get_viewport().get_visible_rect().size, 0.0), "hand starts"):
		return false
	for i in 600:
		await Kit.steps(self, 1)
		if hand.advance(ci) != "":
			break
	return t.check(ci.charged() and m.casters[seat].last_event.spec.subject == GlyphBank.school_of(glyph), "clean real drawing of " + glyph)


func _release(m: DuelMatch, seat: int) -> void:
	var cs: Caster = m.casters[seat]
	var foe := m.wizard(1-seat).f.torso.global_position
	if t.check(cs.fire({"point":foe+Vector3.UP*7.0}), "fired away from the opponent"):
		t.check(cs.last_event.mana_before > cs.last_event.mana_after, "mana paid at drawing")
	await Kit.steps(self, 10)


func test_watch_a_rival_draw_and_reproduce_a_fresh_glyph() -> void:
	var m := await _start()
	# The Rector syllabus permits every school on both real hands.
	for cs: Caster in m.casters:
		cs.symbols = GlyphShapes.all_symbols()
	var study := (m.court.get_node("CastRecord") as Observer).study
	if await _draw(m, 1, "Z"):
		t.check(study.pages.is_empty(), "a held charge does not teach")
		await _release(m, 1)
	t.check(study.pages.get(0, {}).has("lightning") and not Ink.copied("lightning"), "seeing the rival is not learning")
	await Kit.steps(self, 135)
	if await _draw(m, 0, "Z"):
		t.check(not Ink.copied("lightning"), "the copy must actually leave the wand")
		await _release(m, 0)
	Save.load_save()
	t.check(Ink.copied("lightning"), "the correct glyph survives reload")
	t.eq(Ink.available(2), ["lightning"], "one early scroll before its chapter")
	t.check(Ink.record().is_empty() and not Ink.earned(2), "no chapter or automatic tracing")
	t.check(not Ink.learn("lightning"), "no repeat reward")
	var view := Page.new()
	add_child(view)
	await get_tree().process_frame
	view._open_scrolls()
	await get_tree().process_frame
	var captions := view.sheet.get_children().filter(func(c): return c is Label and c.visible and c.text.contains(Loc.t("Copied from a rival")))
	t.eq(captions.size(), 1, "a copied scroll shows its real source without a rank")
	view.queue_free()
	t.check(Ink.decipher("lightning", Ink.pattern("lightning")), "normal tracing from the early page")
	await Kit.close(self, m)


func test_holding_the_same_glyph_in_advance_cannot_earn_it() -> void:
	var m := await _start()
	var study := (m.court.get_node("CastRecord") as Observer).study
	if await _draw(m, 0, "M") and await _draw(m, 1, "M"):
		await _release(m, 1)
		t.check(study.pages.get(0, {}).has("fire"), "rival appeared after pen down")
		await _release(m, 0)
		t.check(not Ink.copied("fire"), "no held or simultaneous credit")
		await Kit.steps(self, 60)
		if await _draw(m, 0, "M"):
			await _release(m, 0)
			t.check(Ink.copied("fire"), "a fresh release earns the basic glyph")
	t.eq(Ink.record(), {}, "no false advanced scroll")
	await Kit.close(self, m)


func test_only_a_visible_enemy_can_teach_and_only_the_correct_seat_can_learn() -> void:
	var m := await _start(true)
	var study := (m.court.get_node("CastRecord") as Observer).study
	var pages := []
	study.for_seat.connect(func(slot: int, row: Dictionary): pages.append([slot, row]))
	var eye := (m.cams[1] as MagisterCam).global_position
	var tip := m.wizard(0).tip()
	t.check(study._visible(1, tip), "open lane")
	m.court.matter.surface._cloud(m.court.matter, 992, eye.lerp(tip, 0.5))
	t.check(not study._visible(1, tip), "even a transparent collision ray through dense steam is excluded")
	m.court.matter.clouds.clear()
	if await _draw(m, 0, "wave"):
		await _release(m, 0)
	if t.check(pages.size() == 1 and pages[0][0] == 1, "the line is private to the witness"):
		var seen: Dictionary = pages[0][1]
		t.check(not seen.learned and seen.line.size() >= 3 and seen.line.size() <= Book.MAX_TRACE, "bounded real stroke")
		var mesh := Glimpse.ribbon(seen.line, Color.BLUE)
		t.check(mesh.get_surface_count() == 1 and mesh.get_aabb().size.x > 0.25, "the trace has an actual drawable surface")
		var bad := seen.duplicate(true)
		bad.line[0] = Vector2(NAN, 0)
		t.check(not Study.receive(m, 1, bad), "invalid positions rejected")
	if await _draw(m, 1, "wave"):
		await _release(m, 1)
	t.check(not Ink.copied("water"), "authority has no player's save")
	var receipts := pages.filter(func(p): return p[1].learned)
	if t.check(receipts.size() == 1, "one earned receipt"):
		var gift: Dictionary = receipts[0][1]
		t.check(not Study.receive(m, 0, gift), "other seat rejected")
		var guest := Guest.new()
		guest.m = m
		guest._ready_round = m.round_i
		m.opts.headless = false
		var packet := {"op":"journal","round":m.round_i-1,"ink":gift}
		guest._message("duel_out", packet, 1)
		packet.round = m.round_i
		guest._message("duel_out", packet, 2)
		t.check(not Ink.copied("water"), "ignore previous rounds and non-authority senders")
		guest._message("duel_out", packet, 1)
		t.check(Ink.copied("water"), "current authority and seat only")
		m.opts.headless = true
		guest.free()
	t.check(Book.entries().is_empty(), "a study receipt never fabricates a hit or discovery")
	await Kit.close(self, m)


func test_ink_shows_the_start_on_the_left_and_expires_in_place() -> void:
	var m := await _start()
	var rival := m.wizard(1)
	var path := PackedVector2Array([Vector2(0.1,0.1), Vector2(0.85,0.1), Vector2(0.15,0.86)])
	for i in 3:
		Glimpse.show_stroke(m.court, rival, path, "lightning")
	var sign := m.court.get_node("RivalLine1") as Glimpse
	if t.check(is_instance_valid(sign), "replacing a drawing leaves one named sign"):
		var verts: PackedVector3Array = sign.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		t.check(verts[0].x < verts[2].x and verts[0].y > 0.2, "screen-right stroke in the upper half")
		var anchor := sign.global_position
		rival.f.teleport(rival.f.torso.global_position + Vector3.RIGHT * 1.5)
		sign._process(0.85)
		t.check(sign.global_position == anchor and sign.transparency > 0.0, "a fading drawing stays behind")
		sign._process(0.16)
		t.check(sign.is_queued_for_deletion(), "the drawing survives for one second")
	await Kit.close(self, m)
