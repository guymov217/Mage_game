extends "res://tests/duel_a_kit.gd"
## A headless authority and two fresh replicas, built successively so the
## combat globals belong to just one courtyard at a time.
const Commands := preload("res://scripts/duel/duel_commands.gd")
const Pose := preload("res://scripts/duel/duel_pose.gd")
const World := preload("res://scripts/duel/duel_world.gd")
const Kit := preload("res://tests/duel_c_kit.gd")
const NET := {"mode": "net", "probe": true, "clear_lane": true, "round_s": 30.0, "final_test_at_s": 25.0}


func _court(slot := -1) -> DuelMatch:
	var opts := NET.duplicate()
	if slot < 0:
		opts.dedicated = true
	else:
		opts.local_slot = slot
	var m := Kit.start(self, opts)
	if slot < 0:
		for ci: CasterInput in m.inputs:
			ci.human = false
			ci.frame_clock = true
			ci.cam.frame_clock = true
	return m


func test_server_routes_two_command_streams_and_both_views_of_the_release() -> void:
	var m := _court()
	var world := World.new()
	world.bind(m, true)
	var clients := [Commands.new(), Commands.new()]
	var server := [Commands.new(), Commands.new()]
	for s in 2:
		clients[s].press(R)
		clients[s].unpress(R)
		var msg: Dictionary = clients[s].sample(m.round_i)
		var fake := msg.duplicate()
		fake.slot = 1 - s
		t.check(not server[s].apply(m, fake, s), "wire cannot select a seat")
		t.check(not server[s].apply(m, msg, -1) and not server[s].apply(m, msg, 2), "reject invalid seats")
		t.check(server[s].apply(m, msg, s) and not server[s].apply(m, msg, s), "one bow per connection")
		t.check(m.bowed[s] and m.bowed[1] == (s == 1), "only the assigned seat bows")
	await Kit.steps(self, 45)
	t.eq(m.phase, "fight", "both ready")
	for s in 2:
		t.check(clients[s].stroke(stroke("M", "bolt", 0.23, 0.25, 2)), "both draw a real glyph")
	for i in 90:
		if not clients[0].stroke_running() and not clients[1].stroke_running():
			break
		for s in 2:
			t.check(server[s].apply(m, clients[s].sample(m.round_i), s), "independent sequence and rate")
		await Kit.steps(self, 4)
	var pose := Pose.new()
	var queued := [pose.capture(m, 0), pose.capture(m, 1)]
	for s in 2:
		t.check(m.inputs[s].charged() and m.casters[s].charge.ev.slot == s, "authority charged the right seat")
		clients[s].press(R)
		clients[s].unpress(R)
		t.check(server[s].apply(m, clients[s].sample(m.round_i), s), "second click fires")
	var shots: Array = bytes_to_var(var_to_bytes(world.drain()))
	t.eq(shots.size(), 2, "one release from each wand")
	await Kit.close(self, m)
	for s in 2:
		m = _court(s)
		pose.freeze(m, s)
		world.bind(m, false)
		pose.apply(m, bytes_to_var(var_to_bytes(queued[s])))
		var ci: CasterInput = m.inputs[s]
		t.check(ci.charged() and ci.caster.charge.ev.slot == s and ci.caster.charge.ev.caster == ci.wizard, "replica charge owner")
		t.check(world.apply(shots) and world._live.size() == 2, "both releases rendered")
		for shot: Array in shots:
			var fx: SpellFx = world._live[shot[1]]
			t.check(fx.draw_only and fx.get_meta("caster_fighter") == m.wizard(shot[2]).f, "picture only from the correct wand")
			t.check(fx.threat == (s != shot[2]) and (fx.view == "caster") == (s == shot[2]), "only opponent shots get threat priority")
		t.check(m.casters[s].events.is_empty() and m.court.solid.pieces.is_empty(), "no client spell execution")
		await Kit.close(self, m)


