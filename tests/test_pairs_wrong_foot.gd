extends "res://tests/root_floor_kit.gd"
const ID := "wrong_foot"
const ORDER := "sound+psychic"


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


func _step(case_: String,dist := 5.95) -> float:
	var m := await duel()
	await lane(m,dist,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	var span := 0.0
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.has("heard")),"audible front and visible return cue"):
			span = notes.heard
			if case_ in ["air","light"]:
				if case_=="air":
					c.gust(f.torso.global_position,0.6)
				else:
					c.felt("light",f.torso.global_position,0.6,1.0,c.ev.tip)
				t.check(notes.has("settled") and c.listeners.is_empty(),"the listener is clear")
			elif case_!="range":
				await Kit.steps(self,maxi(1,floori(float(c.cfg.tell_s)*HZ)-3))
				var n: Vector3 = c._axis(f)
				var v := n*3.61 if case_=="approach" else n.cross(Vector3.UP)*3.52
				var impulse := v-Knockback.com_velocity(f).slide(Vector3.UP)
				for p: VoxelPart in f.parts:
					if is_instance_valid(p) and not p.freeze and not p.severed and not p.missing:
						p.apply_central_impulse(p.mass*impulse)
				await Kit.steps(self,7)
				if case_=="approach":
					if t.check(notes.has("answer"),"a real forward step met the pulse"):
						var dv: Vector3 = notes.answer
						var old: Vector3 = notes.velocity
						t.check(dv.dot(old)<0.0 and dv.length()<old.length() and absf(dv.y)<0.001,"a short loss of stride without inversion")
				else:
					t.check(notes.has("side_step") and not notes.has("answer"),"a lateral dodge keeps its speed")
			await Kit.steps(self,HZ)
			t.check(hits.size()==1 and hits[0].h.school=="sound","one concussion for all beats")
	await Kit.close(self,m)
	return span


func test_the_drone_brakes_a_forward_step() -> void:
	await _step("approach")


func test_sidestep_the_returning_front() -> void:
	await _step("side")


func test_air_breaks_the_rhythm() -> void:
	await _step("air")


func test_light_clears_the_confusion() -> void:
	await _step("light")


func test_range_reduces_the_returning_rhythm() -> void:
	var near_s := await _step("range",3.85)
	var far_s := await _step("range",10.51)
	t.check(near_s>far_s and far_s>0.0,"distance buys a shorter exposure")


func test_the_coat_only_answers_an_aggressor() -> void:
	await windy_sleeve(ID)
	await windy_beast(ID,false)
	await windy_beast(ID,true)
