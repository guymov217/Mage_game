extends "res://tests/size_wind_kit.gd"
## Imbue measures the caster directly. It needs no incoming hit.
const ID := "sundial"
const ORDER := "shadow+size"
const Sun := preload("res://scripts/duel/pairs/shadow_projection.gd")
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
		if not windy_paid(c, ID, form) or not _paid_sweep(w, m.casters[0], c, ID + " " + form):
			await Kit.close(self, m)
			continue
		var notes: Dictionary = c.told
		var budget: float = c.budget
		var given: Dictionary = c._given
		if form in ["wall", "rune"]:
			await Kit.steps(self, HZ / 2)
			t.check(hits.is_empty(), form + " waits for entry")
			f.teleport(spot, true)
		var speed := 0.0
		for i in HZ * 2:
			await get_tree().physics_frame
			speed = maxf(speed, f.torso.linear_velocity.length())
			if notes.has("measured") and i > HZ / 2:
				break
		if form == "beam":
			t.check(is_instance_valid(c) and c.held > 0.45, "still streaming after the body follows")
			m.court.caster.unpress(m.court.caster.wand_hand())
		print("SUNDIAL duel ", form, " ", events, " speed ", speed)
		t.check(wearer.has_meta(&"measure_owner") and events.count("measured") == 1, form + " one active body change")
		if form == "imbue":
			t.check(hits.is_empty() and not f.has_meta(&"measure_owner"), "the caster alone")
		else:
			t.check(hits.size() == 1 and w.landed and w.affected and w.struck.has(w.target) and events.count("pressure") == 1, form + " one paid hit")
			var spent := float(given.get(w.target, 0.0))
			t.check(spent > 0.0 and spent <= budget + 0.001 and f.alive and speed > 0.7, form + " bounded shove")
			t.check(_voxels(f) < w.before or _open_cells(f) > w.opened, form + " removes real matter")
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
		var skin := a.visual.scale
		var wearer: Fighter = d.wizard.f if form == "imbue" else a
		_lamp(d.yard, wearer.torso.global_position + HIGH)
		var events := _log_steps(pairs_in(d))
		var w := _watch_sweep(pairs_in(d), d.caster, a, ID, form)
		var c := await coat_in_room(d, a, BOOK[ID]) if form == "imbue" else await cast_at(d, a, BOOK[ID], form)
		if _paid_sweep(w, d.caster, c, ID + " " + form) and t.check(_story_receipt(c, ID, form), "trial paid " + form):
			t.check(w.trial > 0 and d.projectiles.event_for(w.trial) == c.ev, form + " exact trial")
			var measured := await until(5 * HZ, func(): return events.has("measured"))
			print("SUNDIAL toad ", form, " ", events, " travel ", initial.distance_to(a.pos()))
			t.check(measured and wearer.has_meta(&"measure_owner") and events.count("measured") == 1, form + " measured in trial")
			t.check(initial.distance_to(a.pos()) > 0.01, form + " a moving creature")
			if form == "imbue":
				t.check(not w.affected and not a.has_meta(&"measure_owner"), "caster alone took the step")
			else:
				t.check(_sweep_loss(w, a) and events.count("pressure") == 1, form + " the toad lost cells to this paid cast")
				if form == "bolt" and measured:
					await Kit.steps(self, 5)
					t.check(a.has_meta(&"measure_owner") and a.visual.scale.x < skin.x, "high lamp keeps the animated toad smaller: " + str(a.visual.scale))
					c.retire()
					t.check(not a.has_meta(&"measure_owner") and a.visual.scale.is_equal_approx(skin), "retirement immediately restores the toad's pose")
		if form == "beam":
			d.yard.caster.unpress(d.yard.caster.wand_hand())
		await shut(d)


func test_low_and_high_snapshot_and_restoration() -> void:
	var lengths := []
	for grow: bool in [true, false]:
		var m := await duel()
		await lane(m, 5.0, 5.0)
		var f := m.wizard(1).f
		var before := Knockback.body_mass(f)
		var lamp := _lamp(m.court, f.torso.global_position + (HIGH if grow else LOW))
		var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
		if windy_paid(c, ID, "bolt"):
			var notes: Dictionary = c.told
			lamp.global_position = f.torso.global_position + (LOW if grow else HIGH)
			if t.check(await until(HZ, func(): return notes.has("projected")), "a visible fixture at contact"):
				lengths.append(float(notes.projected))
				t.check(not f.has_meta(&"measure_owner") and not notes.has("measured"), "the silhouette precedes the body")
				lamp.global_position = f.torso.global_position + (HIGH if grow else LOW)
				if t.check(await until(HZ, func(): return notes.has("measured")), "body follows"):
					t.eq(notes.measured, Tuning.f("size.payload_step_up" if grow else "size.payload_step_down"), "snapshot survives moving the lamp")
					t.check(Knockback.body_mass(f) > before if grow else Knockback.body_mass(f) < before, "physical mass follows")
					t.check(await until(5 * HZ, func(): return notes.has("restored")), "expires")
					t.check(not f.has_meta(&"measure_owner") and is_equal_approx(Knockback.body_mass(f), before), "mass restored")
		await Kit.close(self, m)
	t.check(lengths.size() == 2 and lengths[0] > lengths[1] + 0.7, "long vs short projected length " + str(lengths))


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
