extends "res://tests/pair_kit.gd"
## Light and Ice, both orders, drawn. Prism: one ray becomes three through ice and never grows stronger. Snowblind: the
## flash comes back off every piece of ice near his eyes, and that is what makes it long.
const LI := ["plus", "triangle"]
const IL := ["triangle", "plus"]


func _voxels(f: Fighter) -> int:
	var n := 0
	for p: VoxelPart in f.parts:
		if is_instance_valid(p):
			n += p.alive_count
	return n


func test_the_ray_lands_at_once_grows_a_crystal_and_leaves_as_three() -> void:
	var m := await lab_match(LI)
	await lane(m)
	var f := m.wizard(1).f
	var vox := _voxels(f)
	var c := await cast_pair(m, LI, "bolt", f.torso.global_position)
	if t.check(c != null, "a drawn plus then triangle Bolt is Prism"):
		t.check(c.told.has("crystal"), "it arrives in the step it leaves")
		t.check(c.told.has("locked") and f.slow_timer > 0.0, "the crystal locks the joint it grew on")
		t.check(await until(40, func(): return c.told.has("fan")), "and the light leaves it as three")
		var kids: Array = c.rays.filter(func(r): return r.edge in c.Ice.EDGE)
		t.eq(kids.size(), 3, "three child rays")
		var a: Vector3 = (kids[0].b - kids[0].a as Vector3).normalized()
		var b: Vector3 = (kids[2].b - kids[2].a as Vector3).normalized()
		t.check(rad_to_deg(a.angle_to(b)) > 30.0, "spread wide enough to read: %.0f deg" % rad_to_deg(a.angle_to(b)))
		await Kit.steps(self, 40)
		var gone := vox - _voxels(f)
		t.check(gone > 0, "the ray burns a pit: %d voxels" % gone)
		t.check(float(c.spent.get(f.get_instance_id(), 0.0)) <= c.budget + 0.01, "one cast never gives him more than its budget")
	await Kit.close(self, m)


func test_ice_in_the_world_splits_the_ray_and_fire_takes_the_ice_away() -> void:
	for melt in [false, true]:
		var m := await lab_match(LI)
		await lane(m)
		var f := m.wizard(1).f
		var mid := m.wizard(0).f.torso.global_position.lerp(f.torso.global_position, 0.4)
		mid.y = 0.0
		var w := await cast_pair(m, LI, "wall", mid)
		if t.check(w != null, "a curtain of crystals"):
			await Kit.steps(self, 40)
			var n: int = w.gems.size()
			t.check(n >= 5, "stands across the lane: %d" % n)
			if melt:
				for g: Dictionary in w.gems.duplicate():
					SpellPhysics.bolt({"school": "fire", "from": g.at + Vector3(1.4, 0.7, 0), "to": g.at + UP * 0.6, "caster": f, "cast": 60 + n, "speed": 22.0})
					await Kit.steps(self, 14)
				t.check(w.told.has("melted"), "fire melts the crystals it meets")
				t.check(w.gems.size() < n, "%d of %d left" % [w.gems.size(), n])
			else:
				await Kit.steps(self, 60)
				var c := await cast_pair(m, LI, "bolt", mid + UP * 1.0)
				t.check(c != null and c.told.has("split"), "a second ray splits in the curtain it meets")
		await Kit.close(self, m)


func test_a_ward_stops_the_ray_and_shadow_swallows_it() -> void:
	var m := await lab_match(LI)
	await lane(m)
	m.inputs[1].press(1 - m.inputs[1].wand_hand())
	await Kit.steps(self, 20)
	var f := m.wizard(1).f
	var c := await cast_pair(m, LI, "bolt", f.torso.global_position)
	t.check(c != null and c.told.has("ward") and not c.told.has("locked"), "a facing Ward stops the ray, and no crystal grows")
	await Kit.close(self, m)
	m = await lab_match(LI)
	await lane(m)
	f = m.wizard(1).f
	# Shadow hangs in the way of the second ray of a floating crystal.
	var foot := f.torso.global_position
	foot.y = 0.0
	var r := await cast_pair(m, LI, "raise", m.wizard(0).f.torso.global_position.lerp(foot, 0.5) * Vector3(1, 0, 1))
	if t.check(r != null, "a floating crystal"):
		pairs_of(m).touch("shadow", "", m.wizard(0).f.torso.global_position.lerp(f.torso.global_position, 0.75))
		t.check(await until(2 * HZ, func(): return r.told.has("shaded")), "shadow is seen")
		t.check(await until(2 * HZ, func(): return r.told.has("swallowed")), "and swallows a ray that crosses it: %s" % [r.told.keys()])
	await Kit.close(self, m)


