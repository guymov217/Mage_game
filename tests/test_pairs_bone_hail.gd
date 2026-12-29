extends "res://tests/gravity_kit.gd"
const ID := "bone_hail"
const ORDER := "gravity+necromancy"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]),["bolt","burst","beam","wall","nova","rune","raise","imbue"],ORDER+" endings")
	await forms_on_a_man([ID])


func test_all_endings_on_a_moving_toad() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_other_seat_and_real_ward() -> void:
	await from_the_other_seat([ID])
	await sky_ward(ID)


func test_coat_sender_identity_and_bystander() -> void:
	await windy_sleeve(ID)
	await windy_beast(ID,false)
	await windy_beast(ID,true)


func test_bot_opportunities() -> void:
	await gravity_bot(ORDER)


func test_stray_impact_cannot_queue_a_late_hail_or_sentry() -> void:
	var d := await room("alchemy_toad")
	var bystander: Creature = d.active[0]
	var me := d.wizard.f
	var c := await coat_in_room(d,bystander,BOOK[ID])
	if windy_paid(c,ID,"imbue"):
		var notes: Dictionary = c.told
		var victims: Dictionary = c.struck
		me.teleport(bystander.pos().slide(UP)+bystander.brain.gaze_axis().slide(UP).normalized()*1.28,true)
		await Kit.steps(self,3)
		t.check(c.brushes(bystander,d.player(),float(c.cfg.coat_m))!=null,"a real bystander lies inside the radius")
		me.untouchable = false
		t.check(d.strike_at(d.player()+UP*2.0,"earth",0.4),"the falling stone hits the wearer")
		d.yard.hits.drain()
		t.check(notes.has("shed") and c.coat<=0.0,"one spent coat")
		await Kit.steps(self,ceili(HZ*(Tuning.f("combo.gravity_drop_delay_s")+Tuning.f("combo.bone_hail.assemble_s")))+15)
		t.check(not notes.has("marker") and not notes.has("risen") and victims.is_empty(),"no deferred blow or summon against the bystander")
	await shut(d)


func _chip(m: DuelMatch,a: Vector3) -> SolidPieces.Piece:
	var p := m.court.solid.spawn({"cls":"bone","school":"necromancy","mat":"bone_chunk",
		"heat":0.0,"size_m":0.17,"mass_kg":0.58,"pos":a+UP*0.11,"vel":Vector3.ZERO})
	p.state = SolidPieces.REST
	p.hits = 1
	p.rest_t = -10.0
	return p


func test_paid_thin_hail_warns_once_and_respects_cover_and_lift() -> void:
	await gravity_warning(ID,ORDER)


func test_three_existing_chips_make_a_measured_series_in_one_budget() -> void:
	var m := await duel()
	await lane(m,6.5,5.0)
	var f := m.wizard(1).f
	var at := foot_of(f)
	var pile := []
	for i in 3:
		pile.append(_chip(m,at+Vector3.FORWARD.rotated(UP,TAU*i/3)*1.23))
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.marks.size()==1,"one stationary target"):
		var q: Dictionary = c.marks[0]
		var cap: float = c.budget
		t.check(q.air.size()==3 and pile.all(func(p):return p.state==SolidPieces.GONE),"the elevated mass cannot be used by a second cast")
		if t.check(await until(HZ,func():return hits.size()>=3),"separate knocks at the warning"):
			await Kit.steps(self,HZ/5)
			var amount := 0.0
			for hit: Dictionary in hits:
				var h: HitEvent = hit.h
				amount += h.momentum()
				t.check(h.velocity.y<0.0 and not h.can_sever and h.kind=="blunt","a blunt bone came from overhead")
			t.check(amount<=cap+0.001 and hits.size()<=4,"the shower shares one paid budget")
			t.check(q.stock.size()==4 and q.stock.all(func(p):return p.cls=="bone" and p.hits>=1),"each drop leaves spent physical bone")
			pairs_of(m).touch("life","bolt",q.at)
			await Kit.steps(self,HZ)
			t.check(not is_instance_valid(c) or not is_instance_valid(c.runner),"a cleansed site cannot assemble later")
	await Kit.close(self,m)


