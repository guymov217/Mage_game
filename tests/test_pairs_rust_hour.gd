extends "res://tests/root_floor_kit.gd"
const ID := "rust_hour"
const ORDER := "time+alchemy"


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
	await terrain_offer(ORDER,"rune")


func test_a_moving_rival() -> void:
	await moving_aperture(ID,ORDER)


func _metal(task: String) -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.24,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("pressure") and notes.has("bubble")),"a paid clock over iron"):
			var mid: Vector3 = c.pockets[0].a
			var p := m.court.solid.spawn({"caster":m.wizard(0).f,"school":"metal","form":"bolt","mat":"stone_pebble" if task=="stone" else "metal_ingot","cast":7289,"pos":mid+Vector3.BACK*1.08,"vel":Vector3.RIGHT*0.091,"g":0.0,"size_m":0.074,"mass_kg":0.53})
			p.state = SolidPieces.LOOSE
			await Kit.steps(self,HZ/5)
			t.check(not p.has_meta(&"loose_rust"),"no instant conversion")
			if task in ["stop","stone","leave"]:
				if task=="stop":
					c.felt("chaos",mid,0.33,1.0,c.ev.tip)
				if task=="leave":
					p.pos += Vector3.BACK*3.21
				await Kit.steps(self,HZ)
				t.check(not p.has_meta(&"loose_rust") and not notes.has("loose"),"no rust without iron and time inside")
			elif t.check(await until(HZ,func():return p.has_meta(&"loose_rust")),"real loose metal gained brittleness"):
				t.check(is_equal_approx(p.mass_kg,0.53) and not c.crumble(p,0.43),"retains mass and resists light contact")
				if task=="undo":
					c.unmake(p.pos,0.34)
				elif task=="retire":
					c.retire()
				else:
					p.vel = Vector3.DOWN*8.2
					t.check(await until(HZ,func():return notes.has("shards")),"hard floor contact spent the rust")
					t.eq(p.outcome,"shatter","real material response")
				t.check(not p.has_meta(&"loose_rust"),"no owner left")
	await Kit.close(self,m)


func test_loose_iron_takes_a_real_impact() -> void:
	await _metal("hit")


func test_leave_before_oxidation() -> void:
	await _metal("leave")


func test_chaos_interrupts_oxidation() -> void:
	await _metal("stop")


func test_stone_stays_stone() -> void:
	await _metal("stone")


func test_restore_loose_iron() -> void:
	await _metal("undo")


func test_release_loose_iron() -> void:
	await _metal("retire")


func test_spent_loose_iron_shatters_on_contact_without_a_second_wound() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.24,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("pressure") and notes.has("bubble") and hits.size()==1),"a real clock over the target"):
			var mid: Vector3 = c.pockets[0].a
			var p := m.court.solid.spawn({"caster":m.wizard(0).f,"school":"metal","form":"bolt","mat":"metal_ingot","cast":7397,
				"pos":mid+Vector3.BACK*1.22,"vel":Vector3.RIGHT*0.091,"g":0.0,"size_m":0.074,"mass_kg":0.53})
			p.state = SolidPieces.LOOSE
			p.hits = 1
			var impacts := []
			m.court.solid.contacted.connect(func(piece: SolidPieces.Piece,info: Dictionary) -> void:
				if piece==p and info.get("fighter")==f:
					impacts.append(info))
			if t.check(await until(HZ,func():return p.has_meta(&"loose_rust")),"spent iron really oxidised"):
				p.vel = p.pos.direction_to(f.torso.global_position)*8.2
				if t.check(await until(HZ,func():return not impacts.is_empty()),"the old iron reached the real rig"):
					t.check(notes.has("shards") and p.state==SolidPieces.GONE and impacts[0].kind=="shatter","the impact produced physical shards")
					t.check(is_zero_approx(float(impacts[0].J)) and hits.size()==1,"a spent projectile cannot wound a second time")
					var kg := 0.0
					var pieces := 0
					for chip: SolidPieces.Piece in m.court.solid.pieces:
						if chip.cast==p.cast and chip.outcome=="shard":
							pieces += 1
							kg += chip.mass_kg
							t.check(chip.hits==1 and chip.state!=SolidPieces.FLY,"debris stays spent")
					t.check(pieces in [2,3] and is_equal_approx(kg,p.mass_kg),"the original mass became real debris")
	await Kit.close(self,m)
