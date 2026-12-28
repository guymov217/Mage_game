extends "res://tests/etch_kit.gd"
const ID := "winnow"
const ORDER := "air+alchemy"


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
	await transmute_bot(ORDER)
	await friendly_flue(ID, ORDER)


func test_one_cell_scattered_or_saved_by_reverse() -> void:
	await close_plate(ID, "blown")
	await close_plate(ID, "undo")


func test_pressure_arrives_before_feathers_and_cannot_bore_a_deep_wall() -> void:
	for deep in [false, true]:
		var m := await duel()
		await lane(m, 7.0, 5.0)
		var f := m.wizard(1).f
		var at := m.wizard(0).f.torso.global_position.lerp(f.torso.global_position, 0.53)
		var board := trial_board(m, at, 2.0 if deep else 0.131)
		await Kit.steps(self, 5)
		var c := await cast_pair(m, BOOK[ID], "bolt", at)
		if windy_paid(c, ID, "bolt"):
			var notes: Dictionary = c.told
			var hits: Dictionary = c.struck
			t.check(not notes.has("hole"), "cannot bore before the front arrives")
			await Kit.steps(self, HZ)
			t.check(hits.is_empty(), "no free attack behind the wall")
			if deep:
				t.check(is_instance_valid(board) and not board.broken and not notes.has("hole"), "deep cover outlasts a patch")
			else:
				if t.check(int(notes.get("hole", 0)) == 1 and not is_instance_valid(board), "one real panel left the collision world"):
					var second := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
					if windy_paid(second, ID, "bolt"):
						var now: Dictionary = second.told
						t.check(await until(HZ, func(): return now.get("pressure") == f.get_instance_id()), "a separate paid front can cross the new opening")
						t.check(hits.is_empty(), "no late credit for the first gust")
		await Kit.close(self, m)


func test_winnow_spends_only_the_panel_lane() -> void:
	var m := await duel()
	await lane(m, 3.94, 5.0)
	var f := m.wizard(1).f
	var a := m.wizard(0).f.torso.global_position.lerp(f.torso.global_position, 0.43) + Vector3.BACK * 0.85
	var board := trial_board(m, a, 0.131)
	(board.whole_shape.shape as BoxShape3D).size = Vector3(0.131, 0.74, 0.61)
	# Burst leaves the hand at the end of the stroke. cast_pair aims
	# at the rival first and only redirects a *charged* spell.
	aim_at(m, a)
	await Kit.steps(self, 5)
	aim_at(m, a)
	await draw_until(m.court, m.casters[0], BOOK[ID], "burst", func(first: int) -> Stroke: return pair_stroke(m, BOOK[ID], "burst", 0.23, first))
	await Kit.steps(self, 1)
	var c: Node = pairs_of(m).last
	if windy_paid(c, ID, "burst"):
		var notes: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(notes.get("hole", 0) == 1 and not is_instance_valid(board), "the centre of the fan tears the weak panel")
		t.check(notes.get("pressure") == f.get_instance_id(), "the unobstructed flank still hits a real person")
	await Kit.close(self, m)


func test_a_later_material_claim_survives_the_wind_up() -> void:
	var m := await duel()
	await lane(m, 7.0, 5.0)
	var f := m.wizard(1).f
	var at := m.wizard(0).f.torso.global_position.lerp(f.torso.global_position, 0.53)
	var board := trial_board(m, at, 0.131)
	await Kit.steps(self, 5)
	var c := await cast_pair(m, BOOK[ID], "bolt", at)
	if windy_paid(c, ID, "bolt"):
		var notes: Dictionary = c.told
		var hits: Dictionary = c.struck
		if t.check(await until(HZ, func(): return notes.has("marked_panel")), "wind reached an unclaimed panel"):
			if t.check(is_instance_valid(board) and board.whole_shape.has_meta(&"ord_transmuted_patch"), "real pending tear"):
				# Inject only the ownership hand-off between the two callbacks.
				board.set_meta(&"soft_course", get_instance_id())
				await Kit.steps(self, HZ)
				t.check(hits.is_empty() and not notes.has("hole"), "the late claim precludes a second hit or a tear")
				if t.check(is_instance_valid(board) and not board.broken, "the new support survives"):
					t.eq(board.get_meta(&"soft_course", 0), get_instance_id(), "foreign claim preserved")
					t.check(not board.whole_shape.has_meta(&"ord_transmuted_patch"), "the wind let go of its own claim")
					board.remove_meta(&"soft_course")
	await Kit.close(self, m)


