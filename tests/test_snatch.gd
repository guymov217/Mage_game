extends "res://tests/pair_wave_kit.gd"
const BATCH := ["snatch"]


func test_all_eight_snatch_endings() -> void:
	t.eq(Pairs.forms_of(BOOK.snatch), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "space before telekinesis")
	await forms_on_a_man(BATCH)


func test_exits_beside_a_moving_beast() -> void:
	await forms_on_a_beast(BATCH)


func test_snatch_from_the_other_seat() -> void:
	await from_the_other_seat(BATCH)


func _paid(c: Node, form := "bolt") -> bool:
	return t.check(is_instance_valid(c) and c.ev.stroke != null and c.spec.subject == "space" and c.spec.payload == "telekinesis"
		and c.spec.form == form and c.ev.mana_after < c.ev.mana_before, "the two real marks pay for one " + form)


func _snatch(m: DuelMatch) -> Node:
	await lane(m, 6.0)
	var c := await cast_pair(m, BOOK.snatch, "bolt", m.wizard(1).f.torso.global_position)
	if _paid(c) and t.check(c.gates.size() == 1 and c.arrival.is_finite(), "open beside the target with somewhere to land"):
		return c
	return null


func test_one_hand_one_budget_one_pass_and_a_stumble() -> void:
	var m := await duel()
	var w := m.wizard(1)
	var f := w.f
	var hits := []
	m.court.hits.landed.connect(func(h: HitEvent, body: Fighter, part: VoxelPart, _res: Dictionary):
		if body == f and h.get_meta(&"pair", "") == "space+telekinesis":
			hits.append([h, part]))
	var c := await _snatch(m)
	if is_instance_valid(c):
		var told: Dictionary = c.told
		var frame: Dictionary = c.gates[0]
		var exit_at: Vector3 = frame.exit
		var here: Vector3 = c.arrival
		var budget: float = c.budget
		var distance := (exit_at - (frame.spot as Vector3)).slide(UP).length()
		t.check(distance >= 2.0 and distance <= 3.0, "a side opening two to three metres away")
		await Kit.steps(self, 23)
		var shape := []
		c.paint(shape)
		t.check(not told.has("marked") and hits.is_empty() and shape.size() > 160, "an open hand warns first")
		var side := w.wand_side()
		if t.check(await until(HZ, func(): return told.has("held")), "the hand closes"):
			await Kit.steps(self, 7)
			t.check(w.hauled.has(side) and told.held == f.arm[side].fore, "the wand forearm leads the body")
			t.check(not RuneTrap.claim_control(f, 0.1), "the grip owns the control clock")
			t.check(hits.size() == 1 and hits[0][1] == told.held and hits[0][0].momentum() <= budget + 0.01, "one bounded grip contact")
			if t.check(await until(HZ, func(): return told.has("arrived")), "the real body passes through"):
				t.check(told.has("pull") and told.passes == 1 and foot_of(f).distance_to(here) < 0.6, "drag, passage, arrival")
				t.check(f.stagger > 0 and not w.hauled.has(side) and f.alive, "a stumble with a free arm")
				await Kit.steps(self, HZ)
				t.check(hits.size() == 1 and told.passes == 1, "no second grip from the same gate")
	await Kit.close(self, m)


func test_arcane_can_cut_the_exit_or_the_closed_hand() -> void:
	for late: bool in [false, true]:
		var m := await duel()
		var c := await _snatch(m)
		if is_instance_valid(c):
			var told: Dictionary = c.told
			var w := m.wizard(1)
			var here: Vector3 = told.exit
			pairs_of(m).touch("arcane", "blunt", here + UP * 7.0)
			t.check(not told.has("closed"), "a distant answer leaves the exit alone")
			if late and t.check(await until(HZ, func(): return told.has("held")), "the arm was already caught"):
				await Kit.steps(self, 5)
				here = told.held.global_position
			pairs_of(m).touch("arcane", "blunt", here)
			await Kit.steps(self, HZ)
			t.check(told.has("closed") and not told.has("arrived") and w.hauled.is_empty(), "nothing still holds the arm")
			t.eq(told.has("marked"), late, "interrupting a grip cannot undo its original impact")
		await Kit.close(self, m)


func test_ward_faces_the_teal_opening_instead_of_the_wand() -> void:
	for turn: bool in [true, false]:
		var m := await duel()
		await lane(m, 5.4)
		var ci := m.court.caster
		ci.press(1 - ci.wand_hand())
		await Kit.steps(self, 22)
		var c := await rival_casts(m, BOOK.snatch)
		if _paid(c) and t.check(c.told.has("exit"), "rival telegraph"):
			var told: Dictionary = c.told
			aim_at(m, told.exit if turn else m.wizard(1).f.torso.global_position)
			await Kit.steps(self, HZ)
			t.eq(told.has("ward"), turn, "direction of the visible mouth")
			t.eq(told.has("marked"), not turn, "a frontal pane leaves the side exposed")
		ci.unpress(1 - ci.wand_hand())
		await Kit.close(self, m)


