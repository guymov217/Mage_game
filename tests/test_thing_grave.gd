extends "res://tests/duel_a_kit.gd"
## The graveyard's stone angel and its tombs (scripts/ordan/maps/things/tomb_angel.gd, grave.gd, grave_goods.gd): where they stand
## with every number of seats and where never, what is dealt into them, a man thrown through one by a real telekinetic throw, what
## he comes up with, spell and dash, the angel's fall and whom it strikes, the Ward, the key that frees, two men at once, a guest
## in the middle, the next round.

const Kit := preload("res://tests/duel_c_kit.gd")
const Bells := preload("res://tests/bell_throw_kit.gd")
const Pose := preload("res://scripts/duel/duel_pose.gd")
const Things := preload("res://scripts/ordan/maps/map_things.gd")
const Goods := preload("res://scripts/ordan/maps/things/grave_goods.gd")
const Art := preload("res://scripts/ordan/maps/things/grave_art.gd")
const Grave := preload("res://scripts/ordan/maps/things/grave.gd")
const Angel := preload("res://scripts/ordan/maps/things/tomb_angel.gd")


func _room(more := {}, inside := []) -> DuelMatch:
	Things.trial = []
	Goods.force = inside
	var guest: bool = more.get("replica", false)
	var o := {"mode": "net", "arena": "graveyard", "party": true, "players": 2, "round_s": 90.0, "final_test_at_s": 89.0, "dedicated": not guest, "local_slot": 1}
	o.merge(more, true)
	var m := Kit.start(self, o)
	m._fight()
	var pulses := m.court.get_node_or_null("PartyRules")
	if pulses != null:
		pulses.set_physics_process(false)
	return m


var _casts := 0


func _close(m: DuelMatch) -> void:
	await Kit.close(self, m)
	Goods.force = []


func _up(m: DuelMatch, n := 700) -> Array:
	for tick in n:
		if m.court.things.lost.is_empty() and tick > 2:
			break
		await Kit.steps(self, 1)
	return m.court.things.spans


## Which way out of `b` the floor is free: the middle of the court's side of its face.
static func _open(b: Node3D) -> Vector3:
	var n: Vector3 = b.global_basis.z.slide(Vector3.UP).normalized()
	return n if n.dot(-b.global_position) >= 0.0 else -n


## Seat 0 throws seat 1 at `b` from `far` metres, by the game's own bolt and grip. The steps from the grip to the touch, or -1.
func _throw(m: DuelMatch, b: Node3D, far := 2.6, turn := 0.0, aside := 1.0) -> int:
	var n := _open(b).rotated(Vector3.UP, turn)
	m.wizard(1).f.teleport(b.position + n * far, true)
	m.wizard(0).f.teleport(b.position + n * (far + 1.5) + n.cross(Vector3.UP) * aside, true)
	await Kit.steps(self, 36)
	Bells.aim(m, 0, b.position, 1)
	_casts += 1
	if not await Bells.lift(self, m, 0, 1, 800100 + _casts):
		return -1
	for tick in 220:
		Bells.aim(m, 0, b.position, 1)
		await Kit.steps(self, 1)
		if b.state == Things.ACTIVE:
			return tick
	return -1


static func _graves(m: DuelMatch) -> Array:
	return m.court.things.things.filter(func(x: Node3D) -> bool: return x is Grave)


