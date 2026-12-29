extends "res://tests/dark_floor_kit.gd"
const ID := "deathmark"
const ORDER := "beasts+necromancy"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt","burst","beam","wall","nova","rune","raise","imbue"], ORDER+" endings")
	await forms_on_a_man([ID])


func test_all_endings_on_a_moving_toad() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_other_seat_and_real_ward() -> void:
	await from_the_other_seat([ID])
	await windy_ward(ID)


func test_coat_sender_identity_and_bystander() -> void:
	await _wind_cloth(ID,false,true)
	await _wind_cloth(ID,true,true)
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
		t.eq(offer.call(),"bolt","far choice")
		foe.ward = true
		t.eq(offer.call(),"","no shot into a live Ward")
		foe.ward = false
		foe.pos = me.pos+Vector3.LEFT*5.0
		t.eq(offer.call(),"beam","planted target")
		foe.vel = Vector3.RIGHT*4.1
		t.eq(offer.call(),"rune","moving lane")
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"nova","close rush")
		foe.ward = true
		t.eq(offer.call(),"","no close response into Ward")
	await Kit.close(self,m)


func test_paid_beast_specific_contact() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var id := a.get_instance_id()
	var c := await cast_at(d,a,BOOK[ID],"bolt")
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.has("marked") and notes.get("pressure",-1)==id),"a real bitten surface paid for the mark"):
			t.check(notes.marked.fighter==a and notes.bite==notes.marked,"the marked part belongs to the toad")
	await shut(d)


func test_psychic_releases_the_runner_before_impact() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.26,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.pets.size()==1,"one destructive runner"):
		var body: CharacterBody3D = c.pets[0]
		var notes: Dictionary = c.told
		pairs_of(m).touch("psychic","bolt",body.global_position+UP*0.17)
		t.check(c.pets.is_empty() and not body.has_meta(&"raised_by"),"summon cap released")
		await Kit.steps(self,HZ)
		t.check(notes.has("scared") and not notes.has("marked") and not notes.has("pressure"),"no bite or claim after a scare")
	await Kit.close(self,m)


func test_life_removes_the_paid_mark_without_severing() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.82,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.has("marked")),"a paid bite wounded the rival"):
			var p: VoxelPart = notes.marked
			t.check(p==notes.bite and p.fighter==f and not p.severed and c.crawling.is_empty(),"no premature summon")
			pairs_of(m).touch("life","bolt",p.global_position)
			t.check(notes.has("cleansed") and c.marks.is_empty() and not notes.has("risen"),"Life cleanses the bitten limb")
	await Kit.close(self,m)


func _detach(p: VoxelPart,at: Vector3) -> void:
	var keep := PackedInt32Array()
	for i: int in p.alive.size():
		if p.alive[i]:
			keep.append(i)
	p.fighter.sever(p,{"removed":[],"severed":[]},keep,true)
	p.freeze = false
	p.global_position = at+UP*0.25
	p.linear_velocity = Vector3.ZERO


func test_mark_waits_for_a_free_slot_and_only_raises_its_own_limb() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.8,5.0)
	var me := m.wizard(0).f
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	var blockers := []
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.has("marked")),"cut confirmed"):
			var p: VoxelPart = notes.marked
			if t.check(p!=f.torso and p!=f.head and p.fighter==f,"a low bite found the original limb"):
				var spot := foot_of(f)
				for i: int in Tuning.i("duel.max_summons"):
					var slot := Node.new()
					slot.set_meta(&"raised_by",me.get_instance_id())
					m.court.add_child(slot)
					blockers.append(slot)
				_detach(p,spot+Vector3.BACK*1.86)
				if t.check(await until(HZ/2,func():return notes.has("waiting")),"saturated cap delays the rise"):
					t.check(not p.has_meta(&"ossuary_spent") and c.crawling.is_empty(),"no slot means no consumption")
					blockers[0].remove_meta(&"raised_by")
					if t.check(await until(HZ,func():return notes.has("risen")),"the free slot commissions the real limb"):
						t.check(notes.risen==p and p.has_meta(&"ossuary_spent") and c.crawling.size()==1,"no substitute stock")
						pairs_of(m).touch("life","bolt",p.global_position)
						t.check(notes.has("still") and c.crawling.is_empty(),"Life stops the limb")
	for slot: Node in blockers:
		slot.queue_free()
	await Kit.close(self,m)


