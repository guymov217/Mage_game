extends "res://tests/aperture_kit.gd"
const ID := "downbeat"
const ORDER := "sound+size"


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


func test_an_exposed_shin_is_not_substituted_with_the_trunk() -> void:
	var m := await lab_match(BOOK[ID], {"foe":"still"})
	await lane(m,5.1,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var legs := RuneTrap.shins_of(f)
		if t.check(legs.size()==2,"two feet on the floor"):
			var shin: VoxelPart = legs[0]
			var b := shin.to_global(Vector3(0,0,shin.half_ext.z+0.015))
			var axis := (b-shin.global_position).normalized()
			var hit: Dictionary = c._front_contact(f,b+axis*0.1,b,-axis,0.1,0.06)
			t.check(not hit.is_empty() and hit.part==shin and hit.at.distance_to(b)<0.025,
				"the reachable shin owns the local sound front")
	await Kit.close(self,m)


func test_body_mass_step_polarity_and_clean_removal() -> void:
	for back in [false,true]:
		var m := await lab_match(BOOK[ID])
		await lane(m,5.1,5.0)
		var f := m.wizard(1).f
		var original := f.torso.mass
		var c := await small_cast(m,ID,f.torso.global_position) if back else await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary=c.told
			if t.check(await until(HZ,func():return notes.has("measured")),"real body in the pressure front"):
				t.check(f.torso.mass>original if back else f.torso.mass<original,"one step in the authored direction")
				pairs_of(m).touch("size","bolt",f.torso.global_position)
				t.check(notes.has("restored") and not f.has_meta(&"measure_owner") and is_equal_approx(f.torso.mass,original),"cancel only this contribution")
		await Kit.close(self,m)


func test_a_wall_retiers_an_incoming_spell_once_and_exempts_its_owner() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,8.7,5.0)
	var me := m.wizard(0).f
	var foe := m.wizard(1).f
	var centre := me.torso.global_position.lerp(foe.torso.global_position,0.5)
	var c := await cast_pair(m,BOOK[ID],"wall",centre-UP*0.88)
	if windy_paid(c,ID,"wall"):
		var notes: Dictionary=c.told
		if t.check(await until(HZ,func():return notes.has("landed")),"humming pane has really risen"):
			var spot: Vector3=c.fields[c.fields.size()/2].at+UP*0.91
			var a := spot+Vector3.RIGHT*1.89
			var b := spot-Vector3.RIGHT*1.89
			var other := SpellPhysics.bolt({"school":"earth","size":2,"caster":foe,"from":a,"to":b,"speed":13.0,"cast":7295})
			var own := SpellPhysics.bolt({"school":"earth","size":2,"caster":me,"from":b+Vector3.BACK*0.64,"to":a+Vector3.BACK*0.64,"speed":13.0,"cast":7296})
			var before := other.radius
			var mass := other.mass_kg
			var bolt_id: int = other.id
			if t.check(await until(HZ/3,func():return notes.get("retuned",-1)==bolt_id),"great spell actually crossed the wall"):
				t.check(other.radius<before and other.mass_kg<mass and other.vel.length()>13.0 and other.in_flight(),"lighter faster and still live")
				await Kit.steps(self,HZ/8)
				t.check(other.get_meta(&"size_tier")==1 and own.get_meta(&"size_tier")==2,"one class even across overlapping panes")
	await Kit.close(self,m)


func test_air_breaks_a_travelling_front() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,8.4,5.0)
	var c := await cast_pair(m,BOOK[ID],"bolt",m.wizard(1).f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(not c.wave.is_empty(),"front approaching"):
		var notes: Dictionary=c.told
		pairs_of(m).touch("air","bolt",c.wave.b)
		await Kit.steps(self,HZ)
		t.check(notes.has("broken") and not notes.has("pressure"),"nothing reaches the rival")
	await Kit.close(self,m)
