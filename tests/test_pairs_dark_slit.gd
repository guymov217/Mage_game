extends "res://tests/pair_robe_kit.gd"
const BATCH := ["dark_slit"]


func _paid(c: Node, form := "bolt") -> bool:
	return t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before
		and c.spec.subject == "blades" and c.spec.payload == "shadow" and c.spec.form == form, "paid " + form)


func test_dark_slit_all_eight() -> void:
	t.eq(Pairs.forms_of(BOOK.dark_slit), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "blades+shadow")
	await forms_on_a_man(BATCH)


func test_dark_slit_trial() -> void:
	await forms_on_a_beast(BATCH)
	await beast_bolt_and_coat("dark_slit")


func test_dark_slit_rival() -> void:
	await from_the_other_seat(BATCH)


func test_dark_slit_real_ward_before_contact() -> void:
	var m := await duel()
	await lane(m, 5.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 22)
	var c := await rival_casts(m, BOOK.dark_slit)
	if _paid(c):
		var marks: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(marks.has("ward") and not marks.has("paid_off") and not marks.has("stain") and not marks.has("cut"), "the pane stops the edge before it cuts")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func test_dark_slit_cross_section_and_light() -> void:
	var m := await duel()
	await lane(m, 7.0, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.dark_slit, "bolt", f.torso.global_position)
	if _paid(c):
		var told: Dictionary = c.told
		if t.check(await until(HZ, func(): return told.has("stain")), "the edge left a mark on a living part"):
			t.check(told.has("cut") and not c.home.blinded(f) and c.ink.size() == 1, "a cut and one attached stain without blinding")
			if t.check(c.slits.size() == 1, "one flight, one finite slit"):
				var slab = c.slits[0]
				var a: Vector3 = slab.origin - slab.axes.z * 0.9
				var b: Vector3 = slab.origin + slab.axes.z * 0.9
				t.check(c.obscures(a, b) and c.obscures(b, a) and c.home.obscures(a, b), "even the owner cannot see through its centre")
				var above: Vector3 = slab.across * (slab.width + 0.12)
				var beside: Vector3 = slab.axes.x * (slab.extent.x + 0.12)
				t.check(not c.obscures(a + above, b + above) and not c.obscures(a + beside, b + beside), "a step above or past the cut sees round it")
				t.check(c.obscures(slab.a, slab.b), "even a gaze straight along the edge")
				c.home.touch("light", "", slab.origin + slab.axes.z * 2.0)
				t.check(not told.has("lit") and c.obscures(a, b), "a near miss leaves the slit")
				c.home.touch("light", "", slab.origin)
				t.check(told.has("lit") and not c.obscures(a, b) and c.ink.size() == 1, "light frees the air but does not heal the cut")
	await Kit.close(self, m)


func test_dark_slit_next_drawing_and_free_flight() -> void:
	var m := await duel()
	await lane(m, 9.0, 5.0)
	var writer := m.wizard(0)
	var reader := m.wizard(1)
	var centre := foot_of(writer.f).lerp(foot_of(reader.f), 0.5)
	var c := await cast_pair(m, BOOK.dark_slit, "wall", centre)
	if _paid(c, "wall"):
		var marks: Dictionary = c.told
		var seen := {}
		t.check(c.slits.size() == int(c.cfg.rows) and c.lasting, "a stack of slits counts as one lasting cast")
		c.home.said.connect(func(who: Node, event: String):
			if who == c and event == "hidden":
				seen["reader"] = m.court.can_read_trace(reader, writer)
				seen["author"] = m.court.can_read_trace(writer, writer))
		# During fire grace the first press is consumed and pen motions turn the camera.
		t.check(await until(HZ, func(): return m.inputs[0].state() == "idle"), "the wand is ready for the follow-up")
		var next := await cast_pair(m, BOOK.iron_edge, "bolt", reader.f.torso.global_position)
		if t.check(is_instance_valid(next) and next.ev.stroke != null and next.ev.mana_after < next.ev.mana_before
				and next.spec.subject == "blades" and next.spec.payload == "metal", "a separate paid shot from behind the screen"):
			var other: Dictionary = next.told
			t.check(marks.has("hidden") and not seen.get("reader", true) and seen.get("author", false), "the remote reader loses the real drawing while the author sees it")
			t.check(marks.has("spent") and m.court.can_read_trace(reader, writer), "one follow-up opens the sight line")
			t.check(await until(HZ, func(): return other.has("paid_off")), "the wall allows a spell to reach the rival")
	await Kit.close(self, m)


