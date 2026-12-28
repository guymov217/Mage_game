extends "res://tests/lime_kit.gd"
const ID := "resin_crust"
const ORDER := "alchemy+telekinesis"


func test_the_same_inbound_stone_can_be_screened_after_launch() -> void:
	for screen in [false, true]:
		var m := await duel()
		await lane(m, 7.38, 5.0)
		var f := m.wizard(1).f
		var me := m.wizard(0).f
		var line := foot_of(f).direction_to(foot_of(me))
		# Approach from the opposite side of the boot. The original
		# trajectory and the Arcane intervention remain in their own test.
		var near_ := foot_of(f) + line * 1.08 + Vector3.FORWARD * 0.35 + UP * 0.18
		var far_ := foot_of(me) + Vector3.BACK * 0.71 + UP * 0.18
		var pebble := loose(m, near_, 1.37)
		var spare := m.court.solid.spawn({"mat":"stone_pebble", "school":"earth", "cls":"stone", "form":"bolt",
			"size_m":0.18, "mass_kg":2.19, "pos":far_, "clash":false})
		if not t.check(spare != null and pebble != null, "two distinct physical pieces"):
			await Kit.close(self, m)
			continue
		spare.state = SolidPieces.REST
		spare.ground = true
		var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
		if not windy_paid(c, ID, "bolt") or not t.check(await until(HZ, func(): return is_instance_valid(c) and c.told.has("feeding")), "a real second flight"):
			await Kit.close(self, m)
			continue
		var notes: Dictionary = c.told
		var h: Dictionary = c.bonds.get(f.get_instance_id(), {})
		var feed: SolidPieces.Piece
		for shot: SolidPieces.Piece in c.thrown:
			if shot.id == notes.feeding:
				feed = shot
		if not t.check(c.valid_bond(h) and feed != null and feed.in_flight() and is_same(feed.get_meta(&"lime_destination"), h), "the shot belongs to the original receiver"):
			await Kit.close(self, m)
			continue
		var limb: VoxelPart = h.p
		var before := limb.mass
		var aim: Vector3 = c.centre(h)
		t.check(notes.get("borrowed") == near_ and pebble.state == SolidPieces.GONE and h.stock.is_empty(), "only the near stone has left the ground")
		t.check(c.sees(aim, spare.pos) and aim.distance_to(spare.pos) > Tuning.f("telekinesis.reach"), "second stone is visible but out of reach")
		var blockers := []
		var record := func(obj: SolidPieces.Piece, hit: Dictionary) -> void:
			if obj == feed and hit.get("first", false):
				blockers.append(hit.get("collider"))
		m.court.solid.contacted.connect(record)
		var board: StaticBody3D
		if screen:
			# Real collision after the hand lets go. No change to the
			# trajectory or to the intended limb, and no simulated miss.
			board = flue_cover(m.court, feed.pos + feed.vel.normalized() * 0.45, Vector3.ONE * 0.27)
		await Kit.steps(self, HZ / 3)
		m.court.solid.contacted.disconnect(record)
		t.check(spare.state == SolidPieces.REST and spare.pos == far_ and notes.feeding == feed.id, "no theft of a spare or replacement shot")
		if screen:
			t.check(blockers == [board] and notes.has("dropped") and not notes.has("fed") and not notes.has("tap"), "the actual screen caught the feed before the limb")
			t.check(c.valid_bond(h) and h.stock.is_empty() and is_equal_approx(limb.mass, before), "glue remains, cargo and extra pressure do not")
		else:
			t.check(notes.get("fed") == feed.id and notes.has("tap") and not notes.has("dropped"), "the unobstructed launch feeds this exact limb once")
			t.check(c.valid_bond(h) and h.stock.size() == 1 and is_equal_approx(limb.mass - before, 1.37), "one real stone's mass on the receiver")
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


func test_real_glued_wand_can_be_unmade() -> void:
	await glued_hand(ID)


func test_catching_wall_and_growing_pillar() -> void:
	await real_curtain(ID, "wall")
	await real_curtain(ID, "raise")


func test_bot_opportunities() -> void:
	await lime_bot(ORDER)
	await friendly_flue(ID, ORDER)


func test_a_paid_bead_and_a_real_turn() -> void:
	await arc_bead(ID)


