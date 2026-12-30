extends "res://tests/conductor_kit.gd"
const ID := "magnet_root"
const ORDER := "life+metal"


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


func _patients() -> DuelMatch:
	# The patient's own slug, and allied shards, cannot lodge. Keep the
	# two trained opponents clear of the lane, using seat 2 as the donor.
	var m := await conductors(ID)
	if m!=null:
		m.wizard(2).f.teleport(Vector3(-3.56,0,-3.71),true)
		m.wizard(3).f.teleport(Vector3(3.56,0,-3.71),true)
		t.check(SpellHits.teammate(0,m.wizard(1).f) and not SpellHits.teammate(2,m.wizard(1).f),"two teammates and a genuine opposing piece owner")
	return m


func _pin(m: DuelMatch,p: VoxelPart) -> SolidPieces.Piece:
	for axis: Vector3 in [Vector3.FORWARD,Vector3.BACK,Vector3.RIGHT,Vector3.LEFT]:
		var a := p.to_global(p.half_ext*axis*0.92)
		var pin := m.court.solid.embed_spent({"mat":"metal_needle","school":"metal","form":"bolt","size_m":0.093,"mass_kg":0.1,
			"kind":"blunt","caster":m.wizard(2 if p.fighter==m.wizard(1).f else 1).f},p,a,-(p.global_basis*axis).normalized())
		if pin!=null:
			pin.out_at = INF
			return pin
	return null


func _remove(ally: bool) -> void:
	var m := await _patients() if ally else await lab_match(BOOK[ID],{"foe":"still"})
	if m==null:
		return
	await lane(m,6.34,5.0)
	var f := m.wizard(1 if ally else 0).f
	var start: int = m.casters[0].events.size()
	var c := await cast_pair(m,BOOK[ID],"bolt" if ally else "imbue",m.wizard(1).f.torso.global_position,0.23 if ally else 0.16,1)
	var receipts: Array = m.casters[0].events.slice(start).filter(func(ev: CastEvent):return ev.mana_before>ev.mana_after or ev.blood_debt>0.0)
	if windy_paid(c,ID,"bolt" if ally else "imbue") and t.check(receipts.size()==1 and receipts[0]==c.ev,"one paid release from this hand"):
		var notes: Dictionary = c.told
		var pin := _pin(m,f.torso)
		if t.check(pin!=null and pin.state==SolidPieces.LODGED and pin.part==f.torso and pin.caster==m.wizard(2 if ally else 1).f,"a real piece lies under the skin"):
			f.torso.bleed = 2.63
			f.head.bleed = 1.62
			if t.check(await until(HZ,func():return notes.has("freed")),"the vine finds the metal"):
				t.check(f.torso.bleed==0.0 and f.head.bleed>0.0,"only the freed part is stitched")
				t.check(pin.state!=SolidPieces.LODGED and pin.part==null,"the physical slug comes out")
	await Kit.close(self,m)


func test_pull_one_real_slug_from_an_ally() -> void:
	await _remove(true)


func test_a_coat_removes_a_new_fragment() -> void:
	await _remove(false)


func _tug(case_: String) -> void:
	var m := await duel()
	await lane(m,6.17,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces(["lorica","manica","greaves"])
	await Kit.steps(self,4)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("tow")),"drag actually applies a finite impulse"):
			var q: Dictionary = c.pulls[f.get_instance_id()]
			var a: Vector3 = q.a+Vector3.UP*0.21
			var axis: Vector3 = notes.tow
			t.check(axis.dot((a-f.torso.global_position).normalized())>0.19 and q.gear.size()>=1,"draws worn gear toward its own stem")
			t.check(float(q.left)<float(c.cfg.max_dv),"one shared budget")
			if case_=="cut":
				c.blade(a-Vector3.RIGHT,a+Vector3.RIGHT,0.13)
			elif case_=="burnt":
				c.flame(a,0.29)
			elif case_=="grounded":
				c.spark(a,0.28)
			else:
				await Kit.steps(self,HZ*2)
			t.check(notes.has(case_) and hits.size()==1,"distinct release, one impact")
			if is_instance_valid(c):
				t.check(c.pulls.is_empty(),"no stale tether")
	await Kit.close(self,m)


