extends "res://tests/clutter_kit.gd"
## Spinner (Animation + Air), built whole on WholeMover: a real table of the hall stands up, goes down the lane turning, takes the
## man out of it SIDEWAYS, and rings down flat. Every cast is drawn, paid and fired with the wand hand.
const ID := "lane_spinner"
const ORDER := "animation+air"
const Whole := preload("res://scripts/duel/pairs/whole_mover.gd")
const Coin := preload("res://scripts/duel/pairs/coin_spin.gd")
const Furniture := preload("res://scripts/ordan/maps/party_furniture.gd")


const MID := Vector3(0, 0, 4.6)


## A lane whose measures are to be read: what stands in the strip is taken out of the way. (`test_in_every_hall` leaves all as it is.)
func lane(m: DuelMatch, gap := 10.0, _z := 2.6) -> void:
	var q := PhysicsShapeQueryParameters3D.new()
	q.collision_mask = VoxelPart.LAYER_WORLD
	q.shape = BoxShape3D.new()
	(q.shape as BoxShape3D).size = Vector3(12.0, 0.9, 6.4)
	q.transform.origin = MID + UP * 0.8
	for r: Dictionary in m.court.get_world_3d().direct_space_state.intersect_shape(q, 64):
		(r.collider as CollisionObject3D).collision_layer = 0
	for i in 2:
		m.wizard(i).f.teleport(MID + Vector3((i - 0.5) * gap, 0.0, 0.0), true)
	await Kit.steps(self, 40)
	aim_at(m, m.wizard(1).f.torso.global_position)
	aim_at(m, m.wizard(0).f.torso.global_position, 1)


## A tea table of the hall's kind on his left hand, a little ahead.
func _tea(m: DuelMatch, off := Vector3(1.0, 0, -1.4)) -> Breakable:
	var b := Furniture.build(m.court, "tea", foot_of(m.wizard(0).f) + off, 0.3, false)
	b.pid = 910000 + Breakable.all.size()
	await Kit.steps(self, 2)
	return b


static func _coin(c: Variant) -> Coin:
	return c.coins[0] if is_instance_valid(c) and not c.coins.is_empty() else null


## The flick of a practised hand goes where the sheet says: the side is set here, as the reader of the stroke sets it.
func _bolt(m: DuelMatch, right := true, at := Vector3.INF) -> Node:
	var c := await cast_pair(m, BOOK[ID], "bolt", at if at.is_finite() else m.wizard(1).f.torso.global_position)
	if t.check(c != null, "drawn and paid") and not c.coins.is_empty():
		_coin(c).w = absf(_coin(c).w) * (-1.0 if right else 1.0)
		c.side = 1.0 if right else -1.0
	return c


func test_all_eight_endings_on_a_man() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "endings")
	for form: String in Pairs.forms_of(BOOK[ID]):
		var m := await lab_match(BOOK[ID])
		var near_: float = {"bolt": 7.0, "burst": 3.6, "beam": 4.2, "wall": 5.0, "nova": 2.2, "rune": 5.0, "raise": 5.0, "imbue": 5.0}[form]
		await lane(m, near_, 5.0)
		var f := m.wizard(1).f
		var me := m.wizard(0).f
		var from := f.torso.global_position
		var c := await cast_pair(m, BOOK[ID], form, from)
		if not t.check(c != null, form + ": drawn and paid"):
			await Kit.close(self, m)
			continue
		var notes: Dictionary = c.told
		var closest := INF
		var far := 0.0
		var fast := 0.0
		for i in int(HZ * 4.5):
			if form == "beam" and i == HZ:
				m.court.caster.unpress(m.court.caster.wand_hand())
			if form == "rune" and i == HZ:
				f.teleport(Vector3(c.trap.at.x if not c.trap.is_empty() else 0.0, 0, from.z), true)
				from = f.torso.global_position
			if form == "wall" and i == HZ and not c.slots.is_empty():
				f.teleport(Vector3(c.slots[0].x, 0, c.slots[0].z - signf(c.slots[0].z - from.z) * 0.8), true)
				from = f.torso.global_position
			if form == "raise" and i == HZ:
				var on: Vector3 = _coin(c).at if _coin(c) != null else from
				f.teleport(Vector3(on.x + 0.6, 0, on.z), true)
				from = f.torso.global_position
			if form == "imbue" and i == 10:
				me.teleport(foot_of(me) + Vector3.RIGHT * 0.7, true)
			await Kit.steps(self, 1)
			fast = maxf(fast, Knockback.com_velocity(f).length())
			far = maxf(far, (f.torso.global_position - from).slide(UP).length())
			for q: Variant in c.coins if is_instance_valid(c) else []:
				if is_instance_valid(q) and q.state in [Coin.RUN, Coin.HOLD] and q.h.alive():
					closest = minf(closest, (me.torso.global_position - q.at).slide(UP).length() - q.half)
		print(form, ": ", notes.keys(), " ", notes.get("glanced", ""), " as fast as ", snappedf(fast, 0.1), " ", f.torso.global_position.snappedf(0.1), " ", f.state, " ", Whole.of(m.court).log, " he went ", snappedf(far, 0.01), " m, nearest to its caster ", snappedf(closest, 0.01))
		t.check(notes.has("stands"), form + ": a thing stands on its edge")
		if form != "imbue":
			t.check(notes.has("swept") and far > (0.2 if form == "burst" else 0.35), "%s: it moved him, %.2f m" % [form, far])
		if form != "imbue":
			t.check(closest > 0.1, "%s: never through its caster, %.2f m" % [form, closest])
		t.check(me.alive and f.alive and not me.in_air(), form + ": both live")
		await Kit.close(self, m)