func test_cover_placed_while_the_hand_is_pulling_stops_passage() -> void:
	var m := await duel()
	var c := await _snatch(m)
	if is_instance_valid(c):
		var told: Dictionary = c.told
		if t.check(await until(HZ, func(): return told.has("held")), "catch the arm before a wall rises"):
			var screen := StaticBody3D.new()
			screen.collision_layer = VoxelPart.LAYER_WORLD
			var cs := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = Vector3(0.8, 2.3, 0.8)
			cs.shape = box
			screen.add_child(cs)
			m.court.add_child(screen)
			screen.global_position = c.arrival + UP * 1.15
			await Kit.steps(self, HZ)
			t.check(told.has("blocked") and not told.has("arrived") and m.wizard(1).hauled.is_empty(), "no arrival inside new cover")
	await Kit.close(self, m)


func _loose(m: DuelMatch, at: Vector3, fixed: bool) -> Breakable.Piece:
	var p := Breakable.Piece.new()
	p.mass = 3.2
	p.freeze = true
	p.collision_layer = Breakable.LAYER_RUBBLE
	p.collision_mask = VoxelPart.LAYER_WORLD
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3.ONE * 0.32
	shape.shape = box
	p.add_child(shape)
	m.court.add_child(p)
	p.global_position = at
	p.set_meta("kind", "stone")
	if fixed:
		p.set_meta("cover", true)
	p.add_to_group("ammo")
	Debris.count(p)
	return p


func test_burst_returns_the_same_loose_stone_and_leaves_cover_alone() -> void:
	var m := await duel()
	await lane(m, 5.0)
	var c := await cast_pair(m, BOOK.snatch, "burst", m.wizard(1).f.torso.global_position)
	if _paid(c, "burst") and t.check(c.told.has("exit") and c.arrival.is_finite(), "the open palm"):
		var told: Dictionary = c.told
		var spot: Vector3 = c.gates.front().spot
		var side: Vector3 = c.forward.cross(UP)
		var to: Vector3 = c.arrival
		var fixed := _loose(m, spot + UP * 0.18, true)
		var stone := _loose(m, spot + UP * 0.19 + side * 0.43, false)
		var old := fixed.global_position
		if t.check(await until(HZ, func(): return told.has("cover")), "the hand picked a prop"):
			t.check(told.cover == stone and stone.global_position.distance_to(to) < 1.05 and not stone.freeze, "the original block drops at the entry")
			t.check(stone.get_meta(&"snatch_passes", 0) == 1 and is_equal_approx(stone.mass, 3.2) and stone.collision_layer == Breakable.LAYER_RUBBLE, "same mass and collider")
			t.check(fixed.global_position == old and not told.has("held"), "no pier or person taken")
	await Kit.close(self, m)


func test_snatch_reaches_a_real_beast() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var whole: int = a.visual.cell_count()
	var c := await cast_at(d, a, BOOK.snatch)
	if _paid(c):
		var told: Dictionary = c.told
		t.check(await until(3 * HZ, func(): return not is_instance_valid(a) or not a.alive or a.visual.cell_count() < whole), "the director accepts the grip on a live part")
		t.check(told.has("marked") and int(told.get("passes", 0)) <= 1, "a single grip")
	await shut(d)


func test_snatch_imbue_in_the_creature_room() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var f := d.wizard.f
	var ci := d.yard.caster
	look(d, a.pos())
	var c: Node
	var recipe := {"symbols": BOOK.snatch, "ending": "imbue", "noise": 0.0, "size": 0.16, "speed": 1.2,
		"comma_s": 0.55, "events": true, "hz": HZ, "screen": get_viewport().get_visible_rect().size}
	for i in 32:
		var pen := HookPen.new(first_hand + i)
		pen.body = ci.cam.unproject_position(f.torso.global_position)
		var path := pen.draw(recipe)
		var shift := path.crosshair - path.points[0]
		for j in path.points.size():
			path.points[j] += shift
		var preview := d.caster.recognizer.recognize(path, d.caster.read_opts())
		if preview.quality != RecognitionResult.Quality.CLEAN or preview.ending != "imbue" or preview.glyphs.map(func(g): return g.symbol) != BOOK.snatch:
			continue
		await draw(d.yard, path, ci.wand_hand())
		if ci.charged():
			d.caster.drop_charge("dropped")
		await Kit.steps(self, 3)
		if is_instance_valid(pairs_in(d).last) and pairs_in(d).last.spec.form == "imbue":
			c = pairs_in(d).last
			break
		await Kit.steps(self, 38)
	if _paid(c, "imbue"):
		var out := []
		c.paint(out)
		t.check(c.coat > 0.0 and out.size() > 34 and c.struck.is_empty(), "small hands guarding the caster")
		var h := HitEvent.new()
		h.caster_id = 1
		h.school = "earth"
		h.kind = "blunt"
		h.point = f.torso.global_position
		h.velocity = Vector3.LEFT * 7.5
		h.mass_kg = 0.8
		f.untouchable = false
		d.yard.hits.push(h, f, f.torso)
		d.yard.hits.drain()
		t.check(c.told.has("shed") and c.coat == 0.0, "the coat answers once in the trial")
	await shut(d)
