extends "res://tests/aperture_kit.gd"
const ID := "spark_fork"
const ORDER := "size+lightning"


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
	await aperture_bot(ORDER)
	await friendly_flue(ID, ORDER)


func test_real_moving_target() -> void:
	await moving_aperture(ID,ORDER)


func test_jump_radius_follows_impact_and_is_reversible() -> void:
	for back in [false,true]:
		var ranges := []
		for gap: float in [3.0,10.61]:
			var m := await lab_match(BOOK[ID])
			await lane(m,gap,5.0)
			var f := m.wizard(1).f
			var aim := f.torso.global_position
			var hits := gravity_hits(m,f,ORDER)
			var c := await small_cast(m,ID,aim) if back else await cast_pair(m,BOOK[ID],"bolt",aim)
			if windy_paid(c,ID,"bolt"):
				var notes: Dictionary = c.told
				if t.check(await until(HZ,func():return hits.size()==1),"one delivered spark"):
					t.check(hits[0].h.charge_e>0.0 and notes.has("limp") and notes.has("hop_m"),"scaled charge at the real target")
					t.check(float(notes.hop_m)<=3.001 and not f.has_meta(&"measure_owner"),"only the spark grows")
					ranges.append(float(notes.hop_m))
			await Kit.close(self,m)
		if t.check(ranges.size()==2,"both distances"):
			t.eq(ranges[1] > ranges[0],not back,"orientation reverses the jump radius")


func test_earth_interrupts_the_spark() -> void:
	await cancel_shot(ID,ORDER)


func test_only_a_delivered_spark_can_continue_to_adjacent_iron() -> void:
	for deny in [false,true]:
		var m := await lab_match(BOOK[ID],{"foe":"still"})
		await lane(m,10.75,5.0)
		var f := m.wizard(1).f
		var shape := BoxShape3D.new()
		shape.size = Vector3(0.55,2.42,0.22)
		var near := foot_of(f) + Vector3.BACK * 1.36
		var iron := Breakable.make(m.court,"","iron",near,0.0,shape,Vector3.UP * 1.21,[],{},false,50.0)
		await Kit.steps(self,3)
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt") and t.check(c.thrown.size() == 1,"one launched spark"):
			var p: SolidPieces.Piece = c.thrown[0]
			var marks: Dictionary = c.told
			var waiting: Dictionary = c._measure_hits.waiting
			var receipt := {}
			m.court.solid.contacted.connect(func(piece: SolidPieces.Piece, hit: Dictionary) -> void:
				if piece == p and hit.get("fighter") == f and waiting.size() == 1:
					receipt["first"] = waiting.keys()[0]
					f.untouchable = deny)
			m.court.hits.landed.connect(func(h: HitEvent, target: Fighter, _part: VoxelPart, result: Dictionary) -> void:
				if target == f and receipt.get("first") == h:
					receipt["denied"] = result.is_empty() or result.get("blocked",false))
			t.check(await until(HZ,func(): return receipt.has("denied")), "the swept root actually reached HitQueue")
			f.untouchable = false
			await Kit.steps(self,6)
			t.check(receipt.get("denied") == deny and is_instance_valid(iron) and not iron.broken,"real denial with intact nearby iron")
			t.eq(marks.has("pressure"),not deny,"the opposing root alone receives the primary pressure")
			t.eq(marks.get("links",0),0 if deny else 1,"one visible branch to iron only after acceptance")
			t.eq(marks.has("hop_m"),not deny,"rejection cannot even start a second search")
		await Kit.close(self,m)


func test_real_wet_relay_needs_long_flight() -> void:
	for gap: float in [4.05,10.87]:
		var m := await lab_match(BOOK[ID],{"foe":"still"})
		await lane(m,gap,5.0)
		var f := m.wizard(1).f
		var hits := gravity_hits(m,f,ORDER)
		var shape := BoxShape3D.new()
		shape.size = Vector3(0.25,2.44,1.3)
		var at := foot_of(f)-Vector3.RIGHT*1.86
		var b := Breakable.make(m.court,"","iron",at,0.0,shape,Vector3.UP * 1.22,[],{},false,50.0)
		m.casters[0].cast.connect(func(_ev: CastEvent):
			Matter.current.wet_part(f.torso,1.0),CONNECT_ONE_SHOT)
		await Kit.steps(self,3)
		var c := await cast_pair(m,BOOK[ID],"bolt",at+Vector3.UP*1.24)
		if windy_paid(c,ID,"bolt"):
			var marks: Dictionary = c.told
			await Kit.steps(self,HZ)
			t.check(is_instance_valid(b) and not b.broken and marks.has("hop_m"),"intact metal contact starts a search")
			t.eq(marks.has("linked_body"),gap>8.0,"only full flight can bridge this gap")
			t.eq(hits.size(),1 if gap>8.0 else 0,"no independent second root")
			if not hits.is_empty():
				t.check(hits[0].h.get_meta(&"current_link",false) and marks.has("link_limp"),"secondary charge and real limp")
		await Kit.close(self,m)
