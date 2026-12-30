extends "res://tests/root_floor_kit.gd"
const ID := "chime_lane"
const ORDER := "sound+alchemy"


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
	await moving_aperture(ID,ORDER)



const Reveal := preload("res://scripts/duel/pairs/flare_reveal.gd")


func _glass(case_: String) -> void:
	var m := await duel()
	await lane(m,6.23,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces([] if case_=="bare" else ["lorica","manica","greaves"])
	await Kit.steps(self,4)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position,0.23,1)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("rang") and not hits.is_empty()),"paid pressure on real ground"):
			t.check(Reveal.marked(f) and notes.has("sapphire") and c.tiles.size()>=3,"short reveal and a row of real keys")
			if case_=="bare":
				t.check(c.plates.is_empty(),"no invented armour")
				var n := int(c.tiles.size())
				var a: Vector3 = c.tiles.front().at
				c.unmake(a+UP*0.08,0.24)
				t.check(c.tiles.size()>0 and c.tiles.size()<n,"reversal is local")
			elif t.check(c.plates.size()==1,"a real plate turned"):
				var q: Dictionary = c.plates.front()
				var ad: Dictionary = q.c.ad
				var count := int(ad.alive)
				var at: Vector3 = q.c.p.to_global(q.c.lp)
				match case_:
					"break":
						c.felt("sound",at,0.28,1.0,c.ev.tip)
						t.eq(count-int(ad.alive),q.cells.size(),"only the gem chips break")
					"soft":
						c.struck_gem(q.c.p,0.11)
						await Kit.steps(self,3)
						t.check(not c.plates.is_empty() and ad.alive==count,"small vibrations leave the layer")
						c.unmake(at,0.22)
					"shed":
						f.set_armor_pieces([])
						f.set_armor_pieces(["lorica"])
						await Kit.steps(self,3)
						t.check(not notes.has("shattered"),"no late break on a replacement")
					"blunt":
						c.struck_gem(q.c.p,14.0)
						await Kit.steps(self,3)
						t.check(notes.has("shattered") and ad.alive<count,"a hard impact can break the plate")
					_:
						c.unmake(at,0.34)
						t.check(ad.alive==count and not notes.has("shattered"),"no loss to a reversal")
				t.check(not ad.has("sapphire_cells") and not ad.has("forge_owner"),"lease closed")
			c.retire()
			t.check(hits.size()==1 and not Reveal.marked(f),"one injury and no lingering reveal")
	await Kit.close(self,m)


func test_ordinary_cloth_is_not_metal_and_reversal_is_local() -> void:
	await _glass("bare")


func test_sound_shatters_only_the_blue_cells() -> void:
	await _glass("break")


func test_no_break_when_shedding_the_old_plate() -> void:
	await _glass("shed")


func test_weak_contacts_are_safe() -> void:
	await _glass("soft")


func test_strong_contact_breaks_a_real_patch() -> void:
	await _glass("blunt")


func test_undo_the_transmutation_without_loss() -> void:
	await _glass("undo")


func test_only_the_actual_sapphire_cells_accept_a_local_knock() -> void:
	var m := await duel()
	await lane(m,6.23,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces(["lorica","manica","greaves"])
	await Kit.steps(self,4)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position,0.23,1)
	if windy_paid(c,ID,"bolt") and t.check(await until(HZ,func():return not c.plates.is_empty()),"one paid brittle plate"):
		var q: Dictionary = c.plates.front()
		var p: VoxelPart = q.c.p
		var count := int(q.c.ad.alive)
		var other := p.to_global(-q.c.lp)
		t.check(not c._touches(q,other,0.13),"the opposite face is not in the marked cells")
		c.struck_gem(p,14.0,other)
		await Kit.steps(self,3)
		t.check(not q.crack and count==int(q.c.ad.alive) and c.plates.has(q),"a remote contact cannot burst the patch")
		c.struck_gem(p,14.0,p.to_global(q.c.lp))
		await Kit.steps(self,3)
		t.check(c.told.has("shattered") and count-int(q.c.ad.alive)==q.cells.size(),"a blow at the marked spot releases those cells only")
	await Kit.close(self,m)
