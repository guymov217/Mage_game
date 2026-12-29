extends "res://tests/aperture_kit.gd"
const ID := "dark_wand"
const ORDER := "shadow+arcane"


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


func test_wand_goes_dark_but_real_pen_still_draws_and_recovers() -> void:
	var m := await duel()
	await lane(m,5.68,5.0)
	var victim := m.wizard(0)
	var ci: CasterInput = m.inputs[0]
	var c := await rival_casts(m,BOOK[ID])
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("darkened")),"a real unblocked contact on the wearer"):
			t.check(victim.has_meta(&"dark_wand") and not m.wizard(1).has_meta(&"dark_wand"),"wearer only")
			t.check(not m.court.can_read_trace(victim,victim) and not m.court.can_read_trace(m.wizard(1),victim),"both views lose the same line")
			ci.press(ci.wand_hand())
			if t.check(ci.drawing and is_instance_valid(ci.trace),"the spell does not eat input"):
				var initial := ci.pen
				var d := Vector2(81.0,-96.0)
				ci.look(d)
				t.check(ci.stroke.size()>=2 and ci.pen.distance_to(initial)>40.0,"true sensor input still reaches the stroke")
				t.check(ci.cam.overlay.has_meta(&"dark_wand"),"oversized ink is also unlit")
				pairs_of(m).touch("space","bolt",victim.f.torso.global_position)
				t.check(ci.drawing and not victim.has_meta(&"dark_wand") and not ci.cam.overlay.has_meta(&"dark_wand"),"space frees without ending the stroke")
				t.check(m.court.can_read_trace(victim,victim),"same trace visible again")
				ci.cancel()
				ci.unpress(ci.wand_hand())
	await Kit.close(self,m)


func test_force_core_stops_exactly_one_real_crossing_even_after_light() -> void:
	var m := await duel()
	await lane(m,9.3,5.0)
	var a := m.wizard(0).f.torso.global_position
	var b := m.wizard(1).f.torso.global_position
	var c := await cast_pair(m,BOOK[ID],"wall",a.lerp(b,0.44).slide(UP))
	if windy_paid(c,ID,"wall"):
		var notes: Dictionary = c.told
		await Kit.steps(self,HZ)
		if t.check(is_instance_valid(c) and not c.posts.is_empty(),"wall unspent"):
			var midpoint: Vector3 = c.posts[c.posts.size()/2]+UP
			pairs_of(m).touch("light","bolt",midpoint)
			var stone := stone_at(m,a)
			if t.check(stone!=null and await until(HZ,func():return notes.has("stopped")),"first projectile stopped"):
				t.check(not stone.in_flight() and notes.stopped==stone.get_instance_id(),"the paid gate uses the actual body")
				var second := stone_at(m,a)
				t.check(await until(HZ,func():return second.pos.distance_to(a)<2.4),"following bolt crosses the spent gate")
				t.eq(notes.stopped,stone.get_instance_id(),"no extra interception")
	await Kit.close(self,m)


func test_a_band_needs_this_spells_actual_beast_contact() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var w := _watch_sweep(pairs_in(d),d.caster,a,ID,"bolt")
	var c := await cast_at(d,a,BOOK[ID])
	if t.check(not w.is_empty(),ID+" joined the paid sweep") and _paid_sweep(w,d.caster,c,ID+" bolt"):
		var notes: Dictionary = c.told
		var uid := a.get_instance_id()
		var ready := await until(2*HZ,func():return notes.get("night_skin",0)==uid)
		t.check(ready and _sweep_loss(w,a) and w.affected and notes.get("darkened",0)==uid,
			"the paid contact, lost cells and visible band belong to this creature")
	await shut(d)
