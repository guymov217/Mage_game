extends "res://tests/return_kit.gd"
const ID := "keystone_return"


func test_a_breach_in_each_form() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "earth then time")
	await forms_on_a_man([ID])


func test_moving_beast_and_real_coat() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)
	await story_contact(ID)
	await story_contact(ID, true)
	await story_contact(ID, false, "shed", true)


func test_rival_ward_and_friend() -> void:
	await from_the_other_seat([ID])
	await winter_ward(ID)
	await quarry_friends(ID)


func test_bot_alternatives() -> void:
	await quarry_bot(true)


func test_reserved_crater_tracks_the_original_limb_once() -> void:
	for stop: bool in [false, true]:
		var m := await duel()
		await lane(m, 6.4, 5.0)
		var f := m.wizard(1).f
		var hits := quarry_hits(m, f, "earth+time")
		var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
		if winter_paid(c, ID, "bolt"):
			var marks: Dictionary = c.told
			var cap: float = c.budget
			var moved := []
			c.body_affected.connect(func(who: Fighter): moved.append(who))
			if t.check(await until(HZ, func(): return not hits.is_empty()), "original earth hit"):
				await Kit.steps(self, HZ / 3)
				t.check(hits.size() == 1 and not marks.has("crater"), "golden chips stay out")
				var p: VoxelPart = hits[0].part
				if stop:
					pairs_of(m).touch("chaos", "bolt", p.global_position)
				await Kit.steps(self, HZ)
				if stop:
					t.check(hits.size() == 1 and marks.has("scrambled") and not marks.has("crater"), "Chaos cancels the replay only")
				else:
					t.check(hits.size() == 2 and hits[1].part == p and marks.get("crater") == p, "same crater, one replay")
				t.check(moved == [f], "the echo supplies no new shove")
				check_quarry_cap(hits, cap)
		await Kit.close(self, m)


func _board(m: DuelMatch, at: Vector3) -> Breakable:
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.47, 2.21, 2.05)
	var b := Breakable.make(m.court, "ac_low_wall", "stone", at, 0.0, shape, UP * 1.105, [], {}, false, 1.4)
	b.has_chunk_model = false
	await Kit.steps(self, 3)
	return b


func test_rewind_real_chunk_identity_and_preserve_the_old_gap() -> void:
	var m := await duel()
	await lane(m, 7.8, 5.0)
	var at := foot_of(m.wizard(0).f).lerp(foot_of(m.wizard(1).f), 0.5)
	var box := BoxShape3D.new()
	box.size = Vector3(3.1, 0.92, 0.6)
	var b := Breakable.make(m.court, "ac_low_wall", "stone", at, PI * 0.5, box, UP * 0.46, [], {}, false, 1.3)
	b._assemble()
	var older := {}
	var largest := 0.0
	for part: Dictionary in b._chunks:
		if absf(part.c.x) > largest:
			older = part
			largest = absf(part.c.x)
	if t.check(not older.is_empty(), "native fracture model"):
		older.alive = false
		older.node.visible = false
		older.shape.disabled = true
		b.hp *= 0.75
		var before := b.hp
		await Kit.steps(self, 4)
		var c := await cast_pair(m, BOOK[ID], "bolt", at + UP * 0.48)
		if winter_paid(c, ID, "bolt"):
			var marks: Dictionary = c.told
			if t.check(await until(HZ, func(): return marks.has("breach")), "capped physical impact opens cover"):
				var records: Array = c.loans.duplicate()
				t.check(not records.is_empty() and records.size() <= int(c.cfg.per_prop), "bounded real fragments")
				await Kit.steps(self, HZ / 2)
				for q: Dictionary in records:
					t.check(not q.piece.alive and q.shape.disabled and not q.piece.node.transform.is_equal_approx(q.original), "own shape and mesh actually leave")
				await Kit.steps(self, HZ)
				t.check(is_instance_valid(b) and is_equal_approx(before, b.hp) and not older.alive and older.shape.disabled, "old damage stays put")
				for q: Dictionary in records:
					t.check(q.piece.alive and q.shape == q.piece.shape and not q.shape.disabled and q.piece.node.transform.is_equal_approx(q.original), "same shape and exact transform")
	await Kit.close(self, m)


func test_real_occupant_is_hit_and_cannot_be_entombed() -> void:
	for friendly: bool in [false, true]:
		var m := await duel()
		await lane(m, 8.4, 5.0)
		var owner := m.wizard(0).f
		var f := m.wizard(1).f
		var at := foot_of(owner).lerp(foot_of(f), 0.5)
		var b := await _board(m, at)
		var hits := quarry_hits(m, f, "earth+time")
		var c := await cast_pair(m, BOOK[ID], "bolt", at + UP)
		if winter_paid(c, ID, "bolt"):
			var marks: Dictionary = c.told
			if t.check(await until(HZ, func(): return marks.has("breach")), "a temporary gap"):
				await Kit.steps(self, 5)
				t.check(b.whole_shape.disabled and c.sees(at + UP - Vector3.RIGHT, at + UP + Vector3.RIGHT), "an open line while pieces are apart")
				if friendly:
					winter_friend(owner)
					winter_friend(f)
				f.teleport(at, true)
				await Kit.steps(self, HZ + HZ / 3)
				if friendly:
					t.check(marks.has("waiting") and hits.is_empty() and b.whole_shape.disabled, "even an ally prevents solid closure")
				else:
					t.check(marks.get("ejected") == f and hits.size() == 1, "return hits its occupant only once")
				f.teleport(at + Vector3.RIGHT * 2.2, true)
				await Kit.steps(self, 10)
				t.check(marks.has("set_back") and is_instance_valid(b) and not b.whole_shape.disabled, "solid after vacancy")
		await Kit.close(self, m)


