extends Node
## A friends' room over the network. The host's room plays; what it would send (rows and poses, through bytes) is written
## down, and then a guest's room of the same build plays it back: he must see the same doors, the same glass, the same
## table at the same place. One who joins late gets the once-a-second word alone and must arrive at the same picture.
const Kit := preload("res://tests/duel_c_kit.gd")
const Room := preload("res://tests/friends_kit.gd")
const World := preload("res://scripts/duel/duel_world.gd")
const Pose := preload("res://scripts/duel/duel_pose.gd")
const Friends := preload("res://scripts/duel/friends_magic.gd")
const NET := {"mode":"net", "foe":"dummy", "dedicated":true, "training":false, "bot_tier":0, "players":3, "seed":21}
var t
var _tape: Array = []
var _wire: World
var _pose: Pose


func _host(o := {}) -> DuelMatch:
	var d := NET.duplicate()
	d.merge(o, true)
	var m := await Room.room(self, d)
	_tape = []
	_wire = World.new()
	_wire.bind(m, true)
	_pose = Pose.new()
	return m


## `n` steps of the host's room, written down.
func _roll(m: DuelMatch, n: int) -> void:
	for i in n:
		await Kit.steps(self, 1)
		_write(m, i % 4 == 0)


func _write(m: DuelMatch, pose: bool) -> void:
	var rows := _wire.drain()
	var line := {"clock":m.clock, "rows":var_to_bytes(rows)}
	if pose:
		line.pose = var_to_bytes(_pose.capture(m, 1))
	_tape.append(line)


func _guest(o := {}) -> DuelMatch:
	var d := NET.duplicate()
	d.merge(o, true)
	d.merge({"full_magic":true, "party":not bool(d.get("teams", false)), "arena":"lake", "replica":true, "dedicated":false, "local_slot":1}, true)
	return Kit.start(self, d)


func _snap(m: DuelMatch) -> Dictionary:
	var home := Room.home(m)
	var out := {"doors":{}, "boots":[], "march":[]}
	for slot in m.opts.players:
		if not home.gate_rows(slot).is_empty():
			out.doors[slot] = home.gate_rows(slot)
		if home.boots_left(slot) > 0.0:
			out.boots.append(slot)
	if home.march != null:
		for row: Dictionary in home.march.rows:
			out.march.append([home._index[row.b.get_instance_id()], row.b.global_position, row.phase])
	return out


func _same(magic: Node, want: Dictionary, who: String) -> void:
	var seen := {}
	for slot: int in magic.doors:
		seen[slot] = magic.doors[slot].flat
	t.eq(seen, want.doors, who + ": the same doors")
	var shod: Array = magic.boots.keys()
	shod.sort()
	t.eq(shod, want.boots, who + ": the same boots")
	for row: Array in want.march:
		var b: Breakable = magic.props[row[0]]
		var gap := b.global_position.distance_to(row[1])
		t.check(magic.march.marching(b) and gap < 0.45, "%s: the same table walks there (%.2f m off, %s)" % [who, gap, row[2]])


## The guest hears `tape` as it was sent; the pose sets his clock.
func _hear(g: DuelMatch, world: World, pose: Pose, tape: Array) -> bool:
	var good := true
	for line: Dictionary in tape:
		if line.has("pose"):
			var snap: Dictionary = bytes_to_var(line.pose)
			good = pose.apply(g, snap) and good
		good = world.apply(bytes_to_var(line.rows)) and good
		g.clock = line.clock
		await Kit.steps(self, 1)
	return good


func _table(m: DuelMatch) -> Breakable:
	for b: Node in m.court.get_tree().get_nodes_in_group(&"party_furniture"):
		if m.court.is_ancestor_of(b) and not (b as Breakable).broken:
			return b as Breakable
	return null


