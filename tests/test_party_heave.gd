extends "res://tests/party_furniture_kit.gd"
## Lifting and throwing the social rooms' furniture (PartyHeave, party.heave; Guy's own idea). Every lift is a real solid Bolt,
## the thrower's look an ordinary aim packet, the flight and the break the game's own. Nothing sets a speed or a contact.
const Heave := preload("res://scripts/duel/party_heave.gd")
const NEVER_S := 3.4
const FOE := Vector3(5.0, 0, 0.9)
const ME := Vector3(-5.0, 0, 1.2)   # (the lanes to the table and from it to him pass between column and low wall)


static func _heave(m: DuelMatch) -> Heave:
	return m.court.get_node_or_null(^"PartyHeave")


## The tea table in the middle of the courtyard's south side.
static func _table(m: DuelMatch) -> Breakable:
	return _piece(m, "party_tea")


static func _piece(m: DuelMatch, model: String) -> Breakable:
	for b: Breakable in Breakable.all:
		if m.court.is_ancestor_of(b) and b.model == model and b.global_position.z > 3.0:
			return b
	return null


func _open(o := {}) -> DuelMatch:
	Tuning.entry("party.first_s").value = 80.0
	var m := await _room(o)
	m.court.get_node("PartyRules").set_physics_process(false)
	m.wizard(0).f.teleport(ME)
	m.wizard(1).f.teleport(FOE)
	await Kit.steps(self, 220)   # (past opening_s)
	return m


func _look(m: DuelMatch, slot: int, at: Vector3) -> void:
	var cam: MagisterCam = m.cams[slot]
	var d := at - cam.global_position
	cam.yaw = atan2(d.x, d.z)
	cam.pitch = atan2(d.y, Vector2(d.x, d.z).length())


func _bolt(m: DuelMatch, b: Breakable, o := {}) -> void:
	var mid := b.global_position + Vector3.UP * float(b.call(&"tall")) * 0.9
	var w := m.wizard(int(o.get("slot", 0)))
	var from: Vector3 = mid + (w.f.torso.global_position - mid).normalized() * 1.3
	var spec := {"school": "telekinesis", "caster": w.f, "from": from, "to": mid, "size": 2, "charge": 2.0, "cast": 810000 + _heave(m).log.size() + 50 * m.round_i}
	spec.merge(o, true)
	SpellPhysics.bolt(spec)
	await Kit.steps(self, 1)


## From the Bolt until the thing is no more in the air, the thrower looking at `at` (a Callable or a place).
func _throw_it(m: DuelMatch, b: Breakable, at: Variant, o := {}, ticks := 420) -> Dictionary:
	var h := _heave(m)
	var n := h.log.size()
	await _bolt(m, b, o)
	for i in ticks:
		_look(m, int(o.get("slot", 0)), at.call() if at is Callable else at)
		await Kit.steps(self, 1)
		if h.log.size() > n and h.held.is_empty():
			break
	return h.log[n] if h.log.size() > n else {}


func test_it_rises_flies_bursts_and_he_who_is_hit_is_hurt_there_and_gets_up() -> void:
	var m := await _open()
	var f := m.wizard(1).f
	var b := _table(m)
	t.check(b != null and _heave(m) != null, "a table in the court and somebody to lift it")
	var joints := f.parts.filter(func(p: VoxelPart) -> bool: return is_instance_valid(p) and not p.severed).size()
	var top := [0.0]
	var h := _heave(m)
	h.told.connect(func(_b: Breakable, phase: String, _s: int, _at: Vector3, _y: float, _v: Vector3) -> void:
		if phase == "throw":
			top[0] = b.global_position.y)
	var e := await _throw_it(m, b, func() -> Vector3: return f.torso.global_position)
	print("   thrown ", e)
	t.check(e.get("met") == "man" and e.get("man") == 1, "it meets him: %s" % [e.get("met")])
	t.check(top[0] > 0.8 and top[0] < 1.0, "it hung %.2f m up" % top[0])
	t.check(float(e.mps) >= 4.0 and float(e.mps) <= 9.01 and float(e.s) > 0.9 and float(e.s) < 3.5, "%.1f m/s, %.2f s from grip to burst" % [e.mps, e.s])
	t.check(not is_instance_valid(b) or b.broken, "and comes apart on him")
	t.eq(f.state, "down", "he is off his feet")
	await Kit.steps(self, 8)
	var log_ := m.court.knock.crash.log
	t.check(not log_.is_empty() and log_[0].part == e.part and log_[0].took > 0, "voxels gone where it met him: %s" % [log_.map(func(w): return [w.part, w.took, snappedf(w.J, 0.1)])])
	var up := -1
	for i in 600:
		await Kit.steps(self, 1)
		if f.state == "stand":
			up = i
			break
	t.check(up > 0 and up / 120.0 < NEVER_S, "on his feet %.2f s later" % (up / 120.0))
	t.check(f.alive and f.parts.filter(func(p: VoxelPart) -> bool: return is_instance_valid(p) and not p.severed).size() == joints, "alive and whole")
	await Kit.close(self, m)


