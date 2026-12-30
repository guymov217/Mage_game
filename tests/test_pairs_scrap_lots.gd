extends "res://tests/scrap_draw_kit.gd"
const ID := "scrap_lots"
const ORDER := "metal+chaos"


func test_all_eight_paid_forms_against_a_wizard() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]),["bolt","burst","beam","wall","nova","rune","raise","imbue"],"endings in order")
	await forms_on_a_man([ID])


func test_all_eight_in_a_living_room() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_real_ward_and_other_seat() -> void:
	await from_the_other_seat([ID])
	await windy_ward(ID)


func test_read_the_crossing_and_avoid_a_ward() -> void:
	await friendly_flue(ID,ORDER)
	await terrain_offer(ORDER,"wall")


func test_a_moving_rival() -> void:
	await moving_scrap(ID,ORDER,"nature")



func test_matrix_registration_and_no_early_tell() -> void:
	scrap_audit(ORDER)


func _colour(case_: String) -> void:
	var m := await duel()
	await lane(m,6.37,5.0)
	scrap_seed(m,ORDER,"nature" if case_!="drop" else "water")
	var f := m.wizard(1).f
	f.set_armor_pieces([])
	t.check(is_zero_approx(f.armor_weight()) and f.armor_cells(f.by_name.keys()).all==0,"socket in the ordinary wizard")
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position,0.23,1)
	if windy_paid(c,ID,"bolt"):
		scrap_paid(c,ORDER)
		var notes: Dictionary = c.told
		t.check(c.hint=="" and not notes.has("rolled") and not notes.has("revealed"),"the flying slug has no tell")
		if case_=="bend":
			if t.check(not c._slugs().is_empty(),"physical shot before landing"):
				var p: SolidPieces.Piece = c._slugs().front()
				c.spark(p.pos+UP*0.03,0.36)
				t.check(p.has_meta(&"lightning_bent"),"a spark actually turns the slug")
				await Kit.steps(self,HZ)
				t.check(hits.is_empty() and not notes.has("rolled"),"a miss can never settle")
		elif t.check(await until(2*HZ,func():return notes.has("revealed")) and is_instance_valid(c),"a real socket is now lit"):
			var at: Vector3 = notes.revealed
			if case_!="drop":
				var native: Node = c.actor
				var lodged := false
				for pin: SolidPieces.Piece in m.court.solid.lodged_on(f):
					if not is_instance_valid(native) or pin.owner_id!=native.get_instance_id() or pin.caster!=m.wizard(0).f or pin.cast!=c.cast_id:
						continue
					var hole: Vector3 = pin.local*(Vector3.FORWARD*(pin.size_m*0.5-pin.depth))
					if not hits.is_empty() and hits[0].part==pin.part and pin.part.to_global(hole).distance_to(at)<0.04:
						lodged = true
				t.check(lodged,"the first colour follows this order's real metal socket")
			t.eq(notes.rolled,c.ticket.tickets[0].order,"the actual paid order")
			t.check(not hits.is_empty(),"the silver flight produced a paid hit")
			if case_=="fix":
				c.felt("time",at+UP*0.03,0.42,1.0,c.ev.tip)
				t.check(notes.has("fixed") and not c._held().is_empty() and not notes.has("rewound"),"time fixes an existing attachment")
			elif case_ in ["drop","tether"]:
				c.spark(at+UP*0.03,0.41)
				t.check(notes.has("dealt_back") and c._held().is_empty(),"a spark ends the lodged payload")
			else:
				t.check(notes.rolled=="metal+nature" and c.actor.spec.payload=="nature" and c.shown,"the roll uses the native living tether")
	await Kit.close(self,m)


func test_no_reveal_after_a_deflected_miss() -> void:
	await _colour("bend")


func test_charge_hits_a_real_tether() -> void:
	await _colour("tether")


func test_dripping_slug_dislodges_too() -> void:
	await _colour("drop")


func test_fixed_attachment_name_and_owner() -> void:
	await _colour("fix")


func test_slug_reveals_on_attachment() -> void:
	await _colour("reveal")


func test_time_fixes_a_real_legacy_slug_until_a_local_spark() -> void:
	for id: String in ["fire","ice"]:
		var m := await duel()
		await lane(m,6.37,5.0)
		scrap_seed(m,ORDER,id)
		var f := m.wizard(1).f
		f.set_armor_pieces([])
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position,0.23,1)
		if windy_paid(c,ID,"bolt"):
			scrap_paid(c,ORDER)
			var notes: Dictionary = c.told
			if t.check(not c._slugs().is_empty(),"a flying "+id+" slug"):
				var p: SolidPieces.Piece = c._slugs().front()
				c.felt("time",p.pos+UP*0.03,0.4,1.0,c.ev.tip)
				t.check(notes.has("fixed") and not notes.has("rolled") and p.in_flight(),"Time seals the hand without an early tell")
				if t.check(await until(HZ*2,func():return notes.has("revealed")) and is_instance_valid(c),"the actual "+id+" contact settled"):
					var sites: Array = c._held()
					if t.check(not sites.is_empty() and notes.rolled=="metal+"+id,"an exposed attachment of the paid kind"):
						c.spark(sites[0]+UP*0.03,0.56)
						t.check(notes.has("dealt_back") and notes.has("knocked_free") and c._held().is_empty(),"one local counter removes the original attachment")
		await Kit.close(self,m)


