extends "res://tests/root_floor_kit.gd"
const Stuff := preload("res://tests/room_stuff.gd")
const ID := "springboard"
const ORDER := "alchemy+levitation"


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


func _pad(mode: String) -> void:
	var m := await duel()
	await lane(m,5.83,5.0)
	var f := m.wizard(1).f
	t.check(_bare_loadout(f),"ordinary wizard with no protective equipment")
	if mode=="ally":
		for who: Fighter in [m.wizard(0).f,f]:
			who.set_meta(&"duel_side",0)
			who.set_meta(&"duel_players",4)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		var start := f.torso.global_position.y
		if mode=="ally":
			await Kit.steps(self,HZ)
			t.check(hits.is_empty() and not notes.has("pad_up") and not notes.has("spring_jump"),"a friend cannot be forced into the air")
		elif t.check(await until(HZ*2,func():return notes.has("pad_up")),"exposed contact plants the spring"):
			var id := f.get_instance_id()
			var a: Vector3 = notes.pad
			var art := []
			c.paint(art)
			t.check(not c.fields.is_empty() and c.flights.has(id) and art.size()>58 and hits.size()==1,"one visible lift, one real hit")
			if mode=="unmake":
				c.unmake(a+UP*0.17,0.71)
				await Kit.steps(self,4)
				t.check(c.fields.is_empty() and not c.flights.has(id),"the unmade pad cannot suspend a body")
			elif mode=="pin":
				c.felt("gravity",a+UP*0.31,1.06,1.0,c.ev.tip)
				await Kit.steps(self,4)
				t.check(notes.has("pinned") and not c.flights.has(id),"gravity takes the float away")
			else:
				t.check(await until(HZ/3,func():return f.torso.global_position.y>start+0.041),"the rig actually rises")
				await Kit.steps(self,HZ)
				t.check(c.flights.is_empty() and hits.size()==1 and c.used.has(id),"a landing cannot buy another launch")
	await Kit.close(self,m)


func test_an_exposed_enemy_rises_once() -> void:
	await _pad("rise")


func test_a_friend_it_opens_under_is_not_thrown() -> void:
	await _pad("ally")


func test_gravity_removes_suspension() -> void:
	await _pad("pin")


func test_reversed_alchemy_removes_the_pad() -> void:
	await _pad("unmake")


func test_voluntary_soles_wait_for_a_real_jump() -> void:
	var m := await lab_match(BOOK[ID],{"foe":"still"})
	await lane(m,6.1,5.0)
	var w := m.wizard(0)
	var c := await cast_pair(m,BOOK[ID],"imbue",m.wizard(1).f.torso.global_position)
	if windy_paid(c,ID,"imbue"):
		var notes: Dictionary = c.told
		await Kit.steps(self,6)
		t.check(not notes.has("spring_jump") and c.soles,"walking is not permission")
		if t.check(w.jump(),"the ordinary jump is accepted"):
			t.check(await until(HZ/3,func():return notes.has("spring_jump")),"the jumper borrows the spring")
			t.check(c.hops==int(c.cfg.soles_n)-1 and not w.jump(),"one of the three jumps, no second jump in air")
	await Kit.close(self,m)


## DESIGN: anyone who steps onto it, either side, is thrown three metres straight up. `seat` 0 is its own caster.
func _steps_onto(seat: int, jump: bool, school_lab := false) -> void:
	var m: DuelMatch = await lab_match(BOOK[ID],{"foe":"still"}) if school_lab else await duel()
	await lane(m,9.0,5.0)
	var w := m.wizard(seat)
	var f := w.f
	var who := "%s %s%s" % ["the caster" if seat==0 else "his rival","jumps" if jump else "walks"," (School Lab)" if school_lab else ""]
	t.check(_bare_loadout(f),"ordinary wizard with no protective equipment")
	var toward := 1.0 if seat==0 else -1.0
	var c := await cast_pair(m,BOOK[ID],"bolt",foot_of(f)+Vector3(toward*2.7,0,0))
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.has("pad")),"the pad opens on the bare floor"):
			aim_at(m,m.wizard(1-seat).f.torso.global_position,seat)
			var stand := f.torso.global_position.y
			var from := f.torso.global_position
			var whole := _voxels(f)
			var top := stand
			var air := -1
			var land := -1
			var jumped := false
			m.inputs[seat].move_axis = Vector2(0,1)
			for i in HZ*4:
				await get_tree().physics_frame
				if jump and not jumped and is_instance_valid(c) and not c.fields.is_empty() and flat_(f,c.fields[0].at)<float(c.fields[0].r)+0.25:
					jumped = w.jump()
				top = maxf(top,f.torso.global_position.y)
				if air<0 and f.torso.global_position.y>stand+0.6:
					air = i
					m.inputs[seat].move_axis = Vector2.ZERO
				elif air>=0 and land<0 and f.on_ground:
					land = i
			m.inputs[seat].move_axis = Vector2.ZERO
			print("   SPRINGBOARD %s: rise %.2f m, air %.2f s, voxels lost %d, state %s, blood %.0f, notes %s" % [who,top-stand,(land-air)/float(HZ),whole-_voxels(f),f.state,f.blood,notes.keys()])
			t.check(top-stand>2.7 and top-stand<3.5,"%s onto the pad and goes three metres up (%.2f m)" % [who,top-stand])
			t.check(land>air and air>=0,"and comes down again")
			t.check(f.alive and (seat==1 or f.state=="stand") and (land-air)<HZ*2.2,"alive, and the willing one on his feet (%s)" % f.state)
			t.check((f.torso.global_position-from).slide(UP).length()<4.6,"straight up, not away")
			t.check(notes.has("spring_jump" if seat==0 else "pad_up"),"thrown by the pad")
			if seat==0:
				t.check(whole-_voxels(f)<=12,"his own trick does not wound him (%d voxels)" % (whole-_voxels(f)))
	await Kit.close(self,m)


