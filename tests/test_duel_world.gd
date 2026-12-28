extends "res://tests/duel_a_kit.gd"
## Build the two courts in sequence. Combat globals can only belong to one
## active court per process, just as they do in the live two-process duel.

const World := preload("res://scripts/duel/duel_world.gd")
const Kit := preload("res://tests/duel_c_kit.gd")


# A sound-only observer. The actual replica still has to accept the packet
# and create a draw-only effect before the observer can see anything.
class GuestEar extends SoundDirector:
	var heard := []

	func spell_release(subject: String, payload: String, form: String, at: Vector3, who: String, source: Node = null, ev: CastEvent = null) -> void:
		heard.append([subject, payload, form, at, who, source, ev])


func _start(peer: World, host: bool) -> DuelMatch:
	var m := Kit.start(self, {"mode":"net", "round_s":90.0, "final_test_at_s":60.0})
	m.court.caster.frame_clock = true
	peer.bind(m, host)
	t.check(await Kit.fight(self, m), "two bows")
	await Kit.steps(self, 24)
	return m


func test_cover_hits_and_tile_removals_across_seeded_rounds() -> void:
	var peer := World.new()
	var m := await _start(peer, true)
	var wall: Breakable = m.court.low_walls[0]
	var tile_id := int(m.court.ids("floor")[0])
	var tile := m.court.block(tile_id)
	var event := Vector3.UP * 0.6
	wall.struck(wall.global_position + event, 25.0, Vector3.BACK)
	var first := peer.drain()
	var hp := wall.hp
	t.check(hp < wall.hp_max and not wall.broken, "a real chip")
	wall.struck(wall.global_position + event, 800.0, Vector3.BACK)
	tile.struck(tile.global_position, 800.0, Vector3.DOWN)
	var second := peer.drain()
	peer.bind(m, true)
	t.check(peer.drain().is_empty(), "events drain once on resume")
	await Kit.close(self, m)
	m = await _start(peer, false)
	wall = m.court.low_walls[0]
	tile = m.court.block(tile_id)
	t.check(peer.apply(bytes_to_var(var_to_bytes(first))), "wire-safe first hit")
	t.check(is_equal_approx(wall.hp, hp) and not wall.broken, "same remaining cover")
	t.check(peer.apply(bytes_to_var(var_to_bytes(second))), "wire-safe collapse")
	t.check(wall.broken and tile.broken and m.court.block(tile_id) == null, "both visuals and cover gone")
	t.check(peer.drain().is_empty(), "no events echoed to authority")
	await Kit.close(self, m)


func test_drawn_spell_and_impact_are_picture_only_on_guest() -> void:
	var peer := World.new()
	var m := await _start(peer, true)
	var c := m.court
	await draw(c, stroke("M", "bolt", 0.23, 0.25, 2))
	t.check(peer.drain().is_empty(), "a charged spell has not left the wand")
	var aim: Vector3 = c.low_walls[0].global_position + Vector3.UP * 0.6
	t.check(c.casting.fire({"point":aim}), "fire by hand")
	var start := peer.drain()
	var rest := []
	for i in 130:
		await get_tree().physics_frame
		rest.append_array(peer.drain())
	t.check(start.any(func(a): return a[0] == "cast" and a[3] == "bolt"), "host reports release")
	t.check(rest.any(func(a): return a[0] == "impact"), "host reports the real contact")
	await Kit.close(self, m)
	m = await _start(peer, false)
	var g := m.court
	var pieces := g.solid.pieces.size()
	t.check(peer.apply(bytes_to_var(var_to_bytes(start))), "release accepted")
	if t.check(peer._live.size() == 1, "one rendered Bolt"):
		var fx: SpellFx = peer._live.values()[0]
		t.check(fx.draw_only and fx.piece == null and fx.school == "fire", "no guest missile")
		t.check(peer.apply(bytes_to_var(var_to_bytes(rest))), "impact accepted")
		t.check(fx.struck_at.is_finite(), "impact rendered")
	t.eq(g.solid.pieces.size(), pieces, "no local spell bodies")
	t.eq((g.get_node("DuelSpells") as DuelSpells).casts, 0, "no second simulation")
	await Kit.close(self, m)


