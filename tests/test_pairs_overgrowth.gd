extends "res://tests/dark_floor_kit.gd"
const ID := "overgrowth"
const ORDER := "necromancy+life"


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
		t.eq(offer.call(), "rune", "cover his path")
		foe.pos = me.pos + Vector3.LEFT * 2.21
		t.eq(offer.call(), "burst", "punish the rush")
	await Kit.close(self, m)


func test_actual_moving_target() -> void:
	await moving_aperture(ID,ORDER)

func _green_chip(m: DuelMatch,at: Vector3) -> SolidPieces.Piece:
	var p := m.court.solid.spawn({"cls":"bone","school":"necromancy","mat":"bone_chunk",
		"heat":0.0,"size_m":0.18,"mass_kg":0.58,"pos":at+UP*0.11,"vel":Vector3.ZERO})
	p.state = SolidPieces.REST
	p.rest_t = -10.0
	return p


func test_bare_lane_lance_grips_one_real_shin_until_cut() -> void:
	for school: String in ["fire","blades"]:
		var m := await duel()
		await lane(m,6.14,5.0)
		var f := m.wizard(1).f
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			if t.check(await until(HZ,func():return notes.has("rooted")),"a lance sprouts from its physical contact"):
				var q: Dictionary = c.knots[0]
				t.check(q.g.f==f and q.p in RuneTrap.shins_of(f) and not notes.has("overgrown"),"the leg holds a single wild vine")
				pairs_of(m).touch(school,"bolt",q.at+UP*0.18)
				t.check(c.knots.is_empty() and q.g.done and notes.has("pruned"),"a blade or flame lets the leg go")
		await Kit.close(self,m)


func test_living_counter_removes_the_walker_but_preserves_a_short_existing_knot() -> void:
	var m := await duel()
	await lane(m,5.42,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var log_: Dictionary = c.told
		var chip := _green_chip(m,foot_of(f)+Vector3.FORWARD*1.34)
		if t.check(await until(HZ*2,func():return log_.has("rooted") and log_.has("swing")),"a physical vine walker reaches the shins"):
			var q: Dictionary = c.knots[0]
			var actor: Node3D = c.walker
			t.check(actor is CharacterBody3D and actor.has_meta(&"raised_by") and chip.state==SolidPieces.GONE,"one real chip purchased a live walking skeleton")
			pairs_of(m).touch("life","bolt",actor.global_position+UP*0.64)
			t.check(log_.has("knot") and not is_instance_valid(c.walker) and not q.g.done,"the bones drop and the original knot remains")
			t.check(q.g.left<=Tuning.f("combo.overgrowth.knot_s") and not q.linked,"the original duration can only shrink")
			await Kit.steps(self,HZ)
			t.check(not is_instance_valid(q.g) or q.g.done,"the remaining knot withers")
	await Kit.close(self,m)


func test_early_fire_strips_the_vine_but_keeps_the_physical_point() -> void:
	var m := await duel()
	await lane(m,6.32,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.thrown.size()==1,"one bone spear"):
		var marks: Dictionary = c.told
		pairs_of(m).touch("fire","bolt",c.thrown[0].pos)
		await Kit.steps(self,HZ)
		t.check(marks.has("bare_bone") and hits.size()==1 and not marks.has("rooted"),"fire burns off the vine while the bone keeps travelling")
	await Kit.close(self,m)


func test_natural_collapse_obeys_the_short_lifetime() -> void:
	var m := await duel()
	await lane(m,5.78,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		_green_chip(m,foot_of(f)+Vector3.FORWARD*1.63)
		if t.check(await until(HZ,func():return notes.has("overgrown")),"the walker has emerged"):
			var body: Node = c.walker
			var duration: float = c.end_at-body.born
			t.check(is_equal_approx(duration,float(c.cfg.life_s)*0.5),"the skeleton lives for half a normal term")
			await Kit.steps(self,ceili(HZ*(duration+0.12)))
			t.check(notes.has("collapsed") and not is_instance_valid(body),"the walking summon slot leaves on time")
	await Kit.close(self,m)
