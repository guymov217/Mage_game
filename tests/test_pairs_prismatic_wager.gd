extends "res://tests/aperture_kit.gd"
const ID := "prismatic_wager"
const ORDER := "size+chaos"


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
		t.eq(offer.call(), "nova", "punish the rush")
	await Kit.close(self, m)


func test_actual_moving_target() -> void:
	await moving_aperture(ID,ORDER)


const Wager := preload("res://scripts/duel/pairs/prismatic_wager.gd")


func test_real_range_settles_the_actor_and_keeps_one_shot() -> void:
	var pools: Dictionary=Tuning.value("combo.chaos.range_pools")
	for far: bool in [false,true]:
		var m := await lab_match(BOOK[ID])
		await lane(m,9.12 if far else 0.93,5.0)
		var f := m.wizard(1).f
		var hits := gravity_hits(m,f,ORDER)
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary=c.told
			var paid_id: int=c.cast_id
			if t.check(await until(2*HZ,func():return notes.has("settled_m")),"real swept contact"):
				var entry := Wager.draw(pools,paid_id,c.home.room.seed_of(),notes.settled_m,c.cfg.tell)
				t.check(notes.get("rolled")=="size+"+entry.id and entry.far==far,"a deterministic roll at the contact distance")
				t.check(c.actor.ev==c.ev and c.actor.source==m.wizard(0).f and c.actor.thrown.is_empty(),"a reused receipt without a second Bolt")
				t.check(await until(HZ,func():return not hits.is_empty()),"paid lens contact")
				t.check(notes.has("scale_hit") and notes.has("pressure"),"real scaled impact")
		await Kit.close(self,m)


func test_two_disjoint_pools_and_distance_weight() -> void:
	var p: Dictionary=Tuning.value("combo.chaos.range_pools")
	var near := 0
	var far := 0
	for serial in 100:
		if Wager.draw(p,serial,91,2.1,0.6).far:
			near+=1
		if Wager.draw(p,serial,91,7.83,0.6).far:
			far+=1
	t.check(near<13 and far>88,"distance changes odds rather than the damage cap")
	for school: String in p.close+p.far:
		t.check(school not in ["size","chaos","necromancy","blood"] and not (school in p.close and school in p.far),"disjoint resolution")
		t.check(Pairs.table().has("size+"+school),"live payload")


func test_time_recalls_the_actual_lens_before_any_contact() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,8.77,5.0)
	var c := await cast_pair(m,BOOK[ID],"bolt",m.wizard(1).f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.active!=null and c.active.in_flight(),"in flight"):
		var notes: Dictionary=c.told
		var p: SolidPieces.Piece=c.active
		pairs_of(m).touch("time","bolt",p.pos)
		t.check(not p.in_flight() and notes.has("rewound"),"Time recalls the real shot")
		await Kit.steps(self,HZ)
		t.check(not notes.has("pressure") and not notes.has("rolled"),"no blow or delayed child after recall")
	await Kit.close(self,m)
