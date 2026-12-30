extends "res://tests/root_floor_kit.gd"
const ID := "ear_boom"
const ORDER := "space+sound"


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


const Ears := preload("res://scripts/duel/pairs/acoustic_lens.gd")


func _ear_case(case_: String) -> void:
	var m := await lab_match(BOOK[ID],{"foe":"still"})
	var form := "burst" if case_=="burst" else "bolt"
	await lane(m,3.52 if form=="burst" else 6.28,5.0)
	var f := m.wizard(1).f
	var me := m.wizard(0).f
	f.set_armor_pieces(["helmet"] if case_=="pad" else [])
	await Kit.steps(self,6)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],form,f.torso.global_position)
	if windy_paid(c,ID,form):
		var notes: Dictionary = c.told
		if t.check(notes.has("exit") and hits.is_empty(),"the ear gate is audible before the hit"):
			var exit: Vector3 = notes.exit
			if case_ in ["arcane","air"]:
				if case_=="arcane":
					c.arcane(exit,0.51)
				else:
					c.gust(exit,0.51)
				await Kit.steps(self,HZ)
				t.check(notes.has("sealed" if case_=="arcane" else "muffled") and hits.is_empty() and not notes.has("ear"),"the chime can be answered")
			elif t.check(await until(HZ,func():return notes.has("ear") and not hits.is_empty()),"actual head contact starts the listener effect"):
				var eye := f.head.global_position
				var emitter := me.torso.global_position
				var sound := Ears.mix(m.court,emitter,eye,eye,"world.step","",f)
				var source_mix := Ears.mix(m.court,emitter,eye,eye,"world.step","",me)
				t.check(not source_mix.muted and not source_mix.has("side"),"other listeners hear the original source")
				t.check(hits.size()==1 and hits[0].part==f.head and hits[0].h.get_meta(&"exit_point")==exit and hits[0].h.school=="sound","the first head hit belongs to the actual exit")
				t.check(not RuneTrap.has_status(f,"silenced"),"hearing loss does not prevent casting")
				if form=="burst":
					t.check(sound.muted and float(notes.span)<0.52,"a brief two-ear interruption")
				elif t.check(not sound.muted and sound.get("side") in [-1,1],"one hearing ear remains"):
					var right := Vector3(sin(f.yaw),0.0,cos(f.yaw)).cross(Vector3.UP)
					var at := Ears.better_ear(sound.at,eye,right,int(sound.side))
					t.check((at-eye).dot(right)*(exit-eye).dot(right)<0.0 and is_equal_approx(at.distance_to(eye),emitter.distance_to(eye)),"voice from the unaffected side at the same distance")
				if case_=="pad":
					t.check(notes.has("padded") and float(notes.span)<Tuning.f("combo.ear_boom.deaf_s")*Tuning.f("combo.payload_share")*0.51,"a real helmet halves exposure")
				if case_=="late":
					c.gust(eye,0.53)
					t.check(notes.has("heard"),"Air at the head immediately releases that listener")
				else:
					t.check(await until(3*HZ,func():return notes.has("heard")),"the paid hearing window expires")
				var after := Ears.mix(m.court,emitter,eye,eye,"world.step","",f)
				t.check(not after.has("side") and not after.muted and after.at==emitter,"the physical cue is restored")
	await Kit.close(self,m)


func test_world_cues_reach_the_other_ear_of_this_listener_only() -> void:
	await _ear_case("side")


func test_helmet_cells_protect_the_ear() -> void:
	await _ear_case("pad")


func test_burst_is_short_and_never_silences_casting() -> void:
	await _ear_case("burst")


func test_air_restores_an_affected_listener() -> void:
	await _ear_case("late")


func test_muffle_before_the_pressure_hits() -> void:
	await _ear_case("air")


func test_close_the_exit_before_the_pressure_hits() -> void:
	await _ear_case("arcane")


func test_the_hearing_filter_cannot_reach_a_spectator() -> void:
	var m := await lab_match(BOOK[ID],{"foe":"still"})
	await lane(m,6.28,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("ear")),"an active directional wound"):
			var eye := f.head.global_position
			var emitter := m.wizard(0).f.torso.global_position
			var listener := Ears.mix(m.court,emitter,eye,eye,"world.step","",f)
			var observer := Ears.mix(m.court,emitter,eye,eye,"world.step")
			t.check(listener.has("side") and not listener.muted,"a real ear was affected")
			t.check(not observer.has("side") and not observer.muted and not observer.mirrored and observer.at==emitter,"a spectator in the same exact spot keeps the original cue")
			c.retire()
			var clean := Ears.mix(m.court,emitter,eye,eye,"world.step","",f)
			t.check(not clean.has("side") and not clean.muted and clean.at==emitter,"retirement removes the listener effect immediately")
	await Kit.close(self,m)