func test_world_packets_cannot_execute_untrusted_gameplay() -> void:
	var peer := World.new()
	var m := await _start(peer, true)
	t.check(not peer.apply([["gone", 0, false]]), "host never accepts a client world")
	peer.bind(m, false)
	var b: Breakable = peer._props[0]
	t.check(not peer.apply([["gone", 0, false], ["hit", 0, Vector3.INF, 20.0, Vector3.UP, 0.0]]),
		"bad coordinates reject the entire batch")
	t.check(not b.broken, "no partial mutation")
	t.check(not peer.apply([["gone", -1, true]]) and not peer.apply([["cast", 2]]), "bad index or missing fields")
	t.check(not peer.apply([["unsafe", 3]]) and not peer.apply([false]), "no dynamic lookup")
	await Kit.close(self, m)


func test_wall_and_rune_are_persistent_but_never_local_traps() -> void:
	var peer := World.new()
	var m := await _start(peer, true)
	var releases := []
	var changes := []
	for form: String in ["wall", "rune"]:
		await charge_bolt(m.court, form)
		t.check(m.court.casting.fire({"point": Vector3(-3.0, 0.0, 3.0)}), "committed " + form)
		var batch := peer.drain()
		var casts := batch.filter(func(a): return a[0] == "cast" and a[3] == form)
		if not t.check(casts.size() == 1, form + " released"):
			continue
		releases.append_array(casts)
		var fx: SpellFx = peer._live[casts[0][1]].fx
		await Kit.steps(self, 112)
		if form == "wall":
			fx.wall.start_break(true, Vector3.RIGHT)
		else:
			fx.rune.trip()
		changes.append_array(peer.drain().filter(func(a): return a[0] in ["break", "rune"]))
	await Kit.close(self, m)
	m = await _start(peer, false)
	t.check(peer.apply(bytes_to_var(var_to_bytes(releases))), "both releases accepted")
	await Kit.steps(self, 112)
	peer.bind(m, false)
	t.check(peer.apply(bytes_to_var(var_to_bytes(changes))), "committed wall and rune transitions")
	t.eq(changes.size(), 2, "only one event per transition")
	for fx: SpellFx in peer._live.values():
		t.check(fx.draw_only, "presentation only")
		if fx.form == "wall":
			t.check(fx.wall.break_f >= 0 and fx._wall_med.is_empty(), "wall comes down without a medium")
		if fx.form == "rune":
			t.check(fx.rune.trig_f > 0 and not fx.on_impact.is_valid(), "rune trips without a damage callback")
	await Kit.close(self, m)


func test_mixed_bolt_cloud_stays_visible_after_the_missile() -> void:
	var peer := World.new()
	var m := await _start(peer, true)
	await draw(m.court, stroke("M", "bolt", 0.23, 0.25, 2,
		{"symbols": ["M", "wave"], "speed":1.2, "comma_s":0.55}))
	var aim: Vector3 = m.court.low_walls[0].global_position + Vector3.UP * 0.6
	t.check(m.court.casting.fire({"point":aim}), "fire a mixed shot")
	var first := []
	var last := []
	for i in 360:
		await get_tree().physics_frame
		if i < 100:
			first.append_array(peer.drain())
		else:
			last.append_array(peer.drain())
	t.check(first.any(func(a): return a[0] == "field" and a[3] == "steam_cloud"), "a real cloud formed")
	t.check(last.any(func(a): return a[0] == "clear"), "cloud expired")
	await Kit.close(self, m)
	m = await _start(peer, false)
	t.check(peer.apply(bytes_to_var(var_to_bytes(first))), "receive the field")
	if t.check(peer._fields.size() == 1, "one visible reaction"):
		var field: VoxelShape = peer._fields.values()[0]
		t.check(field.count > 0 and field.global_position.distance_to(aim) < 3.0, "rendered at cover")
	t.check(peer.apply(bytes_to_var(var_to_bytes(last))) and peer._fields.is_empty(), "no residual field")
	await Kit.close(self, m)


