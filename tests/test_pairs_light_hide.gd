extends "res://tests/dark_floor_kit.gd"
const ID := "light_hide"
const ORDER := "life+alchemy"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]),["bolt","burst","beam","wall","nova","rune","raise","imbue"],ORDER+" endings")
	await forms_on_a_man([ID])


func test_all_endings_on_a_moving_toad() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_other_seat_and_real_ward() -> void:
	await from_the_other_seat([ID])
	await windy_ward(ID)


func test_coat_sender_identity_and_bystander() -> void:
	await windy_sleeve(ID)
	await windy_beast(ID,false)
	await windy_beast(ID,true)


func test_actual_moving_target() -> void:
	await moving_aperture(ID,ORDER)


func test_bot_opportunities() -> void:
	await friendly_flue(ID,ORDER)
	var m := await duel({"foe":"bot","bot_tier":5})
	await lane(m,8.1,5.0)
	if t.check(await until(HZ,func():return m.bot._pairs!=null),"book ready"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1),m.casters[1])
		var foe := {"pos":me.pos+Vector3.LEFT*8.6,"vel":Vector3.ZERO,"slot":0,"airborne":false,"down":false,"drawing":false,"ward":false}
		var offer := func() -> String:
			for row: Dictionary in m.bot._pairs.reasons(me,foe):
				if row.pair==ORDER:
					return row.form
			return ""
		t.eq(offer.call(),"bolt","far approach")
		foe.ward = true
		t.eq(offer.call(),"","do not spend the Bolt on a ward")
		foe.ward = false
		foe.pos = me.pos+Vector3.LEFT*5.0
		t.eq(offer.call(),"beam","near still opportunity")
		foe.vel = Vector3.RIGHT*4.1
		t.eq(offer.call(),"wall","ground crossing")
		foe.airborne = true
		t.eq(offer.call(),"","no low crossing under a jumper")
		foe.airborne = false
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"nova","close rush")
		foe.ward = true
		t.eq(offer.call(),"","skip close ward")
	await Kit.close(self,m)


func test_real_body_contact_in_a_creature_room() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var who := a.get_instance_id()
	var c := await cast_at(d,a,BOOK[ID],"bolt")
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		t.check(await until(HZ*2,func():return notes.get("pressure",-1)==who),"physical contact on a live toad")
	await shut(d)


func _allies(m: DuelMatch) -> Fighter:
	var f := m.wizard(1).f
	for member: Fighter in [m.wizard(0).f,f]:
		member.set_meta(&"duel_side",0)
		member.set_meta(&"duel_players",4)
	return f


func _edge(f: Fighter,p: VoxelPart,a: Vector3) -> Dictionary:
	return f.apply_hit(p,{"type":"edge","point":a,"dir":a.direction_to(p.global_position),"axis":p.global_basis.x.normalized(),"impulse":3.17,"hardness":0.8,"sharpness":0.92,"nosever":true,"bone_safe":true})


func _hide_ally(probe: String) -> void:
	const W := preload("res://scripts/duel/pairs/emerald_socket.gd")
	var m := await duel()
	await lane(m,6.07,5.0)
	var f := _allies(m)
	var w := W.wand(f)
	if not t.check(_bare_loadout(f) and is_instance_valid(w) and SpellHits.teammate(m.wizard(0).f.slot,f),"ordinary allied caster and own wand"):
		await Kit.close(self,m)
		return
	var vox := _voxels(f)
	var hits := gravity_hits(m,f,ORDER)
	var initial := w.vox.duplicate(true)
	var masses := w._kg.duplicate()
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.get("soft_wand")==w and notes.has("lightened")),"friendly seed reached the ally's live wand"):
			var p: VoxelPart = notes.lightened
			var q: Dictionary = c.wraps[p.get_instance_id()]
			t.check(p.fighter==f and q.f==f and q.p==p and q.ally and q.cell.is_empty() and q.wand==w and c.soft_wand(f),"wand lease belongs to this receiver")
			t.check(not notes.has("soft_plate") and not notes.has("pressure") and hits.is_empty() and _voxels(f)==vox and _bare_loadout(f),"no allied blow, flesh loss or armor")
			if probe=="edge":
				var hit := _edge(f,p,p.to_global(Vector3.BACK*p.half_ext.z))
				t.check(not hit.is_empty() and not hit.get("blocked",false) and not hit.get("armor",false) and not hit.get("tanned_hit",false) and _voxels(f)<vox,"real exposed cut despite the spell on the wand")
			elif probe=="grip":
				var changed := 0
				var grips := 0
				for i: int in initial.size():
					if not w.alive[i]:
						continue
					if q.saved.has(i):
						changed += 1
						t.check(initial[i][4]!="grip" and initial[i][3]!="leather" and w.vox[i][3]=="leather","only live non-grip material changed")
					else:
						grips += int(initial[i][4]=="grip")
						t.check(w.vox[i][3]==initial[i][3] and is_equal_approx(float(w._kg[i]),float(masses[i])),"untouched cells kept their mass and material")
				t.check(changed>0 and changed==q.saved.size() and grips>0,"real leather cells and unchanged grip")
			else:
				t.check(not q.saved.is_empty(),"the wand was actually tanned")
				for i: int in q.saved:
					var ratio := float(Data.material("leather").mass)/maxf(float(Data.material(str(initial[i][3])).get("mass",0.03)),0.001)
					t.check(w.vox[i][3]=="leather" and is_equal_approx(float(w._kg[i]),float(masses[i])*ratio),"the live wand carries the substituted material")
				pairs_of(m).alchemy_contact(w.global_position)
				t.check(notes.get("restored")==p and not f.has_meta(&"ord_leather_pin") and not w.has_meta(&"ord_gem_owner") and _bare_loadout(f),"alchemy released exactly the wand lease")
				for i: int in q.saved:
					t.check(w.vox[i][3]==initial[i][3] and is_equal_approx(float(w._kg[i]),float(masses[i])),"original material and mass restored")
	await Kit.close(self,m)


