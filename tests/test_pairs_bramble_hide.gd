extends "res://tests/aperture_kit.gd"
const ID := "bramble_hide"
const ORDER := "nature+shadow"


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
		t.eq(offer.call(), "nova", "punish the rush")
	await Kit.close(self, m)


func test_actual_moving_target() -> void:
	await moving_aperture(ID,ORDER)


func test_cut_or_burn_the_advancing_stem() -> void:
	for school: String in ["blades","fire"]:
		var m := await duel()
		await lane(m,8.1,5.0)
		var f := m.wizard(1).f
		var hits := gravity_hits(m,f,ORDER)
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt") and t.check(c.roots.size()==1,"one woody line in flight"):
			var marks: Dictionary = c.told
			var tip: Vector3 = c.roots[0].at
			pairs_of(m).touch(school,"bolt",tip+UP*0.09)
			await Kit.steps(self,HZ)
			t.check(marks.has("pruned" if school=="blades" else "singed") and not marks.has("planted") and hits.is_empty(),"the cut stem cannot reach the feet")
		await Kit.close(self,m)


func test_wood_hides_both_body_and_trace_but_admits_light() -> void:
	var m := await duel()
	await lane(m,6.43,5.0)
	var w := m.wizard(1)
	var f := w.f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ,func():return marks.has("bough")),"a planted enemy wears the leaves"):
			var bed: Vector3 = marks.planted
			var me := m.wizard(0)
			var home := pairs_of(m)
			t.check(home.blinded(f) and not home.blinded(me.f) and c.hides_trace(me,w) and not c.hides_trace(w,w),"a foe concealed while he can still read his own spell")
			t.check(c.obscures(me.f.torso.global_position,f.torso.global_position) and not RuneTrap.takes(f).has("step"),"his feet remain free")
			home.touch("air","bolt",bed+UP)
			t.check(home.blinded(f) and c.hides_trace(me,w),"the branches resist wind")
			home.touch("light","bolt",bed+UP)
			t.check(marks.has("lit") and c.crowns.size()==1 and not home.blinded(f) and not c.hides_trace(me,w),"light opens only the leaves")
			home.touch("blades","cut",bed+UP)
			await Kit.steps(self,4)
			t.check(marks.has("pruned") and hits.size()==1,"destruction cannot deal a second wound")
	await Kit.close(self,m)


func test_leaving_clears_the_veil_and_no_second_claim_on_return() -> void:
	var m := await duel()
	await lane(m,5.94,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ,func():return marks.has("bough")),"a real veil"):
			var pt: Vector3 = marks.planted
			f.teleport(pt+Vector3.FORWARD*2.7,true)
			await Kit.steps(self,10)
			t.check(not pairs_of(m).blinded(f) and c.shaded.is_empty(),"the veil ends as soon as he is clear")
			f.teleport(pt,true)
			await Kit.steps(self,12)
			t.check(c.hides_trace(m.wizard(0),m.wizard(1)) and not pairs_of(m).blinded(f),"cover can be reused, control cannot")
	await Kit.close(self,m)


func test_robe_hides_its_wearer_until_light_reaches_it() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,4.21,5.0)
	var w := m.wizard(0)
	var rival := m.wizard(1)
	var c := await cast_pair(m,BOOK[ID],"imbue",rival.f.torso.global_position,0.16)
	if windy_paid(c,ID,"imbue"):
		t.check(c.hides_trace(rival,w) and not c.hides_trace(w,rival),"only the wearer's trace")
		pairs_of(m).touch("light","bolt",w.f.torso.global_position)
		t.check(not c.hides_trace(rival,w) and c.coat>0.0 and c.struck.is_empty(),"opening a trace is free of damage")
	await Kit.close(self,m)


func test_an_interior_sample_stays_dark_until_a_real_canopy_opens() -> void:
	const LightMap := preload("res://scripts/duel/pairs/dark_plot.gd")
	const Lamps := preload("res://scripts/duel/pairs/snuffer_lamps.gd")
	var m := await duel()
	await lane(m, 6.43, 5.0)
	for fixture: Light3D in Lamps.fixtures(m.court):
		fixture.visible = false
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
	if windy_paid(c, ID, "bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ, func(): return notes.has("planted") and notes.get("pressure") == f.get_instance_id()), "one paid contact plants a real crown"):
			var pt: Vector3 = notes.planted + UP * 0.62
			var lamp := OmniLight3D.new()
			lamp.name = "BrambleFixture"
			lamp.omni_range = 6.2
			lamp.light_energy = 3.1
			m.court.add_child(lamp)
			lamp.global_position = pt + UP * 2.34
			await Kit.steps(self, 2)
			t.check(LightMap._screened(c, pt, lamp.global_position) and LightMap.unlit(c, pt), "the overhead fixture cannot reach the ground through solid foliage")
			pairs_of(m).touch("air", "bolt", pt)
			t.check(LightMap.unlit(c, pt), "air leaves the canopy in place")
			pairs_of(m).touch("light", "bolt", pt)
			t.check(not LightMap._screened(c, pt, lamp.global_position) and not LightMap.unlit(c, pt), "opening the leaves relights the same point this frame")
	await Kit.close(self, m)
