extends "res://tests/root_floor_kit.gd"
const ID := "thought_jolt"
const ORDER := "arcane+psychic"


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


func _armed(m: DuelMatch) -> Node:
	var ci: CasterInput = m.inputs[1]
	var f := m.wizard(1).f
	aim_at(m,f.torso.global_position)
	await draw_until(m.court,m.casters[0],BOOK[ID],"bolt",func(first: int) -> Stroke: return pair_stroke(m,BOOK[ID],"bolt",0.23,first))
	if not t.check(m.casters[0].charge!=null,"the first bolt is paid and ready"):
		return null
	m.casters[1].symbols = ["M"]
	aim_at(m,m.wizard(0).f.torso.global_position,1)
	var s := stroke("M","bolt",0.23,0.0)
	ci.press(ci.wand_hand())
	var i := 1
	var fr := 0
	while true:
		fr += 1
		while i<s.size() and s.times[i]<=float(fr)/HZ:
			ci.look(s.points[i]-s.points[i-1])
			i += 1
		await frames(1)
		if float(fr)/HZ>=maxf(s.released_at,s.times[-1]) and i>=s.size():
			break
	ci.unpress(ci.wand_hand())
	await frames(1)
	if not t.check(ci.charged() and m.casters[0].charge!=null,"both charged separately through their own pens"):
		return null
	aim_at(m,f.torso.global_position)
	await tap(m.court,m.court.caster.wand_hand())
	await Kit.steps(self,1)
	return pairs_of(m).last


func _release(case_: String) -> void:
	var m := await duel()
	await lane(m,5.7,5.0)
	var f := m.wizard(1).f
	var c := await _armed(m)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("jolt")),"facing a real force contact makes the wand sway"):
			var q: Dictionary = c.kicks[f.get_instance_id()]
			t.check(f.has_meta(&"ord_tic") and not m.wizard(0).f.has_meta(&"ord_tic"),"only the struck hand")
			var full := float(c._strength(q))
			if case_=="ease":
				await Kit.steps(self,ceili(float(q.span)*0.51*HZ))
				t.check(c._strength(q)<full and c._strength(q)>0.21,"the same recoil eases without alternating")
			elif case_ in ["space","light"]:
				c.felt(case_,q.p.global_position,0.46,1.0,c.ev.tip)
			elif case_=="wait":
				await Kit.steps(self,ceili(float(q.span)*HZ)+3)
			var shifts := case_ in ["release","ease"]
			t.check(f.has_meta(&"ord_tic")==shifts,"counter, timing or no delay")
			if t.check(m.casters[1].charge!=null,"no loss of prepared spell"):
				var evt: CastEvent = m.casters[1].charge.ev
				var point := m.wizard(0).f.torso.global_position
				var want := m.wizard(1).tip().direction_to(point)
				t.check(m.casters[1].fire({"point":point}),"own release")
				t.check(evt.spec.subject=="fire" and evt.spec.form=="bolt","glyph and ending unchanged")
				t.check(evt.has_meta(&"ord_tic")==shifts,"correct release marked")
				var error := rad_to_deg(want.angle_to(evt.aim_dir))
				t.check((error>0.34 and error<=Tuning.f("combo.arcane_psychic.aim_kick_deg")+0.08) if shifts else error<0.1,"bounded directional error")
				if shifts:
					var out := evt.aim_dir
					t.check(not c.twitch(evt) and evt.aim_dir==out,"one cast cannot be tilted twice")
		if is_instance_valid(c):
			c.retire()
		t.check(not f.has_meta(&"ord_tic"),"no stale hand")
	await Kit.close(self,m)


func test_the_paid_release_is_shifted() -> void:
	await _release("release")


func test_the_same_flick_softens() -> void:
	await _release("ease")


func test_holding_the_spell_is_a_counter() -> void:
	await _release("wait")


func test_space_unwinds_the_wand() -> void:
	await _release("space")


func test_light_restores_the_wand() -> void:
	await _release("light")


func test_looking_away_still_takes_a_real_push() -> void:
	var m := await duel()
	await lane(m,6.6,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		aim_at(m,f.torso.global_position+Vector3.RIGHT*7.21,1)
		await Kit.steps(self,HZ)
		t.check(notes.has("averted") and not notes.has("jolt") and hits.size()==1,"eyes turned, body pressure remains")
	await Kit.close(self,m)
