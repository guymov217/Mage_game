extends "res://tests/flue_kit.gd"


func transmute_bot(pair: String) -> void:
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
			var first := pair == "air+alchemy"
			var glass_floor := pair == "alchemy+ice"
			var offer := func() -> String:
				for row: Dictionary in m.bot._pairs.reasons(me, foe):
					if row.pair == pair:
						return row.form
				return ""
			t.eq(offer.call(), "beam" if first else "bolt", "a distant target")
			foe.vel = axis * 4.1
			t.eq(offer.call(), "" if first else "bolt", "hold a long drill for a still opponent")
			foe.vel = Vector3.ZERO
			foe.ward = true
			t.eq(offer.call(), "", "a front pane stops both")
			foe.ward = false
			foe.pos = me.pos + axis * 5.1
			t.eq(offer.call(), "bolt" if first else "", "drill only the near exposed plate")
			foe.vel = axis * 4.2
			var intercept := "bolt" if first else ("beam" if glass_floor else "wall")
			t.eq(offer.call(), intercept, "intercept a moving rival")
			foe.airborne = true
			t.eq(offer.call(), "bolt" if first else "", "a jump defeats both wall and floor interceptions")
			foe.airborne = false
			foe.pos = me.pos + axis * 2.31
			t.eq(offer.call(), "nova" if first or glass_floor else "burst", "close outranks a crossing")
			foe.ward = true
			t.eq(offer.call(), "", "no close recipe through a Ward")
	await Kit.close(self, m)


func trial_board(m: DuelMatch, pos: Vector3, depth := 0.135) -> Breakable:
	var box := BoxShape3D.new()
	box.size = Vector3(depth, 0.91, 0.72)
	var b := Breakable.make(m.court, "", "stone", pos, 0.0, box, Vector3.ZERO, [], {}, false, 50.0)
	b.has_chunk_model = false
	return b


func close_plate(id: String, mode: String) -> void:
	var m := await duel()
	await lane(m, 1.71, 5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces(["greaves"])
	var c := await cast_pair(m, BOOK[id], "nova", f.torso.global_position)
	if windy_paid(c, id, "nova"):
		var notes: Dictionary = c.told
		var key := "marked_plate" if id == "winnow" else "glazed"
		if t.check(await until(HZ, func(): return notes.has(key)), "actual contacted greave"):
			var p: VoxelPart = notes[key]
			var ad: Dictionary = p.get_meta(&"armor")[0]
			var other: VoxelPart
			for leg_: VoxelPart in RuneTrap.shins_of(f):
				if leg_ != p:
					other = leg_
			var other_count: int = other.get_meta(&"armor")[0].alive
			var left := int(ad.alive)
			t.check(ad.has("forge_owner") and ad.forge_owner == c.get_instance_id(), "exclusive living piece")
			if mode == "undo":
				pairs_of(m).alchemy_contact(p.global_position)
			elif mode == "sound":
				pairs_of(m).touch("sound", "bolt", p.global_position)
			await Kit.steps(self, 28)
			match mode:
				"undo":
					t.check(notes.has("undone") and int(ad.alive) == left, "reversed glyph restores the original cells")
				"sound":
					t.check(notes.has("shattered") and int(ad.alive) < left, "sound breaks the claimed glass")
					if id == "glass_run":
						t.eq(int(ad.alive), 0, "the whole plate became glass")
				"blown":
					t.check(notes.get("plucked") == p and int(ad.alive) == left - 1, "one cell exactly, after normal wear")
			t.check(not ad.has("forge_owner") and f.alive and int(other.get_meta(&"armor")[0].alive) == other_count, "lease released, other leg unchanged")
	await Kit.close(self, m)