func test_the_table_that_stood_there_is_the_one_that_lies_there() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m, 8.0, 5.0)
	var b := await _tea(m)
	var id := b.get_instance_id()
	var pid := b.pid
	var kg: float = b.call(&"kg")
	var size := Whole.Held.new()
	size.b = b
	Whole.measure(size)
	var f := m.wizard(1).f
	var c := await _bolt(m)
	if c == null:
		await Kit.close(self, m)
		return
	var notes: Dictionary = c.told
	t.eq(notes.get("stands"), id, "the hall's own table")
	var coin := _coin(c)
	var edge := 0.0
	var upright := 0.0
	var v := Vector3.ZERO
	var way := coin.way
	var hit_at := -1.0
	var laid := -1.0
	for i in HZ * 6:
		await Kit.steps(self, 1)
		if coin != null and is_instance_valid(coin) and coin.state == Coin.RUN:
			edge = maxf(edge, absf(coin.rate) * coin.half)
			upright = maxf(upright, 1.0 - absf(b.global_basis.y.y))
			way = coin.way
		if notes.has("swept") and hit_at < 0.0:
			hit_at = i / float(HZ)
			await Kit.steps(self, 3)
			v = Knockback.com_velocity(f).slide(UP)
		if notes.has("glanced") and not notes.has("said"):
			notes["said"] = true
			print("glanced ", notes.glanced, " ", notes.glanced[1].get_path() if is_instance_valid(notes.glanced[1]) else "", " coin ", coin.at, " him ", f.torso.global_position)
		if notes.has("lies") and laid < 0.0:
			laid = i / float(HZ)
			break
	t.check(edge > 5.5 and edge < 6.5, "its free edge goes %.2f m/s" % edge)
	t.check(upright > 0.95, "on its edge: %.2f" % upright)
	t.check(hit_at > 0.45 and hit_at < 2.2, "it took him after %.2f s" % hit_at)
	var off := rad_to_deg(v.angle_to(way))
	t.check(v.length() > 4.0 and v.length() < 6.5, "he leaves it at %.2f m/s" % v.length())
	t.check(off > 65.0 and v.dot(way.cross(UP)) > 0.0, "%.0f degrees off its line, to the right" % off)
	t.check(laid > 2.5 and laid < 5.5, "it lies after %.2f s" % laid)
	if t.check(is_instance_valid(b) and not b.broken and b.get_instance_id() == id and b.pid == pid, "the same thing"):
		t.check(absf(float(b.call(&"kg")) - kg) < 0.5, "the same weight")
		t.check(b.global_basis.y.y < -0.99, "on its face: %s" % b.global_basis.y)
		t.check(b.collision_layer == VoxelPart.LAYER_WORLD and not b.has_meta(Whole.HOLD), "cover again, and nobody's")
		t.check(f.alive, "he lives")
		b.struck(b.global_position + UP * 0.3, 400.0, Vector3.RIGHT)
		t.check(b.broken, "and it can be broken")
	await Kit.close(self, m)


