extends "res://tests/duel_a_kit.gd"
const Kit := preload("res://tests/duel_c_kit.gd")
const Commands := preload("res://scripts/duel/duel_commands.gd")
const Toss := preload("res://scripts/duel/party_throw.gd")
const OPTS := {"mode": "net", "party": true, "dedicated": true, "probe": true, "clear_lane": true}


func _shot(m: DuelMatch, solid: bool) -> void:
	var knock: Knockback = m.court.knock
	var f := m.wizard(1).f
	# A real section of the courtyard perimeter is on x=10.
	f.teleport(Vector3(8.0 if solid else 1.4, 0.0, -4.75))
	await Kit.steps(self, 32)
	var at := f.torso.global_position
	var hits := []
	knock.wall_slam.connect(func(point: Vector3, normal: Vector3, speed: float): hits.append([point, normal, speed]))
	var piece := SpellPhysics.bolt({"school":"telekinesis", "caster":m.wizard(0).f,
		"from":at + Vector3.BACK * 1.8, "to":at, "size":2, "charge":2.5, "J":110.4, "speed":18.0, "cast":800007})
	t.check(piece != null, "launched the real solid bolt")
	for tick in 50:
		await Kit.steps(self, 1)
		if not knock.grips.is_empty():
			break
	if not t.check(not knock.grips.is_empty() and knock.grips[0].get("thrower") == 0, "direct bolt lifts rival"):
		print("   throw not captured ", knock.record.slice(0,2))
		return
	var client := Commands.new()
	var host := Commands.new()
	await Kit.steps(self, 8)
	client.aim(PI / 2, 0.0)
	t.check(host.apply(m, client.sample(m.round_i), 0), "authority accepts the normal aim packet mid-grip")
	var top := 0.0
	var recoil := 0.0
	for tick in 145:
		await Kit.steps(self, 1)
		top = maxf(top, f.torso.global_position.x - at.x)
		if not hits.is_empty():
			recoil = maxf(recoil, top - (f.torso.global_position.x - at.x))
	print("   throw wall=", solid, " m=", top, " recoil=", recoil, " cues=", hits, " state=", f.state)
	t.check(top > 1.0, "camera changed throw axis by a quarter turn")
	if solid:
		t.check(hits.size() == 1 and hits[0][1].x < -0.9 and top + at.x < 10.18, "one actual stop against the wall")
		t.check(recoil > 0.08, "bounded recoil from masonry")
	else:
		t.check(hits.is_empty() and top > 2.6, "free flight and ordinary landing, no false wall")
	t.check(knock.grips.is_empty() and Knockback.guarded(f), "no repeat grip while recovering")
	var ticks := 145
	while ticks < 350 and f.state != "stand":
		await Kit.steps(self, 1)
		ticks += 1
	print("   recovery ", ticks / 120.0, " s ", f.state, " alive=", f.alive, " can stand=", f.can_stand(), " rest=", f.down_timer, " rise=", f.rise_t)
	t.check(f.alive and f.state == "stand", "wizard stands up again")


func test_physical_bolt_turns_to_latest_network_aim_and_bounces_once() -> void:
	var m := Kit.start(self, OPTS)
	t.check(await Kit.fight(self, m), "party fight")
	await Kit.steps(self, 54)
	await _shot(m, true)
	await Kit.close(self, m)


func test_no_wall_on_a_floor_landing() -> void:
	var m := Kit.start(self, OPTS)
	t.check(await Kit.fight(self, m), "party fight")
	await Kit.steps(self, 54)
	await _shot(m, false)
	await Kit.close(self, m)


func test_only_a_direct_unprotected_party_hit_can_be_steered() -> void:
	var m := Kit.start(self, OPTS)
	t.check(await Kit.fight(self, m), "party fight")
	await Kit.steps(self, 45)
	var f := m.wizard(1).f
	var ev := HitEvent.new()
	ev.school = "telekinesis"
	ev.spell_name = "bolt"
	ev.caster_id = 0
	ev.velocity = Vector3.FORWARD * 18
	t.eq(Toss.source(ev, f), 0, "normal bolt")
	for key in ["replica", "ranked", "cup", "teams", "coop"]:
		m.opts[key] = true
		t.eq(Toss.source(ev, f), -1, "exclude " + key)
		m.opts[key] = false
	m.opts.party = false
	t.eq(Toss.source(ev, f), -1, "no steer")
	m.opts.party = true
	for key in ["mix", "fixed_throw"]:
		ev.set_meta(key, true)
		t.eq(Toss.source(ev, f), -1, "no steer")
		ev.remove_meta(key)
	ev.spell_name = "beam"
	t.eq(Toss.source(ev, f), -1, "no steer")
	ev.spell_name = "bolt"
	f.untouchable = true
	t.eq(Toss.source(ev, f), -1, "no steer")
	f.untouchable = false
	var old := Knockback.ward_check
	Knockback.ward_check = func(_f: Fighter, _d: Vector3) -> bool: return true
	Knockback.on_hit(ev, f, f.torso, 110.4, f.torso.global_position)
	Knockback.ward_check = old
	t.check(not m.court.knock.grips.any(func(g): return g.has("thrower")), "warded blows stay on original path")
	await Kit.close(self, m)
