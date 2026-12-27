extends "res://tests/winter_bind_kit.gd"
const ID := "frost_cocoon"


func test_all_eight_forms() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "ice+life endings")
	await forms_on_a_man([ID])


func test_moving_creatures_and_real_attack() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var me := d.wizard.f
	var c := await coat_in_room(d, a, BOOK[ID])
	if winter_paid(c, ID, "imbue"):
		var marks: Dictionary = c.told
		var delivered := []
		d.yard.hits.landed.connect(func(h: HitEvent, f: Fighter, _p: VoxelPart, _r: Dictionary) -> void:
			if f == me and h.school == "earth":
				delivered.append(h.caster_id))
		me.untouchable = false
		d.strike(a, "earth", 0.4)
		d.yard.hits.drain()
		t.check(marks.get("caught") == 1 and marks.has("shed") and not me.has_meta(&"frost_cocoon"), "the real creature breaks the coat")
		t.check(delivered.is_empty() and c.struck.is_empty(), "no strike leaks through and no attack is invented")
		d.strike(a, "earth", 0.4)
		d.yard.hits.drain()
		t.check(delivered.size() == 1, "the second hit really lands")
	await shut(d)


func test_rival_and_ward_and_fire() -> void:
	await from_the_other_seat([ID])
	await winter_ward(ID)
	await winter_burn(ID)


func test_offer_a_shard_during_a_drawing() -> void:
	await winter_bot("ice+life", false)


func test_friendly_rescue_pauses_wounds_and_then_releases_controls() -> void:
	var m := await duel()
	await lane(m, 6.7, 5.0)
	var f := m.wizard(1).f
	winter_friend(f)
	var ci: CasterInput = m.inputs[1]
	var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
	if winter_paid(c, ID, "bolt"):
		var marks: Dictionary = c.told
		var struck_: Dictionary = c.struck
		f.torso.bleed = 1.6
		Fire.add_spot(f.torso, "fire", 2.0, f.torso.global_position)
		if t.check(await until(HZ, func(): return marks.has("wrapped")), "a moving shard catches an ally"):
			var old := f.blood
			var cut := f.torso.bleed
			t.check(cut > 0.0 and not Fire.is_burning(f) and struck_.is_empty() and not marks.has("paid_off"), "extinguished without a stab or a free stitch")
			m.wizard(1).move_world = Vector3.RIGHT
			var inp := m.wizard(1).drive_input()
			t.check(inp.mx == 0.0 and inp.mz == 0.0 and not m.wizard(1).jump(), "no step or jump in the shell")
			ci.press(ci.wand_hand())
			t.check(not ci.drawing and not ci.can_begin(ci.wand_hand()), "no drawing inside")
			ci.unpress(ci.wand_hand())
			await Kit.steps(self, 19)
			t.check(f.blood == old and f.torso.bleed == cut, "wound clock is actually suspended")
			if t.check(await until(2 * HZ, func(): return not f.has_meta(&"frost_cocoon")), "opens by itself"):
				await Kit.steps(self, 15)
				t.check(f.blood < old and not f.torso.has_meta(&"cocoon_dry"), "wound resumes without replacing the limb or blood")
				t.check(ci.can_begin(ci.wand_hand()) and not RuneTrap.takes(f).has("step"), "movement and casting return")
				ci.press(ci.wand_hand())
				t.check(ci.drawing, "the actual pen starts again")
				ci.cancel("button")
				ci.unpress(ci.wand_hand())
	await Kit.close(self, m)


func test_imbued_husk_catches_one_real_flying_stone() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m, 4.8, 5.0)
	var f := m.wizard(0).f
	var c := await cast_pair(m, BOOK[ID], "imbue", f.torso.global_position, 0.16)
	if winter_paid(c, ID, "imbue"):
		var events: Dictionary = c.told
		var p := stone_at(m, f.torso.global_position)
		if t.check(is_instance_valid(p) and p.in_flight(), "ordinary rival stone in flight"):
			t.check(await until(HZ, func(): return events.has("cracked")), "a direct contact opens it early")
			t.check(p.outcome == "cocoon" and not p.in_flight() and events.has("shed"), "the shield consumed the real projectile")
			t.check(not f.has_meta(&"frost_cocoon") and not f.torso.has_meta(&"cocoon_dry"), "no lingering protection")
	await Kit.close(self, m)


