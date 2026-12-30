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


func _paid_lens_hook(m: DuelMatch,tag: String) -> Node:
	var id := "emerald_lens"
	var pen: Caster = m.casters[0]
	var before := pen.events.size()
	aim_at(m,m.wizard(1).f.torso.global_position)
	# Send the first Imbue exactly once. A canceled or misread stroke fails this control.
	await draw_until(m.court,pen,BOOK[id],"imbue",func(first: int) -> Stroke:
		return pair_stroke(m,BOOK[id],"imbue",0.16,first))
	await Kit.steps(self,1)
	var actor: Node = pairs_of(m).last
	if not t.check(pen.events.size()==before+1 and is_instance_valid(actor) and actor.ev==pen.last_event and actor.ev.caster==m.wizard(0)
			and actor.source==m.wizard(0).f and actor.spec==actor.ev.spec and actor.ev.get_meta(&"unique_pair",-1)==actor.cast_id
			and _story_receipt(actor,id,"imbue"),tag+" first paid Emerald Lens on the same hand"):
		return null
	return actor


func test_hostile_light_hide_denies_emerald_lens_until_alchemy_frees_the_same_wand() -> void:
	const HandSocket := preload("res://scripts/duel/pairs/emerald_socket.gd")
	var m := await lab_match(BOOK["emerald_lens"],{"pairs_both_seats":true,"foe":"still"})
	await lane(m,6.51,5.0)
	var me := m.wizard(0).f
	var rival := m.wizard(1).f
	var w := HandSocket.wand(me)
	if not t.check(is_instance_valid(w) and _bare_loadout(me) and _bare_loadout(rival) and not SpellHits.teammate(rival.slot,me) and not w.has_meta(&"ord_gem_owner") and w.material_count(["emerald"])==0,"two opposed unarmored casters and the ordinary wand"):
		await Kit.close(self,m)
		return
	var hits := gravity_hits(m,me,ORDER)
	var first: int = m.casters[1].events.size()
	var cloak := await rival_casts(m,BOOK[ID])
	if not t.check(m.casters[1].events.size()==first+1 and _story_receipt(cloak,ID,"bolt") and cloak.ev==m.casters[1].last_event and cloak.source==rival and cloak.ev.caster==m.wizard(1),"one hostile paid seed"):
		await Kit.close(self,m)
		return
	var notes: Dictionary = cloak.told
	if not t.check(await until(HZ,func():return notes.get("soft_wand")==w and hits.size()==1 and notes.has("tanned")),"one live impact reached the wand"):
		await Kit.close(self,m)
		return
	var hit: HitEvent = hits[0].h
	var part: VoxelPart = hits[0].part
	if not t.check(is_instance_valid(part) and part.fighter==me and hit.caster_id==rival.slot and hit.momentum()>0.0 and hit.get_meta(&"living_scale",0)==cloak.get_instance_id()
			and notes.tanned==part and cloak.wraps.has(part.get_instance_id()) and w.get_meta(&"ord_gem_owner",false)==cloak and cloak.soft_wand(me),"the hostile spell owns this wand through that body contact"):
		await Kit.close(self,m)
		return
	var patch: Dictionary = cloak.wraps[part.get_instance_id()]
	var original: Dictionary = patch.saved.duplicate(true)
	t.check(not patch.ally and patch.cell.is_empty() and patch.wand==w and not original.is_empty() and not notes.has("soft_plate"),"only the exposed wand was softened")
	await Kit.steps(self,20)
	var denied := await _paid_lens_hook(m,"while tanned")
	if t.check(is_instance_valid(denied) and is_instance_valid(cloak) and cloak.soft_wand(me)
			and w.has_meta(&"ord_gem_owner") and w.get_meta(&"ord_gem_owner")==cloak and denied.own.is_empty() and not denied.told.has("lens_wand")
			and not me.has_meta(&"ord_lens_wand") and w.material_count(["emerald"])==0,"the paid lens cannot overwrite the live leather"):
		var denied_id: int = denied.cast_id
		for i: int in original:
			t.check(w.alive[i] and w.vox[i][3]=="leather","the actual wand stayed tanned")
		pairs_of(m).alchemy_contact(w.global_position)
		t.check(notes.get("restored")==part and not w.has_meta(&"ord_gem_owner") and not me.has_meta(&"ord_leather_pin") and HandSocket.wand(me)==w,"alchemy released this wand")
		for i: int in original:
			t.check(w.vox[i][3]==original[i][0] and is_equal_approx(float(w._kg[i]),float(original[i][1])),"original wand material and mass restored before retry")
		await Kit.steps(self,24)
		var allowed := await _paid_lens_hook(m,"after alchemy")
		if t.check(is_instance_valid(allowed) and allowed.cast_id!=denied_id and allowed.told.get("lens_wand")==w and allowed.own.get("w")==w
				and w.get_meta(&"ord_gem_owner",false)==allowed and w.material_count(["emerald"])>0 and me.get_meta(&"ord_lens_wand",false)==allowed,"only a second paid hook can set the gem"):
			print("HIDE_LENS wand=",w.get_instance_id()," target=",me.get_instance_id()," sender=",rival.get_instance_id()," denied=",denied_id," granted=",allowed.cast_id," cells=",original.size())
			t.check(_bare_loadout(me) and _bare_loadout(rival) and HandSocket.wand(me)==w and hits.size()==1,"same bare duel and only one hostile hit")
	await Kit.close(self,m)
