extends "res://tests/aperture_kit.gd"
const ID := "felled_tree"
const ORDER := "lightning+size"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], ORDER + " endings")
	await forms_on_a_man([ID])


func test_all_endings_on_a_moving_toad() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_other_seat_and_real_ward() -> void:
	await from_the_other_seat([ID])
	await windy_ward(ID)


func test_coat_sender_identity_and_bystander() -> void:
	await windy_sleeve(ID)
	await windy_beast(ID, false)
	await windy_beast(ID, true)


func test_bot_opportunities() -> void:
	await aperture_bot(ORDER)
	await friendly_flue(ID, ORDER)


func test_real_moving_target() -> void:
	await moving_aperture(ID,ORDER)


func test_a_grown_limp_reaches_the_floor_but_a_small_one_crumples() -> void:
	for back in [false,true]:
		var m := await lab_match(BOOK[ID])
		await lane(m,6.7,5.0)
		var f := m.wizard(1).f
		var mass := Knockback.body_mass(f)
		var aim := f.torso.global_position
		var hits := gravity_hits(m,f,ORDER)
		var c := await small_cast(m,ID,aim) if back else await cast_pair(m,BOOK[ID],"bolt",aim)
		if windy_paid(c,ID,"bolt"):
			var marks: Dictionary = c.told
			if t.check(await until(HZ/3,func():return hits.size()==1),"electrical entry"):
				t.check(marks.has("limp") and marks.has("crumple" if back else "giant"),"distinct root controls")
				t.check(Knockback.body_mass(f)<mass if back else Knockback.body_mass(f)>mass,"actual change before landing")
				await Kit.steps(self,HZ)
				t.eq(marks.has("landed_mass"),not back,"only the large body can hit the floor")
				t.check(is_equal_approx(Knockback.body_mass(f),mass) and not f.has_meta(&"measure_owner"),"mass released")
		await Kit.close(self,m)


func test_undo_size_before_he_lands() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.43,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ/4,func():return notes.has("giant")),"the crash has a warning"):
			pairs_of(m).touch("size","bolt",f.torso.global_position)
			await Kit.steps(self,HZ)
			t.check(not notes.has("landed_mass") and not notes.has("bystander") and not f.has_meta(&"measure_owner"),"the follow-up was cancelled")
	await Kit.close(self,m)


