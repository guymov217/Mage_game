extends "res://tests/root_floor_kit.gd"
## Leave the old Wildfire suite intact. It draws every registered form in
## both orders, including these three new Fire-first dispatches.
const ID := "firewild"
const ORDER := "fire+nature"


func test_hot_or_fused_same_book_and_two_real_orders() -> void:
	var forms := ["bolt","burst","beam","wall","nova","rune","raise","imbue"]
	for id: String in [ID,"wildfire"]:
		t.eq(Pairs.forms_of(BOOK[id]),forms,"all eight offered to the existing hand")
		var m := await duel()
		await lane(m,3.27,5.0)
		var c := await cast_pair(m,BOOK[id],"beam",m.wizard(1).f.torso.global_position,0.23,1)
		if windy_paid(c,id,"beam"):
			t.eq(bool(c.fuse_first),id=="wildfire","only Nature first waits for a spark")
			if id==ID:
				t.check(c.fuse.is_empty() and c.roots.burning==int(c.cfg.whip_nodes),"live from the grip to the tip")
			else:
				t.check(not c.fuse.is_empty() and c.roots.burning==0,"the original wick still travels")
		m.court.caster.unpress(m.court.caster.wand_hand())
		await Kit.close(self,m)


func test_a_dry_crown_spends_one_real_blow_per_body_from_either_seat() -> void:
	for seat in 2:
		var m := await lab_match(BOOK[ID],{"foe":"still","pairs_both_seats":true})
		await lane(m,2.67,5.0)
		var f := m.wizard(1-seat).f
		var hits := gravity_hits(m,f,ORDER)
		var c: Node
		if seat==0:
			c = await cast_pair(m,BOOK[ID],"burst",f.torso.global_position,0.23,1)
		else:
			c = await rival_casts(m,BOOK[ID],"burst")
		if windy_paid(c,ID,"burst"):
			var notes: Dictionary = c.told
			t.check(await until(HZ,func():return notes.has("pressure")),"standing in the crown is a real hit")
			t.check(notes.get("paid_off")==f and c.roots.burning>8,"visible hot growth and recoil belong to the same victim")
			await Kit.steps(self,HZ/3)
			if t.check(hits.size()==1,"no repeat from the lingering embers"):
				t.check(hits[0].h.caster_id==seat and hits[0].h.heat>0.0 and hits[0].h.velocity.y>0.0,"a heated upward impact credited to the correct hand")
				t.check(hits[0].h.momentum()<=c.budget+0.001,"inside the original quote")
		await Kit.close(self,m)


func test_guard_meets_the_first_hot_limb() -> void:
	var m := await duel()
	await lane(m,3.29,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var other: int = 1-m.inputs[1].wand_hand()
	m.inputs[1].press(other)
	await Kit.steps(self,21)
	var hp: float = DuelWard.of(m.wizard(1)).hp
	var c := await cast_pair(m,BOOK[ID],"beam",f.torso.global_position,0.23,1)
	if windy_paid(c,ID,"beam"):
		var notes: Dictionary = c.told
		t.check(await until(HZ,func():return notes.has("ward")),"the vine reaches the facing pane")
		t.check(hits.is_empty() and not notes.has("gripped") and DuelWard.of(m.wizard(1)).hp<hp,"pane takes the blow and the hand stays free")
	m.inputs[1].unpress(other)
	await Kit.close(self,m)


func test_held_lash_binds_once_and_lets_go_on_release() -> void:
	var m := await duel()
	await lane(m,3.29,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"beam",f.torso.global_position,0.23,1)
	if windy_paid(c,ID,"beam"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("gripped")),"only a landed strike can tie the visible limb"):
			t.check(notes.gripped==f and hits.size()==1 and c.knot.limbs[0]==hits[0].part,"the real struck limb is the one held")
			m.court.caster.unpress(m.court.caster.wand_hand())
			await Kit.steps(self,5)
			t.check(c.whip.is_empty() and (not is_instance_valid(c.knot) or c.knot.done),"releasing the beam frees the body")
			await Kit.steps(self,HZ/3)
			t.eq(hits.size(),1,"a falling vine cannot charge for another contact")
	await Kit.close(self,m)