func _bank_play(kind: String) -> void:
	var m := await duel({"clear_lane":true,"arena":"courtyard"})
	await lane(m,8.0,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces([])
	var shape := CylinderShape3D.new()
	shape.radius = 0.30
	shape.height = 1.05
	var offset := 3.62 if kind=="shank" else 2.96
	var iron := Breakable.make(m.court,"hub_brazier","bronze",Vector3(0,0.007,offset),0.0,shape,UP*0.525,[],{},false,1.0)
	iron.has_chunk_model = false
	iron.local_box = AABB(Vector3(-0.30,0.0,-0.30),Vector3(0.60,1.05,0.60))
	var defender: CasterInput = m.inputs[1]
	if kind=="ward":
		defender.press(1-defender.wand_hand())
	await Kit.steps(self,22)
	if kind=="ward":
		t.check(DuelWard.held(m.wizard(1)),"the rival raised a real Ward")
	scrap_seed(m,ORDER,"animation")
	var hits := gravity_hits(m,f,ORDER)
	var aim := f.torso.global_position+Vector3(0,0.54,0.0 if kind=="shank" else -1.55)
	var c := await cast_pair(m,BOOK[ID],"bolt",aim,0.23,1)
	if windy_paid(c,ID,"bolt"):
		scrap_paid(c,ORDER)
		var notes: Dictionary = c.told
		if t.check(c._slugs().size()==1 and notes.has("flipper"),"one real metal shot winds a visible paddle"):
			var p: SolidPieces.Piece = c._slugs().front()
			var initial := p.vel
			var pilot := p.owner_id
			var tip: Vector3 = c._flipper.pass
			var hub: Vector3 = notes.flipper
			var first := []
			c.quiet = true
			c._paint_flipper(first)
			await Kit.steps(self,3)
			var next := []
			c._paint_flipper(next)
			t.check(not first.is_empty() and first==next and not notes.has("rolled"),"quiet geometry holds still and keeps the card hidden")
			if kind=="broken":
				iron.away()
			elif kind=="screen":
				flue_cover(m.court,hub.lerp(tip,0.5),Vector3(0.48,0.82,0.057))
			elif kind=="taken":
				p.set_meta(&"catcher_hold",true)
			elif kind=="spark":
				c.spark(p.pos,0.4)
			if kind in ["hit","ward","shank"]:
				if t.check(await until(HZ,func():return notes.has("bank")) and is_instance_valid(c),"live flipper reaches the bolt"):
					t.check(not notes.has("revealed") and hits.is_empty() and not notes.has("rolled"),"the turn itself never pays or tells")
					t.check(p.owner_id==pilot and p.caster==c.source and p.cast==c.cast_id and p in c._slugs(),"the same pilot and paid slug continue")
					t.check(is_equal_approx(initial.length(),p.vel.length()) and p.vel.z>initial.z+2.0 and p.pos.distance_to(tip)<0.30,"a single outward kick at the real passage with no speed gain")
			await Kit.steps(self,2*HZ if kind=="hit" else HZ)
			t.check(not notes.has("homed"),"the bank never sneaks in a second magnetic turn")
			if kind=="hit":
				t.check(notes.get("rolled","")=="metal+animation" and notes.has("revealed") and notes.get("tap",0)==2,"the paid roll activates only on the genuine socket")
				t.check(hits.size()==3 and hits[0].part==hits[1].part and hits[1].part==hits[2].part,"one direct hit and only the two native taps")
			else:
				t.check(hits.is_empty() and not notes.has("revealed"),"no pressure on an interrupted shot or a bad angle")
				if kind=="ward":
					t.check(p.ward_hit or notes.has("ward"),"Ward still stops the redirected piece")
				elif kind!="shank":
					t.check(not notes.has("bank"),"a lost opportunity cannot turn a slug")
	if kind=="ward":
		defender.unpress(1-defender.wand_hand())
	await Kit.close(self,m)


func test_banked_hit() -> void:
	await _bank_play("hit")


func test_banked_ward() -> void:
	await _bank_play("ward")


func test_banked_shank() -> void:
	await _bank_play("shank")


func test_banked_broken() -> void:
	await _bank_play("broken")


func test_banked_screen() -> void:
	await _bank_play("screen")


func test_banked_taken() -> void:
	await _bank_play("taken")


func test_banked_spark() -> void:
	await _bank_play("spark")


# No injected prop. The bronze bells already beside the side lane
# must provide usable flippers for the other rolled payloads too.
func test_courtyard_bell_on_the_unmodified_map() -> void:
	var m := await duel({"arena":"courtyard"})
	await lane(m,9.4,2.34)
	await Kit.steps(self,22)
	scrap_seed(m,ORDER,"nature")
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position+UP*0.42,0.23,1)
	if windy_paid(c,ID,"bolt"):
		var q: Dictionary = c._flipper
		if t.check(not q.is_empty(),"a normal courtyard prop offers a bank"):
			var bell: Breakable = q.body
			t.check(bell.kind=="bronze" and is_equal_approx(absf(bell.global_position.z),2.45),"stock bronze bell")
			var notes: Dictionary = c.told
			var shot: SolidPieces.Piece = q.shot
			var source_z := shot.vel.z
			await Kit.steps(self,HZ)
			t.check(notes.has("bank") and notes.bank_out.z<source_z-1.0 and not notes.has("homed"),"the bell sends the slug away from the lane")
	await Kit.close(self,m)
