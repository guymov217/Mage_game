extends "res://tests/dark_floor_kit.gd"
const ID := "life_seal"
const ORDER := "life+arcane"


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
		t.eq(offer.call(),"wall","ground crossing")
		foe.airborne = true
		t.eq(offer.call(),"","no low crossing under a jumper")
		foe.airborne = false
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"nova","close rush")
		foe.ward = true
		t.eq(offer.call(),"","skip close ward")
	await Kit.close(self,m)


func test_real_body_contact_in_a_creature_room() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var who := a.get_instance_id()
	var c := await cast_at(d,a,BOOK[ID],"bolt")
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		t.check(await until(HZ*2,func():return notes.get("pressure",-1)==who),"physical contact on a live toad")
	await shut(d)


func _slice(f: Fighter,p: VoxelPart,kind := "edge") -> Dictionary:
	var h := {"type":kind,"point":p.to_global(Vector3.BACK*p.half_ext.z),"dir":-p.global_basis.z.normalized(),"axis":p.global_basis.x.normalized(),"impulse":3.14,"hardness":0.78,"sharpness":0.91,"nosever":true,"bone_safe":true}
	return f.apply_hit(p,h)


func test_one_new_cut_heals_the_wounded_sender_not_the_mark_or_the_next_hit() -> void:
	var m := await duel()
	await lane(m,6.08,5.0)
	var f := m.wizard(1).f
	var me := m.wizard(0).f
	f.set_armor_pieces([])
	me.blood = 69.0
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("parasite") and not hits.is_empty()),"the marked enemy actually took the pod"):
			var p: VoxelPart = f.arm.L.fore
			_slice(f,p,"blunt")
			var flow := p.bleed
			var reserve := me.blood
			t.check(f.has_meta(&"ord_life_seal") and not notes.has("gain") and hits.size()==1,"neither the pod nor another blunt blow drew the reward")
			var res := _slice(f,p)
			var share := minf(float(c.cfg.heal_cap),float(res.dmg)*Tuning.f("combo.payload_share"))
			t.check(res.dmg>0.0 and p.bleed>flow and notes.get("paid_from")==p,"actual fresh cut on a different part remains open")
			t.check(is_equal_approx(me.blood,reserve+share) and not f.has_meta(&"ord_life_seal"),"one transfer bounded by real injury")
			var after := me.blood
			_slice(f,f.arm.R.fore)
			t.check(me.blood==after and RuneTrap.claim_control(f,0.1),"a second cut pays nothing and control is free")
	await Kit.close(self,m)


func test_a_friendly_seal_closes_only_new_flow_on_the_same_wound() -> void:
	var m := await duel()
	await lane(m,5.83,5.0)
	var f := m.wizard(1).f
	for body: Fighter in [f,m.wizard(0).f]:
		body.set_meta(&"duel_side",0)
		body.set_meta(&"duel_players",4)
	f.set_armor_pieces([])
	var p: VoxelPart = f.arm.R.fore
	p.bleed = 1.18
	p.artery = 0.61
	var hits := gravity_hits(m,f,ORDER)
	var before := _voxels(f)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("stored")),"a friendly pod stored help"):
			t.check(hits.is_empty() and before==_voxels(f) and not notes.has("pressure") and p.bleed>0.0,"no friendly injury, immediate stitch or shove")
			var old := Vector2(p.bleed,p.artery)
			var res := _slice(f,p)
			t.check(res.dmg>0.0 and notes.get("closed")==p and Vector2(p.bleed,p.artery)==old,"the incoming damage happened, only its additional flow stopped")
			var other: VoxelPart = f.arm.L.fore
			_slice(f,other)
			t.check(other.bleed>0.0 and not f.has_meta(&"ord_life_seal") and not notes.has("gain"),"no second use or transfer")
	await Kit.close(self,m)


func test_fire_or_space_releases_before_the_cut_without_any_healing() -> void:
	for school: String in ["fire","space"]:
		var m := await duel()
		await lane(m,6.16,5.0)
		var f := m.wizard(1).f
		f.set_armor_pieces([])
		var me := m.wizard(0).f
		me.blood = 71.0
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			if t.check(await until(HZ,func():return notes.has("parasite")),"an active parasite"):
				pairs_of(m).touch(school,"bolt",f.torso.global_position)
				var before := me.blood
				_slice(f,f.arm.R.fore)
				t.check(notes.has("cleared") and not notes.has("gain") and me.blood==before and f.arm.R.fore.bleed>0.0,"the cut remains and the severed seal pays nothing")
		await Kit.close(self,m)


func test_a_paid_beam_charges_once_and_cannot_rearm_or_overheal() -> void:
	var m := await duel()
	await lane(m,6.09,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces([])
	var me := m.wizard(0).f
	var c := await cast_pair(m,BOOK[ID],"beam",f.torso.global_position)
	if windy_paid(c,ID,"beam"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ/2,func():return float(notes.get("charged",0))>0.12),"live beam contact charged the seal"):
			me.blood = 99.94
			_slice(f,f.arm.L.fore)
			t.check(is_equal_approx(me.blood,100.0) and float(notes.get("gain",9))<0.061,"only actual missing health was restored")
			await Kit.steps(self,HZ/4)
			t.check(not f.has_meta(&"ord_life_seal"),"continuing to hold the same paid beam never rearms a spent seal")
		m.court.caster.unpress(m.court.caster.wand_hand())
	await Kit.close(self,m)
