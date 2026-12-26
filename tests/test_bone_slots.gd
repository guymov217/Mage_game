extends "res://tests/pair_wave_kit.gd"
## Story Raise creates its body under an anchor, unlike the two bone
## pairs. Count actual bodies and fields independently of the slot list.


func _floor_point(d: CreatureDirector, side: float) -> Vector3:
	var here: Vector3 = d.yard.spawns[0].position.slide(UP)
	var ahead: Vector3 = here.direction_to(d.yard.spawns[1].position.slide(UP))
	return here + ahead * 2.0 + ahead.cross(UP) * side


## The ordinary story executor creates a real Rising, including its
## geometry. Do it within one step to interrupt a short active grip.
func _ordinary(d: CreatureDirector, side: float, enemy: Creature = null) -> Node:
	var spec := SpellSpec.new()
	spec.subject = "earth"
	spec.form = "raise"
	spec.radius_m = 0.45
	spec.duration_s = 16.0
	d.projectiles._field(spec, _floor_point(d, side), Vector3.FORWARD, enemy)
	for field: Dictionary in d.projectiles._fields:
		if field.spec == spec:
			var body: Node = field.visual.get_node_or_null("Rising")
			if t.check(is_instance_valid(body), "a real story Raise stands on the floor"):
				return body
			return null
	t.check(false, "the ordinary Raise produced a field")
	return null


func _live(d: CreatureDirector) -> int:
	var n := 0
	for child: Node in d.yard.get_children():
		if child.get_meta(&"raised_by", -1) == d.wizard.f.get_instance_id() and not child.is_queued_for_deletion():
			n += 1
	for field: Dictionary in d.projectiles._fields:
		if field.spec.form == "raise" and not field.enemy:
			n += 1
	return n


func _bone_cast(d: CreatureDirector, id: String) -> Node:
	var a: Creature = d.active[0]
	var c := await cast_at(d, a, BOOK[id], "raise" if id == "ossuary" else "bolt")
	if not t.check(is_instance_valid(c) and c.ev.mana_before > c.ev.mana_after, "the real pen paid for " + id):
		return null
	return c


## Isolate the warning and eviction from a hopping toad's decision to
## jump. Seed the same waiting record a landed spear would create, then
## let Open Grave create its real mouth and own the grip and its release.
func _mouth(c: Node, a: Creature) -> Dictionary:
	var spot := a.pos().slide(UP)
	var g := {"f": a, "base": spot, "to": spot, "rise": 0.0, "bone": {}, "stage": "wait",
		"born": c.age, "until": c.age + 1.0, "hook": null, "k": 1.0, "passes": 0}
	c.graves.append(g)
	if c._free_slot():
		c._warn(g)
	return g


func test_mouth_then_two_ordinary_raises_release_the_grip_but_not_control_immunity() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var c := await _bone_cast(d, "open_grave")
	if is_instance_valid(c):
		var g := _mouth(c, a)
		if t.check(g.stage == "warn" and _live(d) == 1, "the warning owns a single slot"):
			var hook := preload("res://scripts/duel/pairs/grip.gd").new()
			t.check(RuneTrap.claim_control(a, 0.44), "one claim")
			hook.setup(c, a, g.to, 0.44, {"colors": c.Art.BONES})
			c.add_child(hook)
			g.hook = hook
			g.stage = "hold"
			g.passes = 1
			a.slow(0.3, 0.0)
			_ordinary(d, -2.2)
			t.check(_live(d) == 2 and not hook.done, "one free place taken without eviction")
			_ordinary(d, 2.2)
			t.check(_live(d) == 2 and c.graves.is_empty() and c.told.has("evicted"), "a third summon closes the oldest mouth")
			t.check(hook.done and hook.why == "evicted" and a.slow_timer == 0.0, "the real grip releases immediately")
			t.check(not RuneTrap.claim_control(a, 0.1) and g.passes == 1, "retirement cannot award another grab")
			t.check(g.slot.is_queued_for_deletion() and not g.slot.has_meta(&"raised_by"), "no ghost slot this frame")
	await shut(d)


