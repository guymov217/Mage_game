extends Node
## Water, Air and Ice drawn alone and raised, in a friends' room: a geyser that throws, a wind that carries, a pillar of ice
## that lifts. Any seat's; nobody is kept in the air; a guest draws the same thing and stands on nothing of his own.
const Kit := preload("res://tests/duel_c_kit.gd")
const Room := preload("res://tests/friends_kit.gd")
const World := preload("res://scripts/duel/duel_world.gd")
const Pose := preload("res://scripts/duel/duel_pose.gd")
const Raise := preload("res://scripts/spells/duel_raise.gd")
var t


func _put(m: DuelMatch, seat: int, prey: int) -> void:
	for w: Wizard in m.court.wizards:
		Room.put(m, w.slot, m.court.spawns[w.slot].position)
	Room.put(m, prey, Vector3(1.6, 0, 0.4))
	Room.put(m, seat, Vector3(1.6, 0, 5.0))
	await Kit.steps(self, 60)


func _rise(m: DuelMatch, seat: int, school: String, at: Vector3) -> Raise:
	var ev := await Room.cast(self, m, seat, [school], "raise", at)
	if not t.check(ev != null and ev.spec.form == "raise" and ev.spec.subject == school, "seat %d raises %s" % [seat, school]):
		return null
	for node in m.court.get_children():
		if node is Raise and node.spec == ev.spec:
			return node
	t.check(false, "%s stands in the court" % school)
	return null


## No spell, or one that crumbles in the hand as in every other room; and nothing stands up.
func _nothing(m: DuelMatch, ev: CastEvent) -> bool:
	return (ev == null or ev.spec.quality == RecognitionResult.Quality.CRUMBLE) and not m.court.get_children().any(func(n): return n is Raise)


func test_each_of_them_lifts_whoever_stands_there() -> void:
	for row: Array in [["water", 0], ["air", 3], ["ice", 3]]:
		var m := await Room.room(self, {"seed":31})
		await _put(m, row[1], 1)
		var f := m.wizard(1).f
		var floor_y := f.torso.global_position.y
		var live := await _rise(m, row[1], row[0], f.torso.global_position)
		if live != null:
			var top := 0.0
			var air := 0
			for i in 420:
				await Kit.steps(self, 1)
				var up := f.torso.global_position.y - floor_y
				top = maxf(top, up)
				air += int(up > 0.25)
			print("RAISE %s by seat %d: %.2f m up, %.2f s off the floor, then %s" % [row[0], row[1], top, air / 120.0, f.state])
			t.check(top > (1.0 if row[0] != "ice" else 0.8) and top < 3.6, "%s lifts him, and not out of the room" % row[0])
			t.check(f.alive, "he lives")
			if row[0] != "ice":
				t.check(f.torso.global_position.y - floor_y < 0.3, "and he is down again")
		await Kit.close(self, m)


func test_he_walks_out_and_two_winds_do_not_keep_him() -> void:
	var m := await Room.room(self, {"seed":32})
	await _put(m, 0, 1)
	var w := m.wizard(1)
	var at := w.f.torso.global_position
	var floor_y := at.y
	if await _rise(m, 0, "air", at) != null:
		m.inputs[1].move_axis = Vector2(1, 0)
		var out := -1.0
		var began := -1.0
		for i in 360:
			await Kit.steps(self, 1)
			if began < 0.0 and w.f.torso.global_position.y > floor_y + 0.1:
				began = m.clock
			if out < 0.0 and w.f.torso.global_position.slide(Vector3.UP).distance_to(at.slide(Vector3.UP)) > 0.75:
				out = m.clock
		m.inputs[1].move_axis = Vector2.ZERO
		print("WIND a man who keeps walking is out after %.2f s of it" % (out - began))
		t.check(out > 0.0 and (began < 0.0 or out - began < 1.6), "he walks out of it")
	await Kit.close(self, m)
	m = await Room.room(self, {"seed":33})
	await _put(m, 0, 1)
	Room.put(m, 3, Vector3(-3.0, 0, 3.0))
	await Kit.steps(self, 40)
	var f := m.wizard(1).f
	at = f.torso.global_position
	floor_y = at.y
	var a := await _rise(m, 0, "air", at + Vector3(-0.2, 0, 0))
	var b := await _rise(m, 3, "air", at + Vector3(0.2, 0, 0))
	var longest := 0
	var now := 0
	for i in 720:
		await Kit.steps(self, 1)
		now = now + 1 if f.torso.global_position.y - floor_y > 0.3 else 0
		longest = maxi(longest, now)
	print("WIND two of them: %.2f s in the air at the longest" % (longest / 120.0))
	t.check(a != null and b != null and longest / 120.0 < 2.6, "two winds side by side let him down")
	await Kit.close(self, m)


func test_what_stays_shut_and_what_a_guest_sees() -> void:
	var m := await Room.room(self, {"seed":34, "mode":"net", "foe":"dummy", "dedicated":true, "training":false, "bot_tier":0, "players":3})
	var wire := World.new()
	wire.bind(m, true)
	await _put(m, 2, 1)
	for shut: Array in [["fire"], ["telekinesis"], ["water", "water"], ["space"]]:
		var ev := await Room.cast(self, m, 2, shut, "raise", Vector3(1.6, 0, 2.4))
		t.check(_nothing(m, ev), "%s raised does nothing here" % [shut])
	var ev := await Room.cast(self, m, 2, ["ice"], "raise", Vector3(1.6, 0, 2.4), {"polarity":"reversed"})
	t.check(_nothing(m, ev), "nor a pit")
	wire.drain()
	var live := await _rise(m, 2, "ice", Vector3(1.6, 0, 2.4))
	var rows := wire.drain().filter(func(a): return a[0] == "cast" and a[3] == "raise")
	if t.check(live != null and rows.size() == 1, "one row for it"):
		var hold := live.fx.hold_end_f
		await Kit.close(self, m)
		var opts := {"mode":"net", "party":true, "replica":true, "full_magic":true, "players":3, "arena":"lake", "local_slot":1, "seed":34}
		m = Kit.start(self, opts)
		Pose.new().freeze(m, 1)
		wire = World.new()
		wire.bind(m, false)
		t.check(wire.apply(bytes_to_var(var_to_bytes(rows))), "the guest takes it")
		var fx := wire._live.get(rows[0][1]) as RaiseFx
		t.check(fx != null and fx.draw_only and fx.hold_end_f == hold and m.court.get_node_or_null("Rising") == null, "the same pillar for as long, and nothing solid of his own")
		if fx != null:
			await Kit.steps(self, 60)
			t.check(wire.apply([["end", rows[0][1]]]) and fx._shattered, "broken there, it breaks here")
		await Kit.close(self, m)
		opts.full_magic = false
		m = Kit.start(self, opts)
		wire = World.new()
		wire.bind(m, false)
		t.check(not wire.apply(rows), "a guest of any other room refuses it")
	await Kit.close(self, m)
