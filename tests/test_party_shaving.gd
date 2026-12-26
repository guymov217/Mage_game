extends "res://tests/duel_a_kit.gd"
## The south register lectern is part of the shipped court. No test-only
## trigger, collision volume or generated effect substitutes for the wood.
const Kit := preload("res://tests/duel_c_kit.gd")
const Curl := preload("res://scripts/duel/party_shaving.gd")
const World := preload("res://scripts/duel/duel_world.gd")
const Pose := preload("res://scripts/duel/duel_pose.gd")
const OPTS := {"mode":"net", "party":true, "dedicated":true, "probe":true, "clear_lane":true}
const DESK := Vector3(6.5, 0.67, 7.4)


func _room() -> DuelMatch:
	var m := Kit.start(self, OPTS)
	t.check(await Kit.fight(self, m), "both bows")
	m.inputs[0].frame_clock = true
	m.cams[0].frame_clock = true
	m.cams[0].yaw = 0.0
	await Kit.steps(self, 36)
	m.wizard(0).f.teleport(Vector3(6.50, 0.0, 4.8), true)
	await Kit.steps(self, 42)
	return m


func _barb() -> Stroke:
	return stroke("barb", "bolt", 0.23, 0.0, 12, {"speed":1.2})


func _peel(m: DuelMatch, draw_it := false) -> Dictionary:
	var fx := m.court.get_node("PartyShavings") as Curl
	var cs: Caster = m.casters[0]
	if draw_it:
		await draw(m.court, _barb())
	else:
		cs._on_released(_barb(), DESK)
	var ev := cs.last_event
	if not t.check(cs.charge != null and ev != null and ev.spec.subject == "blades" and ev.mana_before > ev.mana_after,
			"ordinary paid Blades Bolt"):
		return {}
	var mana: float = cs.pool.mana
	t.check(cs.fire({"point":DESK}) and is_equal_approx(cs.pool.mana, mana) and fx._strips.is_empty(),
		"no automatic contact at the aim point")
	for i in 54:
		if not fx._strips.is_empty():
			return fx._strips[0]
		await Kit.steps(self, 1)
	t.check(false, "the clean blade reached the real lectern")
	return {}


func _count(m: DuelMatch) -> int:
	return m.round_log.filter(func(e): return e.what == "wood_curl").size()


func test_fresh_wood_catches_the_caster_once_and_a_guest_only_draws_the_warning() -> void:
	var m := await _room()
	var world := World.new()
	world.bind(m, true)
	var struck := []
	m.court.solid.contacted.connect(func(p: SolidPieces.Piece, hit: Dictionary):
		if p.school == "blades" and hit.first:
			var prop := SolidPieces.breakable_of(hit.get("collider"))
			if prop != null:
				struck.append(prop.model))
	var f := m.wizard(0).f
	var lane := await _peel(m, true)
	if lane.is_empty():
		await Kit.close(self, m)
		return
	var at := f.torso.global_position
	var normal: Vector3 = lane.line.normalized()
	t.check(struck == ["env_lectern"] and normal.dot(Vector3.FORWARD) > 0.95 and absf(normal.dot(lane.side)) < 0.001,
		"real prop face and cross-grain direction")
	var batch := []
	var originals := 0
	for i in 5:
		var events := world.drain()
		for e in events:
			if e[0] == "wood_curl":
				batch = events
			elif e[0] == "cast":
				originals += 1
	t.check(batch.size() == 1 and originals == 1, "one isolated cue, no new spell or prop attack")
	var pose := Pose.new()
	var warning := pose.capture(m, 1)
	await Kit.steps(self, 64)
	t.check(_count(m) == 0 and f.jump_t <= 0.0, "counterplay time before the spring")
	await Kit.steps(self, 19)
	t.check(_count(m) == 1 and f.jump_t > 0.0 and Knockback.guarded(f) and not RuneTrap.claim_control(f, 0.2),
		"one legal hop with shared immunity")
	await Kit.steps(self, 81)
	var step := (f.torso.global_position - at).dot(lane.side)
	t.check(step > 0.30 and step < 2.5 and f.alive and _count(m) == 1 and not m.wizard(0).airborne(),
		"bounded sideways travel and recovery")
	var settled := pose.capture(m, 1)
	await Kit.close(self, m)
	var peer := Kit.start(self, {"mode":"net","party":true,"replica":true,"local_slot":1,"probe":true,"clear_lane":true})
	pose.freeze(peer)
	world.bind(peer, false)
	peer._set_phase("fight")
	t.check(pose.apply(peer, warning), "same host clock")
	if not batch.is_empty():
		for change in [[1,0], [2,Vector3.INF], [3,Vector3.UP], [3,Vector3.LEFT * 6.0], [4,0], [5,NAN]]:
			var bad := batch.duplicate(true)
			bad[0][change[0]] = change[1]
			t.check(not world.apply(bad), "malformed cue rejected before presentation")
		var art := peer.court.get_node("ShavingView") as Curl
		t.check(world.apply(bytes_to_var(var_to_bytes(batch))) and world.apply(batch)
			and not art._host and art._strips.size() == 1 and not peer.court.has_node("PartyShavings"),
			"repeated packet cannot repeat a catch")
		if not art._strips.is_empty():
			var replica := art._strips[0]
			t.check(replica.at == lane.at and replica.side == lane.side and replica.born == lane.born,
				"identical origin, turn and clock")
			for reduced: bool in [true, false]:
				var cells := []
				Curl.Art.draw(cells, replica, 0.5, 0.0, reduced, Curl.HALF, Curl.OUT)
				t.check(cells.size() >= 100 and cells.size() <= 128, "bounded turn arrows and peeled ribbon")
			var id: int = batch[0][1]
			var cut := [["wood_trim", id, 1.0]]
			t.check(not world.apply([cut[0], ["wood_trim", id, NAN]]) and replica.line == lane.line, "validate the whole batch before trimming")
			t.check(world.apply(cut) and world.apply([["wood_trim", id, 1.7]]) and is_equal_approx(replica.line.length(), 1.0), "a late cue never grows back through cover")
			t.check(world.apply([["wood_trim", id, 0.0]]) and world.apply(batch) and art._strips.is_empty(), "cancel cannot be replayed")
		t.check(pose.apply(peer, settled) and _count(peer) == 0
			and (peer.wizard(0).f.torso.global_position - at).dot(lane.side) > 0.28,
			"the normal pose stream, not local force, carries the hop")
		var stale := batch.duplicate(true)
		stale[0][1] += 1
		t.check(world.apply(stale) and art._strips.is_empty(), "do not revive a warning after its closing pose")
	await Kit.close(self, peer)


