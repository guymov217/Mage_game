extends "res://tests/party_furniture_kit.gd"
## The one shared mover (WholeMover, docs/tech/whole_mover.md): whatever a spell does with a standing thing, it stays that thing, it
## never ends in a wall or in a man, one owner at a time has it, and a guest sees the same.
const Whole := preload("res://scripts/duel/pairs/whole_mover.gd")
const ME := Vector3(-5.0, 0, 1.2)
const FOE := Vector3(5.0, 0, 0.9)
const OPEN := Vector3(0.0, 0, 5.4)     # clear floor of the courtyard


class Hand extends Node:
	var ends := []
	var lost := 0
	var blows := 0
	func whole_ended(_h: RefCounted, met: String) -> void: ends.append(met)
	func whole_lost(_h: RefCounted) -> void: lost += 1
	func whole_struck(_h: RefCounted, _at: Vector3, J: float, _way: Vector3) -> float:
		blows += 1
		return J * 0.1


func _open(o := {}) -> DuelMatch:
	Tuning.entry("party.first_s").value = 80.0
	var m := await _room(o)
	m.court.get_node("PartyRules").set_physics_process(false)
	m.wizard(0).f.teleport(ME)
	m.wizard(1).f.teleport(FOE)
	await Kit.steps(self, 60)
	return m


static func _tables(m: DuelMatch) -> Array:
	return Breakable.all.filter(func(b: Breakable) -> bool: return m.court.is_ancestor_of(b) and b.is_in_group(Furniture.GROUP))


func _hand(m: DuelMatch) -> Hand:
	var h := Hand.new()
	m.court.add_child(h)
	return h


func _free(w: Whole, h: Whole.Held) -> String:
	for r: Dictionary in w.touching(h, h.b.global_transform, VoxelPart.LAYER_WORLD | VoxelPart.LAYER_BODY, [h.b.get_rid()], 24, 0.03):
		return str(r.collider)
	return ""


func test_lifted_turned_and_set_down_it_is_the_same_thing_and_who_stands_on_it_rides() -> void:
	var m := await _open()
	var w: Whole = Whole.of(m.court)
	var b: Breakable = _find(m, "party_tea")
	var id := b.get_instance_id()
	var hp := b.hp
	var f := m.wizard(1).f
	f.teleport(b.global_position + Vector3.UP * (float(b.call(&"tall")) + 0.02), true)
	await Kit.steps(self, 60)
	var up0 := f.torso.global_position.y
	var hand := _hand(m)
	var h := w.take(b, hand, 0)
	if not t.check(h != null, "taken: %s" % [w.log.back()]):
		await Kit.close(self, m)
		return
	t.check(h.riders.has(f), "he stands on it")
	t.check(h.kg > 20.0 and absf(h.tall - float(b.call(&"tall"))) < 0.06, "its weight %.1f kg and its height %.2f m" % [h.kg, h.tall])
	var from := b.global_transform
	var met := {}
	for i in 120:
		met = w.carry(h, Transform3D(from.basis, from.origin + Vector3.UP * 0.5 * smoothstep(0.0, 1.0, i / 119.0)))
		await Kit.steps(self, 1)
	t.check(f.torso.global_position.y - up0 > 0.35 and f.state == "stand", "he rides up with it: %.2f m, %s, %s" % [f.torso.global_position.y - up0, f.state, met])
	print("rider ", f.torso.global_position, " table ", b.global_position, " was ", from.origin)
	t.check(h.v.length() < 0.2, "and it hangs still")
	f.teleport(FOE)
	w.solid(h, false)
	await Kit.steps(self, 10)
	# Turned over in the air: it comes down on its face, whole, where there is room.
	for i in 60:
		w.carry(h, Transform3D(Basis(from.basis.x.normalized(), PI * 0.9 * i / 59.0) * from.basis, from.origin + Vector3.UP * (0.5 + 0.9 * i / 59.0)))
		await Kit.steps(self, 1)
	w.lay(h)
	for i in 120:
		await Kit.steps(self, 1)
		if h.state == Whole.LIES:
			break
	if t.check(is_instance_valid(b) and not b.broken and h.state == Whole.LIES, "it lies: %s" % [h.row]):
		t.check(b.get_instance_id() == id and b.hp > hp * 0.6 and absf(b.global_basis.y.y) > 0.99, "the same, whole, flat: %s" % b.global_basis.y)
		t.check(b.collision_layer == VoxelPart.LAYER_WORLD and not b.has_meta(Whole.HOLD) and PhysicsServer3D.body_get_mode(b.get_rid()) == PhysicsServer3D.BODY_MODE_STATIC, "the map's again")
		t.eq(_free(w, h), "", "in nothing and nobody")
		t.eq(hand.ends, ["lies"], "its owner was told")
	await Kit.close(self, m)


