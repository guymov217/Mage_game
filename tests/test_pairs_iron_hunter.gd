extends "res://tests/dark_floor_kit.gd"
const ID := "iron_hunter"
const ORDER := "metal+necromancy"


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
	await moving_aperture(ID,ORDER)


func test_bot_opportunities() -> void:
	await friendly_flue(ID,ORDER)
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
		t.check(await until(HZ*2,func():return notes.get("iron_hit",-1)==id and notes.get("pressure",-1)==id),"the physical toad received its own effect")
	await shut(d)



func test_real_lodge_guides_one_pair_of_hands_then_shedding_misleads_it() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.91,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces([])
	await Kit.steps(self,4)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var marks: Dictionary = c.told
		cold_arm(m,foot_of(f)+Vector3.FORWARD*1.32)
		var before := Knockback.body_mass(f)
		if t.check(await until(2*HZ,func():return marks.has("compass")),"hunter follows a physical lodge"):
			var q: Dictionary = c.weights[f.get_instance_id()]
			var p: SolidPieces.Piece = q.piece
			var body: Node3D = c.guards[0]
			t.check(p in m.court.solid.lodged_on(f) and p.part==q.p and p.owner_id==c.get_instance_id(),"the exact paid slug")
			t.check(is_equal_approx(Knockback.body_mass(f)-before,Tuning.f("metal.lodge_mass")),"one weight")
			if t.check(await until(HZ,func():return marks.has("clamped")),"the arm reaches the iron"):
				t.check(marks.clamped==p.part and body.chain.limbs==[q.p] and not RuneTrap.claim_control(f,0.1),"one shared claim at the struck piece")
				pairs_of(m).touch("lightning","bolt",q.here)
				t.check(body.chain.done and marks.has("misled") and p.state!=SolidPieces.LODGED,"clamp frees at the instant of shedding")
				t.check(is_equal_approx(Knockback.body_mass(f),before),"original limb weight")
				await Kit.steps(self,5)
				t.check(body.lead.piece==p and body.quarry==null and body.lead.here.distance_to(p.pos)<0.15,"same moving slug, no longer the wearer")
	await Kit.close(self,m)


func test_raise_launches_from_the_frame_only_once() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,8.04,5.0)
	var f := m.wizard(1).f
	var at := foot_of(f)+Vector3.LEFT*3.6
	var c := await cast_pair(m,BOOK[ID],"raise",at)
	if windy_paid(c,ID,"raise"):
		cold_arm(m,at+Vector3.BACK*0.82)
		var marks: Dictionary = c.told
		if t.check(await until(HZ*2,func():return marks.has("tossed")),"the wrist fires"):
			var body: Node3D = c.guards[0]
			if t.check(c.thrown.size()==1,"one projectile"):
				var p: SolidPieces.Piece = c.thrown[0]
				t.check(p.id==marks.tossed and p.pos.distance_to(body.global_position+UP)<1.22,"the risen hand is the launch point")
			pairs_of(m).touch("life","bolt",body.global_position+UP)
			t.check(not body.has_meta(&"raised_by") and c.guards.is_empty(),"life releases its real slot")
	await Kit.close(self,m)