func test_they_stand_in_social_rooms_only_whatever_the_seats() -> void:
	for seats: int in [2, 3, 4, 6, 8]:
		var m := _room({"players": seats, "open_arena": seats > 4})
		var th: Variant = m.court.things
		var angel: Angel = th.things[0]
		var graves := _graves(m)
		var near := INF
		for s in seats:
			for b: Node3D in th.things:
				near = minf(near, m.wizard(s).f.torso.global_position.slide(Vector3.UP).distance_to(b.global_position))
		var kinds: Array = th.goods.deal.values()
		var how := [Goods.EMPTY, Goods.BONES, Goods.BODY].map(func(k): return kinds.count(k))
		var gap := INF
		for b: Node3D in graves:
			gap = minf(gap, b.position.distance_to(angel.position))
		print("   %d seats: %d tombs besides the angel's, nearest seat %.2f m, nearest to the angel %.2f m, empty/bones/body %s, dead wizards %d, row %d bytes" % [
			seats, graves.size(), near, gap, how, th.goods.dead.size(), var_to_bytes(th.capture()).size()])
		t.check(graves.size() >= 2 * seats and not m.court.relics.props.any(func(p): return p.kind == "tomb"), "%d seats: every sentinel's stone is a tomb now" % seats)
		t.check(how.all(func(n): return n >= 1) and th.goods.dead.size() == how[2], "%d seats: a mix, %s" % [seats, how])
		t.check(near > 1.4 and gap > 1.9, "%d seats: nobody starts against one, none stands in the angel's" % seats)
		t.check(th.valid(th.capture()) and m.court.wizards.size() == seats, "%d seats: the row is good, the dead are no fighters" % seats)
		await _close(m)
	for more: Dictionary in [{"party": false}, {"party": false, "ranked": true}, {"players": 4, "teams": true}]:
		var m := _room(more)
		t.check(m.court.things == null and (m.court.relics == null or m.court.relics.props.any(func(p): return p.kind == "tomb")), "none with %s: the old stones stand" % [more])
		await _close(m)
	Bells.gag("grave", false)
	var m := _room()
	t.check(_graves(m).is_empty() and m.court.relics.props.any(func(p): return p.kind == "tomb"), "switched off, the old stones are back")
	await _close(m)
	Bells.gag("grave", true)


func test_the_deal_changes_with_the_round_and_is_the_same_everywhere() -> void:
	var seen := {}
	for go in 6:
		var m := _room({"seed": 40 + go / 2, "replica": go % 2 == 1})
		var row: Array = m.court.things.goods.deal.values()
		if go % 2 == 1:
			t.check(seen.has(row), "the guest's court has the same in the same tombs")
		seen[row] = true
		await _close(m)
	t.check(seen.size() >= 2, "another round, another deal: %d of 3" % seen.size())


func test_thrown_through_a_tomb_with_a_skeleton() -> void:
	var held := {}
	var up := []
	for i: int in [0, 3, 4, 5]:      # (the second and third stand too near the angel to be thrown at squarely)
		# (A whole man for each: with the harder crash one man thrown through all four bled to death at the fourth.)
		var m := _room({}, [0, 1, 1, 1, 1, 1, 1, 1, 1])
		var b: Grave = _graves(m)[i]
		var f := m.wizard(1).f
		m.court.things.spans.clear()
		var hit := await _throw(m, b)
		if not t.check(hit >= 0, "tomb %d: he hits it" % i):
			await _close(m)
			continue
		var v := Knockback.com_velocity(f)
		var set_: Dictionary = m.court.things.goods.bones.get(b, {})
		t.check(set_.size() == 9 and b.lumps.size() == 26 and not b.shells[0].standing() and b.shells[1].standing(), "it bursts, nine bones, its foot stays")
		var over := 0
		for tick in 90:
			await Kit.steps(self, 1)
			over = maxi(over, set_.values().filter(func(x): return is_instance_valid(x) and x.global_position.distance_to(f.torso.global_position) < 0.8).size())
		var most := ""
		for tick in 500:
			await Kit.steps(self, 1)
			if m.court.things.goods.kept(f) != "":
				most = m.court.things.goods.kept(f)
			if m.court.things.age_of(b) > 5.0 and not Knockback.guarded(f):
				break
		var spans: Array = m.court.things.spans.duplicate()
		held[most] = int(held.get(most, 0)) + 1
		up.append_array(spans.map(func(r): return snappedf(r.s, 0.01)))
		print("   tomb %d: hit at %.2f m/s, on through at %.2f, %d bones within reach of him, he comes up with %s, %s, blood %.0f" % [i, b.strength(), v.dot(b.way()), over, most, spans, f.blood])
		t.check(over >= 2, "bones over him")
		t.check(most in ["skull", "arm"] and m.court.things.goods.kept(f) == "" and m.wizard(1).hauled.is_empty(), "he has the %s, and lets it go" % most)
		t.check(spans.size() == 1 and float(spans[0].s) <= 3.4, "and stands within the limit, %s" % [spans])
		t.check(f_alive(m), "it does not kill him")
		await _close(m)


func f_alive(m: DuelMatch) -> bool:
	return m.wizard(1).f.alive


