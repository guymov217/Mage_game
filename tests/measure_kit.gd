extends "res://tests/kiln_kit.gd"


class Smaller extends StrokeSynth:
	var direction := Vector2.ZERO

	func glyph_path(symbol: String, size_frac: float, noise: float, polarity: String, h: float) -> Dictionary:
		return super(symbol, size_frac, noise, "reversed" if symbol == "less_than" else polarity, h)

	func _tail(_end: String, _glyph: PackedVector2Array, pen: Vector2, gbox: Rect2, _st: Stroke,
			_hand: int, _noise: float) -> PackedVector2Array:
		var out := PackedVector2Array([pen])
		_line_to(out, pen + direction.normalized() * gbox.size.length() * 0.65, 10)
		return out


func small_cast(m: DuelMatch, id: String, point: Vector3) -> Node:
	var ci := m.court.caster
	var cs: Caster = m.casters[0]
	var symbols: Array = BOOK[id]
	cs.pool.mana = Tuning.f("mana.max")
	aim_at(m, point)
	var sheet := func(first: int) -> Stroke:
		var st: Stroke
		for i in 12:
			var pen := Smaller.new(12 + i + first)
			pen.direction = Picker.flick(symbols[-1])
			st = pen.draw({"symbols":symbols, "ending":"bolt", "noise":0.0, "size":0.23, "speed":1.2,
				"comma_s":0.55, "events":true, "hz":HZ, "screen":get_viewport().get_visible_rect().size})
			var read := cs.recognizer.recognize(st, cs.read_opts())
			if read.quality == RecognitionResult.Quality.CLEAN and read.ending == "bolt" and read.glyphs.map(func(g): return g.symbol) == symbols and read.glyphs[symbols.find("less_than")].polarity == RecognitionResult.Polarity.REVERSED:
				break
		return st
	await draw_until(m.court, cs, symbols, "bolt", sheet)
	if ci.charged():
		await Kit.steps(self, 6)
		aim_at(m, point)
		await tap(m.court, ci.wand_hand())
	await Kit.steps(self, 1)
	return pairs_of(m).last


func measure_bot(order: String) -> void:
	var m := await duel({"foe":"bot", "bot_tier":5})
	await lane(m, 8.1, 5.0)
	if t.check(await until(HZ, func(): return m.bot._pairs != null), "real tactical reader"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1), m.casters[1])
		var foe := {"pos":me.pos + Vector3.LEFT * 8.6, "vel":Vector3.ZERO, "slot":0,
			"airborne":false, "down":false, "drawing":false, "ward":false}
		var offer := func() -> String:
			for row: Dictionary in m.bot._pairs.reasons(me, foe):
				if row.pair == order:
					return row.form
			return ""
		t.eq(offer.call(), "bolt", "a long clear shot")
		foe.ward = true
		t.eq(offer.call(), "", "no offer through Ward")
		foe.ward = false
		foe.pos = me.pos + Vector3.LEFT * 4.96
		t.eq(offer.call(), "beam", "keep the line on a planted body")
		foe.vel = Vector3.RIGHT * 4.25
		t.eq(offer.call(), "rune" if order == "water+size" else "wall", "read the crossing")
		foe.pos = me.pos + Vector3.LEFT * 2.21
		t.eq(offer.call(), "wall" if order.begins_with("size+") else ("nova" if order.begins_with("fire+") else "burst"), "do not waste a long-range bolt into the rush")
	await Kit.close(self, m)


func ranged(id: String, fiery: bool) -> void:
	for back in [false, true]:
		var m := await lab_match(BOOK[id])
		await lane(m, 8.87, 5.0)
		var f := m.wizard(1).f
		var aim := f.torso.global_position
		var c := await small_cast(m, id, aim) if back else await cast_pair(m, BOOK[id], "bolt", aim)
		if windy_paid(c, id, "bolt") and t.check(c.reverse == back and c.thrown.size() == 1, "one paid physical shot with the drawn direction"):
			var p: SolidPieces.Piece = c.thrown[0]
			var notes: Dictionary = c.told
			var width := p.radius
			var mass := p.mass_kg
			await Kit.steps(self, HZ / 6)
			t.check(p.in_flight() and (p.radius < width if back else p.radius > width) and (p.mass_kg < mass if back else p.mass_kg > mass), "the actual sweep changes size and weight")
			t.check(is_equal_approx(p.get_meta(&"measure_visual").r, p.radius), "carrier and solver agree")
			if t.check(await until(HZ, func(): return notes.has("scale_hit")), "impact"):
				t.eq(float(notes.scale_hit) > 1.54, not back, "only a long forward cast arrives at full strength")
				t.eq(notes.has("fuel" if fiery else "engulfed"), not back, "the rider requires a large body")
				t.check(not f.has_meta(&"measure_owner"), "no transformation of the wearer")
		await Kit.close(self, m)
	await _short_cast(id)


func _short_cast(id: String) -> void:
	var m := await lab_match(BOOK[id])
	await lane(m, 1.84, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK[id], "bolt", f.torso.global_position)
	if windy_paid(c, id, "bolt"):
		var notes: Dictionary = c.told
		t.check(await until(HZ, func(): return notes.has("pressure")), "the short shot still has pressure")
		t.check(not notes.has("fuel") and not notes.has("engulfed"), "too close for the broad effect")
	await Kit.close(self, m)


func volume(id: String, fire_last: bool) -> void:
	for back in [false, true]:
		var m := await lab_match(BOOK[id])
		await lane(m, 6.93, 5.0)
		var f := m.wizard(1).f
		var mass := Knockback.body_mass(f)
		var aim := f.torso.global_position
		var c := await small_cast(m, id, aim) if back else await cast_pair(m, BOOK[id], "bolt", aim)
		if windy_paid(c, id, "bolt"):
			var notes: Dictionary = c.told
			if t.check(await until(HZ, func(): return notes.has("measured")), "physical body step"):
				var expected := Tuning.f("size.payload_step_down" if back else "size.payload_step_up")
				t.check(c.reverse == back and is_equal_approx(notes.measured, expected), "direction comes from the drawn second glyph")
				t.check(is_equal_approx(f.torso.get_meta(&"measure_bulk",0.0), expected), "volume attached to the real body")
				t.check(Knockback.body_mass(f) < mass if back else Knockback.body_mass(f) > mass, "effective body mass changes before recoil")
				if fire_last:
					t.check(is_equal_approx(float(notes.get("fuel",0)), c.cfg.heat * expected * expected), "flame lifetime follows surface area")
					pairs_of(m).touch("water", "bolt", notes.paid_off.torso.global_position)
					t.check(notes.has("doused") and f.has_meta(&"measure_owner"), "water stops the burn before the scale step")
				elif back:
					t.check(await until(HZ / 2, func(): return notes.has("wade")), "wading on a real shallow pool")
					var at := foot_of(f)
					pairs_of(m).touch("ice", "bolt", at)
					await Kit.steps(self, 8)
					t.check(notes.has("solid_footing") and f.slow_timer <= 0.0, "ice releases the next step")
				pairs_of(m).touch("size", "bolt", f.torso.global_position)
				t.check(notes.has("restored") and not f.has_meta(&"measure_owner") and not f.torso.has_meta(&"measure_bulk"), "opposed scale removal")
				t.check(is_equal_approx(Knockback.body_mass(f), mass), "return only the borrowed mass")
		await Kit.close(self, m)
