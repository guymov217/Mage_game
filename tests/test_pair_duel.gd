extends "res://tests/pair_duel_kit.gd"
## The unique pairs in a real offline duel, without the School Lab: either seat, a book that holds them, the duel's own limits.
## The seven schools of the ordinary duel have their own pairs. A ranked, cup or network duel keeps its mixes.

func test_where_the_pairs_live() -> void:
	t.eq(Pairs.in_book(GlyphBank.mvp_symbols(), Tuning.arr("duel.forms")), ["blades+fire", "blades+water", "fire+water", "water+fire", "fire+earth", "earth+fire",
		"water+earth", "earth+water", "water+ice", "ice+water", "ice+earth", "earth+ice",
		"air+ice", "ice+air", "air+fire", "fire+air", "air+water", "water+air",
		"air+earth", "earth+air", "telekinesis+blades", "telekinesis+fire", "telekinesis+water", "telekinesis+earth",
		"telekinesis+air", "telekinesis+ice", "blades+earth", "blades+air", "blades+ice", "fire+telekinesis",
		"water+telekinesis", "earth+telekinesis", "air+telekinesis", "ice+telekinesis", "blades+telekinesis", "fire+blades",
		"water+blades", "earth+blades", "air+blades", "ice+blades", "fire+ice", "ice+fire"], "what the seven schools make")
	t.eq(Pairs.in_book(wide(), Tuning.arr("duel.forms")).size(), BOOK.size(), "the wide book holds all that a duel can draw")
	var plain := await duel({"book": []})
	t.check(pairs_of(plain) != null, "the ordinary duel has its own")
	await Kit.close(self, plain)
	for o: Dictionary in [{"book": [], "ranked": true}, {"book": wide(), "ranked": true}, {"book": wide(), "cup": true}]:
		var m := await duel(o)
		t.check(pairs_of(m) == null, "%s: no pairs in the court" % [o.keys()])
		t.eq(m.casters[0].symbols, GlyphBank.mvp_symbols(), "%s: and the seven in the book" % [o.keys()])
		await Kit.close(self, m)


func test_every_pair_from_both_seats() -> void:
	for id: String in BOOK:
		for slot in 2:
			var m := await duel()
			if not t.check(pairs_of(m) != null and not m.opts.school_lab, "a wide book brings the pairs to an ordinary duel"):
				return
			await lane(m, 7.0)
			var victim := m.wizard(1 - slot).f
			var whole := _voxels(victim)
			var from := victim.torso.global_position
			var c: Node
			if slot == 0:
				c = await cast_pair(m, BOOK[id], "bolt", from)
			else:
				var book: Array = m.casters[1].symbols
				c = await rival_casts(m, BOOK[id])
				m.casters[1].symbols = book
			if not t.check(c != null and c.source == m.wizard(slot).f, "%s: seat %d's drawing becomes the pair" % [id, slot]):
				await Kit.close(self, m)
				continue
			var J: float = c.budget
			var launch_id := c.get_instance_id()
			var recipient: CasterInput = m.inputs[1-slot]
			var side := CastBody.side_of(recipient.wand_hand())
			var fore: VoxelPart = victim.arm[side].fore
			var rise := 0.0
			var down := 0.0
			var held := false
			var fastest := 0.0
			var told := {}
			for k in 2 * HZ:
				await get_tree().physics_frame
				if is_instance_valid(c):
					told = c.told
				if not victim.alive or not is_instance_valid(victim.torso):
					break
				fastest = maxf(fastest, victim.torso.linear_velocity.slide(UP).length())
				if id == "sinkdoor" and victim.get_meta(&"floor_door_cast", 0) == launch_id:
					rise = maxf(rise, victim.torso.global_position.y - from.y)
					down = maxf(down, -victim.torso.linear_velocity.y)
				if id == "palm_pin" and is_instance_valid(c) and is_instance_valid(fore) \
						and victim.has_meta("palm_pin_" + side) and victim.get_meta("palm_pin_" + side) == c:
					down = maxf(down, -fore.linear_velocity.y)
					held = held or (recipient.held_from("draw") and not recipient.held_from("move"))
			var play: Dictionary = Tuning.value("pairs.play")
			t.check(J > 0.0 and J <= float(play.max_J), "%s: within the duel's own limit: %.0f N s" % [id, J])
			# A falling body and a pressed forearm must move along the attack,
			# even if the torso never slides sideways.
			if id == "sinkdoor":
				t.check(down > 0.7 and rise > Tuning.f("space.drop_height_m") * 0.75
					and told.get("landing", 0) == victim.get_instance_id() and not victim.has_meta(&"floor_door_cast"),
					"seat %d: sent up %.3f m, fell %.3f m/s and landed" % [slot, rise, down])
			elif id == "palm_pin":
				t.check(down > 0.7 and held and told.get("pinned") == fore and told.has("released")
					and not recipient.held_from("draw") and not victim.has_meta("palm_pin_" + side),
					"seat %d: wand forearm pressed %.3f m/s, draw locked %s and released" % [slot, down, held])
			else:
				t.check(fastest > 0.7, "%s from seat %d moves the other: %.1f m/s" % [id, slot, fastest])
			if id in ["sinkdoor","palm_pin"]:
				print("VERTICAL ", id, " seat=", slot, " peak_down=", down, " lift=", rise, " held=", held)
			t.check(whole - _voxels(victim) > 0, "%s from seat %d costs voxels: %d" % [id, slot, whole - _voxels(victim)])
			print("DUEL %-10s seat %d  %.0f N s, %.1f m/s, voxels %d, %s" % [id, slot, J, fastest, whole - _voxels(victim), told.keys()])
			await Kit.close(self, m)


func test_a_finished_round_keeps_its_fire_and_strikes_nobody() -> void:
	var m := await duel({"rounds_to_win": 2, "max_rounds": 3})
	await lane(m, 7.0)
	var c := await cast_pair(m, BOOK.wildfire, "wall", m.wizard(1).f.torso.global_position - Vector3.RIGHT * 2.5)
	if t.check(c != null, "a burning hedge"):
		await Kit.steps(self, HZ / 2)
		m.wizard(1).f.die("test")
		await Kit.steps(self, 10)
		t.check(is_instance_valid(c) and not c.is_queued_for_deletion(), "it burns on through the last beat")
		t.check(not pairs_of(m).live() and not pairs_of(m).can_hit(m.wizard(0).f), "and can hurt nobody")
		var was: int = m.round_i
		if t.check(await until(20 * HZ, func(): return m.round_i != was and m.phase == "fight"), "the next round comes"):
			t.check(pairs_of(m) != null and pairs_of(m).casts.is_empty(), "with the pairs, and a clean floor")
			t.eq(m.casters[1].symbols, wide(), "and the same book")
	await Kit.close(self, m)


## A bolt to the chest of a man who stands there and takes it: it wounds, and the duel goes on.
func test_no_pair_ends_a_duel_with_one_bolt() -> void:
	for id: String in BOOK:
		var m := await duel()
		await lane(m, 7.0)
		var v := m.wizard(1).f
		var c := await cast_pair(m, BOOK[id], "bolt", v.torso.global_position + UP * -0.12)
		if t.check(c != null, "%s is drawn" % id):
			await until(10 * HZ, func(): return not v.alive)
			t.check(v.alive and v.blood > 50.0, "%s: he lives, with %.0f of his blood" % [id, v.blood])
		await Kit.close(self, m)
