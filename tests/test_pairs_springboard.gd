extends "res://tests/root_floor_kit.gd"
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


func test_a_friend_needs_a_real_jump() -> void:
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
			t.check(not c.soles and c.coat<=0.0 and not w.jump(),"one paid jump, no second jump in air")
	await Kit.close(self,m)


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
