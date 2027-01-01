extends "res://tests/duel_a_kit.gd"
## The old cactus (scripts/ordan/maps/things/cactus.gd): nobody is left standing in what fell off it, whether the round ends just
## before its top is down or goes on, in a full room of six that stands all round it; and nobody is down longer than the limit,
## by a clock of this suite's own. FULL=n, FULL_SEED=, ENDS=n: how many. Single throws and landings: test_thing_cactus_many.gd.
const Kit := preload("res://tests/duel_c_kit.gd")
const Bells := preload("res://tests/bell_throw_kit.gd")
const One := preload("res://tests/test_thing_cactus.gd")
const Cactus := preload("res://scripts/ordan/maps/things/cactus.gd")
const Thing := preload("res://scripts/ordan/maps/map_thing.gd")


static func hurt(f: Fighter) -> String:
	if not f.alive:
		return "dead"
	for q: VoxelPart in f.parts:
		if not is_instance_valid(q) or q.severed:
			return "a limb off"
	return "" if f.cord_legs >= 0.99 and f.can_stand() else "legs %.2f %s" % [f.cord_legs, f.can_stand()]


## The middle of one of his parts in a round where it is drawn, solid or not ("": none). `MapThings._inside` asks only what is solid.
static func in_round(b: Cactus, f: Fighter) -> String:
	var age: float = b.board.age_of(b)
	for i in 5:
		if b.burnt() or age < Cactus.num("land_s") + 0.5 or (i == 0 and age < Cactus.num("plop_s") + 0.9):
			continue
		var r: Array = Cactus.ROUNDS[i]
		var c: Transform3D = b.global_transform * b.piece(i, age) * Transform3D(Basis.IDENTITY, Vector3(0, (r[0] + r[1]) * 0.5, 0))
		for q: VoxelPart in f.parts:
			if is_instance_valid(q) and not q.severed:
				var l := c.affine_inverse() * q.global_position
				if absf(l.y) < (r[1] - r[0]) * 0.5 and Vector2(l.x, l.z).length() < 0.36:
					return "%s in round %d, %.2f from its axis" % [q.part_name, i, Vector2(l.x, l.z).length()]
	return ""


## The bell rings in the last moment before the top is down, people under it: it comes down, and nobody stands in a round of it after.
func test_the_bell_rings_just_before_it_is_down() -> void:
	var n := int(OS.get_environment("ENDS")) if OS.get_environment("ENDS") != "" else 8
	var rng := RandomNumberGenerator.new()
	rng.seed = 23
	var bad := []
	for i in n:
		var land: float = Cactus.num("land_s")
		var at := land - 0.38 + 0.37 * (i + 0.5) / n
		var m := One.room(self, {"players": 4, "between_s": 5.0, "seed": 60 + i}.merged({"max_rounds": 1} if i % 2 == 0 else {}, true))
		await One.hurl(self, m, 1, 0, TAU * rng.randf(), 2.2, 6.5, 1.6, 0.2)
		var b := One.cactus(m)
		if not t.check(b.state == Cactus.ACTIVE, "off"):
			await Kit.close(self, m)
			continue
		for s: int in [2, 3]:
			m.wizard(s).f.teleport(b.position + b.way() * (rng.randf_range(0.9, 1.6) + 0.9 * (s - 2)) + b.way().cross(Vector3.UP) * rng.randf_range(-0.5, 0.5), true)
		await One.until(self, m, at)
		m.court.rules.time_up()
		var since := {}
		while m.court.things.age_of(b) < land + 2.6 and m.phase in ["fight", "over", "match_over"]:
			await Kit.steps(self, 1)
			for w: Wizard in m.court.wizards:
				since[w.slot] = since.get(w.slot, 0) + 1 if in_round(b, w.f) != "" else 0
		for w: Wizard in m.court.wizards:
			if since[w.slot] > 0 or w.f.state != "stand":
				bad.append("end at %.2f s: slot %d %s, %s (%.1f s)" % [at, w.slot, w.f.state, in_round(b, w.f), since[w.slot] / 120.0])
		await Kit.close(self, m)
	print("   %s" % "\n   ".join(bad))
	t.check(bad.is_empty(), "%d of %d: nobody stands in a round of it: %s" % [bad.size(), n, bad.slice(0, 3)])


