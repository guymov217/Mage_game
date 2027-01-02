extends "res://tests/size_wind_kit.gd"
## Imbue measures the caster directly. It needs no incoming hit.
const ID := "sundial"
const ORDER := "shadow+size"
const Sun := preload("res://scripts/duel/pairs/shadow_projection.gd")
const Growing := preload("res://scripts/ordan/growing_wizard.gd")
const ENDINGS := ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"]
const LOW := Vector3(2.7, 0.92, 0.0)
const HIGH := Vector3(0.18, 3.8, 0.0)


func _lamp(yard: Courtyard, at: Vector3) -> OmniLight3D:
	for other: Light3D in Sun.fixtures(yard):
		other.hide()
	var lamp := OmniLight3D.new()
	yard.add_child(lamp)
	lamp.global_position = at
	lamp.light_energy = 14.0
	lamp.omni_range = 15.0
	return lamp


func _log_steps(home: Node) -> Array:
	var events := []
	home.said.connect(func(c: Node, event: String):
		if c.spec.subject == "shadow" and c.spec.payload == "size":
			events.append(event))
	return events


func test_duel_endings_and_sustained_ray() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ENDINGS, ORDER)
	for form: String in ENDINGS:
		var m := await lab_match(BOOK[ID]) if form in ["imbue", "raise"] else await duel()
		await lane(m, 1.5 if form in ["burst", "nova"] else 5.0, 5.0)
		var f := m.wizard(1).f
		var wearer := m.wizard(0).f if form == "imbue" else f
		var base_mass := Knockback.body_mass(wearer)
		_lamp(m.court, wearer.torso.global_position + HIGH)
		var foot := foot_of(f)
		var spot := f.torso.global_position
		if form == "rune":
			spot = foot
			f.teleport(foot + Vector3.BACK * 3.6, true)
		elif form in ["wall", "raise"]:
			spot = foot - Vector3.RIGHT
		var events := _log_steps(pairs_of(m))
		var w := _watch_sweep(pairs_of(m), m.casters[0], f, ID, form)
		var hits := gravity_hits(m, f, ORDER)
		var c := await cast_pair(m, BOOK[ID], form, spot, 0.16 if form == "imbue" else 0.23)
		if not windy_paid(c, ID, form) or not t.check(not w.is_empty(), form + " direct witness") \
				or not _paid_sweep(w, m.casters[0], c, ID + " " + form):
			await Kit.close(self, m)
			continue
		var notes: Dictionary = c.told
		var budget: float = c.budget
		var given: Dictionary = c._given
		var ok: bool = t.check(c.source == m.wizard(0).f and c.ev == m.casters[0].last_event, form + " paid by this wizard")
		if form in ["wall", "rune"]:
			await Kit.steps(self, HZ / 2)
			ok = t.check(hits.is_empty() and w.struck.is_empty(), form + " waits for entry") and ok
			f.teleport(spot, true)
		var speed := 0.0
		var lost := 0
		for i in HZ * 3:
			await get_tree().physics_frame
			if form == "beam" and i == HZ:
				ok = t.check(is_instance_valid(c) and c.held > 0.45 and not notes.has("measured"), "the ray holds his shadow, and the body waits") and ok
				m.court.caster.unpress(m.court.caster.wand_hand())
			if not f.alive:
				break
			speed = maxf(speed, f.torso.linear_velocity.length())
			lost = maxi(lost, int(w.before) - _voxels(f))
			if notes.has("measured") and i > HZ / 2:
				break
		print("SUNDIAL duel ", form, " ", events, " speed ", speed)
		ok = t.check(wearer.get_meta(&"measure_owner", 0) == w.release and events.count("measured") == 1,
			form + " one active body change from this cast") and ok
		for body_id: int in given:
			var amount: float = given[body_id]
			ok = t.check(is_finite(amount) and amount >= 0.0 and amount <= budget + 0.001, form + " per-body budget") and ok
		if form == "imbue":
			await Kit.steps(self, HZ / 2)
			var altered := Knockback.body_mass(wearer)
			var factor := float(notes.get("measured", 1.0))
			ok = t.check(factor > 0.0 and (factor - 1.0) * (altered - base_mass) > 0.0,
				"the real caster changed mass in the measured direction") and ok
			ok = t.check(await until(5 * HZ, func(): return notes.has("restored")), "the caster lease expires") and ok
			await until(HZ, func(): return wearer.grown == 1.0)
			ok = t.check(not wearer.has_meta(&"measure_owner") and absf(Knockback.body_mass(wearer) - base_mass) < 0.5,
				"the caster returned to the original mass") and ok
			ok = t.check(f.alive and wearer.alive and hits.is_empty() and not w.affected and not w.landed and w.struck.is_empty()
					and given.is_empty() and not f.has_meta(&"measure_owner"), "the caster alone") and ok
			if ok:
				print("WAVE ", ID, " ", form, " self mass ", base_mass, " -> ", altered, " -> ", Knockback.body_mass(wearer))
		else:
			var spent := float(given.get(w.target, 0.0))
			var opened := _open_cells(f) - int(w.opened)
			ok = t.check(hits.size() == 1 and w.landed and w.affected and w.struck.has(w.target)
					and events.count("pressure") == 1 and notes.get("paid_off") == f, form + " one paid hit") and ok
			ok = t.check(spent > 0.0 and spent <= budget + 0.001 and f.alive and speed > 0.7, form + " bounded shove") and ok
			ok = t.check(_voxels(f) < w.before or opened > 0, form + " removes real matter") and ok
			if ok:
				print("WAVE %-12s %-6s  %.1f of %.0f N s, %.1f m/s, voxels %d, opened %d, blood %.0f, %s" % [
					ID, form, spent, budget, speed, lost, opened, f.blood, events])
		await Kit.close(self, m)