func _close_sender(m: DuelMatch,c: Node,me: Fighter,f: Fighter) -> void:
	# The two stances drift apart during a paid draw. Settle the attacker
	# before the hit, then let the actual runner find and bite the arm.
	f.teleport(foot_of(me)+Vector3.RIGHT*1.43,true)
	await Kit.steps(self,9)
	_wind_gap(c,me,f,true,ID)
	var gap: float = c.flat_gap(f,me.torso.global_position)
	t.check(gap<=float(c.cfg.reach_m) and c.quarry(null,f) and not c.told.has("returned"),
		"the live sender is inside the measured sleeve before the blow")
	print("DEATHMARK_ARM gap=",gap," reach=",c.cfg.reach_m," sender=",f.get_instance_id()," runner=",c.pets.size())


func test_real_imbue_cut_on_the_grabbing_arm_returns_to_the_ankle() -> void:
	var m := await lab_match(BOOK[ID],{"foe":"still"})
	await lane(m,1.62,5.0)
	var me := m.wizard(0).f
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"imbue",f.torso.global_position,0.16)
	if windy_paid(c,ID,"imbue"):
		await _close_sender(m,c,me,f)
		var notes: Dictionary = c.told
		var h := HitEvent.new()
		h.caster_id = f.slot
		h.school = "earth"
		h.kind = "blunt"
		h.velocity = Vector3.LEFT*9.0
		h.mass_kg = 1.0
		HitQueue.current.push(h,me,me.torso,9.0,me.torso.global_position+Vector3.RIGHT*0.1,83,Vector3.LEFT)
		m.court.hits.drain()
		if t.check(await until(HZ,func():return notes.has("marked")),"the actual sender paid for the counter"):
			var p: VoxelPart = notes.marked
			if t.check(p.fighter==f and p.part_name in ["handR","handL","forearmL","forearmR"],"the counter reached the attacker's arm"):
				var foot: VoxelPart = c.leg(f)
				_detach(p,foot.global_position+Vector3.BACK*0.31-UP*0.25)
				if t.check(await until(HZ,func():return notes.has("ankle")),"only the marked hand can close on the original owner"):
					t.check(notes.ankle.fighter==f and c.crawling.size()==1 and not RuneTrap.claim_control(f,0.1),"an actual grip owns the control window")
					pairs_of(m).touch("life","bolt",p.global_position)
					t.check(c.crawling.is_empty(),"Life releases the grasp")
	await Kit.close(self,m)


func test_kicking_the_actual_gripping_arm_away_breaks_its_slow() -> void:
	var m := await lab_match(BOOK[ID],{"foe":"still"})
	await lane(m,1.62,5.0)
	var me := m.wizard(0).f
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"imbue",f.torso.global_position,0.16)
	if windy_paid(c,ID,"imbue"):
		await _close_sender(m,c,me,f)
		var notes: Dictionary = c.told
		var h := HitEvent.new()
		h.caster_id = f.slot
		h.school = "earth"
		h.kind = "blunt"
		h.velocity = Vector3.LEFT*9.0
		h.mass_kg = 1.0
		HitQueue.current.push(h,me,me.torso,9.0,me.torso.global_position+Vector3.RIGHT*0.1,113,Vector3.LEFT)
		m.court.hits.drain()
		if t.check(await until(HZ,func():return notes.has("marked")),"a paid coat caught the attacker"):
			var p: VoxelPart = notes.marked
			var foot: VoxelPart = c.leg(f)
			_detach(p,foot.global_position+Vector3.BACK*0.31-UP*0.25)
			if t.check(await until(HZ,func():return notes.has("ankle")),"the severed grip actually took hold"):
				var arm: Node = c.crawling[0]
				var bond: Node3D = arm.line
				t.check(not bond.done and arm.ankle==notes.ankle,"the slow owns a specific physical foot")
				p.global_position += Vector3.BACK*(float(c.cfg.tear_m)+1.0)
				arm.step(1.0/HZ)
				t.check(bond.done and arm.done and not arm.has_meta(&"raised_by"),"the limb cannot slow its owner from across the room")
				t.check(p.has_meta(&"ossuary_spent"),"losing the hold never recycles the severed arm")
	await Kit.close(self,m)