func test_one_cut_cannot_undercut_the_marble_shaft() -> void:
	const Knife := preload("res://scripts/duel/pairs/cut_panel.gd")
	var yard := court()
	await frames(3)
	var col: Breakable = yard.columns[0]
	var at := col.global_position + UP * 0.39 - Vector3.RIGHT * 0.32
	var cells := Knife.take(self, Knife.cut(col, at, Vector3.RIGHT, 1.15, 11, false))
	t.check(col.topples and not cells.is_empty(), "real marble column and native fracture shapes")
	t.check(cells.any(func(q: Dictionary): return not q.cell.is_empty() and q.cell.ground), "the blow reaches the foot")
	Knife.remove(self, cells)
	Knife.release(self, cells)
	t.check(not col.broken and col._alive_count() > 0 and col._unheld().is_empty(), "a single feather patch preserves the supporting shaft")
	done(yard)


func test_winnow_rechecks_allegiance_before_removing_the_plate() -> void:
	var m := await duel()
	await lane(m, 1.71, 5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces(["greaves"])
	var c := await cast_pair(m, BOOK[ID], "nova", f.torso.global_position)
	if windy_paid(c, ID, "nova"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.has("marked_plate")), "first hit marked physical armour"):
			var p: VoxelPart = marks.marked_plate
			var ad: Dictionary = p.get_meta(&"armor")[0]
			var remaining := int(ad.alive)
			t.eq(ad.get("forge_owner"), c.get_instance_id(), "this cast owns the short tear warning")
			f.set_meta(&"duel_players", 4)
			f.set_meta(&"duel_side", 0)
			await Kit.steps(self, 28)
			t.check(not marks.has("plucked") and not ad.has("forge_owner") and int(ad.alive) == remaining, "team change releases the mark without removing any more armour")
			f.remove_meta(&"duel_side")
			f.remove_meta(&"duel_players")
	await Kit.close(self, m)


func _air_cells(actor: int) -> Array:
	var found := []
	for ch: Chunk in Chunk.all:
		if is_instance_valid(ch) and ch.is_inside_tree() and not ch.is_queued_for_deletion() \
				and ch.get_meta(&"ord_winnow_cell", {}).get("actor", 0) == actor:
			found.append(ch)
	return found