func test_cut_or_douse_the_live_handle_before_it_reaches_him() -> void:
	for wet: bool in [false,true]:
		var m := await duel()
		await lane(m,4.31,5.0)
		var f := m.wizard(1).f
		var hits := gravity_hits(m,f,ORDER)
		var c := await cast_pair(m,BOOK[ID],"beam",f.torso.global_position,0.23,1)
		if windy_paid(c,ID,"beam"):
			var point: Vector3 = c.roots.pos[4]
			if wet:
				c.water(point,0.27)
			else:
				c.blade(point-UP*0.5,point+UP*0.5,0.17)
			t.eq(c.told.get("slack"),"wet" if wet else "cut","the cut is in the actual growth")
			await Kit.steps(self,HZ/2)
			t.check(c.whip.is_empty() and hits.is_empty() and not c.told.has("gripped"),"no invisible remainder reaches the other end")
		await Kit.close(self,m)


func test_first_timber_collects_the_lash_and_shields_the_body() -> void:
	var m := await duel()
	await lane(m,4.8,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var a := m.court.add_wood_screen(Vector3(-0.24,0,5.0),PI*0.5)
	var b := m.court.add_wood_screen(Vector3(0.05,0,5.0),PI*0.5)
	await Kit.steps(self,4)
	var c := await cast_pair(m,BOOK[ID],"beam",f.torso.global_position,0.23,1)
	if windy_paid(c,ID,"beam"):
		t.check(await until(HZ,func():return c.told.has("kindling")),"the first actual wooden face catches")
		t.eq(c.told.get("kindling"),a.pid,"the near panel first")
		t.check(await until(3*HZ,func():return m.court.matter.prop_state(b).burning),"connected dry timber passes the flame")
		t.check(hits.is_empty() and not c.told.has("gripped"),"no targeting through the panels")
	await Kit.close(self,m)


func _hit_coat(m: DuelMatch,seat: int,serial: int) -> void:
	var me := m.wizard(0).f
	var h := HitEvent.new()
	h.caster_id = seat
	h.school = "earth"
	h.kind = "blunt"
	h.velocity = Vector3.LEFT*9.0
	h.mass_kg = 1.0
	HitQueue.current.push(h,me,me.torso,9.0,me.torso.global_position+Vector3.RIGHT*0.1,serial,Vector3.LEFT)


func test_one_hot_barb_for_the_actual_attacker_no_reentry() -> void:
	var m := await lab_match(BOOK[ID],{"foe":"still","pairs_both_seats":true})
	await lane(m,2.39,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"imbue",f.torso.global_position,0.16,1)
	if windy_paid(c,ID,"imbue"):
		var notes: Dictionary = c.told
		t.check(c.lasting and int(c.coat.left)==1,"a single thorn occupies a real slot")
		_hit_coat(m,f.slot,351)
		_hit_coat(m,f.slot,352)
		m.court.hits.drain()
		t.check(notes.get("shed")==f.get_instance_id() and hits.is_empty(),"one reply reserved outside the hit queue")
		t.check(await until(HZ,func():return notes.get("returned")==f.get_instance_id()),"the caster who hit it has to answer")
		await Kit.steps(self,HZ/4)
		if t.check(hits.size()==1,"a single plate breaks once"):
			t.check(hits[0].h.school=="fire" and hits[0].h.kind=="stab" and hits[0].h.heat>0.0,"a real heated point")
	await Kit.close(self,m)


func test_late_cover_blocks_the_reserved_barb() -> void:
	var m := await lab_match(BOOK[ID],{"foe":"still","pairs_both_seats":true})
	await lane(m,3.67,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"imbue",f.torso.global_position,0.16,1)
	if windy_paid(c,ID,"imbue"):
		_hit_coat(m,f.slot,431)
		m.court.hits.drain()
		t.check(not c.return_to.is_empty(),"a real attacker has claimed the only thorn")
		m.court.add_wood_screen(Vector3(0,0,5.0),PI*0.5)
		await Kit.steps(self,HZ/3)
		t.check(c.return_to.is_empty() and hits.is_empty() and not c.told.has("returned"),"a wall breaks the reply without a substitute")
	await Kit.close(self,m)


func test_coat_ignores_a_falling_object_and_a_doused_buckle() -> void:
	var m := await lab_match(BOOK[ID],{"foe":"still","pairs_both_seats":true})
	await lane(m,2.42,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"imbue",f.torso.global_position,0.16,1)
	if windy_paid(c,ID,"imbue"):
		_hit_coat(m,-1,552)
		m.court.hits.drain()
		t.check(c.return_to.is_empty() and int(c.coat.left)==1,"falling rubble does not name the nearest wizard")
		c.water(m.wizard(0).f.torso.global_position,0.33)
		_hit_coat(m,f.slot,553)
		m.court.hits.drain()
		await Kit.steps(self,HZ/3)
		t.check(hits.is_empty() and c.told.has("damp") and c.return_to.is_empty(),"water kills the live bud")
	await Kit.close(self,m)


func test_the_bite_of_a_living_toad_has_its_own_identity() -> void:
	for own: bool in [false,true]:
		var d := await room("alchemy_toad")
		var beast: Creature = d.active[0]
		var key := beast.get_instance_id()
		var me := d.wizard.f
		var c := await coat_in_room(d,beast,BOOK[ID])
		if windy_paid(c,ID,"imbue"):
			var notes: Dictionary = c.told
			me.teleport(beast.pos().slide(UP)+beast.brain.gaze_axis().slide(UP).normalized()*1.41,true)
			await Kit.steps(self,3)
			me.untouchable = false
			var before: int = beast.visual.cell_count()
			if own:
				beast.memory["summoner"] = me.slot
			d.strike(beast,"earth",0.4)
			d.yard.hits.drain()
			if own:
				await Kit.steps(self,HZ/4)
				t.check(not notes.has("shed") and not notes.has("pressure") and beast.visual.cell_count()==before,"an owned summon never becomes a substitute enemy")
			else:
				t.check(await until(HZ,func():return notes.get("pressure")==key),"the actual animal pays the thorn")
				t.check(not is_instance_valid(beast) or beast.visual.cell_count()<before,"the room accepted the strike and removed real cells")
		await shut(d)


func test_friendly_bodies_never_pay_for_the_new_fire_forms() -> void:
	for form: String in ["burst","beam","imbue"]:
		var m := await lab_match(BOOK[ID],{"foe":"still","pairs_both_seats":true})
		await lane(m,2.45,5.0)
		var f := m.wizard(1).f
		for body: Fighter in [m.wizard(0).f,f]:
			body.set_meta(&"duel_side",0)
			body.set_meta(&"duel_players",4)
		var hits := gravity_hits(m,f,ORDER)
		var c := await cast_pair(m,BOOK[ID],form,f.torso.global_position,0.16 if form=="imbue" else 0.23,1)
		if windy_paid(c,ID,form):
			if form=="imbue":
				_hit_coat(m,f.slot,884)
				m.court.hits.drain()
			await Kit.steps(self,HZ/3)
			t.check(hits.is_empty() and not c.told.has("gripped") and not c.told.has("pressure") and not c.told.has("shed"),"no allied grip, harm or automatic return")
		await Kit.close(self,m)


func test_a_wizards_wrapper_requires_the_actual_grip_on_the_wearer() -> void:
	var m := await lab_match(BOOK[ID],{"foe":"still","pairs_both_seats":true})
	await lane(m,2.44,5.0)
	var me := m.wizard(0).f
	var other := m.wizard(1)
	var f := other.f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"imbue",f.torso.global_position,0.16,1)
	if windy_paid(c,ID,"imbue") and t.check(c.lasting and int(c.coat.left)==1,"one paid fire plate"):
		var notes: Dictionary = c.told
		me.grabbed_by = other
		await Kit.steps(self,2)
		t.check(not notes.has("shed") and int(c.coat.left)==1,"a stale controller is not a grip")
		me.grabbed_by = null
		f.teleport(foot_of(me)+Vector3.RIGHT*1.11,true)
		await Kit.steps(self,6)
		var social := Social.new(m)
		var joint := social.hand_joint(f,"L",me.torso)
		f.holding = {"side":"L","target":{"f":me},"part":me.torso,"joint":joint,"extra":null,"limb":null,"t":0.0}
		me.grabbed_by = other
		t.check(is_instance_valid(joint),"actual holding joint")
		t.check(await until(HZ,func():return notes.get("returned")==f.get_instance_id()),"one return to the physical grabber")
		await Kit.steps(self,4)
		t.check(hits.size()==1 and hits[0].h.caster_id==me.slot and notes.get("shed")==f.get_instance_id(),"same paid hand, no repeated barb")
		social.let_go(f)
		me.grabbed_by = null
	await Kit.close(self,m)


func test_all_eight_endings_in_duel() -> void:
	await forms_on_a_man([ID])


func test_all_endings_on_a_moving_toad() -> void:
	await forms_on_a_beast([ID])
