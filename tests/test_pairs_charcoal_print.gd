extends "res://tests/glass_rule_kit.gd"
const ID := "charcoal_print"
const ORDER := "shadow+alchemy"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt","burst","beam","wall","nova","rune","raise","imbue"], ORDER+" endings")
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
	await moving_lens(ID,ORDER)


func test_bot_opportunities() -> void:
	await friendly_lens(ID,ORDER)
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
		t.eq(offer.call(),"bolt","far choice")
		foe.ward = true
		t.eq(offer.call(),"","no shot into a live Ward")
		foe.ward = false
		foe.pos = me.pos+Vector3.LEFT*5.0
		t.eq(offer.call(),"beam","planted target")
		foe.vel = Vector3.RIGHT*4.1
		t.eq(offer.call(),"rune","moving lane")
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"burst","close rush")
		foe.ward = true
		t.eq(offer.call(),"","no close response into Ward")
	await Kit.close(self,m)


func test_paid_beast_specific_contact() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var id := a.get_instance_id()
	var c := await cast_at(d,a,BOOK[ID],"bolt")
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		t.check(await until(HZ*2,func():return notes.get("patch",-1)==id and notes.get("pressure",-1)==id),"the physical toad received its own effect")
	await shut(d)


func test_paid_wisp_writes_and_releases_the_worn_patch() -> void:
	for reply: String in ["unmake","fire","blunt"]:
		var m := await duel()
		await lane(m,5.8,5.0)
		var f := m.wizard(1).f
		var weights := {}
		for p: VoxelPart in f.parts:
			weights[p] = p.mass
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt"):
			var marks: Dictionary = c.told
			if t.check(await until(HZ,func():return marks.has("patch") and marks.has("print")),"real contact and a physical footprint"):
				var q: Dictionary = c.coals[0]
				var p: VoxelPart = q.p
				var at := p.to_global(q.lp)
				t.check(p==marks.contact and p.mass<float(weights[p]) and not q.whole and not marks.has("dust"),"only a worn patch grows lighter")
				match reply:
					"unmake":
						pairs_of(m).alchemy_contact(at)
						t.check(marks.has("undone"),"reverse Alchemy cleans the layer")
					"fire":
						pairs_of(m).touch("fire","bolt",at)
						t.check(marks.has("ember") and not marks.has("ignited"),"one ember on the worn piece")
						await Kit.steps(self,HZ)
					"blunt":
						var h := HitEvent.new()
						h.caster_id = 0
						h.kind = "blunt"
						h.school = "earth"
						h.velocity = Vector3.RIGHT*9.4
						h.mass_kg = 1.0
						h.point = at
						h.can_sever = false
						HitQueue.current.push(h,f,p,h.momentum(),at,692,Vector3.RIGHT)
						m.court.hits.drain()
						t.check(marks.has("crumbled"),"actual blunt follow-up knocks it off")
				t.check(not p.has_meta(&"ord_charcoal") and is_equal_approx(p.mass,float(weights[p])),"original mass restored")
		await Kit.close(self,m)


func test_only_first_light_changes_the_wisp() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,8.32,5.0)
	var c := await cast_pair(m,BOOK[ID],"bolt",m.wizard(1).f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(not c.thrown.is_empty(),"one wisp"):
		var p: SolidPieces.Piece = c.thrown[0]
		var v := p.vel
		pairs_of(m).touch("light","bolt",p.pos)
		t.check(c.told.has("turned") and p.vel.angle_to(v)>0.1,"Light changes the path")
		v = p.vel
		pairs_of(m).touch("light","bolt",p.pos)
		t.check(v.is_equal_approx(p.vel),"never steered twice")
	await Kit.close(self,m)


func test_a_replacement_greave_never_inherits_a_print_stamp() -> void:
	await charcoal_greave(ID, false)