func test_moving_trial_endings() -> void:
	for form: String in ENDINGS:
		var d := await room("alchemy_toad")
		var a: Creature = d.active[0]
		var way := (d.player() - a.pos()).slide(UP).normalized()
		var gap := 2.4 if form in ["nova", "burst"] else 5.0
		d.wizard.f.teleport(a.pos().slide(UP) + way * gap, true)
		await Kit.steps(self, 20)
		var initial := a.pos()
		var wearer: Fighter = d.wizard.f if form == "imbue" else a
		_lamp(d.yard, wearer.torso.global_position + HIGH)
		var events := _log_steps(pairs_in(d))
		var w := _watch_sweep(pairs_in(d), d.caster, a, ID, form)
		var c := await coat_in_room(d, a, BOOK[ID]) if form == "imbue" else await cast_at(d, a, BOOK[ID], form)
		if t.check(not w.is_empty(), form + " live trial witness") and _paid_sweep(w, d.caster, c, ID + " " + form) \
				and t.check(_story_receipt(c, ID, form), "trial paid " + form):
			var ok: bool = t.check(w.trial > 0 and c.trial_id == w.trial and d.projectiles.event_for(w.trial) == c.ev,
				form + " exact trial")
			var measured := await until(5 * HZ, func(): return events.has("measured"))
			var travel := initial.distance_to(a.pos()) if is_instance_valid(a) else 0.0
			print("SUNDIAL toad ", form, " ", events, " travel ", travel)
			ok = t.check(measured and is_instance_valid(wearer) and wearer.get_meta(&"measure_owner", 0) == w.release
					and events.count("measured") == 1, form + " measured in trial") and ok
			ok = t.check(travel > 0.01, form + " a moving creature") and ok
			if form == "imbue":
				t.check(not w.affected and w.struck.is_empty() and is_instance_valid(a)
					and not a.has_meta(&"measure_owner"), "caster alone took the step")
			else:
				ok = t.check(_sweep_loss(w, a) and events.count("pressure") == 1,
					form + " the toad lost cells to this paid cast") and ok
				if ok and form != "bolt":
					print("BEAST-FORM %-12s %-6s cells %d, %s" % [ID, form, w.lost, events])
		if form == "beam":
			d.yard.caster.unpress(d.yard.caster.wand_hand())
		await shut(d)


