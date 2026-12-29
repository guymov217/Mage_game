extends "res://tests/dark_floor_kit.gd"
const ID := "grave_current"
const ORDER := "lightning+necromancy"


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


const Wire := preload("res://scripts/duel/pairs/arc_path.gd")
const LiveLimb := preload("res://scripts/duel/pairs/galvanic_limb.gd")


func _placed_link(m: DuelMatch,offset: Vector3) -> Dictionary:
	var placed := {}
	m.casters[0].cast.connect(func(_e: CastEvent):
		var f := m.wizard(1).f
		var p := cold_arm(m,f.torso.global_position.slide(UP)+offset)
		p.linear_velocity = Vector3.ZERO
		p.angular_velocity = Vector3.ZERO
		p.freeze = false
		placed.p = p, CONNECT_ONE_SHOT)
	return placed


func test_dead_link_uses_the_original_flesh_and_becomes_a_conductor() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.73,5.0)
	var f := m.wizard(1).f
	var placed := _placed_link(m,Vector3.FORWARD*1.51)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ/2,func():return marks.has("galvanised")),"the arc reached dead flesh"):
			var p: VoxelPart = placed.p
			t.eq(marks.get("dead_link"),p.get_instance_id(),"one real spent link")
			t.check(c.limbs.size()==1 and c.limbs[0].part==p and p.has_meta(&"ossuary_spent"),"the slot owns exactly the original limb")
			t.check(not LiveLimb.cold(p) and c.link_slots<Tuning.i("lightning.chain_links"),"one less hop and no second harvest")
			t.check(Wire.conductors(c,f.torso.global_position).any(func(q):return q.get("remnant")==p),"another ray can use the moving flesh")
			pairs_of(m).touch("life","bolt",p.global_position)
			t.check(marks.has("dust") and c.limbs.is_empty() and not p.has_meta(&"ord_charged_remnant"),"Life clears both the slot and the conductor")
			t.check(not Wire.conductors(c,f.torso.global_position).any(func(q):return q.get("remnant")==p),"a spent limb conducts no more")
	await Kit.close(self,m)


func test_bare_skeleton_chip_is_not_wet_flesh() -> void:
	var m := await duel()
	await lane(m,5.33,5.0)
	var f := m.wizard(1).f
	var chip := m.court.solid.spawn({"cls":"bone","school":"necromancy","mat":"bone_chunk","heat":0.0,
		"size_m":0.16,"mass_kg":0.45,"pos":f.torso.global_position.slide(UP)+Vector3(0,0.11,-1.2),"vel":Vector3.ZERO})
	chip.state = SolidPieces.REST
	chip.rest_t = -10.0
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var marks: Dictionary = c.told
		await Kit.steps(self,HZ/2)
		t.check(not marks.has("dead_link") and not marks.has("galvanised") and hits.size()==1,"only an ordinary arc on bare bone")
	await Kit.close(self,m)


func test_earth_drops_the_spent_limb_and_never_refunds_stock() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.16,5.0)
	var f := m.wizard(1).f
	var placed := _placed_link(m,Vector3.FORWARD*1.37)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ/2,func():return marks.has("galvanised")),"a live link"):
			var p: VoxelPart = placed.p
			var actor: Node = c.limbs[0]
			pairs_of(m).touch("earth","bolt",p.global_position)
			t.check(actor.done and not actor.has_meta(&"raised_by") and marks.has("grounded"),"the current and the summon are gone")
			t.check(not LiveLimb.cold(p) and p.has_meta(&"ossuary_spent"),"Earth has not recreated harvestable material")
	await Kit.close(self,m)


func test_distant_limb_outside_the_chain_reach_is_unspent() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.79,5.0)
	var f := m.wizard(1).f
	var placed := _placed_link(m,Vector3.FORWARD*(Tuning.f("lightning.chain_range_m")+1.97))
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var marks: Dictionary = c.told
		await Kit.steps(self,12)
		var p: VoxelPart = placed.p
		t.check(marks.has("pressure") and not marks.has("galvanised") and not p.has_meta(&"ossuary_spent"),"a distant body cannot be raised for free")
	await Kit.close(self,m)
