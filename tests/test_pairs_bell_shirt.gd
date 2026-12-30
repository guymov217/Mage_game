extends "res://tests/root_floor_kit.gd"
const ID := "bell_shirt"
const ORDER := "alchemy+sound"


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



func _gem(case_: String) -> void:
	var m := await duel()
	await lane(m,6.56,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces(["lorica","manica","greaves"])
	await Kit.steps(self,4)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position,0.23,1)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("fitted")),"the paid bead fitted a garment") and t.check(c.bells.size()==1,"one bell"):
			var q: Dictionary = c.bells.front()
			var p: VoxelPart = q.a.p
			var cap := float(c.budget)
			t.check(hits.size()==1 and hits.front().part==p and p.has_meta(&"ord_sapphire"),"a physical impact on the real piece")
			match case_:
				"sound","blunt":
					if case_=="sound":
						c.felt("sound",p.global_position,0.29,1.0,c.ev.tip)
						c.felt("sound",p.global_position,0.29,1.0,c.ev.tip)
					else:
						c.struck_gem(p,18.7)
					if t.check(await until(HZ,func():return hits.size()==2),"one real subsequent stab"):
						var stab: HitEvent = hits.back().h
						t.check(stab.kind=="stab" and hits.back().part==p and stab.momentum()+hits.front().h.momentum()<=cap+0.001,"one shard on the original part within the budget")
						await Kit.steps(self,7)
						t.check(hits.size()==2 and not p.has_meta(&"ord_sapphire"),"cannot feed back into a third injury")
				"hush":
					p.linear_velocity = Vector3.RIGHT*2.18
					q.next = -1.0
					c._ring(q)
					t.check(notes.has("chime") and q.revealed,"the equipped piece rings while moving")
					c.gust(p.global_position,0.46)
					t.check(notes.has("hushed") and not q.revealed and q.quiet>c.age,"air thins the bell without mounting another injury")
					c.unmake(p.global_position,0.28)
				"strip":
					f.set_armor_pieces([])
					await Kit.steps(self,4)
					t.check(not notes.has("shard") and hits.size()==1,"a removed piece never bites its replacement")
				"undo":
					c.unmake(p.global_position,0.26)
					t.check(notes.has("restored") and hits.size()==1,"unweave it without a cut")
				_:
					c.retire()
			t.check(not p.has_meta(&"ord_sapphire") and not p.has_meta(&"ord_tincture_piece"),"no stale hook")
	await Kit.close(self,m)


func test_one_contacted_shard_for_two_sounds() -> void:
	await _gem("sound")


func test_a_blow_can_also_shatter_the_bell() -> void:
	await _gem("blunt")


func test_moving_chime_and_its_air_counter() -> void:
	await _gem("hush")


func test_shedding_the_original_piece_is_safe() -> void:
	await _gem("strip")


func test_reversal_is_safe() -> void:
	await _gem("undo")


func test_retirement_returns_the_garment() -> void:
	await _gem("end")


func test_a_replacement_in_the_hit_queue_cannot_receive_the_first_pieces_bell() -> void:
	var m := await duel()
	await lane(m,6.56,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces(["lorica","manica","greaves"])
	await Kit.steps(self,4)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position,0.23,1)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		var observed := []
		var observe := func(target: Fighter) -> void:
			if target==f and c.pending.size()==1:
				var q: Dictionary = c.pending.values().front()
				observed.append(q.p)
				f.set_armor_pieces([])
				f.set_armor_pieces(["lorica","manica","greaves"])
		c.body_affected.connect(observe,CONNECT_ONE_SHOT)
		t.check(await until(HZ,func():return not hits.is_empty()),"real bead struck the wearer")
		await Kit.steps(self,HZ/3)
		t.check(observed.size()==1 and hits.size()==1 and hits.front().part==observed.front(),"same original event and limb")
		t.check(not notes.has("fitted") and not notes.has("shard"),"no bell or shard on the newly equipped set")
	await Kit.close(self,m)
