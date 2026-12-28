extends "res://tests/mouth_kit.gd"


func kiln_bot(key: String) -> void:
	if key in ["water+alchemy", "alchemy+earth"]:
		await mouth_bot(key)
		return
	var m := await duel({"foe":"bot", "bot_tier":5})
	await lane(m, 8.1, 5.0)
	if t.check(await until(HZ, func(): return m.bot._pairs != null), "real tactical hand"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1), m.casters[1])
		var foe := {"pos":me.pos + Vector3.LEFT * 8.6, "vel":Vector3.ZERO, "slot":0,
			"airborne":false, "down":false, "drawing":false, "ward":false}
		var offer := func() -> String:
			for row: Dictionary in m.bot._pairs.reasons(me, foe, ["burst", "beam", "wall", "bolt"]):
				if row.pair == key:
					return row.form
			return ""
		t.eq(offer.call(), "bolt", "a lone distant piece")
		foe.ward = true
		t.eq(offer.call(), "", "avoid spending into Ward")
		foe.ward = false
		foe.pos = me.pos + Vector3.LEFT * 4.96
		t.eq(offer.call(), "beam", "work a lane")
		foe.vel = Vector3.RIGHT * 4.4
		t.eq(offer.call(), "wall", "cut off a crossing")
		foe.pos = me.pos + Vector3.LEFT * 2.24
		t.eq(offer.call(), "burst", "anchor or pack against a rush")
	await Kit.close(self, m)


func kiln_blow(p: VoxelPart, at: Vector3, kind: String, j: float) -> Dictionary:
	var d := at.direction_to(p.global_position)
	if d.is_zero_approx():
		d = Vector3.RIGHT
	return p.fighter.apply_hit(p, {"impulse":j, "type":kind, "point":at, "dir":d, "axis":Vector3.UP,
		"hardness":0.77, "mass":0.45, "edge":d, "sharpness":0.75, "crush":0.0, "nosever":true})


func kiln_greave(id: String, whole: bool, clay: bool) -> void:
	var m := await duel()
	await lane(m, 5.8, 5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces(["greaves"])
	var foot := foot_of(f)
	t.check(f.armor_cells(["shinL", "shinR"]).on > 0, "wearing actual greaves")
	f.teleport(foot + Vector3.FORWARD * 3.83, true)
	var c := await cast_pair(m, BOOK[id], "rune", foot)
	if windy_paid(c, id, "rune"):
		var notes: Dictionary = c.told
		await Kit.steps(self, HZ)
		f.teleport(foot, true)
		if t.check(await until(HZ, func(): return notes.has("whole" if whole else "patch")), "a surviving real plate after wear"):
			await Kit.steps(self, 9)
			if t.check(c.stains.has(f.get_instance_id()), "exclusive ownership active"):
				var s: Dictionary = c.stains[f.get_instance_id()]
				var p: VoxelPart = s.p
				var a: Dictionary = s.a
				var live: int = a.ad.alive
				t.check(notes.has("sprung") and notes.has("pressure") and p in RuneTrap.shins_of(f), "step and physical contact")
				t.check(a.ad.kiln_cells.size() == (live if whole else 1) and live > 1, "scope stays on one piece")
				var at := p.to_global(s.lp)
				var res := kiln_blow(p, at, "edge", 0.22)
				if clay:
					t.check(res.get("armor_mat", "") == "clay" and notes.has("dent"), "real clay on the incoming edge")
					if whole:
						await Kit.steps(self, ceili(HZ * Tuning.f("combo.clay.sag_s")) + 4)
						t.check(notes.has("sagged") and notes.has("lost_plate") and int(a.ad.alive) == 0, "that one whole piece sags off")
					else:
						pairs_of(m).touch("fire", "bolt", at)
						t.check(notes.has("baked"), "fire reaches the same tile")
						kiln_blow(p, at, "blunt", Tuning.f("combo.clay.bake_J") + 0.23)
						await Kit.steps(self, 3)
						t.check(notes.has("cracked") and not a.ad.on[a.ci], "the baked cell breaks")
				else:
					t.check(res.get("blocked", false) and notes.has("glanced") and not p.stone, "a local shield without full petrification")
					kiln_blow(p, at, "blunt", float(c.cfg.crack_J) + 0.4)
					await Kit.steps(self, 3)
					t.check(notes.has("cracked") and not p.has_meta(&"kiln_skin") and not p.severed, "break off the stone only")
				t.check(not a.ad.has("forge_owner") and not a.ad.has("kiln_cells"), "no stale lease")
	await Kit.close(self, m)


func kiln_reverse(id: String) -> void:
	var m := await duel()
	await lane(m, 7.9, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK[id], "bolt", f.torso.global_position)
	if windy_paid(c, id, "bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ, func(): return notes.has("stained")), "one charged skin"):
			var p: VoxelPart = notes.stained
			var after := p.mass
			var wounds := p.alive_count
			c.unmake(p.global_position, 0.74)
			t.check(notes.has("restored") and not p.has_meta(&"kiln_skin") and p.mass < after, "only the leased load lifts")
			t.eq(p.alive_count, wounds, "reversal never restores lost cells")
	await Kit.close(self, m)


func arc_bead(id: String) -> void:
	var m := await duel()
	await lane(m, 7.93, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK[id], "bolt", f.torso.global_position)
	if windy_paid(c, id, "bolt") and t.check(c.thrown.size() == 1, "one physical bead"):
		var notes: Dictionary = c.told
		var p: SolidPieces.Piece = c.thrown[0]
		var v := p.vel
		t.check(p.g > 0.0 and v.y > c.ev.aim_dir.y * v.length(), "a true shallow lob")
		c.unmake(p.pos, 0.73)
		var turned := p.vel
		c.unmake(p.pos, 0.73)
		t.check(p.vel == turned and v.angle_to(p.vel) > 0.83 and notes.has("deflected"), "one counter-turn")
		await Kit.steps(self, HZ)
		t.check(not notes.has("pressure"), "no hidden hit at the old mark")
	await Kit.close(self, m)


func kiln_wood(m: DuelMatch, where: Vector3, size: Vector3) -> Breakable:
	var box := BoxShape3D.new()
	box.size = size
	var b := Breakable.make(m.court, "", "wood", m.court.to_local(where), 0.0, box, Vector3.ZERO, [], {}, false, 9.0)
	b.has_chunk_model = false
	b.local_box = AABB(-size * 0.5, size)
	return b