func test_drag_is_bounded_in_time_and_velocity() -> void:
	await _tug("released")


func test_a_blade_frees_the_limb() -> void:
	await _tug("cut")


func test_fire_opens_the_tether() -> void:
	await _tug("burnt")


func test_a_spark_discharges_it() -> void:
	await _tug("grounded")


func test_healthy_crossing_leaves_a_real_rune_for_a_later_patient() -> void:
	var m := await _patients()
	if m==null:
		return
	await lane(m,5.0,5.0)
	var f := m.wizard(1).f
	var me := m.wizard(0).f
	var foot := f.torso.global_position
	foot.y = 0.0
	f.teleport(foot+Vector3(0,0,-4.4),true)
	var c := await cast_pair(m,BOOK[ID],"rune",foot)
	if windy_paid(c,ID,"rune") and t.check(not c.trap.is_empty(),ID+" paid live rune"):
		var notes: Dictionary = c.told
		var hits := gravity_hits(m,f,ORDER)
		await Kit.steps(self,HZ)
		f.teleport(foot,true)
		aim_at(m,me.head.global_position,1)
		await Kit.steps(self,HZ/3)
		var waiting: bool = is_instance_valid(c) and not c.trap.is_empty()
		if t.check(waiting and not notes.has("sprung") and c.struck.is_empty(),ID+" no healthy receipt"):
			t.check(not f.in_air() and c.flat_gap(f,c.trap.at)<=float(c.trap.r),ID+" teammate inside")
			var pin := _pin(m,f.torso)
			if t.check(pin!=null and pin.state==SolidPieces.LODGED and pin.part==f.torso and pin.caster==m.wizard(2).f,"real slug under skin"):
				t.check(await until(HZ,func():return notes.has("freed")),"same rune extracts it")
				t.check(pin.state!=SolidPieces.LODGED and pin.part==null,"slug physically released")
			t.check(notes.get("sprung")==f and hits.is_empty(),ID+" same patient and no injury")
	await Kit.close(self,m)


func _shed_gear(worn: bool) -> void:
	var m := await duel()
	await lane(m,6.17,5.0)
	var f := m.wizard(1).f
	for side: String in ["L","R"]:
		f.fixed_hand[side] = false
		f.release(side)
	f.set_armor_pieces(["lorica"] if worn else [])
	await Kit.steps(self,4)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		t.check(not is_instance_valid(f.weapons.L) and not is_instance_valid(f.weapons.R),"both hands empty")
		if worn:
			if t.check(await until(HZ,func():return notes.has("tow")),"the worn plate is drawn"):
				var q: Dictionary = c.pulls[f.get_instance_id()]
				var left := float(q.left)
				t.check(q.links.size()==1 and q.links[0].has("armor"),"only the worn armour")
				f.set_armor_pieces([])
				f.set_armor_pieces(["lorica"])
				t.check(await until(HZ/3,func():return notes.has("escaped")),"fresh armour at the same spot is not the original")
				t.check(q.gear.is_empty() and is_equal_approx(left,q.left),"no stale movement debit")
		else:
			if t.check(await until(HZ,func():return notes.has("stitched")),"bare feet catch at their current spot"):
				t.check(not notes.has("tow") and not notes.has("root") and c.pulls.is_empty(),"no magnetic pull on skin")
				var tie: Node = c.bare_ties.front()
				await Kit.steps(self,4)
				t.check(is_instance_valid(tie) and not tie.done and tie.f==f,"the physical grip survives several solver steps")
				var stem: Vector3 = tie.anchor+Vector3.UP*0.19
				c.blade(stem-Vector3.RIGHT,stem+Vector3.RIGHT,0.13)
				t.check(tie.done and notes.has("cut"),"cut the grip at the real shoe")
		await Kit.steps(self,3)
		t.check(hits.size()==1,"one paid impact in either loadout")
	await Kit.close(self,m)


func test_no_transfer_to_a_replacement_plate() -> void:
	await _shed_gear(true)


func test_bare_feet_can_be_held_but_not_towed() -> void:
	await _shed_gear(false)