func test_a_guest_and_a_late_one_see_what_the_host_plays() -> void:
	var m := await _host()
	var home := Room.home(m)
	if not t.check(home != null and m.opts.full_magic, "the host's room is open over the network"):
		await Kit.close(self, m)
		return
	var b := _table(m)
	for w: Wizard in m.court.wizards:
		Room.put(m, w.slot, m.court.spawns[w.slot].position)
	await _roll(m, 50)
	# Seat 2's doors: put up through his own bolts, one after the other (test_friends_doors.gd has the drawing).
	var d: Node = home.doors(2)
	var spots := []
	for x in range(-9, 10):
		for z in range(-9, 10):
			var a := Vector3(x * 0.8, 0, z * 0.8)
			if spots.is_empty() and a.distance_to(b.global_position) > 4.0 and d._stand(d._floor(a), Vector3.RIGHT) and d._stand(d._floor(a + Vector3.RIGHT * 5.0), Vector3.RIGHT) \
					and Room.clear(m, a + Vector3(2.5, 1.25, 3.6), a + Vector3(0, 0.3, 0)) and Room.clear(m, a + Vector3(2.5, 1.25, 3.6), a + Vector3(5, 0.3, 0)) and Room.clear(m, a + Vector3(2.5, 1.8, 3.6), a + Vector3(2.5, 0.2, 3.6)):
				spots = [a, a + Vector3.RIGHT * 5.0]
	Room.put(m, 2, spots[0] + Vector3(2.5, 0, 3.6))
	await _roll(m, 20)
	for at: Vector3 in spots:
		var ev := await Room.cast(self, m, 2, ["space"], "bolt", at)
		t.check(ev != null and ev.spec.subject == "space", "a guest's seat draws a door")
		await _roll(m, 90)
	t.check(home.gate_rows(2).size() == 4, "the pair stands")
	# Seat 1 through it.
	Room.put(m, 1, home.gate_rows(2)[0] + home.gate_rows(2)[1] * 1.2)
	await _roll(m, 20)
	var way: Vector3 = -home.gate_rows(2)[1]
	m.cams[1].yaw = atan2(way.x, way.z)
	m.inputs[1].move_axis = Vector2(0, 1)
	var crossed := []
	home.told.connect(func(r):
		if r[0] == "cross":
			crossed.append(r))
	for i in 200:
		var to: Vector3 = home.gate_rows(2)[0] - m.wizard(1).f.torso.global_position
		if to.slide(Vector3.UP).dot(way) > 0.25:
			m.cams[1].yaw = atan2(to.x, to.z)
		await _roll(m, 1)
		if not crossed.is_empty():
			break
	m.inputs[1].move_axis = Vector2.ZERO
	t.check(crossed.size() == 1 and crossed[0][1] == 1, "he goes through")
	await _roll(m, 40)
	var landed: Vector3 = m.wizard(1).f.torso.global_position
	var mark_i := _tape.size()
	var at_doors := _snap(m)
	# Glass under seat 1, by seat 0.
	Room.put(m, 0, Room.place(m, 0, landed, 3.0, 0.2, [1]))
	await _roll(m, 30)
	var feet := RuneTrap.feet_of(m.wizard(1).f)
	var ev := await Room.cast(self, m, 0, ["alchemy"], "rune", ((feet[0] as Vector3) + (feet[1] as Vector3)) * 0.5)
	t.check(ev != null and ev.spec.form == "rune", "seat 0 draws the glass rune")
	for i in 160:
		await _roll(m, 1)
		if home.boots_left(1) > 0.0:
			break
	t.check(home.boots_left(1) > 0.0, "his boots are glass")
	# And the table wakes.
	Room.put(m, 2, Room.place(m, 2, b.global_position, 3.0, 0.6))
	await _roll(m, 40)
	ev = await Room.cast(self, m, 2, ["animation"], "bolt", b.global_position + Vector3.UP * 0.87)
	t.check(ev != null and ev.spec.subject == "animation", "seat 2 wakes the table")
	for i in 160:
		await _roll(m, 1)
		if home.march != null and home.march.rows.any(func(r): return r.phase == "hop" and int(r.hops) >= 1):
			break
	t.check(home.march != null and home.march.rows.size() == 1, "it walks")
	await _roll(m, 2)
	var last := _snap(m)
	var magic: Node = m.court.get_node("FriendsWire")
	t.eq(magic.dropped, 0, "every row of the host's own was fit to send")
	var book := []
	for line: Dictionary in _tape:
		for row: Array in bytes_to_var(line.rows):
			if row[0] == "book":
				book = row
	var bytes := 0
	for line: Dictionary in _tape:
		bytes += (line.rows as PackedByteArray).size()
	print("WIRE rows: %.0f bytes a second over %.1f s; the once-a-second word %d bytes" % [bytes / (_tape.size() / 120.0), _tape.size() / 120.0, var_to_bytes(book).size()])
	# The last word as it would be said now (the late one hears it within a second).
	var now := ["book", 9999, magic._all_doors(), magic._all_boots(), magic.march_rows(), magic._all_images(), magic.home.stamps(), magic.home.cords()]
	var final_pose: PackedByteArray = var_to_bytes(Pose.new().capture(m, 1))
	var clock := m.clock
	await Kit.close(self, m)

	var g := _guest()
	var pose := Pose.new()
	pose.freeze(g, 1)
	var world := World.new()
	world.bind(g, false)
	magic = g.court.get_node_or_null("FriendsWire")
	t.check(magic != null and g.court.get_node_or_null("FriendsMagic") == null, "the guest has the pictures and none of the rules")
	t.check(await _hear(g, world, pose, _tape.slice(0, mark_i)), "every batch of the first part is taken")
	_same(magic, at_doors, "guest after the doors")
	var there := g.wizard(1).f.torso.global_position
	t.check(there.distance_to(landed) < 0.25, "and he stands where he came out (%.2f m off)" % there.distance_to(landed))
	t.check(await _hear(g, world, pose, _tape.slice(mark_i)), "every batch of the rest is taken")
	_same(magic, last, "guest at the end")
	await Kit.close(self, g)

	g = _guest()
	pose = Pose.new()
	pose.freeze(g, 1)
	world = World.new()
	world.bind(g, false)
	magic = g.court.get_node("FriendsWire")
	pose.apply(g, bytes_to_var(final_pose))
	g.clock = clock
	t.check(world.apply([now]), "one who comes late hears the word")
	await Kit.steps(self, 2)
	_same(magic, last, "late guest")
	t.check(world.apply([["book", 10000, [], [], [], [], [], []]]), "and the next one")
	await Kit.steps(self, 2)
	t.check(magic.doors.is_empty() and magic.boots.is_empty(), "what is over there is over here")
	# Nothing that does not belong on the wire is taken.
	for bad: Array in [["spell", 1, 0, "fire", "", Vector3.ZERO, Vector3.FORWARD * 20.0, 0.1], ["spell", 1, 3, "space", "", Vector3.ZERO, Vector3.FORWARD * 20.0, 0.1],
			["spell", 1, 0, "space", "alchemy", Vector3.ZERO, Vector3.FORWARD * 20.0, 0.1], ["spell", 1, 0, "space", "", Vector3(NAN, 0, 0), Vector3.FORWARD * 20.0, 0.1],
			["doors", 0, [Vector3.ZERO, Vector3.UP], 4.0], ["doors", 0, [Vector3.ZERO, Vector3.RIGHT], INF], ["boots", 5, 3.0], ["cross", 1, Vector3.ZERO], ["skid", 9, true], ["skid", 1, 1],
			["march", 99999, 1, Vector3.ZERO, 0.0, Vector3.ZERO, 0, 1], ["march", 0, 7, Vector3.ZERO, 0.0, Vector3.ZERO, 0, 1], ["cue", 0, "nonsense", Vector3.ZERO, 1.0, Vector3.ZERO],
			["turn", 0, Vector3.ZERO, Vector3.RIGHT], ["book", 1, [], [], [], [], []], ["pen", 7], ["give_me_everything", 1]]:
		t.check(not world.apply([bad]), "refused: %s" % [bad])
	await Kit.close(self, g)