func test_the_dead_wizard_is_matter_and_no_fighter() -> void:
	var m := _room({}, [0, 2, 1])
	var b: Grave = _graves(m)[0]
	var w: Wizard = m.court.things.goods.dead[b]
	t.check(not w.visible and not w.f.alive and w.f.parts.size() == 10, "he waits unseen, whole")
	if not t.check(await _throw(m, b) >= 0, "he hits it"):
		await _close(m)
		return
	t.check(w.visible and w.can_process(), "the dead man comes out")
	var from := Knockback.com(w.f)
	await Kit.steps(self, 200)
	var lies := Knockback.com(w.f)
	var gap := Knockback.com(m.wizard(1).f).distance_to(lies)
	print("   he moved %.2f m, his middle is %.2f m up, %.2f m from him who came in; voxels %d" % [from.distance_to(lies), lies.y, gap, w.f.torso.alive_count])
	t.check(lies.y < 0.62 and from.distance_to(lies) > 0.4, "limp, and lies there")
	var spans := await _up(m)
	t.check(spans.size() == 1 and float(spans[0].s) <= 3.4, "the living one stands within the limit, %s" % [spans])
	t.check(m.phase == "fight" and not m.decided and not m.court.rules.over, "the round goes on")
	# Every kind of blow at him: he is struck, blown about and lifted as any dead man.
	var whole := w.f.torso.alive_count
	m.wizard(0).f.teleport(lies + Vector3(2.5, 0, 0) * Vector3(-signf(lies.x), 1, 1), true)
	m.wizard(1).f.teleport(Vector3(0, 0, -5), true)
	await Kit.steps(self, 20)
	var n := 0
	for school: String in ["earth", "ice", "fire", "telekinesis", "blades", "metal"]:
		n += 1
		SpellPhysics.bolt({"school": school, "caster": m.wizard(0).f, "from": w.f.torso.global_position + Vector3(0.9, 0.7, 0), "to": w.f.torso.global_position,
			"size": 2, "charge": 2.0, "J": 60.0, "speed": 18.0, "cast": 910000 + n})
		await Kit.steps(self, 40)
	var ev := HitEvent.new()
	ev.kind = "blunt"
	ev.school = "air"
	ev.point = w.f.torso.global_position + Vector3(0.6, 0, 0)
	ev.radius_m = 3.0
	ev.mass_kg = 10.0
	ev.velocity = Vector3.LEFT * 8.0
	ev.caster_id = 0
	if HitQueue.current != null:
		HitQueue.current.push_area(ev, w.f)
	Knockback.blast_loose(ev)
	await Kit.steps(self, 60)
	print("   voxels of his trunk %d, then %d; blown %.2f m on" % [whole, w.f.torso.alive_count, Knockback.com(w.f).distance_to(lies)])
	# The dead man about: the living are taken and thrown as before.
	var other: Grave = _graves(m)[3]
	while Knockback.guarded(m.wizard(1).f):
		await Kit.steps(self, 1)
	t.check(await _throw(m, other) >= 0, "and the next throw takes the living one")
	t.check(w.f.torso.alive_count < whole and m.phase == "fight", "voxels out of him where he is struck, and it counts for nobody")
	await _close(m)


func test_spell_and_dash_at_a_tomb() -> void:
	var m := _room({}, [0, 1, 0, 1])
	var g := _graves(m)
	var b: Grave = g[0]
	var at := b.global_position + Vector3.UP * 1.1 + _open(b) * 0.33
	b.shells[0].struck(at, 26.0, -_open(b))
	t.check(b.state == Things.LOOSE and b.shells[0].standing(), "a stray bolt cracks it")
	await Kit.steps(self, 60)
	b.shells[0].struck(at, 26.0, -_open(b))
	t.check(b.state == Things.ACTIVE and m.court.things.goods.bones.has(b) and m.court.things.lost.is_empty(), "a second opens it, with nobody in it")
	var c: Grave = g[1]
	c.shells[0].struck(c.global_position + Vector3.UP + _open(c) * 0.33, 90.0, -_open(c))
	t.check(c.state == Things.ACTIVE and not m.court.things.goods.bones.has(c), "a strong one at once; that one is empty")
	var e: Grave = g[2]
	var w := m.wizard(1)
	m.wizard(0).f.teleport(Vector3(0, 0, -5), true)
	w.f.teleport(e.position + _open(e) * 1.9, true)
	await Kit.steps(self, 240)
	m.court.things.spans.clear()
	DuelDodge.of(w).dodge(-_open(e))
	await Kit.steps(self, 40)
	t.check(e.state == Things.ACTIVE and e.seat == 1, "a clumsy dash goes through it")
	var spans := await _up(m)
	print("   dashed into it: ", spans)
	t.check(spans.size() == 1 and float(spans[0].s) <= 3.4, "and he is up in time")
	# A bone struck hard is two bones.
	var leg: Node3D = m.court.things.goods._bone("thighl", Transform3D(Basis.IDENTITY, Vector3(0, 3.0, 0)), Vector3.ZERO, Vector3.ZERO)
	await Kit.steps(self, 30)
	var before := Breakable.pieces.size()
	leg.apply_central_impulse(Vector3(9.0, 0, 0) * leg.mass)
	await Kit.steps(self, 3)
	t.check(Breakable.pieces.size() > before and leg.lumps.size() == 1, "a hard knock snaps it")
	await _close(m)


