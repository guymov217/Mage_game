extends "res://tests/pair_contact_kit.gd"
const ORDER := "cleansing"


func test_all_eight_forms() -> void:
	t.eq(Pairs.forms_of(BOOK[ORDER]), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], ORDER + " endings")
	await forms_on_a_man([ORDER])


func test_moving_creature_and_dedicated_coat() -> void:
	await forms_on_a_beast([ORDER])
	await beast_bolt_and_coat(ORDER)
	await story_contact(ORDER)
	await story_contact(ORDER, true)


func contact_effect(_id: String, marks: Dictionary, _cast: Node) -> void:
	t.check(marks.has("shed") and marks.get("soaked") == marks.paid_off, "only the real attacking beast is splashed")


func test_rival_and_live_ward() -> void:
	await from_the_other_seat([ORDER])
	var m := await plain({"book": wide()})
	await lane(m, 6.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 20)
	var c := await rival_casts(m, BOOK[ORDER])
	if paid_leaf(c, "bolt"):
		var marks: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(marks.has("ward") and not marks.has("paid_off") and not marks.has("puddle"), "Ward stops both body and planted water")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func paid_leaf(c: Node, form: String) -> bool:
	return t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before
		and c.spec.subject == GlyphBank.school_of(BOOK[ORDER][0]) and c.spec.payload == GlyphBank.school_of(BOOK[ORDER][1])
		and c.spec.form == form, "paid " + ORDER + " " + form)


func test_real_ally_bolt_closes_nearest_cut_without_attack() -> void:
	var m := await duel()
	await lane(m, 6.5, 5.0)
	var friend_ := m.wizard(1).f
	friend_.set_meta(&"duel_side", 0)
	friend_.set_meta(&"duel_players", 4)
	var c := await cast_pair(m, BOOK[ORDER], "bolt", friend_.torso.global_position)
	if paid_leaf(c, "bolt"):
		var marks: Dictionary = c.told
		var struck_: Dictionary = c.struck
		friend_.torso.bleed = 1.35
		friend_.by_name.shinL.bleed = 2.2
		friend_.torso.set_meta(&"razor_wet_until", VoxelPart.clock() + 2.0)
		if t.check(await until(HZ, func(): return marks.has("rinsed")), "a real ally contact"):
			t.check(friend_.torso.bleed == 0.0 and friend_.by_name.shinL.bleed > 0.0, "near damp cut closes before a worse distant cut")
			t.check(marks.get("mended", 0) == 1 and struck_.is_empty() and not marks.has("paid_off") and not marks.has("puddle"), "one rinse without impulse or enemy bed")
	await Kit.close(self, m)


func test_clean_rain_lifts_real_mud_mass_from_self() -> void:
	var m := await duel()
	await lane(m, 5.0, 5.0)
	var me := m.wizard(0).f
	# Hit a leg. Mud on the wand arm deliberately spoils the patient's pen
	# and can outlast multiple retries before the Nova ever fires.
	var mud := await rival_casts(m, BOOK.mud_cast, "bolt", "shinL")
	if t.check(is_instance_valid(mud) and mud.ev.mana_after < mud.ev.mana_before and mud.spec.form == "bolt" and mud.ev.caster.f != me, "paid rival clod"):
		var marks: Dictionary = mud.told
		if t.check(await until(HZ, func(): return marks.has("caked")), "a clod actually weighs down a limb"):
			var part: VoxelPart = mud.casts_[0].on.part
			var heavy := part.mass
			t.check(marks.get("caked") == "leg", "mud really limits a leg during the draw")
			var c := await cast_pair(m, BOOK[ORDER], "nova", me.torso.global_position)
			if paid_leaf(c, "nova"):
				t.check(c.told.get("washed") == "mud" and marks.get("off") == "washed" and part.mass < heavy, "removed the mass through the original mud owner")
				t.check(not c.struck.has(me.get_instance_id()), "never attacks the patient")
	await Kit.close(self, m)