## The lamp decides, up to the last moment: it is moved during the tell and the answer turns over.
func test_whoever_moves_the_lamp_decides() -> void:
	for grow: bool in [true, false]:
		var m := await duel()
		await lane(m, 5.0, 5.0)
		var f := m.wizard(1).f
		var before := Knockback.body_mass(f)
		var lamp := _lamp(m.court, f.torso.global_position + (HIGH if grow else LOW))
		var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
		if windy_paid(c, ID, "bolt"):
			var notes: Dictionary = c.told
			if t.check(await until(HZ, func(): return notes.has("projected")), "a visible fixture at contact"):
				t.check(not f.has_meta(&"measure_owner") and not notes.has("measured"), "the silhouette precedes the body")
				await Kit.steps(self, HZ / 3)
				lamp.global_position = f.torso.global_position + (LOW if grow else HIGH)
				await Kit.steps(self, HZ / 3)
				t.check(not notes.has("measured"), "most of a second to act in")
				if t.check(await until(HZ, func(): return notes.has("measured")), "body follows"):
					var since: float = c.age
					t.eq(notes.measured, Tuning.f("size.payload_step_up" if grow else "size.payload_step_down"), "the last reading counts")
					await Kit.steps(self, HZ)      # (he grows into it)
					t.check(Knockback.body_mass(f) > before if grow else Knockback.body_mass(f) < before, "physical mass follows")
					t.check(await until(6 * HZ, func(): return notes.has("restored")), "expires")
					t.check(not is_instance_valid(c) or absf(c.age - since - 4.0) < 0.3, "after four seconds")
					await until(HZ, func(): return f.grown == 1.0)
					t.check(not f.has_meta(&"measure_owner") and absf(Knockback.body_mass(f) - before) < 0.5, "mass restored")
		await Kit.close(self, m)


func test_a_step_into_the_dark_saves_him() -> void:
	var m := await duel()
	await lane(m, 5.0, 5.0)
	var f := m.wizard(1).f
	var lamp := _lamp(m.court, f.torso.global_position + LOW)
	var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
	if windy_paid(c, ID, "bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ, func(): return notes.has("projected")), "his shadow lies there"):
			lamp.light_energy = 0.0
			lamp.visible = false
			await Kit.steps(self, HZ + HZ / 4)
			t.check(notes.has("lost") and not notes.has("measured") and not f.has_meta(&"measure_owner"), "no light, no shadow, no size")
	await Kit.close(self, m)


## The dark block is cover as tall as its shadow is long.
func test_the_block_grows_and_sinks_with_the_lamp() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m, 8.0, 5.0)
	var at := m.wizard(0).f.torso.global_position.slide(Vector3.UP) + Vector3.RIGHT * 2.6
	var lamp := _lamp(m.court, at + Vector3(3.2, 1.3, 0.4))
	var c := await cast_pair(m, BOOK[ID], "raise", at)
	if windy_paid(c, ID, "raise"):
		await Kit.steps(self, HZ + HZ / 2)
		var tall: float = c.told.get("block", 0.0)
		t.check(tall > 1.9 and is_instance_valid(c.slab), "a low lamp makes it tall: %.2f" % tall)
		if is_instance_valid(c.slab):
			lamp.global_position = c.post + Vector3(0.1, 4.0, 0.1)
			await Kit.steps(self, HZ + HZ / 2)
			t.check(float(c.told.block) < tall - 0.6, "a high one lets it sink: %.2f" % float(c.told.block))
			var from: Vector3 = c.post + Vector3(-1.5, 0.5, 0)
			var q := PhysicsRayQueryParameters3D.create(from, from + Vector3.RIGHT * 3.0, VoxelPart.LAYER_WORLD)
			t.check(not m.court.get_world_3d().direct_space_state.intersect_ray(q).is_empty(), "it stops a shot")
	await Kit.close(self, m)


