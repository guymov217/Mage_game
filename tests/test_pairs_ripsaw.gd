extends "res://tests/edge_blood_kit.gd"
const ID := "ripsaw"
const ORDER := "blades+blood"


func test_every_ending_in_the_yard() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], ORDER + " endings")
	await forms_on_a_man([ID])


func test_every_ending_on_a_moving_creature() -> void:
	await forms_on_a_beast([ID])
	await blood_beast(ID)


func test_rival_and_ward() -> void:
	await from_the_other_seat([ID])
	await boil_ward(ID)


func test_sleeve_sender_and_bystander() -> void:
	await edge_guard(ID)
	await edge_beast(ID, false)
	await edge_beast(ID, true)


func test_bot_opportunities() -> void:
	await edge_bot(ORDER)


func test_only_the_cut_that_landed_opens_and_life_stops_it() -> void:
	var m := await duel()
	await lane(m, 6.4, 5.0)
	var f := m.wizard(1).f
	var hits := edge_report(m, f, ORDER)
	var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
	if boil_paid(c, ID, "bolt"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.has("ragged")), "a swept edge cut real skin"):
			var s: Dictionary = c.seams.front()
			var p: VoxelPart = s.p
			var cap := Tuning.f("blades.wound_bleed_cap")
			var want := minf(cap, float(s.base) * Tuning.f("blades.serrated_bleed_mult"))
			t.check(hits.size() == 1 and hits[0].p == p and Shares.tissue(hits[0].res, p), "paid blade removed cells on that limb")
			t.check(is_equal_approx(float(s.full), want) and s.pool.active_flow() <= cap, "only the new wound doubles")
			var h: HitEvent = hits[0].h
			var other := HitEvent.new()
			other.point = p.to_global(s.a)
			other.normal = p.global_basis * (s.out as Vector3)
			other.velocity = -other.normal * 11.0
			var axis := (p.global_basis * (s.edge as Vector3)).normalized()
			SpellHits.set_edge(other, axis * 0.32)
			t.check(not Shares.across(s, other, c.cfg.cross_m, c.cfg.cross_cos), "a parallel pass cannot open the seam")
			SpellHits.set_edge(other, axis.cross(other.normal).normalized() * 0.32)
			t.check(Shares.across(s, other, c.cfg.cross_m, c.cfg.cross_cos), "a real crossing at this seam qualifies")
			other.normal *= -1.0
			t.check(not Shares.across(s, other, c.cfg.cross_m, c.cfg.cross_cos), "never count a crossing on the reverse side")
			t.check(h.school == "blades" and h.caster_id == m.wizard(0).f.slot, "the tear retains its author")
			p.bleed += 0.67
			var old := p.bleed - float(s.pool.active_flow())
			var artery := p.artery
			pairs_of(m).touch("life", "heal", p.to_global(s.a))
			t.check(marks.has("sewn") and not p.has_meta(Shares.KEY), "the lip is no longer hooked")
			t.check(is_equal_approx(old, p.bleed) and p.artery == artery, "a neighbouring wound and artery are unchanged")
	await Kit.close(self, m)


func test_other_wounds_clot_independently_and_release_by_owner() -> void:
	var m := await duel()
	var p: VoxelPart = m.wizard(1).f.by_name.shinR
	var q := Shares.new()
	p.set_meta(Shares.KEY, q)
	q.own("blades", 44, 1.0, 0.0)
	q.own("blood", 71, 0.5, 0.5)
	p.bleed = 2.5
	var total := p.bleed_step(0.0, 0.001, 0.0, 0.1, 0.0)
	t.check(is_equal_approx(total, 2.5) and is_equal_approx(p.bleed, 2.35), "only each tagged share has its own clot rate")
	q.separate(p, "blood", 72, true)
	t.check(is_equal_approx(p.bleed, 2.35), "a different cast cannot claim a share")
	q.separate(p, "blades", 44, true)
	t.check(is_equal_approx(p.bleed, 1.35) and q.owns("blood", 71), "remove only the first cast")
	q.separate(p, "blood", 71, false)
	t.check(is_equal_approx(p.bleed, 1.35) and not p.has_meta(Shares.KEY), "retirement never heals the wound")
	await Kit.close(self, m)


func test_earth_blunts_the_real_flying_edge_only_once() -> void:
	var m := await duel()
	await lane(m, 8.2, 5.0)
	var c := await cast_pair(m, BOOK[ID], "bolt", m.wizard(1).f.torso.global_position)
	if boil_paid(c, ID, "bolt") and t.check(not c.thrown.is_empty(), "a swept attack"):
		var p: SolidPieces.Piece = c.thrown.front()
		var marks: Dictionary = c.told
		var prior := p.vel
		pairs_of(m).touch("earth", "bolt", p.pos)
		var after := p.vel
		t.check(marks.has("blunted") and prior.angle_to(after) > 0.51 and after.length() < prior.length(), "Earth bends and slows the teeth")
		pairs_of(m).touch("earth", "bolt", p.pos)
		t.check(p.vel.is_equal_approx(after), "cannot steer it again")
		await Kit.steps(self, HZ)
		t.check(not marks.has("ragged"), "no extra flow from a blunt tooth")
	await Kit.close(self, m)