func test_live_jet_turns_only_once() -> void:
	var m := await duel()
	await lane(m, 8.4, 5.0)
	var c := await cast_pair(m, BOOK[ORDER], "bolt", m.wizard(1).f.torso.global_position)
	if paid_leaf(c, "bolt") and t.check(not c.thrown.is_empty(), "a moving jet"):
		var p: SolidPieces.Piece = c.thrown[0]
		var d := p.vel.normalized()
		pairs_of(m).touch("ice", "cold", p.pos)
		var changed := p.vel
		pairs_of(m).touch("ice", "cold", p.pos)
		t.check(c.told.has("deflected") and changed.normalized().dot(d) < 0.95 and p.vel == changed, "the second ice pixel cannot steer it again")
	await Kit.close(self, m)


func test_cool_coat_washes_the_next_rival_clod() -> void:
	# Both seats must be allowed to cast here. The solo school lab can
	# otherwise return the previous (friendly) coat as the opponent's last cast.
	var m := await lab_match(BOOK.cleansing, {"pairs_both_seats": true})
	await lane(m, 5.8, 5.0)
	var me := m.wizard(0).f
	var c := await cast_pair(m, BOOK[ORDER], "imbue", me.torso.global_position, 0.16)
	if paid_leaf(c, "imbue"):
		var washed: Dictionary = c.told
		t.check(c.coat > 0.0 and not washed.has("washed"), "armed on clean skin")
		m.casters[0].symbols = wide()
		var mud := await rival_casts(m, BOOK.mud_cast)
		if t.check(is_instance_valid(mud) and mud != c and mud.ev.caster.f != me and mud.ev.mana_after < mud.ev.mana_before
				and mud.spec.subject == GlyphBank.school_of(BOOK.mud_cast[0]) and mud.spec.payload == GlyphBank.school_of(BOOK.mud_cast[1]), "rival paid for real mud"):
			var events: Dictionary = mud.told
			t.check(await until(HZ, func(): return washed.has("washed")), "the coat spent one rinse on the incoming layer")
			t.check(events.has("caked") and washed.get("washed") == "mud" and washed.has("shed") and events.get("off") == "washed", "the mud owner released its mass")
			t.check(not washed.has("paid_off"), "the distant caster gets no counterhit")
	await Kit.close(self, m)


func test_control_only_inside_wet_cells_then_fire_or_ice() -> void:
	for school: String in ["fire", "ice"]:
		var m := await duel()
		await lane(m, 6.6, 5.0)
		var f := m.wizard(1).f
		var c := await cast_pair(m, BOOK[ORDER], "bolt", f.torso.global_position)
		if paid_leaf(c, "bolt"):
			var marks: Dictionary = c.told
			if t.check(await until(2 * HZ, func(): return marks.has("twined")), "real feet in the growing wet graph"):
				var g: Node = c.knots[f.get_instance_id()]
				var at: Vector3 = g.anchor
				t.check(c.wet_at(at) and not c.wet_at(foot_of(m.wizard(0).f)) and c.rooted.size() == 1, "one knot inside, none on dry stone")
				pairs_of(m).touch(school, "counter", at)
				t.check(g.done and not c.wet_at(at), "control stops with liquid water")
				t.check(marks.has("dried") if school == "fire" else marks.has("frozen") and c.ice.has(at), "fire dries, ice leaves a brittle sheet")
		await Kit.close(self, m)


func test_thin_cover_beats_ally_interception() -> void:
	var m := await duel()
	await lane(m, 7.5, 5.0)
	var ally := m.wizard(1).f
	ally.set_meta(&"duel_side", 0)
	ally.set_meta(&"duel_players", 4)
	var c := await cast_pair(m, BOOK[ORDER], "bolt", ally.torso.global_position)
	if paid_leaf(c, "bolt") and t.check(not c.thrown.is_empty(), "a genuine flying jet"):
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
		var eye := ally.torso.global_position
		block.global_position = eye + eye.direction_to(p.pos).slide(UP).normalized() * 0.54
		ally.torso.bleed = 1.74
		await Kit.steps(self, 3)
		t.check(p.in_flight() and not c.sees(p.pos, eye), "the panel crosses the live path before contact")
		t.check(await until(HZ, func(): return marks.has("puddle")), "the jet reaches the near face and wets the floor")
		t.check(not marks.has("rinsed") and not marks.has("mended") and ally.torso.bleed > 0.0, "no premature stitch through cover")
		block.queue_free()
	await Kit.close(self, m)