func test_where_it_goes_is_read_once_and_he_who_steps_aside_is_missed() -> void:
	var m := await _open()
	var h := _heave(m)
	var f := m.wizard(1).f
	var b := _table(m)
	var v := [Vector3.ZERO]
	h.told.connect(func(_b: Breakable, phase: String, _s: int, _at: Vector3, _y: float, v_: Vector3) -> void:
		if phase == "throw":
			v[0] = v_)
	await _bolt(m, b)
	for i in 300:
		await Kit.steps(self, 1)
		_look(m, 0, f.torso.global_position if v[0] == Vector3.ZERO else Vector3(0, 1, 9))
		if v[0] != Vector3.ZERO and f.global_position.y < 50.0 and not f.has_meta(&"stepped"):
			f.set_meta(&"stepped", true)
			f.teleport(FOE + Vector3(0.8, 0, -2.8))
		if i > 30 and h.held.is_empty():
			break
	var e: Dictionary = h.log[-1] if not h.log.is_empty() else {"met": "nothing", "at": Vector3.ONE, "launch": Vector3.ZERO}
	var way := (e.at as Vector3) - (e.launch as Vector3)
	t.check(absf(wrapf(atan2(way.x, way.z) - atan2(v[0].x, v[0].z), -PI, PI)) < 0.15, "it flies as it was said, wherever he looks after")
	t.check(e.met != "man" and f.alive and f.state == "stand", "met %s, he stands" % e.met)
	t.check(m.court.knock.crash.log.is_empty(), "and nobody is hurt")
	await Kit.close(self, m)


## The greenhouse's sign hangs between the lens and his back here: what he looks at is the man before him, not the board behind.
func test_a_sign_behind_his_back_does_not_turn_it_round() -> void:
	var m := await _open({"arena": "greenhouse"})
	var b := _table(m)
	m.wizard(0).f.teleport(Vector3(-0.9, 0, 4.2))
	m.wizard(1).f.teleport(Vector3(-5.2, 0, 5.5))
	await Kit.steps(self, 90)
	var him := m.wizard(1).f.torso.global_position
	var me := m.wizard(0).f.torso.global_position
	var high := 0.0
	var behind := false
	for i in 30:   # (how high he has to look for the board to come before the lens)
		_look(m, 0, him + Vector3.UP * high)
		await Kit.steps(self, 1)
		behind = (m.casters[0].aim_at().point as Vector3).x > me.x - 0.1
		if behind:
			break
		high += 0.15
	t.check(behind, "the board is what the lens meets first, looking %.2f m over him" % high)
	var row := await _throw_it(m, b, him + Vector3.UP * high)
	var way: Vector3 = ((row.get("aim", me) as Vector3) - me).slide(Vector3.UP).normalized()
	t.check(way.dot((him - me).slide(Vector3.UP).normalized()) > 0.9, "and the table still goes where he looks: %s" % row)
	await Kit.close(self, m)


func test_what_it_refuses_it_shows_and_strikes_as_ever() -> void:
	var m := await _open()
	var h := _heave(m)
	var b := _piece(m, "party_study")
	var said := []
	h.told.connect(func(_b: Breakable, phase: String, _s: int, _at: Vector3, _y: float, _v: Vector3) -> void: said.append(phase))
	var hp := b.hp
	var e := await _throw_it(m, b, FOE, {"J": 9.0}, 60)
	t.eq(e.get("refused"), "heavy", "a small drawing does not lift a cabinet")
	t.check(said == ["refuse"] and b.hp < hp and h.held.is_empty(), "said, and an ordinary blow: %.1f of %.1f" % [b.hp, hp])
	m.clock = 1.0
	t.eq((await _throw_it(m, b, FOE, {}, 20)).get("refused"), "opening", "not in the first seconds")
	m.clock = 5.0
	await Kit.close(self, m)
	m = await _open()
	h = _heave(m)
	b = _table(m)
	m.court.matter.set_physics_process(false)
	var pid := b.pid   # (refused, it is an ordinary strong Bolt: the table may be gone after it)
	m.court.matter.surface.fires[pid] = {"body": b, "time": 0.0}
	t.eq((await _throw_it(m, b, FOE, {}, 20)).get("refused"), "burning", "not while it burns")
	m.court.matter.surface.fires.erase(pid)
	await Kit.close(self, m)
	m = await _open()
	h = _heave(m)
	b = _table(m)
	m.wizard(0).f.teleport(b.global_position + Vector3.UP * 0.93)
	await Kit.steps(self, 60)
	await _bolt(m, b, {"from": b.global_position + Vector3(0, 0.86, 1.9), "to": b.global_position + Vector3(0, 0.86, 0)})
	await Kit.steps(self, 20)
	t.eq(h.log[-1].get("refused") if not h.log.is_empty() else null, "on it", "not the one he stands on")
	await Kit.close(self, m)


