extends "res://tests/root_floor_kit.gd"
const ID := "heart_drum"
const ORDER := "blood+sound"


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


func _price(c: Node,pen: Caster,before: float) -> void:
	var ex := Grammar.extras(c.spec)
	var price := 1.0
	for factor: float in ex.cost_parts.values():
		price *= float(factor)
	var health := price*12.0/13.0*Tuning.f("blood.debt_rate")
	t.check(ex.get("drum_price",false) and is_equal_approx(c.ev.blood_debt,health),"one adjusted health share")
	t.check(is_equal_approx(c.spec.mana_cost,price/13.0),"only the higher school premium is mana")
	t.check(is_equal_approx(pen.pool.blood_debt_total-before,health),"no second health bill")


const Sight := preload("res://scripts/duel/pairs/flare_reveal.gd")
const Ear := preload("res://scripts/duel/pairs/acoustic_lens.gd")


class Bubble extends Node3D:
	var court: Courtyard
	var clouds := []
	var age := 0.0
	var retired := false


func _drum(case_: String) -> void:
	var m := await lab_match(BOOK[ID],{"foe":"still"})
	await lane(m,6.37,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces([])
	var pen: Caster = m.casters[0]
	var cost := pen.pool.blood_debt_total
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position,0.23,1)
	if windy_paid(c,ID,"bolt"):
		_price(c,pen,cost)
		var notes: Dictionary = c.told
		var veil := Bubble.new()
		veil.court = m.court
		m.court.add_child(veil)
		veil.add_to_group(Ear.GROUP)
		if case_=="mute":
			veil.clouds.append({"at":f.torso.global_position,"r":3.68,"end":6.0,"hush":true})
		if case_=="life":
			var arm: VoxelPart = c.casting_arm()
			c.felt("life",arm.global_position,0.58,1.0,c.ev.tip)
			await Kit.steps(self,HZ)
			t.check(notes.has("sealed") and hits.is_empty() and not f.has_meta(&"ord_heart_drum"),"close the caster's cut before it travels")
		elif t.check(await until(HZ,func():return notes.has("drum")),"a real paid wound"):
			var q: Dictionary = c.drums[f.get_instance_id()]
			match case_:
				"mute":
					t.check(notes.has("swallowed") and q.count==0 and not Sight.marked(f) and not notes.has("stumble"),"quiet suppresses the reveal and the stumble")
					veil.clouds.clear()
					t.check(await until(HZ*2,func():return q.count==1),"a future beat escapes with no back pay")
				"race":
					for p: VoxelPart in f.parts:
						p.bleed = 0.0
						p.artery = 0.0
					if t.check(await until(HZ*2,func():return q.count==2),"slow beat after care"):
						var quiet := float(q.db)
						var rest := float(q.gap)
						f.by_name.shinR.bleed = 5.8
						if t.check(await until(HZ*2,func():return q.count==3),"next live beat"):
							t.check(float(q.db)>quiet and float(q.gap)<rest and float(q.gap)>=float(c.cfg.fast_s),"louder, faster, bounded")
				"pulse":
					t.check(Sight.marked(f) and q.count==1 and q.beat_at.distance_to(f.torso.global_position)<0.17,"one real chest is exposed")
					t.check(await until(HZ,func():return not Sight.marked(f)) and q.count==1,"the target disappears between beats")
					t.check(await until(HZ*2,func():return q.count==2),"a second flash on the same body")
				"clock":
					var limit := ceili(Tuning.f("combo.blood_sound.pulse_s")*HZ)+8
					t.check(await until(limit,func():return not f.has_meta(&"ord_heart_drum")),"bounded lifetime")
					t.check(q.count>=2 and not Sight.marked(f),"no lingering light")
				"cancel":
					c.retire()
					t.check(not f.has_meta(&"ord_heart_drum") and not Sight.marked(f),"cancel clears audio and visual ownership")
			t.eq(hits.size(),1,"tracking never hits again")
	await Kit.close(self,m)


func test_paid_mark_only_between_beats() -> void:
	await _drum("pulse")


func test_fresh_bleeding_changes_rate_and_volume() -> void:
	await _drum("race")


func test_mute_then_walk_out() -> void:
	await _drum("mute")


func test_pulse_expires_and_stops_revealing() -> void:
	await _drum("clock")


func test_no_reveal_after_dismissal() -> void:
	await _drum("cancel")


func test_sealed_before_contact() -> void:
	await _drum("life")