func test_into_the_angels_tomb_weak_and_hard() -> void:
	for far: float in [1.9, 3.4]:
		var m := _room({}, [1])
		var a: Angel = m.court.things.things[0]
		var f := m.wizard(1).f
		var thrower := m.wizard(0).f
		if not t.check(await _throw(m, a, far) >= 0, "from %.1f m he hits it" % far):
			await _close(m)
			continue
		t.check(a.low() and a.by_man() and m.court.things.held(f), "he goes in by its side")
		t.check((a.global_basis * a.fall()).dot((thrower.torso.global_position - a.global_position).slide(Vector3.UP).normalized()) > 0.75, "and it leans to him who threw")
		thrower.teleport(a.global_position + (a.global_basis * a.fall()) * 9.0, true)     # (he stepped aside)
		var deep := INF
		while m.court.things.age_of(a) < 1.6:
			await Kit.steps(self, 1)
			deep = minf(deep, (Knockback.com(f) - a.global_position).slide(Vector3.UP).length())
		var in_after := (Knockback.com(f) - a.global_position)
		t.check(in_after.slide(Vector3.UP).length() < 0.95 and in_after.y < 0.95, "he is inside, %.2f m from its middle, %.2f up" % [in_after.slide(Vector3.UP).length(), in_after.y])
		t.check(await _on_the_stone(m, a, f, "from %.1f m" % far), "his forearm lies on the stone head, not in it")
		var spans := await _up(m)
		print("   from %.1f m at %.2f m/s: deepest %.2f m, his hand came within %.2f m of the stone face, stands after %s" % [far, a.strength(), deep, a._feel, spans])
		t.check(int(a.get_meta(&"opened", 0)) == 1, "it is opened once")
		t.check(_gap < 0.2, "a hand finds the stone face: %.2f m" % _gap)     # (one throw: about one in six comes to 0.1 to 0.17; how many do is asked of nine below)
		t.check(spans.size() == 1 and float(spans[0].s) <= 3.4, "on his feet within the limit, %s" % [spans])
		while a.state == Things.ACTIVE:
			await Kit.steps(self, 1)
		t.check(a.shells[12].standing() and a.shells[13].standing() and not a.shells[4 + (a.hole() + 1) % 8].standing() and not a.shells[0].standing() and not a.shells[1].standing(), "its trunk and a wing lie and stand as cover")
		# He walks out by himself.
		var ci: CasterInput = m.inputs[1]
		var o: Vector3 = a.global_basis * a.out()
		var gone := false
		for back: float in [-1.0, 1.0]:
			for tick in 260:
				var way := o * back
				ci.move_axis = Vector2(way.dot(ci.cam.flat_right()), way.dot(ci.cam.flat_forward()))
				await Kit.steps(self, 1)
				gone = (f.torso.global_position - a.global_position).slide(Vector3.UP).length() > 1.6
				if gone:
					break
			if gone:
				break
		ci.move_axis = Vector2.ZERO
		t.check(gone, "and walks out of it")
		await _close(m)


## Every cell of the stone head, in its own frame (as drawn: art/voxel/grave_things.json) -> how many layers deep it lies, from 1,
## the outermost.
static var _layers := {}


static func _head_cells() -> Dictionary:
	if not _layers.is_empty():
		return _layers
	var p := Art.part("head")
	var left := {}
	for i in int(p.n):
		var at := Vector3i((p.at / float(p.s)).round()) + Vector3i(p.i.decode_s16(i * 6), p.i.decode_s16(i * 6 + 2), p.i.decode_s16(i * 6 + 4))
		for x in p.k[i]:
			for y in p.k[i]:
				for z in p.k[i]:
					left[at + Vector3i(x, y, z)] = true
	var n := 0
	while not left.is_empty():
		n += 1
		var rim := left.keys().filter(func(c: Vector3i) -> bool:
			return [Vector3i.UP, Vector3i.DOWN, Vector3i.LEFT, Vector3i.RIGHT, Vector3i.FORWARD, Vector3i.BACK].any(func(d: Vector3i) -> bool: return not left.has(c + d)))
		for c: Vector3i in rim:
			_layers[c] = n
			left.erase(c)
	return _layers


