extends "res://tests/flue_kit.gd"
const ID := "ember_drop"
const ORDER := "fire+space"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], ORDER + " endings")
	await forms_on_a_man([ID])


func test_all_endings_on_a_moving_toad() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_other_seat_and_real_ward() -> void:
	await from_the_other_seat([ID])
	await windy_ward(ID)


func test_coat_sender_identity_and_bystander() -> void:
	await windy_sleeve(ID)
	await windy_beast(ID, false)
	await windy_beast(ID, true)


func test_bot_opportunities() -> void:
	await flue_bot(true)
	await friendly_flue(ID, ORDER)


func test_one_pass_and_the_boot_lands_in_the_touched_patch() -> void:
	for water: bool in [false, true]:
		var m := await duel()
		await lane(m, 5.8, 5.0)
		var f := m.wizard(1).f
		var hits := gravity_hits(m, f, ORDER)
		var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
		if windy_paid(c, ID, "bolt"):
			var notes: Dictionary = c.told
			var budget: float = c.budget
			if t.check(await until(HZ, func(): return notes.has("passed")), "the whole body fitted through the threshold"):
				var q: Dictionary = c.drops[0]
				t.check(notes.has("pressure") and q.passes == 1 and f.has_meta(&"freefall_first"), "one pass after the hit")
				t.check(absf(f.torso.global_position.y - float(q.y) - Tuning.f("space.drop_height_m")) < 0.21, "real body over its own mark")
				t.check(not RuneTrap.claim_control(f, 0.1), "the fall is the only control")
				var art := []
				c.paint(art)
				t.check(art.size() > 100 and not notes.has("boot"), "two live mouths before the landing")
				if water:
					pairs_of(m).touch("water", "bolt", q.at)
					t.check(notes.has("quenched") and not q.patch.hot and not q.done, "wet ash, same flight")
				if t.check(await until(HZ * 2, func(): return notes.has("landed")), "a real fall to the floor"):
					await Kit.steps(self, 5)
					t.check(q.done and q.passes == 1 and not f.has_meta(&"floor_door_cast") and not f.has_meta(&"freefall_first"), "no residual motion permission")
					t.check(notes.has("boot") != water, "only dry embers catch")
					if not water and notes.has("boot"):
						t.check(notes.boot in RuneTrap.shins_of(f) and (Fire.is_burning(f) or ClothLayer.burning(f)), "real fire on a lower leg")
					if t.check(hits.size() == 2, "first wound and reserved fall only"):
						var total: float = hits[0].h.momentum() + hits[1].h.momentum()
						t.check(f.alive and total <= budget + 0.001 and hits[1].part in RuneTrap.shins_of(f), "leg landing inside one paid budget")
		await Kit.close(self, m)


func test_arcane_or_one_paid_sideways_dodge_ends_the_trip() -> void:
	for dash: bool in [false, true]:
		var m := await duel()
		await lane(m, 5.75, 5.0)
		var f := m.wizard(1).f
		var dodge := DuelDodge.of_fighter(f)
		var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
		if windy_paid(c, ID, "bolt"):
			var notes: Dictionary = c.told
			if t.check(await until(HZ, func(): return f.has_meta(&"freefall_first")), "one airborne dodge window"):
				var charges := dodge.charges
				if dash:
					t.check(not dodge.dodge(c.flat_aim()) and dodge.dodge(c.flat_aim().cross(UP)), "only a normal lateral dodge works")
				else:
					pairs_of(m).touch("arcane", "bolt", notes.exit)
				await Kit.steps(self, HZ)
				t.check(notes.has("escaped" if dash else "closed") and not notes.has("landed"), "no synthetic landing after release")
				t.check(not f.has_meta(&"freefall_first") and not f.has_meta(&"floor_door_cast") and dodge.charges == charges - int(dash), "ordinary charge cost and cleanup")
		await Kit.close(self, m)


