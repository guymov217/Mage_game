extends "res://tests/root_floor_kit.gd"
const ID := "heavy_gourd"
const ORDER := "life+gravity"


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



func _weight(stop: String) -> void:
	var m := await duel()
	await lane(m,6.32,5.0)
	var f := m.wizard(1).f
	t.check(_bare_loadout(f),"ordinary wizard with no protective equipment")
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position,0.23,1)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		var id := f.get_instance_id()
		if t.check(await until(HZ,func():return notes.get("gourd",0)==id),"a real hit grew a pod"):
			var q: Dictionary = c.fruit[id]
			var p: VoxelPart = q.p
			var initial := p.mass
			await Kit.steps(self,12)
			t.check(p.mass>initial and p.mass<=float(q.base)+float(q.cap)+0.001,"visible growth is also weight")
			t.check(hits.size()==1 and p.fighter==f,"a single contact")
			var at: Vector3 = c._stem(q)
			match stop:
				"sliced":
					c.blade(at+UP,at-UP,0.13)
				"scorched":
					c.flame(at,0.27)
				"lightened":
					c.felt("levitation",at,0.31,1.0,c.ev.tip)
				"expired":
					p.mass += 0.19
					await Kit.steps(self,HZ*2)
			var foreign := 0.19 if stop=="expired" else 0.0
			t.check(notes.has(stop) and not f.has_meta(&"ord_heavy_gourd"),"the stalk lets go")
			t.check(absf(p.mass-float(q.base)-foreign)<0.001,"keep all other contributions")
			await Kit.steps(self,4)
			t.check(hits.size()==1 and not f.has_meta(&"ord_heavy_gourd"),"no second bud after a counter")
	await Kit.close(self,m)


func test_blade_separates_stalk_and_weight() -> void:
	await _weight("sliced")


func test_fire_burns_the_actual_pod() -> void:
	await _weight("scorched")


func test_levitation_lifts_the_weight_off() -> void:
	await _weight("lightened")


func test_expiry_preserves_foreign_mass() -> void:
	await _weight("expired")


func test_no_armour_receipt_or_swapped_part_can_hang_fruit() -> void:
	var m := await lab_match(BOOK[ID],{"foe":"still"})
	await lane(m,6.32,5.0)
	var f := m.wizard(1).f
	# Imbue is a school-lab ending. Draw its first live sheet once.
	var pen: Caster = m.casters[0]
	var before: int = pen.events.size()
	aim_at(m,f.torso.global_position)
	await draw_until(m.court,pen,BOOK[ID],"imbue",func(first: int) -> Stroke:
		return pair_stroke(m,BOOK[ID],"imbue",0.16,first))
	await Kit.steps(self,1)
	var c: Node = pairs_of(m).last
	if windy_paid(c,ID,"imbue") and t.check(pen.events.size()==before+1 and c.ev==pen.last_event and _story_receipt(c,ID,"imbue"),"one paid Imbue for the rejection controls"):
		var event := HitEvent.new()
		event.caster_id = c.source.slot
		for failed: Dictionary in [{"cloth_only":true},{"blocked":true},{"stopped":true},{"cocoon":true},{"clot":true}]:
			c.proof.record(c,event,f,f.torso,0,{})
			var reply := failed.duplicate()
			reply["dmg"] = 1.0
			reply["removed"] = [{"part":f.torso,"indices":[1]}]
			c.proof.confirm(event,f,f.torso,reply)
			t.check(c.proof.pending.is_empty(),"a rejected receipt is consumed")
		c.proof.record(c,event,f,f.torso,0,{})
		c.proof.confirm(event,f,f.head,{"dmg":1.0,"removed":[{"part":f.head,"indices":[1]}]})
		await Kit.steps(self,2)
		t.check(c.proof.pending.is_empty() and c.fruit.is_empty(),"a different limb cannot spend the quote")
	await Kit.close(self,m)


