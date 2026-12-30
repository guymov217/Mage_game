extends "res://tests/dark_floor_kit.gd"
const ID := "emerald_lens"
const ORDER := "arcane+alchemy"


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
		t.eq(offer.call(),"rune","ground crossing")
		foe.airborne = true
		t.eq(offer.call(),"","no low crossing under a jumper")
		foe.airborne = false
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"burst","close rush")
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


func _next_blow(m: DuelMatch,f: Fighter,p: VoxelPart,a: Vector3,kind := "blunt") -> HitEvent:
	var h := HitEvent.new()
	h.school = "earth"
	h.kind = kind
	h.caster_id = 0
	h.point = a
	h.velocity = a.direction_to(p.global_position)*7.1
	if h.velocity.is_zero_approx():
		h.velocity = Vector3.RIGHT*7.1
	h.mass_kg = 1.0
	h.can_sever = false
	h.set_meta(&"bone_safe",true)
	m.court.hits.push(h,f,p,h.momentum(),a,1823,h.velocity.normalized())
	m.court.hits.drain()
	return h


func test_only_a_blunt_contact_on_the_near_face_spends_one_lens() -> void:
	var m := await duel()
	await lane(m,6.08,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces([])
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("lens") and not hits.is_empty()),"one force impact and a live green point"):
			var q: Dictionary = c.lenses[f.get_instance_id()]
			var p: VoxelPart = q.p
			var other: VoxelPart = f.arm.R.fore if p!=f.arm.R.fore else f.arm.L.fore
			_next_blow(m,f,other,other.global_position)
			t.check(not q.spent and not notes.has("focused"),"a separate limb is not the same weak point")
			var hit := _next_blow(m,f,p,p.to_global(q.lp))
			t.check(notes.get("focused")==p and q.spent and hit.get_meta(&"ord_emerald_plug",0)==p.get_instance_id(),"the existing strike owns a single focused plug")
			var later := _next_blow(m,f,p,p.to_global(q.lp),"push")
			t.check(not later.has_meta(&"ord_emerald_plug") and hits.size()==1,"the plain green remnant never focuses again")
	await Kit.close(self,m)


func test_lens_grows_under_the_same_held_beam_and_reverse_alchemy_removes_it() -> void:
	var m := await duel()
	await lane(m,6.23,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces([])
	var c := await cast_pair(m,BOOK[ID],"beam",f.torso.global_position)
	if windy_paid(c,ID,"beam"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ/2,func():return notes.has("wide")),"the held beam widened one point"):
			var q: Dictionary = c.lenses[f.get_instance_id()]
			var at: Vector3 = q.p.to_global(q.lp)
			t.check(float(q.grow)>0.0 and c.lenses.size()==1,"no additional charges")
			pairs_of(m).alchemy_contact(at)
			t.check(notes.has("undone") and not q.p.has_meta(&"ord_lens"),"the reverse reached the point")
			t.check(not _next_blow(m,f,q.p,at).has_meta(&"ord_emerald_plug"),"the next hit is ordinary")
		m.court.caster.unpress(m.court.caster.wand_hand())
	await Kit.close(self,m)


func test_an_ordinary_physical_bump_can_safely_spend_the_setup() -> void:
	var m := await duel()
	await lane(m,5.63,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces([])
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("lens")),"a paid focus point"):
			var q: Dictionary = c.lenses[f.get_instance_id()]
			var at: Vector3 = q.p.to_global(q.lp)
			f.apply_hit(q.p,{"type":"blunt","impulse":1.28,"hardness":0.44,"point":at,"dir":Vector3.RIGHT,"nosever":true,"bone_safe":true})
			t.check(notes.has("spent_on_bump") and not _next_blow(m,f,q.p,at).has_meta(&"ord_emerald_plug"),"a light collision discharged it before the heavy blow")
	await Kit.close(self,m)


func test_imbue_applies_to_this_wand_and_one_real_following_cast_only() -> void:
	# The desk opens one pair. Three glyphs leave only the first school.
	var m := await lab_match(BOOK[ID],{"foe":"still"})
	var desk: Node = null
	for child: Node in m.court.get_children():
		if child.get_script()==Picker:
			desk = child
			break
	if not t.check(is_instance_valid(desk) and m.casters[0].symbols==BOOK[ID] and "imbue" in m.casters[0].forms_allowed,"a real lab pair enables the Emerald Lens hook"):
		await Kit.close(self,m)
		return
	await lane(m,6.51,5.0)
	var me := m.wizard(0).f
	var f := m.wizard(1).f
	var first: int = m.casters[0].events.size()
	var c := await cast_pair(m,BOOK[ID],"imbue",me.torso.global_position,0.16)
	if windy_paid(c,ID,"imbue"):
		t.check(m.casters[0].events.size()==first+1 and c.ev==m.casters[0].last_event,"one initial paid hook")
		var notes: Dictionary = c.told
		if t.check(notes.has("lens_wand"),"the physical caster's wand received a lens"):
			var w: Weapon = notes.lens_wand
			t.check(w.material_count(["emerald"])>0 and me.has_meta(&"ord_lens_wand"),"material cells changed on this wand")
			# Change the live desk's second school, as when closing F2 in
			# the lab. Preserve the caster, the wand and the paid enchantment.
			desk._choices = BOOK["force_press"].duplicate()
			desk._apply()
			t.check(m.casters[0].symbols==BOOK["force_press"] and "bolt" in m.casters[0].forms_allowed and c.own.w==w and not c.own.spent,"same live wand and one unspent gem after changing the pair")
			var b := await cast_pair(m,BOOK["force_press"],"bolt",f.torso.global_position)
			if windy_paid(b,"force_press","bolt"):
				t.check(m.casters[0].events.size()==first+2 and b.ev==m.casters[0].last_event and b.ev.caster==c.ev.caster,"one follow-up paid by the same wizard")
				var report: Dictionary = b.told
				t.check(await until(HZ,func():return notes.has("wand_spent") and report.has("focus_dv")),"the paid force strike used the owner's bright core")
				t.check(float(report.get("focus_dv",INF))<=Tuning.f("combo.max_push") and not f.has_meta(&"ord_lens"),"the original cap is retained and no phantom lens follows")
			c.retire()
			t.check(not w.has_meta(&"ord_gem_owner") and not me.has_meta(&"ord_lens_wand"),"interruption releases wand ownership")
	await Kit.close(self,m)


func _rejected_gem(tag: String,order: String,guard: String) -> void:
	var m := await duel()
	await lane(m,6.52,5.0)
	var f := m.wizard(1).f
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
		t.check(notes.has("pressure") and not notes.has("lens") and not notes.has("sealed"),tag+" no lens or seal on a rejected body contact")
		if is_instance_valid(evidence.get("part")):
			var body: VoxelPart = evidence.part
			t.check(not body.has_meta(&"ord_lens") and not body.has_meta(&"transmute_locked"),tag+" the struck part remains unclaimed")
	await Kit.close(self,m)


func test_armor_lens_waits_for_an_accepted_blow() -> void:
	await _rejected_gem("emerald_lens","arcane+alchemy","shield")


func test_no_late_seal_after_a_stone_rejection() -> void:
	await _rejected_gem("gem_seal","alchemy+arcane","stone")
