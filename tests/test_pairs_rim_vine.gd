extends "res://tests/root_floor_kit.gd"
const ID := "rim_vine"
const ORDER := "space+life"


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
	await terrain_offer(ORDER,"rune")


func test_a_moving_rival() -> void:
	await moving_aperture(ID,ORDER)


func _rim_case(case_: String) -> void:
	var m := await lab_match(BOOK[ID],{"foe":"still"})
	await lane(m,6.31,5.0)
	var f := m.wizard(1).f
	if case_=="ally":
		for body: Fighter in [f,m.wizard(0).f]:
			body.set_meta(&"duel_side",0)
			body.set_meta(&"duel_players",4)
		f.torso.bleed = 0.008
		f.head.bleed = 0.033
	var hits := gravity_hits(m,f,ORDER)
	var start := foot_of(f)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(notes.has("exit") and hits.is_empty(),"the exit chimes before anything closes"):
			var exit: Vector3 = notes.exit
			if case_=="ally":
				await Kit.steps(self,HZ)
				t.check(notes.get("stitch")==f.head.get_instance_id() and f.head.bleed==0.0 and f.torso.bleed>0.0,"only the deepest allied cut is closed")
				t.check(hits.is_empty() and not notes.has("laced"),"healing cannot bind or harm a teammate")
			elif case_ in ["step","arcane"]:
				if case_=="step":
					f.teleport(start+Vector3.LEFT*2.23,true)
				else:
					c.arcane(exit,0.45)
				await Kit.steps(self,HZ)
				t.check(hits.is_empty() and not notes.has("laced"),"no grip after an early answer")
				if case_=="arcane":
					t.check(notes.has("sealed"),"the actual gate closed")
			elif t.check(await until(HZ,func():return notes.has("laced") and not hits.is_empty()),"the first cut and the ankle knot arrive together"):
				var knot: Node = notes.laced
				var at: Vector3 = knot.anchor+Vector3.UP*0.21
				t.check(knot.limbs.size()==1 and knot.limbs[0]==hits[0].part and hits[0].part in RuneTrap.shins_of(f),"the one physical shin takes the impact and grip")
				t.check(hits[0].h.get_meta(&"exit_point")==exit and not knot.done,"the knot belongs to the visible exit")
				if case_=="fire":
					c.flame(at,0.52)
				elif case_=="blade":
					c.blade(at+Vector3.LEFT,at+Vector3.RIGHT,0.16)
				else:
					c.arcane(exit,0.47)
				t.check(knot.done and knot.why=={"fire":"burnt","blade":"cut","late":"unbound"}[case_],"the correct counter released the same knot")
				await Kit.steps(self,HZ)
				t.eq(hits.size(),1,"the vine never grabs again")
	await Kit.close(self,m)


func test_close_only_the_worst_allied_cut() -> void:
	await _rim_case("ally")


func test_fire_at_the_laced_boot() -> void:
	await _rim_case("fire")


func test_cut_the_live_stem() -> void:
	await _rim_case("blade")


func test_arcane_releases_an_existing_knot() -> void:
	await _rim_case("late")


func test_move_during_the_chime() -> void:
	await _rim_case("step")


func test_close_before_the_vine_reaches_the_boot() -> void:
	await _rim_case("arcane")


func test_a_late_wall_hides_the_ally_from_the_caster_even_if_the_lip_is_clear() -> void:
	var m := await lab_match(BOOK[ID],{"foe":"still"})
	await lane(m,6.31,5.0)
	var f := m.wizard(1).f
	var owner := m.wizard(0).f
	for body: Fighter in [owner,f]:
		body.set_meta(&"duel_side",0)
		body.set_meta(&"duel_players",4)
	f.head.bleed = 0.033
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(notes.has("exit"),"a real warning was issued"):
			var box := BoxShape3D.new()
			box.size = Vector3(0.21,2.78,2.21)
			Breakable.make(m.court,"ac_column","stone",Vector3(0.0,0.0,5.0),0.0,box,UP*1.39,[],{},false,0.85)
			await Kit.steps(self,3)
			t.check(not c.sees(owner.torso.global_position,f.torso.global_position) and c.sees(notes.exit,f.head.global_position),"only the direct view is blocked")
			await Kit.steps(self,HZ)
			t.check(notes.has("opened") and not notes.has("stitch") and f.head.bleed>0.0,"the ally remains hidden even when the door opens")
			t.check(not notes.has("laced") and hits.is_empty(),"a hidden ally is never an enemy replacement")
	await Kit.close(self,m)
