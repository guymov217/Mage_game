extends "res://tests/pair_robe_kit.gd"
const BATCH := ["spall"]


func _paid(c: Node, form := "bolt") -> bool:
	return t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before
		and c.spec.subject == "light" and c.spec.payload == "earth" and c.spec.form == form, "paid " + form)


func test_spall_all_eight() -> void:
	t.eq(Pairs.forms_of(BOOK.spall), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "light+earth")
	await forms_on_a_man(BATCH)


func test_spall_moving_trial() -> void:
	await forms_on_a_beast(BATCH)
	await beast_bolt_and_coat("spall")


func test_spall_rival() -> void:
	await from_the_other_seat(BATCH)


func test_spall_real_ward() -> void:
	var m := await duel()
	await lane(m, 5.0, 5.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 22)
	var c := await rival_casts(m, BOOK.spall)
	if _paid(c):
		var marks: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(marks.has("ward") and not marks.has("paid_off"), "the raised pane catches the incoming spell")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func test_spall_bot_reasons() -> void:
	var m := await duel({"foe": "bot", "bot_tier": 5})
	await lane(m, 9.0, 5.0)
	if t.check(await until(HZ, func(): return m.bot._pairs != null), "the bot reads its book"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1), m.casters[1])
		var foe := {"pos":m.wizard(0).f.torso.global_position, "slot":0, "drawing":true,
			"airborne":false, "ward":false, "down":false, "vel":Vector3.RIGHT * 4.2}
		var offered := func(form: String): return m.bot._pairs.reasons(me, foe, [form]).any(func(r): return r.pair == "light+earth")
		t.check(offered.call("bolt") and offered.call("wall"), "pressure in a long, open lane")
		foe.ward = true
		t.check(not offered.call("wall") and not offered.call("bolt"), "respect a raised pane")
		foe.ward = false
		foe.pos = me.pos + Vector3.RIGHT * 2.1
		foe.drawing = false
		foe.vel = Vector3.ZERO
		t.check(offered.call("nova") and not offered.call("bolt"), "short-range defence against a nearby foe")
	await Kit.close(self, m)


func test_spall_real_face_and_wind() -> void:
	var m := await duel()
	await lane(m, 11.6, 4.8)
	var hand := m.wizard(0).tip()
	var at := Vector3.INF
	var face: Breakable
	for b: Breakable in m.court.low_walls + m.court.columns:
		if not is_instance_valid(b) or b.broken or b.kind not in ["stone","marble"]:
			continue
		var point := b.whole_shape.global_position
		var ray := SpellPhysics.beam_contact(hand, point, m.wizard(0).f)
		if not ray.is_empty() and SolidPieces.breakable_of(ray.collider) == b:
			at = point
			face = b
			break
	if t.check(is_instance_valid(face),"a real exposed stone face"):
		var hp := face.hp
		var c := await cast_pair(m, BOOK.spall, "bolt", at)
		if _paid(c) and t.check(c.told.has("flaked"), "a flake was launched off the wall"):
			var p: SolidPieces.Piece = c.told.flaked
			var v := p.vel
			t.check(face.hp < hp and p.get_meta(&"flake").dot(v.normalized()) > 0.97, "real scar and release along the normal")
			t.check(p.mass_kg <= Tuning.f("combo.spall.flake_mass") + 0.001, "limited mass")
			c.home.touch("air","blunt",p.pos)
			t.check(c.told.has("blown") and p.vel.angle_to(v) > 0.2, "gusts redirect the flying plate")
	await Kit.close(self, m)


func test_spall_body_without_cover() -> void:
	var m := await duel()
	await lane(m, 5.0, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.spall, "bolt", f.torso.global_position)
	if _paid(c):
		t.check(c.told.has("pebble") and not c.told.has("flaked") and c.left_for(f) > 0.0,"the living chest pays only the pinpoint price")
	await Kit.close(self, m)
