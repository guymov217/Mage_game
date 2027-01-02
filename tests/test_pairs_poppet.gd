extends "res://tests/root_floor_kit.gd"
const ID := "poppet"
const ORDER := "blood+illusion"


func test_all_eight_paid_forms_against_a_wizard() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]),["bolt","burst","beam","wall","nova","rune","raise","imbue"],"endings in order")
	await forms_on_a_man([ID])


func test_all_eight_in_a_living_room() -> void:
	await forms_on_a_beast([ID])
	await blood_beast(ID)


func test_real_ward_and_other_seat() -> void:
	await from_the_other_seat([ID])
	await windy_ward(ID)


func test_read_the_crossing_and_avoid_a_ward() -> void:
	await friendly_flue(ID,ORDER)
	await terrain_offer(ORDER,"wall")


func test_a_moving_rival() -> void:
	await moving_aperture(ID,ORDER)


func windy_paid(c: Node, id: String, form: String) -> bool:
	if not t.check(is_instance_valid(c) and c.ev.stroke != null and c.spec.subject == GlyphBank.school_of(BOOK[id][0])
			and c.spec.payload == GlyphBank.school_of(BOOK[id][1]) and c.spec.form == form, id + " exact hand and ending"):
		return false
	if c.spec.subject != "blood":
		return t.check(c.ev.mana_after < c.ev.mana_before, id + " paid in mana")
	var quoted := Tuning.f("blood.debt_rate")
	var ex := Grammar.extras(c.spec)
	for factor: Variant in ex.cost_parts.values():
		quoted *= float(factor)
	var used := float(c.ev.blood_debt)
	return t.check(ex.paid_in_blood and used > 0.0 and is_equal_approx(used, quoted)
		and is_equal_approx(used, c.spec.blood_debt) and is_zero_approx(c.spec.mana_cost)
		and is_equal_approx(c.ev.mana_before, c.ev.mana_after)
		and is_equal_approx(c.ev.wound_bleed, used * Tuning.f("blood.debt_bleed_per_mana")),
		id + " paid once through the casting cut")


func blood_beast(id: String) -> void:
	for form: String in ["bolt", "imbue"]:
		var d := await room("alchemy_toad")
		var beast: Creature = d.active[0]
		var before: int = beast.visual.cell_count()
		var c := await coat_in_room(d, beast, BOOK[id]) if form == "imbue" else await cast_at(d, beast, BOOK[id])
		if windy_paid(c, id, form):
			if form == "bolt":
				var marks: Dictionary = c.told
				var hits: Dictionary = c.struck
				var target := beast.get_instance_id()
				t.check(await until(2 * HZ, func(): return not is_instance_valid(beast) or not beast.alive or beast.visual.cell_count() < before), id + " removes matter from the walking creature")
				t.check(marks.has("paid_off") and hits.has(target), id + " own strike reached the creature")
			else:
				t.check(c.coat > 0.0 and c.struck.is_empty(), id + " paid coat sits on the owner before a blow")
		await shut(d)


func _image(m: DuelMatch) -> Node:
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if not windy_paid(c,ID,"bolt"):
		return null
	var notes: Dictionary = c.told
	if not t.check(await until(HZ,func():return notes.has("double")),"cut reached living tissue before the picture stood up"):
		return null
	return c


func test_image_stays_in_the_old_pose() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.4,5.0)
	var f := m.wizard(1).f
	var c := await _image(m)
	if is_instance_valid(c):
		var q: Dictionary = c.echoes[f.get_instance_id()]
		var pt: Vector3 = q.at
		f.teleport(foot_of(f)+Vector3.BACK*1.91,true)
		await Kit.steps(self,4)
		t.check(q.image.still and q.image.global_position.distance_to(pt)<0.04 and pt.distance_to(f.torso.global_position)>1.1,"stand still while the rival moves")
		t.check(not q.pieces.is_empty() and not c.told.has("shutter"),"captured real body pieces without a blind")
	await Kit.close(self,m)


