extends "res://tests/pair_wave_kit.gd"
## The pin requires a live, crossed cell AND a real support behind it.
const BATCH := ["icicle"]


func test_every_form_reaches_him() -> void:
	await forms_on_a_man(BATCH)


func test_every_form_on_a_beast() -> void:
	await forms_on_a_beast(BATCH)


func test_the_rival_has_them_too() -> void:
	await from_the_other_seat(BATCH)


func _wall(m: DuelMatch, f: Fighter, gap: float) -> Breakable:
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.18, 2.94, 3.6)
	var b := Breakable.make(m.court, "ac_low_wall", "stone", foot_of(f) + Vector3.RIGHT * gap,
		0.0, shape, UP * 1.47, [], {}, false)
	await Kit.steps(self, 3)
	return b


func _backwards(m: DuelMatch, point: Vector3) -> Node:
	var ci := m.court.caster
	var cs: Caster = m.casters[0]
	cs.pool.mana = Tuning.f("mana.max")
	var symbols: Array = BOOK.icicle
	aim_at(m, point)
	var sheet := func(first: int) -> Stroke:
		var pen := Guide.GuidePen.new(12 + first)
		pen.direction = Picker.flick(symbols[-1])
		return practised(cs, symbols, "bolt", {"symbols": symbols, "ending": "bolt", "polarity": "reversed",
			"noise": 0.0, "size": 0.23, "speed": 1.2, "comma_s": 0.55, "events": true, "hz": HZ,
			"screen": get_viewport().get_visible_rect().size}, pen, first)
	await draw_until(m.court, cs, symbols, "bolt", sheet)
	if ci.charged():
		await Kit.steps(self, 6)
		aim_at(m, point)
		await tap(m.court, ci.wand_hand())
	await Kit.steps(self, 1)
	return pairs_of(m).last


func test_forward_size_grows_a_real_sweep_then_a_cloth_pin() -> void:
	var m := await lab_match(BOOK.icicle)
	await lane(m, 8.7)
	var f := m.wizard(1).f
	var b := await _wall(m, f, 0.68)
	var hits := []
	m.court.hits.landed.connect(func(h: HitEvent, who: Fighter, _p: VoxelPart, _res: Dictionary) -> void:
		if who == f and h.get_meta(&"pair", "") == "size+ice":
			hits.append(h))
	var c := await cast_pair(m, BOOK.icicle, "bolt", f.torso.global_position)
	if t.check(c != null and not c.reverse and c.thrown.size() == 1, "one paid growing shard"):
		var told: Dictionary = c.told
		var p: SolidPieces.Piece = c.thrown[0]
		var budget: float = c.budget
		var start := p.mass_kg
		var width := p.radius
		var length := p.half.z
		await Kit.steps(self, HZ / 6)
		t.check(p.in_flight() and p.mass_kg > start and p.radius > width and p.half.z > length, "mass, radius and swept length all grow in flight")
		if t.check(await until(HZ, func(): return told.has("pinned")), "the exit side of the robe is fixed to the wall"):
			var pin: Variant = c.pins.get(f.get_instance_id())
			var cloth: Dictionary = pin.links[0]
			t.check(cloth.wall == b and cloth.start.distance_to(cloth.anchor) <= 1.001, "the support is the real nearby wall")
			var art := []
			c.paint(art)
			t.check(art.size() > 46, "the stake and strands are visible")
			await Kit.steps(self, 7)
			t.check(hits.size() == 1 and hits[0].kind == "stab" and not hits[0].can_sever, "one actual stab, no sever")
			t.check(hits.size() == 1 and hits[0].heat == 0.0 and hits[0].momentum() <= budget + 0.01, "chill without joint freeze or excess momentum")
			var intact := hits.size()
			f.teleport(foot_of(f) - Vector3.RIGHT * 1.06, true)
			t.check(await until(HZ / 3, func(): return told.has("torn")), "moving out of the tether tears it")
			t.check(int(told.get("torn", 0)) > 0 and cloth.surf.opened(cloth.cell), "tear removes real cloth")
			t.check(hits.size() == intact and f.alive, "tearing never creates a bonus wound")
	await Kit.close(self, m)


func test_reverse_size_shrinks_a_paid_bolt_before_the_wall() -> void:
	var m := await lab_match(BOOK.icicle)
	await lane(m, 8.7)
	var f := m.wizard(1).f
	await _wall(m, f, 0.68)
	var c := await _backwards(m, f.torso.global_position)
	if t.check(c != null and c.spec.subject == "size" and c.spec.payload == "ice" and c.reverse and c.thrown.size() == 1, "the reversed Size glyph still paid for Icicle"):
		var told: Dictionary = c.told
		var p: SolidPieces.Piece = c.thrown[0]
		var start := p.mass_kg
		var length := p.half.z
		await Kit.steps(self, HZ / 6)
		t.check(p.in_flight() and p.mass_kg < start and p.half.z < length, "the real shaft shrinks in flight")
		t.check(await until(HZ, func(): return told.has("stabbed")), "the little point still stings")
		t.check(float(told.get("scale_hit", 2.0)) < 1.0 and not told.has("pinned"), "no pin from a distant reversed shard")
	await Kit.close(self, m)


