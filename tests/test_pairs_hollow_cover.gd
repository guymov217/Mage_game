extends "res://tests/dark_floor_kit.gd"
const ID := "hollow_cover"
const ORDER := "alchemy+space"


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
		t.eq(offer.call(),"burst","close rush")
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


func _cover(m: DuelMatch,f: Fighter) -> Breakable:
	var hull := BoxShape3D.new()
	hull.size = Vector3(0.49,2.46,2.32)
	var b := Breakable.make(m.court,"ac_low_wall","stone",foot_of(f)+Vector3.LEFT*1.78,0.0,hull,UP*1.23,[],{},false)
	b.has_chunk_model = false
	b.litres_total = 7.6
	return b


func test_the_weak_panel_and_real_airborne_rubble_share_the_removed_stone() -> void:
	var m := await duel()
	await lane(m,6.21,5.0)
	var f := m.wizard(1).f
	var b := _cover(m,f)
	var panel_id := b.get_instance_id()
	var intact := b.hp
	await Kit.steps(self,3)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",b.global_position+UP*1.14)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.has("hatch")),"one actual panel armed a visible exit"):
			if not t.check(is_instance_valid(b) and not b.broken and notes.get("hollow")==panel_id
					and not c.shells.is_empty() and c.shells[0].b==b and c.shells[0].hp<intact,"the bead struck and weakened this surviving panel"):
				await Kit.close(self,m)
				return
			t.check(not b.broken and is_equal_approx((7.6-b.litres_total)*2.5,float(notes.removed_kg)),"the source really lost this mass")
			t.check(hits.is_empty() and notes.hatch.y>f.torso.global_position.y+2.1,"a real warning above the recipient")
			if t.check(await until(HZ,func():return notes.has("dropped")),"the loose rock dropped"):
				var total := 0.0
				for p: SolidPieces.Piece in c.rubble.values():
					total += p.mass_kg
					t.check(p.vel.y<0.0 and p.g>0.0 and p.caster==m.wizard(0).f,"ordinary downward flight")
				t.check(absf(total-float(notes.removed_kg))<0.012,"no surplus material")
				t.check(await until(HZ,func():return hits.size()==1 and notes.has("crushed")),"the solid fragment struck a real body")
			t.check(is_instance_valid(b) and b.struck(b.global_position+UP,8.0,Vector3.RIGHT) and b.broken,"a light tap suffices on the shell")
	await Kit.close(self,m)


func test_arcane_closes_the_exit_but_the_cover_stays_hollow_until_the_reverse() -> void:
	var m := await duel()
	await lane(m,6.29,5.0)
	var f := m.wizard(1).f
	var b := _cover(m,f)
	var panel_id := b.get_instance_id()
	var intact := b.hp
	await Kit.steps(self,3)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",b.global_position+UP*1.12)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.has("hatch")),"the hollow opened"):
			if not t.check(is_instance_valid(b) and not b.broken and notes.get("hollow")==panel_id
					and not c.shells.is_empty() and c.shells[0].b==b and c.shells[0].hp<intact,"the bead struck and weakened this surviving panel"):
				await Kit.close(self,m)
				return
			var worn: float = c.shells[0].hp
			pairs_of(m).touch("arcane","blunt",notes.hatch)
			t.check(notes.has("sealed") and b.has_meta(&"ord_empty_case") and b.litres_total<7.6,"Arcane leaves the shell")
			pairs_of(m).alchemy_contact(c.shells[0].at)
			t.check(notes.has("restored") and not b.has_meta(&"ord_empty_case") and is_equal_approx(b.litres_total,7.6) and b.hp>7.0 and is_equal_approx(b.hp,worn),"Alchemy restores original material")
			await Kit.steps(self,HZ*2)
			t.check(hits.is_empty() and not notes.has("dropped"),"no late cargo")
	await Kit.close(self,m)


func test_leaving_the_announced_column_avoids_the_falling_mass() -> void:
	var m := await duel()
	await lane(m,6.29,5.0)
	var f := m.wizard(1).f
	var b := _cover(m,f)
	await Kit.steps(self,3)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",b.global_position+UP*1.12)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.has("hatch")),"the exit was visible"):
			f.teleport(foot_of(f)+Vector3.FORWARD*2.56,true)
			await Kit.steps(self,HZ*2)
			t.check(notes.has("dropped") and not notes.has("crushed") and hits.is_empty(),"the original column did not pursue the target")
	await Kit.close(self,m)


func test_undo_the_bead_while_it_is_still_in_flight() -> void:
	var m := await duel()
	await lane(m,7.18,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(not c.thrown.is_empty(),"one shallow bead"):
		var p: SolidPieces.Piece = c.thrown[0]
		var d := p.vel
		var notes: Dictionary = c.told
		pairs_of(m).alchemy_contact(p.pos)
		t.check(notes.has("deflected") and p.vel.angle_to(d)>0.2,"deflect the carrier itself")
	await Kit.close(self,m)
