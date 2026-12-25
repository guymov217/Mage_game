extends "res://tests/pair_kit.gd"
## The unique pairs in a real offline duel, without the School Lab: either seat, a book that holds them, the duel's own limits.
## The ordinary duel of seven schools holds no pair and nothing of theirs is in its court.
const BOOK := {"wildfire": ["Y", "M"], "firewild": ["M", "Y"], "lifeline": ["heart", "C"], "bonesetter": ["C", "heart"],
	"prism": ["plus", "triangle"], "snowblind": ["triangle", "plus"], "brand": ["horseshoe", "M"], "splinter": ["three_arcs", "triangle"]}
const EXTRA := ["Y", "heart", "C", "plus", "horseshoe", "three_arcs"]


static func wide() -> Array:
	var out := GlyphBank.mvp_symbols()
	for sym: String in EXTRA:
		if sym not in out:
			out.append(sym)
	return out


func duel(o := {}) -> DuelMatch:
	var opts := {"school_lab": false, "party": false, "foe": "still", "book": wide()}
	opts.merge(o, true)
	return await lab_match([], opts)


func _voxels(f: Fighter) -> int:
	var n := 0
	for p: VoxelPart in f.parts:
		if is_instance_valid(p) and not p.severed:
			n += p.alive_count
	return n


func test_the_ordinary_duel_holds_no_pair() -> void:
	t.eq(Pairs.in_book(GlyphBank.mvp_symbols(), Tuning.arr("duel.forms")), [], "the seven schools make no unique pair")
	t.eq(Pairs.in_book(wide(), Tuning.arr("duel.forms")).size(), 8, "the wide book holds the eight that a duel can draw")
	for o: Dictionary in [{"book": []}, {"book": wide(), "ranked": true}, {"book": wide(), "cup": true}]:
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
			var fastest := 0.0
			var told := {}
			for k in 2 * HZ:
				await get_tree().physics_frame
				if is_instance_valid(c):
					told = c.told
				if not victim.alive or not is_instance_valid(victim.torso):
					break
				fastest = maxf(fastest, victim.torso.linear_velocity.slide(UP).length())
			var play: Dictionary = Tuning.value("pairs.play")
			t.check(J > 0.0 and J <= float(play.max_J), "%s: within the duel's own limit: %.0f N s" % [id, J])
			t.check(fastest > 0.7, "%s from seat %d moves the other: %.1f m/s" % [id, slot, fastest])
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
