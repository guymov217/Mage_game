extends "res://tests/party_furniture_kit.gd"
## Every social arena's furniture (party_furnish.gd): the same from every seat, clear of what else stands there, thrown
## through by a real Telekinesis Bolt, and whole again the next round. Contacts, breaks and flights are the physics' own.
const Furnish := preload("res://scripts/ordan/maps/party_furnish.gd")
const NAMES := {"catch": "party_catch", "casket": "party_casket", "stall": "party_stall", "still": "party_still", "pots": "party_pots", "tea": "party_tea", "study": "party_study", "sled": "party_sled", "bench": "party_bench"}


static func _all(m: DuelMatch) -> Array:
	return Breakable.all.filter(func(b): return is_instance_valid(b) and m.court.is_ancestor_of(b) and b.is_in_group(Furniture.GROUP))


static func _near(m: DuelMatch, model: String, at: Vector3) -> Breakable:
	var best: Breakable = null
	for b: Breakable in _all(m):
		if b.model == model and (best == null or b.position.distance_to(at) < best.position.distance_to(at)):
			best = b
	return best


func _options(arena: String, n: int) -> Dictionary:
	var o := {"arena": arena, "players": n}
	if n == 8:
		o.open_arena = true
	return o


## One room of each kind and size (six play in teams, and a team room is not a social one): what every seat has round it, and what the engine finds inside the furniture.
func _fair(arena: String) -> void:
	for n: int in ([2] if not arena in Arenas.GROUP else [2, 3, 4, 8]):
		var o := OPTS.duplicate()
		o.merge(_options(arena, n), true)
		var m := Kit.start(self, o)
		await Kit.wait_phase(self, m, "bow", 600)
		await Kit.steps(self, 4)
		var all := _all(m)
		var name_ := "%s for %d: " % [arena, n]
		t.check(all.size() >= mini(n, 4), name_ + "%d pieces" % all.size())
		# Of each kind that stands there, the nearest is as far from every seat.
		var kinds := {}
		for b: Breakable in all:
			kinds[b.model] = []
		var first := []
		for p: Marker3D in m.court.spawns:
			for kind: String in kinds:
				var near := all.filter(func(b): return b.model == kind).map(func(b): return Vector2(b.position.x - p.position.x, b.position.z - p.position.z).length())
				kinds[kind].append(snappedf(near.min(), 0.01))
			first.append(kinds.values().map(func(row): return row[-1]).min())
			t.check(first[-1] > 2.2 and first[-1] < 5.0, name_ + "room round the start, and yet within a throw of it: %.2f" % first[-1])
		print("   ", name_, kinds)
		for kind: String in kinds:
			t.check(float(kinds[kind].max()) - float(kinds[kind].min()) < 0.11, name_ + "%s as far from every seat: %s" % [kind, kinds[kind]])
		var space := m.court.get_world_3d().direct_space_state
		for b: Breakable in all:
			for cs: Node in b.get_children():
				if cs is CollisionShape3D:
					var q := PhysicsShapeQueryParameters3D.new()
					q.shape = cs.shape
					q.transform = (cs as CollisionShape3D).global_transform.translated(Vector3.UP * 0.03)
					q.collision_mask = VoxelPart.LAYER_WORLD
					q.exclude = [b.get_rid()]
					for r: Dictionary in space.intersect_shape(q):
						t.check(false, name_ + "%s at %s stands in %s" % [b.model, b.position.snappedf(0.01), r.collider.name])
			if m.court.relics != null:
				for p: Dictionary in m.court.relics.props:
					t.check(Vector2(p.foot.x - b.position.x, p.foot.z - b.position.z).length() > 1.3, name_ + "%s clear of the %s" % [b.model, p.get("kind", "relic")])
				t.check(m.court.get("springs") == null or m.court.springs.safe(b.position), name_ + "and of the springs")
		if n == 2:
			var a: Vector3 = m.court.spawns[0].position
			var z: Vector3 = m.court.spawns[1].position
			for y: float in [0.6, 1.2, 1.6]:
				for lane: float in [-1.0, 0.0, 1.0]:
					var q := PhysicsRayQueryParameters3D.create(a + Vector3(0, y, lane), z + Vector3(0, y, lane), VoxelPart.LAYER_WORLD)
					for step in 6:
						var r := space.intersect_ray(q)
						if r.is_empty():
							break
						t.check(not (r.collider as Node).is_in_group(Furniture.GROUP), name_ + "no furniture in the duel's own lane")
						q.exclude = q.exclude + [r.rid]
		await Kit.close(self, m)


