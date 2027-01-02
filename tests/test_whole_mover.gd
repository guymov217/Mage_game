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


## Let down it never leaps: over uneven slabs it lies on the highest of them, and beside a man who lies there it goes at a walk.
func test_let_down_it_does_not_jump_aside() -> void:
	for arena: String in ["library", "courtyard"]:
		var m := await _open({"arena": arena})
		var w: Whole = Whole.of(m.court)
		var b := Furniture.build(m.court, "round", OPEN, 0.0, false)
		await Kit.steps(self, 2)
		var h := w.take(b, _hand(m), 0)
		w.move(h, b.global_transform.translated(Vector3.UP * 30.0))
		await Kit.steps(self, 3)
		var room := PhysicsShapeQueryParameters3D.new()
		var round_ := CylinderShape3D.new()
		round_.radius = 0.8
		round_.height = 1.1
		room.shape = round_
		room.collision_mask = VoxelPart.LAYER_WORLD | VoxelPart.LAYER_BODY
		var n := 0
		var aside := 0
		for ix in 31:
			for iz in 31:
				var at := Vector3(-6.0 + 0.4 * ix, 0.5, -6.0 + 0.4 * iz)
				room.transform.origin = Vector3(at.x, 0.67, at.z)
				if not m.court.get_world_3d().direct_space_state.intersect_shape(room, 1).is_empty():
					continue
				n += 1
				var goal := w.place(h, Basis(Vector3.RIGHT, PI), at)
				aside += int(not goal.origin.is_finite() or (goal * h.mid - at).slide(Vector3.UP).length() > 0.1)
		t.check(n > 150 and aside == 0, "%s: laid where it is let go in all but %d of %d open places" % [arena, aside, n])
		await Kit.close(self, m)
	var m := await _open()
	var w: Whole = Whole.of(m.court)
	var b := Furniture.build(m.court, "round", OPEN, 0.0, false)
	await Kit.steps(self, 2)
	var h := w.take(b, _hand(m), 0)
	w.solid(h, false)
	w.move(h, Transform3D(Basis(Vector3.RIGHT, PI - 0.05), OPEN + Vector3.UP * 0.92))
	var f := m.wizard(1).f
	f.teleport(OPEN + Vector3(0.6, 0, 0))
	f.fall(3.0, true)
	await Kit.steps(self, 100)
	var at := h.middle()
	var last := at
	var fast := 0.0
	w.lay(h)
	for i in 240:
		await Kit.steps(self, 1)
		if not h.alive() or h.state == Whole.LIES:
			break
		fast = maxf(fast, (h.middle() - last).slide(Vector3.UP).length() * 120.0)
		last = h.middle()
	print("beside him who lies: ", (last - at).slide(Vector3.UP).length(), " m, ", fast, " m/s, ", h.row)
	t.check(h.alive() and h.state == Whole.LIES and _free(w, h) == "", "it lies beside him")
	t.check(fast < float(Whole.cfg().aside_mps) + 0.1, "and went there at %.1f m/s" % fast)
	await Kit.close(self, m)


func test_who_stands_on_it_comes_down_with_it() -> void:
	for high: float in [0.25, 1.0]:
		var m := await _open()
		var w: Whole = Whole.of(m.court)
		var b := Furniture.build(m.court, "round", OPEN, 0.0, false)
		var f := m.wizard(1).f
		f.teleport(OPEN + Vector3.UP * 0.92, true)
		await Kit.steps(self, 60)
		var hand := _hand(m)
		var h := w.take(b, hand, 0)
		t.check(h != null and h.riders.has(f), "he stands on it")
		var x := b.global_transform
		for i in 120:
			w.carry(h, x.translated(Vector3.UP * high * i / 119.0))
			await Kit.steps(self, 1)
		hand.free()
		var down := 0
		for i in 240:
			await Kit.steps(self, 1)
			down += int(f.state != "stand")
		print("rider down from ", high, ": ", h.row, " he was off his feet ", down / 120.0, " s, at ", f.torso.global_position, " lost ", f.parts.map(func(p: VoxelPart) -> int: return p.fx.size() - p.alive_count), " blood ", f.blood)
		t.check(h.alive() and h.state == Whole.LIES and b.global_position.distance_to(OPEN) < 0.1, "from %.2f m it comes down whole, where it was" % high)
		t.check(not h.row.has("man") and f.alive and f.parts.all(func(p: VoxelPart) -> bool: return p.alive_count == p.fx.size()), "it does not strike its own rider")
		t.check(f.state == "stand" and absf(f.ground_level - 0.9) < 0.05, "he lands on it, on his feet: %s over %.2f" % [f.torso.global_position, f.ground_level])
		await Kit.close(self, m)


