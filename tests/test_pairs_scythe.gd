extends "res://tests/pair_wave_kit.gd"
## The flat blade is broad across its path and thin in height. All play tests
## pay for it through the same draw, aim and release as a player.
const BATCH := ["scythe"]
const Strip := preload("res://scripts/duel/pairs/scythe_lane.gd")
const Wind := preload("res://scripts/duel/pairs/scythe_art.gd")
const Line := preload("res://scripts/duel/pairs/cord.gd")


func test_every_form_reaches_him() -> void:
	await forms_on_a_man(BATCH)


func test_every_form_on_a_beast() -> void:
	await forms_on_a_beast(BATCH)


func test_the_rival_has_them_too() -> void:
	await from_the_other_seat(BATCH)


func test_plane_catches_a_twisted_arm_and_leaves_space_above_and_below() -> void:
	var origin := Vector3(0.0, 1.0, 0.0)
	var s := Strip.new(origin, origin + Vector3.FORWARD * 0.28, 1.5, 0.034, origin)
	var ext := Vector3(0.09, 0.26, 0.08)
	var pos := Vector3(1.28, 1.14, -0.11)
	var arm := Transform3D(Basis(Vector3.FORWARD, 0.59), pos)
	t.check(s.box(arm, ext).is_finite(), "a real crossing towards the far tip")
	t.check(not s.box(arm.translated(UP * 0.48), ext).is_finite(), "jump clears the plane")
	t.check(not s.box(arm.translated(-UP * 0.58), ext).is_finite(), "crouch under it")
	t.check(not s.box(arm.translated(Vector3.RIGHT), ext).is_finite(), "a bounded width")
	var cord := Line.new()
	for i in Line.N:
		cord.pos.append(Vector3(-1.25, 0.07 * i, -0.16))
		cord.vel.append(Vector3.ZERO)
	var knot := s.segment(cord.pos[0], cord.pos[-1])
	t.check(knot.is_finite() and absf(knot.y - 1.0) < 0.04, "both knots outside but the cord crosses the plane")
	cord.free()
	var out := []
	Wind.crescent(out, origin, Vector3.FORWARD, 1.5, 0.12)
	t.check(out.all(func(row): return absf(row[0].y - 1.0) < 0.001), "one level cutting edge")
	t.check(out.any(func(row): return row[0].x > 1.46 and row[2] == Wind.GOLD), "gold at the wingtip")
	t.check(out.any(func(row): return row[2] == Wind.MINT), "mint trailing vanes")


func test_the_wing_mows_when_the_core_misses_and_earth_can_strip_it() -> void:
	for counter in [false, true]:
		var m := await plain()
		await lane(m, 7.0)
		var me := m.wizard(0).f
		var f := m.wizard(1).f
		var way := foot_of(me).direction_to(foot_of(f))
		var side := way.cross(UP)
		var hits := []
		m.court.hits.landed.connect(func(h: HitEvent, who: Fighter, p: VoxelPart, _res: Dictionary) -> void:
			if who == f and h.get_meta(&"pair", "") == "blades+air":
				hits.append([p, h]))
		var c := await cast_pair(m, BOOK.scythe, "bolt", f.torso.global_position + side * 0.9)
		if t.check(c != null and not c.flights.is_empty(), "a paid, wide crescent"):
			var told: Dictionary = c.told
			var budget: float = c.budget
			if counter:
				var shot: Dictionary = c.flights[0]
				var before: Vector3 = shot.d
				pairs_of(m).touch("earth", "blunt", shot.at + UP * 4.0)
				t.check(not told.has("blunted"), "Earth at the wrong height misses")
				pairs_of(m).touch("earth", "blunt", shot.at)
				t.check(told.has("blunted") and shot.half < 0.3 and before.dot(shot.d) < 0.93, "Earth tears and turns the wide edge")
			else:
				t.check(await until(2 * HZ, func(): return told.has("mown")), "a wing cuts away from the centre ray")
				await Kit.steps(self, 25)
				var j := 0.0
				var seen := {}
				for hit: Array in hits:
					var h: HitEvent = hit[1]
					t.check(not seen.has(hit[0]) and not h.can_sever and h.kind == "cut", "one shallow cut per part")
					seen[hit[0]] = true
					j += h.momentum()
				t.check(j > 0.0 and j <= budget + 0.01, "all contacts share a single budget")
		await Kit.close(self, m)


func test_hem_and_cord_drop_and_the_blade_keeps_going() -> void:
	var m := await plain()
	await lane(m, 7.0)
	var me := m.wizard(0).f
	var f := m.wizard(1).f
	var way := foot_of(me).direction_to(foot_of(f))
	var mid := me.torso.global_position.lerp(f.torso.global_position, 0.49)
	var mount := Node3D.new()
	mount.name = "BannerScytheProbe"
	m.court.add_child(mount)
	var silk := MeshInstance3D.new()
	var cloth := QuadMesh.new()
	cloth.size = Vector2(1.32, 1.67)
	cloth.material = StandardMaterial3D.new()
	cloth.material.resource_name = "cloth@5"
	silk.mesh = cloth
	mount.add_child(silk)
	silk.global_transform = Transform3D(Basis.looking_at(way), mid)
	var c := await cast_pair(m, BOOK.scythe, "bolt", f.torso.global_position)
	if t.check(c != null, "the player casts at a cloth in front of the rival"):
		var told: Dictionary = c.told
		var strand := Line.new()
		var a := mid + way.cross(UP) * 0.94
		strand.from_fn = func(): return a - UP * 0.89
		strand.to_fn = func(): return a + UP * 0.91
		c.add_child(strand)
		strand.set_process(false)
		strand.reach = 1.0
		for i in Line.N:
			strand.pos[i] = (a - UP * 0.89).lerp(a + UP * 0.91, float(i) / (Line.N - 1))
		var cross := Strip.new(mid - way * 0.37, mid + way * 0.37, 1.5, 0.034, mid)
		c.fabric._strand(c, cross, strand)
		t.check(not strand.alive() and told.has("cord"), "a real rope parts and both halves fall")
		t.check(await until(2 * HZ, func(): return told.has("mown")), "the blade carries on past soft material")
		t.check(told.has("hem") and silk.mesh != cloth, "the top remains attached and the hem comes free")
		t.check(cloth.size == Vector2(1.32, 1.67), "the shared source mesh stays intact")
	await Kit.close(self, m)


func test_the_brim_guards_only_from_above() -> void:
	var m := await lab_match(BOOK.scythe)
	await lane(m, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.scythe, "imbue", f.torso.global_position, 0.16)
	if t.check(c != null and c.coat > 0.0, "a paid wheel over the hat"):
		var at: Vector3 = c.halo
		var low := SolidPieces.Piece.new()
		low.caster = f
		low.pos = at - UP * 0.45 + Vector3.RIGHT
		t.check(c.cross_piece(low, Vector3.LEFT * 2.0).is_empty(), "nothing intercepts a horizontal shot below it")
		var told: Dictionary = c.told
		var p := SpellPhysics.bolt({"cast": 991, "school": "earth", "from": at + UP * 1.35,
			"to": at, "size": "medium", "charge": 1.0, "caster": f, "draw": false, "speed": 12.0, "J": 19.0})
		t.check(p != null and await until(HZ, func(): return told.has("burst_coat")), "a real descending projectile spends the disc")
		t.check(p != null and not p.in_flight(), "the projectile was intercepted before the hat")
	await Kit.close(self, m)
