extends "res://tests/canal_kit.gd"
const ID := "laminar"
const ORDER := "water+arcane"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], ORDER + " endings")
	await forms_on_a_man([ID])


func test_all_endings_on_a_moving_toad() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_other_seat_and_real_ward() -> void:
	await from_the_other_seat([ID])
	await canal_ward(ID)


func test_coat_sender_identity_and_bystander() -> void:
	await canal_sleeve(ID)
	await canal_beast(ID, false)
	await canal_beast(ID, true)


func test_bot_opportunities() -> void:
	await canal_bot(ORDER)


func test_paid_rod_keeps_its_impulse_over_distance_and_leaves_no_pool() -> void:
	var spent := []
	for gap: float in [4.9, 9.8]:
		var m := await duel()
		await lane(m, gap, 5.0)
		var f := m.wizard(1).f
		var parts := []
		m.court.hits.landed.connect(func(h: HitEvent, who: Fighter, p: VoxelPart, _res: Dictionary) -> void:
			if who == f and h.get_meta(&"pair", "") == ORDER:
				parts.append(p))
		var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
		if canal_paid(c, ID, "bolt"):
			var marks: Dictionary = c.told
			var budget: float = c.budget
			var given: Dictionary = c._given
			if t.check(await until(HZ, func(): return marks.has("through") and not parts.is_empty()), "real skin contact opens a continuation"):
				var p: VoxelPart = parts.front()
				t.check(float(Matter.current.read(p).wet) > 0.0 and marks.has("drenched"), "the struck part is wet")
				spent.append(float(given[f.get_instance_id()]) / budget)
			await Kit.steps(self, HZ)
			t.check(parts.size() == 1 and not marks.has("second"), "never re-enter the first body")
			t.check(pairs_of(m).water_floor.pools.is_empty() and not pairs_of(m).soaked(foot_of(f)), "the rod leaves no floor resource")
		await Kit.close(self, m)
	t.check(spent.size() == 2 and is_equal_approx(spent[0], 1.0) and is_equal_approx(spent[0], spent[1]), "same fraction of paid power, near and far")


func test_only_one_extra_foe_is_pierced_in_the_same_lane() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	# This fixture isolates line geometry. The ordinary sweep above keeps
	# the toad AI moving. No synthetic hit, direct launch or health edits.
	a.stagger = 8.0
	var start := d.player()
	var dir := (a.pos() - start).slide(UP).normalized()
	var at := a.pos()
	var front := d.spawn(a.cid, at - dir * 2.18)
	var rear := d.spawn(a.cid, at + dir * 2.18)
	if not t.check(is_instance_valid(front) and is_instance_valid(rear), "three real bodies"):
		await shut(d)
		return
	front.stagger = 8.0
	rear.stagger = 8.0
	var counts := [front.visual.cell_count(), a.visual.cell_count(), rear.visual.cell_count()]
	var ids := [front.get_instance_id(), a.get_instance_id(), rear.get_instance_id()]
	var c := await cast_at(d, a, BOOK[ID])
	if canal_paid(c, ID, "bolt"):
		var marks: Dictionary = c.told
		var given: Dictionary = c._given
		var budget: float = c.budget
		await Kit.steps(self, 2 * HZ)
		t.check(marks.get("front") == ids[0] and marks.get("second") == ids[1], "swept continuation reaches the next body in order")
		t.check(given.size() == 2 and not given.has(ids[2]), "the third foe is protected")
		t.check(is_equal_approx(float(given.get(ids[1], 0.0)), budget * Tuning.f("combo.payload_share")), "the second target pays only the payload share")
		t.check(front.visual.cell_count() < counts[0] and a.visual.cell_count() < counts[1] and rear.visual.cell_count() == counts[2], "two actual losses and a clean third target")
	await shut(d)


func test_space_collapses_the_tail_after_real_contact() -> void:
	var m := await duel()
	await lane(m, 6.8, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
	if canal_paid(c, ID, "bolt"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.has("through")), "the front opened"):
			if t.check(is_instance_valid(c) and not c.tails.is_empty(), "the continuation is live"):
				var point: Vector3 = c.tails[0].pos
				pairs_of(m).touch("space", "bolt", point)
				t.check(marks.has("unbound") and c.tails.is_empty() and marks.has("pool"), "Space collapses the extra contact")
				var pile: Dictionary = pairs_of(m).water_floor.take(marks.get("pool", foot_of(f)), 0.51)
				t.check(not pile.is_empty() and float(pile.left) > 0.0 and pairs_of(m).water_floor.pools.is_empty(), "collapsed water can be picked up exactly once")
	await Kit.close(self, m)


func test_ice_deflects_and_breaks_the_live_rod() -> void:
	var m := await duel()
	await lane(m, 8.9, 5.0)
	var c := await cast_pair(m, BOOK[ID], "bolt", m.wizard(1).f.torso.global_position)
	if canal_paid(c, ID, "bolt") and t.check(not c.thrown.is_empty(), "a real rod in flight"):
		var p: SolidPieces.Piece = c.thrown[0]
		var prior := p.vel
		var marks: Dictionary = c.told
		pairs_of(m).touch("ice", "bolt", p.pos)
		t.check(prior.angle_to(p.vel) > 0.55 and marks.has("ice_lance"), "Ice changes direction visibly")
		await Kit.steps(self, HZ)
		t.check(marks.has("shattered") and not marks.has("through") and not marks.has("drenched"), "shards cannot continue as a water jet")
	await Kit.close(self, m)


func test_a_caught_bolt_cannot_be_cancelled_by_the_old_cast() -> void:
	var m := await lab_match(BOOK.catcher, {"foe": "still", "pairs_both_seats": true})
	await lane(m, 8.0, 5.0)
	var me := m.wizard(0).f
	var other := m.wizard(1).f
	var spot := foot_of(me).lerp(foot_of(other), 0.23)
	var sentry := await cast_pair(m, BOOK.catcher, "raise", spot)
	if t.check(_story_receipt(sentry, "catcher", "raise") and not sentry.mitts.is_empty(), "a genuine paid shoulder sentry"):
		var state: Dictionary = sentry.told
		var c := await rival_casts(m, BOOK[ID], "bolt")
		if canal_paid(c, ID, "bolt") and t.check(not c.thrown.is_empty(), "the other hand paid for a travelling body"):
			var p: SolidPieces.Piece = c.thrown[0]
			var first := p.id
			var notes: Dictionary = c.told
			if t.check(await until(HZ, func(): return p.has_meta(&"catcher_hold")), "the same body reached the sentry"):
				pairs_of(m).touch("space", "blunt", p.pos)
				t.check(p.in_flight() and p.has_meta(&"catcher_hold"), "the old payload no longer reacts")
				c.retire()
				t.check(p.in_flight() and p.has_meta(&"catcher_hold"), "the old owner cannot retire a held shot")
				t.check(await until(HZ, func(): return state.get("sent_back", -1) == first), "the original body travelled back")
				t.check(p.caster == me and not notes.has("paid_off"), "no stale pair wound")
	await Kit.close(self, m)