func test_beam_burst_and_nova_share_the_host_release_and_stop() -> void:
	var peer := World.new()
	var m := await _start(peer, true)
	var c := m.court
	var releases := []
	var stream := []
	for form: String in ["burst", "nova", "beam"]:
		await charge_bolt(c, form)
		if form == "beam":
			c.caster.press(R)
		var batch := peer.drain()
		var casts := batch.filter(func(a): return a[0] == "cast" and a[3] == form)
		t.eq(casts.size(), 1, "one host " + form)
		releases.append_array(casts)
		for i in 50:
			await get_tree().physics_frame
			if form == "beam" and i == 34:
				c.caster.unpress(R)
			for a: Array in peer.drain():
				if a[0] in ["aim", "stop"]:
					stream.append(a)
	t.check(stream.any(func(a): return a[0] == "aim"), "beam reports the actual moving contact")
	t.check(stream.any(func(a): return a[0] == "stop"), "host ended the beam on button up")
	await Kit.close(self, m)
	m = await _start(peer, false)
	t.check(peer.apply(bytes_to_var(var_to_bytes(releases))), "three releases accepted")
	t.eq(peer._live.size(), 3, "all three forms visible")
	t.check(peer.apply(bytes_to_var(var_to_bytes(stream))), "aim and stop replayed")
	for fx: SpellFx in peer._live.values():
		t.check(fx.draw_only, fx.form + " is visual")
		if fx is BeamFx:
			var beam := fx as BeamFx
			t.check(beam.aim_fn.is_valid() and beam.stop_f <= beam.f + 1, "beam ends on host timing")
	await Kit.steps(self, 54)
	t.check(m.court.solid.pieces.is_empty() and m.court.physics.fronts.is_empty(), "no second blast")
	await Kit.close(self, m)


func test_guest_hears_one_release_per_fan_and_tracks_the_host_beam() -> void:
	var peer := World.new()
	var m := await _start(peer, true)
	await draw(m.court, stroke("M", "bolt", 0.23, 0.25, 2,
		{"symbols": ["M", "wave"], "speed":1.2, "comma_s":0.55}))
	var aim: Vector3 = m.court.low_walls[0].global_position + Vector3.UP * 0.6
	t.check(m.court.casting.fire({"point":aim}), "fire the mixed shot for the guest")
	var releases := peer.drain().filter(func(a): return a[0] == "cast" and a[3] == "bolt")
	await Kit.close(self, m)
	if not t.check(releases.size() == 1 and releases[0].size() == 13, "one native host release"):
		return
	var original: Array = bytes_to_var(var_to_bytes(releases[0]))
	t.check(original[4] == "fire" and original[5] == "water", "both native schools made it onto the wire")
	m = await _start(peer, false)
	var ear := GuestEar.new()
	var real := m.court.sound
	m.court.sound = ear
	var id: int = original[1]
	t.check(not peer.apply([original, ["cast", -1]]) and ear.heard.is_empty(), "no audio from a rejected batch")
	t.check(peer.apply([original]) and peer.apply([original]), "receive and replay the first packet")
	if t.eq(ear.heard.size(), 1, "one native mixed release, including after a retry"):
		t.eq(ear.heard[0], ["fire", "water", "bolt", original[6], String(m.wizard(0).name), peer._live[id], null],
			"the guest hears the actual transmitted schools at the original muzzle")
	# Reuse the real host event to exercise a split fan at the transport boundary.
	var ray: Vector3 = original[7] - original[6]
	for i in range(1, 3):
		var clone := original.duplicate()
		clone[1] = id + i
		clone[7] = original[6] + ray.rotated(Vector3.UP, deg_to_rad(Tuning.f("spell.copy_spread_deg") * i))
		t.check(peer.apply(bytes_to_var(var_to_bytes([clone]))), "split-off fan member")
	t.eq(peer._live.size(), 3, "all the pictures survive")
	t.eq(ear.heard.size(), 1, "one sound across three consecutive packets")
	var beam := original.duplicate()
	beam[1] = id + 3
	beam[2] = 1
	beam[3] = "beam"
	beam[4] = "water"
	beam[5] = "fire"
	beam[11] = 1.5
	beam[12] = "mix:fire"
	t.check(peer.apply([beam]), "the other seat casts a reversed pair")
	if t.eq(ear.heard.size(), 2, "a new cast and a different owner"):
		t.eq(ear.heard[1], ["water", "fire", "beam", beam[6], String(m.wizard(1).name), peer._live[id+3], null],
			"the actual guest effect carries the lifetime of the stream")
		t.check(ear.heard[1][5] is BeamFx, "the guest stream has a live source")
	t.check(peer.apply([["aim",id+3,aim],["stop",id+3]]), "authoritative stop")
	t.eq(ear.heard.size(), 2, "no extra attack for the host aim and stop")
	for failure: String in ["backfire", "crumble"]:
		var bad := original.duplicate()
		bad[1] = id + 4 if failure == "backfire" else id + 5
		bad[5] = ""
		bad[12] = failure
		t.check(peer.apply([bad]), "accepted failure effect")
	t.eq(ear.heard.size(), 2, "a failed cast never plays the paid release")
	t.eq((m.court.get_node("DuelSpells") as DuelSpells).casts, 0, "sound playback never recasts the spell")
	m.court.sound = real
	ear.free()
	await Kit.close(self, m)
