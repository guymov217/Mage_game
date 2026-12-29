extends "res://tests/aperture_kit.gd"
const ID := "inflate"
const ORDER := "size+arcane"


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
		t.eq(offer.call(), "burst", "punish the rush")
	await Kit.close(self, m)


func test_actual_moving_target() -> void:
	await moving_aperture(ID,ORDER)


func test_paid_bubble_push_is_spread_over_time_and_space_vents_it() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,8.14,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func(): return notes.has("sphere")),"a pressure surface at the hit"):
			var q: Dictionary = c.skins[0]
			var radius := float(q.reach)
			if t.check(is_instance_valid(q.get("contact")),"the paid surface remembers its actual limb"):
				var part := q.contact as VoxelPart
				t.check(part.fighter==f and part.to_global(q.local_hit).distance_to(q.a)<=radius+0.025,"initial contact is on the struck body, not an offset torso")
			t.check(await until(HZ/12,func(): return notes.get("eased",-1)==f.get_instance_id()),"the first pressure starts on the struck limb")
			var before := f.torso.global_position
			if t.check(await until(HZ/2,func():return notes.has("eased")),"a separate drive begins"):
				var key := f.get_instance_id()
				var first := float(c.displaced[key])
				t.check(first<=0.052,"the first physics step has a small displacement allowance")
				await Kit.steps(self,HZ/4)
				t.check(float(q.reach)>radius and float(c.displaced[key])>first and float(c.displaced[key])<=float(c.cfg.shove_max_m),"distributed movement, bounded in distance")
				t.check((f.torso.global_position-before).x>0.048 and hits.size()==1,"the wizard really moved with only one damaging contact")
				pairs_of(m).touch("space","bolt",q.a)
				t.check(notes.has("vented") and c.skins.is_empty(),"space removes the actual surface")
	await Kit.close(self,m)


func test_reverse_gently_pulls_in_without_a_second_hit() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,4.83,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await small_cast(m,ID,f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("drawn_in")),"actual reverse pull"):
			var q: Dictionary = c.skins[0]
			var before := float(q.reach)
			await Kit.steps(self,HZ/4)
			t.check(float(q.reach)<before and float(c.displaced[f.get_instance_id()])<=float(c.cfg.shove_max_m)*0.39+0.001,"contracting surface with lower allowance")
			t.eq(hits.size(),1,"single physical mark")
	await Kit.close(self,m)


func test_burst_eases_reachable_rubble_and_pops() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.83,5.0)
	var me := m.wizard(0).f
	var c := await cast_pair(m,BOOK[ID],"burst",m.wizard(1).f.torso.global_position)
	if windy_paid(c,ID,"burst"):
		var notes: Dictionary = c.told
		var piece := hour_stone(m,foot_of(me)+Vector3.RIGHT*1.33+Vector3.UP*0.084)
		var rock := hour_stone(m,foot_of(me)+Vector3.RIGHT*2.17+Vector3.UP*0.084)
		rock.set_meta(&"hour_debris",self)
		var a := piece.global_position
		var locked_start := rock.global_position
		var free_id := piece.get_instance_id()
		var locked_id := rock.get_instance_id()
		if t.check(await until(HZ,func():return notes.get("debris",-1)==piece.get_instance_id()),"a free stone feels the front"):
			var initial_drive := float(c.drift.get(free_id,0.0))
			t.check(not piece.freeze and initial_drive>0.0 and initial_drive<=float(c.cfg.rate_mps)*2.0/HZ+0.001,"small initial drive on the free stone")
			await Kit.steps(self,HZ/5)
			var offset := piece.global_position-a
			t.check(not piece.freeze,"the loose stone remains awake during the sweep")
			t.check(piece.global_position.x>a.x+0.024,"spent force moves the loose stone outward, offset %s" % [offset])
			t.check(offset.y<0.05 and absf(offset.z)<0.10,"the pressure rolls the stone without launching it, offset %s" % [offset])
			t.check(float(c.drift.get(free_id,0.0))>initial_drive,"the surface drives over multiple physics steps")
			t.check(rock.freeze and rock.global_position.is_equal_approx(locked_start) and not c.drift.has(locked_id),"claimed stone keeps its position and receives no drive")
			t.check(await until(HZ,func():return notes.has("pop")),"bounded lifetime")
			t.check(not notes.has("pressure"),"outside rival receives no chip")
			t.check(rock.freeze and rock.global_position.is_equal_approx(locked_start) and rock.get_meta(&"hour_debris")==self,"the claim survives the whole burst")
			t.check(not c.drift.has(locked_id) and float(c.drift.get(free_id,INF))<=float(c.cfg.shove_max_m),"one bounded drive applies only to free rubble")
	await Kit.close(self,m)
