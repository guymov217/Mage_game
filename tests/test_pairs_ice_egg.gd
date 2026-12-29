extends "res://tests/dark_floor_kit.gd"
const ID := "ice_egg"
const ORDER := "ice+beasts"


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
		t.check(await until(HZ*2,func():return notes.has('hit') and notes.get("pressure",-1)==who),"contact on a live toad")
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
		t.eq(offer.call(),"burst","close rush")
		foe.ward = true
		t.eq(offer.call(),"","skip close ward")
	await Kit.close(self,m)


func test_the_same_spent_shard_rides_a_limb_then_hatches_on_it() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.19,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("egg")),"an actual socket after a paid strike"):
			var q: Dictionary = c.eggs[0]
			var piece: SolidPieces.Piece = q.piece
			t.check(piece in m.court.solid.lodged_on(f) and piece.contacts==1 and piece.hits==1 and piece.caster==m.wizard(0).f,"one physical spent piece and original caster")
			var socket: Vector3 = q.p.to_local(m.court.solid.world_xform(piece).origin)
			f.teleport(foot_of(f)+Vector3.FORWARD*0.91,true)
			await Kit.steps(self,HZ/3)
			t.check(piece.state==SolidPieces.LODGED and q.p.to_local(m.court.solid.world_xform(piece).origin).distance_to(socket)<0.014 and not notes.has("hatched"),"the socket follows the actual limb throughout the warning")
			if t.check(await until(HZ*3,func():return hits.size()>=2),"a second paid bite"):
				t.check(hits[1].part==q.p and hits[1].h.kind=="cut" and piece.state==SolidPieces.GONE,"spent shell consumed at the same wound")
				t.check(c.age>=q.due and c.pets.size()==1 and c.pets[0].get_meta(&"raised_by",-1)==m.wizard(0).f.get_instance_id(),"one delayed summon in the original owner's slot")
	await Kit.close(self,m)


func test_a_real_wand_swap_extracts_the_socket_and_spends_a_tear() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.28,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("egg")),"a pullable wound"):
			var piece: SolidPieces.Piece = c.eggs[0].piece
			var ci: CasterInput = m.inputs[1]
			t.check(ci.swap_hand(),"the defender uses the actual swap action")
			t.check(await until(HZ,func():return notes.has("pulled") and hits.size()==2),"one additional wound for the extracted shard")
			await Kit.steps(self,HZ*2)
			t.check(piece.state!=SolidPieces.LODGED and not piece.has_meta(&"egg_owner") and notes.has("torn") and not notes.has("hatched"),"no hidden timer after a paid extraction")
	await Kit.close(self,m)


func test_fire_in_the_wound_hatches_early_at_reduced_health() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.53,5.0)
	var c := await cast_pair(m,BOOK[ID],"bolt",m.wizard(1).f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("egg")),"an egg in real flesh"):
			var q: Dictionary = c.eggs[0]
			pairs_of(m).touch("fire","burn",m.court.solid.world_xform(q.piece).origin)
			if t.check(await until(HZ/2,func():return notes.has("hatched")),"heated shell opens immediately"):
				t.check(c.age<q.due+0.16 and c.age<float(q.born)+Tuning.f("combo.ice_egg.hatch_s") and notes.has("early"),"hatch happened before the original deadline")
				t.check(is_equal_approx(notes.health,float(c.cfg.hp)*Tuning.f("combo.payload_share")*float(c.cfg.warm_k)),"a weaker physical hatchling")
	await Kit.close(self,m)


func test_fire_on_a_flying_egg_cannot_leave_a_paid_socket() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,8.64,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(not c.thrown.is_empty(),"an airborne shard"):
		var p: SolidPieces.Piece = c.thrown[0]
		var notes: Dictionary = c.told
		pairs_of(m).touch("fire","burn",p.pos)
		await Kit.steps(self,HZ)
		t.check(notes.has("melted") and p.state==SolidPieces.GONE and not notes.has("pressure") and m.court.solid.lodged_on(f).is_empty(),"flight counter destroys the actual ice")
	await Kit.close(self,m)


func test_a_bare_spare_hand_cannot_tear_a_lodged_egg() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.42,5.0)
	var wiz := m.wizard(1)
	var f := wiz.f
	var ci: CasterInput = m.inputs[1]
	var before := ci.wand_hand()
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("egg")),"a real socket is waiting"):
			var side := wiz.wand_side()
			var w := f.release(side)
			preload("res://scripts/duel/pairs/pick_claim.gd").lease(f,w,side)
			t.check(ci.wand_hand()!=before and ci.holds_wand(ci.wand_hand()),"the unarmed owner may still act")
			await Kit.steps(self,2)
			t.check(c.eggs.size()==1 and not notes.has("torn") and not notes.has("pulled"),"a disarm cannot inflict the voluntary extraction wound")
			if t.check(preload("res://scripts/duel/pairs/pick_claim.gd").catch_wand(f,w,side),"give the actual wand back"):
				t.check(ci.swap_hand(),"choose the manual shake-out")
				t.check(await until(HZ,func():return notes.has("torn")),"a real change of grip can still extract the ice")
	await Kit.close(self,m)
