extends "res://tests/pair_wave_kit.gd"
## Test with a live caster, the room's swept hit, burning parts and a real roof.
const BATCH := ["drizzle"]
const Arc := preload("res://scripts/duel/pairs/pulse_arc.gd")


func test_every_form_reaches_him() -> void:
	await forms_on_a_man(BATCH)


func test_every_form_on_a_beast() -> void:
	await forms_on_a_beast(BATCH)


func test_the_rival_has_them_too() -> void:
	await from_the_other_seat(BATCH)


func _kindle(f: Fighter) -> bool:
	return not Fire.add_spot(f.torso, "fire", 4.0, f.torso.global_position + Vector3.RIGHT * 0.14).is_empty()


func test_follows_the_hat_puts_out_fire_and_invites_lightning() -> void:
	var m := await lab_match(BOOK.drizzle)
	await lane(m, 6.0)
	var f := m.wizard(1).f
	var hits := []
	m.court.hits.landed.connect(func(h: HitEvent, who: Fighter, _p: VoxelPart, _res: Dictionary) -> void:
		if who == f and h.get_meta(&"pair", "") == "shadow+water":
			hits.append(h))
	var c := await cast_pair(m, BOOK.drizzle, "bolt", f.torso.global_position)
	if t.check(c != null and not c.lasting and c.ev.mana_before > c.ev.mana_after and not c.thrown.is_empty(),
			"paid Shadow then Water, one swept wisp, no zone slot"):
		var told: Dictionary = c.told
		var budget: float = c.budget
		t.check(_kindle(f) and Fire.is_burning(f), "his torso is alight while the wisp travels")
		if t.check(await until(HZ, func(): return told.has("cloud")), "one cloud appears"):
			t.check(told.has("doused") and not Fire.is_burning(f), "giving him rain costs us the flames")
			var q: Dictionary = c.showers[0]
			var first: Vector3 = q.at
			var foot := foot_of(f)
			f.teleport(foot + Vector3.BACK * 1.58, true)
			await Kit.steps(self, 19)
			t.check(first.distance_to(q.at) > 1.1 and (q.at as Vector3).distance_to(f.head.global_position) < 1.42,
				"the dark cloud follows his head")
			var art := []
			c.paint(art)
			t.check(art.size() > 90 and c.glows().is_empty(), "a substantial unlit cloud and falling drops")
			t.check(not pairs_of(m).soaked(foot) and not pairs_of(m).soaked(foot_of(f)), "no conductive puddle at either position")
			t.check(_kindle(f), "a new fire reaches him")
			await Kit.steps(self, 14)
			t.check(not Fire.is_burning(f), "fresh sparks die between downpours")
			t.check(await until(HZ, func(): return int(told.get("rain", 0)) > 1), "wetness is renewed")
			t.check(Arc.conductive(c, f) and float(Matter.current.read(f.torso).wet) >= 0.5, "real lightning reads the rain on his body")
			t.check(hits.size() == 1 and hits[0].school == "shadow" and hits[0].momentum() <= budget and not hits[0].can_sever,
				"the whole shower pays only one non-severing impact")
			await Kit.steps(self, 3 * HZ)
			t.check(not is_instance_valid(c) and f.alive, "the personal cloud expires on its own")
	await Kit.close(self, m)


func test_a_roof_takes_the_cloud_off_and_never_restarts_it() -> void:
	var m := await lab_match(BOOK.drizzle)
	await lane(m, 6.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.drizzle, "bolt", f.torso.global_position)
	if t.check(c != null, "a paid wisp"):
		var told: Dictionary = c.told
		if t.check(await until(HZ, func(): return told.has("cloud")), "in the open sky"):
			var foot := foot_of(f)
			var canopy := StaticBody3D.new()
			canopy.collision_layer = VoxelPart.LAYER_WORLD
			canopy.collision_mask = 0
			var shape := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = Vector3(2.7, 0.22, 2.7)
			shape.shape = box
			canopy.add_child(shape)
			m.court.add_child(canopy)
			var under := foot + Vector3.BACK * 2.41
			canopy.global_position = under + UP * 3.64
			await Kit.steps(self, 13)
			t.check(not told.has("roof"), "a gallery to one side does not count")
			f.teleport(under, true)
			t.check(await until(24, func(): return told.has("roof")), "a solid gallery overhead strips the cloud")
			f.teleport(foot, true)
			var old := int(told.rain)
			await Kit.steps(self, HZ + 6)
			t.check(int(told.rain) == old, "stepping back out never re-arms the weather")
	await Kit.close(self, m)