func test_debris_inbound_only_after_a_lob_and_loss_of_the_piece() -> void:
	for approach in ["exposed", "clear", "repel"]:
		var m := await duel()
		await lane(m, 7.38, 5.0)
		var f := m.wizard(1).f
		var me := m.wizard(0).f
		var line := foot_of(f).direction_to(foot_of(me))
		var side := Vector3.FORWARD if approach == "clear" else Vector3.BACK
		var nearby := foot_of(f) + line * 1.08 + side * 0.35 + UP * 0.18
		var pebble := loose(m, nearby, 1.37)
		var far := loose(m, foot_of(me) - line * 0.44 + UP * 0.126)
		var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
		if windy_paid(c, ID, "bolt") and t.check(c.thrown.size() == 1 and c.thrown[0].g > 0.0, "the charged bead alone"):
			var notes: Dictionary = c.told
			t.check(pebble.state == SolidPieces.REST and not notes.has("feeding"), "no magnetic effect before impact")
			if t.check(await until(HZ, func(): return notes.has("primed")), "bead changes the target"):
				var h: Dictionary = c.bonds[f.get_instance_id()]
				var p: VoxelPart = h.p
				var mass := p.mass
				t.check(h.stock.is_empty() and not h.floor, "bare adhesive on the actual body, not the floor")
				if approach == "exposed":
					# This exact inbound line crosses the fragment cloud from
					# the first hit. Either a real obstruction or a real catch
					# must account for the stone, never an unexplained miss.
					var contacts := []
					var observe := func(obj: SolidPieces.Piece, hit: Dictionary) -> void:
						if obj.id != notes.get("feeding", -1) or not hit.get("first", false):
							return
						var collider: Object = hit.get("collider")
						if not is_instance_valid(collider) or (collider == p and c._touches(h, hit.at, 0.06)):
							return
						var script_: Script = collider.get_script()
						contacts.append({"id":obj.id, "kind":script_.resource_path if script_ else collider.get_class(), "at":hit.at, "gap":c.centre(h).distance_to(hit.at)})
					m.court.solid.contacted.connect(observe)
					await Kit.steps(self, HZ / 2)
					m.court.solid.contacted.disconnect(observe)
					print("RESIN_EXPOSED ", contacts, " ", notes.keys())
					t.check(notes.has("feeding") and pebble.state == SolidPieces.GONE and far.state == SolidPieces.REST, "launched only the nearby stone")
					if notes.has("fed"):
						t.check(notes.fed == notes.get("feeding", -1) and notes.has("tap") and not notes.has("dropped") and contacts.is_empty(), "only a clear path can finish the tap")
						t.check(h.stock.size() == 1 and is_equal_approx(p.mass - mass, 1.37), "one intercepted load")
					else:
						t.check(contacts.size() == 1 and contacts[0].id == notes.get("feeding", -1) and notes.has("dropped"), "first real collider stopped this flight before the glue")
						t.check(c.valid_bond(h) and h.stock.is_empty() and not notes.has("tap") and is_equal_approx(p.mass, mass), "no transfer or tap through an obstacle")
				elif approach == "repel":
					pairs_of(m).touch("arcane", "bolt", c.centre(h))
					await Kit.steps(self, HZ / 2)
					t.check(notes.has("deflected") and not notes.has("feeding") and pebble.state == SolidPieces.REST and c.valid_bond(h), "arcane stops the hand without destroying the bead's glue")
				else:
					if t.check(await until(HZ, func(): return notes.has("fed")), "moving debris reaches the actual receiver"):
						t.check(pebble.state == SolidPieces.GONE and far.state == SolidPieces.REST and h.stock.size() == 1, "one nearby piece only")
						t.check(p.mass > mass and notes.has("tap") and c._given[f.get_instance_id()] <= c.budget, "a small paid contact and additional weight")
						var count: int = h.stock.size()
						for i in 2:
							var at: Vector3 = c.centre(h)
							var axis := (at - p.global_position).normalized()
							if axis.is_zero_approx():
								axis = line
							var more := incoming(m, at + axis * 0.79, -axis, me if i == 0 else f, 721 + i)
							t.check(await until(HZ / 3, func(): return notes.get("caught", -1) == more.id), "subsequent throw from either team")
						t.check(h.stock.size() == count + 2 and h.stock.size() <= Tuning.i("combo.birdlime.pieces"), "crust grows with incoming throws")
						pairs_of(m).touch("blades", "cut", c.centre(h))
						t.check(notes.has("cut") and notes.has("dropped") and c.bonds.is_empty() and is_equal_approx(p.mass, mass), "one cut sheds the whole crust")
		await Kit.close(self, m)


func test_a_boot_once_and_never_a_repeating_root() -> void:
	var m := await duel()
	await lane(m, 5.81, 5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces(["greaves"])
	var spot := foot_of(f)
	f.teleport(spot + Vector3.BACK * 4.22, true)
	var c := await cast_pair(m, BOOK[ID], "rune", spot)
	if windy_paid(c, ID, "rune"):
		var notes: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(not notes.has("pressure"), "the trap does not fire into empty space")
		f.teleport(spot, true)
		if t.check(await until(HZ, func(): return notes.has("boot")), "one planted foot"):
			var h: Dictionary = c.bonds[f.get_instance_id()]
			t.check(h.p in RuneTrap.shins_of(f) and h.floor and notes.has("whole") and h.cell.whole, "the entire original greave is the receiver")
			var first: float = h.until
			await Kit.steps(self, ceili(HZ * float(c.cfg.hold_s)) + 8)
			t.check(c.used.size() == 1 and c.age > first and f.slow_timer <= 0.0, "drag ends before the mark and cannot be renewed")
			f.set_armor_pieces([])
			await Kit.steps(self, 4)
			t.check(notes.has("shed_piece") and not f.has_meta(&"resin_burden"), "changing armour removes the attachment")
	await Kit.close(self, m)
