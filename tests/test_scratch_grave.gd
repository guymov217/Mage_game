extends "res://tests/duel_a_kit.gd"
## Scratch: measurements; deleted before the commit.
const Kit := preload("res://tests/duel_c_kit.gd")
const Bells := preload("res://tests/bell_throw_kit.gd")
const Things := preload("res://scripts/ordan/maps/map_things.gd")
const Goods := preload("res://scripts/ordan/maps/things/grave_goods.gd")
const Art := preload("res://scripts/ordan/maps/things/grave_art.gd")

func _room(more := {}, inside := []) -> DuelMatch:
	Things.trial = []
	Goods.force = inside
	var o := {"mode": "net", "arena": "graveyard", "party": true, "players": 2, "round_s": 90.0, "final_test_at_s": 89.0, "dedicated": true, "local_slot": 1}
	o.merge(more, true)
	var m := Kit.start(self, o)
	m._fight()
	var pulses := m.court.get_node_or_null("PartyRules")
	if pulses != null:
		pulses.set_physics_process(false)
	return m

static func _open(b: Node3D) -> Vector3:
	var n: Vector3 = b.global_basis.z.slide(Vector3.UP).normalized()
	return n if n.dot(-b.global_position) >= 0.0 else -n

func _env(k: String, d: int) -> int:
	return int(OS.get_environment(k)) if OS.get_environment(k) != "" else d

func _name(a: Node3D, o: Object) -> String:
	var i: int = a.shells.find(o)
	if i >= 0: return "shell%d" % i
	if o is Breakable.Piece: return "rubble"
	if o is VoxelPart: return "body"
	return "floor/" + String(o.name).left(12)

func test_struck() -> void:
	if OS.get_environment("WHICH") != "test_struck": return
	var spans := []
	for i in range(_env("FROM", 0), _env("TO", 10)):
		var sd := 12000 + 7 * i
		var rng := RandomNumberGenerator.new()
		rng.seed = sd
		var m := _room({"players": 3, "seed": sd}, [i % 3])
		var a: Node3D = m.court.things.things[0]
		var far := rng.randf_range(2.9, 4.3)
		var side := rng.randf_range(-0.6, 0.6)
		var o := _open(a).rotated(Vector3.UP, rng.randf_range(-0.9, 0.9))
		var aside := o.cross(Vector3.UP)
		var v := i % 3
		var f := m.wizard(v).f
		for s in 3:
			if s != v: m.wizard(s).f.teleport(a.global_position + o * 9.5 + aside * (2.0 * s - 2.0), true)
		f.teleport(a.global_position + o * far + aside * side, true)
		await Kit.steps(self, 40)
		a.shells[0].struck(a.global_position + o * 1.1 + Vector3.UP * 0.8, 90.0, -o)
		await _watch(m, a, [f], "struck seed %d far %.2f side %.2f" % [sd, far, side], spans)
		await Kit.close(self, m)
	_sum(spans)

func _sum(spans: Array) -> void:
	spans.sort()
	print("SPANS n %d late %d max %s :: %s" % [spans.size(), spans.filter(func(x): return x > 3.4).size(), spans.back(), spans])
	t.check(true, "x")