## How many layers deep the living voxels of a part lie in the stone head (`inv`: from the world into the head's frame).
static func _flesh_in(inv: Transform3D, q: VoxelPart) -> int:
	if not is_instance_valid(q) or q.severed or q.missing:
		return 0
	var x := inv * q.global_transform
	if x.origin.length() > 0.95:
		return 0
	var full := _head_cells()
	var s: float = Art.part("head").s
	var most := 0
	for i in range(0, q.alive.size(), 2):
		if q.alive[i] != 0:
			most = maxi(most, full.get(Vector3i((x * q.local_of(i) / s).floor()), 0))
	return most


## Till the thing is over: how deep the line from his elbow to the middle of his hand goes into the stone head where it just is, and
## how long; how deep and how long the flesh of every part of him does; `_gap`: how near the middle of his hand came to that stone.
var _gap := INF
var _flesh := {}      # part -> [layers at the deepest, s deeper than one layer, s deeper than two]


func _on_the_stone(m: DuelMatch, a: Angel, f: Fighter, what: String) -> bool:
	var full := _head_cells()
	var s: float = Art.part("head").s
	var deepest := 0.0
	var inside := 0
	var when := []
	var lies := 0
	var n := 0
	_gap = INF
	_flesh = {}
	while m.court.things.age_of(a) < a.play_s() - 0.05:
		await Kit.steps(self, 1)
		var age: float = m.court.things.age_of(a)
		if age < a.land_s() + a.num("roll_s"):
			continue
		var inv: Transform3D = (a.global_transform * a.head_at(age)).affine_inverse()
		n += 1
		if n % 4 == 1:
			for q: VoxelPart in f.parts:
				if not is_instance_valid(q):
					continue
				var l := _flesh_in(inv, q)
				if l > 0:
					var row: Array = _flesh.get_or_add(String(q.part_name), [0, 0.0, 0.0])
					row[0] = maxi(row[0], l)
					row[1] += 4 / 120.0 * int(l > 1)
					row[2] += 4 / 120.0 * int(l > 2)
		var fore: VoxelPart = f.arm[a._hand].fore
		var deep := 0.0
		for k in 11:
			var c := Vector3i((inv * (fore.global_transform * fore.ca).lerp(f.hand_world(a._hand), k / 10.0) / s).floor())
			if not full.has(c):
				continue
			var out := 9.0
			for x in range(-5, 6):
				for y in range(-5, 6):
					for z in range(-5, 6):
						if not full.has(c + Vector3i(x, y, z)):
							out = minf(out, Vector3(x, y, z).length())
			deep = maxf(deep, out * s)
		deepest = maxf(deepest, deep)
		if deep > 0.0:
			inside += 1
			when.append(snappedf(age, 0.01))
		var hand: Vector3 = inv * f.hand_world(a._hand)
		if hand.length() < 0.6 and age < 3.3:
			for c: Vector3i in full:
				if full[c] == 1:
					_gap = minf(_gap, hand.distance_to((Vector3(c) + Vector3.ONE * 0.5) * s))
		lies += int(f.hand_world(a._hand).distance_to(a.nose()) < 0.14)
	print("   %s: forearm and hand %.3f m deep in the stone at most, %.2f s in all %s; on the nose for %.2f s, its middle %.2f m from it at the nearest and %.2f m from the stone" % [what, deepest, inside / 120.0, when.slice(0, 1) + when.slice(-1), lies / 120.0, a._feel, _gap])
	print("      his flesh in the stone [layers, s over 1, s over 2]: %s" % [str(_flesh)])
	# (He is before the stone, not in it: no part of him is deeper than two layers, 5 cm, for longer than a tenth of a second.)
	t.check(_flesh.values().all(func(r: Array) -> bool: return r[2] <= 0.1), "%s: no part of his body in the stone head, %s" % [what, _flesh])
	return deepest <= 0.05 and inside <= 26      # (the lead, 1 Jan 2027: 26 steps, not 24, for one throw that grazes the outermost 2.5 cm; the depth stays)