func test_every_other_room_has_none_of_it() -> void:
	for o: Dictionary in [{"players":2, "party":false}, {"players":2, "party":false, "ranked":true}, {"players":4, "party":true, "full_magic":false}]:
		var d := NET.duplicate()
		d.merge({"arena":"lake" if o.party else "courtyard"}, true)
		d.merge(o, true)
		var m := Kit.start(self, d)
		await Kit.steps(self, 4)
		var world := World.new()
		world.bind(m, true)
		t.check(m.court.get_node_or_null("FriendsWire") == null and m.court.get_node_or_null("FriendsMagic") == null, "nothing of it in %s" % [o])
		await Kit.close(self, m)
		d.merge({"replica":true, "dedicated":false, "local_slot":1}, true)
		m = Kit.start(self, d)
		await Kit.steps(self, 4)
		world = World.new()
		world.bind(m, false)
		t.check(not world.apply([["boots", 0, 3.0]]) and not world.apply([["book", 1, [], [], [], [], [], []]]), "and its guest refuses the rows")
		await Kit.close(self, m)


func test_an_ordinary_bolt_bends_on_the_guest_too() -> void:
	var g := _guest()
	var pose := Pose.new()
	pose.freeze(g, 1)
	var world := World.new()
	world.bind(g, false)
	t.check(world.apply([["cast", 77, 0, "bolt", "fire", "", Vector3(0, 1.4, 0), Vector3(12, 1.4, 0), 1, 1.0, 100.0, 0.0, ""]]), "a bolt of the host's")
	var fx: SpellFx = world._live.get(77)
	if not t.check(is_instance_valid(fx), "flies here"):
		await Kit.close(self, g)
		return
	await Kit.steps(self, 6)
	t.check(world.apply([["bend", 77, Vector3(3, 1.4, 2), Vector3.BACK * 20.0]]), "taken")
	await Kit.steps(self, 12)
	if t.check(is_instance_valid(fx) and fx._flight_path.is_valid(), "it lives on"):
		var p: Vector3 = fx._flight_path.call()
		t.check(absf(p.x - 3.0) < 0.01 and p.z > 2.0, "and flies its new way (%s)" % p)
	t.check(world.apply([["bend", 78, Vector3(3, 1.4, 2), Vector3.BACK * 20.0]]), "one that is gone already is no error")
	await Kit.close(self, g)