func test_fair_places_on_the_lake() -> void:
	await _fair("lake")


func test_fair_places_in_the_library() -> void:
	await _fair("library")


func test_fair_places_in_the_colleges() -> void:
	await _fair("alchemy_lab")
	await _fair("greenhouse")


func test_fair_places_among_graves_and_bells() -> void:
	await _fair("graveyard")
	await _fair("bell_market")


## A throw at the piece nearest `stand`, from behind him; `over` and `last` must be heard to land, in that order.
func _through(m: DuelMatch, model: String, stand: Vector3, over: String, last: String, pitch := 0.0, piece: Breakable = null) -> Dictionary:
	var b := piece if piece != null else _near(m, model, stand)
	var way := (b.position - stand).slide(Vector3.UP).normalized()
	var row := await _throw(m, b, stand, atan2(way.x, way.z), -way, 620, pitch)
	if not t.check(row.gripped and row.has("mess"), model + ": lifted, and through it"):
		return row
	t.check(row.flight_hits.size() == 1 and row.flight_hits[0].broken, model + ": one blow, and it gives way: " + str(row.flight_hits.map(func(h): return [h.J, h.broken])))
	t.check(row.alive and row.stood > 0, model + ": and he gets up")
	for i in 240:   # (he may be on his feet before the last of it is down)
		if not is_instance_valid(row.mess) or _cue({"cues": row.mess.cues}, "land " + last) > 0.0:
			break
		await Kit.steps(self, 1)
	if is_instance_valid(row.mess):
		row.cues = row.mess.cues.duplicate()
	if last == "":
		return row
	if over != "":
		t.check(_cue(row, "land " + over) > 0.0, model + ": the %s comes down" % over)
		t.check(_cue(row, "land " + last) > _cue(row, "land " + over), model + ": and the %s after it" % last)
	else:
		t.check(_cue(row, "land " + last) > 0.5, model + ": the %s comes down late" % last)
	return row


func test_through_the_fish_and_the_fish_slides() -> void:
	var m := await _room({"arena": "lake", "players": 4})
	var b := _near(m, "party_catch", Vector3(10.4, 0, 1.95))
	var foot := b.position
	var row := await _through(m, "party_catch", Vector3(8.3, 0, 1.1), "fish", "cup")
	var far := 0.0
	for r: Dictionary in ((row.mess as Mess).bodies if row.has("mess") and is_instance_valid(row.mess) else []):
		if r.joint == "fish" and is_instance_valid(r.p):
			far = Vector2(r.p.global_position.x - foot.x, r.p.global_position.z - foot.z).length()
	t.check(far > 1.2, "a wet fish on ice goes on: %.2f m" % far)
	await Kit.close(self, m)


