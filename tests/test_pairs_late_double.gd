extends "res://tests/root_floor_kit.gd"
const ID := "late_double"
const ORDER := "time+illusion"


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


func _archive(task: String) -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.43,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	await Kit.steps(self,HZ)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("samples") and not hits.is_empty()),"recorded on the real yard clock"):
			var q: Dictionary = c.echoes[f.get_instance_id()]
			var image: Node3D = q.image
			t.check(q.repeat==Tuning.f("combo.time.replay_s") and q.path.size()>3,"a bounded movement loop")
			t.check(image.get("_caster")==f and image.find_children("*","CollisionObject3D",true,false).is_empty(),"visual double only")
			if task=="light":
				c.felt("light",q.at,0.2,1.0,c.ev.tip)
				t.check(c.echoes.is_empty() and not c.pockets.is_empty(),"remove the image but leave the bubble")
			elif task=="chaos":
				var site: Vector3 = c.pockets[0].a
				c.felt("chaos",site,0.16,1.0,c.ev.tip)
				t.check(c.pockets.is_empty() and notes.has("popped"),"chaos clears the slowed region")
			elif task=="clean":
				c.retire()
				await Kit.steps(self,2)
				t.check(not is_instance_valid(image) and not f.has_meta(&"ord_shadow_echo"),"the old path releases its target")
			else:
				t.check(c.clockwork.rate(c.pockets[0].a)<1.0,"the real occupied space is slower")
				t.check(c.clockwork.rate(c.pockets[0].a+UP*7.0)==1.0,"clear outside")
			await Kit.steps(self,HZ)
			t.eq(hits.size(),1,"the looping image cannot attack")
	await Kit.close(self,m)


func test_real_clock_and_harmless_playback() -> void:
	await _archive("clock")


func test_chaos_collapses_the_bubble() -> void:
	await _archive("chaos")


func test_light_finds_the_copy() -> void:
	await _archive("light")


func test_retirement_returns_the_aim_slot() -> void:
	await _archive("clean")


func test_sampling_interpolates_a_loop_without_moving_the_actor() -> void:
	const Play := preload("res://scripts/duel/pairs/late_double.gd")
	var path := [Vector3.ZERO,Vector3.RIGHT,Vector3.RIGHT+UP]
	t.eq(Play.sample(path,0.25),Vector3.RIGHT*0.5,"first half")
	t.eq(Play.sample(path,0.75),Vector3.RIGHT+UP*0.5,"second half")
	t.eq(Play.sample(path,1.25),Play.sample(path,0.25),"wrap once")
	t.check(not Play.sample([],0.0).is_finite(),"no invented path")


func test_a_teleport_breaks_the_recording() -> void:
	const Tape := preload("res://scripts/duel/pairs/grave_tape.gd")
	var tape := Tape.new()
	tape.clock = 2.0
	tape.footprints[17] = [{"at":Vector3.ZERO,"t":1.0},{"at":Vector3.RIGHT*5.0,"t":2.0}]
	t.check(not tape.behind(17,0.45).is_finite(),"never draw through a wall between warps")
	t.check(not tape.behind(99,0.45).is_finite(),"a different target has no tape")
