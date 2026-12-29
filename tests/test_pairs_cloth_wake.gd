extends "res://tests/aperture_kit.gd"
const ID := "cloth_wake"
const ORDER := "shadow+animation"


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
		t.eq(offer.call(), "burst", "punish the rush")
	await Kit.close(self, m)


func test_actual_moving_target() -> void:
	await moving_aperture(ID,ORDER)


func _curtain(m: DuelMatch,at: Vector3) -> Breakable:
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.62,1.14,0.071)
	var b := Breakable.make(m.court,"curtain","wood",at,0.0,shape,Vector3.ZERO,[],{},false)
	b.has_chunk_model = false
	return b


func test_untouched_bare_floor_and_a_spent_hanging() -> void:
	for has_cloth: bool in [false,true]:
		var m := await duel()
		await lane(m,5.36,5.0)
		var w := m.wizard(1)
		var hits := gravity_hits(m,w.f,ORDER)
		var hanging := _curtain(m,w.f.torso.global_position+Vector3.FORWARD*1.65) if has_cloth else null
		var c := await cast_pair(m,BOOK[ID],"bolt",w.f.torso.global_position)
		if windy_paid(c,ID,"bolt"):
			var marks: Dictionary = c.told
			if has_cloth:
				if t.check(await until(2*HZ,func():return marks.has("sleeve")),"cloth drops and runs to the wand"):
					t.check(marks.get("woken")=="hanging" and marks.has("landed") and (not is_instance_valid(hanging) or hanging.broken),"the real hanging was spent")
					t.check(w.hauled.has(w.wand_side()) and w.hauled.size()==1 and not RuneTrap.takes(w.f).has("step"),"the free hand and feet are his")
					var q: Dictionary = c.sheets[0]
					pairs_of(m).touch("blades","cut",q.at)
					t.check(w.hauled.is_empty() and c.leases.is_empty() and marks.get("dropped")=="cut","a cut frees both hand and slot")
			else:
				await Kit.steps(self,HZ)
				t.check(marks.has("bare") and not marks.has("woken") and w.hauled.is_empty(),"no invented cloth on bare stone")
			t.eq(hits.size(),1,"the wisp is the only wound")
		await Kit.close(self,m)


func test_fallen_robe_becomes_a_real_rug_at_the_rune() -> void:
	var m := await duel()
	await lane(m,5.29,5.0)
	var w := m.wizard(1)
	var foot := w.f.torso.global_position
	foot.y = 0.0
	w.f.teleport(foot+Vector3.FORWARD*3.1,true)
	var c := await cast_pair(m,BOOK[ID],"rune",foot)
	if windy_paid(c,ID,"rune"):
		var marks: Dictionary = c.told
		await Kit.steps(self,HZ)
		var cells := []
		for i in 4:
			for j in 5:
				var pt := foot+Vector3(i*0.04,0.036,0.92+j*0.04)
				cells.append([Transform3D(Basis(),pt),Color("261b40"),0])
		var scrap := ClothPiece.make(m.court,cells,0.04,"cloth",Vector3.ZERO,99,w.f)
		scrap.freeze = true
		scrap.asleep = true
		m.court.cloth.pieces.append(scrap)
		w.f.teleport(foot,true)
		if t.check(await until(HZ,func():return marks.has("ankle")),"a real fallen robe grips the stepping leg"):
			t.check(marks.get("woken")=="rag" and not is_instance_valid(scrap) and w.hauled.is_empty(),"the rag is spent and both hands remain free")
			var q: Dictionary = c.sheets[0]
			var g: Node = q.hold
			t.check(is_instance_valid(g) and not g.done and g.f==w.f,"one live grip")
			pairs_of(m).touch("fire","bolt",q.at)
			t.check(g.done and c.sheets.is_empty() and c.leases.is_empty(),"fire lets go immediately")
	await Kit.close(self,m)


func test_necromancy_turns_the_loose_sheet_against_its_author() -> void:
	var m := await duel()
	await lane(m,4.07,5.0)
	var me := m.wizard(0)
	var w := m.wizard(1)
	_curtain(m,w.f.torso.global_position+Vector3.FORWARD*1.46)
	var c := await cast_pair(m,BOOK[ID],"bolt",w.f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ,func():return marks.has("woken")),"a real loose sheet"):
			var q: Dictionary = c.sheets[0]
			pairs_of(m).touch("necromancy","bolt",q.at)
			t.check(q.f==me.f and marks.get("seized")==me.f.get_instance_id(),"a change of quarry")
			if t.check(await until(2*HZ,func():return marks.has("sleeve")),"a reversed chase"):
				t.check(me.hauled.has(me.wand_side()) and w.hauled.is_empty() and not c.struck.has(me.f.get_instance_id()),"only the original victim took a hit")
				c.retire()
				t.check(me.hauled.is_empty() and c.leases.is_empty(),"retirement releases the hand")
	await Kit.close(self,m)


func test_later_arm_ownership_survives_falling_cloth() -> void:
	var m := await duel()
	await lane(m,5.71,5.0)
	var w := m.wizard(1)
	_curtain(m,w.f.torso.global_position+Vector3.FORWARD*1.53)
	var c := await cast_pair(m,BOOK[ID],"bolt",w.f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var marks: Dictionary = c.told
		if t.check(await until(2*HZ,func():return marks.has("sleeve")),"a real bound arm"):
			var side := w.wand_side()
			var later := w.f.torso.global_position+Vector3.RIGHT
			w.hauled[side] = later
			await Kit.steps(self,3)
			t.check(w.hauled.get(side)==later and marks.get("dropped")=="loose","do not release a different spell's grip")
			w.hauled.erase(side)
	await Kit.close(self,m)