func test_the_hand_lies_on_the_stone_from_every_side() -> void:
	var gaps := []
	# (Directions in which his arm once went in, and, from 61003, his own head.)
	for sd: int in [9100, 9126, 9139, 9165, 9243, 9373, 61003, 61114, 61595]:
		var rng := RandomNumberGenerator.new()
		rng.seed = sd
		var m := _room({"seed": sd}, [(sd - 9100) / 13 % 3 if sd < 60000 else rng.randi() % 3])
		var a: Angel = m.court.things.things[0]
		var turn := rng.randf_range(-PI, PI)
		var far := rng.randf_range(1.9, 3.4)
		if t.check(await _throw(m, a, far, turn, rng.randf_range(-1.0, 1.0)) >= 0 and a.low() and a.by_man(), "%d: he goes in" % sd):
			t.check(await _on_the_stone(m, a, m.wizard(1).f, "seed %d, %4.0f degrees" % [sd, rad_to_deg(turn)]), "%d: on the stone head, never in it" % sd)
			gaps.append(snappedf(_gap, 0.01))
			var spans := await _up(m)
			t.check(spans.all(func(r): return float(r.s) <= 3.4) and m.court.things.lost.is_empty(), "%d: both on their feet in time, %s" % [sd, spans])
		await _close(m)
	# (Over 32 throws after the join of 1 January 2027: 28 within 0.1 m, the farthest 0.15 m, with the body alive in the air and without.)
	t.check(gaps.filter(func(x): return x < 0.1).size() >= 7 and gaps.max() < 0.2, "his hand finds the stone head, %s m" % [gaps])


## Wherever he stood under it: between the trunk and the rubble of its tomb, under the wing that stays, before its head.
func test_whom_it_strikes_is_up_in_time_wherever_he_stood() -> void:
	var all := []
	for sd: int in [12000, 12035, 12210, 12217]:      # (places of men who were late once)
		var m := _room({"players": 3, "seed": sd}, [(sd - 12000) / 7 % 3])
		var a: Angel = m.court.things.things[0]
		var rng := RandomNumberGenerator.new()
		rng.seed = sd
		var far := rng.randf_range(2.9, 4.3)
		var side := rng.randf_range(-0.6, 0.6)
		var o := _open(a).rotated(Vector3.UP, rng.randf_range(-0.9, 0.9))
		var aside := o.cross(Vector3.UP)
		# One where he stood then, one across the trunk from him, one behind, out of it.
		m.wizard(0).f.teleport(a.global_position + o * far + aside * side, true)
		m.wizard(1).f.teleport(a.global_position + o * (7.2 - far) - aside * (signf(side) * 0.55), true)
		m.wizard(2).f.teleport(a.global_position + o * 9.5, true)
		await Kit.steps(self, 40)
		a.shells[0].struck(a.global_position + o * 1.1 + Vector3.UP * 0.8, 90.0, -o)
		while m.court.things.age_of(a) < a.land_s() + 0.1:
			await Kit.steps(self, 1)
		var spans := await _up(m)
		all.append_array(spans.map(func(r): return snappedf(r.s, 0.01)))
		print("   seed %d, %.2f m out, %.2f aside: %s" % [sd, far, side, spans])
		t.check(m.court.things.lost.is_empty() and spans.size() >= 1, "%d: struck, and up again" % sd)
		await Kit.steps(self, 660)      # (it is let through him till he walks out of it, seven seconds at the most)
		t.check(m.wizard(0).f.state == "stand" and m.wizard(1).f.state == "stand", "%d: and both stay on their feet" % sd)
		t.check(Breakable.pieces.all(func(b): return not is_instance_valid(b) or not b is RigidBody3D or b.collision_mask & VoxelPart.LAYER_BODY != 0), "%d: all the rubble is solid to men again" % sd)
		await _close(m)
	t.check(all.size() >= 5 and all.max() <= 3.4, "%d men, the last up after %.2f s" % [all.size(), all.max()])