func test_the_seed_transforms_a_real_allied_wand_and_alchemy_restores_each_cell() -> void:
	await _hide_ally("restore")


func test_the_tanned_wand_does_not_stop_a_real_blade_on_the_exposed_wizard() -> void:
	await _hide_ally("edge")


func test_the_seed_leaves_the_real_wand_grip_and_untouched_cells_unmodified() -> void:
	await _hide_ally("grip")


func test_hostile_seed_on_a_bare_wizard_changes_the_actual_wand_then_releases_it() -> void:
	var m := await duel()
	await lane(m,6.21,5.0)
	var f := m.wizard(1).f
	t.check(_bare_loadout(f),"ordinary wizard with no protective equipment")
	const Socket := preload("res://scripts/duel/pairs/emerald_socket.gd")
	const Iron := preload("res://scripts/duel/pairs/iron_sense.gd")
	var w := Socket.wand(f)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("soft_wand")),"bare contact softened visible wand voxels"):
			var q: Dictionary = c.wraps[notes.tanned.get_instance_id()]
			var i: int = q.saved.keys()[0]
			t.check(hits.size()==1 and w==notes.soft_wand and w.vox[i][3]=="leather" and not Iron.iron(c,f),"one physical seed and no magnetic pin")
			pairs_of(m).alchemy_contact(w.global_position)
			t.check(w.vox[i][3]==q.saved[i][0] and is_equal_approx(w._kg[i],float(q.saved[i][1])) and not f.has_meta(&"ord_leather_pin"),"wand mass and material restored")
	await Kit.close(self,m)


func test_nova_does_not_supply_a_missing_plate_or_replace_the_allied_wand() -> void:
	const W := preload("res://scripts/duel/pairs/emerald_socket.gd")
	var m := await duel()
	await lane(m,2.15,5.0)
	var f := _allies(m)
	var w := W.wand(f)
	var hits := gravity_hits(m,f,ORDER)
	var vox := _voxels(f)
	var c := await cast_pair(m,BOOK[ID],"nova",f.torso.global_position)
	if windy_paid(c,ID,"nova"):
		var notes: Dictionary = c.told
		t.check(await until(HZ,func():return is_instance_valid(c) and c.assisted.has(f.get_instance_id())),"the expanding Nova actually reached this ally")
		t.check(not notes.has("soft_plate") and not notes.has("soft_wand") and not notes.has("lightened") and not f.has_meta(&"ord_leather_pin"),"no plate to convert and no replacement lease")
		t.check(_bare_loadout(f) and W.wand(f)==w and is_instance_valid(w) and not w.has_meta(&"ord_gem_owner") and hits.is_empty() and _voxels(f)==vox,"original wand, exposed skin and uninjured ally")
	await Kit.close(self,m)


func _bare_loadout(f: Fighter) -> bool:
	if not is_instance_valid(f) or not is_zero_approx(f.armor_weight()):
		return false
	for p: VoxelPart in f.parts:
		if is_instance_valid(p):
			for ad: Dictionary in p.get_meta(&"armor",[]):
				if not Fighter._cosmetic(String(ad.id)):
					return false
	return true
