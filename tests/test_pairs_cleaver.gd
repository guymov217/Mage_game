extends "res://tests/pair_wave_kit.gd"
## Blades then Earth. Both the cut and the delayed knock come from one paid
## release. The defender can scatter the back or take the fallen stone.
const BATCH := ["cleaver"]
const Flint := preload("res://scripts/duel/pairs/cleaver_art.gd")


func test_every_form_reaches_him() -> void:
	await forms_on_a_man(BATCH)


func test_every_form_on_a_beast() -> void:
	await forms_on_a_beast(BATCH)


func test_the_rival_has_them_too() -> void:
	await from_the_other_seat(BATCH)


func test_air_tears_the_visible_spine_off_the_crest() -> void:
	var heavy := Flint.flying(0.17, 15.0, 0.0, 0.19)
	var bare := Flint.flying(0.17, 15.0, 0.0, 0.19, false)
	t.check(heavy.size() > bare.size() and heavy.slice(0, bare.size()) == bare, "Air leaves the cutting edge intact")
	t.check(bare.any(func(c): return c[2] == Flint.Blade.GOLD), "the Blades enamel remains")
	t.check(heavy.slice(bare.size()).any(func(c): return c[2] == Flint.ROCK[0]), "a dark stone spine peels away")


func test_one_paid_bolt_cuts_then_knocks_the_same_part() -> void:
	var m := await plain()
	await lane(m, 5.0)
	var f := m.wizard(1).f
	var hits := []
	m.court.hits.landed.connect(func(h: HitEvent, who: Fighter, p: VoxelPart, _res: Dictionary) -> void:
		if who == f and h.get_meta(&"pair", "") == "blades+earth":
			hits.append([h, p, Engine.get_physics_frames()]))
	var c := await cast_pair(m, BOOK.cleaver, "bolt", f.torso.global_position)
	if t.check(c != null, "a live Cleaver Bolt"):
		var budget: float = c.budget
		var told: Dictionary = c.told
		t.check(m.casters[0].pool.mana < Tuning.f("mana.max"), "one paid drawing")
		if t.check(await until(2 * HZ, func(): return hits.size() >= 2), "both contacts land"):
			var edge: HitEvent = hits[0][0]
			var stone: HitEvent = hits[1][0]
			t.check(edge.kind == "cut" and stone.kind == "blunt" and stone.school == "earth", "edge then stone")
			t.check(hits[0][1] == hits[1][1] and hits[1][2] > hits[0][2], "the stone follows its own slit")
			t.check(not edge.can_sever and float(edge.get_meta(&"depth_k", 1.0)) <= 0.46, "one shallower edge")
			t.check(edge.momentum() + stone.momentum() <= budget + 0.01, "the full budget is never paid twice")
			t.check(told.get("dropped", 0) == 1, "a single loose back")
			await Kit.steps(self, HZ)
			t.eq(hits.size(), 2, "the fallen chunk cannot score a free blow")
	await Kit.close(self, m)


func test_air_between_cut_and_thud_keeps_the_cut_only() -> void:
	var m := await plain()
	await lane(m, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.cleaver, "bolt", f.torso.global_position)
	if t.check(c != null, "a live Cleaver"):
		var told: Dictionary = c.told
		if t.check(await until(2 * HZ, func(): return told.has("edge")), "a cut can be answered"):
			var art := []
			c.paint(art)
			t.check(not art.is_empty(), "a visible gap precedes the thud")
			var at: Vector3 = c.waiting[0].last
			pairs_of(m).touch("air", "push", at + Vector3.RIGHT * 5.0)
			t.check(not told.has("scattered"), "a distant gust does nothing")
			pairs_of(m).touch("air", "push", at)
			await Kit.steps(self, HZ)
			t.check(told.has("cut") and told.has("scattered"), "a local gust scatters only the back")
			t.check(not told.has("thud") and not told.has("dropped"), "no delayed blow or free stone")
	await Kit.close(self, m)


func test_the_low_ring_can_only_crack_a_fresh_shin_once() -> void:
	var m := await plain()
	await lane(m, 2.6)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.cleaver, "nova", f.torso.global_position)
	if t.check(c != null, "a live Cleaver Nova"):
		var told: Dictionary = c.told
		if t.check(await until(2 * HZ, func(): return told.has("thud")), "the ring's heavy back lands"):
			await Kit.steps(self, 8)
			var p: VoxelPart = told.thud
			t.check(p in RuneTrap.shins_of(f) and p == told.edge, "the ring strikes low")
			t.check(told.has("cracked") and p.fracture == 1 and not p.fractured, "one crack, no free break")
	await Kit.close(self, m)


func test_either_hand_can_use_the_stone_once() -> void:
	for id: String in ["quarry", "throughshot"]:
		var symbols := wide()
		if "barb" not in symbols:
			symbols.append("barb")
		var m := await plain({"book": symbols})
		await lane(m, 5.0)
		var f := m.wizard(1).f
		var c := await cast_pair(m, BOOK.cleaver, "bolt", f.torso.global_position)
		if t.check(c != null, "a paid Cleaver leaves ammunition for " + id):
			var told: Dictionary = c.told
			if t.check(await until(3 * HZ, func(): return told.has("loose")), "the chunk settles"):
				var s: Dictionary = c.laid[0]
				var body: RigidBody3D = s.body
				t.check(body.is_in_group(&"ammo") and body.mass > 1.0, "a loose, heavy rigid body")
				# A knocked-back wizard can drift out of Throughshot's shorter
				# reach while drawing. Step up to the actual settled stone.
				f.teleport((s.at as Vector3).slide(UP) + Vector3.RIGHT * 0.8, true)
				await Kit.steps(self, 20)
				var volley := await rival_casts(m, BOOK[id])
				var detail := "no cast"
				if is_instance_valid(volley):
					detail = "%s+%s %s at %.2f m, %s" % [volley.spec.subject, volley.spec.payload, volley.spec.form,
						volley.ev.tip.distance_to(s.at), volley.told.keys()]
				t.check(is_instance_valid(volley) and volley.told.has("reused") and told.has("reclaimed"),
					id + " uses this very chunk (" + detail + ")")
				await Kit.steps(self, 3)
				t.check(not is_instance_valid(body), "it cannot be taken a second time")
		await Kit.close(self, m)
