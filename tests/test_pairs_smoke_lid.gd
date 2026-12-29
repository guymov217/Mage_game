extends "res://tests/aperture_kit.gd"
const ID := "smoke_lid"
const ORDER := "shadow+levitation"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], ORDER + " endings")
	await forms_on_a_man([ID])


func test_all_endings_on_a_moving_toad() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_other_seat_and_real_ward() -> void:
	await from_the_other_seat([ID])
	await windy_ward(ID)


func test_coat_sender_identity_and_bystander() -> void:
	await windy_sleeve(ID)
	await windy_beast(ID, false)
	await windy_beast(ID, true)


func test_bot_opportunities() -> void:
	await friendly_flue(ID, ORDER)
	var m := await duel({"foe":"bot", "bot_tier":5})
	await lane(m, 8.1, 5.0)
	if t.check(await until(HZ, func(): return m.bot._pairs != null), "book ready"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1), m.casters[1])
		var foe := {"pos":me.pos + Vector3.LEFT * 8.6, "vel":Vector3.ZERO, "slot":0,
			"airborne":false, "down":false, "drawing":false, "ward":false}
		var offer := func() -> String:
			for row: Dictionary in m.bot._pairs.reasons(me, foe):
				if row.pair == ORDER:
					return row.form
			return ""
		t.eq(offer.call(), "bolt", "distant attack")
		foe.ward = true
		t.eq(offer.call(), "", "respect a raised Ward")
		foe.ward = false
		foe.pos = me.pos + Vector3.LEFT * 4.96
		t.eq(offer.call(), "beam", "follow a planted rival")
		foe.vel = Vector3.RIGHT * 4.25
		t.eq(offer.call(), "rune", "cover his path")
		foe.pos = me.pos + Vector3.LEFT * 2.21
		t.eq(offer.call(), "nova", "punish the rush")
	await Kit.close(self, m)


func test_actual_moving_target() -> void:
	await moving_aperture(ID,ORDER)


func test_slice_hides_high_strokes_only_and_gravity_drops_it() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m, 6.2, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.has("pressure")), "real body contact"):
			await Kit.steps(self, HZ / 2)
			t.check(marks.has("hop") and float(marks.hop) > 0.0, "the body receives the bounded lift")
			if t.check(is_instance_valid(c) and not c.mounts.is_empty(), "smoke remains"):
				var q: Dictionary = c.mounts[0]
				var spot: Vector3 = q.plane
				t.check(absf(spot.y - q.foot.y - Tuning.f("combo.smoke_lid.height_m")) < 0.05, "the ceiling settles over the floor")
				t.check(c.obscures(spot+Vector3.LEFT,spot+Vector3.RIGHT), "high ink in the slice")
				t.check(not c.obscures(spot+Vector3.LEFT-UP,spot+Vector3.RIGHT-UP), "clear room below")
				pairs_of(m).touch("gravity","bolt",spot)
				await Kit.steps(self,HZ/4)
				t.check(marks.has("fell") and not c.obscures(spot,spot+UP*0.02), "gravity brings back the high strokes")
				t.check(float(q.plane.y)-float(q.foot.y) < 0.23, "mat descends to the floor")
	await Kit.close(self,m)


func test_real_light_bends_the_flying_wisp_only_once() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m, 8.0, 5.0)
	var c := await cast_pair(m,BOOK[ID],"bolt",m.wizard(1).f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(not c.thrown.is_empty(), "physical wisp"):
		var p: SolidPieces.Piece = c.thrown[0]
		var before := p.vel
		pairs_of(m).touch("light","bolt",p.pos)
		var now := p.vel
		t.check(c.told.has("turned") and before.angle_to(now) > 0.1, "light bends velocity")
		pairs_of(m).touch("light","bolt",p.pos)
		t.check(p.vel.is_equal_approx(now), "no second steering")
	await Kit.close(self,m)
