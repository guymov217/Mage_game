extends "res://tests/flue_kit.gd"


func bronze_bot(first: bool) -> void:
	var m := await duel({"foe":"bot", "bot_tier":5})
	await lane(m, 8.6, 5.0)
	if t.check(await until(HZ, func(): return m.bot._pairs != null), "live rival book"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1), m.casters[1])
		aim_at(m, m.wizard(0).f.torso.global_position, 1)
		var eyes := BotEyes.new(0.0)
		t.check(eyes.see(m.court, m.inputs[1], 10.0).is_empty(), "reaction gap")
		var foe: Dictionary = eyes.see(m.court, m.inputs[1], 10.0 + eyes.reaction_s).get("foe", {})
		if t.check(foe.has("drawing") and foe.has("ward"), "actual delayed snapshot"):
			var axis := ((foe.pos as Vector3) - (me.pos as Vector3)).normalized()
			foe.merge({"airborne": false, "vel": Vector3.ZERO, "ward":false, "drawing":false, "down":false}, true)
			var pair := "fire+alchemy" if first else "alchemy+fire"
			var offer := func() -> String:
				for row: Dictionary in m.bot._pairs.reasons(me, foe):
					if row.pair == pair:
						return row.form
				return ""
			t.eq(offer.call(), "bolt", "a distant target")
			foe.ward = true
			t.eq(offer.call(), "", "a front pane stops both")
			foe.ward = false
			foe.pos = me.pos + axis * 5.1
			t.eq(offer.call(), "" if first else "beam", "trace a stationary plate")
			foe.vel = axis * 4.2
			t.eq(offer.call(), "wall" if first else "", "intercept a runner with a wall")
			foe.airborne = true
			t.eq(offer.call(), "", "no standing trap to intercept a jump")
			foe.airborne = false
			foe.pos = me.pos + axis * 2.31
			t.eq(offer.call(), "nova" if first else "burst", "close outranks a crossing")
			foe.ward = true
			t.eq(offer.call(), "", "no close recipe through a Ward")
	await Kit.close(self, m)


func bronze_plate(id: String, whole: bool, stop: String) -> void:
	var m := await duel()
	await lane(m, 1.71, 5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces(["greaves"])
	var masses := {}
	for p: VoxelPart in RuneTrap.shins_of(f):
		masses[p] = p.mass
	var c := await cast_pair(m, BOOK[id], "nova", f.torso.global_position)
	if windy_paid(c, id, "nova"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ, func(): return notes.has("weighted")), "one real greave receives metal") and t.check(c.hot.size() == 1 and not c.hot[0].cell.is_empty(), "single worn piece"):
			var q: Dictionary = c.hot[0]
			var ad: Dictionary = q.cell.ad
			var p: VoxelPart = q.p
			var ci: int = q.cell.ci
			var cast_id: int = c.get_instance_id()
			var other: VoxelPart = null
			for leg_: VoxelPart in RuneTrap.shins_of(f):
				if leg_ != p:
					other = leg_
			var other_count: int = other.get_meta(&"armor")[0].alive
			var left := int(ad.alive)
			t.check(p in masses and p.mass > float(masses[p]) and notes.plate == p and ad.forge_owner == cast_id, "only the actual plate bears its weight")
			match stop:
				"water":
					pairs_of(m).touch("water", "bolt", q.at)
					t.check(q.cold and p.mass > float(masses[p]), "water hardens it in place")
				"shed":
					f._knock_plate(p, ad, ci, Vector3.RIGHT, 0.0, false)
					f.armor_changed()
				"retire":
					c.retire()
			await Kit.steps(self, roundi(HZ * 0.44))
			if stop == "":
				t.check(notes.has("melted") == whole, "only a whole-piece transmutation strips it")
				t.check(ad.alive == (0 if whole else left), "exactly the intended section remains")
				t.check(notes.has("seam") and (Fire.is_burning(f) or ClothLayer.burning(f)), "native fire on the struck seam")
			elif stop == "water":
				t.check(ad.alive == left and not notes.has("melted") and not notes.has("seam"), "quenched plate did not run")
			else:
				t.check(is_equal_approx(p.mass, float(masses[p])) and not notes.has("melted") and not notes.has("seam"), "no stale heat or mass after release")
			await Kit.steps(self, HZ)
			t.check(not ad.has("forge_owner") and is_equal_approx(p.mass, float(masses[p])), "only the added mass was released")
			t.check(f.alive and int(other.get_meta(&"armor")[0].alive) == other_count, "the other leg is untouched")
	await Kit.close(self, m)
