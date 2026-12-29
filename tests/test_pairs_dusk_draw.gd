extends "res://tests/aperture_kit.gd"
const ID := "dusk_draw"
const ORDER := "chaos+shadow"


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


const Draw := preload("res://scripts/duel/pairs/dusk_draw.gd")


func _lamp(m: DuelMatch,at: Vector3) -> OmniLight3D:
	var lamp := OmniLight3D.new()
	lamp.name = "DuskStudy"
	lamp.omni_range = 2.75
	lamp.light_energy = 2.54
	m.court.add_child(lamp)
	lamp.global_position = at + UP*0.44
	return lamp


func _room_seed(school: String,wearing := false) -> int:
	var fresh := Pairs.new()
	var serial: int = fresh.serial+1
	fresh.free()
	var config: Dictionary = Tuning.value("lab.dusk_draw")
	for seed_ in range(1,1601):
		if Draw.opening(config,serial,seed_,1.0,wearing).id==school:
			return seed_
	return -1


func test_light_changes_the_distribution_and_never_recurses() -> void:
	var config: Dictionary = Tuning.value("lab.dusk_draw")
	var night := 0
	var day := 0
	var seen := {}
	for i in range(1,1201):
		var a := Draw.opening(config,i,173,0.0)
		var b := Draw.opening(config,i,173,1.0)
		if b!=Draw.opening(config,i,173,1.0) or a.dark==b.dark:
			t.check(false,"repeatable complementary family weights")
			return
		night += int(a.dark)
		day += int(b.dark)
		seen[a.id] = true
		seen[b.id] = true
	t.check(night>930 and night<1090 and day>110 and day<270,"both types remain possible in either corner")
	t.eq(seen.size(),config.dark.size()+config.lit.size(),"every registered school has a ticket")
	for school: String in config.dark+config.lit:
		var row: Dictionary = Pairs.table()[school+"+shadow"]
		t.check(school not in ["shadow","chaos","blood","necromancy"] and row.forms.size()==8 and ResourceLoader.exists(row.script),"all forms, no double or debt")


func test_rune_samples_its_own_light_only_on_placement() -> void:
	var m := await duel()
	await lane(m,6.8,5.0)
	var at := foot_of(m.wizard(1).f)
	m.wizard(1).f.teleport(at+Vector3.FORWARD*4.6,true)
	var lamp := _lamp(m,at+UP*0.14)
	var c := await cast_pair(m,BOOK[ID],"rune",at)
	if windy_paid(c,ID,"rune") and t.check(not c.trap.is_empty(),"a live native trap"):
		var school: String = c.settled
		t.check(c.sampled.distance_to(c.trap.at)<0.32 and c.told.sampled_lux>Tuning.f("combo.chaos.shadow_lux"),"bright floor, distant hand")
		lamp.visible = false
		await Kit.steps(self,HZ)
		t.check(is_instance_valid(c) and c.struck.is_empty() and c.settled==school,"dimming the floor cannot change a laid ticket")
	await Kit.close(self,m)


func test_coat_reads_new_light_on_the_blow_and_keeps_the_actual_sender() -> void:
	var chosen := _room_seed("earth",true)
	var m := await lab_match(BOOK[ID],{"seed":chosen})
	await lane(m,1.61,5.0)
	var me := m.wizard(0).f
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"imbue",f.torso.global_position,0.16)
	if windy_paid(c,ID,"imbue"):
		var marks: Dictionary = c.told
		t.check(chosen>0 and c.coat>0.0 and not marks.has("rolled"),"an unpaid second action cannot choose the coat")
		_lamp(m,me.torso.global_position)
		var projectile := stone_at(m,me.torso.global_position)
		if t.check(projectile!=null and await until(HZ,func():return marks.has("shed")),"a real rival shot spends the sleeve"):
			t.check(await until(HZ,func():return marks.get("returned")==f.get_instance_id() and not hits.is_empty()),"the sender receives the actual counter")
			t.check(marks.get("rolled")=="earth+shadow" and marks.get("sampled_lux",0.0)>0.5,"a new lamp affects an already worn coat")
			t.check(hits.size()==1 and hits[0].h.get_meta(&"pair")==ORDER,"one coat receipt")
	await Kit.close(self,m)


func test_an_indirect_approach_respects_the_original_ward() -> void:
	for school: String in ["gravity","space"]:
		var seed_ := _room_seed(school)
		var m := await duel({"seed":seed_})
		await lane(m,5.93,5.0)
		_lamp(m,m.wizard(1).f.torso.global_position)
		var ci := m.court.caster
		ci.press(1-ci.wand_hand())
		await Kit.steps(self,22)
		var hits := gravity_hits(m,m.wizard(0).f,ORDER)
		var c := await rival_casts(m,BOOK[ID])
		if windy_paid(c,ID,"bolt") and t.check(c.settled==school+"+shadow","seeded side or falling approach"):
			var marks: Dictionary = c.told
			var shield := DuelWard.of_fighter(m.wizard(0).f)
			t.check(await until(2*HZ,func():return marks.has("caught_roll")),"intercept before opening")
			ci.unpress(1-ci.wand_hand())
			await Kit.steps(self,HZ)
			t.check(marks.has("ward") and hits.is_empty() and not marks.has("puff") and not marks.has("paid_off"),"dropping the Ward cannot reopen the cancelled threat")
			if is_instance_valid(shield):
				t.eq(shield.strikes.size(),1,"single shield cost")
		ci.unpress(1-ci.wand_hand())
		await Kit.close(self,m)


func test_a_landed_direct_body_leaves_a_light_sensitive_puff() -> void:
	var seed_ := _room_seed("earth")
	var m := await duel({"seed":seed_})
	await lane(m,6.2,5.0)
	_lamp(m,m.wizard(0).f.torso.global_position)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.settled=="earth+shadow" and c.actor.ev==c.ev,"a direct body shares the drawn event"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ,func():return marks.has("puff") and not hits.is_empty()),"paid contact leaves smoke"):
			var at: Vector3 = marks.puff
			await Kit.steps(self,1)
			t.check(c.obscures(at,at+UP*0.31) and Draw.Plot._screened(c,at,at+UP*0.31),"the landed puff blocks the lamp sightline")
			pairs_of(m).touch("light","bolt",at)
			t.check(not Draw.Plot._screened(c,at,at+UP*0.31) and not c.obscures(at,at+UP*0.31) and hits.size()==1 and c.clouds.is_empty(),"light clears the puff without a second blow")
	await Kit.close(self,m)