func test_blocked_or_extinguished_fixture() -> void:
	for blocked: bool in [true, false]:
		var m := await duel()
		await lane(m, 5.0, 5.0)
		var f := m.wizard(1).f
		var lamp := _lamp(m.court, f.torso.global_position + HIGH)
		if blocked:
			var roof := StaticBody3D.new()
			roof.collision_layer = VoxelPart.LAYER_WORLD
			roof.collision_mask = 0
			var slab := CollisionShape3D.new()
			slab.shape = BoxShape3D.new()
			(slab.shape as BoxShape3D).size = Vector3(4.0, 0.12, 4.0)
			roof.add_child(slab)
			m.court.add_child(roof)
			roof.global_position = f.torso.global_position + HIGH * 0.5
		else:
			lamp.light_energy = 0.0
		var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
		if windy_paid(c, ID, "bolt"):
			var notes: Dictionary = c.told
			await Kit.steps(self, HZ)
			t.check(notes.has("pressure") and notes.has("dark"), "darkness still takes a physical hit")
			t.check(not notes.has("projected") and not notes.has("measured") and not f.has_meta(&"measure_owner"), "no shadow or resize under cover or in darkness")
		await Kit.close(self, m)


func test_dark_and_changed_allegiance_in_trial() -> void:
	for mode: String in ["dark", "ally", "stale"]:
		var d := await room("alchemy_toad")
		var a: Creature = d.active[0]
		var lamp := _lamp(d.yard, a.pos() + HIGH)
		lamp.visible = mode != "dark"
		var w := _watch_sweep(pairs_in(d), d.caster, a, ID, "bolt")
		var skin := a.visual.scale
		var c := await cast_at(d, a, BOOK[ID])
		if _paid_sweep(w, d.caster, c, ID + " " + mode):
			var notes: Dictionary = c.told
			var seen := []
			d.yard.solid.contacted.connect(func(p: SolidPieces.Piece, hit: Dictionary):
				if not is_instance_valid(c) or p.cast != c.cast_id or hit.get("fighter") != a:
					return
				for row: Dictionary in c.home.room.waiting:
					if row.cast == c and row.a == a and row.id == w.trial:
						seen.append(row.contact.get_meta(&"forge_arrival", {}))
						if mode == "ally":
							a.memory["summoner"] = c.source.slot)
			if t.check(await until(2 * HZ, func(): return not seen.is_empty()), "real queued trial contact"):
				if mode == "stale" and t.check(await until(HZ, func(): return notes.has("projected")), "visible shadow before a change of side"):
					a.memory["summoner"] = d.wizard.f.slot
				await Kit.steps(self, HZ / 2)
				if mode == "ally":
					t.check(seen[0].status == -1 and not w.affected and not notes.has("pressure"), "director refused an allied hit")
				else:
					t.check(_sweep_loss(w, a) and seen[0].status == 1, mode + " paid physical impact")
				if mode == "dark":
					t.check(notes.has("dark") and not notes.has("projected"), "no proxy shadow in the dark")
				t.check(not a.has_meta(&"measure_owner") and not notes.has("measured") and a.visual.scale.is_equal_approx(skin), mode + " no creature resize")
		await shut(d)


func test_real_ward_rival_and_bot() -> void:
	await from_the_other_seat([ID])
	await windy_ward(ID)
	await gauge_bot(ORDER)