func test_one_each_and_two_in_the_air() -> void:
	var m := await _open({"arena": "lake", "players": 4})
	var h := _heave(m)
	var all := Breakable.all.filter(func(b: Breakable) -> bool: return m.court.is_ancestor_of(b) and b.is_in_group(Heave.GROUP))
	var one: Breakable = all[0]
	await _bolt(m, one)
	await Kit.steps(self, 12)
	t.eq(h.held.size(), 1, "the first is up")
	await _bolt(m, all[1])
	await Kit.steps(self, 12)
	t.eq(h.log[-1].get("refused"), "one each", "he has one")
	await _bolt(m, all[2], {"slot": 1})
	await Kit.steps(self, 12)
	t.eq(h.held.size(), 2, "another's is up beside it")
	await _bolt(m, all[3], {"slot": 2})
	await Kit.steps(self, 12)
	t.eq(h.log[-1].get("refused"), "room", "and no third")
	await Kit.close(self, m)


func test_a_ward_stops_it_at_a_price() -> void:
	var m := await _open()
	var f := m.wizard(1).f
	var w := DuelWard.of(m.wizard(1))
	var b := _table(m)
	_look(m, 1, ME + Vector3.UP * 1.2)
	m.wizard(1).face_yaw = m.cams[1].yaw
	w.press(true)
	await Kit.steps(self, 20)
	var hp := w.hp
	t.check(w.up, "his Ward is up")
	var e := await _throw_it(m, b, func() -> Vector3:
		_look(m, 1, ME + Vector3.UP * 1.2)
		return f.torso.global_position)
	t.eq(e.get("answer"), "ward", "it breaks on the pane (met %s)" % [e.get("met")])
	t.check(w.hp < hp - 20.0, "the Ward paid: %.0f to %.0f" % [hp, w.hp])
	t.check(m.court.knock.crash.log.is_empty() and f.alive and f.state == "stand", "he is not hurt and stands")
	await Kit.close(self, m)


func test_the_hand_opens_and_it_stands_again() -> void:
	for how: String in ["ward", "feet"]:
		var m := await _open()
		var h := _heave(m)
		var b := _table(m)
		var hp := b.hp
		await _bolt(m, b)
		await Kit.steps(self, 40)
		t.eq(h.held.size(), 1, "held")
		if how == "ward":
			DuelWard.of(m.wizard(0)).press(true)
		else:
			m.wizard(0).f.fall(0.6, true)
		for i in 120:
			await Kit.steps(self, 1)
			if h.held.is_empty():
				break
		t.eq(h.log[-1].get("met"), "drop", "%s: the hand opens" % how)
		t.check(is_instance_valid(b) and not b.broken and absf(b.global_position.y) < 0.03 and b.global_basis.y.y > 0.999, "it stands where it came down")
		t.check(b.hp > hp * 0.8 and b.collision_layer == VoxelPart.LAYER_WORLD, "nearly whole: %.1f of %.1f" % [b.hp, hp])
		# The floor it left is not its floor any more, the one it stands on is (here the same flagstone).
		await Kit.steps(self, 30)
		var tile := m.court.block_at(b.global_position, ["floor"])
		if tile != null:
			tile.struck(tile.global_position, 4000.0, Vector3.DOWN)
			await Kit.steps(self, 6)
			t.check(not is_instance_valid(b) or b.broken, "and goes with the flagstone under it")
		await Kit.close(self, m)


