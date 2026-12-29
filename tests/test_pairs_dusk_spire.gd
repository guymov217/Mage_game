extends "res://tests/aperture_kit.gd"
const ID := "dusk_spire"
const ORDER := "size+shadow"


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
	await aperture_bot(ORDER)
	await friendly_flue(ID, ORDER)


func test_real_moving_target() -> void:
	await moving_aperture(ID, ORDER)


func test_height_and_counters() -> void:
	for mode: String in ["near", "reverse", "light", "size", "air"]:
		var m := await lab_match(BOOK[ID])
		await lane(m, 2.16 if mode == "near" else 10.6, 5.0)
		var f := m.wizard(1).f
		var hits := gravity_hits(m, f, ORDER)
		var aim := f.torso.global_position
		var c := await small_cast(m, ID, aim) if mode == "reverse" else await cast_pair(m, BOOK[ID], "bolt", aim)
		if windy_paid(c, ID, "bolt"):
			var notes: Dictionary = c.told
			if t.check(await until(HZ, func(): return notes.has("bloom")), "column after delivery"):
				await Kit.steps(self, 42)
				var q: Dictionary = c.plumes[0]
				var h: float = c.height(q)
				t.eq(c.reverse, mode == "reverse", "real Size orientation")
				var cubes := []
				c.paint(cubes)
				var top := 0.0
				for cube: Array in cubes:
					if cube[3] == 0.0 and cube[1]>0.8:
						top = maxf(top, cube[0].y-q.at.y+cube[1]*0.5)
				t.check(cubes.size()>20 and is_equal_approx(top, h), "opaque core matches the sight ceiling")
				print("DUSK ", mode, " travel ", c.reached_m, " height ", h)
				t.check(hits.size() == 1 and notes.has("pressure") and not f.has_meta(&"measure_owner"), "one paid blow, unchanged body")
				var p: Vector3 = q.at+UP*1.6
				var a := p-Vector3.RIGHT*2.0
				var b := p+Vector3.RIGHT*2.0
				if mode in ["near", "reverse"]:
					t.check(h>0.75 and h<1.35 and not c.home.obscures(a, b) and c.home.obscures(a-UP, b-UP), "waist high only")
				else:
					t.check(h>5.0 and c.home.obscures(a, b) and c.home.obscures(b, a), "cuts both ways")
					t.check(not c.obscures(a+UP*h, b+UP*h) and not c.obscures(a+Vector3.BACK, b+Vector3.BACK), "over or around")
					t.check(c.obscures(p-UP*2, p+UP*h) and not c.obscures(a, b+UP*h*2.5), "vertical and sloping slab")
					c.home.touch(mode, "", p+Vector3.BACK*4.0)
					t.check(c.obscures(a, b), "miss leaves the screen intact")
					c.home.touch(mode, "", p)
					t.check(not c.home.obscures(a, b) and c.home.obscures(a-UP, b-UP) == (mode == "size"), "only contraction leaves low smoke")
		await Kit.close(self, m)