func test_both_sides_agree_on_the_book_before_a_seat_is_taken() -> void:
	var Server := load("res://scripts/duel/league/league_server.gd")
	var Client := load("res://scripts/duel/league/league_client.gd")
	var s: Node = Server.new()
	var c: Node = Client.new()
	for row: Array in [[3, false, false, false, false, true], [4, false, false, false, false, true], [4, true, false, false, false, true], [2, false, false, false, false, false],
			[6, false, false, false, false, false], [6, true, false, false, false, false], [8, false, true, false, false, false], [4, false, true, false, false, false], [4, false, false, true, false, false], [4, true, false, false, true, false]]:
		s.players = row[0]
		s.teams = row[1]
		s.open_arena = row[2]
		s.coop = row[3]
		s.doubles = row[4]
		t.check(s._full_magic() == row[5], "%d seats teams=%s open=%s coop=%s ranked pairs=%s: %s" % row)
		t.check(s._agreed({}).has("full_magic") == row[5], "and is said only when it is so")
	s.players = 4
	s.teams = false
	s.open_arena = false
	s.coop = false
	s.doubles = false
	c.players = 4
	var hall: Dictionary = s._agreed({"teams":false})
	t.check(not c._same_mode(hall), "a guest who agreed to no academy is not given it silently")
	c.full_magic = true
	t.check(c._same_mode(hall) and not c._same_mode({"teams":false}), "and one who agreed keeps it")
	t.check(DuelMatch.Arenas.VERSION >= 12, "an older build is turned away at the door")
	s.free()
	c.free()
