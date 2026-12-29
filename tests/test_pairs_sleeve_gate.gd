extends "res://tests/parade_kit.gd"
const ID := "sleeve_gate"
const ORDER := "size+space"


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
	await parade_bot(ORDER)
	await friendly_lens(ID, ORDER)


func test_motion_while_the_rod_fires() -> void:
	await moving_lens(ID,ORDER)


func test_close_wrist_and_reversed_long_wrist_can_be_sealed() -> void:
	for back in [false,true]:
		var m := await lab_match(BOOK[ID])
		await lane(m,8.1 if back else 3.19,5.0)
		var f := m.wizard(1).f
		var aim := f.torso.global_position
		var c := await small_cast(m,ID,aim) if back else await cast_pair(m,BOOK[ID],"bolt",aim)
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			if t.check(await until(HZ,func():return notes.has("threaded")),"only the casting hand fits"):
				t.check(f.has_meta(&"ord_sleeve") and not notes.has("passed"),"no body transit")
				var tip := m.wizard(1).tip()
				var top: Vector3 = c.launch_point(f,tip)
				t.check(top.y>tip.y+0.31 and c.sees(tip,top),"a valid elevated exit")
				pairs_of(m).touch("arcane" if back else "size","bolt",top)
				t.check(notes.has("freed") and c.launch_point(f,tip)==tip and not f.has_meta(&"ord_sleeve"),"release follows either counter")
		await Kit.close(self,m)


func test_far_distance_or_a_close_reversal_admits_the_body_once() -> void:
	for mode in ["drop","short","escape","seal"]:
		var m := await lab_match(BOOK[ID])
		await lane(m,2.54 if mode=="short" else 8.61,5.0)
		var f := m.wizard(1).f
		var aim := f.torso.global_position
		var c := await small_cast(m,ID,aim) if mode=="short" else await cast_pair(m,BOOK[ID],"bolt",aim)
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			if t.check(await until(HZ,func():return notes.has("announced")),"a full ring was marked"):
				t.check(not notes.has("passed") and not f.has_meta(&"ord_sleeve"),"contact cannot teleport during damage resolution")
				var foot: Vector3 = notes.announced
				if mode=="escape":
					f.teleport(foot+Vector3.FORWARD*2.47,true)
				elif mode=="seal":
					pairs_of(m).touch("arcane","bolt",foot)
				await Kit.steps(self,HZ/3)
				t.eq(notes.has("passed"),mode in ["drop","short"],"exactly the marked location can send a body through")
				await Kit.steps(self,2*HZ)
				t.check(not f.has_meta(&"floor_door_cast") and not f.has_meta(&"freefall_first"),"no leftover teleport or dodge lease")
		await Kit.close(self,m)


func test_the_floor_return_uses_the_lower_shin_surface() -> void:
	var m := await lab_match(BOOK[ID], {"foe":"still"})
	await lane(m,6.4,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var legs := RuneTrap.shins_of(f)
		if t.check(legs.size()==2,"both legs are live"):
			var foot := foot_of(f)
			for raised: VoxelPart in legs:
				var start := raised.global_position
				raised.global_position += Vector3.UP*0.58
				var impact: Dictionary = c._support(f,foot)
				raised.global_position = start
				t.check(not impact.is_empty() and impact.part in legs and impact.part != raised
					and impact.point.y < impact.part.global_position.y and absf(impact.point.y-foot.y)<0.42,
					"the lower support owns the landing independently of the cast number")
	await Kit.close(self,m)


func test_a_paid_reply_actually_leaves_the_overhead_exit() -> void:
	# The ordinary School Lab subscribes only the first hand to UniquePairs.
	var m := await lab_match(BOOK[ID], {"pairs_both_seats": true})
	await lane(m,3.2,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		var cuff_id: int = c.get_instance_id()
		if t.check(await until(HZ,func():return notes.has("threaded")),"the arm was threaded"):
			var reply := await rival_casts(m,BOOK[ID])
			if windy_paid(reply,ID,"bolt") and t.check(reply.get_instance_id()!=cuff_id and reply.ev==m.casters[1].last_event,"a distinct paid return from the opposing caster"):
				t.check(reply.ev.slot==1 and int(reply.ev.get_meta(&"ord_sleeve_fire",0))==cuff_id and notes.has("redirected"),"a second real hand took the altered route")
				t.check(notes.has("redirected") and reply.ev.tip.distance_to(notes.redirected)<0.013,"the real traveller starts at the mouth")
	await Kit.close(self,m)