func test_physical_air_and_cancelled_gap() -> void:
	for scene: String in ["open", "screen", "chaos"]:
		var air := scene != "chaos"
		var m := await duel()
		await lane(m, 8.4, 5.0)
		var at := foot_of(m.wizard(0).f).lerp(foot_of(m.wizard(1).f), 0.5)
		var b := await _board(m, at)
		# A second paid shot has an ordinary non-masonry stop out of
		# the direct lane. The original open courtyard stays intact.
		var screen: StaticBody3D
		if scene == "screen":
			screen = StaticBody3D.new()
			screen.collision_layer = VoxelPart.LAYER_WORLD
			var slab := BoxShape3D.new()
			slab.size = Vector3(7.0, 3.5, 0.24)
			var shape := CollisionShape3D.new()
			shape.shape = slab
			screen.add_child(shape)
			m.court.add_child(screen)
			screen.global_position = at + Vector3(-2.0, 1.75, 2.0)
			await Kit.steps(self, 3)
		var c := await cast_pair(m, BOOK[ID], "bolt", at + UP)
		if winter_paid(c, ID, "bolt") and t.check(not c.thrown.is_empty(), "full mass in flight"):
			var marks: Dictionary = c.told
			var p: SolidPieces.Piece = c.thrown[0]
			t.check(is_equal_approx(p.mass_kg, float(Grammar.element("earth").mass)), "unchanged earth mass")
			if air:
				var before := p.vel
				var tapped: Dictionary = c.taps
				var original_id := b.get_instance_id()
				var hp := b.hp
				var contacts := []
				m.court.solid.contacted.connect(func(piece: SolidPieces.Piece, info: Dictionary) -> void:
					if piece == p and info.get("first", false):
						var block := SolidPieces.breakable_of(info.get("collider"))
						contacts.append({"at": info.at, "screen": is_instance_valid(screen) and info.get("collider") == screen,
							"block": block.get_instance_id() if is_instance_valid(block) else 0}))
				t.check(p.in_flight() and p.contacts == 0 and tapped.is_empty(), "clean flight before Air")
				pairs_of(m).touch("air", "burst", p.pos)
				t.check(marks.has("deflected") and p.vel.angle_to(before) > 0.6, "real crosswind")
				var safe := true
				for tick in HZ:
					await Kit.steps(self, 1)
					if not is_instance_valid(b) or b.broken or b.whole_shape.disabled or not is_equal_approx(hp, b.hp) or tapped.has(original_id):
						safe = false
						break
				print("KEYSTONE AIR ", scene, " aimed=", original_id, " first=", contacts, " borrowed=", tapped.keys())
				t.check(safe, "the original slab stays whole, solid and never borrowed")
				if not t.check(contacts.size() == 1 and contacts[0].block != original_id and marks.get("cover") == contacts[0].at,
						"the same diverted shot made a first surface contact outside the intended slab"):
					await Kit.close(self, m)
					continue
				if scene == "screen":
					t.check(contacts[0].screen and tapped.is_empty() and not marks.has("breach") and not b.whole_shape.disabled,
						"the ray went wide and the non-masonry screen cannot be borrowed")
				elif marks.has("breach"):
					var actual: Variant = marks.breach
					t.check(is_instance_valid(actual) and actual.get_instance_id() == contacts[0].block and tapped.size() == 1 and tapped.has(contacts[0].block),
						"only the different masonry struck by the real diverted shot may open")
				else:
					t.check(tapped.is_empty(), "no silent loan from other cover")
			elif t.check(await until(HZ, func(): return marks.get("breach") == b), "real breach in the aimed slab"):
				pairs_of(m).touch("chaos", "bolt", at + UP)
				await Kit.steps(self, HZ * 3 / 2)
				t.check(marks.has("scrambled") and not is_instance_valid(b) and not marks.has("set_back"), "Chaos leaves the gap open")
		await Kit.close(self, m)


func test_rampart_has_one_repair_only() -> void:
	var m := await duel()
	await lane(m, 9.2, 5.0)
	var at := foot_of(m.wizard(0).f).lerp(foot_of(m.wizard(1).f), 0.5)
	var c := await cast_pair(m, BOOK[ID], "wall", at)
	if winter_paid(c, ID, "wall"):
		var marks: Dictionary = c.told
		t.check(not is_instance_valid(c.slab), "tell before the wall")
		if t.check(await until(HZ, func(): return marks.has("soundboard")), "real slab"):
			var wall: Breakable = c.slab
			wall.struck(at + UP, 99.0, Vector3.RIGHT)
			t.check(c.spent and marks.has("breach") and not wall.broken and wall.whole_shape.disabled, "the first lethal blow opens it")
			if t.check(await until(HZ * 2, func(): return marks.has("set_back")), "it rebuilds in an empty lane"):
				wall.struck(at + UP, 99.0, Vector3.RIGHT)
				await Kit.steps(self, 5)
				t.check(not is_instance_valid(wall), "second breach stays")
	await Kit.close(self, m)
