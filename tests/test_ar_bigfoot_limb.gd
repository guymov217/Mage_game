extends "res://tests/measure_kit.gd"
const ID := "ar_bigfoot"
const ORDER := "arcane+size"


func test_heavy_wrist_and_space() -> void:
	await _joint("forearmR", false, "space")


func test_short_step_and_size() -> void:
	await _joint("shinL", false, "size")


func test_reverse_size_and_cancel() -> void:
	await _joint("shinR", true, "retire")


func test_small_wrist_leaves_wand_full_size() -> void:
	await _joint("forearmR", true, "size")


func test_hand_lost_during_load() -> void:
	await _joint("forearmL", false, "missing")


func _joint(label: String, reverse: bool, counter: String) -> void:
	var m := await lab_match(BOOK[ID], {"foe":"still"})
	await lane(m, 5.2, 5.0)
	var f := m.wizard(1).f
	var p: VoxelPart = f.by_name[label]
	var before := {}
	for limb: VoxelPart in f.parts:
		before[limb] = limb.mass
	var wand: Weapon = m.wizard(1)._wand
	var original := Vector2(wand.mass, wand.reach)
	var hits := gravity_hits(m, f, ORDER)
	var ci := m.court.caster
	var pen: Variant = Smaller.new(12) if reverse else Guide.GuidePen.new(12)
	pen.direction = Picker.flick(BOOK[ID][-1])
	var st: Stroke = pen.draw({"symbols":BOOK[ID], "ending":"bolt", "noise":0.0, "size":0.23, "speed":1.2,
		"comma_s":0.55, "events":true, "hz":HZ, "screen":get_viewport().get_visible_rect().size})
	await draw(m.court, st, ci.wand_hand())
	await Kit.steps(self, 6)
	var at := p.global_position
	aim_at(m, at)
	await tap(m.court, ci.wand_hand())
	await Kit.steps(self, 1)
	var c: Node = pairs_of(m).last
	if t.check(_story_receipt(c, ID, "bolt"), "a paid drawn Bolt"):
		var notes: Dictionary = c.told
		var landed := await until(HZ, func(): return notes.has("scaled"))
		print("BIGFOOT ", label, " actual ", hits[0].part.part_name if hits else "-", " ", notes.keys())
		if t.check(landed and hits.size() == 1 and hits[0].part == p and notes.scaled == p, "exact limb " + label):
			var k := Tuning.f("size.payload_step_down" if reverse else "size.payload_step_up")
			t.check(c.small == reverse and is_equal_approx(p.mass, before[p] * pow(k, 3.0)), "volume and mass")
			t.check(is_equal_approx(p.get_meta(&"measure_bulk"), k), "one local drawing")
			for other: VoxelPart in f.parts:
				if other != p:
					t.check(other.mass == before[other] and not other.has_meta(&"measure_bulk") and not other.has_meta(&"ar_bigfoot_stride"), "untouched " + other.part_name)
			await Kit.steps(self, 6)
			t.eq(Vector2(wand.mass, wand.reach), original, "the wand keeps its mass and reach")
			if label.begins_with("forearm"):
				t.check(f.get_meta(&"ar_bigfoot_arm", {}).get("side") == label.right(1) and c.loads.front().has("mark"), "motor ran on that arm")
			else:
				t.check(float(p.get_meta(&"ar_bigfoot_stride", 1.0)) < 1.0 and not f.has_meta(&"ar_bigfoot_arm"), "only this step shortens")
			match counter:
				"retire": c.retire()
				"missing":
					f._make_missing(p)
					await Kit.steps(self, 3)
				_:
					var symbol := "two_bars" if counter == "space" else "less_than"
					m.casters[0].symbols = [symbol]
					var old: CastEvent = m.casters[0].last_event
					var reply: Variant = Guide.GuidePen.new(12) if counter == "space" else Smaller.new(12)
					reply.direction = Picker.flick(symbol)
					var answer: Stroke = reply.draw({"symbols":[symbol], "ending":"bolt", "noise":0.0, "size":0.19,
						"speed":1.2, "events":true, "hz":HZ, "screen":get_viewport().get_visible_rect().size})
					t.check(await until(HZ / 2, func(): return ci.state() == "idle" and ci.can_begin(ci.wand_hand())), "next stroke ready")
					await draw(m.court, answer, ci.wand_hand())
					t.check(ci.charged(), "the counter is ready")
					await Kit.steps(self, 6)
					aim_at(m, p.global_position)
					await tap(m.court, ci.wand_hand())
					var event: CastEvent = m.casters[0].last_event
					t.check(event != old and event.stroke != null and event.spec.subject == counter and event.mana_after < event.mana_before, "a second paid cast " + counter)
					if counter == "size":
						t.eq(event.result.glyphs.front().polarity, RecognitionResult.Polarity.REVERSED, "reversed Size stroke")
					t.check(await until(HZ, func(): return notes.has("undone")), "physical counter reaches limb " + counter)
			t.check(notes.has("restored") and is_equal_approx(p.mass, before[p]) and not p.has_meta(&"measure_bulk"), "unloaded " + counter)
			t.check(not f.has_meta(&"ar_bigfoot_arm") and not p.has_meta(&"ar_bigfoot_stride") and not f.has_meta(&"measure_owner"), "joint released")
			t.check(not RuneTrap.claim_control(f, 0.5), "immunity survives the counter")
	await Kit.close(self, m)


func test_other_control_wins() -> void:
	var m := await duel()
	await lane(m, 6.0, 5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m, f, ORDER)
	t.check(RuneTrap.claim_control(f, 4.0), "another control owns this window")
	var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
	if t.check(_story_receipt(c, ID, "bolt"), "paid impact"):
		var notes: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(hits.size() == 1 and notes.has("paid_off") and notes.has("immune") and not notes.has("scaled"), "only ordinary damage")
	await Kit.close(self, m)


func test_missing_off_hand_never_borrows_the_wand_arm() -> void:
	var m := await lab_match(BOOK[ID], {"foe":"still"})
	await lane(m, 5.2, 5.0)
	var f := m.wizard(0).f
	var side := m.wizard(0).wand_side()
	var pen: VoxelPart = f.arm[side].fore
	var mass := pen.mass
	f._make_missing(f.arm["L" if side == "R" else "R"].fore)
	var c := await cast_pair(m, BOOK[ID], "imbue", f.torso.global_position, 0.16)
	if t.check(_story_receipt(c, ID, "imbue"), "paid one-handed Imbue"):
		t.check(c.loads.is_empty() and c.coat <= 0.0 and pen.mass == mass and not f.has_meta(&"ar_bigfoot_guard"), "no substitute shield")
	await Kit.close(self, m)


func test_refused_receiver_after_release() -> void:
	var m := await duel()
	await lane(m, 6.0, 5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m, f, ORDER)
	var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
	if t.check(_story_receipt(c, ID, "bolt") and c.thrown.size() == 1, "paid Bolt already in flight"):
		var notes: Dictionary = c.told
		var shot: SolidPieces.Piece = c.thrown.front()
		t.check(shot.in_flight(), "receiver still ahead")
		f.untouchable = true
		await Kit.steps(self, HZ)
		t.check(not shot.in_flight() and hits.is_empty() and not notes.has("scaled") and not notes.has("paid_off"), "refused target never carries the load")
		f.untouchable = false
	await Kit.close(self, m)