func test_the_table_before_a_beacon_and_then_the_beacon() -> void:
	var m := await _room({"arena": "lake", "players": 4})
	var post: Breakable = m.court.columns.filter(func(c): return c.position.x > 0.0 and c.position.z > 0.0)[0]
	var stood_at := post.position.slide(Vector3.UP)
	# The two of them face to face, as they are when a man is thrown that way.
	m.wizard(0).f.teleport(Vector3(8.6, 0, 7.0))
	for i in 2:
		var yaw := atan2(-1.7, -1.3) if i == 0 else atan2(1.7, 1.3)
		m.wizard(i).face_yaw = yaw
		m.cams[i].yaw = yaw
	var row := await _through(m, "party_tea", Vector3(6.9, 0, 5.7), "", "cup", 0.0, _near(m, "party_tea", Vector3(5, 0, 4.4)))   # (not the one that stands nearer, to be lifted)
	# (The smash may break the beacon, and then it is gone: found by where it stood.)
	var bumps := m.court.knock.hits.filter(func(h): return (h.get("at", Vector3.INF) as Vector3).slide(Vector3.UP).distance_to(stood_at) < 1.3 and (h.get("slam", false) or h.get("speed", 0.0) > 3.0))
	print("   beacon ", stood_at, " there ", is_instance_valid(post), " ", bumps.map(func(h): return [h.get("slam", false), h.get("broken", false), snappedf(h.get("speed", 0.0), 0.01), snappedf(h.J, 0.1), (h.at as Vector3).snappedf(0.01)]))
	t.check(bumps.any(func(h): return h.get("slam", false) or h.get("broken", false)), "he goes through the table into the stone behind it, and comes back off it or breaks it")
	await Kit.close(self, m)


## Straight at the table from its own front, off its middle to either side too: the way there is clear of the screen.
func test_the_way_to_a_beacons_table_is_clear() -> void:
	for aside: float in [-0.3, 0.0, 0.3]:
		var m := await _room({"arena": "lake", "players": 4})
		var tea := _near(m, "party_tea", Vector3(5, 0, 4.4))
		var front := tea.global_basis.z
		var stand := tea.position + front * 2.43 + tea.global_basis.x * aside
		# (A standing man's trunk is a good way off the point he was put on: it is the trunk that flies.)
		m.wizard(1).f.teleport(stand)
		await Kit.steps(self, 32)
		stand -= (m.wizard(1).f.torso.global_position - stand).slide(Vector3.UP)
		var row := await _throw(m, tea, stand, atan2(-front.x, -front.z), front)
		# (Past the beacon he may come as far as the ice cutters' bench: that is a second blow, and a good one.)
		t.check(row.flight_hits.size() >= 1 and row.flight_hits[0].broken, "%.1f m aside: through the table: %s" % [aside, row.flight_hits.map(func(h): return [h.J, h.broken])])
		t.check(not m.court.knock.hits.any(func(h): return h.get("slam", false) and is_instance_valid(h.what) and "Screen" in String(h.what.name)), "and not into the screen")
		await Kit.close(self, m)


## The ice cutters' things stand where people are, and the lake's own thing has its four metres (at 0, 3.2 in a duel for two).
func test_out_on_the_ice_and_clear_of_its_middle() -> void:
	for n: int in [2, 3, 4, 8]:
		var o := OPTS.duplicate()
		o.merge(_options("lake", n), true)
		var m := Kit.start(self, o)
		await Kit.wait_phase(self, m, "bow", 600)
		var mine := _all(m).filter(func(b: Breakable) -> bool: return b.model in ["party_sled", "party_bench"])
		t.eq(mine.size(), {2: 3, 3: 6, 4: 8, 8: 8}[n], "lake for %d: the sleds and benches" % n)
		var free := INF
		var out := 0.0
		for b: Breakable in mine:
			for c: Vector3 in [Vector3(-0.8, 0, -0.42), Vector3(0.8, 0, -0.42), Vector3(-0.8, 0, 0.42), Vector3(0.8, 0, 0.42), Vector3(0, 0, 0.42), Vector3(0, 0, -0.42)]:
				var at := b.to_global(c)
				free = minf(free, at.length())
				if n == 2:
					free = minf(free, at.distance_to(Vector3(0, 0, 3.2)))
			out = maxf(out, b.position.length() / m.court.spawns[0].position.length())
		print("   lake for ", n, ": ", mine.map(func(b: Breakable) -> Array: return [b.model, b.position.snappedf(0.01)]), " nearest ", snappedf(free, 0.01))
		t.check(free > 3.9, "lake for %d: %.2f m round the middle stay free" % [n, free])
		t.check(out < 1.15, "and none of it lies behind the seats")
		await Kit.close(self, m)
	# The public casual queue's lake is the old one, for the server and for its guests.
	for o: Dictionary in [{"dedicated": true}, {"replica": true, "local_slot": 1}]:
		o.merge({"mode": "net", "foe": "dummy", "public": true, "arena": "lake"})
		var m := Kit.start(self, OPTS.merged(o, true))
		await Kit.wait_phase(self, m, "bow", 600)
		var kinds := _all(m).map(func(b: Breakable) -> String: return b.model)
		t.check(kinds.size() > 0 and not "party_sled" in kinds and not "party_bench" in kinds, "the public queue's ice stays bare: " + str(kinds))
		await Kit.close(self, m)