func test_blindness_grows_with_the_ice_around_him() -> void:
	var m := await lab_match(IL)
	await lane(m)
	var f := m.wizard(1).f
	var first := await cast_pair(m, IL, "bolt", f.torso.global_position)
	if t.check(first != null and await until(2 * HZ, func(): return first.told.has("blinded")), "the flash blinds him"):
		var bare: Dictionary = first.told.blinded
		t.check(pairs_of(m).blinded(f), "his eyes are gone for a moment")
		m.wizard(1).f.set_meta(&"x", 0)
		await Kit.steps(self, roundi((float(bare.secs) + 2.2) * HZ))
		t.check(not pairs_of(m).blinded(f), "and come back")
		t.check(first.sheets.size() > 0, "frost is left on the floor")
		var again := await cast_pair(m, IL, "bolt", f.torso.global_position)
		if t.check(again != null and await until(2 * HZ, func(): return again.told.has("blinded")), "a second one"):
			var icy: Dictionary = again.told.blinded
			t.check(int(icy.mirrors) > int(bare.mirrors) and float(icy.secs) > float(bare.secs),
				"the frost of the first makes it longer: %d to %d mirrors, %.2f to %.2f s" % [bare.mirrors, icy.mirrors, bare.secs, icy.secs])
	await Kit.close(self, m)


## The light comes from the ice, but it is a flash and no ray: a fan of slivers to where his eyes were, and gone.
func test_the_returned_flash_is_a_short_fan_of_slivers() -> void:
	var m := await lab_match(IL)
	await lane(m)
	var f := m.wizard(1).f
	var c := await cast_pair(m, IL, "wall", f.torso.global_position)
	var most := 0
	var from := {}
	var steps := 0
	if t.check(c != null and await until(4 * HZ, func(): return c.flashes.any(func(x): return x.kind == "sliver")), "the ice sends the flash back"):
		var first: Dictionary = c.flashes.filter(func(x): return x.kind == "sliver")[0]
		var to: Vector3 = first.to
		var moved := false
		while first in c.flashes and steps < HZ:
			var now: Array = c.flashes.filter(func(x): return x.kind == "sliver")
			most = maxi(most, now.size())
			for x: Dictionary in now:
				from[x.at] = true
			moved = moved or (first.to as Vector3) != to
			steps += 1
			await get_tree().physics_frame
		t.check(most >= 4 and most <= 6 and from.size() == most, "4 to 6 slivers, each from its own facet: %d from %d" % [most, from.size()])
		t.check(steps <= roundi(0.25 * HZ), "all gone in a quarter of a second: %d steps" % steps)
		t.check(not moved, "it does not follow his head")
	await Kit.close(self, m)


## A person at the screen: one soft rise and one fall, never opaque, never twice at once.
func test_a_blinded_player_sees_a_soft_veil() -> void:
	var m := await lab_match(IL)
	await lane(m)
	var me := m.wizard(0).f
	var c := await cast_pair(m, IL, "bolt", m.wizard(1).f.torso.global_position)
	if t.check(c != null, "drawn"):
		c._blind(me, 2.1, 9)
		var veil: Node = pairs_of(m).get_node_or_null("SnowVeil")
		if t.check(veil != null, "the player's own view is veiled"):
			var top := 0.0
			var turns := 0
			var last := 0.0
			var rising := true
			for i in 211:
				var now: float = veil.level(i * 0.01)
				top = maxf(top, now)
				if (now < last - 0.0001) == rising and absf(now - last) > 0.0001:
					rising = not rising
					turns += 1
				last = now
			t.check(top <= 0.6 and top > 0.3, "it dims the middle of the view and never hides it: %.2f" % top)
			t.eq(turns, 1, "it rises once and falls once")
			t.check(last < 0.01, "and is gone when he can see")
			t.check(float(veil.cfg.veil_clear_from) < 0.6 and float(veil.cfg.veil_calm_top) < float(veil.cfg.veil_top), "clear edges, and thinner with reduced motion")
			# A live Node captured directly is already freed when until polls its last frame.
			var observed: WeakRef = weakref(veil)
			c._blind(me, 2.1, 9)
			t.eq(pairs_of(m).find_children("SnowVeil*", "MeshInstance3D", false, false).size(), 1, "a second flash does not lie on the first")
			t.check(await until(3 * HZ, func(): return observed.get_ref() == null), "the veil is taken away")
	await Kit.close(self, m)