func test_range_and_backing_are_independent_requirements() -> void:
	for near: bool in [true, false]:
		var m := await lab_match(BOOK.icicle)
		await lane(m, 2.7 if near else 8.7)
		var f := m.wizard(1).f
		if near:
			await _wall(m, f, 0.68)
		var c := await cast_pair(m, BOOK.icicle, "bolt", f.torso.global_position)
		if t.check(c != null, "a paid shard"):
			var told: Dictionary = c.told
			t.check(await until(HZ, func(): return told.has("stabbed")), "the exposed body is hit")
			t.check(not told.has("pinned"), "a short shard or empty space leaves the robe free")
			if near:
				t.check(float(told.get("scale_hit", 2.0)) < 1.13, "point blank is a sliver")
			else:
				t.check(told.has("open_air"), "the long shard checks for an actual backing")
		await Kit.close(self, m)


func test_fire_frees_the_cloth_without_tearing_it() -> void:
	var m := await lab_match(BOOK.icicle)
	await lane(m, 8.7)
	var f := m.wizard(1).f
	await _wall(m, f, 0.68)
	var c := await cast_pair(m, BOOK.icicle, "bolt", f.torso.global_position)
	if t.check(c != null, "a paid shot for thawing"):
		var told: Dictionary = c.told
		if t.check(await until(HZ, func(): return told.has("pinned")), "a live pin"):
			var at: Vector3 = c.pins[f.get_instance_id()].links[0].anchor
			pairs_of(m).touch("fire", "burn", at + UP * 3.0)
			t.check(not told.has("thawed"), "a distant fire misses")
			pairs_of(m).touch("fire", "burn", at)
			await Kit.steps(self, 4)
			t.check(told.has("thawed") and not told.has("torn") and (not is_instance_valid(c) or c.pins.is_empty()), "fire frees the sleeve without a tear")
	await Kit.close(self, m)


func test_ward_stops_even_a_grown_spike() -> void:
	var m := await plain({"book": wide()})
	await lane(m, 8.7)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 20)
	var c := await rival_casts(m, BOOK.icicle)
	if t.check(c != null, "a live incoming icicle"):
		var told: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(told.has("ward") and not told.has("stabbed") and not told.has("pinned"), "the pane protects the robe and flesh")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func test_rising_wall_thickens_then_opens_a_real_gap() -> void:
	var m := await lab_match(BOOK.icicle)
	await lane(m, 7.0)
	var c := await cast_pair(m, BOOK.icicle, "wall", foot_of(m.wizard(1).f) - Vector3.RIGHT * 1.9)
	if t.check(c != null and not c.bank.panels.is_empty(), "a real wall"):
		var mid: Dictionary = c.bank.panels[c.bank.panels.size() >> 1]
		var depth: float = mid.shape.size.z
		await Kit.steps(self, HZ)
		t.check(mid.shape.size.z > depth and mid.body.collision_layer != 0, "the physical wall thickens")
		var n: int = c.bank.panels.size()
		pairs_of(m).touch("fire", "burn", mid.at)
		t.check(mid.body.collision_layer == 0 and c.bank.panels.size() < n and not c.bank.panels.is_empty(), "a local melt makes a real gap")
	await Kit.close(self, m)


func test_shell_grows_and_spends_itself_on_a_real_crossing() -> void:
	var m := await lab_match(BOOK.icicle)
	await lane(m, 6.0)
	var f := m.wizard(1).f
	var me := m.wizard(0).f
	var c := await cast_pair(m, BOOK.icicle, "imbue", f.torso.global_position, 0.16)
	if t.check(c != null and c.coat > 0.0, "a paid mantle of growing ice"):
		var told: Dictionary = c.told
		var radius: float = c.shell_radius()
		await Kit.steps(self, HZ / 2)
		t.check(c.shell_radius() > radius, "the intercepting shell has actually expanded")
		var at := me.torso.global_position
		var p := SpellPhysics.bolt({"cast": 991, "school": "earth", "from": at + Vector3.RIGHT * 2.2,
			"to": at, "size": 1, "charge": 1.0, "caster": f, "draw": false, "speed": 12.0, "J": 19.0})
		t.check(p != null and await until(HZ, func(): return told.has("burst_coat")), "a crossing missile spends the shell")
		t.check(p != null and not p.in_flight() and not told.has("stabbed"), "no remote wound on the projectile's owner")
	await Kit.close(self, m)


func test_ice_point_on_a_moving_beast() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var way := (d.player() - a.pos()).slide(UP).normalized()
	d.wizard.f.teleport(Vector3(a.pos().x, d.player().y - d.wizard.f.torso.global_position.y, a.pos().z) + way * 5.0, true)
	await Kit.steps(self, 20)
	var cells: int = a.visual.cell_count()
	var c := await cast_at(d, a, BOOK.icicle)
	if t.check(c != null, "a paid ice point in a creature room"):
		var told: Dictionary = c.told
		t.check(await until(2 * HZ, func(): return told.has("stabbed")), "a moving creature is reached")
		t.check(await until(HZ, func(): return not is_instance_valid(a) or not a.alive or a.visual.cell_count() < cells), "real matter is removed")
		t.check(not told.has("pinned"), "no clothing invented on a bare creature")
	await shut(d)