func test_two_let_down_at_once_lie_side_by_side_and_what_comes_meanwhile_is_seen() -> void:
	var m := await _open()
	var w: Whole = Whole.of(m.court)
	var a := Furniture.build(m.court, "round", OPEN + Vector3.LEFT * 3.0, 0.0, false)
	var b := Furniture.build(m.court, "round", OPEN + Vector3.RIGHT * 2.6, 0.0, false)
	await Kit.steps(self, 2)
	var h := w.take(a, _hand(m), 0)
	var k := w.take(b, _hand(m), 1)
	w.move(h, Transform3D(Basis.IDENTITY, OPEN + Vector3.UP * 0.5))
	w.move(k, Transform3D(Basis.IDENTITY, OPEN + Vector3(0.3, 1.9, 0)))
	w.lay(h)
	w.lay(k)
	await _rest(h)
	await _rest(k)
	t.check(h.alive() and k.alive() and _free(w, h) == "" and _free(w, k) == "", "neither in the other: %s %s" % [a.global_position, b.global_position])
	# A box is set under it while it falls.
	k = w.take(b, _hand(m), 1)
	w.move(k, Transform3D(Basis.IDENTITY, OPEN + Vector3(-2.6, 2.4, 0.3)))
	w.lay(k)
	await Kit.steps(self, 8)
	Furniture.build(m.court, "stool", OPEN + Vector3(-2.6, 0, 0.3), 0.0, false)
	await _rest(k)
	t.check(not k.alive() or _free(w, k) == "", "nor in what was set there meanwhile: %s" % [k.row])
	await Kit.close(self, m)


func _rest(h: Whole.Held) -> void:
	for i in 300:
		if not h.alive() or h.state == Whole.LIES:
			break
		await Kit.steps(self, 1)
	await Kit.steps(self, 3)


func test_a_blow_it_took_stays_and_a_second_hand_may_strike_the_same_man() -> void:
	var m := await _open()
	var w: Whole = Whole.of(m.court)
	var f := m.wizard(1).f
	var b := w.bring("round", OPEN + Vector3.LEFT * 1.5, 0.0)
	var hp := b.hp
	var h := w.take(b, _hand(m), 0, {"hp": 60.0})
	t.eq(b.hp, 60.0, "held with less")
	w.move(h, b.global_transform.translated(Vector3.UP * 0.4))
	h.by = null      # (nobody answers this blow)
	b.struck(b.global_position + Vector3.UP * 0.8, 20.0, Vector3.RIGHT)
	var lost := 60.0 - b.hp
	h.by = _hand(m)
	h.hit[f.get_instance_id()] = 0.1     # (it has struck him once)
	w.lay(h)
	await _rest(h)
	t.check(lost > 1.0 and absf(b.hp - (hp - lost)) < 0.01, "%.1f of %.1f left after a blow of %.1f" % [b.hp, hp, lost])
	f.teleport(OPEN + Vector3.RIGHT * 1.5)
	await Kit.steps(self, 40)
	h = w.take(b, _hand(m), 0)
	t.check(h.hit.is_empty() and h.age == 0.0 and h.home.origin.is_equal_approx(b.global_position), "a new hand, a new story")
	w.move(h, b.global_transform.translated(Vector3.UP * 0.7))
	w.hurl(h, Vector3(8.0, 1.5, 0))
	await Kit.steps(self, 110)
	t.check(h.row.get("felled", false), "the same man again: %s" % [h.row])
	await Kit.close(self, m)


## The wound a table leaves (the owner's "it looks hollow"): small, crumbs flying off and no piece the size of a boot, and through the hole
## in the robe his leg shows, not a black pit.
func test_its_wound_is_small_and_the_leg_shows_through_the_robe() -> void:
	var m := await _open()
	var w: Whole = Whole.of(m.court)
	var f := m.wizard(1).f
	f.teleport(OPEN + Vector3.RIGHT * 1.2)
	await Kit.steps(self, 40)
	var b := w.bring("round", OPEN + Vector3.LEFT * 0.6, 0.0)
	var h := w.take(b, _hand(m), 0)
	var thigh: VoxelPart = f.by_name["thighL"]
	w.strike(h, f, [thigh, f.by_name["shinL"]], thigh.global_position, Vector3.RIGHT, 7.4, {"v": Vector3(3.0, 1.5, 0)})
	await Kit.steps(self, 30)
	var log: Array = m.court.knock.crash.log
	if t.check(not log.is_empty(), "he is hurt"):
		var e: Dictionary = log[0]
		t.check(int(e.took) > 4 and int(e.took) < 0.1 * f.by_name[e.part].fx.size(), "%s lost %d of %d" % [e.part, e.took, f.by_name[e.part].fx.size()])
		t.check(int(e.most) <= int(Whole.cfg().piece_most) + 4, "its largest piece has %d" % e.most)
		var surf := ClothLayer.surface(f.by_name[e.part])
		if t.check(surf != null and surf.gone_count() > 0, "the robe is torn there"):
			surf.linen_sync()
			t.check(not surf.lin.is_empty(), "his leg is drawn behind the hole: %d" % surf.lin.size())
			var robe := surf._robe_colour()
			t.check(surf._inside_colour(robe).srgb_to_linear().get_luminance() >= 0.44 * robe.srgb_to_linear().get_luminance(), "its lining is cloth in the shade, not a pit")
	await Kit.close(self, m)