func _pellet(m: DuelMatch,at: Vector3,offset: float,number: int) -> SolidPieces.Piece:
	return m.court.solid.spawn({"caster":m.wizard(0).f,"school":"earth","form":"bolt","mat":"stone_pebble",
		"cast":number,"pos":at+Vector3(1.18,offset,0),"vel":Vector3.LEFT*16.0,"g":0.0,"size_m":0.056,"mass_kg":0.52})


func test_live_missile_uses_the_matching_piece_and_no_second_control() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.4,5.0)
	var f := m.wizard(1).f
	var c := await _image(m)
	if is_instance_valid(c):
		var hits := gravity_hits(m,f,ORDER)
		var q: Dictionary = c.echoes[f.get_instance_id()]
		var prior: float = c.left_for(f)
		f.teleport(foot_of(f)+Vector3.BACK*1.92,true)
		await Kit.steps(self,3)
		var p := _pellet(m,q.at,0.0,4811)
		var cut: Dictionary = c.cross_piece(p,Vector3.LEFT*2.35)
		if t.check(not cut.is_empty(),"the frozen pose lies in this sweep"):
			if t.check(await until(HZ/2,func():return not hits.is_empty()),"the actual matter loop relays a blow"):
				var h: HitEvent = hits[0].h
				t.check(p.state==SolidPieces.GONE and hits.size()==1 and hits[0].part==cut.part,"one shot and one corresponding body part")
				t.check(not h.can_sever and h.has_meta(&"drop_limit") and h.has_meta(&"bone_safe") and h.get_meta(&"poppet_relay",0)==4811,"surface cut without borrowed controls")
				t.check(c.left_for(f)<prior and c.left_for(f)>=-0.0001,"relay debited to the original cast")
	await Kit.close(self,m)


func test_an_actual_miss_cannot_become_a_relay() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.4,5.0)
	var f := m.wizard(1).f
	var c := await _image(m)
	if is_instance_valid(c):
		var q: Dictionary = c.echoes[f.get_instance_id()]
		var hits := gravity_hits(m,f,ORDER)
		f.teleport(foot_of(f)+Vector3.BACK*1.92,true)
		await Kit.steps(self,3)
		_pellet(m,q.at,1.35,4812)
		await Kit.steps(self,HZ/4)
		t.check(hits.is_empty() and not c.told.has("thread"),"the overflight did not touch captured flesh")
	await Kit.close(self,m)


func test_light_breaks_the_copy_and_restores_the_lane() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.4,5.0)
	var c := await _image(m)
	if is_instance_valid(c):
		var q: Dictionary = c.echoes.values()[0]
		var pt: Vector3 = q.at
		c.lit_segment(pt+Vector3.LEFT,pt+Vector3.RIGHT,0.11,null)
		t.check(c.echoes.is_empty() and c.told.has("dispelled"),"light crosses the copy")
		c.retire()
		t.check(not m.court.solid.blade_walls.has(c),"no orphan contact callback")
	await Kit.close(self,m)


func test_blood_price_can_be_closed_before_contact() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.0,5.0)
	var c := await cast_pair(m,BOOK[ID],"bolt",m.wizard(1).f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var marks: Dictionary = c.told
		var debt: float = c.ev.blood_debt
		pairs_of(m).touch("life","bolt",c.casting_arm().global_position)
		t.check(marks.has("sealed") and is_zero_approx(c.ev.open_cut) and c.ev.blood_debt==debt,"no debt refund")
		await Kit.steps(self,HZ)
		t.check(not marks.has("double") and not marks.has("pressure"),"a sealed arm does not leave a witness")
	await Kit.close(self,m)


func test_burst_does_not_print_three_witnesses() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,2.64,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"burst",f.torso.global_position)
	if windy_paid(c,ID,"burst"):
		var marks: Dictionary = c.told
		var ledger: Dictionary = c.checked
		t.check(await until(HZ,func():return marks.has("double")),"burst cuts once")
		await Kit.steps(self,8)
		t.check(hits.size()==1 and ledger.size()==1,"one impact and one witness")
	await Kit.close(self,m)