func test_a_tomb_opened_again_holds_the_same_for_a_guest_who_came_later() -> void:
	var set_: Dictionary = Tuning.value("party.things")
	var plain: float = set_.rearm_s
	set_.rearm_s = 7.0
	for kind: int in [Goods.BODY, Goods.BONES, Goods.EMPTY]:
		var more := {"players": 6, "open_arena": true, "round_s": 480.0, "seed": 777}
		var inside: Array = range(20).map(func(_i): return kind)
		var m := _room(more, inside)
		var b: Grave = _graves(m)[0]
		for s in 6:      # (nobody where it is to stand again)
			m.wizard(s).f.teleport(Vector3(s - 2.5, 0, 0), true)
		var host := []
		for go in 2:
			b.shells[0].struck(b.global_position + Vector3.UP, 90.0, _open(b) * -1.0)
			t.check(b.state == Things.ACTIVE, "opened, time %d" % (go + 1))
			await Kit.steps(self, 10)
			host.append(m.court.things.goods.inside(b))
			if go == 1:
				break
			# (What fell out of it is cleared away; then it stands again by its own clock.)
			for tick in 3000:
				await Kit.steps(self, 1)
				if tick % 60 == 0:
					for p: Variant in Breakable.pieces.duplicate():
						if is_instance_valid(p):
							p.queue_free()
					var w: Variant = m.court.things.goods.dead.get(b)
					if is_instance_valid(w):
						w.f.teleport(Vector3(0, 0, 3), true)
				if b.state == Things.READY:
					break
			t.check(b.state == Things.READY, "it stands again")
		var sent := Pose.new().capture(m)
		more["replica"] = true
		var g := _room(more, inside)
		var pose := Pose.new()
		pose.freeze(g, 1)
		await Kit.steps(self, 3)
		t.check(pose.apply(g, bytes_to_var(var_to_bytes(sent))), "a guest comes only now")
		await Kit.steps(self, 5)
		var gb: Grave = _graves(g)[0]
		var old: Variant = g.court.things.goods.dead.get(gb)
		print("   dealt %d: the host saw %s, the guest sees %d, bones %s, the old wizard %s" % [kind, host, g.court.things.goods.inside(gb), g.court.things.goods.bones.has(gb), is_instance_valid(old) and old.visible])
		t.check(host[0] == kind and host[1] != Goods.BODY and host[1] != kind, "used: %s" % [host])
		t.check(gb.state == Things.ACTIVE and g.court.things.goods.inside(gb) == host[1] and g.court.things.goods.bones.has(gb) == (host[1] == Goods.BONES), "the guest sees what the host sees")
		t.check(not is_instance_valid(old) or not old.visible, "and no dead man who came out long ago")
		await _close(g)
		await _close(m)
	set_.rearm_s = plain


func test_the_angel_strikes_who_stays_under_it() -> void:
	for how: String in ["stays", "ward", "aside"]:
		var m := _room({"players": 3}, [0])
		var a: Angel = m.court.things.things[0]
		var o := _open(a)
		var under := m.wizard(1).f
		m.wizard(0).f.teleport(a.global_position + o * 9.0, true)
		m.wizard(2).f.teleport(a.global_position + o * 10.0 + o.cross(Vector3.UP) * 2.0, true)
		under.teleport(a.global_position + o * (4.2 if how != "aside" else 4.6) + (o.cross(Vector3.UP) * 3.4 if how == "aside" else Vector3.ZERO), true)
		m.cams[1].yaw = atan2(-o.x, -o.z)
		await Kit.steps(self, 40)
		var blood := under.torso.alive_count
		a.shells[0].struck(a.global_position + o * 1.1 + Vector3.UP * 0.8, 90.0, -o)
		t.check(a.state == Things.ACTIVE and a.low() and not a.by_man(), how + ": a strong bolt at the side")
		t.check(m.court.things.way_out(under.torso.global_position).is_zero_approx() == (how == "aside"), how + ": the danger is marked")
		if how == "ward":
			var ci: CasterInput = m.inputs[1]
			ci.press(1 - ci.wand_hand())
		while m.court.things.age_of(a) < a.land_s() + 0.1:
			await Kit.steps(self, 1)
		await Kit.steps(self, 10)
		var spans := []
		var fell := under.state != "stand"
		if fell:
			spans = await _up(m)
		print("   %s: %s, voxels %d of %d, %s" % [how, "felled" if fell else "stands", under.torso.alive_count, blood, spans])
		t.check(fell == (how == "stays"), how + (": it puts him down" if how == "stays" else ": he keeps his feet"))
		if how == "stays":
			t.check(spans.size() == 1 and float(spans[0].s) <= 3.4 and under.alive, "and he is up again in time, alive")
		await _close(m)