func test_to_the_left_when_the_flick_goes_left_and_aside_or_back_he_is_not_touched() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m, 8.0, 5.0)
	var b := await _tea(m)
	var f := m.wizard(1).f
	var c := await _bolt(m, false)
	var v := Vector3.ZERO
	if c != null:
		var coin := _coin(c)
		var way := coin.way
		var notes: Dictionary = c.told
		if t.check(await until(HZ * 3, func() -> bool: return notes.has("swept")), "met"):
			await Kit.steps(self, 3)
			v = Knockback.com_velocity(f).slide(UP)
			t.check(v.dot(way.cross(UP)) < -3.5, "to the left: %s" % v)
	await Kit.close(self, m)
	for aside in [Vector3(0, 0, 1.0), Vector3(0, 0, -1.0)]:
		m = await lab_match(BOOK[ID])
		await lane(m, 8.0, 5.0)
		f = m.wizard(1).f
		b = await _tea(m)
		c = await _bolt(m)
		if c != null:
			var coin := _coin(c)
			var notes: Dictionary = c.told
			await Kit.steps(self, 40)
			f.teleport(foot_of(f) + coin.way.cross(UP) * aside.z, true)
			await Kit.steps(self, 10)
			var was := f.torso.global_position
			await Kit.steps(self, HZ * 2)
			t.check(not notes.has("swept") and (f.torso.global_position - was).slide(UP).length() < 0.6, "one metre aside: untouched, %s" % [notes.keys()])
		await Kit.close(self, m)


func test_who_hits_the_coin_sends_it_back_and_who_hits_the_flat_lays_it_down() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m, 8.0, 5.0)
	var b := await _tea(m)
	var c := await _bolt(m, true, m.wizard(1).f.torso.global_position + Vector3.LEFT * 2.6)
	if c == null:
		await Kit.close(self, m)
		return
	m.wizard(1).f.teleport(MID + Vector3(4.0, 0, 2.2), true)
	var coin := _coin(c)
	var notes: Dictionary = c.told
	if t.check(await until(HZ * 4, func() -> bool: return notes.has("coin")), "it rings"):
		await Kit.steps(self, 30)
		var at := coin.at
		b.struck(b.global_transform * Vector3(0, 0.8, 0), 45.0, Vector3(-1, 0, 0.0))
		t.check(notes.has("sent") and not b.broken, "sent off: %s" % [notes.keys()])
		await Kit.steps(self, 36)
		var gone := (coin.at - at).slide(UP)
		t.check(gone.length() > 1.0 and gone.normalized().x < -0.95, "along the blow: %s" % gone)
		t.check(absf(gone.length() / 0.3 - 5.0) < 0.6, "at %.1f m/s" % (gone.length() / 0.3))
	await Kit.close(self, m)
	m = await lab_match(BOOK[ID])
	await lane(m, 9.0, 5.0)
	b = await _tea(m)
	c = await _bolt(m)
	if c != null:
		coin = _coin(c)
		notes = c.told
		await until(HZ, func() -> bool: return coin.state == Coin.RUN)
		b.struck(b.global_transform * Vector3(0, 0.85, 0), 45.0, -b.global_basis.y.normalized())
		t.check(notes.has("toppled"), "felled")
		t.check(await until(HZ, func() -> bool: return notes.has("lies")), "and it lies")
		t.check(not b.broken and absf(b.global_basis.y.y) > 0.99 and b.collision_layer == VoxelPart.LAYER_WORLD, "whole, as cover")
	await Kit.close(self, m)


func test_braced_he_only_staggers_and_a_ward_holds_it() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m, 8.0, 5.0)
	var b := await _tea(m)
	var f := m.wizard(1).f
	m.court.add_wood_screen(foot_of(f) + Vector3(0.52, 0, 0), PI * 0.5)
	var c := await _bolt(m)
	if c != null:
		var notes: Dictionary = c.told
		var most := 0.0
		for i in HZ * 2:
			m.wizard(1)._stance["crouch"] = true
			await Kit.steps(self, 1)
			if notes.has("swept"):
				most = maxf(most, Knockback.com_velocity(f).slide(UP).length())
				if notes.has("coin"):
					break
		t.check(notes.has("braced") and most < 1.5, "braced: %.2f m/s, %s" % [most, notes.keys()])
		t.check(f.state == "stand", "on his feet")
	await Kit.close(self, m)
	m = await lab_match(BOOK[ID])
	await lane(m, 8.0, 5.0)
	b = await _tea(m)
	f = m.wizard(1).f
	c = await _bolt(m)
	if c != null:
		var notes: Dictionary = c.told
		m.inputs[1].press(1 - m.inputs[1].wand_hand())
		var held := [false]
		for i in HZ * 3:
			held[0] = held[0] or DuelWard.held(m.wizard(1))
			await Kit.steps(self, 1)
		t.check(held[0] and notes.has("ward") and not notes.has("swept") and f.state == "stand", "a Ward holds it: %s %s" % [notes.keys(), f.state])
	await Kit.close(self, m)