func test_the_floor_goes_from_under_a_lifted_one() -> void:
	var m := await _open()
	var h := _heave(m)
	var b := _table(m)
	await _bolt(m, b)
	await Kit.steps(self, 30)
	var tile := m.court.block_at(b.global_position, ["floor"])
	t.check(tile != null, "a flagstone")
	tile.struck(tile.global_position, 4000.0, Vector3.DOWN)
	await Kit.steps(self, 3)
	t.check(tile == null or not is_instance_valid(tile) or tile.broken, "gone")
	t.check(not b.broken and h.held.size() == 1, "it hangs on all the same")
	await Kit.close(self, m)


func test_shot_in_the_air_it_breaks_there() -> void:
	var m := await _open()
	var h := _heave(m)
	var b := _table(m)
	await _bolt(m, b)
	await Kit.steps(self, 50)
	t.check(h.held.size() == 1 and b.global_position.y > 0.6, "it hangs")
	var mid := b.global_position + Vector3.UP * 0.86
	SpellPhysics.bolt({"school": "earth", "caster": m.wizard(1).f, "from": mid + Vector3(1.4, 0, 0), "to": mid, "size": 1, "charge": 1.0, "cast": 820001})
	await Kit.steps(self, 20)
	t.check(not is_instance_valid(b) or b.broken, "one ordinary Bolt is enough")
	t.check(h.held.is_empty() and h.log[-1].get("met") == "shot", "and nobody throws it")
	t.check(m.wizard(0).f.alive and m.wizard(1).f.alive, "both alive")
	await Kit.close(self, m)


## Every refusal is seen on the thing, also when the ordinary blow after it breaks the thing in the same step.
func test_a_refusal_is_shown_on_the_thing_even_if_it_breaks_of_the_blow() -> void:
	var m := await _open()
	var h := _heave(m)
	h.view = Heave.View.new()
	h.add_child(h.view)
	var b := _table(m)
	var mid := b.global_position + Vector3.UP * float(b.call(&"tall")) * 0.5
	m.clock = 1.0
	await _bolt(m, b, {"charge": 2.5})
	await Kit.steps(self, 6)
	t.eq(h.log[-1].get("refused") if not h.log.is_empty() else null, "opening", "refused")
	t.check(not is_instance_valid(b) or b.broken, "and broken by the blow")
	await get_tree().process_frame
	var rings := h.view.get_children().filter(func(r: Node) -> bool: return r is Heave.View.Ring)
	if t.eq(rings.size(), 1, "one ring"):
		var at: Vector3 = rings[0].belt.global_position
		t.check(rings[0].state == "refuse" and Vector2(at.x - mid.x, at.z - mid.z).length() < 0.05 and absf(at.y - mid.y) < 0.6, "round the thing: at %s, it stood at %s" % [at, mid])
	await Kit.close(self, m)


## He stands on it when the hand opens: he rides it down.
func test_who_stands_on_it_rides_it_down() -> void:
	for arena: String in ["courtyard", "greenhouse", "lake"]:
		var m := await _open({"arena": arena})
		var h := _heave(m)
		var f := m.wizard(1).f
		var all := Breakable.all.filter(func(x: Breakable) -> bool: return m.court.is_ancestor_of(x) and x.is_in_group(Heave.GROUP))
		all.sort_custom(func(x: Breakable, y: Breakable) -> bool: return float(x.call(&"tall")) < float(y.call(&"tall")))
		var b: Breakable = all[0]
		var tall: float = b.call(&"tall")
		f.teleport(b.global_position + Vector3.UP * (tall + 0.03), true)
		m.wizard(0).f.teleport(b.global_position - b.global_position.slide(Vector3.UP).normalized() * 2.6)
		await Kit.steps(self, 90)
		print("   ", arena, " ", b.model, " at ", b.global_position, " he ", f.state, " at ", f.torso.global_position, " thrower ", m.wizard(0).f.torso.global_position)
		await _bolt(m, b)
		await Kit.steps(self, 50)
		if not t.eq(h.held.size(), 1, arena + ": held"):
			print("   ", h.log)
			await Kit.close(self, m)
			continue
		t.check(f.state == "stand" and f.torso.global_position.y > b.global_position.y + tall + 0.4, arena + ": and he is up there with it")
		DuelWard.of(m.wizard(0)).press(true)
		var fast := 0.0
		for i in 200:
			await Kit.steps(self, 1)
			fast = maxf(fast, Knockback.com_velocity(f).slide(Vector3.UP).length())
		print("   ", arena, " ", b.model if is_instance_valid(b) else "gone", " ", h.log[-1], " he ", f.state, " sideways at most ", fast)
		t.check(fast < 1.6, "%s: nothing flings him: %.2f m/s" % [arena, fast])
		t.check(h.log[-1].get("met") == "drop" and not h.log[-1].get("felled", false), "%s: it came down with him: %s" % [arena, h.log[-1].get("met")])
		t.check(is_instance_valid(b) and not b.broken and absf(b.global_position.y) < 0.05 and b.collision_layer == VoxelPart.LAYER_WORLD, arena + ": and stands")
		t.check(f.alive and m.court.knock.crash.log.is_empty(), arena + ": unhurt")
		await Kit.close(self, m)