func test_winnow_one_real_shell_or_a_cancelled_lease() -> void:
	for undo in [false, true]:
		var m := await duel()
		await lane(m, 1.71, 5.0)
		var f := m.wizard(1).f
		f.set_armor_pieces(["greaves"])
		var landed := []
		var flight := {}
		m.court.hits.landed.connect(func(h: HitEvent, who: Fighter, p: VoxelPart, _r: Dictionary) -> void:
			if h.get_meta(&"pair", "") == ORDER:
				landed.append([h, who, p]))
		pairs_of(m).said.connect(func(cast: Node, what: String) -> void:
			if what == "plucked":
				var chips := _air_cells(cast.get_instance_id())
				if chips.size() == 1:
					var chip: Chunk = chips[0]
					flight["at"] = chip.global_position
					flight["speed"] = chip.linear_velocity.length()
					flight["momentum"] = chip.mass * chip.linear_velocity.length())
		var c := await cast_pair(m, BOOK[ID], "nova", f.torso.global_position)
		if not windy_paid(c, ID, "nova"):
			await Kit.close(self, m)
			continue
		var actor := c.get_instance_id()
		var serial: int = c.cast_id
		var paid: CastEvent = c.ev
		var n: Dictionary = c.told
		if not t.check(await until(HZ, func(): return n.has("marked_plate")), "paid greave warning"):
			await Kit.close(self, m)
			continue
		var cell := {}
		for patch: Dictionary in c.patches:
			if patch.has("plate") and patch.plate.p == n.marked_plate:
				cell = patch.plate
		if not t.check(not cell.is_empty() and landed.size() == 1 and landed[0][1] == f and landed[0][2] == cell.p,
				"warning identifies the same accepted hit"):
			await Kit.close(self, m)
			continue
		var gear: int = cell.ad.node.get_instance_id()
		var left := int(cell.ad.alive)
		var shell := FineArmor.taken(cell.ad, int(cell.ci)).size() / 20
		t.check(cell.ad.on[cell.ci] and _air_cells(actor).is_empty(), "no body at the warning")
		if undo:
			# Deliver the existing reverse contact during the short pending lease.
			pairs_of(m).alchemy_contact(cell.p.global_position)
		await Kit.steps(self, 61)
		var bits := _air_cells(actor)
		t.check(not cell.ad.has("forge_owner") and landed.size() == 1 and m.casters[0].last_event == paid,
				"neither a second spell hit nor a second payment")
		if undo:
			t.check(n.has("undone") and not n.has("plucked") and cell.ad.on[cell.ci] and int(cell.ad.alive) == left
					and bits.is_empty() and flight.is_empty(), "counter leaves the original cell and no loose copy")
		elif t.check(bits.size() == 1 and flight.has("at"), "one live physical shell after the ordinary Chunk clearance timer"):
			var body: Chunk = bits[0]
			var stamp: Dictionary = body.get_meta(&"ord_winnow_cell")
			t.check(stamp.serial == serial and stamp.receipt == paid.get_instance_id() and stamp.slot == paid.slot
					and stamp.target == f.get_instance_id() and stamp.part == cell.p.get_instance_id()
					and stamp.hit == landed[0][0].get_instance_id() and stamp.gear == gear and stamp.index == cell.ci,
					"original paid hand, event, receiver, fitting and exact cell")
			t.check(n.get("plucked") == cell.p and int(cell.ad.alive) == left - 1 and not cell.ad.on[cell.ci]
					and FineArmor.taken(cell.ad, int(cell.ci)).is_empty(), "the same tile is gone exactly once")
			t.check((body.cells == shell and body.boxes == 0) if shell > 0 else (body.cells == 0 and body.boxes == 8),
					"actual fine shell or its native eight physical subvoxels")
			t.check(flight.speed > 0.0 and flight.speed <= 2.351 and flight.momentum <= 0.141
					and body.global_position.distance_to(flight.at) > 0.03, "bounded launch travels under physics")
			t.check(body.collision_mask == VoxelPart.LAYER_WORLD and body.collision_layer != 0
					and (body.collision_layer & (VoxelPart.LAYER_BODY | VoxelPart.LAYER_WEAPON | VoxelPart.LAYER_DEBRIS)) == 0,
					"stays out of the body, weapon and debris layers after clearance")
			for man: Fighter in [f, m.wizard(0).f]:
				for part: VoxelPart in man.parts:
					if is_instance_valid(part):
						t.check((body.collision_layer & part.collision_mask) == 0 and (body.collision_mask & part.collision_layer) == 0,
								"no collision in either direction, regardless of team")
		await Kit.close(self, m)


func test_winnow_a_paid_blocked_front_sheds_nothing() -> void:
	var m := await duel()
	await lane(m, 5.0, 5.0)
	m.wizard(0).f.set_armor_pieces(["lorica", "manica"])
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 22)
	var c := await rival_casts(m, BOOK[ID])
	if windy_paid(c, ID, "bolt"):
		var actor := c.get_instance_id()
		var n: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(n.has("ward") and not n.has("marked_plate") and not n.has("plucked")
				and _air_cells(actor).is_empty(), "no mark or body through Ward")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)