func _watch(m: DuelMatch, a: Node3D, men: Array, what: String, spans: Array) -> void:
	var d: Vector3 = (a.global_basis * a.fall()).normalized()
	var aside := d.cross(Vector3.UP)
	var seen := {}
	var rise := {}
	var at := {}
	var wing := {}
	var hand := 0; var fore := 0; var most := 0; var n := 0; var near := INF; var lies := 0
	var grid := _cells()
	while m.court.things.age_of(a) < 5.8:
		await Kit.steps(self, 1)
		var age: float = m.court.things.age_of(a)
		for f: Fighter in men:
			if f.state == "rising":
				if not rise.has(f): rise[f] = age
				for q: VoxelPart in f.parts:
					var st := PhysicsServer3D.body_get_direct_state(q.get_rid())
					for c in st.get_contact_count():
						var k := _name(a, st.get_contact_collider_object(c))
						seen[k] = int(seen.get(k, 0)) + 1
			if f.state != "stand":
				for s: int in [12, 13]:
					if a.shells[s].standing() and Things._inside(f, a.shells[s]): wing[s] = int(wing.get(s, 0)) + 1
			if f.state == "down": at[f] = Vector2((f.torso.global_position - a.global_position).dot(d), (f.torso.global_position - a.global_position).dot(aside))
		if what.begins_with("throw") and age > 2.02 and age < 3.3:
			var f := m.wizard(1).f
			var inv: Transform3D = (a.global_transform * a.head_rest()).affine_inverse()
			var fo: VoxelPart = f.arm[a._hand].fore
			var inside := 0
			var tip := false
			n += 1
			for k in 11:
				var p: Vector3 = inv * (fo.global_transform * fo.ca).lerp(f.hand_world(a._hand), k / 10.0)
				near = minf(near, p.length())
				if grid.has(Vector3i((p / 0.025).floor())):
					inside += 1
					if k >= 8: tip = true
			hand += int(tip); fore += int(inside > 0); most = maxi(most, inside)
			if f.hand_world(a._hand).distance_to(a.global_transform * a.head_rest() * Vector3(0, 0, 0.27)) < 0.13: lies += 1
		if m.court.things.lost.is_empty() and age > 3.4: break
	var got: Array = m.court.things.spans.map(func(r): return [r.slot, r.by, snappedf(r.s, 0.01)])
	for r in m.court.things.spans: spans.append(snappedf(r.s, 0.01))
	if not m.court.things.lost.is_empty(): spans.append(99.0)
	var txt := "" if not what.begins_with("throw") else " HAND in %.2f s, arm %.2f s, most %d/11, least %.2f, feel %.2f, lies %.2f" % [hand / 120.0, fore / 120.0, most, near, a._feel, lies / 120.0]
	print("%s: %s | rise at %s lay %s inside %s touched %s%s%s" % [what, got, rise.values().map(func(x): return snappedf(x, 0.01)), at.values(), wing, seen, txt, "  LATE" if got.any(func(r): return r[2] > 3.4) else ""])

static var _grid := {}
static func _cells() -> Dictionary:
	if _grid.is_empty():
		var p := Art.part("head")
		for i in int(p.n):
			var at := Vector3i((p.at / 0.025).round()) + Vector3i(p.i.decode_s16(i * 6), p.i.decode_s16(i * 6 + 2), p.i.decode_s16(i * 6 + 4))
			for x in p.k[i]: for y in p.k[i]: for z in p.k[i]: _grid[at + Vector3i(x, y, z)] = true
		print("cells ", _grid.size())
	return _grid

func test_throws() -> void:
	if OS.get_environment("WHICH") != "test_throws": return
	var spans := []
	for i in range(_env("FROM", 0), _env("TO", 6)):
		var sd := 9100 + 13 * i
		var rng := RandomNumberGenerator.new()
		rng.seed = sd
		var m := _room({"seed": sd}, [i % 3])
		var a: Node3D = m.court.things.things[0]
		var turn := rng.randf_range(-PI, PI)
		var far := rng.randf_range(1.9, 3.4)
		var n := _open(a).rotated(Vector3.UP, turn)
		m.wizard(1).f.teleport(a.position + n * far, true)
		m.wizard(0).f.teleport(a.position + n * (far + 1.5) + n.cross(Vector3.UP) * rng.randf_range(-1.0, 1.0), true)
		await Kit.steps(self, 36)
		Bells.aim(m, 0, a.position, 1)
		var ok := await Bells.lift(self, m, 0, 1, 800100 + i)
		for tick in 220:
			Bells.aim(m, 0, a.position, 1)
			await Kit.steps(self, 1)
			if a.state == Things.ACTIVE: break
		if a.state != Things.ACTIVE or not a.low() or not a.by_man():
			print("throw seed %d: missed (%s)" % [sd, ok])
		else:
			await _watch(m, a, [m.wizard(0).f, m.wizard(1).f], "throw seed %d turn %.0f far %.1f" % [sd, rad_to_deg(turn), far], spans)
		await Kit.close(self, m)
	_sum(spans)