## A thing that has hardly begun to fall moves aside whom it touches, and no more.
func test_coming_down_slowly_it_only_moves_him_aside() -> void:
	var m := await _open()
	var h := _heave(m)
	var f := m.wizard(1).f
	var b := _table(m)
	await _bolt(m, b)
	await Kit.steps(self, 50)
	t.eq(h.held.size(), 1, "held")
	var half := 0.0
	for box: Array in b.call(&"boxes"):
		half = maxf(half, absf((box[1] as Vector3).z) + (box[0] as Vector3).z * 0.5)
	f.teleport(b.global_position * Vector3(1, 0, 1) + b.global_basis.z * (half + 0.1))
	await Kit.steps(self, 3)
	h._drop(h.held.values()[0], "hand")
	var met := 0
	for i in 200:
		for s: Heave.Thing in h.held.values():
			met = maxi(met, s.brushed.size())
		await Kit.steps(self, 1)
	print("   ", h.log[-1], " he ", f.state)
	t.eq(met, 1, "it touched him")
	t.check(f.state == "stand" and not h.log[-1].get("felled", false) and m.court.knock.crash.log.is_empty(), "he keeps his feet")
	t.check(not b.broken and absf(b.global_position.y) < 0.05 and b.collision_layer == VoxelPart.LAYER_WORLD, "it stands, and is solid again")
	await Kit.close(self, m)


## The Bolt comes in when its caster has his Ward up, or is off his feet: no hand, no hold, and the place of the thing stays a number.
func test_a_bolt_without_a_hand_behind_it_takes_no_hold() -> void:
	for how: String in ["ward", "feet"]:
		var m := await _open()
		var h := _heave(m)
		var b := _table(m)
		if how == "ward":
			DuelWard.of(m.wizard(0)).press(true)
			await Kit.steps(self, 20)
		else:
			m.wizard(0).f.fall(0.6, true)
			await Kit.steps(self, 4)
		await _bolt(m, b, {"J": 6.0})
		var sane := true
		for i in 20:
			sane = sane and (not is_instance_valid(b) or b.global_transform.is_finite())
			await Kit.steps(self, 1)
		t.check(h.log.size() == 1 and h.log[0].get("refused") == "hand" and h.held.is_empty(), "%s: refused, %s" % [how, h.log])
		t.check(sane, how + ": and it stands at a place that is one")
		await Kit.close(self, m)
	var s := Heave.Thing.new()
	s.phase = Heave.DROP
	var h2 := Heave.new()
	t.check(h2._pose(s).is_finite(), "nor is a fall of no height a division by nothing")
	h2.free()


func test_a_second_bolt_on_a_held_thing_is_answered_and_breaks_it() -> void:
	var m := await _open()
	var h := _heave(m)
	var b := _table(m)
	await _bolt(m, b)
	await Kit.steps(self, 40)
	var said := []
	h.told.connect(func(_b: Breakable, phase: String, slot: int, _at: Vector3, _y: float, _v: Vector3) -> void: said.append([phase, slot]))
	await _bolt(m, b, {"slot": 1})
	await Kit.steps(self, 12)
	t.check(said.has(["refuse", 1]) and h.log[-1].get("refused") == "held", "his Bolt is seen to arrive: %s" % [said])
	t.check(not is_instance_valid(b) or b.broken, "and it breaks")
	await Kit.close(self, m)


class Lock extends RefCounted:
	func defend_prop(_b: Breakable, _J: float) -> bool:
		return true


## What keeps its own matter whole (an alchemist's lock) does not hang in the air where it struck: it falls and stands.
func test_what_does_not_break_of_its_own_blow_falls() -> void:
	var m := await _open()
	var h := _heave(m)
	var b := _table(m)
	await _bolt(m, b)
	b.set_meta(&"transmute_locked", Lock.new())
	for i in 420:
		_look(m, 0, FOE + Vector3(0, 1.1, 3.5))
		await Kit.steps(self, 1)
		if i > 30 and h.held.is_empty():
			break
	await Kit.steps(self, 60)
	print("   ", h.log[-1], " at ", b.global_position)
	t.check(h.log[-1].get("why") == "whole", "it held out against its own blow")
	t.check(not b.broken and h.held.is_empty() and absf(b.global_position.y) < 0.05 and b.global_basis.y.y > 0.99 and b.collision_layer == VoxelPart.LAYER_WORLD, "it stands on the floor")
	await Kit.close(self, m)


