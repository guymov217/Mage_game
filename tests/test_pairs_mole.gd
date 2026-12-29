extends "res://tests/dark_floor_kit.gd"
const ID := "mole"
const ORDER := "earth+beasts"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]),["bolt","burst","beam","wall","nova","rune","raise","imbue"],ORDER+" endings")
	await forms_on_a_man([ID])


func test_all_endings_on_a_moving_toad() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_other_seat_and_real_ward() -> void:
	await from_the_other_seat([ID])
	await windy_ward(ID)


func test_coat_sender_identity_and_bystander() -> void:
	await windy_sleeve(ID)
	await windy_beast(ID,false)
	await windy_beast(ID,true)


func test_actual_moving_target() -> void:
	await moving_aperture(ID,ORDER)


func test_paid_beast_specific_contact() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var who := a.get_instance_id()
	var c := await cast_at(d,a,BOOK[ID],"bolt")
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		t.check(await until(HZ*2,func():return notes.has('hammer') and notes.get("pressure",-1)==who),"contact on a live toad")
	await shut(d)


func test_bot_opportunities() -> void:
	await friendly_flue(ID,ORDER)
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
		t.eq(offer.call(),"bolt","far approach")
		foe.ward = true
		t.eq(offer.call(),"","do not spend the Bolt on a ward")
		foe.ward = false
		foe.pos = me.pos+Vector3.LEFT*5.0
		t.eq(offer.call(),"beam","near still opportunity")
		foe.vel = Vector3.RIGHT*4.1
		t.eq(offer.call(),"rune","hidden step")
		foe.airborne = true
		t.eq(offer.call(),"","no rune under a jumper")
		foe.airborne = false
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"nova","close rush")
		foe.ward = true
		t.eq(offer.call(),"","skip close ward")
	await Kit.close(self,m)


func test_real_crater_precedes_a_moving_ridge_and_ankle_cut() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.04,5.0)
	var f := m.wizard(1).f
	var blows := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("tunnel") and not blows.is_empty()),"a rock struck a real body above intact paving"):
			var animal: Node3D = c.pets[0]
			t.check(blows[0].h.kind=="blunt" and animal.has_meta(&"raised_by") and animal.collision_layer==0,"real impact and one hidden summon")
			f.teleport(foot_of(f)+Vector3.RIGHT*1.27,true)
			if t.check(await until(HZ*2,func():return notes.has("ridge")),"ground advance telegraphed"):
				t.check(animal.wake.size()>1 and animal.global_position.distance_to(notes.tunnel)>0.42,"actual moving summit")
				if t.check(await until(HZ,func():return blows.size()>1),"another hit after the warning"):
					t.check(blows[1].h.kind=="cut" and blows[1].part==notes.bite and notes.bite!=f.torso and animal.exposed,"a surfaced ankle bite")
	await Kit.close(self,m)


func test_escape_the_warned_emergence_then_scare_off_the_mole() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.8,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.has("ridge")),"an announced position"):
			f.teleport(foot_of(f)+Vector3.FORWARD*2.72,true)
			t.check(await until(HZ,func():return notes.has("evaded")),"missed the moving foe")
			var animal: Node3D = c.pets[0]
			pairs_of(m).touch("psychic","bolt",animal.global_position+UP*0.27)
			t.check(notes.has("scared") and not notes.has("bite") and not animal.has_meta(&"raised_by"),"no bite or occupied slot")
	await Kit.close(self,m)


func test_frozen_ground_over_the_tunnel_strands_the_animal() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.71,5.0)
	var c := await cast_pair(m,BOOK[ID],"bolt",m.wizard(1).f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(2*HZ,func():return notes.has("ridge")),"an uncovered run"):
			var animal: Node3D = c.pets[0]
			var a := animal.global_position
			var pool: Dictionary = pairs_of(m).water_floor.lay(a,1.12,3.0)
			pairs_of(m).touch("ice","cold",a+UP*0.12)
			t.check(not pool.is_empty() and pool.chill>0.0,"a real ice crust above it")
			t.check(await until(HZ,func():return notes.has("stranded")) and not notes.has("bite"),"no emergence through the ice")
	await Kit.close(self,m)


func test_air_turns_the_actual_rock_before_its_crater() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,8.31,5.0)
	var c := await cast_pair(m,BOOK[ID],"bolt",m.wizard(1).f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(not c.thrown.is_empty(),"travelling stone"):
		var p: SolidPieces.Piece = c.thrown[0]
		var before := p.vel
		var notes: Dictionary = c.told
		pairs_of(m).touch("air","bolt",p.pos)
		t.check(notes.has("deflected") and p.vel.angle_to(before)>0.45,"rock really turns")
		await Kit.steps(self,HZ)
		t.check(not notes.has("hammer"),"no automatic direct strike along the abandoned line")
	await Kit.close(self,m)
