extends "res://tests/clutter_kit.gd"
const ID := "twin_fall"
const ORDER := "animation+levitation"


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
	await _moving(ID,ORDER)


func _hoist(mode: String) -> void:
	var m := await duel()
	await lane(m,5.92,5.0)
	var f := m.wizard(1).f
	var me := m.wizard(0).f
	t.check(_bare_loadout(f),"ordinary wizard with no protective equipment")
	if mode=="empty":
		await _no_chairs(m,me.torso.global_position)
	elif mode=="ally":
		for who: Fighter in [me,f]:
			who.set_meta(&"duel_side",0)
			who.set_meta(&"duel_players",4)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		var cap: float = c.budget
		if mode in ["ally","empty"]:
			await Kit.steps(self,HZ*2)
			t.check(not notes.has("together") and not notes.has("second") and hits.is_empty(),"no borrowed hit")
			if mode=="empty":
				t.check(notes.has("no_prop"),"the room really had no stock")
		elif t.check(await until(HZ*2,func():return notes.has("together")),"the original prop and its victim lift together"):
			var chair: Node3D = c.bench
			var start: Vector3 = chair.global_position
			var goal: Vector3 = notes.column
			t.check(c.bench.origin_id==notes.together and _slots(m,0)==0 and hits.size()==1,"no summoned duplicate")
			await Kit.steps(self,HZ/7)
			t.check(chair.global_position.y>start.y and float(notes.get("lift",0.0))>0.0,"physical rise of the prop and real impulse on its rival")
			if mode=="seize":
				c.felt("necromancy",chair.global_position,0.47,1.0,c.ev.tip)
			elif mode=="gravity":
				c.felt("gravity",chair.global_position,0.47,1.0,c.ev.tip)
			elif mode=="step":
				f.teleport(foot_of(f)+Vector3.BACK*3.3,true)
			await Kit.steps(self,2*HZ)
			if mode=="seize":
				t.check(notes.has("seized") and hits.size()==1 and not notes.has("second"),"no landing after seizure")
			elif mode=="gravity":
				t.check(notes.has("weight") and float(notes.get("second",0.0))<cap*0.15,"an early drop cannot spend the full reserve")
			elif mode=="step":
				t.check(notes.has("drop_at") and (notes.drop_at-goal).slide(UP).length()<0.19 and hits.size()==1,"the marked column does not chase a sidestep")
			elif t.check(notes.has("second") and hits.size()==2,"one real return"):
				t.check(hits[1].h.velocity.y<0.0 and hits[0].h.momentum()+hits[1].h.momentum()<=cap+0.001 and not hits[1].h.can_sever,"the second blow is downward and paid")
			t.eq(_slots(m,0),0,"the chair never counted as a summon")
	await Kit.close(self,m)


func test_return_needs_a_real_fall() -> void:
	await _hoist("land")


func test_leave_the_lavender_column() -> void:
	await _hoist("step")


func test_gravity_brings_it_down_lightly() -> void:
	await _hoist("gravity")


func test_necromancy_ends_the_shared_flight() -> void:
	await _hoist("seize")


func test_an_ally_cannot_be_a_platform() -> void:
	await _hoist("ally")


func test_no_prop_no_charge_or_return() -> void:
	await _hoist("empty")


func test_switching_sides_in_the_shared_rise_cancels_the_return_and_the_next_lift() -> void:
	var m := await duel()
	await lane(m,5.92,5.0)
	var f := m.wizard(1).f
	t.check(_bare_loadout(f),"ordinary wizard with no protective equipment")
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return float(notes.get("lift",0.0))>0.0),"real target and prop both rising"):
			var total: float = notes.lift
			var id: int = notes.together
			for who: Fighter in [m.wizard(0).f,f]:
				who.set_meta(&"duel_side",0)
				who.set_meta(&"duel_players",4)
			await Kit.steps(self,2*HZ)
			t.check(notes.lift==total and hits.size()==1 and not notes.has("second"),"no later lift or fall damage to a partner")
			t.check(notes.get("landed_prop",-1)==id and _slots(m,0)==0,"the actual released prop comes back harmlessly")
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