## A head, a trunk and a leg, over and over: no number of tables kills him or takes a part of him.
func test_it_never_kills() -> void:
	var m := await _open({"round_s": 200.0, "final_test_at_s": 199.0})
	var h := _heave(m)
	var f := m.wizard(1).f
	var s := Heave.Thing.new()
	s.slot = 0
	s.kg = 83.0
	s.phase = Heave.FLY
	s.v = Vector3(8.0, 0, 0)
	for n in 12:
		for i in 500:
			if not is_instance_valid(f) or f.state == "stand" and not Knockback.guarded(f):
				break
			await Kit.steps(self, 1)
		if not is_instance_valid(f) or not f.alive:
			break
		var part: VoxelPart = f.by_name[["head", "torso", "thighL"][n % 3]]
		s.row = {}
		h._strike(s, f, [part, f.torso], Heave._spot(part, Vector3.RIGHT), Vector3.RIGHT)
		await Kit.steps(self, 12)
		if not is_instance_valid(f) or not f.alive:
			break
		print("   blow ", n + 1, " legs ", snappedf(f.leg_func("L"), 0.01), " ", snappedf(f.leg_func("R"), 0.01), " at ", f.torso.global_position.snappedf(0.1), " ", s.row, " ", m.court.knock.crash.log.slice(-2).map(func(w): return [w.part, snappedf(w.J, 0.1), w.took]), " head ", f.by_name.head.function(), " torso ", f.torso.function(), " blood ", f.get("blood"))
	t.check(is_instance_valid(f) and f.alive, "alive after twelve of the heaviest")
	if not is_instance_valid(f):
		await Kit.close(self, m)
		return
	print("   twelve blows: ", m.court.knock.crash.log.map(func(w): return [w.part, snappedf(w.J, 0.1), w.took]), " head ", f.by_name.head.function(), " torso ", f.torso.function())
	t.check(f.parts.filter(func(p: VoxelPart) -> bool: return is_instance_valid(p) and p.severed).is_empty(), "and nothing is off")
	var up := -1
	for i in 900:
		if i % 40 == 0:
			print("   +", i, " ", f.state, " upright ", snappedf(f.torso.global_basis.y.y, 0.01), " legs ", snappedf(f.leg_func("L"), 0.01), " ", snappedf(f.leg_func("R"), 0.01), " can ", f.can_stand(), " at ", f.torso.global_position.snappedf(0.01), " parts ", ["thighL", "shinL", "thighR", "shinR"].map(func(n): return snappedf(f.by_name[n].function(), 0.01)), " rise ", snappedf(f.rise_t, 0.01), " ", snappedf(f.rise_stall, 0.01), " limp ", f.limp, " helped ", h._felled.map(func(e): return snappedf(e.fl.age, 0.01)), " flights ", m.court.knock.flights.size())
		if f.state == "stand":
			up = i
			break
		await Kit.steps(self, 1)
	t.check(up >= 0 and up / 120.0 < NEVER_S, "and he still gets up, %.2f s after the last" % (up / 120.0))
	await Kit.close(self, m)