func test_when_to_cast_it() -> void:
	var m := await duel({"foe": "bot", "bot_tier": 5})
	await lane(m, 8.1, 5.0)
	if t.check(await until(HZ, func(): return m.bot._pairs != null), "book ready"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1), m.casters[1])
		var foe := {"pos": me.pos + Vector3.LEFT * 8.6, "vel": Vector3.ZERO, "slot": 0, "airborne": false, "down": false, "drawing": false, "ward": false}
		var offer := func() -> String:
			for row: Dictionary in m.bot._pairs.reasons(me, foe):
				if row.pair == ORDER:
					return row.form
			return ""
		t.eq(offer.call(), "bolt", "far and still")
		foe.ward = true
		t.eq(offer.call(), "", "not on a ward")
		foe.ward = false
		foe.pos = me.pos + Vector3.LEFT * 5.0
		t.eq(offer.call(), "bolt", "near")
		foe.pos = me.pos + Vector3.LEFT * 2.13
		t.eq(offer.call(), "nova", "close")
	await Kit.close(self, m)


## In the halls as they stand, uncleared: from both seats' places a table comes (the hall's or its own), and it ends whole or in
## pieces, never in a wall or in a man. In a ranked room nothing of the hall's has moved.
func test_in_every_hall() -> void:
	var took := 0
	var swept := 0
	for arena: String in preload("res://scripts/duel/duel_arenas.gd").SOCIAL:
		var m := await lab_match(BOOK[ID], {"arena": arena})
		for z: float in [0.0, 2.6, -2.6, 4.0, -4.0, 1.3, -1.3]:
			for i in 2:
				m.wizard(i).f.teleport(Vector3((i - 0.5) * 8.0, 0.0, z), true)
			await Kit.steps(self, 2)
			var w: Whole = Whole.of(m.court)
			var q := PhysicsShapeQueryParameters3D.new()
			q.shape = SphereShape3D.new()
			(q.shape as SphereShape3D).radius = 0.35
			q.transform.origin = Vector3(-3.6, 0.9, z)
			q.motion = Vector3(7.2, 0, 0)
			q.collision_mask = VoxelPart.LAYER_WORLD
			if m.court.get_world_3d().direct_space_state.cast_motion(q)[0] > 0.99:
				print(arena, " lane at z ", z, " tables ", w.find(m.wizard(0).f.torso.global_position, 8.0).map(func(b: Breakable) -> String: return "%s %s" % [b.model, b.global_position.snappedf(0.1)]))
				break
		await Kit.steps(self, 40)
		print(arena, " he ", m.wizard(0).f.torso.global_position.snappedf(0.1), " foe ", m.wizard(1).f.torso.global_position.snappedf(0.1), " tables ", Whole.of(m.court).find(m.wizard(0).f.torso.global_position, 9.0).map(func(b: Breakable) -> String: return "%s %s" % [b.model, b.global_position.snappedf(0.1)]))
		var c := await cast_pair(m, BOOK[ID], "bolt", m.wizard(1).f.torso.global_position)
		if t.check(c != null, arena + ": drawn and paid"):
			var notes: Dictionary = c.told
			var b := instance_from_id(int(notes.get("stands", 0))) as Breakable
			t.check(b != null, arena + ": a table stands up, %s" % [notes.keys()])
			await until(HZ * 7, func() -> bool: return notes.has("lies") or notes.has("broken"))
			took += int(notes.has("hall"))
			swept += int(notes.has("swept"))
			print(arena, ": ", notes.keys(), " ", b.model if is_instance_valid(b) else "")
			if is_instance_valid(b) and not b.broken:
				var h := Whole.Held.new()
				h.b = b
				Whole.measure(h)
				var w: Whole = Whole.of(m.court)
				t.check(w.touching(h, b.global_transform, VoxelPart.LAYER_WORLD | VoxelPart.LAYER_BODY, [b.get_rid()], 1, 0.04).is_empty(), arena + ": it lies free")
		await Kit.close(self, m)
	t.check(took >= 5, "the hall's own table in %d of 7 (the graveyard has coffins, the market stalls)" % took)
	t.check(swept >= 4, "it reached him in %d of 7" % swept)


