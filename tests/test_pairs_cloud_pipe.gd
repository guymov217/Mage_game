extends "res://tests/aperture_kit.gd"
const ID := "cloud_pipe"
const ORDER := "space+shadow"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], ORDER + " endings")
	await forms_on_a_man([ID])


func test_all_endings_on_a_moving_toad() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_other_seat_and_real_ward() -> void:
	await from_the_other_seat([ID])
	await _turn_to_the_chime(false)
	await _turn_to_the_chime(true)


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


func test_a_stream_moves_two_live_clouds_without_replacing_their_identity() -> void:
	var m := await duel()
	await lane(m,5.91,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.gates.size()==1,"one fixed exit"):
		var g: Dictionary=c.gates[0]
		var notes: Dictionary=c.told
		var matter: Matter=m.court.matter
		var at: Vector3=c.ev.tip+UP*0.09
		var axis: Vector3=c.flat_aim()
		matter.surface._cloud(matter,28713,at)
		var one: Dictionary=matter.clouds.back()
		matter.surface._cloud(matter,28714,at+axis*1.88)
		var two: Dictionary=matter.clouds.back()
		var life: float=two.life
		var art := []
		c.paint(art)
		t.check(art.size()>52 and g.passes==0 and not g.open,"ring before first puff")
		await Kit.steps(self,floori(HZ*Tuning.f("combo.space_exit_telegraph_s")*0.47))
		t.check(not notes.has("cloud") and hits.is_empty() and one.origin==at,"no early transfer")
		if t.check(await until(HZ,func():return one.get("flank_trips",0)==1),"first parcel"):
			t.check(not two.has("flank_trips"),"intake travels outwards")
			if t.check(await until(HZ,func():return two.get("flank_trips",0)==1),"the whole stream can cross"):
				t.check(g.passes==2 and two.life==life and two.t>0.0 and matter.clouds.has(two) and two.id==28714,"same parcel, same clock, no third pass")
				t.check(Matter.clouds_obscure([one,two],g.at+UP,g.at+UP+g.dir) and not Matter.clouds_obscure([one,two],at,at+UP),"real obscuration at destination")
				t.check(hits.size()==1 and notes.has("smoke") and c.obscures(g.at+UP,g.at+UP+g.dir),"one light blow plus a lingering puff")
				pairs_of(m).touch("light","bolt",g.at+UP)
				t.check(not c.obscures(g.at+UP,g.at+UP+g.dir) and matter.clouds.has(two),"reveal leaves transferred matter alone")
	await Kit.close(self,m)


func test_shut_exit_keeps_existing_steam_at_entry() -> void:
	var m := await duel()
	await lane(m,5.96,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.gates.size()==1,"read the mouth"):
		var matter: Matter=m.court.matter
		matter.surface._cloud(matter,28719,c.ev.tip)
		var cloud: Dictionary=matter.clouds.back()
		var g: Dictionary=c.gates[0]
		var notes: Dictionary=c.told
		pairs_of(m).touch("arcane","bolt",g.exit)
		await Kit.steps(self,HZ)
		t.check(notes.has("closed") and g.passes==0 and not cloud.has("flank_trips") and hits.is_empty(),"arcane denied both passes")
	await Kit.close(self,m)

func _turn_to_the_chime(turn: bool) -> void:
	var m := await duel()
	await lane(m, 5.9, 5.0)
	var me := m.wizard(0).f
	var hits := gravity_hits(m, me, ORDER)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 20)
	var c := await rival_casts(m, BOOK[ID])
	if windy_paid(c, ID, "bolt") and t.check(c.gates.size() == 1, "the defender can read the actual exit"):
		var notes: Dictionary = c.told
		var g: Dictionary = c.gates[0]
		if turn:
			aim_at(m, g.exit)
		await Kit.steps(self, HZ)
		t.check(g.passes == 1 and notes.has("ward") == turn, "a Ward turned to the flank stops the jet")
		t.check(hits.size() == (0 if turn else 1) and notes.has("paid_off") != turn, "one wound or a real Ward")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func test_a_second_real_hand_moves_settled_smoke_without_renewing_its_life() -> void:
	var m := await duel()
	await lane(m,5.87,5.0)
	var f := m.wizard(1).f
	var bank := await rival_casts(m,BOOK["heavy_smoke"])
	if windy_paid(bank,"heavy_smoke","bolt"):
		var notes: Dictionary = bank.told
		if t.check(await until(HZ,func():return notes.has("poured")),"the other hand paid for a bank"):
			var smoke: Dictionary = bank.banks[0]
			var before: Vector3 = smoke.at
			var expiry: float = smoke.end
			var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
			if windy_paid(c,ID,"bolt") and t.check(c.gates.size()==1,"a single opposing smoke gate"):
				var gate: Dictionary = c.gates[0]
				var token: int = c.cast_id
				var crossed := await until(2*HZ,func():return smoke.get("pipe_cast",-1)==token)
				if t.check(crossed and is_instance_valid(bank),"the second payment drew the existing smoke in"):
					var after: Vector3 = smoke.at
					t.check(before.distance_to(after)>2.3 and after.distance_to(gate.at)<0.17,"same bank on the far floor")
					t.check(gate.passes==2 and smoke.flank_trips==1 and smoke.end==expiry,"one passage, same expiry")
					t.check(bank.banks.has(smoke) and bank.obscures(after+UP*0.02,after+UP*0.04),"the original spell remains responsible for its smoke")
					await Kit.steps(self,6)
					t.eq(smoke.flank_trips,1,"no repeat in the same intake")
	await Kit.close(self,m)