## Three in a row behind one table: the first is struck, and the man who threw it is no exception when it comes down on him.
func test_one_man_a_thing_and_the_thrower_is_no_exception() -> void:
	var m := await _open({"arena": "lake", "players": 4})
	var h := _heave(m)
	var b: Breakable = Breakable.all.filter(func(x: Breakable) -> bool: return m.court.is_ancestor_of(x) and x.is_in_group(Heave.GROUP))[0]
	var s := Heave.Thing.new()
	s.b = b
	s.slot = 0
	s.phase = Heave.FLY
	h._measure(s)
	var mid := Vector3(0, 0.55, 0)
	s.c1 = mid
	s.v = Vector3(7.0, 2.0, 0)
	s.ring = null
	for i in 4:
		m.wizard(i).f.teleport([Vector3(0, 0, 6.5), Vector3(1.9, 0, -0.3), Vector3(1.9, 0, 0.35), Vector3(3.2, 0, 0)][i])
	await Kit.steps(self, 40)
	s.row = {"model": b.model, "met": "", "s": 0.0}
	h.held[b.get_instance_id()] = s
	b.collision_layer = Breakable.LAYER_RUBBLE
	for i in 120:
		await Kit.steps(self, 1)
		if h.held.is_empty():
			break
	t.eq(s.row.met, "man", "it meets a man")
	var fell := 0
	for i in 60:
		await Kit.steps(self, 1)
	for i in 4:
		fell += 1 if not h._felled.filter(func(e: Dictionary) -> bool: return e.f == m.wizard(i).f).is_empty() else 0
	t.eq(fell, 1, "one of the two side by side, nobody else")
	t.check(m.court.knock.crash.log.all(func(w: Dictionary) -> bool: return w.f.slot == s.row.man), "and one is hurt")
	var me := m.wizard(0).f
	var own := Heave.Thing.new()
	own.slot = 0
	own.kg = 40.0
	own.phase = Heave.FLY
	own.v = Vector3(7.0, 0, 0)
	h._strike(own, me, [me.torso], me.torso.global_position, Vector3.RIGHT)
	await Kit.steps(self, 12)
	t.check(own.row.get("felled", false) and me.alive, "the thrower falls by his own table like anybody")
	await Kit.close(self, m)


func test_the_same_twice() -> void:
	var seen := []
	for k in 2:
		var m := await _open()
		var e := await _throw_it(m, _table(m), FOE + Vector3.UP * 1.1)
		seen.append([e.get("met"), e.get("part"), e.get("s"), (e.get("at", Vector3.ZERO) as Vector3).snappedf(0.001)])
		print("   ", k, " ", e)
		await Kit.close(self, m)
	# (His own stance differs in the sixth digit from one court to the next: the solver's. So within one step of the clock.)
	t.check(seen[0].slice(0, 2) == seen[1].slice(0, 2) and absf(seen[0][2] - seen[1][2]) < 0.009 and (seen[0][3] as Vector3).distance_to(seen[1][3]) < 0.1, "the same throw comes out the same: %s and %s" % seen)


func test_a_guest_sees_the_same_throw_and_a_late_one_the_same_room() -> void:
	var m := await _open()
	var world := World.new()
	world.bind(m, true)
	var h := _heave(m)
	var b := _table(m)
	var index := world._props.find(b)
	var sent := []
	await _bolt(m, b)
	var path := {}
	for i in 420:
		_look(m, 0, FOE + Vector3.UP * 1.1)
		await Kit.steps(self, 1)
		for row: Array in world.drain():
			if row[0] in ["heave", "hit", "gone"]:
				sent.append([i, row])
		if h.held.has(b.get_instance_id() if is_instance_valid(b) else 0) and h.held.values()[0].phase == Heave.FLY:
			path[i] = b.global_position
		if h.held.is_empty() and i > 60:
			break
	await Kit.steps(self, 3)
	for row: Array in world.drain():
		if row[0] in ["heave", "hit", "gone"]:
			sent.append([430, row])
	var phases := sent.filter(func(r): return r[1][0] == "heave").map(func(r): return r[1][2])
	t.eq(phases, ["lift", "throw", "burst"], "three words on the wire")
	t.check(sent.size() < 12, "and little else: %d rows" % sent.size())
	# A second one: dropped, for the late guest.
	var other := _piece(m, "party_study")
	var far := world._props.find(other)
	m.wizard(0).f.teleport(other.global_position + Vector3(-2.6, 0, 1.0))
	await Kit.steps(self, 120)
	await _bolt(m, other, {"charge": 2.5})
	await Kit.steps(self, 40)
	m.wizard(0).f.fall(0.4, true)
	await Kit.steps(self, 120)
	world.drain()
	world.again()
	var late := world.drain().filter(func(r): return r[0] == "heave")
	t.check(late.size() == 1 and late[0][1] == far and late[0][2] == "drop", "who comes back is told where it stands: %s" % [late])
	var stands := other.global_transform if is_instance_valid(other) else Transform3D.IDENTITY
	await Kit.close(self, m)

	m = Kit.start(self, {"mode": "net", "party": true, "replica": true})
	await Kit.steps(self, 4)   # (the dressing joins the court at the end of its first frame)
	world = World.new()
	world.bind(m, false)
	Pose.new().freeze(m, 1)
	h = _heave(m)
	t.check(h != null and not m.court.solid.prop_grip.is_valid(), "a guest draws and decides nothing")
	t.check(index >= 0 and index < world._props.size(), "the same list of props: %d of %d" % [index, world._props.size()])
	if index >= world._props.size():
		await Kit.close(self, m)
		return
	b = world._props[index]
	var off := 0.0
	var k := 0
	for i in 440:
		while k < sent.size() and sent[k][0] <= i:
			t.check(world.apply(bytes_to_var(var_to_bytes([sent[k][1]]))), "row %s taken" % [sent[k][1][0]])
			k += 1
		await Kit.steps(self, 1)
		if path.has(i) and is_instance_valid(b) and not b.broken:
			off = maxf(off, b.global_position.distance_to(path[i]))
	t.check(off < 0.2, "on the same arc, at most %.3f m away" % off)
	t.check(not is_instance_valid(b) or b.broken, "broken here too")
	t.check(m.court.knock.record.is_empty() and m.court.knock.crash.log.is_empty() and world.drain().is_empty(), "and it strikes nobody here")
	t.check(world.apply(late), "the late guest's row")
	await Kit.steps(self, 4)
	t.check((world._props[far] as Breakable).global_transform.is_equal_approx(stands), "it stands where the host's does")
	var z := Vector3.ZERO
	for bad: Array in [["heave", far, "fly", 0, z, 0.0, z], ["heave", far, "lift", 9, z, 0.0, z], ["heave", far, "lift", 0, Vector3.INF, 0.0, z],
			["heave", far, "throw", 0, z, 9.0, z], ["heave", far, "throw", 0, z, 0.0, Vector3.ONE * 90.0], ["heave", 0, "lift", 0, z, 0.0, z], ["heave", far, "lift", 0, z, 0.0]]:
		t.check(not world.apply([bad]), "refused: %s" % [bad])
	await Kit.close(self, m)


