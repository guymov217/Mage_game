extends "res://tests/root_floor_kit.gd"
const ID := "own_replay"
const ORDER := "sound+illusion"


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


func _heard(m: DuelMatch) -> Node:
	var c := await rival_casts(m,BOOK[ID])
	if not windy_paid(c,ID,"bolt"):
		return null
	var marks: Dictionary = c.told
	if t.check(await until(HZ,func():return marks.has("listening")),"actual front reached the local wizard"):
		return c
	return null


func _silent_take(m: DuelMatch,pt: Vector3) -> AudioStreamPlayer3D:
	# A zero-amplitude test take makes ownership deterministic even
	# when the headless mixer has no device.
	var voice := AudioStreamPlayer3D.new()
	var bytes := PackedByteArray()
	bytes.resize(4000)
	var track := AudioStreamWAV.new()
	track.mix_rate = 8000
	track.format = AudioStreamWAV.FORMAT_16_BITS
	track.data = bytes
	voice.stream = track
	m.court.add_child(voice)
	voice.global_position = pt
	return voice


func test_local_listener_gets_the_original_take_at_the_old_position() -> void:
	var m := await duel()
	await lane(m,6.14,5.0)
	var f := m.wizard(0).f
	var c := await _heard(m)
	if is_instance_valid(c):
		var pt := f.torso.global_position+Vector3.LEFT*0.57
		var voice := _silent_take(m,pt)
		var q: Dictionary = c.listeners[f.get_instance_id()]
		c.listen_to(f,"world.step",voice)
		var take: Dictionary = q.queue.back()
		t.check(take.stream==voice.stream and take.at.is_equal_approx(pt),"same reference, no new sample selection")
		voice.global_position += Vector3.RIGHT*2.42
		t.check(float(take.due)>c.age,"no immediate repeat")
		var marks: Dictionary = c.told
		t.check(await until(HZ,func():return marks.get("replayed",Vector3.INF)==pt),"source left, position stayed")
	await Kit.close(self,m)


func test_a_remote_rival_does_not_feed_the_local_mixer() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.27,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ,func():return marks.has("listening")),"rival hit"):
			var voice := _silent_take(m,f.torso.global_position)
			c.listen_to(f,"world.step",voice)
			t.check(c.listeners[f.get_instance_id()].queue.is_empty(),"no private footsteps leaked")
	await Kit.close(self,m)


func test_light_clears_even_a_pending_breath() -> void:
	var m := await duel()
	await lane(m,6.14,5.0)
	var f := m.wizard(0).f
	var c := await _heard(m)
	if is_instance_valid(c):
		var pt := f.torso.global_position
		c.listen_to(f,"voice.breath_in",_silent_take(m,pt))
		var q: Dictionary = c.listeners[f.get_instance_id()]
		t.check(not q.queue.is_empty(),"breath scheduled")
		c.lit_segment(pt,pt,0.19,f)
		t.check(q.queue.is_empty() and c.playing.is_empty() and not f.has_meta(&"ord_reprise"),"the tell is gone")
	await Kit.close(self,m)


func test_air_breaks_the_outgoing_front() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.83,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(not c.fronts.is_empty(),"pressure in flight"):
		var notes: Dictionary = c.told
		c.gust(c.fronts[0].at,0.64)
		await Kit.steps(self,HZ)
		t.check(hits.is_empty() and notes.has("dispersed") and not notes.has("listening"),"no phantom after the front broke")
	await Kit.close(self,m)


func test_close_rush_gets_pressure_without_borrowed_fire() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,2.04,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"nova",f.torso.global_position)
	if windy_paid(c,ID,"nova"):
		var notes: Dictionary = c.told
		await Kit.steps(self,HZ/2)
		t.check(hits.size()==1 and notes.has("listening") and not notes.has("lit"),"one physical contact")
		if not hits.is_empty():
			t.check(hits.front().h.school=="sound" and hits.front().h.heat==0.0,"no heat or second contact")
	await Kit.close(self,m)


func test_unlimited_input_cannot_fill_an_unbounded_queue() -> void:
	var m := await duel()
	await lane(m,6.14,5.0)
	var f := m.wizard(0).f
	var c := await _heard(m)
	if is_instance_valid(c):
		var voice := _silent_take(m,f.torso.global_position)
		for i in 31:
			c.listen_to(f,"cast.lock",voice)
		t.eq(c.listeners[f.get_instance_id()].queue.size(),int(c.cfg.max_notes),"bounded queue")
		c.retire()
		t.check(c.listeners.is_empty() and not f.has_meta(&"ord_reprise"),"no hook after retirement")
	await Kit.close(self,m)
