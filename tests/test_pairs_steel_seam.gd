extends "res://tests/barbed_kit.gd"
const ID := "steel_seam"
const ORDER := "blades+alchemy"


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
	# Keep the hand in reach at impact, after both stances settle.
	await _wind_cloth(ID, true, true)
	await _wind_cloth(ID, false, true)
	await windy_beast(ID, false)
	await windy_beast(ID, true)


func test_bot_opportunities() -> void:
	await barbed_bot(ORDER)
	await friendly_flue(ID, ORDER)


func test_real_cut_gains_mass_and_metal_then_returns_to_normal() -> void:
	const Pulse := preload("res://scripts/duel/pairs/pulse_arc.gd")
	var m := await duel()
	await lane(m, 6.37, 5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m, f, ORDER)
	var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
	if windy_paid(c, ID, "bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ, func(): return notes.has("sewn")), "a paid crescent hit a live part"):
			var q: Dictionary = c.stitches[0]
			var p: VoxelPart = q.p
			var before := p.mass
			var sites := []
			c.iron_sites(sites, null)
			t.check(hits.size() == 1 and hits[0].part == p and hits[0].h.kind == "cut", "single cutting body")
			t.check(q.kg > 0.0 and sites.size() == 1 and sites[0].f == f and sites[0].at.is_equal_approx(p.to_global(q.a)), "weight and magnetic site follow the actual cut")
			t.check(Pulse.conductive(c, f) and c.iron_wet(f), "a real arc has an entry")
			pairs_of(m).alchemy_contact(p.to_global(q.a))
			t.check(notes.has("undone") and not p.has_meta(&"ord_steel_stitch"), "reverse strips the local mail")
			t.check(is_equal_approx(before - p.mass, q.kg) and not c.iron_wet(f), "only the extra weight and conduction are removed")
			t.check(f.alive, "wearer lives")
	await Kit.close(self, m)


func test_only_fresh_delta_is_held_and_healing_wins() -> void:
	var m := await duel()
	await lane(m, 6.4, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
	if windy_paid(c, ID, "bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ, func(): return notes.has("open_seam")), "actual initial wound"):
			var q: Dictionary = c.stitches[0]
			var p: VoxelPart = q.p
			var rate := float(q.amount)
			var artery := p.artery
			t.check(c.holds_flow(p) and rate > 0.0, "the real cut is held")
			p.bleed = rate + 0.32
			var loss := p.bleed_step(0.0, 0.001, 0.0, 0.14, 0.0)
			t.check(is_equal_approx(loss, rate + 0.32 + artery) and is_equal_approx(p.bleed, rate + 0.18), "older wound still clots, loss is unchanged")
			p.bleed = rate * 0.64
			p.bleed_step(0.0, 0.001, 0.0, 0.14, 0.0)
			t.check(is_equal_approx(p.bleed, rate * 0.64), "treatment never undone")
			p.open_wound(q.a, q.out, false, 0.19)
			t.check(not c.holds_flow(p), "new wound order ends the hold")
			var left := p.bleed
			p.bleed_step(0.0, 0.001, 0.0, 0.12, 0.0)
			t.check(p.bleed < left and p.artery == artery, "ordinary clotting resumes")
	await Kit.close(self, m)


func test_small_edge_stopped_once_and_large_one_passes() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m, 4.3, 5.0)
	var f := m.wizard(0).f
	var c := await cast_pair(m, BOOK[ID], "imbue", m.wizard(1).f.torso.global_position, 0.16)
	if windy_paid(c, ID, "imbue") and t.check(c.stitches.size() >= 1, "live sleeve"):
		var q: Dictionary = c.stitches[0]
		var p: VoxelPart = q.p
		t.check(q.guard and p.fighter == f and not c.turn_edge(p, q.a, float(c.cfg.stop_J) + 1.0), "no universal armour")
		t.check(c.turn_edge(p, q.a, 3.0) and not c.turn_edge(p, q.a, 3.0), "one light edge turns")
		await Kit.steps(self, 3)
		t.check(not p.has_meta(&"ord_steel_stitch"), "spent sleeve drops immediately")
	await Kit.close(self, m)


func test_an_idle_ward_hand_can_tear_off_the_weight() -> void:
	var m := await duel()
	await lane(m, 5.66, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
	if windy_paid(c, ID, "bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ, func(): return notes.has("sewn")), "the mail is already attached"):
			var p: VoxelPart = notes.sewn
			var ci: CasterInput = m.inputs[1]
			var hand := 1 - ci.wand_hand()
			ci.press(hand)
			t.check(await until(2 * HZ, func(): return notes.has("peeled")), "a deliberate still Ward strips it before expiry")
			ci.unpress(hand)
			t.check(not p.has_meta(&"ord_steel_stitch"), "released even before the cast times out")
	await Kit.close(self, m)


func test_earth_blunts_the_real_crescent() -> void:
	await unmake_edge(ID, "blades")


func test_blade_links_rise_before_the_first_paid_cut() -> void:
	var m := await duel()
	await lane(m, 6.2, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.steel_seam, "wall", foot_of(f))
	if windy_paid(c, "steel_seam", "wall") and t.check(not c.posts.is_empty(), "visible seam curtain"):
		var notes: Dictionary = c.told
		var wait := floori(float(HZ) * (float(c.cfg.arm_s) - float(c.age)) * 0.5)
		if t.check(wait > 2, "a real warning window"):
			await Kit.steps(self, wait)
			var art := []
			c.paint(art)
			t.check(c.flat_gap(f, c.posts[c.posts.size() >> 1]) <= float(c.cfg.wall_half_m), "a rival already within reach")
			t.check(not art.is_empty() and c.age < float(c.cfg.arm_s), "links visible while rising")
			t.check(c.struck.is_empty() and c.stitches.is_empty() and not notes.has("cut"), "no early contact or seam")
			var landed := await until(HZ, func(): return notes.has("cut") and notes.get("pressure") == f.get_instance_id())
			if t.check(landed, "the standing rival receives the actual edge"):
				t.check(c.age >= float(c.cfg.arm_s) and c.struck.has(f.get_instance_id()), "armed once the row reaches full height")
	await Kit.close(self, m)


func test_live_forearm_intercepts_a_fighter_edge_once() -> void:
	var m := await lab_match(BOOK.steel_seam)
	await lane(m, 5.3, 5.0)
	var f := m.wizard(0).f
	var c := await cast_pair(m, BOOK.steel_seam, "imbue", m.wizard(1).f.torso.global_position, 0.16)
	if windy_paid(c, "steel_seam", "imbue") and t.check(not c.stitches.is_empty(), "paid sleeve covers a real arm"):
		var q: Dictionary = c.stitches[0]
		var p: VoxelPart = q.p
		var notes: Dictionary = c.told
		var count := p.alive_count
		var normal := p.global_basis.z.normalized()
		var at := p.to_global(q.a + Vector3.BACK * minf(p.half_ext.z, 0.11))
		var edge := {"type":"edge", "point":at, "dir":-normal, "axis":p.global_basis.x.normalized(),
			"impulse":3.0, "hardness":0.7, "sharpness":0.82, "nosever":true, "bone_safe":true}
		var first := f.apply_hit(p, edge.duplicate())
		t.check(first.get("blocked", false) and first.get("armor", false) and first.get("armor_mat", "") == "steel", "the actual fighter pipeline reports the seam")
		t.check(q.turned and notes.get("turned") == p and p.alive_count == count, "the guarded forearm took no cut")
		notes.erase("turned")
		f.apply_hit(p, edge.duplicate())
		t.check(not notes.has("turned"), "no second interception in the same frame")
		await Kit.steps(self, 3)
		t.check(not p.has_meta(&"ord_steel_stitch"), "no stale protection")
	await Kit.close(self, m)


func test_paid_orders_distinguish_the_rival_summon_from_an_allied_one() -> void:
	for id: String in ["steel_seam", "bristle", "fuelwood", "bonfire", "waterline", "engulf"]:
		var d := await room("alchemy_toad")
		var beast: Creature = d.active[0]
		var wizard := d.wizard.f
		wizard.set_meta(&"duel_side", 0)
		wizard.set_meta(&"duel_players", 4)
		beast.memory["summoner"] = 1
		var cells: int = beast.visual.cell_count()
		var c := await cast_at(d, beast, BOOK[id])
		if t.check(_story_receipt(c, id, "bolt"), id + " paid moving creature shot"):
			var marks: Dictionary = c.told
			var strikes: Dictionary = c.struck
			var accepts := func() -> bool:
				return c._can_cut(beast) if id == "steel_seam" else c.eligible(beast)
			t.check(not accepts.call(), id + " recognizes an ally's summon")
			beast.memory["summoner"] = wizard.slot
			t.check(not accepts.call(), id + " recognizes the caster's summon")
			beast.memory["summoner"] = 2
			t.check(accepts.call(), id + " can target the opposing summon")
			beast.memory["summoner"] = 1
			await Kit.steps(self, HZ)
			t.check(is_instance_valid(beast) and beast.alive and beast.visual.cell_count() == cells and not strikes.has(beast.get_instance_id()) and not marks.has("paid_off"), id + " cannot spend pressure or remove allied material")
		await shut(d)