func test_exams_the_campaign_and_beasts_leave_the_hall_as_it_is() -> void:
	var m := await _open()
	var w: Whole = Whole.of(m.court)
	t.check(w.halls_own(), "a friends' room moves it")
	m.set_physics_process(false)
	for k: String in Whole.CLOSED:
		m.opts[k] = true
		t.check(not w.halls_own() and w.find(Vector3.ZERO, 30.0).is_empty(), k + ": nothing of the hall's")
		m.opts[k] = false
	t.check(preload("res://scripts/ordan/hub/chapter_duel.gd").options(1).get("campaign", false), "a chapter's duel says what it is")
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
	for bad: Array in [["whole", 5, "at", Vector3.ZERO, 1.0, true, 1.0], ["whole", 99999, "lay", Vector3.ZERO, Quaternion.IDENTITY, true, 1.0],
			["whole", index, "jump", Vector3.ZERO, Quaternion.IDENTITY, true, 1.0], ["whole", 300, "new", "piano", 2, Vector3.ZERO, 0.0], ["whole", index, "at", Vector3(NAN, 0, 0), Quaternion.IDENTITY, true, 1.0],
			["whole", index, "at", Vector3.ZERO, Quaternion.IDENTITY, true, 9.0], ["whole", index, "at", Vector3.ZERO, Quaternion.IDENTITY, true, NAN], ["whole", index, "at", Vector3.ZERO, Quaternion.IDENTITY, true]]:
		t.check(not world.apply([bad]), "refused: %s" % [bad])
	await Kit.close(self, m)

	m = Kit.start(self, {"mode": "net", "party": true, "replica": true})
	await Kit.steps(self, 4)
	world = World.new()
	world.bind(m, false)
	t.check(world.apply(late), "who comes late: %d rows" % late.size())
	t.check((world._props[index] as Breakable).global_position.distance_to((path[199] as Transform3D).origin) < 0.001, "finds the hall as it is")
	await Kit.close(self, m)


## A large stool is as large for a guest, at once and for one who comes late, and its pieces are of its size.
func test_its_size_is_told_and_its_pieces_have_it() -> void:
	var m := await _open()
	var world := World.new()
	world.bind(m, true)
	world.drain()
	var w: Whole = Whole.of(m.court)
	var b := w.bring("stool", OPEN, 0.0)
	var h := w.take(b, _hand(m), 0)
	var small := b.global_transform
	w.move(h, small.translated(Vector3.UP * 0.8))
	for i in 30:
		w.grow(h, 1.0 + 1.5 * i / 29.0)
		await Kit.steps(self, 1)
	w.lay(h)
	await _rest(h)
	var tall := h.tall
	t.check(absf(h.size - 2.5) < 0.001 and tall > 1.0, "the host's: %.2f m" % tall)
	var rows := world.drain().filter(func(r: Array) -> bool: return r[0] == "whole")
	world.again()
	var late := world.drain().filter(func(r: Array) -> bool: return r[0] == "whole")
	b.struck(b.global_position + Vector3.UP * 0.9, 300.0, Vector3.RIGHT)
	var boards: Array = b.call(&"fresh_mess").bodies.filter(func(r: Dictionary) -> bool: return is_instance_valid(r.p))
	var wide := 0.0
	for r: Dictionary in boards:
		for cs: Node in r.p.get_children():
			if cs is CollisionShape3D:
				for p: Vector3 in Whole._corners(cs.shape):
					wide = maxf(wide, p.length())
	t.check(not boards.is_empty() and wide > 0.3 * 2.5 * 0.5, "its pieces are large: %d, %.2f m" % [boards.size(), wide])
	await Kit.close(self, m)
	for told: Array in [rows, late]:
		m = Kit.start(self, {"mode": "net", "party": true, "replica": true})
		await Kit.steps(self, 4)
		world = World.new()
		world.bind(m, false)
		t.check(world.apply(bytes_to_var(var_to_bytes(told))), "%d rows" % told.size())
		var q := Whole.Held.new()
		q.b = world._props.back()
		Whole.measure(q)
		t.check(absf(q.tall - tall) < 0.01, "the guest's: %.2f m" % q.tall)
		await Kit.steps(self, 2)
		var hit: Dictionary = Whole.of(m.court).ray(q.b.global_position + Vector3.UP * 3.0, q.b.global_position, VoxelPart.LAYER_WORLD)
		t.check(hit.get("collider") == q.b and absf(hit.position.y - q.b.global_position.y - tall) < 0.05, "and as solid")
		await Kit.close(self, m)