func test_trace_and_free_flight() -> void:
	var m := await duel()
	await lane(m, 9.0, 5.0)
	var writer := m.wizard(0)
	var reader := m.wizard(1)
	var eyes := BotEyes.new(0.0)
	var cam: MagisterCam = m.inputs[0].cam
	var centre := foot_of(writer.f).lerp(foot_of(reader.f), 0.5)
	t.check(eyes.visible(cam, reader.f.head.global_position), "clear before launch")
	var c := await cast_pair(m, BOOK[ID], "wall", centre)
	if windy_paid(c, ID, "wall"):
		await Kit.steps(self, HZ+36)
		aim_at(m, reader.f.torso.global_position)
		t.check(c.lasting and c.plumes.size() == 5 and not eyes.visible(cam, reader.f.head.global_position), "one curtain masks bot sight")
		var seen := []
		var sample := func():
			if m.inputs[0].drawing and is_instance_valid(m.inputs[0].trace):
				seen.append(not m.court.can_read_trace(reader, writer) and m.court.can_read_trace(writer, writer))
		get_tree().physics_frame.connect(sample)
		var shot := await cast_pair(m, BOOK.iron_edge, "bolt", reader.f.torso.global_position)
		get_tree().physics_frame.disconnect(sample)
		t.check(seen.has(true), "real follow-up pen hidden only from rival")
		if windy_paid(shot, "iron_edge", "bolt"):
			var notes: Dictionary = shot.told
			t.check(await until(HZ, func():return notes.has("paid_off")) and is_instance_valid(c) and c.obscures(writer.tip(), reader.f.torso.global_position), "paid second projectile crossed live smoke")
		await Kit.steps(self, 4*HZ)
		t.check(not is_instance_valid(c) and m.court.can_read_trace(reader, writer) and eyes.visible(cam, reader.f.head.global_position), "retired and clear")
	await Kit.close(self, m)


func test_walk_through() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m, 9.0, 5.0)
	var f := m.wizard(0).f
	var centre := foot_of(f).lerp(foot_of(m.wizard(1).f), 0.4)
	var c := await cast_pair(m, BOOK[ID], "raise", centre)
	if windy_paid(c, ID, "raise"):
		await Kit.steps(self, HZ+30)
		aim_at(m, m.wizard(1).f.torso.global_position)
		var x: float = c.plumes[0].at.x
		m.inputs[0].move_axis = Vector2(0, 1)
		t.check(await until(2*HZ, func():return c.obscures(f.head.global_position, f.head.global_position)), "inside")
		t.check(await until(HZ, func():return f.head.global_position.x>x+1.0), "walk out the other side")
		m.inputs[0].move_axis = Vector2.ZERO
		t.check(not c.home.blinded(f) and not c.obscures(f.head.global_position, m.wizard(1).tip()), "clear beyond")
	await Kit.close(self, m)


func test_held_ray() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m, 8.0, 5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m, f, ORDER)
	var c := await cast_pair(m, BOOK[ID], "beam", f.torso.global_position)
	if windy_paid(c, ID, "beam"):
		await Kit.steps(self, 60)
		var cubes := []
		c.paint(cubes)
		t.check(cubes.size()>100, "visible held ray")
		t.check(c.held >= 0.48 and not c.jet.is_empty() and c.plumes.size() >= 5, "sustained paid ray deposits a seam")
		t.check(hits.size() == 1 and c.used.size() == 1 and f.stagger <= 0.0, "one short check")
		m.court.caster.unpress(m.court.caster.wand_hand())
		await Kit.steps(self, 6)
		t.check(c.jet.is_empty() and c.held<0.0 and not c.plumes.is_empty(), "smoke outlives the ray")
	await Kit.close(self, m)


func test_reclaimed_receiver() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var w := _watch_sweep(pairs_in(d), d.caster, a, ID, "bolt")
	var receipts := []
	d.impact_landed.connect(func(_h: HitEvent, beast: Creature, _part: VoxelPart, result: Dictionary, trial: int):
		if beast == a and trial == w.trial and not result.is_empty():
			receipts.append(trial)
			a.memory["summoner"] = d.caster.wizard.f.slot)
	var c := await cast_at(d, a, BOOK[ID])
	if _paid_sweep(w, d.caster, c, ID):
		var notes: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(not receipts.is_empty() and not notes.has("pressure") and not notes.has("checked") and not notes.has("bloom"), "owner changed at real receipt, no rider")
	await shut(d)


func test_screen_projection() -> void:
	await distinct_walls([ID, "dark_slit", "rolling_smoke"])