func test_a_wall_and_a_man_bar_its_way_and_it_never_ends_in_either() -> void:
	var m := await _open()
	var w: Whole = Whole.of(m.court)
	var hand := _hand(m)
	var b: Breakable = _find(m, "party_tea")
	var h := w.take(b, hand, 0)
	var x := b.global_transform
	# Into the wall beside it: no step goes there.
	var met := {}
	for i in 30:
		met = w.carry(h, x.translated(Vector3.DOWN * 0.3))
		await Kit.steps(self, 1)
	t.check(met.has("wall") and b.global_position.distance_to(x.origin) < 0.01 and h.stuck > 0.2, "the floor bars it: %s" % [met.keys()])
	# Let go over a man's head: it strikes him or finds room beside him; it is never in him.
	var f := m.wizard(1).f
	for high in [0.0, 1.9]:
		if not is_instance_valid(b) or b.broken:
			f.teleport(OPEN + Vector3.RIGHT * 3.0)
			b = Furniture.build(m.court, "round", OPEN, 0.0, false)
			await Kit.steps(self, 2)
			h = w.take(b, hand, 0)
			if not t.check(h != null, "a fresh one: %s" % [w.log.back()]):
				break
		elif h.state == Whole.LIES:
			h = w.take(b, hand, 0)
		var stand := b.global_position if high == 0.0 else OPEN
		f.teleport(stand + Vector3(0.1, 0, 0.1) if high > 0.0 else OPEN)
		await Kit.steps(self, 30)
		w.solid(h, false)
		w.move(h, Transform3D(b.global_basis, f.torso.global_position.slide(Vector3.UP) + Vector3.UP * high))
		w.lay(h)
		for i in 240:
			await Kit.steps(self, 1)
			if h.state == Whole.LIES or not h.alive():
				break
		print("laid over him from ", high, ": ", h.row)
		t.check(not h.alive() or (h.state == Whole.LIES and _free(w, h) == ""), "never in him, from %.1f m" % high)
	t.check(f.alive, "and he lives")
	await Kit.close(self, m)


func test_the_tea_things_come_off_one_by_one_and_break_on_the_floor() -> void:
	var m := await _open()
	var w: Whole = Whole.of(m.court)
	var hand := _hand(m)
	var b: Breakable = _find(m, "party_tea")
	var h := w.take(b, hand, 0)
	var x := b.global_transform
	for i in 30:
		w.carry(h, x.translated(Vector3.UP * 0.5 * i / 29.0))
		await Kit.steps(self, 1)
	var hp := b.hp
	var n := 0
	while w.shed(h) and n < 9:
		n += 1
		var mess: Node3D = b.call(&"fresh_mess")
		t.check(mess != null and mess.bodies.size() == n, "one a call: %d" % n)
		await Kit.steps(self, 12)
	t.eq(n, 4, "the cup, the saucer, the candle, the pot")
	t.check(h.alive() and is_equal_approx(b.hp, hp) and hand.blows == 0, "it costs the table nothing, and its owner is not asked")
	await Kit.steps(self, 200)
	var mess: Node3D = b.call(&"fresh_mess")
	var broke: Array = (mess.cues if mess != null else []).map(func(c: Array) -> String: return c[0]).filter(func(c: String) -> bool: return c.begins_with("shatter"))
	t.check(broke.has("shatter pot") and broke.size() >= 2, "china breaks where it falls: %s" % [broke])
	await Kit.close(self, m)


func test_thrown_it_fells_one_man_and_breaks_and_slow_it_comes_to_rest() -> void:
	var m := await _open()
	var w: Whole = Whole.of(m.court)
	var f := m.wizard(1).f
	f.teleport(OPEN + Vector3.RIGHT * 2.0)
	await Kit.steps(self, 40)
	var hand := _hand(m)
	var b: Breakable = Furniture.build(m.court, "round", OPEN + Vector3.LEFT * 2.0, 0.0, false)
	await Kit.steps(self, 2)
	var h := w.take(b, hand, 0)
	w.move(h, b.global_transform.translated(Vector3.UP * 0.8))
	w.hurl(h, Vector3(8.0, 1.6, 0), Vector3(0, 0, -1.0))
	await Kit.steps(self, 90)
	t.check(not is_instance_valid(b) or b.broken, "it broke on him")
	t.check(h.row.get("answer", "") == "" and h.row.get("felled", false) and h.row.man == f.slot, "he is down: %s" % [h.row])
	await Kit.steps(self, 60)
	t.check(f.alive and f.parts.all(func(p: VoxelPart) -> bool: return is_instance_valid(p) and not p.severed), "alive and whole")
	t.check(await _up(f), "and up again in time")
	# A slow one against the floor.
	b = Furniture.build(m.court, "round", OPEN + Vector3.LEFT * 2.0, 0.0, false)
	await Kit.steps(self, 2)
	h = w.take(b, hand, 0)
	w.move(h, b.global_transform.translated(Vector3.UP * 0.12))
	w.hurl(h, Vector3(0.8, 0, 0))
	await Kit.steps(self, 120)
	t.check(is_instance_valid(b) and not b.broken and h.state == Whole.LIES and _free(w, h) == "", "set down by its own weight: %s" % [h.row])
	await Kit.close(self, m)


