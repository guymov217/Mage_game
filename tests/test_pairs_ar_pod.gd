extends "res://tests/aperture_kit.gd"
const ID := "ar_cushion"


func _plant_mid(m: DuelMatch, x := 0.0) -> Node:
	await lane(m, 7.0, 5.0)
	var c := await cast_pair(m, BOOK[ID], "bolt", Vector3(x, 0, 5))
	if not windy_paid(c, ID, "bolt"):
		return null
	await Kit.steps(self, 64)
	if not t.check(is_instance_valid(c) and c.fields.size() == 1 and c.struck.is_empty(), "seed landed cleanly between the two seats"):
		return null
	return c


func _depth(c: Node, axis: Vector3) -> float:
	var out := []
	c.paint(out)
	var lo := INF
	var hi := -INF
	for voxel: Array in out:
		var d := axis.dot(voxel[0])
		lo = minf(lo, d)
		hi = maxf(hi, d)
	return hi - lo


func test_stone_stops_before_owner_and_skin_recovers() -> void:
	var m := await lab_match(BOOK[ID])
	var c := await _plant_mid(m)
	if c != null:
		var me := m.wizard(0).f
		var p := stone_at(m, me.torso.global_position)
		var axis := p.vel.normalized()
		var full := _depth(c, axis)
		var whole := _voxels(me)
		t.check(p.pos.distance_to(c.fields[0].mid) > 1.3 and p.vel.length() > 10, "stone starts outside")
		if t.check(await until(HZ, func(): return c.told.has("stone")), "intercept in flight"):
			t.check(p.vel.is_zero_approx() and p.state == SolidPieces.GONE and p.contacts == 0 and p.pos.distance_to(me.torso.global_position) > 1.0, "real stone stopped before any hit")
			await Kit.steps(self, 7)
			var pressed := _depth(c, axis)
			await Kit.steps(self, 18)
			var rebound := _depth(c, axis)
			print("POD width ", full, " / ", pressed, " / ", rebound)
			t.check(pressed < full * 0.83 and rebound > full and _voxels(me) == whole, "squash, overshoot and no wound")
		c.retire()
		t.check(not m.court.solid.blade_walls.has(c) and c.fields.is_empty() and c.marks.is_empty() and c._measure_hits.waiting.is_empty(), "no active volumes after retirement")
	await Kit.close(self, m)


func test_knockback_is_caught_by_the_planted_pod() -> void:
	var m := await lab_match(BOOK[ID])
	var c := await _plant_mid(m, -1.86)
	if c != null:
		var f := m.wizard(0).f
		var at := f.torso.global_position
		var mid: Vector3 = c.fields[0].mid
		var axis := at.direction_to(mid).slide(UP).normalized()
		t.check(at.distance_to(mid) > 1.15, "body starts outside the cushion")
		var whole := _voxels(f)
		var high := 0.0
		Knockback.push_only(f, Knockback.body_mass(f) * 14.0, axis, at, "air")
		for i in HZ:
			await Kit.steps(self, 1)
			if c.told.has("saved"):
				break
			high = maxf(high, f.torso.linear_velocity.dot(axis))
		print("POD flight ", at, " to ", f.torso.global_position, " pod ", mid, " peak ", high, " final ", f.torso.linear_velocity)
		t.check(c.told.get("saved") == f.get_instance_id() and high > float(c.cfg.catch_mps) and f.torso.linear_velocity.dot(axis) < 1.0, "real incoming momentum stopped")
		await Kit.steps(self, 30)
		t.check((f.torso.global_position - mid).dot(axis) < 0.5 and _voxels(f) == whole, "no slam and no skid through the pod")
	await Kit.close(self, m)


