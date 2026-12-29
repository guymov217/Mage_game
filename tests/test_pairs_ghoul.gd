extends "res://tests/edge_blood_kit.gd"
const ID := "ghoul"
const ORDER := "blood+necromancy"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt","burst","beam","wall","nova","rune","raise","imbue"], ORDER+" endings")
	await forms_on_a_man([ID])


func test_all_endings_on_a_moving_toad() -> void:
	await forms_on_a_beast([ID])
	await blood_beast(ID)


func test_other_seat_and_real_ward() -> void:
	await from_the_other_seat([ID])
	await boil_ward(ID)


func test_bot_opportunities() -> void:
	var m := await duel({"foe":"bot","bot_tier":5})
	await lane(m,8.1,5.0)
	if t.check(await until(HZ,func():return m.bot._pairs!=null),"book ready"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1),m.casters[1])
		var foe := {"pos":me.pos+Vector3.LEFT*8.6,"vel":Vector3.ZERO,"slot":0,"airborne":false,"down":false,"drawing":false,"ward":false}
		var offer := func() -> String:
			for row: Dictionary in m.bot._pairs.reasons(me,foe):
				if row.pair==ORDER:
					return row.form
			return ""
		t.eq(offer.call(),"bolt","far choice")
		foe.ward = true
		t.eq(offer.call(),"","no shot into a live Ward")
		foe.ward = false
		foe.pos = me.pos+Vector3.LEFT*5.0
		t.eq(offer.call(),"beam","planted target")
		foe.vel = Vector3.RIGHT*4.1
		t.eq(offer.call(),"wall","moving lane")
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"burst","close rush")
		foe.ward = true
		t.eq(offer.call(),"","no close response into Ward")
		foe.ward = false
		var side := CastBody.side_of(m.bot.input.wand_hand())
		m.wizard(1).f.arm[side].fore.artery = 1.0
		t.eq(offer.call(),"","save the hand with a torn artery")
	await Kit.close(self,m)


func test_paid_beast_specific_contact() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var id := a.get_instance_id()
	var c := await cast_at(d,a,BOOK[ID],"bolt")
	if boil_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		t.check(await until(HZ*2,func():return notes.get("cut",-1)==id and notes.get("pressure",-1)==id),"the physical toad received its own effect")
	await shut(d)



func test_real_paid_dart_wets_the_cut_and_sealing_the_caster_stops_it() -> void:
	for seal: bool in [false,true]:
		var m := await duel()
		await lane(m,7.38,5.0)
		var f := m.wizard(1).f
		var reports := edge_report(m,f,ORDER)
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if boil_paid(c,ID,"bolt") and t.check(c.thrown.size()==1,"one paid dart"):
			var marks: Dictionary = c.told
			var p: SolidPieces.Piece = c.thrown[0]
			t.check(is_equal_approx(p.mass_kg,float(Grammar.element("blood").mass)) and p.wet>0.0 and c.ev.open_cut>0.0,"real fluid and wound")
			if seal:
				var debt: float = c.ev.blood_debt
				pairs_of(m).touch("life","bolt",c.casting_arm().global_position)
				t.check(marks.has("sealed") and c.ev.open_cut==0.0 and c.ev.blood_debt==debt and not p.in_flight(),"the ticket stays paid")
				await Kit.steps(self,HZ)
				t.check(reports.is_empty(),"no posthumous dart")
			elif t.check(await until(HZ,func():return reports.size()>0),"the real dart hits"):
				t.check(reports[0].h.wet>0.0 and reports[0].h.kind=="cut" and marks.has("bare") and not marks.has("risen"),"an empty floor gives only the dart")
		await Kit.close(self,m)


func test_wet_ghoul_spends_health_to_run_then_conducts() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.18,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if boil_paid(c,ID,"bolt"):
		var marks: Dictionary = c.told
		var p: VoxelPart = f.by_name.forearmL
		var keep := PackedInt32Array()
		for i: int in p.fx.size():
			if p.alive[i] and p.fy[i]<=3:
				keep.append(i)
		f.sever(p,{"removed":[],"severed":[]},keep,true)
		p.freeze = true
		p.global_position = foot_of(f)+Vector3.BACK*1.07+UP*0.26
		if t.check(await until(HZ,func():return marks.has("risen")),"a real ghoul rose"):
			var body: Node3D = c.guards[0]
			var hp: float = body.hp
			f.teleport(foot_of(f)+Vector3.FORWARD*3.97,true)
			await Kit.steps(self,HZ/3)
			t.check(body.hp<hp and is_equal_approx(c.run_speed(),float(c.cfg.step_mps)*2.0),"double speed costs health")
			pairs_of(m).touch("lightning","bolt",body.global_position+UP)
			t.check(marks.has("conducted") and c.guards.is_empty() and not body.has_meta(&"raised_by"),"the wet frame falls to current")
	await Kit.close(self,m)


func test_sleeve_returns_to_its_actual_attacker_once() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,1.44,5.0)
	var f := m.wizard(1).f
	var hits := edge_report(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"imbue",f.torso.global_position,0.16)
	if boil_paid(c,ID,"imbue"):
		var marks: Dictionary = c.told
		boil_blow(m)
		t.check(await until(HZ,func():return hits.size()>0),"a reply to the sender")
		boil_blow(m)
		await Kit.steps(self,8)
		t.check(hits.size()==1 and marks.get("sender")==f and marks.get("paid_off")==f,"one return")
	await Kit.close(self,m)


func test_moving_opponent_takes_one_wet_cut_on_empty_ground() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.36,5.0)
	var f := m.wizard(1).f
	var hits := edge_report(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if boil_paid(c,ID,"bolt"):
		for p: VoxelPart in f.parts:
			if is_instance_valid(p) and not p.severed and not p.missing and not p.freeze:
				p.apply_central_impulse(Vector3.LEFT*p.mass*1.31)
		await Kit.steps(self,2)
		t.check(f.torso.linear_velocity.slide(UP).length()>0.29,"actual forward motion")
		await Kit.steps(self,HZ)
		t.check(hits.size()==1 and hits[0].h.kind=="cut" and hits[0].h.wet>0.0,"one ordinary wound and no invented bones")
	await Kit.close(self,m)


func test_return_requires_the_attacking_creature() -> void:
	for accident: bool in [false,true]:
		var d := await room("alchemy_toad")
		var beast: Creature = d.active[0]
		var me := d.wizard.f
		var c := await coat_in_room(d,beast,BOOK[ID])
		if boil_paid(c,ID,"imbue"):
			var marks: Dictionary = c.told
			var ids := []
			c.body_affected.connect(func(f: Fighter): ids.append(f.get_instance_id()))
			me.teleport(Vector3(beast.pos().x,0.0,beast.pos().z)+beast.brain.gaze_axis().slide(UP).normalized()*1.44,true)
			await Kit.steps(self,3)
			var count: int = beast.visual.cell_count()
			var target := beast.get_instance_id()
			me.untouchable = false
			if accident:
				t.check(d.strike_at(d.player()+UP*2.0,"earth",0.4),"falling rock")
			else:
				d.strike(beast,"earth",0.4)
			d.yard.hits.drain()
			t.check(marks.has("shed") and ids.is_empty(),"deferred empty sleeve")
			if accident:
				await Kit.steps(self,18)
				t.check(ids.is_empty() and not marks.has("returned"),"the nearby toad never struck")
			else:
				t.check(await until(HZ,func():return beast.visual.cell_count()<count),"a wet cut on the attacker")
				t.check(ids==[target] and marks.get("returned")==target,"one return to the sender")
		await shut(d)
