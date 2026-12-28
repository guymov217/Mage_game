extends "res://tests/etch_kit.gd"
const ID := "plumage"
const ORDER := "alchemy+air"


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


func test_a_later_real_gust_and_each_way_to_lose_the_sail() -> void:
	for stop: String in ["blades", "fire", "undo"]:
		var m := await duel()
		await lane(m, 5.25, 5.0)
		var f := m.wizard(1).f
		var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
		if windy_paid(c, ID, "bolt"):
			var notes: Dictionary = c.told
			var id := f.get_instance_id()
			if t.check(await until(HZ, func(): return notes.has("sailed")), "the bead caught the hem"):
				t.check(notes.sailed == id and f.has_meta(&"ord_feather_hem"), "actual wearer, no stray mantle")
				await Kit.steps(self, 46)
				notes.erase("billowed")
				var old := Knockback.com_velocity(f)
				var d := Vector3.FORWARD
				Knockback.push_only(f, Knockback.body_mass(f) / maxf(Knockback.school_k("air"), 0.2), d, f.torso.global_position, "air")
				await Kit.steps(self, 2)
				t.check(notes.get("billowed", 0) == id and (Knockback.com_velocity(f) - old).dot(d) > 0.04, "a later push produces a real extra impulse")
				t.check(float(notes.get("gust_mps", 0.0)) > 0.0 and float(notes.gust_mps) <= Tuning.f("combo.max_push"), "bounded sail speed")
				var a: Vector3 = c._hem(f)
				if stop == "undo":
					pairs_of(m).alchemy_contact(a)
				else:
					pairs_of(m).touch(stop, "bolt", a)
				if stop == "fire":
					t.check(notes.has("singed") and f.has_meta(&"ord_feather_hem"), "brief smoulder")
				await Kit.steps(self, ceili(HZ * Tuning.f("combo.plumage.burn_s")) + 5)
				var why := "burnt" if stop == "fire" else ("torn" if stop == "blades" else "undone")
				t.check(notes.get(why, 0) == id and not f.has_meta(&"ord_feather_hem"), "shed by " + stop)
				notes.erase("billowed")
				Knockback.push_only(f, Knockback.body_mass(f), d, f.torso.global_position, "air")
				t.check(not notes.has("billowed"), "no stale boost")
		await Kit.close(self, m)


func test_own_mantle_releases_without_permanent_mass_or_drag() -> void:
	var m := await duel()
	await lane(m, 2.71, 5.0)
	var me := m.wizard(0).f
	var mass := Knockback.body_mass(me)
	var c := await cast_pair(m, BOOK[ID], "nova", m.wizard(1).f.torso.global_position)
	if windy_paid(c, ID, "nova"):
		t.check(c.mantles.has(me.get_instance_id()) and c.mantles[me.get_instance_id()].glide, "self-only glide")
		c.retire()
		t.check(not me.has_meta(&"ord_feather_hem") and is_equal_approx(mass, Knockback.body_mass(me)), "no permanent change")
	await Kit.close(self, m)


func test_the_queue_must_accept_the_same_bead_before_granting_the_sail() -> void:
	for refuse: bool in [false, true]:
		var m := await duel()
		await lane(m, 5.25, 5.0)
		var f := m.wizard(1).f
		var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
		if windy_paid(c, ID, "bolt") and t.check(c.thrown.size() == 1, "one paid bead"):
			var receipt: Dictionary = c.told
			var shot: SolidPieces.Piece = c.thrown[0]
			var tag := c.get_instance_id()
			var report := {}
			var delivered := []
			c.body_affected.connect(func(body: Fighter): delivered.append(body.get_instance_id()))
			# Intervene after the real, correctly aimed contact but before HitQueue.drain.
			m.court.solid.contacted.connect(func(piece: SolidPieces.Piece, contact: Dictionary) -> void:
				if piece == shot and contact.get("fighter") == f and contact.get("first", false):
					report["part"] = contact.part
					report["early"] = receipt.has("paid_off") or f.has_meta(&"ord_feather_hem")
					if refuse:
						f.untouchable = true)
			m.court.hits.landed.connect(func(h: HitEvent, target: Fighter, limb: VoxelPart, result: Dictionary) -> void:
				if target == f and h.get_meta(&"transmute_owner", 0) == tag:
					report["receiver"] = limb
					report["refused"] = result.is_empty() or result.get("blocked", false))
			if t.check(await until(HZ, func(): return report.has("receiver")), "the marked bead reached HitQueue"):
				t.check(not report.get("early", true) and report.get("part") == report.receiver, "no change before the stamped contact")
				t.eq(report.refused, refuse, "the physical receiver accepted or refused the hit")
				await Kit.steps(self, 11)
				t.eq(delivered, [] if refuse else [f.get_instance_id()], "exactly one effect for an accepted bead")
				t.eq(f.has_meta(&"ord_feather_hem"), not refuse, "no mantle through immunity")
				t.eq(receipt.has("pressure"), not refuse, "pressure describes a real effect")
			f.untouchable = false
		await Kit.close(self, m)
