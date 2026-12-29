extends "res://tests/aperture_kit.gd"
const ID := "hare_snare"
const ORDER := "nature+size"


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
		t.eq(offer.call(), "wall", "cover his path")
		foe.pos = me.pos + Vector3.LEFT * 2.21
		t.eq(offer.call(), "burst", "punish the rush")
	await Kit.close(self, m)


func test_actual_moving_target() -> void:
	await moving_aperture(ID,ORDER)


func test_a_heavy_leg_breaks_the_snare_without_a_second_control() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.72,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary=c.told
		if t.check(await until(HZ,func():return notes.has("snapped")),"a growing body breaks the root"):
			t.check(notes.get("measured",0.0)>1.0 and not notes.has("snared") and not RuneTrap.takes(f).has("draw"),"no hoist and free hands")
			t.check(await until(3*HZ,func():return notes.has("restored")),"the added mass expires")
	await Kit.close(self,m)


func test_shrunk_body_hangs_by_one_ankle_and_a_blade_releases_it() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.87,5.0)
	var f := m.wizard(1).f
	var c := await small_cast(m,ID,f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary=c.told
		if t.check(await until(HZ,func():return notes.has("snared")),"real reversed snare"):
			var q: Dictionary=c.pinch[f.get_instance_id()]
			t.check(notes.measured<1.0 and RuneTrap.takes(f).has("step") and not RuneTrap.takes(f).has("draw"),"steps held and casting available")
			if t.check(await until(HZ,func():return notes.has("inverted")),"ankle passes the torso"):
				t.check(q.p.global_position.y>f.torso.global_position.y,"real physical inversion")
				var at: Vector3=q.floor.lerp(q.anchor,0.45)
				pairs_of(m).touch("blades","cut",at,10.0,at-Vector3.RIGHT*0.47)
				t.check(notes.has("dropped") and not RuneTrap.takes(f).has("step"),"one cut frees the captive")
			t.check(await until(3*HZ,func():return f.state=="stand" and not f.has_meta(&"measure_owner")),"physical recovery")
	await Kit.close(self,m)


func test_fire_can_burn_a_moving_root_short() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,8.24,5.0)
	var c := await cast_pair(m,BOOK[ID],"bolt",m.wizard(1).f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(not c.trail.is_empty(),"real root in flight"):
		var notes: Dictionary=c.told
		pairs_of(m).touch("fire","bolt",c.trail.back())
		await Kit.steps(self,HZ)
		t.check(notes.has("cut") and not notes.has("pressure"),"a severed route cannot reach the boots")
	await Kit.close(self,m)