func test_through_the_sled_and_the_bench() -> void:
	var m := await _room({"arena": "lake"})
	await _through(m, "party_sled", Vector3(0.1, 0, -2.3), "saw", "snowman")
	await Kit.close(self, m)
	m = await _room({"arena": "lake"})
	await _through(m, "party_bench", Vector3(5.1, 0, 0.7), "kettle", "cup")
	await Kit.close(self, m)


func test_through_the_stall_and_the_casket() -> void:
	var m := await _room({"arena": "bell_market"})
	await _through(m, "party_stall", Vector3(6.5, 0, 1.3), "melon0", "pumpkin")
	await Kit.close(self, m)
	m = await _room({"arena": "graveyard"})
	await _through(m, "party_casket", Vector3(6.2, 0, 1.4), "", "skull")
	await Kit.close(self, m)


func test_through_the_still_and_the_potting_bench() -> void:
	var m := await _room({"arena": "alchemy_lab"})
	await _through(m, "party_still", Vector3(6.4, 0, -1.6), "retort", "flask0")
	await Kit.close(self, m)
	m = await _room({"arena": "greenhouse"})
	await _through(m, "party_pots", Vector3(6.4, 0, 1.6), "can", "sprout")
	await Kit.close(self, m)


func test_through_the_librarys_own() -> void:
	var m := await _room({"arena": "library", "players": 4})
	await _through(m, "party_tea", Vector3(7.8, 0, 3.8), "", "")   # (the shelves there may well keep the pot, or the cup)
	await Kit.close(self, m)


func test_ice_gone_from_under_it() -> void:
	var m := await _room({"arena": "lake", "players": 4})
	var b := _near(m, "party_catch", Vector3(10.4, 0, 1.95))
	var ice: Variant = m.court.get_node("LakeIce")
	t.check(ice.melt(ice.cell_at(b.position + Vector3(3.0, 0, 0))) and not b.broken, "a hole beside it is nothing to it")
	t.check(ice.melt(ice.cell_at(b.position)), "thawed under its feet")
	await Kit.steps(self, 4)
	t.check(not is_instance_valid(b) or b.broken, "it goes")
	await Kit.close(self, m)


func test_a_group_room_is_laid_again() -> void:
	var m := await _room({"arena": "lake", "players": 4, "between_s": 0.1})
	var before := _all(m).map(func(b): return [b.model, b.position])
	var stamp := Arenas.layout(m.court)
	var seed_ := m.court.build_seed
	for b: Breakable in _all(m).slice(0, 5):
		b.struck(b.to_global(Vector3(0, 0.9, 0.42)), 90.0, -b.global_basis.z)
	await Kit.steps(self, 30)
	t.check(_all(m).filter(func(b): return not b.broken).size() == before.size() - 5, "five of them in pieces")
	for s in [1, 2, 3]:
		Kit.both_hands_off(m.wizard(s).f)
		await Kit.steps(self, 10)
	t.check(await Kit.wait_phase(self, m, "over", 60), "round over")
	t.check(await Kit.wait_round(self, m, 2), "next round")
	t.eq(_all(m).map(func(b): return [b.model, b.position]), before, "every piece in its place")
	t.check(_all(m).all(func(b): return not b.broken and b.hp == b.hp_max), "and whole")
	m.court.build_seed = seed_   # (each round has its own; all the rest of the fingerprint must be the same)
	t.eq(Arenas.layout(m.court), stamp, "the room's fingerprint is the first round's")
	await Kit.close(self, m)
