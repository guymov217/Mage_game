extends "res://tests/dark_floor_kit.gd"
const ID := "rattle"
const ORDER := "sound+necromancy"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt","burst","beam","wall","nova","rune","raise","imbue"], ORDER+" endings")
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
		t.eq(offer.call(),"bolt","far choice")
		foe.ward = true
		t.eq(offer.call(),"","no shot into a live Ward")
		foe.ward = false
		foe.pos = me.pos+Vector3.LEFT*5.0
		t.eq(offer.call(),"beam","planted target")
		foe.vel = Vector3.RIGHT*4.1
		t.eq(offer.call(),"burst","moving lane")
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"nova","close rush")
		foe.ward = true
		t.eq(offer.call(),"","no close response into Ward")
	await Kit.close(self,m)


func _cracked(f: Fighter,key: String) -> VoxelPart:
	var p: VoxelPart = f.by_name[key]
	f._fracture(p,Vector3.ZERO,4.0,{},1)
	t.check(p.fracture==1 and not p.fractured,"a real closed crack")
	return p


func test_one_cracked_shin_breaks_without_sever_or_second_control() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.15,5.0)
	var f := m.wizard(1).f
	var left := _cracked(f,"shinL")
	var right := _cracked(f,"shinR")
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.has("rattled")),"the living foe took the pressure"):
			var intended: VoxelPart = c.tremors[f.get_instance_id()].limb
			if t.check(await until(HZ,func():return notes.has("broken_limb")),"the marked crack advances"):
				t.check(notes.broken_limb==intended and intended.fracture==2 and intended.fractured,"one closed break at the chosen limb")
				t.check(not left.severed and not right.severed and left.fracture+right.fracture==3,"the other crack survives intact")
				t.check(notes.has("limp") and not RuneTrap.claim_control(f,0.1),"limp spends the control token")
	await Kit.close(self,m)


func test_life_in_the_warning_window_repairs_the_actual_crack() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.15,5.0)
	var f := m.wizard(1).f
	var p := _cracked(f,"shinR")
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.has("rattled")),"a chance to interrupt"):
			pairs_of(m).touch("life","bolt",p.global_position)
			await Kit.steps(self,HZ/2)
			t.check(notes.get("mended")==p and p.fracture==0 and not p.fractured and not notes.has("broken_limb"),"Life closes the crack before it breaks")
	await Kit.close(self,m)


func test_a_healthy_foe_gets_a_bruise_not_a_free_fracture() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.15,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.has("ached")),"a harmless bone still aches"):
			t.check(notes.ached.fighter==f and not notes.has("limp") and not notes.has("broken_limb"),"the actual contact gets the bruise")
			for p: VoxelPart in f.parts:
				if f.can_break_open(p):
					t.eq(p.fracture,0,"whole limbs stay whole")
	await Kit.close(self,m)


func test_air_disperses_the_front_before_contact() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.38,5.0)
	var f := m.wizard(1).f
	var p := _cracked(f,"shinL")
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(not c.wave.is_empty(),"pressure in flight"):
		var notes: Dictionary = c.told
		pairs_of(m).touch("air","bolt",c.wave.b)
		await Kit.steps(self,HZ)
		t.check(notes.has("broken") and not notes.has("pressure") and not notes.has("rattled") and p.fracture==1,"Air spared a vulnerable shin")
	await Kit.close(self,m)


func test_a_beast_takes_cell_loss_without_wizard_bone_surgery() -> void:
	var d := await room("alchemy_toad")
	var beast: Creature = d.active[0]
	var id := beast.get_instance_id()
	var before: int = beast.visual.cell_count()
	var c := await cast_at(d,beast,BOOK[ID],"bolt")
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.get("rattled")==id),"an accepted beast hit"):
			t.check(beast.visual.cell_count()<before and not notes.has("broken_limb"),"real voxels, no synthetic limb")
	await shut(d)
