extends "res://tests/dark_floor_kit.gd"
const ID := "hindsight"
const ORDER := "psychic+time"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]),["bolt","burst","beam","wall","nova","rune","raise","imbue"],ORDER+" endings")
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
	await _friend_untouched()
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
		t.eq(offer.call(),"bolt","far approach")
		foe.ward = true
		t.eq(offer.call(),"","do not spend the Bolt on a ward")
		foe.ward = false
		foe.pos = me.pos+Vector3.LEFT*5.0
		t.eq(offer.call(),"beam","near still opportunity")
		foe.vel = Vector3.RIGHT*4.1
		t.eq(offer.call(),"wall","ground crossing")
		foe.airborne = true
		t.eq(offer.call(),"","no low crossing under a jumper")
		foe.airborne = false
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"burst","close rush")
		foe.ward = true
		t.eq(offer.call(),"","skip close ward")
	await Kit.close(self,m)


func test_real_body_contact_in_a_creature_room() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var who := a.get_instance_id()
	var c := await cast_at(d,a,BOOK[ID],"bolt")
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		t.check(await until(HZ*2,func():return notes.get("pressure",-1)==who),"physical contact on a live toad")
	await shut(d)


func _friend_untouched() -> void:
	var m := await duel()
	await lane(m,5.92,5.0)
	var f := m.wizard(1).f
	for body: Fighter in [f,m.wizard(0).f]:
		body.set_meta(&"duel_side",0)
		body.set_meta(&"duel_players",4)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		await Kit.steps(self,HZ)
		t.check(hits.is_empty() and not notes.has("pressure") and not notes.has("replay"),"never read a friendly gaze")
	await Kit.close(self,m)


func _ink(m: DuelMatch,release_it: bool) -> Stroke:
	var ci: CasterInput = m.inputs[1]
	ci.press(ci.wand_hand())
	for rel: Vector2 in [Vector2(45,-19),Vector2(-26,31),Vector2(47,39),Vector2(11,-40)]:
		ci.look(rel)
		await frames(1)
	var s := ci.stroke
	if release_it:
		ci.unpress(ci.wand_hand())
	return s


func test_the_exact_last_stroke_is_private_and_the_forehead_really_takes_the_hit() -> void:
	var m := await duel()
	await lane(m,6.36,5.0)
	var f := m.wizard(1).f
	var s := await _ink(m,true)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(s!=null,"rival hand produced a real stroke"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("replay") and not hits.is_empty()),"record and hit"):
			var q: Dictionary = c.readings[f.get_instance_id()]
			t.check(hits.size()==1 and hits[0].part==f.head and hits[0].h.momentum()>0.0 and notes.has("paid_off"),"physical brow recoil")
			t.check(q.points==s.points and q.times==s.times and not notes.has("time_slow"),"the completed line, never a reconstructed glyph or a slow")
			for slot in 8:
				t.eq((MagisterCam.view_mask(slot)&int(q.layer))!=0,slot==c.source.slot,"caster-only camera")
			t.check(q.mesh.layers==q.layer and q.mesh.light.layers==q.layer,"both lit and normal cubes stay private")
	await Kit.close(self,m)


func test_a_cancelled_stroke_is_not_the_last_completed_glyph() -> void:
	var m := await duel()
	await lane(m,6.43,5.0)
	var ci: CasterInput = m.inputs[1]
	var abandoned := await _ink(m,false)
	ci.cancel()
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		t.check(abandoned!=null and ci.last_completed_line!=abandoned,"abandoned pen is ineligible")
		t.check(await until(HZ,func():return hits.size()==1),"the psychic blow still landed")
		t.check(not notes.has("replay"),"no invented secret")
	await Kit.close(self,m)


func test_chaos_erases_only_the_receipt_of_a_completed_stroke() -> void:
	var m := await duel()
	await lane(m,6.03,5.0)
	var f := m.wizard(1).f
	var s := await _ink(m,true)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("replay")),"a private gold ribbon"):
			pairs_of(m).touch("chaos","blunt",f.head.global_position)
			t.check(notes.has("scrambled") and c.readings.is_empty(),"Chaos wipes the private picture")
			t.check(m.inputs[1].last_completed_line==s,"the opponent's input was not edited")
	await Kit.close(self,m)


func test_looking_away_or_turning_the_lens_with_light_saves_the_brow() -> void:
	for shine: bool in [false,true]:
		var m := await duel()
		await lane(m,8.5,5.0)
		var f := m.wizard(1).f
		var hits := gravity_hits(m,f,ORDER)
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt") and t.check(c.thrown.size()==1,"one real lens"):
			var notes: Dictionary = c.told
			if shine:
				pairs_of(m).touch("light","flash",c.thrown[0].pos)
			else:
				aim_at(m,f.torso.global_position+Vector3.RIGHT*5.0,1)
			await Kit.steps(self,HZ)
			t.check(notes.has("deflected" if shine else "passed") and hits.is_empty() and not notes.has("replay"),"no gaze and no control")
		await Kit.close(self,m)


func test_a_later_feint_does_not_erase_or_replace_the_previous_finished_line() -> void:
	var m := await duel()
	await lane(m,6.31,5.0)
	var ci: CasterInput = m.inputs[1]
	var old := await _ink(m,true)
	if ci.charged():
		m.casters[1].drop_charge("dropped")
	t.check(await until(HZ,func():return not ci.in_grace()),"pen ready after the original stroke")
	var feint := await _ink(m,false)
	ci.cancel()
	t.check(old!=null and feint!=null and old!=feint and ci.last_stroke==feint and ci.last_completed_line==old,"two actual distinct drawings")
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("replay")),"Hindsight still has a completed stroke") and old!=null:
			var q: Dictionary = c.readings[f.get_instance_id()]
			t.check(q.line==old.get_instance_id() and q.points==old.points and q.times==old.times,"only the finished stroke is replayed")
	await Kit.close(self,m)