func test_bridge_cracks_only_after_the_mass_grows() -> void:
	var m := await duel()
	await lane(m,6.32,5.0)
	var f := m.wizard(1).f
	t.check(_bare_loadout(f),"ordinary wizard with no protective equipment")
	var foot := foot_of(f)
	var top := foot+UP*0.67
	var layer := BoxShape3D.new()
	layer.size = Vector3(3.2,0.13,3.2)
	var board := Breakable.make(m.court,"","wood",top-UP*0.065,0.0,layer,Vector3.ZERO,[],{},false)
	board.family = "board"
	board.set_meta(&"through",true)
	f.teleport(top,true)
	await Kit.steps(self,29)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position,0.23,1)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("gourd")),"pod planted"):
			t.check(is_instance_valid(board) and not board.broken,"the seed alone leaves wood intact")
			if t.check(await until(HZ*2,func():return notes.has("plank")),"a ripe gourd overloads marked wood"):
				await Kit.steps(self,HZ/2)
				t.check(not is_instance_valid(board) and f.torso.global_position.y<top.y+0.94,"the bearer actually falls")
	await Kit.close(self,m)


func _rejected_seed(tag: String,order: String,guard: String) -> void:
	var m := await duel()
	await lane(m,6.52,5.0)
	var f := m.wizard(1).f
	t.check(_bare_loadout(f),"ordinary wizard with no protective equipment")
	var evidence := {}
	var result := []
	m.court.hits.landed.connect(func(h: HitEvent,target: Fighter,part: VoxelPart,res: Dictionary):
		if target==f and h.get_meta(&"pair","")==order:
			result.append({"res":res,"ev":h,"part":part}))
	var c := await cast_pair(m,BOOK[tag],"bolt",f.torso.global_position)
	if windy_paid(c,tag,"bolt"):
		var notes: Dictionary = c.told
		var previous := f.untouchable
		var serial: int = c.cast_id
		# The projectile has to earn a real queued body contact. Stage
		# the defender independently before Fighter tests that impact.
		var observe := func(target: Fighter) -> void:
			if target!=f:
				return
			for row: Dictionary in m.court.hits._q:
				if row.f!=f or row.get("cast",-1)!=serial or row.ev.get_meta(&"pair","")!=order:
					continue
				evidence["ev"] = row.ev
				evidence["part"] = row.part
				if guard=="stone":
					evidence["set"] = Stone.petrify(f,"torso",-1,null,true) and row.part.stone
				elif guard=="shield":
					var side := "L" if f.weapons.L==null else "R"
					if f.weapons[side]!=null:
						return
					f.equip(side,Data.preset("roundShield"))
					var shield: Weapon = f.weapons[side]
					if not is_instance_valid(shield) or not shield.is_shield or shield.holder!=f:
						return
					var box := shield.local_box()
					var center: Vector3 = row.ev.point-SpellHits.dir_of(row.ev)*0.26*f.S
					shield.global_position = center-shield.global_basis*box.get_center()
					evidence["set"] = box.has_point(shield.to_local(center))
				else:
					f.untouchable = true
					evidence["set"] = f.untouchable
				return
		c.body_affected.connect(observe,CONNECT_ONE_SHOT)
		var arrived := await until(HZ,func():return not result.is_empty())
		f.untouchable = previous
		t.check(evidence.get("set",false),guard+" prepared against an actual queued contact")
		if t.check(arrived and result.size()==1,guard+" one paid impact entered the body resolver"):
			t.check(result[0].ev==evidence.get("ev") and result[0].part==evidence.get("part"),guard+" identical receipt and part")
			t.check(result[0].res.get("blocked",false) and bool(result[0].res.get("stone",false))==(guard=="stone"),guard+" normal body rejection")
		await Kit.steps(self,HZ)
		for token: String in ["gourd","wrapped","soft_wand","soft_plate"]:
			t.check(not notes.has(token),tag+" a blocked strike cannot establish "+token)
		t.check(not f.has_meta(&"ord_rawhide_joint") and not f.has_meta(&"ord_heavy_gourd") and not f.has_meta(&"ord_leather_pin"),tag+" no delayed restraint")
	await Kit.close(self,m)


func test_the_real_shield_protects_an_unarmoured_opponent_from_the_seed() -> void:
	await _rejected_seed(ID,ORDER,"shield")


func test_both_material_effects_require_a_real_physical_entry() -> void:
	await _rejected_seed("light_hide","life+alchemy","shield")
	await _rejected_seed("rawhide","alchemy+life","shield")


func _bare_loadout(f: Fighter) -> bool:
	if not is_instance_valid(f) or not is_zero_approx(f.armor_weight()):
		return false
	for p: VoxelPart in f.parts:
		if is_instance_valid(p):
			for ad: Dictionary in p.get_meta(&"armor",[]):
				if not Fighter._cosmetic(String(ad.id)):
					return false
	return true
