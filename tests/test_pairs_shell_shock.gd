extends "res://tests/root_floor_kit.gd"
const ID := "shell_shock"
const ORDER := "metal+psychic"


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


func _follow(case_: String) -> void:
	var m := await duel()
	await lane(m,6.12,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces([])
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(2*HZ,func():return notes.has("witness")),"the rival actually saw the incoming steel"):
			if case_=="light":
				c.felt("light",f.head.global_position,0.55,1.0,c.ev.tip)
				t.check(notes.has("calmed") and c.witnesses.is_empty(),"light clears the expectation")
			if case_!="alone":
				var ci: CasterInput = m.inputs[1]
				var aborted := []
				m.casters[1].cancelled.connect(func(_s: Stroke,why: Dictionary):aborted.append(why))
				m.casters[0].charged.connect(func(_ev: CastEvent):
					ci.press(ci.wand_hand())
					ci.look(Vector2.RIGHT*61.0),CONNECT_ONE_SHOT)
				var next := await cast_pair(m,BOOK["keel"],"bolt",f.torso.global_position)
				if windy_paid(next,"keel","bolt"):
					await Kit.steps(self,HZ/2)
					if case_=="sight":
						t.check(notes.has("flinched") and notes.has("interrupted"),"visible second slug prompts a recoil")
						t.check(aborted.size()==1 and aborted[0].reason=="held" and aborted[0].mana_lost==0.0,"one free involuntary cancel")
					else:
						t.check(not notes.has("flinched") and not notes.has("interrupted"),"no return of a cleared reaction")
				ci.unpress(ci.wand_hand())
			else:
				await Kit.steps(self,HZ*5)
				t.check(not notes.has("flinched") and hits.size()==1 and not f.has_meta(&"ord_tic"),"the opening shot cannot trigger its own follow-up")
	await Kit.close(self,m)


func test_second_visible_slug_interrupts_one_active_stroke() -> void:
	await _follow("sight")


func test_light_clears_the_threat() -> void:
	await _follow("light")


func test_the_first_slug_cannot_do_both_jobs() -> void:
	await _follow("alone")


func test_lightning_releases_the_lodged_weight() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.91,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces([])
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(2*HZ,func():return notes.has("rod")),"the physical steel is held in a real part"):
			var q: Dictionary = c.changes.values().front()
			var kg: float = q.p.mass
			c.spark(q.at,0.46)
			t.check(not q.charged and is_equal_approx(kg-q.p.mass,q.weight) and q.piece.state!=SolidPieces.LODGED,"the slug cannot relay lightning")
	await Kit.close(self,m)


func test_no_witness_when_the_flying_slug_was_bent_away() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,8.4,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(not c.thrown.is_empty(),"physical slug"):
		var notes: Dictionary = c.told
		c.spark(c.thrown.front().pos,0.47)
		await Kit.steps(self,HZ)
		t.check(notes.has("bent") and not notes.has("witness"),"misses never create the mental reaction")
	await Kit.close(self,m)


func test_the_coat_returns_on_the_aggressor() -> void:
	await windy_sleeve(ID)
	await windy_beast(ID,false)
	await windy_beast(ID,true)


func test_a_familiar_follows_its_current_summoners_side() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var c := await cast_at(d,a,BOOK[ID],"bolt")
	if windy_paid(c,ID,"bolt"):
		var me: Fighter = c.source
		var saved := a.memory.duplicate()
		me.set_meta(&"duel_side",0)
		me.set_meta(&"duel_players",4)
		var ally := 1 if me.slot==0 else 0
		t.check(SpellHits.teammate(ally,me),"fixture uses the real team referee")
		a.memory["summoner"] = ally
		t.check(not c.eligible(a),"an allied wizard's familiar remains protected")
		a.memory["summoner"] = me.slot
		t.check(not c.eligible(a),"my own familiar remains protected")
		a.memory["summoner"] = 3
		t.check(c.eligible(a),"the same target is available to an enemy")
		me.remove_meta(&"duel_side")
		me.remove_meta(&"duel_players")
		if saved.has("summoner"):
			a.memory["summoner"] = saved.summoner
		else:
			a.memory.erase("summoner")
	await shut(d)
