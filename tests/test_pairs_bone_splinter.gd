extends "res://tests/dark_floor_kit.gd"
const Stitcher := preload("res://scripts/duel/pairs/life_suture.gd")
const ID := "bone_splinter"
const ORDER := "necromancy+blood"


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
		t.eq(offer.call(),"rune","moving lane")
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"burst","close rush")
		foe.ward = true
		t.eq(offer.call(),"","no close response into Ward")
	await Kit.close(self,m)


func test_paid_beast_specific_contact() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var id := a.get_instance_id()
	var c := await cast_at(d,a,BOOK[ID],"bolt")
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		t.check(await until(HZ*2,func():return notes.get("cut",-1)==id and notes.get("pressure",-1)==id),"the physical toad received its own effect")
	await shut(d)



func test_a_real_lodged_chip_spends_only_the_first_stitch() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.31,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces([])
	await Kit.steps(self,4)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var marks: Dictionary = c.told
		t.check(is_zero_approx(c.ev.blood_debt),"no caster wound from this order")
		if t.check(await until(2*HZ,func():return marks.has("splinter")),"fresh tissue holds a physical chip"):
			var p: VoxelPart = marks.splinter
			var piece: SolidPieces.Piece = c.chips[0].piece
			var start := m.court.solid.world_xform(piece).origin
			f.teleport(foot_of(f)+Vector3.BACK*1.16,true)
			await Kit.steps(self,3)
			t.check(piece in m.court.solid.lodged_on(f) and piece.part==p and m.court.solid.world_xform(piece).origin.distance_to(start)>0.69,"the original chip follows its limb")
			var flow := p.bleed
			t.check(not Stitcher.close(p) and marks.has("extracted") and p.bleed==flow and piece.state!=SolidPieces.LODGED,"one stitch only clears the obstruction")
			t.check(Stitcher.close(p) and is_zero_approx(p.bleed+p.artery),"a second stitch closes the wound")
	await Kit.close(self,m)


func test_a_hot_contact_seals_and_consumes_the_obstruction() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.48,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces([])
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var marks: Dictionary = c.told
		if t.check(await until(2*HZ,func():return marks.has("splinter")),"visible spent bone"):
			var p: VoxelPart = marks.splinter
			var piece: SolidPieces.Piece = c.chips[0].piece
			pairs_of(m).touch("fire","bolt",m.court.solid.world_xform(piece).origin)
			t.check(piece.state==SolidPieces.GONE and marks.has("sealed") and not p.has_meta(&"ord_bone_splinter") and p.bleed==0.0,"no live chip or orphaned anti-heal")
	await Kit.close(self,m)


func test_lost_chip_cannot_consume_the_next_stitch() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m, 5.31, 5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces([])
	await Kit.steps(self, 4)
	var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
	if windy_paid(c, ID, "bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(2 * HZ, func(): return notes.has("splinter")), "a real cut received a chip"):
			var p: VoxelPart = notes.splinter
			var piece: SolidPieces.Piece = c.chips[0].piece
			t.check(piece.part == p and piece.owner_id == c.get_instance_id() and piece.cast == c.cast_id and p.bleed > 0.0, "the chip belongs to this stroke and wound")
			m.court.solid._fall_out(piece, true)
			t.check(Stitcher.close(p) and not p.has_meta(&"ord_bone_splinter") and not notes.has("extracted")
				and is_zero_approx(p.bleed + p.artery), "the first stitch heals once the same physical chip has fallen out")
	await Kit.close(self, m)