func test_grip_belongs_only_to_a_body_still_on_the_bones() -> void:
	for stay: bool in [true,false]:
		var m := await duel()
		await lane(m,6.4,5.0)
		var f := m.wizard(1).f
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt") and t.check(c.marks.size()==1,"the first shadow"):
			var q: Dictionary = c.marks[0]
			var marks: Dictionary = c.told
			if t.check(await until(HZ,func():return marks.has("landed")),"physical impact before the assembly"):
				await Kit.steps(self,roundi(HZ*0.41))
				t.check(not marks.has("risen") and q.stock.size()==1,"the player has a real escape window")
				f.teleport(q.at+Vector3.FORWARD*(0.41 if stay else 3.42),true)
				if t.check(await until(HZ,func():return marks.has("risen")),"the material joins one frame"):
					var g: Node3D = c.runner
					t.check(g.has_meta(&"raised_by") and q.stock[0].state==SolidPieces.GONE,"only the spent seed pays for this summon")
					if stay:
						t.check(marks.has("gripped") and marks.gripped.fighter==f and not RuneTrap.claim_control(f,0.1),"shared control goes to the remaining leg")
						var link: Node = g.chain
						pairs_of(m).touch("life","bolt",g.global_position+UP*0.07)
						t.check(is_instance_valid(link) and link.done and not is_instance_valid(c.runner),"life frees even a newly gripped leg")
					else:
						var begin := g.global_position
						t.check(marks.has("sentry") and not marks.has("gripped"),"the escaped body is free")
						await Kit.steps(self,HZ/2)
						t.check(g.global_position.distance_to(begin)>0.15 and not marks.has("gripped"),"the unspent hand walks instead of reaching remotely")
		await Kit.close(self,m)


func test_bone_rain_wall_becomes_breakable_physical_cover() -> void:
	var m := await duel()
	await lane(m,8.3,5.0)
	var mid := foot_of(m.wizard(0).f).lerp(foot_of(m.wizard(1).f),0.5)
	var c := await cast_pair(m,BOOK[ID],"wall",mid)
	if windy_paid(c,ID,"wall"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ*2,func():return marks.has("fenced")),"the rain grows physical ribs"):
			var rail: StaticBody3D = c.rails.keys()[0]
			var a := rail.global_position
			t.check(not c.sees(a+Vector3.RIGHT,a-Vector3.RIGHT) and not marks.has("risen"),"the solid fence blocks both sides without a summon")
			pairs_of(m).touch("life","bolt",a)
			t.check(rail.collision_layer==0 and not c.rails.has(rail),"a cleansed section opens immediately")
	await Kit.close(self,m)


func test_removed_drop_and_a_new_chip_cannot_pay_the_pending_assembly() -> void:
	var m := await duel()
	await lane(m,7.13,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.marks.size()==1,"one fixed mark"):
		var q: Dictionary = c.marks[0]
		var notes: Dictionary = c.told
		f.teleport(q.at+Vector3.FORWARD*3.6,true)
		if t.check(await until(HZ,func():return notes.has("landed")),"the paid chip arrives"):
			await Kit.steps(self,HZ/3)
			if t.check(q.stock.size()==1 and not c._material(q).is_empty(),"one eligible bone before eviction"):
				var old: SolidPieces.Piece = q.stock[0]
				m.court.solid.pieces.erase(old)
				var substitute := _chip(m,old.pos.slide(UP))
				t.check(c._material(q).is_empty(),"a stale object is no longer loose matter in this court")
				await Kit.steps(self,HZ)
				t.check(notes.has("empty") and not notes.has("risen") and substitute.state!=SolidPieces.GONE,"no replacement and no ghost skeleton")
	await Kit.close(self,m)
