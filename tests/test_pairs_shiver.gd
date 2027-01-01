extends "res://tests/pair_robe_kit.gd"
const BATCH := ["shiver"]


func test_eight_forms_in_a_duel() -> void:
	await forms_on_a_man(BATCH)


func test_eight_paid_forms_against_a_moving_creature() -> void:
	await forms_on_a_beast(BATCH)
	await beast_bolt_and_coat("shiver")


func test_opposing_wand() -> void:
	await from_the_other_seat(BATCH)


func test_facing_ward_blocks_the_other_seat() -> void:
	var m := await plain({"book": wide()})
	await lane(m, 6.0, 5.93)  # (clear of the bronze bells: an arc rightly bends to them)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 20)
	var c := await rival_casts(m, BOOK.shiver)
	if t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before, "a paid cast from the other seat"):
		var events: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(events.has("ward") and not events.has("paid_off"), "facing Ward absorbs the pair before contact")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


const PathArc := preload("res://scripts/duel/pairs/arc_path.gd")


func test_fire_thaws_only_the_wet_entry_and_restores_conduction() -> void:
	var m := await duel()
	await lane(m, 5.5)
	var f := m.wizard(1).f
	m.casters[0].cast.connect(func(_ev: CastEvent): Matter.current.wet_part(f.torso, 1.0), CONNECT_ONE_SHOT)
	var c := await cast_pair(m, BOOK.shiver, "bolt", f.torso.global_position)
	if t.check(is_instance_valid(c) and c.ev.mana_after < c.ev.mana_before and c.ev.stroke != null, "a paid wet shot"):
		var log_: Dictionary = c.told
		if t.check(await until(16, func(): return log_.has("froze")), "a wet limb freezes"):
			var p: VoxelPart = log_.froze
			t.check(log_.has("bent") and c.frost.joints.size() == 1, "the arc bent and reached one point of entry")
			t.eq(log_.has("brittle"), p != f.torso, "the trunk can only stiffen")
			t.check(p.frozen_until > VoxelPart.clock() and not PathArc.wet(c, f), "ice stops further conduction while it holds")
			var art := []
			c.paint(art)
			t.check(art.size() > 48, "the actual arc and frozen entry produce a visible trace")
			pairs_of(m).touch("fire", "burn", p.global_position, 76.0)
			t.check(log_.has("melted") and c.frost.joints.is_empty() and p.frozen_until <= VoxelPart.clock(), "local fire releases this shell")
			t.check(PathArc.wet(c, f), "the thaw leaves a conductor again")
	await Kit.close(self, m)


func test_a_dry_body_stops_the_path_even_with_a_conductor_in_reach() -> void:
	var m := await duel()
	await lane(m, 5.5)
	var f := m.wizard(1).f
	var pool := foot_of(f) + Vector3(-0.63, 0.0, 1.59)
	m.casters[0].cast.connect(func(_ev: CastEvent): pairs_of(m).water_floor.lay(pool, 0.29, 4.0), CONNECT_ONE_SHOT)
	var c := await cast_pair(m, BOOK.shiver, "bolt", f.torso.global_position)
	if t.check(is_instance_valid(c) and c.ev.mana_after < c.ev.mana_before, "dry shot"):
		var events: Dictionary = c.told
		if t.check(await until(16, func(): return events.has("locked")), "dry joint lock"):
			t.check(not events.has("froze") and not events.has("brittle") and not events.has("links"), "no solid ice or second jump")
			t.check(events.has("stop") and c.lines.size() == 1, "the wire ends here")
			var water: Array = pairs_of(m).water_floor.pools
			t.check(water.size() == 1 and float(water[0].chill) == 0.0, "an untouched conductor remained just behind him")
	await Kit.close(self, m)


func test_a_wet_link_from_a_pool_is_never_brittle() -> void:
	var m := await duel()
	await lane(m, 6.1, 5.93)  # (clear of the bronze bells: an arc rightly bends to them)
	var f := m.wizard(1).f
	var pool := foot_of(f) + Vector3(-1.82, 0.0, 0.31)
	m.casters[0].cast.connect(func(_ev: CastEvent):
		Matter.current.wet_part(f.torso, 1.0)
		pairs_of(m).water_floor.lay(pool, 0.38, 4.0), CONNECT_ONE_SHOT)
	var c := await cast_pair(m, BOOK.shiver, "bolt", pool + UP * 0.07)
	if t.check(is_instance_valid(c) and c.ev.mana_after < c.ev.mana_before, "pool shot"):
		var events: Dictionary = c.told
		if t.check(await until(16, func(): return events.has("links")), "a real pool propagated the cold"):
			# (Read the path itself: past him the arc may still leap on to the gate's metal, and that surface is noted last.)
			var water := pool + UP * 0.07
			t.check(c.lines.size() > 1 and not c.lines[0].link and c.lines[0].at.distance_to(water) < 0.02
				and c.lines[1].link and c.lines[1].from.distance_to(water) < 0.02
				and c.lines[1].at.distance_to(f.torso.global_position) < 0.5, "the water itself, and nothing between, passed it to him")
			t.check(events.has("rime") and not events.has("brittle"), "the weaker jump cannot prime a fracture")
			var amount := float(c._given.get(f.get_instance_id(), INF))
			t.check(amount > 0.0 and amount <= c.budget * Tuning.f("combo.chain_link_share"), "only link share allowed")
	await Kit.close(self, m)


func test_earth_drains_the_live_fence_before_contact() -> void:
	var m := await duel()
	await lane(m, 7.0)
	var f := m.wizard(1).f
	var spot := foot_of(f) - Vector3.RIGHT * 2.94
	var c := await cast_pair(m, BOOK.shiver, "wall", spot)
	if t.check(is_instance_valid(c) and c.stakes.size() == 2, "the paid fence spans two real posts"):
		var mid: Vector3 = c.stakes[0].lerp(c.stakes[1], 0.5)
		var events: Dictionary = c.told
		t.check(c.hazard(mid).is_finite(), "a bot can read the live wire")
		pairs_of(m).touch("earth", "blunt", mid + UP * 0.55, 64.0)
		t.check(c.stakes.is_empty() and not c.hazard(mid).is_finite(), "no remaining visual or hazard")
		f.teleport(mid, true)
		await Kit.steps(self, HZ)
		t.check(events.has("grounded") and not events.has("paid_off"), "crossing later spends no hit")
	await Kit.close(self, m)


func test_held_beam_uses_the_first_control_deadline() -> void:
	var m := await duel()
	await lane(m, 5.4)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.shiver, "beam", f.torso.global_position)
	if t.check(is_instance_valid(c) and c.spec.form == "beam", "a held arc"):
		var marks: Dictionary = c.told
		var id := f.get_instance_id()
		if t.check(await until(16, func(): return marks.has("locked")), "first dry entry"):
			var claims: Dictionary = c.frost.claims
			var deadline: float = claims[id].end
			var given: Dictionary = c._given
			var first: float = given[id]
			await Kit.steps(self, roundi((deadline + 0.12) * HZ))
			t.check(float(given[id]) > first and float(claims[id].end) == deadline, "later hits paid without extending the lock")
			t.check(not is_instance_valid(c) or c.frost.joints.is_empty(), "the old deadline released the joints")
	m.court.caster.unpress(m.court.caster.wand_hand())
	await Kit.close(self, m)