func test_key_frees_him_and_a_strong_spell_breaks_it_up_there() -> void:
	var m := _room({"players": 3}, [1])
	var a: Angel = m.court.things.things[0]
	m.wizard(2).f.teleport(-a.position.normalized() * 6.0, true)
	if t.check(await _throw(m, a) >= 0 and m.court.things.held(m.wizard(1).f), "it has him"):
		await Kit.steps(self, 60)
		m.inputs[1].jump()
		await Kit.steps(self, 3)
		t.check(not m.court.things.held(m.wizard(1).f), "a jump frees him")
		# And while it still stands on its foot, a strong bolt at the statue.
		a.shells[1].struck(a.global_position + Vector3.UP * 3.0, 80.0, Vector3.RIGHT)
		await Kit.steps(self, 40)
		t.check(a.broken() < 1.0 and a.danger(1.0).is_empty(), "broken up there: only rubble, no danger")
		var spans := await _up(m)
		t.check(spans.size() == 1 and float(spans[0].s) <= 3.4, "up in time, %s" % [spans])
		while m.court.things.age_of(a) < 2.4:
			await Kit.steps(self, 1)
		t.check(not a.shells[12].standing(), "and no trunk lies there")
	await _close(m)


func test_two_men_at_once() -> void:
	var m := _room({"players": 3}, [1, 1, 1])
	var th: Variant = m.court.things
	var a: Angel = th.things[0]
	var b: Grave = _graves(m)[0]
	for s: int in [1, 2]:
		var to: Node3D = a if s == 1 else b
		m.wizard(s).f.teleport(to.global_position + _open(to) * 2.0, true)
	m.wizard(0).f.teleport(Vector3(0, 0, -6), true)
	await Kit.steps(self, 40)
	for s: int in [1, 2]:
		var to: Node3D = a if s == 1 else b
		var f := m.wizard(s).f
		th._lose(f, to.kind)
		th.set_off(to, {"by": "body", "f": f, "slot": s, "at": to.global_position + _open(to) * 1.0 + Vector3.UP * 0.9, "normal": _open(to), "incoming": -_open(to) * 5.0, "speed": 5.0, "part": f.torso})
		f.fall(1.0, true)
		if s == 2:
			th._fly(f, -_open(to) * 3.0)
			th.court.knock.downs[f.get_instance_id()] = f
	t.check(th.held(m.wizard(1).f) and a.state == Things.ACTIVE and b.state == Things.ACTIVE, "both play at once")
	var spans := await _up(m, 900)
	print("   two at once: ", spans)
	t.check(spans.size() == 2 and spans.all(func(r): return float(r.s) <= 3.4), "each is up within his own limit")
	await _close(m)


func test_a_guest_in_the_middle_and_the_next_round() -> void:
	var m := _room({"players": 3, "max_rounds": 3}, [])
	var a: Angel = m.court.things.things[0]
	var b: Grave = _graves(m)[1]
	t.check(await _throw(m, a) >= 0, "the angel is set off")
	b.shells[0].struck(b.global_position + Vector3.UP, 90.0, Vector3.LEFT)
	await Kit.steps(self, 150)
	var sent := Pose.new().capture(m)
	var was := [a.state, a.due, a.extra, b.state]
	var deal: Array = m.court.things.goods.deal.values()
	print("   the row: %d bytes of a %d byte pose" % [var_to_bytes(sent.things).size(), var_to_bytes(sent).size()])
	var g := _room({"players": 3, "replica": true, "max_rounds": 3}, [])
	var ga: Angel = g.court.things.things[0]
	var pose := Pose.new()
	pose.freeze(g, 1)
	await Kit.steps(self, 3)
	t.check(pose.apply(g, bytes_to_var(var_to_bytes(sent))), "today's packet carries it")
	t.check(ga.state == was[0] and absf(ga.due - was[1]) < 0.001 and ga.extra == was[2] and _graves(g)[1].state == was[3], "the guest has the same row")
	t.check(g.court.things.goods.deal.values() == deal, "and the same dead")
	await Kit.steps(self, 5)
	t.check(ga.shells[4 + (ga.hole() + 2) % 8].standing() == a.shells[4 + (a.hole() + 2) % 8].standing() and not _graves(g)[1].shells[0].standing(), "the same stands and lies")
	await _close(g)
	await _close(m)
	m = _room({"seed": 41}, [])
	t.check(m.court.things.things.all(func(x): return x.state == Things.READY), "a new round: every tomb stands")
	await _close(m)