func test_local_camera_ink_damage_and_wound_paging_are_independent() -> void:
	var m := _court()
	t.check(await Kit.fight(self, m), "authority ready")
	await Kit.steps(self, 40)
	for s in 2:
		var ci: CasterInput = m.inputs[s]
		ci.press(R)
		ci.look(Vector2(18, 24))
		ci.caster.preview = {"cost": 16.0 + s, "debt": 1.0, "perfect": true}
		ci.wizard.f.torso.remove_voxels(range(Pose.WOUNDS + 3), false, false)
	var pose := Pose.new()
	var first := [pose.capture(m, 0), pose.capture(m, 1)]
	var next := [pose.capture(m, 0), pose.capture(m, 1)]
	await Kit.close(self, m)
	for s in 2:
		m = _court(s)
		pose.freeze(m, s)
		var ci: CasterInput = m.inputs[s]
		var foe: CasterInput = m.inputs[1 - s]
		var hud := m.court.hud
		t.check(ci.cam.current and not foe.cam.current and hud.caster == ci.caster and hud.slot == s, "assigned camera and HUD")
		var commands := Commands.new()
		var turn := InputEventMouseMotion.new()
		turn.relative = Vector2(12, 8)
		ci.cam.yaw += PI
		var before := ci.cam.yaw
		t.check(commands.input(turn, ci) and before != ci.cam.yaw, "local mouse turns immediately")
		var yaw := ci.cam.yaw
		foe.cam.yaw = 1.23
		var snap: Dictionary = bytes_to_var(var_to_bytes(first[s]))
		t.check(snap.fighters[s].has("ink") and not snap.fighters[1 - s].has("ink"), "only owner receives ink")
		pose.apply(m, snap)
		t.check(ci.cam.yaw == yaw and is_equal_approx(foe.cam.yaw, snap.fighters[1 - s].yaw), "only remote aim is overwritten")
		t.check(ci.trace != null and foe.trace != null and ci.rune.visible and not foe.rune.visible, "public traces and private lock")
		t.check(ci.caster.preview.cost == 16.0 + s and foe.caster.preview.is_empty(), "quill for this seat")
		t.check(hud.crescent_t == hud.t, "the player facing away gets a damage crescent")
		t.eq(ci.wizard.f.torso.dead_voxels().size(), Pose.WOUNDS, "each client gets the first page")
		pose.apply(m, next[s])
		t.eq(ci.wizard.f.torso.dead_voxels().size(), Pose.WOUNDS + 3, "both receive the rest of the wound")
		await Kit.close(self, m)


func test_dedicated_ward_uses_each_defenders_own_measured_rtt() -> void:
	var m := _court()
	t.check(await Kit.fight(self, m), "authority ready")
	await Kit.steps(self, 40)
	var a := DuelWard.of(m.wizard(0))
	var b := DuelWard.of(m.wizard(1))
	a.set_host_rtt_ms(120.0)
	b.set_host_rtt_ms(60.0)
	var piece := SolidPieces.Piece.new()
	for s in 2:
		piece.caster = m.wizard(1 - s).f
		piece.vel = -m.cams[s].flat_forward() * 20.0
		var part := m.wizard(s).f.torso
		var ticks := floori((0.06 if s == 0 else 0.03) * Engine.physics_ticks_per_second)
		t.eq(m.court.solid.ward_window.call(piece, part), ticks, "independent latency for each defender")
		piece.vel *= -1.0
		t.eq(m.court.solid.ward_window.call(piece, part), 0, "rear attacks never wait")
	b.set_host_rtt_ms(NAN)
	t.check(b.bolt_grace_ticks == 0 and m.court.solid.ward_window.is_valid(), "one invalid sample leaves the other seat intact")
	a.set_host_rtt_ms(0.0)
	t.check(not m.court.solid.ward_window.is_valid(), "no delay without samples")
	await Kit.close(self, m)


func test_server_slot_zero_can_block_a_real_bolt_during_its_own_grace() -> void:
	var m := _court()
	t.check(await Kit.fight(self, m), "authority ready")
	await Kit.steps(self, 40)
	var ward := DuelWard.of(m.wizard(0))
	ward.set_host_rtt_ms(120.0)
	DuelWard.of(m.wizard(1)).set_host_rtt_ms(20.0)
	var client := Commands.new()
	var server := Commands.new()
	client.stroke(stroke("M", "bolt", 0.23, 0.25, 2))
	for i in 90:
		if not client.stroke_running():
			break
		t.check(server.apply(m, client.sample(m.round_i), 1), "attacker's stroke")
		await Kit.steps(self, 4)
	t.check(m.casters[1].fire({"point": m.wizard(0).f.torso.global_position}), "fire at seat zero down the 12 m lane")
	var bolt: SolidPieces.Piece
	for i in 160:
		await Kit.steps(self, 1)
		for p: SolidPieces.Piece in m.court.solid.pieces:
			if p.form == "bolt" and p.state == SolidPieces.WAIT_WARD:
				bolt = p
		if bolt != null:
			break
	if t.check(bolt != null, "seat zero's contact waits"):
		await Kit.steps(self, ward.bolt_grace_ticks - 1)
		t.eq(bolt.contacts, 0, "defender's longer window survives the other player's update")
		var defender := Commands.new()
		defender.press(L)
		t.check(Commands.new().apply(m, defender.sample(m.round_i), 0), "seat zero's real guard command")
		await Kit.steps(self, 24)
		t.check(bolt.ward_hit and bolt.contacts == 1 and ward.strikes.size() == 1, "exactly one shield impact")
		t.eq(m.court.hits.landed_n, 0, "no body damage")
	await Kit.close(self, m)
