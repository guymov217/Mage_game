extends "res://tests/glass_rule_kit.gd"
const ID := "dark_adapt"
const ORDER := "light+shadow"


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
		t.eq(offer.call(),"wall","moving lane")
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"nova","close rush")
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
		t.check(await until(HZ*2,func():return notes.get("adapted",-1)==id and notes.get("pressure",-1)==id),"the physical toad received its own effect")
	await shut(d)


func _face(m: DuelMatch, seat: int, at: Vector3) -> void:
	var w := m.wizard(seat)
	var d := (at-w.f.torso.global_position).slide(UP)
	w.face_yaw = atan2(d.x,d.z)


## The disc hangs, the lamps go out one after another and all come back, and the ring dazzles only who looks at it.
func test_a_black_sun_takes_the_lamps_and_gives_them_back() -> void:
	const Lamps := preload("res://scripts/duel/pairs/snuffer_lamps.gd")
	for looks: bool in [true,false]:
		var m := await duel()
		await lane(m,5.9,5.0)
		var f := m.wizard(1).f
		var me := m.wizard(0).f
		var lit := {}
		for lamp: Light3D in Lamps.fixtures(m.court):
			lit[lamp] = [lamp.visible,lamp.light_energy]
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt"):
			var marks: Dictionary = c.told
			if t.check(await until(HZ,func():return marks.has("black_sun")),"a black sun hangs"):
				var sun: Node3D = c.suns[0]
				var home: Node = pairs_of(m)
				t.check(not home.blinded(f),"nobody is dazzled by its coming")
				await Kit.steps(self,HZ)
				var out := 0
				for lamp: Light3D in lit:
					if is_instance_valid(lamp) and lamp.has_meta(Lamps.KEY):
						out += 1
						t.check(is_equal_approx(lamp.light_energy,lit[lamp][1]),"a cloak, and its own light untouched")
				t.check(lit.is_empty() or out>0,"%d lamps of %d are out" % [out,lit.size()])
				if t.check(await until(4*HZ,func():return marks.has("closing")),"the rim draws tight first"):
					t.check(not home.blinded(f) and not home.blinded(me),"and there is time to look away")
					for i in 2*HZ:
						_face(m,1,sun.at if looks else 2.0*f.torso.global_position-sun.at)
						_face(m,0,2.0*me.torso.global_position-sun.at)
						await Kit.steps(self,1)
						if marks.has("ring_of_fire"):
							break
					await Kit.steps(self,2)
					t.check(marks.has("ring_of_fire"),"then it burns once")
					t.eq(home.blinded(f),looks,"only he who looks at it is dazzled")
					t.check(not home.blinded(me),"I had turned my back")
					if looks:
						t.check(float(marks.get("duration",9.0))<=0.7+0.001,"no longer than the limit")
						var lean := 1.0
						for i in HZ:
							lean = minf(lean,f.torso.global_basis.y.y)
							await Kit.steps(self,1)
						t.check(marks.has("cowers") and lean<0.985,"he throws an arm up and bends away from it (%.2f)" % lean)
				t.check(await until(3*HZ,func():return not is_instance_valid(c) or c.retired or c.suns.is_empty()),"it ends")
				await Kit.steps(self,4)
				for lamp: Light3D in lit:
					if is_instance_valid(lamp):
						t.check(not lamp.has_meta(Lamps.KEY) and lamp.visible==lit[lamp][0],"every lamp given back")
		await Kit.close(self,m)


func test_light_breaks_the_disc() -> void:
	var m := await duel()
	await lane(m,5.9,5.0)
	var c := await cast_pair(m,BOOK[ID],"bolt",m.wizard(1).f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(await until(HZ,func():return c.told.has("black_sun")),"it hangs"):
		var marks: Dictionary = c.told
		await Kit.steps(self,HZ/2)
		pairs_of(m).touch("light","bolt",c.suns[0].at)
		t.check(marks.has("broken"),"light breaks it")
		await Kit.steps(self,HZ*2)
		t.check(not marks.has("ring_of_fire") and not pairs_of(m).blinded(m.wizard(1).f),"and no ring comes")
	await Kit.close(self,m)


func test_imbued_eye_shield_releases_with_the_coat() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,4.1,5.0)
	var f := m.wizard(0).f
	var c := await cast_pair(m,BOOK[ID],"imbue",m.wizard(1).f.torso.global_position,0.16)
	if windy_paid(c,ID,"imbue"):
		t.check(f.has_meta(&"ord_iris_shield") and c.told.get("shield")==f.get_instance_id(),"self protection on the paid coat")
		c.retire()
		t.check(not f.has_meta(&"ord_iris_shield"),"no protection leaks past retirement")
	await Kit.close(self,m)