func test_dark_slit_earth_bends_the_flying_edge() -> void:
	var m := await duel()
	await lane(m, 10.0, 5.0)
	var c := await cast_pair(m, BOOK.dark_slit, "bolt", m.wizard(1).f.torso.global_position)
	if _paid(c) and t.check(not c.thrown.is_empty(), "a crescent in the air"):
		var p: SolidPieces.Piece = c.thrown.front()
		var v := p.vel
		var turn_at := p.pos
		c.home.touch("earth", "", p.pos)
		t.check(c.told.has("blunted") and p.vel.length() < v.length() and p.vel.angle_to(v) > 0.1, "earth slows and turns the actual blade")
		await Kit.steps(self, 5)
		t.check(c.slits.size() == 2 and c.slits.front().b.is_equal_approx(turn_at)
				and c.slits.back().a.is_equal_approx(turn_at), "both strips meet at the actual Earth contact")
		t.check(not c.slits.is_empty() and c.slits.back().axes.x.dot(p.vel.normalized()) > 0.97, "the next segment follows the new heading")
	await Kit.close(self, m)


func test_dark_slit_timeout_and_mask() -> void:
	var m := await duel()
	await lane(m, 7.0, 5.0)
	var at := foot_of(m.wizard(0).f).lerp(foot_of(m.wizard(1).f), 0.5)
	var c := await cast_pair(m, BOOK.dark_slit, "wall", at)
	if _paid(c, "wall"):
		var marks: Dictionary = c.told
		var out := []
		c.paint(out)
		t.check(out.size() > 35 and c.glows().is_empty() and c.release_look().light == Color.BLACK, "a carved edge without a lamp")
		t.check(await until(5 * HZ, func(): return marks.has("frayed")), "the unused strips expire")
		t.check(not is_instance_valid(c) or c.slits.is_empty(), "expired air cannot hide a drawing")
	await Kit.close(self, m)


func test_dark_slit_moving_toad_stained() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var c := await cast_at(d, a, BOOK.dark_slit)
	if _paid(c):
		var marks: Dictionary = c.told
		var home: Node = c.home
		t.check(await until(2 * HZ, func(): return marks.has("stain")), "the moving beast carries a dark seam")
		t.check(marks.has("paid_off") and not home.blinded(a), "no sight status on a creature")
	await shut(d)


func test_dark_slit_bot_reasons() -> void:
	var m := await duel({"foe": "bot", "bot_tier": 5})
	await lane(m, 9.0, 5.0)
	if t.check(await until(HZ, func(): return m.bot._pairs != null), "the opposing bot has a book"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1), m.casters[1])
		var foe := {"pos": m.wizard(0).f.torso.global_position, "slot": 0, "drawing": false,
			"airborne": false, "ward": false, "down": false, "vel": Vector3.ZERO}
		var offered := func(form: String): return m.bot._pairs.reasons(me, foe, [form]).any(func(r): return r.pair == "blades+shadow")
		t.check(offered.call("bolt") and not offered.call("nova"), "a long lane for a crescent")
		foe.pos = me.pos + Vector3.RIGHT * 2.4
		foe.vel = Vector3.RIGHT * 4.6
		t.check(offered.call("wall") and offered.call("nova") and not offered.call("bolt"), "a runner can be cut off or swept close")
		foe.ward = true
		t.check(not offered.call("wall") and not offered.call("nova"), "respect a Ward")
	await Kit.close(self, m)