func flat_(f: Fighter, at: Vector3) -> float:
	return (f.torso.global_position-at).slide(UP).length()


func test_the_caster_walks_onto_it_and_flies() -> void:
	await _steps_onto(0,false)
	await _steps_onto(0,false,true)


func test_the_caster_jumps_onto_it_and_flies() -> void:
	await _steps_onto(0,true)


func test_a_rival_walks_onto_it_and_flies() -> void:
	await _steps_onto(1,false)


func test_a_rival_jumps_onto_it_and_flies() -> void:
	await _steps_onto(1,true)


func test_floor_target_makes_usable_steel_without_a_hit() -> void:
	var m := await duel()
	await lane(m,8.6,5.0)
	var f := m.wizard(1).f
	var a := foot_of(f).lerp(foot_of(m.wizard(0).f),0.51)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",a)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.has("pad")),"a real floor receives the bead"):
			var q: Dictionary = c.fields.front()
			t.check(c._supported(q.at) and hits.is_empty() and is_equal_approx(float(q.end)-float(q.t),Tuning.f("combo.springboard.life_s")),"the paid pad is not a remote hit")
	await Kit.close(self,m)


func test_a_gravity_contact_in_the_landed_callback_cancels_only_the_queued_pad() -> void:
	var m := await duel()
	await lane(m,5.83,5.0)
	var f := m.wizard(1).f
	t.check(_bare_loadout(f),"ordinary wizard with no protective equipment")
	var active := {}
	var proof := []
	m.court.hits.landed.connect(func(h: HitEvent,target: Fighter,part: VoxelPart,_res: Dictionary):
		if target!=f or h.get_meta(&"pair","")!=ORDER or not active.has("cast"):
			return
		var actor: Node = active.cast
		if not is_instance_valid(actor) or not actor.proof.pending.has(h.get_instance_id()):
			return
		var site: Dictionary = actor.proof.pending[h.get_instance_id()].site
		actor.felt("gravity",part.global_position+UP*0.07,0.94,1.0,actor.ev.tip)
		proof.append(bool(site.off)))
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		active["cast"] = c
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return not proof.is_empty()),"paid bead reached the actual target"):
			await Kit.steps(self,9)
			t.check(proof==[true] and not notes.has("pad_up") and not notes.has("spring_plate"),"gravity intervened before settlement, without cancelling the hit")
	await Kit.close(self,m)


func _bare_loadout(f: Fighter) -> bool:
	if not is_instance_valid(f) or not is_zero_approx(f.armor_weight()):
		return false
	var cells := f.armor_cells(f.by_name.keys())
	if cells.all!=0 or cells.on!=0:
		return false
	for p: VoxelPart in f.parts:
		if is_instance_valid(p):
			for ad: Dictionary in p.get_meta(&"armor",[]):
				if not Fighter._cosmetic(String(ad.id)):
					return false
	return true


## What slams into the springy wall comes back the way it came: his own chair, his own stone.
func test_the_wall_gives_back_what_slams_into_it() -> void:
	var m := await duel()
	await lane(m,7.2,5.0)
	var f := m.wizard(1).f
	var mid := foot_of(f).lerp(foot_of(m.wizard(0).f),0.5)
	var c := await cast_pair(m,BOOK[ID],"wall",mid)
	if windy_paid(c,ID,"wall") and t.check(await until(HZ*2,func():return not c.fields.is_empty()),"the sheet stands"):
		var notes: Dictionary = c.told
		var chair := Stuff.thing(m,mid+Vector3(2.0,0,0.2))
		var load: RefCounted = c.Room.take(c,chair)
		load.fly(Vector3(-5.5,2.6,0),Vector3.ZERO)
		var back := false
		for i in HZ:
			await get_tree().physics_frame
			if load.done:
				break
			load.step(1.0/HZ)
			back = back or load.vel.x>4.0
		t.check(notes.has("bounced_thing") and back,"the chair comes back at him")
	await Kit.close(self,m)


## Three jumps in the soles, each a good two metres, each on his feet.
func test_the_soles_have_three_jumps_in_them() -> void:
	var m := await lab_match(BOOK[ID],{"foe":"still"})
	await lane(m,6.1,5.0)
	var w := m.wizard(0)
	var c := await cast_pair(m,BOOK[ID],"imbue",m.wizard(1).f.torso.global_position)
	if windy_paid(c,ID,"imbue"):
		var tops := []
		for hop in 3:
			var floor_ := w.f.torso.global_position.y
			var top := floor_
			await until(HZ,func():return w.f.on_ground and w.f.state=="stand")
			await Kit.steps(self,12)
			t.check(await until(HZ*2,func():return w.jump()),"jump %d is his to make" % (hop+1))
			for i in HZ*2:
				await get_tree().physics_frame
				top = maxf(top,w.f.torso.global_position.y)
				if i>HZ/2 and w.f.on_ground:
					break
			tops.append(snappedf(top-floor_,0.01))
		print("   SOLES: rises ",tops)
		t.check(tops.min()>1.8 and tops.max()<3.0,"three jumps of about 2.4 m (%s)" % [tops])
		t.check(not is_instance_valid(c) or not c.soles,"and then they are plain soles")
	await Kit.close(self,m)
