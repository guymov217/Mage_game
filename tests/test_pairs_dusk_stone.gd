extends "res://tests/pair_robe_kit.gd"
const BATCH := ["dusk_stone"]


func test_dusk_stone_all_eight() -> void:
	t.eq(Pairs.forms_of(BOOK.dusk_stone), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "shadow then earth")
	await forms_on_a_man(BATCH)


func test_dusk_stone_trial() -> void:
	await forms_on_a_beast(BATCH)
	await beast_bolt_and_coat("dusk_stone")


func test_dusk_stone_rival() -> void:
	await from_the_other_seat(BATCH)


func _paid(c: Node, form := "bolt") -> bool:
	return t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before
		and c.spec.subject == "shadow" and c.spec.payload == "earth" and c.spec.form == form, "paid " + form)


func test_dusk_stone_facing_ward() -> void:
	var m := await duel()
	await lane(m, 5.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 22)
	var c := await rival_casts(m, BOOK.dusk_stone)
	if _paid(c):
		var marks: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(marks.has("ward") and not marks.has("paid_off"), "ward eats both halves")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func test_dusk_stone_first_stone_at_contact() -> void:
	var m := await duel()
	await lane(m, 6.2)
	var f := m.wizard(1).f
	var hits := []
	m.court.hits.landed.connect(func(h: HitEvent, who: Fighter, limb: VoxelPart, _res: Dictionary) -> void:
		if f == who and h.get_meta(&"pair", "") == "shadow+earth":
			hits.append({"p":limb, "school":h.school, "j":h.momentum(), "kind":h.kind, "sever":h.can_sever}))
	var c := await cast_pair(m, BOOK.dusk_stone, "bolt", f.torso.global_position)
	if _paid(c) and t.check(not c.thrown.is_empty(), "actual wisp on its way"):
		var p: SolidPieces.Piece = c.thrown[0]
		var marks: Dictionary = c.told
		var v := p.vel
		t.check(p.in_flight() and p.school == "shadow" and c.fallen.is_empty(), "no rock in flight")
		pairs_of(m).touch("air","blunt",p.pos)
		t.check(v.is_equal_approx(p.vel) and not marks.has("scattered"), "the gust found nothing")
		if t.check(await until(HZ, func(): return marks.has("stone") and hits.size() > 0), "an actual blunt landing"):
			t.check(hits.size() == 1 and hits[0].p == marks.stone and hits[0].kind == "blunt" and hits[0].school == "earth", "only the forming stone lands")
			t.check(not hits[0].sever and hits[0].j <= c.budget * Tuning.f("combo.payload_share") + 0.01, "payload bound")
			if t.check(c.fallen.size() == 1, "a real piece fell"):
				var rock: SolidPieces.Piece = c.fallen[0].piece
				t.check(rock.id == marks.formed and rock.school == "earth" and not rock.in_flight(), "matter born after impact")
				pairs_of(m).touch("air","blunt",rock.pos)
				t.check(marks.has("scattered") and rock.vel.slide(UP).length() > 1.0, "wind can shift the fallen stone")
				await Kit.steps(self, HZ / 2)
				t.eq(hits.size(), 1, "a loose stone cannot apply the blow twice")
	await Kit.close(self, m)


func test_dusk_stone_light_turns_only_once() -> void:
	var m := await duel()
	await lane(m, 8.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.dusk_stone, "bolt", f.torso.global_position)
	if _paid(c) and t.check(not c.thrown.is_empty(), "wisp in the open"):
		var marks: Dictionary = c.told
		var p: SolidPieces.Piece = c.thrown[0]
		var v := p.vel
		pairs_of(m).touch("light","blunt",p.pos)
		t.check(marks.has("turned") and c.look.bright and p.vel.angle_to(v) > 0.1, "light bends the real trajectory")
		var changed := p.vel
		pairs_of(m).touch("light","blunt",p.pos)
		t.check(changed.is_equal_approx(p.vel), "another ray does not turn it back")
		await Kit.steps(self, HZ)
		t.check(not marks.has("stone") and not marks.has("paid_off"), "the original target was missed")
	await Kit.close(self, m)


