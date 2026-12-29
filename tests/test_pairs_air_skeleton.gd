extends "res://tests/dark_floor_kit.gd"
const ID := "air_skeleton"
const ORDER := "levitation+necromancy"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], ORDER + " endings")
	await forms_on_a_man([ID])


func test_all_endings_on_a_moving_toad() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_other_seat_and_real_ward() -> void:
	await from_the_other_seat([ID])
	await windy_ward(ID)


func test_coat_sender_identity_and_bystander() -> void:
	await windy_sleeve(ID)
	await windy_beast(ID, false)
	await windy_beast(ID, true)


func test_bot_opportunities() -> void:
	await friendly_flue(ID, ORDER)
	var m := await duel({"foe":"bot", "bot_tier":5})
	await lane(m, 8.1, 5.0)
	if t.check(await until(HZ, func(): return m.bot._pairs != null), "book ready"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1), m.casters[1])
		var foe := {"pos":me.pos + Vector3.LEFT * 8.6, "vel":Vector3.ZERO, "slot":0,
			"airborne":false, "down":false, "drawing":false, "ward":false}
		var offer := func() -> String:
			for row: Dictionary in m.bot._pairs.reasons(me, foe):
				if row.pair == ORDER:
					return row.form
			return ""
		t.eq(offer.call(), "bolt", "distant attack")
		foe.ward = true
		t.eq(offer.call(), "", "respect a raised Ward")
		foe.ward = false
		foe.pos = me.pos + Vector3.LEFT * 4.96
		t.eq(offer.call(), "beam", "follow a planted rival")
		foe.vel = Vector3.RIGHT * 4.25
		t.eq(offer.call(), "wall", "cover his path")
		foe.pos = me.pos + Vector3.LEFT * 2.21
		t.eq(offer.call(), "nova", "punish the rush")
	await Kit.close(self, m)


func test_actual_moving_target() -> void:
	await moving_aperture(ID,ORDER)


func _chip(m: DuelMatch,at: Vector3) -> SolidPieces.Piece:
	var p := m.court.solid.spawn({"cls":"bone","school":"necromancy","mat":"bone_chunk","heat":0.0,
		"size_m":0.18,"mass_kg":0.51,"pos":at+UP*0.11,"vel":Vector3.ZERO})
	p.state = SolidPieces.REST
	p.rest_t = -10.0
	return p


func test_real_chip_flies_then_a_gust_interrupts_and_life_unmakes() -> void:
	var m := await duel()
	await lane(m,5.67,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var log_: Dictionary = c.told
		var chip := _chip(m,foot_of(f)+Vector3.FORWARD*1.73)
		if t.check(await until(HZ*2,func():return log_.has("swimmer")),"a real skeleton rises"):
			var actor: RigidBody3D = c.swimmers[0]
			t.check(actor.gravity_scale==0.0 and actor.has_meta(&"raised_by") and chip.state==SolidPieces.GONE,"one weightless actor and one spent bone")
			var initial := actor.global_position
			await Kit.steps(self,18)
			t.check(actor.global_position.y>initial.y+0.059,"it swims up under real impulses")
			pairs_of(m).touch("air","bolt",actor.global_position-Vector3.RIGHT*0.13)
			await Kit.steps(self,4)
			t.check(log_.has("gust") and actor.linear_velocity.x>2.0,"a lateral gust interrupts the climb")
			pairs_of(m).touch("life","bolt",actor.global_position)
			t.check(log_.has("dust") and c.swimmers.is_empty() and not actor.has_meta(&"raised_by"),"the physical body releases its slot")
	await Kit.close(self,m)


func test_bare_floor_does_not_create_a_swimmer() -> void:
	var m := await duel()
	await lane(m,5.3,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var log_: Dictionary = c.told
		await Kit.steps(self,HZ*2)
		t.check(log_.has("pressure") and log_.has("bare") and not log_.has("swimmer"),"the orb makes only its own contact")
	await Kit.close(self,m)


func test_gravity_drops_the_sailing_orb() -> void:
	var m := await duel()
	await lane(m,6.62,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.gates.size()==1,"one orb"):
		var marks: Dictionary = c.told
		pairs_of(m).touch("gravity","bolt",c.gates[0].at)
		await Kit.steps(self,HZ*2)
		t.check(marks.has("dropped") and not marks.has("pressure") and not marks.has("swimmer"),"no body or contact after the fall")
	await Kit.close(self,m)


func test_exposed_brow_takes_one_delayed_claw() -> void:
	var m := await duel()
	await lane(m,5.6,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var log_: Dictionary = c.told
		_chip(m,foot_of(f)+Vector3.FORWARD*1.19)
		if t.check(await until(4*HZ,func():return log_.has("claw")),"a diving swipe"):
			t.check(log_.has("dive") and log_.claw==f.head and c.swimmers.is_empty(),"a warning, a real head strike and a spent actor")
			t.check(c._given[f.get_instance_id()]<=c.budget,"orb and claw share a single budget")
	await Kit.close(self,m)