func test_a_ward_a_new_wall_or_existing_control_immunity_can_stop_a_return() -> void:
	for answer: String in ["ward","wall","immune"]:
		var m := await _room()
		var world := World.new()
		world.bind(m, true)
		if (await _peel(m)).is_empty():
			await Kit.close(self, m)
			continue
		var f := m.wizard(0).f
		if answer == "ward":
			var ci: CasterInput = m.inputs[0]
			ci.press(1 - ci.wand_hand())
			await Kit.steps(self, 8)
			t.check(DuelWard.of(m.wizard(0)).up, "actual Ward raised after the cut")
		elif answer == "wall":
			m.court.add_wood_screen(Vector3(6.5, 0.0, 6.0), 0.0)
		else:
			t.check(RuneTrap.claim_control(f, 0.25), "already recovering")
		await Kit.steps(self, 109)
		t.check(_count(m) == 0 and f.jump_t <= 0.0, "no second attack against " + answer)
		if answer == "wall":
			var clipped := false
			for i in 4:
				for event in world.drain():
					if event[0] == "wood_trim":
						clipped = event[2] < 2.0
			t.check(clipped, "the host tells every guest about newly placed cover")
		await Kit.close(self, m)


func test_only_the_first_wizard_on_the_strip_rides_it() -> void:
	var m := await _room()
	var lane := await _peel(m)
	if not lane.is_empty():
		var foe := m.wizard(1).f
		foe.teleport(Vector3(6.5, 0.0, 6.0), true)
		await Kit.steps(self, 84)
		t.check(_count(m) == 1 and foe.jump_t > 0.0 and m.wizard(0).f.jump_t <= 0.0, "first opponent intercepts the caster's return")
	await Kit.close(self, m)


func test_solid_stone_is_not_wood_and_the_party_is_the_only_referee() -> void:
	var m := await _room()
	var fx := m.court.get_node("PartyShavings") as Curl
	var cs: Caster = m.casters[0]
	var stone := Vector3(3.5, 0.48, 0.0)
	cs._on_released(_barb(), stone)
	t.check(cs.fire({"point":stone}) and fx._shots.size() == 1, "a real Blades Bolt is tracked")
	await Kit.steps(self, 84)
	t.check(fx._shots.is_empty() and fx._strips.is_empty(), "stone absorbs the regular projectile")
	for key in ["ranked", "cup", "teams", "school_lab", "coop"]:
		var other := m.opts.duplicate()
		other[key] = true
		t.check(not Curl.enabled(other), "no shavings in " + key)
	await Kit.close(self, m)
	var plain := Kit.start(self, {"mode":"net","replica":true})
	var world := World.new()
	world.bind(plain, false)
	t.check(not plain.court.has_node("PartyShavings") and not plain.court.has_node("ShavingView")
		and not world.apply([["wood_curl", 1, DESK, Vector3.FORWARD * 2.0, 1, 1.0]]), "duels reject a party-only cue")
	await Kit.close(self, plain)