func test_full_ordinary_fields_keep_a_later_mouth_waiting_until_a_vacancy() -> void:
	var d := await room("alchemy_toad")
	var first := _ordinary(d, -2.2)
	var second := _ordinary(d, 2.2)
	var c := await _bone_cast(d, "open_grave")
	if is_instance_valid(c) and t.check(is_instance_valid(first) and is_instance_valid(second), "both earlier fields still live"):
		var g := _mouth(c, d.active[0])
		t.check(g.stage == "wait" and not g.has("slot") and _live(d) == 2, "a pending mark cannot displace either field")
		first.retire()
		t.check(c._free_slot(), "a retired Raise frees its slot before deletion")
		c._warn(g)
		t.check(g.stage == "warn" and not c._free_slot() and _live(d) == 2, "new warning takes only the vacancy")
		d.projectiles.clear()
		t.check(_live(d) == 0 and c.graves.is_empty() and c._free_slot(), "end of room frees the warning and the fields")
	await shut(d)


func test_ordinary_and_ossuary_replace_the_oldest_in_both_orders() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var way := (d.player() - a.pos()).slide(UP).normalized()
	d.wizard.f.teleport(Vector3(a.pos().x, d.player().y - d.wizard.f.torso.global_position.y, a.pos().z) + way * 5.0, true)
	await Kit.steps(self, 20)
	var first := _ordinary(d, -2.2)
	var second := _ordinary(d, 2.2)
	var c := await _bone_cast(d, "ossuary")
	if is_instance_valid(c) and t.check(is_instance_valid(c.guard), "a guard may replace a full personal slot"):
		var guard: Node = c.guard
		t.check(_live(d) == 2 and (not is_instance_valid(first) or first.retired) and is_instance_valid(second),
			"guard displaced only the oldest field")
		_ordinary(d, -2.2)
		t.check(_live(d) == 2 and second.retired and not guard.spent, "the older field goes before the newer guard")
		_ordinary(d, 2.2)
		t.check(_live(d) == 2 and guard.spent and guard.collision_layer == 0 and guard.collision_mask == 0, "ordinary Raise retires the guard with its collision")
		t.check(c.guard == null and not guard.has_meta(&"raised_by"), "the guard has no dangling owner slot")
	await shut(d)


func test_hostile_or_invalid_placement_does_not_take_a_personal_slot() -> void:
	var d := await room("alchemy_toad")
	var first := _ordinary(d, -2.2)
	var second := _ordinary(d, 2.2)
	var hostile := _ordinary(d, 0.0, d.active[0])
	if t.check(is_instance_valid(first) and is_instance_valid(second) and is_instance_valid(hostile), "two friendly and one enemy field"):
		t.check(_live(d) == 2 and not hostile.has_meta(&"raised_by") and not first.retired, "hostile summon has a separate budget")
		d.projectiles._field(first.spec, Vector3(800.0, 0.0, 800.0), Vector3.FORWARD)
		t.check(_live(d) == 2 and not first.retired and not second.retired, "no floor means no eviction")
		d.projectiles.clear()
		t.check(_live(d) == 0 and d.projectiles.summon_space(), "no stale slots on clear")
	await shut(d)


func test_both_bone_pairs_and_a_rising_share_one_budget() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var way := (d.player() - a.pos()).slide(UP).normalized()
	d.wizard.f.teleport(Vector3(a.pos().x, d.player().y - d.wizard.f.torso.global_position.y, a.pos().z) + way * 5.0, true)
	await Kit.steps(self, 20)
	var first := await _bone_cast(d, "ossuary")
	var second := await _bone_cast(d, "open_grave")
	if t.check(is_instance_valid(first) and is_instance_valid(first.guard) and is_instance_valid(second), "both paid pairs live together"):
		var guard: Node = first.guard
		var g := _mouth(second, a)
		t.check(g.stage == "warn" and _live(d) == 2, "one guard and one warning")
		_ordinary(d, -2.2)
		t.check(guard.spent and guard.collision_layer == 0 and _live(d) == 2, "the older guard was displaced")
		t.check(g in second.graves and not g.slot.is_queued_for_deletion(), "the newer warning did not lose its turn")
		_ordinary(d, 2.2)
		t.check(second.graves.is_empty() and _live(d) == 2, "next placement retires only the mouth")
	await shut(d)