func test_refused_bolt() -> void:
	var m := await lab_match(BOOK[ID], {"foe":"still"})
	await lane(m, 10.75, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
	if windy_paid(c, ID, "bolt") and t.check(c.thrown.size() == 1, "one real carrier"):
		var p: SolidPieces.Piece = c.thrown[0]
		var notes: Dictionary = c.told
		var waiting: Dictionary = c._measure_hits.waiting
		var receipt := {}
		m.court.solid.contacted.connect(func(piece: SolidPieces.Piece, hit: Dictionary):
			if piece == p and hit.get("fighter") == f and waiting.size() == 1:
				receipt["hit"] = waiting.keys()[0]
				f.untouchable = true)
		m.court.hits.landed.connect(func(h: HitEvent, target: Fighter, _part: VoxelPart, result: Dictionary):
			if target == f and receipt.get("hit") == h:
				receipt["denied"] = result.is_empty() or result.get("blocked", false))
		await Kit.steps(self, HZ)
		f.untouchable = false
		t.check(receipt.get("denied", false) and not notes.has("pressure") and not notes.has("checked") and not notes.has("bloom"), "real refusal leaves no effect")
	await Kit.close(self, m)


func test_paid_counters_cut_a_window() -> void:
	for answer: String in ["thermal", "snuffer"]:
		var m := await duel()
		await lane(m, 9.0, 5.0)
		var f := m.wizard(1).f
		var centre := foot_of(m.wizard(0).f).lerp(foot_of(f), 0.5)
		var c := await cast_pair(m, BOOK[ID], "wall", centre)
		if windy_paid(c, ID, "wall"):
			await Kit.steps(self, HZ+18)
			var a := m.wizard(0).tip()
			var b := f.torso.global_position
			var notes: Dictionary = c.told
			t.check(c.obscures(a, b), "actual curtain before counter")
			var next := await cast_pair(m, BOOK[answer], "bolt", b if answer == "thermal" else centre)
			if windy_paid(next, answer, "bolt"):
				var kind := "lit" if answer == "thermal" else "scattered"
				t.check(await until(HZ, func():return notes.has(kind)) and is_instance_valid(c) and not c.obscures(a, b) and not c.plumes.is_empty(), answer+" opened the touched lane only")
		await Kit.close(self, m)


func test_mantle_follows_and_retires() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m, 8.0, 5.0)
	var me := m.wizard(0).f
	var c := await cast_pair(m, BOOK[ID], "imbue", m.wizard(1).f.torso.global_position, 0.16)
	if windy_paid(c, ID, "imbue") and t.check(c.plumes.size() == 1, "one mantle"):
		var origin: Vector3 = c.plumes[0].at
		var first := me.torso.global_position
		m.inputs[0].move_axis = Vector2(0, 1)
		await Kit.steps(self, 72)
		m.inputs[0].move_axis = Vector2.ZERO
		var cubes := []
		c.paint(cubes)
		t.check(cubes.size()>80 and me.torso.global_position.x>first.x+0.5, "walking coat")
		t.check(c.plumes.size() == 1 and c.plumes[0].at.x>origin.x+0.5 and c.plumes[0].at.x<me.torso.global_position.x, "screen follows behind")
		c.retire()
		t.check(c.plumes.is_empty() and not c.is_in_group(&"pair_conceals_trace") and c.coat <= 0.0, "zone eviction")
	await Kit.close(self, m)


func test_boss_keeps_control() -> void:
	var d := await room("pot_heart")
	var a: Creature = d.active[0]
	var w := _watch_sweep(pairs_in(d), d.caster, a, ID, "bolt")
	var c := await cast_at(d, a, BOOK[ID])
	if t.check(a.boss and not w.is_empty(), "real boss") and _paid_sweep(w, d.caster, c, ID):
		var notes: Dictionary = c.told
		t.check(await until(2*HZ, func():return notes.has("pressure")), "pressure after boss receipt")
		t.check(a.alive and not notes.has("checked") and not a.has_meta(&"measure_owner"), "no stagger or resize")
	await shut(d)