func test_a_low_ceiling_or_earlier_control_refuses_the_warp() -> void:
	for roof: bool in [true, false]:
		var m := await duel()
		await lane(m, 6.0, 5.0)
		var f := m.wizard(1).f
		if roof:
			flue_cover(m.court, foot_of(f) + UP * 2.6, Vector3(3.1, 0.17, 3.1))
		var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
		if windy_paid(c, ID, "bolt"):
			var notes: Dictionary = c.told
			if not roof:
				t.check(RuneTrap.claim_control(f, 1.3), "older spell already owns control")
			await Kit.steps(self, HZ)
			t.check(notes.has("pressure") and notes.has("obstructed" if roof else "immune"), "a real impact without a safe pass")
			t.check(not notes.has("passed") and not f.has_meta(&"floor_door_cast") and f.alive, "no hidden warp")
		await Kit.close(self, m)


func test_water_deflects_the_actual_fireball_only_once() -> void:
	var m := await duel()
	await lane(m, 8.64, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
	if windy_paid(c, ID, "bolt") and t.check(c.thrown.size() == 1, "a single live projectile"):
		var p: SolidPieces.Piece = c.thrown[0]
		var v := p.vel
		var notes: Dictionary = c.told
		pairs_of(m).touch("water", "bolt", p.pos)
		var turn := p.vel
		pairs_of(m).touch("water", "bolt", p.pos)
		t.check(notes.get("deflected") == p.id and v.angle_to(turn) > 0.6 and p.vel.is_equal_approx(turn), "water turned that same ball once")
		await Kit.steps(self, HZ)
		t.check(not notes.has("pressure") and not notes.has("passed"), "no impact at the original crosshair")
	await Kit.close(self, m)


func test_the_wall_resolves_the_first_hit_before_the_body_passes() -> void:
	var m := await duel()
	await lane(m, 5.83, 5.0)
	var f := m.wizard(1).f
	var impacts := []
	m.court.hits.landed.connect(func(h: HitEvent, body: Fighter, p: VoxelPart, _outcome: Dictionary) -> void:
		if body == f and h.school == "fire" and h.get_meta(&"pair", "") == ORDER:
			impacts.append({"translated":f.has_meta(&"floor_door_cast"), "gap":p.global_position.distance_to(h.point)}))
	var c := await cast_pair(m, BOOK[ID], "wall", foot_of(f))
	if windy_paid(c, ID, "wall") and t.check(_story_receipt(c, ID, "wall"), "one actual paid wall"):
		var notes: Dictionary = c.told
		t.check(not c.gates.is_empty() and impacts.is_empty(), "a visible opening before any contact")
		if t.check(await until(HZ * 2, func(): return notes.has("passed")), "the wall really moved the body"):
			if t.check(impacts.size() == 1 and not notes.has("boot"), "one resolved front, no burn before landing"):
				t.check(not impacts[0].translated and float(impacts[0].gap) < 0.78, "queued impact still on the torso when applied")
			t.check(c._front_wait.is_empty(), "no pending contact left on the passage")
	await Kit.close(self, m)


func test_the_director_writes_the_toad_hit_before_any_transfer() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var home := pairs_in(d)
	var way := (d.player() - a.pos()).slide(UP).normalized()
	d.wizard.f.teleport(a.pos().slide(UP) + way * 2.4, true)
	await Kit.steps(self, 20)
	var stages := []
	var premature := []
	home.said.connect(func(cast: Node, event: String) -> void:
		if cast.source != d.wizard.f or cast.spec.subject != "fire" or cast.spec.payload != "space":
			return
		if event == "pressure" and cast.told.pressure == a.get_instance_id():
			stages.append(cast._queued_front(a))
		if event == "passed" and cast.told.passed == a and a.last_spell_id != cast.trial_id:
			premature.append(cast.trial_id))
	var watch := _watch_sweep(home, d.caster, a, ID, "nova")
	var c := await cast_at(d, a, BOOK[ID], "nova")
	if t.check(not watch.is_empty(), "tracked Ember Drop") and _paid_sweep(watch, d.caster, c, "toad fire"):
		t.check(await until(2 * HZ, func(): return _sweep_loss(watch, a)), "the original fire burst lands on the moving creature")
		t.check(stages == [true] and premature.is_empty(), "one queued fire front, no earlier passage")
	await shut(d)