## Six in the room, one right behind it, one at the thrower's side, the rest anywhere near; every fifth throw is a hard one. Each
## man's time is taken from outside (who is down again within a quarter of a second has lost control once, not twice).
func test_a_full_room_around_it() -> void:
	var n := int(OS.get_environment("FULL")) if OS.get_environment("FULL") != "" else 5
	var seats := 6
	var rng := RandomNumberGenerator.new()
	rng.seed = int(OS.get_environment("FULL_SEED")) if OS.get_environment("FULL_SEED") != "" else 5016
	var all := []
	var bad := []
	Fighter.trace_falls = true
	for i in n:
		var m := One.room(self, {"players": seats, "open_arena": true, "seed": 100 + i})
		var b := One.cactus(m)
		var who := rng.randi() % seats
		var by := (who + 1 + rng.randi() % (seats - 1)) % seats
		var turn := TAU * rng.randf()
		var out := Vector3(sin(turn), 0, cos(turn))
		var side := out.cross(Vector3.UP)
		var far := rng.randf_range(1.4, 3.6)
		var mps := rng.randf_range(3.5, 9.0) if i % 5 != 4 else rng.randf_range(9.0, 12.5)
		var behind := rng.randf_range(1.1, 3.5)
		var aside := rng.randf_range(-0.9, 0.9)
		var miss := rng.randf_range(-0.3, 0.3)
		var spots := {who: b.position + out * far + side * miss, by: b.position + out * (far + behind) + side * aside}
		var k := 0
		for s in seats:
			if spots.has(s):
				continue
			k += 1
			var at := Vector3.ZERO
			for attempt in 60:
				if k == 1 and attempt < 20:
					at = b.position - out * rng.randf_range(0.95, 2.8) + side * rng.randf_range(-0.6, 0.6)
				elif k == 2 and attempt < 20:
					at = (spots[by] as Vector3) + out * rng.randf_range(-0.2, 1.0) + side * rng.randf_range(-0.9, 0.9)
				else:
					var a := TAU * rng.randf()
					at = b.position + Vector3(sin(a), 0, cos(a)) * rng.randf_range(0.95, 5.0)
				var d := at - b.position
				if d.dot(out) > 0.0 and d.dot(out) < far + 0.5 and absf(d.dot(side) - miss) < 0.7:
					continue
				if spots.values().all(func(p: Vector3) -> bool: return p.distance_to(at) > 0.75) and _free(m, at):
					break
			spots[s] = at
		for s: int in spots:
			m.wizard(s).f.teleport(spots[s], true)
			m.cams[s].yaw = Bells.yaw_to(spots[s], b.position) if s in [who, by] else TAU * rng.randf()
		if i % 3 == 1:
			m.cams[who].yaw += PI * rng.randf()
		await Kit.steps(self, 40)
		for s in seats:
			m.protected_until[s] = 0.0
			m.wizard(s).f.untouchable = false
		Knockback._throw(m.court.knock, m.wizard(who).f, -out * mps + Vector3.UP * 1.2, {"P": 0.0, "dv": mps, "tier": Knockback.DOWN, "dir": -out,
			"at": m.wizard(who).f.torso.global_position, "blast": false, "tk": true, "school": "telekinesis", "thrower": by})
		for tick in 170:
			if b.state == Cactus.ACTIVE:
				break
			await Kit.steps(self, 1)
		if b.state != Cactus.ACTIVE:
			print("   #%d missed it" % i)
			await Kit.close(self, m)
			continue
		var was := {}      # slot -> [down since, up since, longest, from]
		for tick in 120 * 8:
			await Kit.steps(self, 1)
			for w: Wizard in m.court.wizards:
				var row: Array = was.get(w.slot, [-1, -1000, 0, 0])
				was[w.slot] = row
				if w.f.state == "stand":
					if row[0] >= 0 and row[1] < row[0]:
						row[1] = tick
				else:
					if row[0] < 0 or row[1] >= row[0] and tick - int(row[1]) >= 30:
						row[0] = tick
					elif row[1] >= row[0]:
						row[1] = -1000
						print("   #%d slot %d is down again at %.2f s, %.2f s after he stood: %s, lost %s, %s from it, %s" % [i, w.slot, tick / 120.0, w.f.time - w.f.stood_at, w.f.torso.global_basis.y, m.court.things.lost.has(w.f.get_instance_id()),
							(w.f.torso.global_position - b.position).snapped(Vector3.ONE * 0.01), w.f.fall_stack.slice(1, 4).map(func(x: Dictionary) -> String: return "%s:%d" % [x.function, x.line])])
					if tick - int(row[0]) > int(row[2]):
						row[2] = tick - int(row[0])
						row[3] = row[0]
			if tick > 120 * 6.5 and m.court.wizards.all(func(w: Wizard) -> bool: return w.f.state == "stand"):
				break
		for w: Wizard in m.court.wizards:
			var s := float(was[w.slot][2]) / 120.0
			if s > 0.0:
				all.append(s)
			if s > 3.41 or w.f.state != "stand":
				bad.append("#%d (%.1f m/s) slot %d %s, %.2f s from %.2f s after the touch" % [i, mps, w.slot, w.f.state, s, was[w.slot][3] / 120.0])
			for what: String in [hurt(w.f), in_round(b, w.f)]:
				if what != "":
					bad.append("#%d slot %d: %s" % [i, w.slot, what])
			for shell in b.shells.size():
				if m.court.things._inside(w.f, b.shells[shell]):
					bad.append("#%d slot %d inside solid %d" % [i, w.slot, shell])
		await Kit.close(self, m)
	Fighter.trace_falls = false
	all.sort()
	print("   %d times somebody was down: %.2f / %.2f / %.2f s" % [all.size(), all[0], all[all.size() / 2], all[-1]])
	print("   %s" % "\n   ".join(bad))
	t.check(bad.is_empty(), "%d throws: all up in time, whole, and in no round of it: %s" % [n, bad.slice(0, 4)])


func _free(m: DuelMatch, at: Vector3) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = Thing.box(Vector3(0.6, 1.4, 0.6))
	q.transform = Transform3D(Basis.IDENTITY, at + Vector3.UP * 0.95)
	q.collision_mask = VoxelPart.LAYER_WORLD
	return m.court.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()
