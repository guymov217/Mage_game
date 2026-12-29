extends "res://tests/duel_a_kit.gd"
const Kit := preload("res://tests/duel_c_kit.gd")


func _room(arena: String) -> DuelMatch:
	var m := Kit.start(self, {"mode": "net", "arena": arena, "players": 4, "open_arena": true,
		"dedicated": true, "seed": 8})
	m._fight()
	return m


func test_minute_visits_overlap_then_retire_and_never_award_a_creature_points() -> void:
	var m := _room("library")
	var visitors: Variant = m.open_rules.beasts
	await Kit.steps(self, 24)
	m.clock = 55.5
	await Kit.steps(self, 3)
	t.check(visitors.upcoming().is_empty() and visitors.active.is_empty(), "no early warning")
	for serial in range(1, 8):
		m.clock = float(serial * 60) - 1.0
		await Kit.steps(self, 3)
		var notice: Dictionary = visitors.upcoming()
		if not t.check(not notice.is_empty(), "entry %d has a telegraph" % serial):
			break
		t.check(m.court.safe_return(notice.at), "pad free at warning")
		m.clock = float(serial * 60) - 0.01
		await Kit.steps(self, 4)
		if not t.check(not visitors.active.is_empty(), "minute visitor"):
			break
		var a: Creature = visitors.active.back()
		print("   minute ", serial, " ", a.cid, " ", a.pos(), " targets ", a.memory.target_slot)
		t.check(a.serial == serial and a.cid == notice.cid and visitors.upcoming().is_empty(), "exact visitor and no stale warning")
		t.check(visitors.active.size() <= 2 and a.memory.warn_until == 0.0, "rest after arrival")
		t.check(a.memory.target_slot == visitors.nearest(a.pos()), "actual nearest")
		var snap: Array = visitors.capture()
		t.check(visitors.valid_snapshot(snap), "two bodies fit the complete snapshot")
		if serial == 2:
			t.eq(visitors.active.size(), 2, "first visitor still present at 120")
	t.eq(m.round_log.filter(func(e): return e.what == "creature").size(), 7, "one per minute")
	m.clock = m.round_s() - 0.04
	await Kit.steps(self, 10)
	t.check(m.decided and m.winner == -1 and visitors.upcoming().is_empty(), "no eighth entrance on the buzzer")
	t.eq(m.score, [0, 0, 0, 0], "no free credit")
	await Kit.close(self, m)


func test_real_toad_winds_up_leaps_and_takes_spell_damage() -> void:
	var m := _room("lake")
	var visitors: Variant = m.open_rules.beasts
	await Kit.steps(self, 16)
	m.clock = 60.01
	await Kit.steps(self, 3)
	var a: Creature = visitors.active[0]
	var slot: int = a.memory.target_slot
	t.check(slot >= 0 and a.cid == "alchemy_toad" and Combat.current.fighters.has(a), "solid spell target")
	var base := a.pos()
	m.protected_until[slot] = 70.0
	await Kit.steps(self, 1)
	t.check(a.memory.target_slot != slot, "don't target a protected wizard")
	m.protected_until[slot] = 0.0
	var top := base.y
	var warned := false
	for i in 5 * Engine.physics_ticks_per_second:
		await get_tree().physics_frame
		if not is_instance_valid(a):
			break
		warned = warned or a.memory.warn_until > m.clock
		top = maxf(top, a.pos().y)
		if a.memory.impact_time > 0.0:
			break
	t.check(warned and top > base.y + 0.25 and a.memory.impact_time > 0.0, "physical leap ends in a slam")
	print("   toad ", base, " peak ", top, " at ", a.pos(), " victims ", m.round_log.filter(func(e): return e.what == "creature_attack"))
	var hit := HitEvent.new()
	hit.school = "earth"
	hit.caster_id = 0
	hit.kind = "blunt"
	hit.velocity = Vector3.FORWARD * 26.0
	hit.mass_kg = 1.0
	hit.point = a.pos()
	var cells: int = a.visual.cell_count()
	m.court.hits.push(hit, a, a.torso)
	m.court.hits.drain()
	t.check(a.visual.cell_count() < cells, "spell chips real cells")
	var wire: Array = visitors.capture()
	t.check(visitors.valid_snapshot(wire) and not wire[0].scars.is_empty(), "scars sent to replicas")
	# Cross the loss threshold without changing any wizard's score.
	a.erase_cells(a.visual.cells.keys().slice(0, ceili(cells * Tuning.f("open.creature_loss"))))
	await Kit.steps(self, 3)
	t.check(visitors.active.is_empty() and not Combat.current.fighters.has(a), "defeated visitor removed from combat")
	t.eq(m.score, [0, 0, 0, 0], "no farming the visitor")
	await Kit.close(self, m)