func test_opposing_light_and_size_break_the_imbue() -> void:
	for other: String in ["surgical", "waxing"]:
		var m := await lab_match(BOOK[ID], {"pairs_both_seats": true})
		await lane(m, 5.0, 5.0)
		var f := m.wizard(0).f
		_lamp(m.court, f.torso.global_position + HIGH)
		var c := await cast_pair(m, BOOK[ID], "imbue", m.wizard(1).f.torso.global_position, 0.16)
		if windy_paid(c, ID, "imbue"):
			var notes: Dictionary = c.told
			if t.check(await until(HZ, func(): return notes.has("measured")), "live imbue"):
				var counter := await rival_casts(m, BOOK[other])
				windy_paid(counter, other, "bolt")
				t.check(await until(HZ, func(): return notes.has("cancelled")), "actual opposing contact " + other)
				t.check(not f.has_meta(&"measure_owner") and notes.has("restored"), "counter cleans up")
		await Kit.close(self, m)


## Whom his long shadow makes big truly grows (growing_wizard.gd): taller on the same floor, heavier, met where he is seen, and himself
## again after. Whom another spell holds at a size already is left alone.
func test_a_giant_truly_grows_and_is_met_where_he_is_seen() -> void:
	var m := await duel()
	await lane(m, 5.0, 5.0)
	var f := m.wizard(1).f
	_lamp(m.court, f.torso.global_position + LOW)
	var kg := Knockback.body_mass(f)
	var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
	if windy_paid(c, ID, "bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(2 * HZ, func(): return notes.has("measured")), "he takes his shadow's size"):
			await Kit.steps(self, HZ)
			t.check(f.grown > 1.5 and f.grown < 1.75, "%.2f times his size" % f.grown)
			t.check(Knockback.body_mass(f) > kg * 2.0, "and heavy: %.0f kg, %.0f before" % [Knockback.body_mass(f), kg])
			var high := f.head.to_global(Vector3(0.0, f.head.half_ext.y * 0.3, 0.0))
			t.check(high.y - f.ground_level > 2.4 and _sole(f) > f.ground_level - 0.1, "on his own feet, his head %.2f m up, his sole at %.2f" % [high.y - f.ground_level, _sole(f) - f.ground_level])
			var p := SolidPieces.Piece.new()
			p.radius = 0.06
			p.caster = m.wizard(0).f
			p.pos = high - Vector3.RIGHT * 2.0
			p.age = 1.0
			var space := m.court.get_world_3d().direct_space_state
			var met := SolidPieces.current.sweep(space, p, Vector3.RIGHT * 4.0)
			t.check(not met.is_empty() and met.collider is VoxelPart and (met.collider as VoxelPart).fighter == f, "a shot at his high head meets him")
			p.pos = high + Vector3.UP * 1.2 - Vector3.RIGHT * 2.0
			t.check(SolidPieces.current.sweep(space, p, Vector3.RIGHT * 3.0).is_empty(), "one above it does not")
			t.check(await until(6 * HZ, func(): return f.grown == 1.0), "and he is himself again")
			t.check(absf(Knockback.body_mass(f) - kg) < 1.0, "his old weight: %.1f kg, %.1f before" % [Knockback.body_mass(f), kg])
	await Kit.close(self, m)


func test_another_spells_giant_is_left_alone() -> void:
	var m := await duel()
	await lane(m, 5.0, 5.0)
	var f := m.wizard(1).f
	_lamp(m.court, f.torso.global_position + HIGH)
	Growing.grow_by(m.wizard(1), 1.4, {"by": m.court})
	await Kit.steps(self, HZ)
	var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
	if windy_paid(c, ID, "bolt"):
		var notes: Dictionary = c.told
		t.check(await until(2 * HZ, func(): return notes.has("refused")) and not notes.has("measured"), "his size is taken: %s" % [notes.get("refused", "")])
		t.check(absf(f.grown - 1.4) < 0.03, "and stays what the other made it: %.2f" % f.grown)
	await Kit.close(self, m)


func _sole(f: Fighter) -> float:
	var low := INF
	for p: VoxelPart in f.parts:
		if is_instance_valid(p) and not p.severed and not p.missing:
			var b := p.global_basis
			low = minf(low, p.global_position.y - Vector3(b.x.y, b.y.y, b.z.y).abs().dot(p.half_ext))
	return low
