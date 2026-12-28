extends "res://tests/kiln_kit.gd"
const ID := "petrify"
const ORDER := "alchemy+earth"


func test_drying_reaches_live_ice_past_an_expired_cast() -> void:
	const FloorIce := preload("res://scripts/duel/pairs/ice_floor.gd")
	const OtherCast := preload("res://scripts/duel/pairs/pair_forms.gd")
	var m := await duel()
	await lane(m, 9.0, 5.0)
	var a := foot_of(m.wizard(0).f).lerp(foot_of(m.wizard(1).f), 0.5)
	var c := await cast_pair(m, BOOK[ID], "bolt", a)
	if windy_paid(c, ID, "bolt") and t.check(await until(HZ, func(): return not c.fields.is_empty()), "a live patch"):
		var field: Dictionary = c.fields.front()
		var floor_ice := FloorIce.new(c)
		var other := OtherCast.new()
		other.ice = floor_ice
		var old := Node.new()
		var list: Array = c.home.casts
		floor_ice.pour(field.at, 0.1)
		t.check(not floor_ice.cells.is_empty(), "frozen spot before the first pass")
		# Reproduce the interval after another cast frees its node and
		# before the room prunes its array. Live matter follows that slot.
		list.push_front(other)
		list.push_front(old)
		old.free()
		c._rough(field.at, field.radius)
		t.check(floor_ice.cells.is_empty(), "the first pass reaches the later ice")
		floor_ice.pour(field.at, 0.1)
		t.check(not floor_ice.cells.is_empty(), "fresh ice arrives on the same patch")
		field.next_dry = c.age
		c.refresh(field, 0.0, true)
		t.check(floor_ice.cells.is_empty(), "a later drying pass also skips the expired slot")
		list.pop_front()
		list.pop_front()
		other.free()
	await Kit.close(self, m)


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
	await kiln_bot(ORDER)
	await friendly_flue(ID, ORDER)




func test_weighted_piece_cracks_and_never_petrifies_the_whole_body() -> void:
	await kiln_greave(ID, true, false)
	await kiln_reverse(ID)
	await arc_bead(ID)


func test_a_lob_drains_only_the_near_puddle() -> void:
	var m := await duel()
	await lane(m, 9.0, 5.0)
	var me := m.wizard(0).f
	var a := foot_of(me).lerp(foot_of(m.wizard(1).f), 0.5)
	var pools: Node = pairs_of(m).water_floor
	var distant := a + Vector3.RIGHT * 3.17
	t.check(not pools.lay(a, 0.71, 7.0).is_empty() and not pools.lay(distant, 0.61, 7.0).is_empty(), "two actual wet patches")
	var c := await cast_pair(m, BOOK[ID], "bolt", a)
	if windy_paid(c, ID, "bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ, func(): return notes.has("paving")), "rough stone disc"):
			t.check(notes.has("dry") and not pools.wet_at(a) and pools.wet_at(distant), "local absorption only")
			pairs_of(m).touch("air", "bolt", a)
			t.check(notes.has("swept"), "air displaces the dust")
	await Kit.close(self, m)


func test_a_grounded_wall_stands_and_a_suspended_span_overloads() -> void:
	for hanging: bool in [false, true]:
		var m := await duel()
		await lane(m, 8.32, 5.0)
		var f := m.wizard(1).f
		var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
		if windy_paid(c, ID, "bolt") and t.check(c.thrown.size() == 1, "one bead"):
			var p: SolidPieces.Piece = c.thrown[0]
			var at := p.pos + p.vel * 0.21 - UP * 0.5 * p.g * 0.21 * 0.21
			var b := kiln_wood(m, at, Vector3(0.57, 0.54 if hanging else 2.18, 3.3))
			var supports := Structure.new()
			supports.drawn = false
			m.court.add_child(supports)
			supports.set_physics_process(false)
			var foot := supports.register(null, PackedInt32Array(), 0, -1, true)
			var n := supports.register(b, PackedInt32Array([foot]), 1, -1, not hanging)
			supports.finalize()
			var notes: Dictionary = c.told
			if t.check(await until(HZ, func(): return notes.has("overload" if hanging else "reinforced")), "a real tile struck"):
				t.check(b.kind == "stone" and b.has_meta(&"stone_span"), "stone over wood")
				await Kit.steps(self, HZ)
				t.eq(notes.has("gave_way"), hanging, "only the unsupported long span")
				t.check(supports.graph.alive[n] == (0 if hanging else 1) and supports.state[n] == (Structure.CREAK if hanging else Structure.SLEEP), "support graph and warning agree")
				if not hanging:
					c.unmake(at, 0.71)
					t.check(b.kind == "wood" and not b.has_meta(&"stone_span"), "surviving barricade unmade")
		await Kit.close(self, m)


func test_sole_lease_clears_on_retirement() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m, 5.1, 5.0)
	var me := m.wizard(0).f
	var c := await cast_pair(m, BOOK[ID], "imbue", m.wizard(1).f.torso.global_position, 0.16)
	if windy_paid(c, ID, "imbue"):
		t.check(me.has_meta(&"stone_soles"), "one traction lease")
		c.retire()
		t.check(not me.has_meta(&"stone_soles"), "traction released")
	await Kit.close(self, m)
