extends "res://tests/clutter_kit.gd"
const ID := "ceiling_drop"
const ORDER := "levitation+animation"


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
	await _moving(ID,ORDER)


func _watch(mode: String) -> void:
	var m := await duel()
	await lane(m,5.92,5.0)
	var f := m.wizard(1).f
	var me := m.wizard(0).f
	t.check(_bare_loadout(f),"ordinary wizard with no protective equipment")
	if mode=="full":
		for i: int in Tuning.i("duel.max_summons"):
			var busy := Node.new()
			busy.set_meta(&"raised_by",me.get_instance_id())
			m.court.add_child(busy)
	elif mode=="empty":
		await _no_chairs(m,me.torso.global_position)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if mode in ["full","empty"]:
			await Kit.steps(self,2*HZ)
			t.check(notes.has("full" if mode=="full" else "no_prop") and not notes.has("woke") and hits.is_empty(),"no free thump")
			t.eq(_slots(m,0),Tuning.i("duel.max_summons") if mode=="full" else 0,"no seat eviction")
		elif t.check(_slots(m,0)==1 and c.chairs.size()==1,"one paid original"):
			var body: Node3D = c.chairs.front()
			var id: int = body.get_meta(&"woken_id")
			var cap: float = c.budget
			if mode in ["necromancy","gravity"]:
				c.felt(mode,body.global_position,0.54,1.0,c.ev.tip)
				await Kit.steps(self,HZ*2)
				t.check(notes.has("unbound" if mode=="necromancy" else "dropped") and not notes.has("crash") and hits.is_empty(),"disarm before contact")
			elif t.check(await until(3*HZ,func():return notes.has("drop_at")),"a stationary rival invited a drop"):
				t.check(notes.has("watching") and notes.high==id and notes.drop_at.y>f.torso.global_position.y+0.57,"the same prop climbed above his head")
				if mode=="step":
					f.teleport(foot_of(f)+Vector3.FORWARD*3.3,true)
				await Kit.steps(self,HZ)
				if mode=="step":
					t.check(not notes.has("crash") and hits.size()==1,"a committed fall stays in its column")
				elif t.check(notes.has("crash") and hits.size()==2,"a thump and one actual collision"):
					t.check(notes.crash==id and hits[0].h.momentum()+hits[1].h.momentum()<=cap+0.001,"same body under one paid cap")
			t.eq(_slots(m,0),0,"seat released on landing or withdrawal")
	await Kit.close(self,m)


func test_stationary_target_and_real_furniture() -> void:
	await _watch("fall")


func test_step_out_after_the_commit() -> void:
	await _watch("step")


func test_gravity_drops_the_stock_safely() -> void:
	await _watch("gravity")


func test_necromancy_unbinds_the_watcher() -> void:
	await _watch("necromancy")


func test_no_empty_seat_no_eviction() -> void:
	await _watch("full")


func test_empty_yard_has_no_imaginary_chair() -> void:
	await _watch("empty")


func test_a_late_gravity_touch_quiets_the_falling_chair_without_restarting_it() -> void:
	var m := await duel()
	await lane(m,5.92,5.0)
	var f := m.wizard(1).f
	t.check(_bare_loadout(f),"ordinary wizard with no protective equipment")
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*3,func():return notes.has("drop_at")),"the overhead watcher committed"):
			var body: Node3D = c.chairs[0]
			var start: Vector3 = notes.drop_at
			var id: int = body.origin_id
			await Kit.steps(self,3)
			if t.check(is_instance_valid(body) and body.releasing and not body.silenced and body.global_position.y<start.y,"already falling"):
				var velocity: Vector3 = body.velocity
				c.felt("gravity",body.global_position,0.51,1.0,c.ev.tip)
				t.check(body.silenced and body.velocity==velocity and notes.drop_at==start and notes.dropped==id,"the late counter keeps the physical trajectory")
				await Kit.steps(self,HZ)
				t.check(hits.size()==1 and not notes.has("crash") and notes.get("landed_prop",-1)==id and _slots(m,0)==0,"the same prop landed harmlessly and freed its slot")
	await Kit.close(self,m)


func test_the_two_levitating_prop_choices_share_stock_but_not_slots() -> void:
	var m := await duel({"foe":"bot","bot_tier":5})
	await lane(m,8.1,5.0)
	if t.check(await until(HZ,func():return m.bot._pairs!=null),"stock-aware bot ready"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1),m.casters[1])
		var foe := {"pos":me.pos+Vector3.LEFT*8.6,"vel":Vector3.ZERO,"slot":0,"airborne":false,"down":false,"drawing":false,"ward":false}
		var offers := func() -> Array:
			var available := []
			for row: Dictionary in m.bot._pairs.reasons(me,foe):
				if row.pair in [ORDER,"animation+levitation"] and row.form=="bolt":
					available.append(row.pair)
			return available
		t.check(offers.call().size()==2,"real bench within reach")
		for i: int in Tuning.i("duel.max_summons"):
			var seat := Node.new()
			seat.set_meta(&"raised_by",m.wizard(1).f.get_instance_id())
			m.court.add_child(seat)
		t.eq(offers.call(),["animation+levitation"],"a direct throw does not summon a stalker")
		await _no_chairs(m,me.pos)
		t.check(offers.call().is_empty(),"an empty lane prevents either order")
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