func _up(f: Fighter) -> bool:
	for i in 420:
		if f.state == "stand":
			return true
		await Kit.steps(self, 1)
	return false


func test_one_owner_limits_and_what_is_never_taken() -> void:
	var m := await _open()
	var w: Whole = Whole.of(m.court)
	var a := _hand(m)
	var z := _hand(m)
	var b: Breakable = _find(m, "party_tea")
	var h := w.take(b, a, 0)
	t.check(w.take(b, z, 1) == null and w.why_not(b) == "held", "who took it first keeps it")
	t.check(not w.find(b.global_position, 0.5).has(b), "nor is it offered")
	h.loose = true
	var h2 := w.take(b, z, 1)
	t.check(h2 == h and h.by == z and a.lost == 1, "let go, another may catch it, and the first is told")
	b.struck(b.global_position + Vector3.UP * 0.8, 60.0, Vector3.RIGHT)
	t.check(not b.broken and z.blows == 1, "a blow on it is its owner's to answer")
	# The owner goes: it comes down by itself and is the map's.
	w.move(h, b.global_transform.translated(Vector3.UP * 0.4))
	z.free()
	await Kit.steps(self, 90)
	t.check(is_instance_valid(b) and not b.broken and h.state == Whole.LIES and _free(w, h) == "", "its owner gone, it is set down: %s" % [h.row])
	# So many of one, so many of all.
	var made := []
	for i in 8:
		made.append(w.bring("stool", OPEN + Vector3(0.9 * (i - 3.5), 0, 0.6), 0.0))
	t.check(made.all(func(s: Breakable) -> bool: return s != null), "eight stools stand")
	var each := int(Whole.cfg().each)
	var got := made.map(func(s: Breakable) -> bool: return w.take(s, a, 0) != null)
	t.eq(got.count(true), each, "one hand holds %d" % each)
	t.eq(w.why_not(made.back(), a, 0), "enough", "and no more")
	# Walls, the map's own special things, what other rules hold.
	for s: Breakable in Breakable.all:
		if m.court.is_ancestor_of(s) and s.masonry:
			t.eq(w.why_not(s), "building", "no wall")
			break
	var free_: Breakable = made.back()
	for mark: StringName in [&"map_thing", &"awake_wall", &"catcher_hold"]:
		free_.set_meta(mark, 1)
		t.eq(w.why_not(free_), "busy", String(mark))
		free_.remove_meta(mark)
	await Kit.close(self, m)


func test_what_a_spell_brings_goes_again_and_the_halls_own_stay_where_they_may_not_be_moved() -> void:
	var m := await _open()
	var w: Whole = Whole.of(m.court)
	m.opts.ranked = true
	for b: Breakable in _tables(m):
		t.eq(w.why_not(b), "not here", b.model + " in a ranked room")
	t.check(w.find(Vector3.ZERO, 30.0).is_empty(), "none is offered")
	for kind: String in Whole.KINDS:
		var b := w.bring(kind, OPEN, 0.4)
		if not t.check(b != null, kind + " of the spell's own"):
			continue
		var h := w.take(b, _hand(m), 0)
		t.check(h != null and h.own, kind + " may be moved anywhere")
		w.lay(h)
		await Kit.steps(self, int((float(Whole.cfg().own_s) - 0.3) * 120.0))
		t.check(is_instance_valid(b) and not b.broken, kind + " lies there a while")
		await Kit.steps(self, 90)
		t.check(not is_instance_valid(b) or b.broken, kind + " is gone again: %s %s" % [h.state, h.t])
	t.check(w.bring("round", m.wizard(0).f.torso.global_position.slide(Vector3.UP), 0.0) == null, "not where a man stands")
	m.opts.ranked = false
	await Kit.close(self, m)