func test_toad_slam_sends_one_surface_point_to_the_hit_queue() -> void:
	var m := _room("lake")
	await Kit.steps(self, 30)
	var visitors: Variant = m.open_rules.beasts
	var f := m.wizard(0).f
	m.protected_until[0] = 0.0
	var a: Creature = visitors._spawn(1, "alchemy_toad", f.torso.global_position + Vector3.RIGHT * 0.92, 0.0, false)
	var contacts := []
	m.court.hits.landed.connect(func(ev: HitEvent, body: Fighter, part: VoxelPart, _result: Dictionary):
		if body == f and ev.school == "earth" and ev.caster_id == a.slot:
			contacts.append({"point":ev.point, "name":ev.part, "part":part, "J":ev.momentum()}))
	var origin := a.pos()
	origin.y = 0.05
	var chest := f.torso.global_position
	visitors._impact(a)
	m.court.hits.drain()
	if t.check(contacts.size() == 1, "one wave and one damage share"):
		var hit: Dictionary = contacts[0]
		t.check(hit.J > 0.0 and hit.name == hit.part.part_name, "the tagged limb receives momentum")
		t.check(hit.point.distance_to(origin) < chest.distance_to(origin) and not hit.point.is_equal_approx(chest), "the wave meets exposed skin before the torso centre")
	await Kit.close(self, m)


func test_flying_wizard_hits_a_visitor_once_with_its_own_rig() -> void:
	var m := _room("lake")
	var visitors: Variant = m.open_rules.beasts
	await Kit.steps(self, 24)
	var f := m.wizard(0).f
	var k := m.court.knock
	var a: Creature = visitors._spawn(1, "alchemy_toad", f.torso.global_position + Vector3.RIGHT * 1.5, 0.0, false)
	await Kit.steps(self, 2)
	# Aim the real two-tick body query at the visitor, independent of either body's settling.
	var vel := (a.torso.global_position - f.torso.global_position) * (float(Engine.physics_ticks_per_second) * 0.5)
	var flight := {"struck": {}}
	var cells: int = a.visual.cell_count()
	var momentum := 0.5 * Knockback.body_mass(f) * vel.length()
	var received := snappedf(momentum * CreatureReactData.take_for(a.react_row(), "", false), 0.01)
	k._strike_wizards(f, flight, vel)
	var id := a.get_instance_id()
	t.check(flight.struck.has(id) and a.visual.cell_count() < cells, "body contact chips the visitor")
	t.check(a.last_knock.get("creature", false) and a.last_knock.get("school") == "", "physical creature response")
	t.eq(a.last_knock.get("P"), received, "the visitor takes its share of half the incoming momentum")
	t.check(not k.downs.has(id) and not k.flights.has(id), "no wizard fall or flight for a visitor")
	var after: int = a.visual.cell_count()
	k._strike_wizards(f, flight, vel)
	t.eq(a.visual.cell_count(), after, "the same flight cannot damage it twice")
	t.eq(k.hits.filter(func(e): return e.what == a).size(), 1, "one impact per visitor")
	t.eq(m.score, [0, 0, 0, 0], "no points for hitting a visitor")
	await Kit.close(self, m)