func test_dusk_stone_one_core_across_the_wall() -> void:
	var m := await duel()
	await lane(m, 9.4)
	var a := m.wizard(0).f.torso.global_position
	var b := m.wizard(1).f.torso.global_position
	var c := await cast_pair(m, BOOK.dusk_stone, "wall", a.lerp(b,0.47).slide(UP))
	if _paid(c,"wall"):
		var marks: Dictionary = c.told
		await Kit.steps(self, HZ)
		if t.check(is_instance_valid(c) and not c.posts.is_empty(), "open lane to a smoke gate"):
			var art := []
			c.paint(art)
			t.check(art.size() > 80, "black gate and dark cores")
			var first := stone_at(m, m.wizard(0).f.torso.global_position)
			if t.check(first != null and await until(HZ, func(): return marks.has("stopped")), "gate stops an actual stone"):
				t.check(not first.in_flight() and c.posts.is_empty() and marks.stopped == first.id, "the whole gate spent its core")
				var next := stone_at(m,m.wizard(0).f.torso.global_position)
				if t.check(next != null, "second opposing stone"):
					var passer: Vector3 = next.pos
					var v := (a - b).slide(UP).normalized()
					var beyond := float(a.distance_to(b)) * 0.65
					t.check(await until(HZ, func(): return (next.pos - passer).dot(v) > beyond), "next shot crosses the empty lane")
					t.eq(marks.stopped, first.id, "no extra free interception")
	await Kit.close(self, m)


func test_dusk_stone_leave_the_drop() -> void:
	var m := await duel()
	await lane(m, 1.5)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.dusk_stone, "burst", f.torso.global_position)
	if _paid(c,"burst"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.has("warning")), "the falling grit advertises the landing"):
			var target: Vector3 = marks.warning
			f.teleport(target.slide(UP) + Vector3.FORWARD * 3.2, true)
			t.check(await until(HZ, func(): return marks.has("miss")), "the rock drops at the remembered point")
			t.check(not marks.has("paid_off") and (marks.miss - target).slide(UP).length() < 0.21, "it never follows the evader")
	await Kit.close(self, m)


func test_dusk_stone_solid_tower() -> void:
	var m := await lab_match(BOOK.dusk_stone)
	await lane(m, 11.6)
	var a := m.wizard(0).f.torso.global_position
	var b := m.wizard(1).f.torso.global_position
	var c := await cast_pair(m, BOOK.dusk_stone, "raise", a.lerp(b,0.45).slide(UP))
	if _paid(c,"raise"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ,func(): return marks.has("cover")), "solid pillar only in a clear space"):
			var mid: Vector3 = marks.cover + UP
			var along := (b - a).slide(UP).normalized()
			await Kit.steps(self, 3)
			t.check(not c.sees(mid - along, mid + along), "tower casts a real world ray shadow")
			c.retire()
			await Kit.steps(self, 4)
			var req := PhysicsRayQueryParameters3D.create(mid - along, mid + along, VoxelPart.LAYER_WORLD)
			t.check(m.court.get_world_3d().direct_space_state.intersect_ray(req).is_empty(), "cover collision goes away with the spell")
	await Kit.close(self, m)



func test_dusk_stone_bot() -> void:
	var m := await duel({"foe":"bot", "bot_tier":5})
	await lane(m, 9.0)
	if t.check(await until(HZ, func(): return m.bot._pairs != null), "live rival book"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1), m.casters[1])
		var foe := {"pos":m.wizard(0).f.torso.global_position, "slot":0, "ward":false,
			"airborne":false, "down":false, "drawing":false, "vel":Vector3.ZERO}
		var offered := func(): return m.bot._pairs.reasons(me, foe, ["bolt"]).any(func(r): return r.pair == "shadow+earth")
		t.check(offered.call(), "distant planted target")
		foe.vel = Vector3.FORWARD * 5.0
		t.check(not offered.call(), "do not rely on a stationary ambush when the target runs")
		foe.ward = true
		foe.drawing = false
		foe.vel = Vector3.ZERO
		t.check(not offered.call(), "respect Ward")
	await Kit.close(self, m)