func test_mantle_has_both_weather_counters() -> void:
	for school: String in ["air", "ice"]:
		var m := await lab_match(BOOK.drizzle)
		await lane(m, 5.0)
		var me := m.wizard(0).f
		var c := await cast_pair(m, BOOK.drizzle, "imbue", m.wizard(1).f.torso.global_position, 0.16)
		if t.check(c != null and c.coat > 0.0 and c.showers.size() == 1, "a paid fireproof mantle"):
			var told: Dictionary = c.told
			t.check(_kindle(me), "a real spark")
			await Kit.steps(self, 14)
			t.check(told.has("doused") and not Fire.is_burning(me), "the mantle puts its owner's sparks out")
			var at: Vector3 = c.showers[0].at
			pairs_of(m).touch(school, "blunt", at + Vector3.RIGHT * 3.0)
			t.check(not c.showers.is_empty(), "the counter must reach this cloud")
			pairs_of(m).touch(school, "blunt", at)
			t.check(c.showers.is_empty() and c.coat == 0.0 and told.has("snow" if school == "ice" else "blown"),
				"ice snows it out, air blows it away")
			var art := []
			c.paint(art)
			t.check(art.size() >= 36, "the weather breaks visibly")
			# Let the ordinary residual wetness dry. No new shower may follow.
			Matter.current.state_of(me.torso).wet = 0.0
			t.check(_kindle(me), "a spark after the counter")
			await Kit.steps(self, 14)
			t.check(Fire.is_burning(me), "fire works again after the cloud is gone")
		await Kit.close(self, m)


func test_ward_and_light_answer_the_flying_wisp() -> void:
	for shield: bool in [true, false]:
		var m := await plain({"book": wide()})
		await lane(m, 6.0)
		var ci := m.court.caster
		if shield:
			ci.press(1 - ci.wand_hand())
			await Kit.steps(self, 20)
		var c := await rival_casts(m, BOOK.drizzle)
		if t.check(c != null and not c.thrown.is_empty(), "the rival's real wisp is still flying"):
			var told: Dictionary = c.told
			if not shield:
				var p: SolidPieces.Piece = c.thrown.front()
				var initial := p.vel.normalized()
				pairs_of(m).touch("light", "burn", p.pos)
				t.check(told.has("turned") and c.look.bright and p.vel.normalized().dot(initial) < 0.85,
					"Light exposes the wisp and turns its real velocity")
			await Kit.steps(self, HZ)
			t.check(not told.has("cloud") and not told.has("tap"), "neither answer leaves a mark behind")
			if shield:
				t.check(told.has("ward"), "the curved Ward took the wisp")
		if shield:
			ci.unpress(1 - ci.wand_hand())
		await Kit.close(self, m)


func test_rain_on_a_real_moving_beast() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var way := (d.player() - a.pos()).slide(UP).normalized()
	d.wizard.f.teleport(Vector3(a.pos().x, d.player().y - d.wizard.f.torso.global_position.y, a.pos().z) + way * 5.0, true)
	await Kit.steps(self, 20)
	var cells: int = a.visual.cell_count()
	var c := await cast_at(d, a, BOOK.drizzle)
	if t.check(c != null, "a paid Shadow then Water in a creature room"):
		var told: Dictionary = c.told
		if t.check(await until(2 * HZ, func(): return told.has("cloud")), "a cloud over the beast"):
			await Kit.steps(self, 8)
			t.check(a.alive and a.visual.cell_count() < cells and a.last_spell_id == c.trial_id, "its skin takes the single story blow")
			t.check(float(Matter.current.read(a.torso).wet) > 0.5 and Arc.conductive(c, a),
				"the beast itself is soaked, even after the story contact is rebuilt")
			var at: Vector3 = c.showers[0].at
			pairs_in(d).touch("ice", "blunt", at)
			t.check(told.has("snow") and c.showers.is_empty(), "a creature's cloud can also be frozen away")
	await shut(d)


func test_the_bot_does_not_put_out_visible_enemy_fire() -> void:
	var m := await duel({"foe": "bot", "bot_tier": 5})
	await lane(m, 7.0)
	await until(HZ, func(): return m.bot._pairs != null)
	m.bot.set_physics_process(false)
	var f := m.wizard(0).f
	aim_at(m, f.torso.global_position, 1)
	var eyes := BotEyes.new(0.2)
	var me := {"pos": m.wizard(1).f.torso.global_position, "mana": 100.0, "down": false}
	t.check(eyes.see(m.court, m.inputs[1], 10.0).is_empty(), "the first glance is buffered")
	var clean := eyes.see(m.court, m.inputs[1], 10.24)
	if t.check(not clean.foe.is_empty() and _kindle(f), "the rival has a view of the flame"):
		t.check(eyes.see(m.court, m.inputs[1], 10.28).is_empty(), "fire is subject to the usual reaction delay")
		var seen := eyes.see(m.court, m.inputs[1], 10.5)
		t.check(not clean.foe.has("flames") and seen.foe.get("flames", false), "the old sighting stays cold")
		var can_offer := func(foe: Dictionary) -> bool:
			var options: Array = m.bot._pairs.reasons(me, foe.merged({"drawing": true}, true), ["bolt"])
			return options.any(func(x): return x.pair == "shadow+water")
		t.check(can_offer.call(clean.foe) and not can_offer.call(seen.foe), "once the flame is seen, avoid dousing the foe")
	await Kit.close(self, m)