func test_physical_psychic_echo_reaches_a_moth_without_a_wizard_head() -> void:
	var m := _room("lake")
	var visitors: Variant = m.open_rules.beasts
	await Kit.steps(self, 24)
	var f := m.wizard(0).f
	var a: Creature = visitors._spawn(3, "glyph_moth", f.torso.global_position + Vector3(1.5, 0.5, 0), 0.0, false)
	await Kit.steps(self, 2)
	var cells: int = a.visual.cell_count()
	var target := a.pos()
	var at := target + Vector3.UP * 0.5
	# Exercise the native energy contact law, independent of the presenter's choice of stand-in art.
	var p := SpellPhysics.bolt({"school": "psychic", "cast": 301, "caster": f, "J": 30.0,
		"from": at + Vector3.UP, "to": at, "draw": false})
	m.court.solid._contact(p, {"collider": null, "point": at, "normal": Vector3.UP}, 1.0 / Engine.physics_ticks_per_second)
	t.eq(m.court.physics.stats.echo, 1, "one echo to the closest visible body")
	t.eq(a.last_knock.get("at"), target, "echo lands at the point used for sight")
	t.check(a.last_knock.get("creature", false) and a.last_knock.get("school") == "psychic", "echo uses the visitor's response")
	t.eq(a.visual.cell_count(), cells, "the echo pushes without chipping")
	t.check(not m.court.knock.downs.has(a.get_instance_id()), "no human knockdown for a moth")
	await Kit.close(self, m)


func test_push_only_telekinesis_uses_the_visitors_own_grip() -> void:
	var m := _room("lake")
	var visitors: Variant = m.open_rules.beasts
	await Kit.steps(self, 24)
	var a: Creature = visitors._spawn(3, "glyph_moth", m.wizard(0).f.torso.global_position + Vector3(1.5, 0.5, 0), 0.0, false)
	var cells: int = a.visual.cell_count()
	var P := Knockback.push_only(a, 30.0, Vector3.RIGHT, a.pos(), "telekinesis")
	t.eq(P, Knockback.hit_P(30.0, Knockback.school_k("telekinesis")), "return the incoming push before the creature's share")
	t.check(a.reactor().gripped() and a.last_knock.get("tk", false), "the creature carries the grip")
	t.check(not m.court.knock.gripped(a) and not m.court.knock.downs.has(a.get_instance_id()), "the wizard grip tracker stays clear")
	t.eq(a.visual.cell_count(), cells, "grip alone causes no wound")
	await Kit.close(self, m)


func test_bell_push_and_moth_drain_differ_and_ignore_protected_players() -> void:
	var m := _room("lake")
	var visitors: Variant = m.open_rules.beasts
	await Kit.steps(self, 30)
	var f := m.wizard(0).f
	var pos := f.torso.global_position
	var bell: Creature = visitors._spawn(2, "living_bell", pos + Vector3(0, 2, -1), 0.0, false)
	var pool: ManaPool = m.casters[0].pool
	var mana := pool.mana
	m.protected_until[0] = m.clock + 1.0
	visitors._impact(bell)
	t.check(not m.round_log.back().victims.has(0), "protected player not launched")
	m.protected_until[0] = 0.0
	visitors._impact(bell)
	t.check(m.round_log.back().victims.has(0) and f.jump_t > 0.0 and pool.mana == mana, "wave pushes without draining")
	visitors._retire(bell)
	var moth: Creature = visitors._spawn(3, "glyph_moth", pos + Vector3(0, 0, -0.5), 0.0, false)
	m.protected_until[0] = m.clock + 1.0
	visitors._impact(moth)
	t.eq(pool.mana, mana, "protected player retains mana")
	m.protected_until[0] = 0.0
	visitors._impact(moth)
	t.eq(pool.mana, mana - Tuning.f("open.moth_mana"), "dive drains once")
	m.court.rules._out(m.wizard(0), "ring_out")
	t.check(visitors.nearest(pos) != 0, "ignores waiting players")
	await Kit.close(self, m)
