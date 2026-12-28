extends "res://tests/size_wind_kit.gd"
const ID := "rime_puck"
const ORDER := "ice+size"


func test_grown_receiver_slows_a_walk_and_releases_on_fire() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var who := a.get_instance_id()
	var c := await cast_at(d, a, BOOK[ID])
	if not windy_paid(c, ID, "bolt"):
		await shut(d)
		return
	var ready := await until(2 * HZ, func():
		return is_instance_valid(c) and c.told.get("pressure") == who and c.told.get("creak") == who and c.changes.has(who) and c.mobile(a))
	if t.check(ready, "the actual grown creature owns the frost skin"):
		var nominal := float(a.cfg.speed)
		var rate := float(c.cfg.pace)
		t.check(rate > 0.0 and rate < 1.0 and a.has_meta(&"frost_turn_rps"), "slower steps and turns, still able to run")
		for speed: float in [0.85, nominal]:
			t.check(is_equal_approx(a._measured_speed(speed), speed * rate), "one voluntary stride limit at " + str(speed))
		a.memory["summoner"] = c.source.slot
		t.check(is_equal_approx(a._measured_speed(nominal), nominal), "a new ally ignores the old drive lease immediately")
		a.memory.erase("summoner")
		t.check(is_equal_approx(a._measured_speed(nominal), nominal * rate), "original enemy still wearing its frost skin")
		pairs_in(d).touch("fire", "bolt", a.torso.global_position)
		t.check(not a.has_meta(&"frost_turn_rps") and not a.has_meta(&"measure_owner") and is_equal_approx(a._measured_speed(nominal), nominal), "a flame restores walking and turning")
	await shut(d)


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
	await gauge_bot(ORDER)
	await friendly_flue(ID, ORDER)


func test_frost_and_skating_have_exclusive_effects_and_immediate_counters() -> void:
	for back in [false,true]:
		var m := await lab_match(BOOK[ID])
		await lane(m,6.42,5.0)
		var f := m.wizard(1).f
		var aim := f.torso.global_position
		var speed := float(f.mods.speed)
		var hits := gravity_hits(m,f,ORDER)
		var c := await small_cast(m, ID, aim) if back else await cast_pair(m, BOOK[ID], "bolt", aim)
		if windy_paid(c, ID, "bolt"):
			var notes: Dictionary = c.told
			if t.check(await until(HZ, func(): return hits.size() == 1), "one real ice shard wound"):
				t.eq(hits[0].h.kind, "stab", "sharp shard")
				t.eq(notes.has("puck"), back, "one control route")
				t.eq(RuneTrap.has_status(f,"paralysed"), back, "a puck alone costs all input")
				t.eq(float(f.mods.speed) < speed, not back, "only growth slows ordinary steps")
				t.eq(f.has_meta(&"frost_turn_rps"), not back, "the grown target can turn slowly")
				if back:
					var h := HitEvent.new()
					h.caster_id = 0
					h.school = "earth"
					h.kind = "blunt"
					h.velocity = Vector3(8.3,0,0)
					h.mass_kg = 1.0
					HitQueue.current.push(h,f,f.torso,8.3,f.torso.global_position - Vector3.RIGHT * 0.12,71,Vector3.RIGHT)
					t.check(await until(8, func(): return notes.has("shell_cracked")), "the blunt follow-up hits the shell")
				else:
					pairs_of(m).touch("fire","bolt",f.torso.global_position)
				t.check(not f.has_meta(&"ord_puck_skin") and not f.has_meta(&"measure_owner") and not RuneTrap.has_status(f,"paralysed"), "release immediately")
				t.check(is_equal_approx(float(f.mods.speed),speed) and not f.has_meta(&"frost_turn_rps"), "movement restored")
		await Kit.close(self,m)


func test_fire_intercepts_the_actual_flying_shard() -> void:
	var m := await duel()
	await lane(m,8.9,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.thrown.size() == 1,"one real shard"):
		var p: SolidPieces.Piece = c.thrown[0]
		t.check(p.in_flight() and p.heat == -1.0 and is_equal_approx(p.mass_kg,0.4), "cold and physical")
		pairs_of(m).touch("fire","bolt",p.pos)
		await Kit.steps(self,HZ)
		t.check(hits.is_empty() and not p.in_flight() and not f.has_meta(&"measure_owner"), "no hidden late hit")
	await Kit.close(self,m)


func test_immunity_before_drain_denies_the_frost_hand_and_ribbon() -> void:
	for id: String in ["rime_puck", "palm_press", "giant_palm", "tailoring"]:
		var m := await duel()
		await lane(m, 6.37, 5.0)
		var f := m.wizard(1).f
		var c := await cast_pair(m, BOOK[id], "bolt", f.torso.global_position)
		if windy_paid(c, id, "bolt") and t.check(c.thrown.size() == 1, id + " paid one projectile"):
			var marks: Dictionary = c.told
			var shot: SolidPieces.Piece = c.thrown[0]
			var event := {}
			var effects := []
			var order: String = c.spec.subject + "+" + c.spec.payload
			c.body_affected.connect(func(who: Fighter): effects.append(who.get_instance_id()))
			m.court.solid.contacted.connect(func(p: SolidPieces.Piece, hit: Dictionary) -> void:
				if p == shot and hit.get("first", false) and hit.get("fighter") == f:
					event["limb"] = hit.part
					event["early"] = marks.has("pressure") or marks.has("paid_off")
					f.untouchable = true)
			m.court.hits.landed.connect(func(h: HitEvent, target: Fighter, limb: VoxelPart, result: Dictionary) -> void:
				if target == f and h.get_meta(&"pair", "") == order:
					event["part"] = limb
					event["blocked"] = result.is_empty() or result.get("blocked", false))
			if t.check(await until(2 * HZ, func(): return event.has("part")), id + " physical contact at the real target"):
				t.check(event.get("limb") == event.part and event.blocked and not event.get("early", true), id + " original limb refused the blow")
				await Kit.steps(self, 18)
				t.check(effects.is_empty(), id + " never announced a body effect")
				for key: String in ["pressure", "paid_off", "unbuckled", "pellet", "slab", "puck", "scale_hit", "fitted", "creak", "hoisted"]:
					t.check(not marks.has(key), id + " no " + key + " through protection")
			f.untouchable = false
		await Kit.close(self, m)