func test_every_other_room_stays_as_it_was() -> void:
	for o: Dictionary in [{"mode": "net"}, {"mode": "net", "ranked": true}, {"mode": "net", "ranked": true, "party": true}, {"mode": "net", "teams": true, "party": true, "players": 4, "arena": "lake", "dedicated": true}, {"coop": true, "arena": "lake"}]:
		var m := Kit.start(self, o)
		await Kit.wait_phase(self, m, "bow", 600)
		t.check(_heave(m) == null and not m.court.solid.prop_grip.is_valid(), "nobody lifts anything: %s" % [o])
		t.check(Breakable.all.filter(func(b: Breakable) -> bool: return m.court.is_ancestor_of(b) and b.is_in_group(Heave.GROUP)).is_empty() or m.opts.party, "and no furniture")
		if o.get("mode") == "net":
			var world := World.new()
			world.bind(m, false)
			t.check(not world.apply([["heave", 0, "lift", 0, Vector3.ZERO, 0.0, Vector3.UP]]), "nor does the wire take such a word")
		await Kit.close(self, m)


func test_every_piece_stands_free_in_every_social_room() -> void:
	for arena: String in Arenas.SOCIAL:
		for n: int in [2, 3, 4]:
			if n > 2 and not arena in Arenas.GROUP:
				continue
			var m := Kit.start(self, {"mode": "net", "party": true, "dedicated": true, "arena": arena, "players": n})
			await Kit.wait_phase(self, m, "bow", 600)
			var all := Breakable.all.filter(func(b: Breakable) -> bool: return m.court.is_ancestor_of(b) and b.is_in_group(Heave.GROUP))
			var into := []
			for b: Breakable in all:
				for cs: Node in b.get_children():
					if cs is CollisionShape3D:
						var q := PhysicsShapeQueryParameters3D.new()
						q.shape = cs.shape
						q.transform = cs.global_transform.translated(Vector3.UP * 0.02)
						q.collision_mask = VoxelPart.LAYER_WORLD | VoxelPart.LAYER_BODY
						q.exclude = [b.get_rid()]
						for r: Dictionary in m.court.get_world_3d().direct_space_state.intersect_shape(q):
							into.append([b.model, b.position.snappedf(0.1), r.collider.name])
				var near: float = m.court.spawns.map(func(s: Marker3D) -> float: return s.position.distance_to(b.position)).min()
				t.check(near > 1.9, "%s %d: %s at %s has %.2f m to a start" % [arena, n, b.model, b.position.snappedf(0.1), near])
			t.check(into.is_empty(), "%s %d: stands in something: %s" % [arena, n, into])
			t.check(all.size() % n == 0 and not all.is_empty(), "%s %d: as many for each seat (%d)" % [arena, n, all.size()])
			await Kit.close(self, m)