func test_the_veil_ends_with_the_man_and_with_the_round() -> void:
	const Veil := preload("res://scripts/duel/pairs/veil.gd")
	for how: String in ["death", "round end"]:
		var m := await lab_match(IL)
		await lane(m)
		var me := m.wizard(0).f
		var c := await cast_pair(m, IL, "bolt", m.wizard(1).f.torso.global_position)
		if t.check(c != null, "drawn"):
			c._blind(me, 2.1, 9)
			await Kit.steps(self, 20)
			var veil: Node = pairs_of(m).get_node_or_null("SnowVeil")
			t.check(veil != null and veil.visible, "%s: veiled" % how)
			var observed: WeakRef = weakref(veil) if veil != null else null
			(me if how == "death" else m.wizard(1).f).die("test")
			var ended := func() -> bool:
				var current: Node = observed.get_ref() if observed != null else null
				return current == null or (m.phase == "fight" and not current.visible)
			t.check(await until(HZ if how == "round end" else 3, ended), "%s: it ends at once" % how)
			var round_was: int = m.round_i
			if await until(20 * HZ, func(): return m.round_i != round_was and m.phase == "fight"):
				t.check(get_tree().root.find_children("SnowVeil*", "MeshInstance3D", true, false).is_empty(), "the next round starts with clear eyes")
			else:
				t.check(false, "the next round came")
		await Kit.close(self, m)


## Whose screen: the seat this machine plays, no other. (A networked duel has no unique pairs at all yet.)
func test_only_the_blinded_player_sees_the_veil() -> void:
	var m := await lab_match(IL)
	await lane(m)
	var c := await cast_pair(m, IL, "bolt", m.wizard(1).f.torso.global_position)
	if t.check(c != null, "drawn"):
		c._blind(m.wizard(1).f, 1.5, 4)
		t.check(pairs_of(m).get_node_or_null("SnowVeil") == null, "his foe's blindness is not on this screen")
		t.check(pairs_of(m).room.mine(m.wizard(0).f) and not pairs_of(m).room.mine(m.wizard(1).f), "seat 0 at seat 0's machine")
		m.opts.local_slot = 1
		t.check(pairs_of(m).room.mine(m.wizard(1).f) and not pairs_of(m).room.mine(m.wizard(0).f), "seat 1 at seat 1's")
		m.opts.local_slot = 0
	var court := m.court
	court.get_node(Pairs.NAME).name = "Old"
	m.networked = true
	t.check(Pairs.attach(court) == null, "no unique pair in a networked duel")
	m.networked = false
	await Kit.close(self, m)


func test_a_blind_bot_sees_nobody() -> void:
	var m := await lab_match(IL)
	var f := m.wizard(1).f
	var lab: Node = pairs_of(m).lab()
	var human := {"slot": 0, "pos": Vector3.ZERO, "head": Vector3.UP, "arm": Vector3.ZERO}
	t.eq(lab.perceived(human).size(), human.size(), "eyes open")
	pairs_of(m).blind(f, 0.5)
	t.check(lab.perceived(human).is_empty(), "blind")
	await Kit.steps(self, HZ)
	t.eq(lab.perceived(human).size(), human.size(), "and open again")
	await Kit.close(self, m)


func test_every_designed_form_is_drawn_and_lives() -> void:
	for order in [LI, IL]:
		for form: String in Pairs.forms_of(order):
			var m := await lab_match(order)
			await lane(m, 4.6 if form in ["burst", "nova"] else 6.0)
			var f := m.wizard(1).f
			var foot := f.torso.global_position
			foot.y = 0.0
			var c := await cast_pair(m, order, form, f.torso.global_position if form in ["bolt", "beam", "burst"] else foot)
			if t.check(c != null and c.spec.form == form, "%s %s is a live pair cast" % [order, form]):
				var told: Dictionary = c.told
				if form == "imbue":
					t.check(c.get("charges") == 3 or float(c.get("armour")) > 0.0, "%s imbue is worn" % [order])
				else:
					var ok: bool = await until(3 * HZ, func(): return told.has("fan") or told.has("flash"))
					t.check(ok, "%s %s does its work: %s" % [order, form, told.keys()])
			await Kit.close(self, m)
