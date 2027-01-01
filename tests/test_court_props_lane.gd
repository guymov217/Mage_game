extends "res://tests/animated_pair_kit.gd"
## The court's bronze bells and iron lanterns are matter to use, never a lottery on a paid spell. They stood in the lanes once: a
## rival's Gullet, Pull Chain and Heavy Walk no longer reached the player and one paid Wall in seven found its place taken. Here
## every stance of two, three and four seats aims with the props standing and with the same props looked through; no more than one
## cast in fifty may be lost to them. And a paid spell whose place IS taken steps aside or gives its mana back.
const Rise := preload("res://scripts/spells/duel_raise.gd")
const MOST := 0.02
const DUCK := VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE


func _props(c: Courtyard) -> Array:
	return Breakable.all.filter(func(b): return is_instance_valid(b) and c.is_ancestor_of(b) and (String(b.name).begins_with("CourtBell") or String(b.name).begins_with("CourtLantern")))


## [clear without the props, of those lost with them] of one kind of cast from `from` toward `to`.
func _count(c: Courtyard, rids: Array[RID], kind: String, from: Vector3, to: Vector3, sum: Array) -> void:
	var space := c.get_world_3d().direct_space_state
	var ahead := (to - from).normalized()
	var side := ahead.cross(UP)
	var box := BoxShape3D.new()
	var lift := 0.045
	match kind:
		"wall": box.size = Vector3(3.28, 1.08, 0.38)
		"raise": box.size = Vector3(1.03, 1.8, 0.91)
		"rune": box.size = Vector3(0.6, 0.12, 0.6)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = box
	q.collision_mask = DUCK
	for step_aside: float in [-1.2, 0.0, 1.2]:
		var me := from + side * step_aside
		if kind == "arc":
			# Lightning bends to the nearest bronze or iron in its cone, unless the man he aims at stands before it.
			for across: float in [-1.2, 0.0, 1.2]:
				var tip := me + UP * 1.25
				var aim := to + side * across + UP * 1.18 - tip
				sum[0] += 1
				for b: Breakable in _props(c):
					var way := b.global_position + UP * 0.2 - tip
					if way.length() < aim.length() and aim.angle_to(way) < deg_to_rad(Tuning.f("lightning.seek_cone_deg")):
						sum[1] += 1
						break
			continue
		if kind == "bolt":
			for across: float in [-1.6, -0.8, 0.0, 0.8, 1.6]:
				for near_: float in [-1.5, 0.0, 1.5]:
					for high: float in [0.25, 0.9, 1.45]:
						var ray := PhysicsRayQueryParameters3D.create(me + UP * 1.25 + ahead * 0.4, to + side * across + ahead * near_ + UP * high, DUCK)
						ray.exclude = rids
						if space.intersect_ray(ray).is_empty():
							ray.exclude = []
							sum[0] += 1
							sum[1] += 0 if space.intersect_ray(ray).is_empty() else 1
			continue
		for turn in range(-7, 8):
			var way := ahead.rotated(UP, deg_to_rad(5.0 * turn))
			for far in range(4, 23):
				var at := me + way * 0.5 * far
				q.transform = Transform3D(Basis(UP, atan2(way.x, way.z)), at + UP * (box.size.y * 0.5 + lift))
				q.exclude = rids
				if not space.intersect_shape(q, 1).is_empty():
					continue
				q.exclude = []
				sum[0] += 1
				sum[1] += 0 if space.intersect_shape(q, 1).is_empty() else 1


func test_the_props_cost_no_more_than_one_cast_in_fifty() -> void:
	var c := Courtyard.new()
	add_child(c)
	c.build(true)
	await Kit.steps(self, 4)
	var props := _props(c)
	if t.check(props.size() == 8, "six bells and two lanterns stand in the court (%d)" % props.size()):
		var rids: Array[RID] = []
		for b: Breakable in props:
			rids.append(b.get_rid())
			var twin := props.any(func(o): return o != b and o.kind == b.kind and (o.global_position + b.global_position).slide(UP).length() < 0.02)
			t.check(twin, "%s stands the same for both sides (%s)" % [b.name, b.global_position])
		for seats: int in [2, 3, 4]:
			c.party_spawns(seats)
			var at := c.spawns.slice(0, seats).map(func(m: Marker3D) -> Vector3: return m.global_position)
			for a: Vector3 in at:
				# In reach of whoever pulls metal or rings it from where he starts.
				var eye := a + UP * 1.1
				var near_ := props.filter(func(b: Breakable) -> bool:
					var mid := b.global_position + UP * 0.2
					return mid.distance_to(eye) <= float(Tuning.value("combo.animation").prop_reach) \
						and c.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(eye, mid, DUCK, [b.get_rid()])).is_empty())
				t.check(not near_.is_empty(), "%d seats: from %s bronze or iron is in reach (%d)" % [seats, a, near_.size()])
			for kind: String in ["bolt", "arc", "rune", "wall", "raise"]:
				var sum := [0, 0]
				for a: Vector3 in at:
					for b: Vector3 in at:
						if a != b:
							_count(c, rids, kind, a, b, sum)
				var lost := float(sum[1]) / maxf(1.0, float(sum[0]))
				print("   PROPS seats=%d %s lost %d of %d (%.2f%%)" % [seats, kind, sum[1], sum[0], lost * 100.0])
				t.check(sum[0] >= 18 and lost <= MOST, "%d seats, %s: %.1f%% lost to the bells and lanterns" % [seats, kind, lost * 100.0])
	c.queue_free()
	await Kit.steps(self, 3)