func test_beam_two_layers_and_one_charge_per_blast() -> void:
	var m := await duel()
	await lane(m, 5.9, 5.0)
	var f := m.wizard(1).f
	winter_friend(f)
	var c := await cast_pair(m, BOOK[ID], "beam", f.torso.global_position)
	if winter_paid(c, ID, "beam"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.has("wrapped")), "the lash wraps a teammate"):
			m.court.caster.unpress(m.court.caster.wand_hand())
			var blast := HitEvent.new()
			blast.point = f.torso.global_position
			blast.kind = "blunt"
			blast.school = "earth"
			blast.radius_m = 1.7
			blast.velocity = Vector3.RIGHT * 11.0
			blast.mass_kg = 1.4
			t.check(SpellHits.area(blast, f).size() > 1, "several limbs in the test blast")
			t.check(HitQueue.current.push_area(blast, f) == 0 and marks.get("caught") == 1 and f.has_meta(&"frost_cocoon"), "the entire blast cost one of two layers")
			winter_hit(f, f.torso, 4.5)
			t.check(marks.get("caught") == 2 and marks.has("cracked") and not f.has_meta(&"frost_cocoon"), "a distinct second hit opens it")
	m.court.caster.unpress(m.court.caster.wand_hand())
	await Kit.close(self, m)


func test_pod_stands_in_a_real_projectile_lane() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m, 8.4, 5.0)
	var f := m.wizard(0).f
	var spot := foot_of(f).lerp(foot_of(m.wizard(1).f), 0.5)
	var c := await cast_pair(m, BOOK[ID], "raise", spot)
	if winter_paid(c, ID, "raise"):
		var events: Dictionary = c.told
		if t.check(await until(HZ, func(): return events.has("cover")), "a clear patch has real cover"):
			var p := stone_at(m, f.torso.global_position)
			if t.check(p != null and p.in_flight(), "an ordinary live stone"):
				t.check(await until(HZ, func(): return events.has("blocked_shot")), "the incoming stone hits the pod")
			t.check(not events.has("wrapped"), "the stand-alone pod never healed or enclosed the wizard")
	await Kit.close(self, m)


func test_both_shins_need_an_actual_blunt_hit() -> void:
	var m := await duel()
	await lane(m, 6.4, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
	if winter_paid(c, ID, "bolt"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.has("bound")), "the shard binds a real opponent"):
			var q: Dictionary = c.knots[f.get_instance_id()]
			t.check(q.limbs.size() == 2 and marks.has("pierced") and not f.has_meta(&"frost_cocoon"), "a stab and two legs, never a friendly shell")
			winter_hit(f, q.p, 1.0)
			t.check(not marks.has("snapped"), "a light tap does not snap the frozen braid")
			winter_hit(f, q.p, 6.4)
			t.check(marks.has("snapped") and c.knots.is_empty(), "a qualifying shin hit frees both legs")
	await Kit.close(self, m)


func test_a_shard_cannot_wrap_an_ally_through_thin_stone() -> void:
	var m := await duel()
	await lane(m, 7.5, 5.0)
	var f := m.wizard(1).f
	winter_friend(f)
	var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
	if winter_paid(c, ID, "bolt") and t.check(not c.thrown.is_empty(), "a paid moving shard"):
		var p: SolidPieces.Piece = c.thrown[0]
		var marks: Dictionary = c.told
		var block := StaticBody3D.new()
		block.collision_layer = VoxelPart.LAYER_WORLD
		block.collision_mask = 0
		var box := BoxShape3D.new()
		box.size = Vector3(0.065, 4.0, 4.0)
		var shape := CollisionShape3D.new()
		shape.shape = box
		block.add_child(shape)
		m.court.add_child(block)
		var eye := f.torso.global_position
		block.global_position = eye + eye.direction_to(p.pos).slide(UP).normalized() * 0.54
		await Kit.steps(self, 3)
		t.check(p.in_flight() and not c.sees(p.pos, eye), "stone lies between the moving shard and ally")
		t.check(await until(HZ, func(): return marks.has("splinters")), "the shard hit the wall")
		t.check(not marks.has("wrapped") and not f.has_meta(&"frost_cocoon") and not marks.has("paid_off"), "the ally retained control")
		block.queue_free()
	await Kit.close(self, m)