func test_late_cover_clips_the_painted_crash_even_after_a_sideways_shove() -> void:
	var m := await lab_match(BOOK[ID],{"foe":"still"})
	await lane(m,6.7,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if not windy_paid(c,ID,"bolt") or not t.check(await until(HZ/3,func(): return c.changes.has(f.get_instance_id())),"a paid root"):
		await Kit.close(self,m)
		return
	var q: Dictionary = c.changes[f.get_instance_id()]
	if not t.check(hits.size() == 1 and not q.done and q.has("floor_at") and float(q.span) > 1.4,"unobstructed warning"):
		await Kit.close(self,m)
		return
	var floor_at: Vector3 = q.floor_at
	var axis: Vector3 = q.axis
	var length: float = q.span
	var side := axis.cross(UP)
	var cover := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var slab := BoxShape3D.new()
	slab.size = Vector3(2.0,1.35,0.12)
	shape.shape = slab
	cover.add_child(shape)
	cover.collision_layer = VoxelPart.LAYER_WORLD
	m.court.add_child(cover)
	cover.global_position = floor_at + UP * 0.68 + axis * (length * 0.69)
	cover.look_at(cover.global_position + axis,UP)
	# Move the ragdoll alone, keeping the accepted hit and its state.
	f.teleport(q.origin + side * 0.94)
	await Kit.steps(self,4)
	var shortened: float = q.span
	t.check(not q.done and absf(shortened-(length * 0.69 - 0.06)) < 0.04,"actual wall shortened the warning")
	var mid := floor_at + axis * shortened * 0.5
	t.check(pairs_of(m).hazard(mid + side * 0.35).is_equal_approx(mid),"the tactical reader sees the same active strip")
	t.check(not pairs_of(m).hazard(mid + side * 0.78).is_finite() and not pairs_of(m).hazard(floor_at + axis * length).is_finite(),"outside the strip and beyond cover remain safe")
	var cubes := []
	c.details(cubes)
	var spine := cubes.filter(func(v): return is_equal_approx(float(v[1]),0.127))
	var edges := cubes.filter(func(v): return is_equal_approx(float(v[1]),0.078))
	var start := floor_at + UP * 0.08
	t.check(spine.size() == 7 and start.is_equal_approx(spine[0][0]) and (start + axis * shortened).is_equal_approx(spine[-1][0]),"actual painted strip spans the promised endpoints")
	t.check(edges.size() == 14 and (start - side * 0.61).is_equal_approx(edges[0][0]) and (start + side * 0.61).is_equal_approx(edges[1][0]),"both lateral boundaries are visible")
	cover.queue_free()
	var notes: Dictionary = c.told
	var arcs: Array = c.arcs
	if t.check(await until(HZ,func(): return notes.has("landed_mass")),"the offset enemy toppled"):
		var slam := arcs.filter(func(a): return a.link and is_equal_approx(float(a.k),1.36))
		var base := floor_at + UP * 0.45
		t.check(slam.size() == 1 and base.is_equal_approx(slam[0].a) and (base + axis * shortened).is_equal_approx(slam[0].b),"the real sweep stayed where it was drawn even after the wall was removed")
	await Kit.close(self,m)


func test_fall_hits_a_second_toad_only_for_an_open_attack() -> void:
	for form: String in ["bolt","imbue"]:
		var d := await room("alchemy_toad")
		var root: Creature = d.active[0]
		var c := await coat_in_room(d,root,BOOK[ID]) if form == "imbue" else await cast_at(d,root,BOOK[ID])
		if not windy_paid(c,ID,form):
			await shut(d)
			continue
		var notes: Dictionary = c.told
		var struck: Dictionary = c.struck
		var root_id := root.get_instance_id()
		var trial: int = c.trial_id
		if form == "imbue":
			var me := d.wizard.f
			me.teleport(root.pos().slide(UP) + root.brain.gaze_axis().slide(UP).normalized() * 1.41,true)
			await Kit.steps(self,3)
			me.untouchable = false
			d.strike(root,"earth",0.4)
			d.yard.hits.drain()
		if not t.check(await until(HZ,func(): return notes.get("giant") == root_id),form + " real first receiver acquired the size lease"):
			await shut(d)
			continue
		var q: Dictionary = c.changes[root_id]
		t.check(root.last_spell_id == trial and q.done == (form == "imbue"),form + " only the open attack warns about a second collision")
		if form == "imbue":
			t.check(notes.get("returned") == root_id,"the mantle reached its actual attacker")
		# Join after the first branch has resolved. Test the delayed body
		# collision, not an electrical link or an accidental extra strike.
		await Kit.steps(self,4)
		var point: Vector3 = q.origin + q.axis * (float(q.span) * 0.84)
		var passer := d.spawn("alchemy_toad",point)
		if not t.check(is_instance_valid(passer) and passer != root and passer.alive,"second body in the landing lane"):
			await shut(d)
			continue
		passer.stagger = 1.0
		var passer_id := passer.get_instance_id()
		var before: int = passer.visual.cell_count()
		var replies := []
		d.impact_landed.connect(func(h: HitEvent, body: Creature, part: VoxelPart, result: Dictionary, serial: int):
			if body == passer and serial == trial and is_instance_valid(part) and not result.is_empty():
				replies.append(h.school))
		await Kit.steps(self,HZ * 2 / 3)
		if form == "bolt":
			t.check(replies == ["earth"] and notes.get("bystander") == passer_id and struck.has(passer_id),"one physical crash on the second creature, no new lightning link")
			t.check(passer.last_spell_id == trial and passer.visual.cell_count() < before,"cells lost to the same paid delivery")
		else:
			t.check(replies.is_empty() and not notes.has("landed_mass") and not struck.has(passer_id) and not notes.has("bystander"),"the mantle never hits another body after its reply")
			t.check(passer.visual.cell_count() == before,"the bystander kept its actual cells")
		await shut(d)
