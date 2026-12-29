extends "res://tests/lost_kit.gd"
const ID := "borrowed_coat"
const ORDER := "animation+illusion"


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


func _charge(m: DuelMatch) -> Node:
	var c := await cast_pair(m,BOOK[ID],"bolt",m.wizard(1).f.torso.global_position)
	if not windy_paid(c,ID,"bolt"):
		return null
	var notes: Dictionary = c.told
	if t.check(await until(HZ/2,func():return notes.has("dressed")),"a physical charge acquired its disguise"):
		return c
	return null


func test_copy_belongs_to_the_caster_and_leaves_on_contact() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.34,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await _charge(m)
	if is_instance_valid(c):
		var q: Dictionary = c.figures[0]
		var notes: Dictionary = c.told
		t.check(q.image._caster==m.wizard(0).f and q.p.caster==c.source and q.p==c.thrown.front(),"the original player's gear follows the one charge")
		t.check(c.prop.kg>0.0 and c.prop.has("id") and not c.prop.has("body"),"one actual loose object spent")
		await Kit.steps(self,HZ)
		t.check(hits.size()==1 and notes.has("popped") and notes.has("pressure"),"one actor wound, picture gone")
	await Kit.close(self,m)


func test_mask_reveal_leaves_the_prop_in_flight() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.22,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await _charge(m)
	if is_instance_valid(c):
		var shot: SolidPieces.Piece = c.thrown[0]
		c.lit_segment(shot.pos,shot.pos,0.28,null)
		t.check(c.exposed and c.figures.is_empty() and shot.in_flight(),"Light removed only the cloak")
		await Kit.steps(self,HZ)
		t.check(hits.size()==1,"the visible prop still matters")
	await Kit.close(self,m)


func test_necromancy_seizes_the_actual_piece() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.12,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await _charge(m)
	if is_instance_valid(c):
		var shot: SolidPieces.Piece = c.thrown[0]
		var notes: Dictionary = c.told
		c.felt("necromancy",shot.pos,0.22,1.0,shot.pos)
		t.check(c.retired and c.figures.is_empty() and not shot.in_flight(),"visible skin and sweep both gone")
		await Kit.steps(self,HZ)
		t.check(notes.has("seized") and hits.is_empty(),"no late remote hit")
	await Kit.close(self,m)


func test_clean_sidestep_is_not_chased() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,8.12,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await _charge(m)
	if is_instance_valid(c):
		var shot: SolidPieces.Piece = c.thrown[0]
		var axis := shot.vel.normalized()
		f.teleport(foot_of(f)+axis.cross(Vector3.UP).normalized()*2.13,true)
		await Kit.steps(self,3)
		t.check(shot.vel.normalized().dot(axis)>0.998,"no homing correction")
		await Kit.steps(self,HZ)
		t.check(hits.is_empty(),"the old lane is clear")
	await Kit.close(self,m)


func test_only_the_robe_owner_and_sender_participate() -> void:
	await windy_sleeve(ID)
	await windy_beast(ID,false)
	await windy_beast(ID,true)


func test_interrupting_a_charge_cleans_the_skin() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.18,5.0)
	var c := await _charge(m)
	if is_instance_valid(c):
		var image: Node = c.figures.front().image
		c.retire()
		t.check(c.figures.is_empty() and image.is_queued_for_deletion(),"copy has a bounded life")
		t.check(m.wizard(0).f.alive and m.wizard(1).f.alive,"neither original was removed")
	await Kit.close(self,m)


func test_a_catcher_keeps_the_real_prop_after_its_silhouette_and_caster_retire() -> void:
	var m := await lab_match(BOOK.catcher,{"foe":"still","pairs_both_seats":true})
	await lane(m,8.0,5.0)
	var me := m.wizard(0).f
	var rival := m.wizard(1).f
	var bench := _approach_stock(m.court,foot_of(rival),Vector3.LEFT)
	var stock_id := bench.get_instance_id()
	await Kit.steps(self,2)
	var spot := foot_of(me).lerp(foot_of(rival),0.23)
	var sentry := await cast_pair(m,BOOK.catcher,"raise",spot)
	if not t.check(is_instance_valid(sentry) and sentry.spec.form=="raise" and sentry.ev.mana_after<sentry.ev.mana_before and not sentry.mitts.is_empty(),"a paid shoulder sentry"):
		await Kit.close(self,m)
		return
	var state: Dictionary = sentry.told
	var own_hits := gravity_hits(m,me,ORDER)
	var prop := await rival_casts(m,BOOK[ID],"bolt")
	if windy_paid(prop,ID,"bolt"):
		var marks: Dictionary = prop.told
		t.check(prop.prop.get("id",-1)==stock_id and marks.has("lifted"),"the rival lifted the real lane prop")
		if t.check(await until(HZ,func():return marks.has("dressed") and not prop.thrown.is_empty()),"one dressed sweep"):
			var p: SolidPieces.Piece = prop.thrown[0]
			var original := p.id
			if t.check(await until(HZ,func():return p.has_meta(&"catcher_hold")),"the actual Catcher took the object"):
				await Kit.steps(self,2)
				t.check(prop.figures.is_empty() and prop._points().is_empty(),"its old picture and targeting point are spent")
				prop.retire()
				t.check(p.in_flight() and p.has_meta(&"catcher_hold"),"the former caster cannot destroy the held prop")
				t.check(await until(HZ,func():return state.get("sent_back",-1)==original),"the original object was sent back")
				t.check(p.id==original and p.caster==me and own_hits.is_empty(),"one ownership transfer and no old wound")
	await Kit.close(self,m)