func test_fire_and_cut_open_cover() -> void:
	for school: String in ["fire", "blades"]:
		var m := await lab_match(BOOK[ID])
		var c := await _plant_mid(m)
		if c != null:
			var marks: Dictionary = c.told
			var sites: Array = c.fields
			var p := stone_at(m, sites[0].mid, school)
			t.check(await until(HZ, func(): return sites.is_empty()), "real incoming " + school)
			t.check(marks.has("burned" if school == "fire" else "cut") and not p.in_flight(), "skin opened")
			var stone := stone_at(m, m.wizard(0).f.torso.global_position)
			await Kit.steps(self, HZ)
			t.check(not marks.has("stone") and stone.contacts > 0, "next stone gets through")
		await Kit.close(self, m)


func test_reversed_size_contact_reduces_live_cover() -> void:
	var m := await lab_match(BOOK[ID])
	var c := await _plant_mid(m)
	if c != null:
		var q: Dictionary = c.fields[0]
		var initial: float = q.radius
		var pen := Smaller.new(12)
		pen.direction = Picker.flick("less_than")
		var hand := m.court.caster
		m.casters[0].pool.mana = Tuning.f("mana.max")
		aim_at(m, q.mid)
		await draw(m.court, pen.draw({"symbol":"less_than", "ending":"bolt", "noise":0.0, "size":0.23,
			"speed":1.2, "events":true, "hz":HZ, "screen":get_viewport().get_visible_rect().size}), hand.wand_hand())
		if hand.charged():
			aim_at(m, q.mid)
			await tap(m.court, hand.wand_hand())
		var ev: CastEvent = m.casters[0].last_event
		print("POD counter ", ev.spec.subject, " ", ev.spec.form, " ", ev.spec.polarity)
		t.check(ev.spec.subject == "size" and ev.spec.polarity == RecognitionResult.Polarity.REVERSED and ev.mana_before > ev.mana_after, "paid reverse")
		t.check(await until(HZ, func(): return q.small), "contracted in flight contact")
		t.check(float(q.radius) < initial * 0.6, "narrower physical volume")
		var p := stone_at(m, q.mid)
		t.check(await until(HZ, func(): return q.spent), "one remaining catch")
		t.check(p.vel.is_zero_approx(), "final catch absorbs stone")
	await Kit.close(self, m)


func test_ray_feeds_only_one_pod() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m, 7.0, 5.0)
	var c := await cast_pair(m, BOOK[ID], "beam", Vector3(0, 0, 5))
	if windy_paid(c, ID, "beam"):
		await Kit.steps(self, 28)
		if t.check(is_instance_valid(c) and c.fields.size() == 1, "held ray planted once"):
			var first: float = c.fields[0].radius
			await Kit.steps(self, 49)
			t.check(c.held > 0.5 and c.fields.size() == 1 and c.fields[0].radius > first * 1.2, "sustained growth")
			m.court.caster.unpress(m.court.caster.wand_hand())
			await Kit.steps(self, 5)
			var last: float = c.fields[0].radius
			await Kit.steps(self, 16)
			t.check(c.jet.is_empty() and is_equal_approx(last, c.fields[0].radius), "release stops growth")
	await Kit.close(self, m)


func test_finite_capacity_and_expiry() -> void:
	var m := await lab_match(BOOK[ID])
	var c := await _plant_mid(m)
	if c != null:
		var sites: Array = c.fields
		var marks: Dictionary = c.told
		var mid: Vector3 = sites[0].mid
		var start := m.court.solid.blade_walls.size()
		var miss := stone_at(m, mid + Vector3.BACK * 2.7)
		await Kit.steps(self, 35)
		t.check(not marks.has("stone") and miss.pos.distance_to(mid) > 1.0, "off-axis flight stays free")
		for i in int(c.cfg.catches):
			var p := stone_at(m, mid)
			if not t.check(await until(HZ, func(): return marks.get("stone") == p.id), "caught stone %d" % i):
				break
		var fourth := stone_at(m, m.wizard(0).f.torso.global_position)
		await Kit.steps(self, HZ)
		t.check(fourth.contacts > 0 and marks.get("stone") != fourth.id, "next shot gets through")
		t.check(sites.is_empty() and not is_instance_valid(c) and m.court.solid.blade_walls.size() == start - 1, "expired without leaving a sweep listener")
	await Kit.close(self, m)