func test_the_last_broken_thread_releases_the_sweep_immediately() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.41,5.0)
	var c := await _image(m)
	if is_instance_valid(c):
		var f := m.wizard(1).f
		var q: Dictionary = c.echoes[f.get_instance_id()]
		var at: Vector3 = q.at
		var paid: float = c.ev.blood_debt
		t.check(c in m.court.solid.blade_walls and paid>0.0,"the blood-paid image joined the actual matter sweep")
		c.lit_segment(at-UP*0.23,at+UP*0.23,0.08,null)
		t.check(c.echoes.is_empty() and c.screen==null and c not in m.court.solid.blade_walls,"the sweep releases before retirement")
		t.check(c.ev.blood_debt==paid and not c.retired,"the dispel only removes the witness and its sweep")
	await Kit.close(self,m)


func test_the_doll_is_shot_and_the_man_flies_the_same_way() -> void:
	var m = await duel()
	await lane(m,6.4,5.0)
	var f = m.wizard(1).f
	var c = await _image(m)
	if is_instance_valid(c):
		var q: Dictionary = c.echoes[f.get_instance_id()]
		await Kit.steps(self,HZ*5/2)
		var own = foot_of(f)
		var foot: Vector3 = q.image.foot
		t.check((foot-own).slide(UP).length()<2.0 and q.at.y-foot.y<(f.torso.global_position.y-own.y)*0.7,"it stands beside him, waist high %s %s q %.2f torso %.2f" % [foot, own, q.at.y, f.torso.global_position.y])
		var from = f.torso.global_position
		var p = _pellet(m,q.at,0.0,4821)
		p.mass_kg = 0.8
		p.p0 = 0.8*16.0
		var notes: Dictionary = c.told
		if t.check(await until(HZ/2,func(): return notes.has("shoved")),"the push goes over the thread"):
			t.check(float(notes.shove_mps)>4.0 and int(q.shoves)==1,"by the shot's weight, one of two")
			await Kit.steps(self,HZ/2)
			var went = (f.torso.global_position-from).slide(UP)
			t.check(went.dot(Vector3.LEFT)>1.0 and went.normalized().dot(Vector3.LEFT)>0.8,"he went the way the shot went: %s" % went)
			_pellet(m,q.at,0.0,4822)
			await Kit.steps(self,HZ/4)
			t.check(int(q.shoves)==1,"no second push within two seconds")
	await Kit.close(self,m)


func test_life_ends_the_thread_and_a_ward_takes_the_push() -> void:
	for how: String in ["life","ward"]:
		var m = await duel()
		await lane(m,6.4,5.0)
		var f = m.wizard(1).f
		var c = await _image(m)
		if is_instance_valid(c):
			var q: Dictionary = c.echoes[f.get_instance_id()]
			var notes: Dictionary = c.told
			if how=="life":
				pairs_of(m).touch("life","bolt",f.torso.global_position)
				await Kit.steps(self,2)
				t.check(notes.has("thread_ended") and c.echoes.is_empty(),"life ends the thread")
			else:
				await Kit.steps(self,HZ*2)
				var hand = m.casters[1].input
				hand.press(1-hand.wand_hand())
				await Kit.steps(self,22)
				var p = _pellet(m,q.at,0.0,4831)
				p.pos = q.at-Vector3(1.18,0.0,0.0)        # (from the side he is turned to)
				p.prev = p.pos
				p.vel = Vector3.RIGHT*16.0
				await Kit.steps(self,HZ/4)
				t.check(not notes.has("shoved"),"a Ward turned to the shot takes the push")
		await Kit.close(self,m)