func test_it_grows_and_shrinks_back_to_itself() -> void:
	var m := await _open()
	var w: Whole = Whole.of(m.court)
	var b := w.bring("stool", OPEN, 0.0)
	var h := w.take(b, _hand(m), 0)
	var tall := h.tall
	var kg := h.kg
	w.move(h, b.global_transform.translated(Vector3.UP * 0.6))
	for i in 20:
		t.check(w.grow(h, 1.0 + i / 19.0), "room to grow") if i in [0, 19] else w.grow(h, 1.0 + i / 19.0)
	t.check(absf(h.tall - tall * 2.0) < 0.01 and h.kg > kg * 3.9, "twice as tall, %.1f kg for %.1f" % [h.kg, kg])
	w.lay(h)
	await Kit.steps(self, 90)
	t.check(h.state == Whole.LIES and _free(w, h) == "", "it stands so: %s" % [h.row])
	var hit := w.ray(b.global_position + Vector3.UP * 2.0, b.global_position, VoxelPart.LAYER_WORLD)
	t.check(hit.get("collider") == b and absf(hit.position.y - b.global_position.y - tall * 2.0) < 0.05, "solid at its new height")
	h = w.take(b, _hand(m), 0)
	if t.check(h != null, "taken again"):
		w.grow(h, 1.0)
		t.check(absf(h.tall - tall) < 0.01 and absf(h.kg - kg) < 0.05, "itself again: %.2f m, %.1f kg" % [h.tall, h.kg])
	await Kit.close(self, m)


func test_a_guest_sees_the_same_and_a_late_one_the_same_room() -> void:
	var m := await _open()
	var world := World.new()
	world.bind(m, true)
	world.drain()
	var w: Whole = Whole.of(m.court)
	var hand := _hand(m)
	var b: Breakable = _find(m, "party_tea")
	var index := world._props.find(b)
	var h := w.take(b, hand, 0)
	var x := b.global_transform
	var sent := []
	var path := {}
	var own: Breakable = null
	for i in 200:
		if i < 120:
			w.move(h, Transform3D(Basis(Vector3.UP, i * 0.05) * x.basis, x.origin + Vector3.UP * 0.5 * sin(PI * i / 120.0)))
		elif i == 120:
			w.lay(h)
		if i == 30:
			own = w.bring("round", OPEN, 0.2)
		if i == 40:
			own.struck(own.global_position + Vector3.UP * 0.85, 20.0, Vector3.DOWN)
		await Kit.steps(self, 1)
		path[i] = b.global_transform
		for row: Array in world.drain():
			if row[0] in ["whole", "hit", "gone"]:
				sent.append([i, row])
	t.check(sent.size() < 45, "%d rows" % sent.size())
	t.eq(sent.filter(func(r): return r[1][0] == "whole" and r[1][2] in ["new", "take", "lay"]).map(func(r): return r[1][2]), ["take", "new", "lay"], "the words")
	var at := own.global_transform
	world.again()
	var late := world.drain().filter(func(r): return r[0] == "whole")
	await Kit.close(self, m)

	m = Kit.start(self, {"mode": "net", "party": true, "replica": true})
	await Kit.steps(self, 4)
	world = World.new()
	world.bind(m, false)
	Pose.new().freeze(m, 1)
	b = world._props[index]
	var off := 0.0
	var k := 0
	for i in 210:
		while k < sent.size() and sent[k][0] <= i:
			t.check(world.apply(bytes_to_var(var_to_bytes([sent[k][1]]))), "row %s" % [sent[k][1].slice(0, 3)])
			k += 1
		await Kit.steps(self, 1)
		if path.has(i - 6):
			off = maxf(off, b.global_position.distance_to((path[i - 6] as Transform3D).origin))
	t.check(off < 0.12, "never further off than %.3f m" % off)
	t.check(b.global_transform.origin.distance_to((path[199] as Transform3D).origin) < 0.001 and not b.broken, "and at last the same place")
	var twin: Variant = world._props.back()
	t.check(is_instance_valid(twin) and twin.has_meta(Whole.OWN) and twin.global_position.distance_to(at.origin) < 0.001, "the spell's own table stands there too")
	for bad: Array in [["whole", 5, "at", Vector3.ZERO, 1.0, true], ["whole", 99999, "lay", Vector3.ZERO, Quaternion.IDENTITY, true],
			["whole", index, "jump", Vector3.ZERO, Quaternion.IDENTITY, true], ["whole", 300, "new", "piano", 2, Vector3.ZERO, 0.0], ["whole", index, "at", Vector3(NAN, 0, 0), Quaternion.IDENTITY, true]]:
		t.check(not world.apply([bad]), "refused: %s" % [bad])
	await Kit.close(self, m)

	m = Kit.start(self, {"mode": "net", "party": true, "replica": true})
	await Kit.steps(self, 4)
	world = World.new()
	world.bind(m, false)
	t.check(world.apply(late), "who comes late: %d rows" % late.size())
	t.check((world._props[index] as Breakable).global_position.distance_to((path[199] as Transform3D).origin) < 0.001, "finds the hall as it is")
	await Kit.close(self, m)