func _post(m: DuelMatch, at: Vector3, size: Vector3) -> Breakable:
	var shape := BoxShape3D.new()
	shape.size = size
	return Breakable.make(m.court, "", "stone", at, 0.0, shape, UP * size.y * 0.5, [], {}, false)


## The paid Wall of a woken prop meets a post on its line: it stands beside it. Between posts everywhere: its mana comes back.
func test_a_wall_steps_aside_or_gives_its_mana_back() -> void:
	for packed in [false, true]:
		var m := await duel()
		await lane(m, 8.0, 5.0)
		var spot := foot_of(m.wizard(1).f) - Vector3(2.2, 0, 0)
		if packed:
			for x in range(-6, 3):
				for z in range(-5, 6):
					_post(m, spot + Vector3(x * 0.34, 0, z * 0.6), Vector3(0.12, 1.3, 0.12))     # (taller than he could set a wall on)
		else:
			_post(m, spot + Vector3(0, 0, -1.3), Vector3(0.3, 0.41, 0.3))
		await Kit.steps(self, 3)
		var c := await cast_pair(m, BOOK.keystone, "wall", spot)
		if t.check(is_instance_valid(c) and c.ev.mana_before > c.ev.mana_after, "animation then earth, a paid Wall"):
			var told: Dictionary = c.told
			var before: float = m.casters[0].pool.mana
			await until(HZ * 2, func(): return told.has("barricade") or told.has("mana_back") or told.has("occupied"))
			await Kit.steps(self, HZ)
			if packed:
				t.check(told.has("occupied") and told.has("mana_back"), "no place at all: his mana comes back (%s, %s)" % [told.keys(), told.get("barricade", Vector3.INF)])
				t.check(m.casters[0].pool.mana > before, "and is in his hand (%.1f -> %.1f)" % [before, m.casters[0].pool.mana])
			else:
				t.check(told.has("barricade") and not told.has("mana_back"), "the wall stands beside the post (%s)" % [told.keys()])
				if told.has("barricade"):
					var off: float = (told.barricade as Vector3).distance_to(spot)
					t.check(off > 0.2 and off <= float(c.cfg.wall_half_m if is_instance_valid(c) else 1.7) + 0.05, "a step aside, still on his line (%.2f m)" % off)
		await Kit.close(self, m)


## Past the fountain, from as far as the first bow, a lightning bolt drawn at a dry man reaches him, whatever bronze stands behind him.
func test_lightning_goes_to_the_man_he_aims_at() -> void:
	for id: String in ["static_drift", "sprite"]:
		var m := await duel()
		await lane(m, 11.0, 2.6)
		var f := m.wizard(1).f
		var hits := []
		m.court.hits.landed.connect(func(h: HitEvent, who: Fighter, _p: VoxelPart, _r: Dictionary) -> void:
			if who == f and h.caster_id == 0:
				hits.append(h))
		var c := await cast_pair(m, BOOK[id], "bolt", f.torso.global_position)
		if t.check(is_instance_valid(c), id + ": a paid bolt"):
			var told: Dictionary = c.told
			await until(HZ * 3, func(): return not hits.is_empty())
			t.check(not hits.is_empty() and not told.has("earthed"), "%s reaches him (%s)" % [id, told.keys()])
		await Kit.close(self, m)


func test_a_raise_aimed_at_a_bell_comes_up_beside_it() -> void:
	var c := Courtyard.new()
	add_child(c)
	c.build(true)
	await Kit.steps(self, 4)
	var bell: Breakable = _props(c)[0]
	var at := bell.global_position
	t.check(Rise.paving(c, at, 0.0).is_empty(), "a bell stands there")
	var free_ := Rise.aside(c, Vector3.UP, at, 0.0)
	t.check(not Rise.paving(c, free_, 0.0).is_empty() and free_.distance_to(at) <= float(Tuning.arr("raise.aside_m")[-1]) + 0.01, "the nearest free paving is taken instead (%.2f m)" % free_.distance_to(at))
	t.check(Rise.aside(c, Vector3.UP, Vector3(1.9, 0, 2.6), 0.0).is_equal_approx(Vector3(1.9, 0, 2.6)), "free floor stays where he aimed")
	c.queue_free()
	await Kit.steps(self, 3)