## It claps down where it rang, in every hall, and at no step does it leap.
func test_the_clap_stays_where_it_rang() -> void:
	for arena: String in preload("res://scripts/duel/duel_arenas.gd").SOCIAL:
		var m := await lab_match(BOOK[ID], {"arena": arena})
		await lane(m, 7.0, 5.0)
		await _tea(m)
		var c := await _bolt(m)
		if c == null:
			await Kit.close(self, m)
			continue
		var coin := _coin(c)
		var h: Whole.Held = coin.h
		var notes: Dictionary = c.told
		await until(HZ * 7, func() -> bool: return notes.has("clapped") or not h.alive())
		if t.check(h.alive(), arena + ": whole at its clap"):
			var at := h.middle()
			var last := at
			var fast := 0.0
			for i in HZ:
				await Kit.steps(self, 1)
				if not h.alive():
					break
				fast = maxf(fast, (h.middle() - last).length() * HZ)
				last = h.middle()
			var far := (last - at).slide(UP).length()
			print("CLAP ", arena, " ", snappedf(far, 0.001), " m, ", snappedf(fast, 0.01), " m/s ", h.row.get("met"))
			t.check(h.alive() and h.state == Whole.LIES, arena + ": it lies")
			t.check(fast < 3.0, "%s: no leap, %.1f m/s, %.2f m" % [arena, fast, far])
		await Kit.close(self, m)


## A good bot sees the coin beside him and strikes it back at who sent it.
func test_a_bot_strikes_the_coin() -> void:
	var m := await duel({"foe": "bot", "bot_tier": 5})
	await lane(m, 7.0, 5.0)
	if t.check(await until(HZ, func(): return m.bot._pairs != null), "book ready"):
		m.bot.set_physics_process(false)
		var w: Whole = Whole.of(m.court)
		var me := BotEyes.self_state(m.wizard(1), m.casters[1])
		var foe := {"pos": m.wizard(0).f.torso.global_position, "vel": Vector3.ZERO, "slot": 0}
		t.check(not m.bot._pairs.coin(me, foe).is_finite(), "none yet")
		var c := await cast_pair(m, BOOK[ID], "bolt", m.wizard(1).f.torso.global_position + Vector3.LEFT * 2.0)
		if t.check(c != null and _coin(c) != null, "cast"):
			var coin := _coin(c)
			coin.at = foot_of(m.wizard(1).f) + Vector3.LEFT * 1.6
			coin.ring()
			await Kit.steps(self, 4)
			t.check(not m.bot._pairs.coin(me, foe).is_finite(), "he has not seen it yet")
			await Kit.steps(self, int(HZ * (float(m.bot.brain.rank.reaction_s) + 0.1)))
			var at: Vector3 = m.bot._pairs.coin(me, foe)
			print("COIN ", coin.state, " t ", coin.t, " at ", coin.at, " me ", me.pos, " foe ", foe.pos, " held ", w.held.size(), " react ", m.bot.brain.rank.reaction_s, " ", c.told.keys())
			t.check(at.is_finite() and at.distance_to(coin.h.middle()) < 0.01, "then he aims at it: %s" % at)
			foe.pos = me.pos + Vector3.RIGHT * 6.0
			t.check(not m.bot._pairs.coin(me, foe).is_finite(), "not when his foe is on the other side")
			t.check(w.held.size() == 1, "one thing")
	await Kit.close(self, m)


func test_ranked_it_moves_nothing_of_the_halls() -> void:
	var m := await duel()
	m.opts.ranked = true
	await Kit.steps(self, 2)
	var was := {}
	for b: Breakable in Breakable.all:
		was[b] = b.global_transform
	var c := await cast_pair(m, BOOK[ID], "bolt", m.wizard(1).f.torso.global_position)
	if t.check(c != null, "drawn and paid"):
		var notes: Dictionary = c.told
		t.check(notes.has("own") and not notes.has("hall"), "its own: %s" % [notes.keys()])
		await until(HZ * 7, func() -> bool: return notes.has("lies") or notes.has("broken"))
		var moved := 0
		for b: Variant in was:
			moved += int(is_instance_valid(b) and not (was[b] as Transform3D).is_equal_approx(b.global_transform))
		t.eq(moved, 0, "the hall's things")
		var own := instance_from_id(int(notes.own)) as Breakable
		if notes.has("lies"):
			await Kit.steps(self, int(HZ * (float(Whole.cfg().own_s) - 1.0)))
			t.check(is_instance_valid(own) and not own.broken, "its own lies there as cover")
			await Kit.steps(self, int(HZ * 1.5))
			t.check(not is_instance_valid(own) or own.broken, "and is gone six seconds after it lay")
	m.opts.ranked = false
	await Kit.close(self, m)
