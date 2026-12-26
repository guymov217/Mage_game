extends "res://tests/pair_robe_kit.gd"
const ArcWire := preload("res://scripts/duel/pairs/arc_path.gd")
const BATCH := ["drip_trail"]


func test_drip_trail_all_eight() -> void:
	t.eq(Pairs.forms_of(BOOK.drip_trail), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "metal then water")
	await forms_on_a_man(BATCH)


func test_drip_trail_trial() -> void:
	await forms_on_a_beast(BATCH)
	await beast_bolt_and_coat("drip_trail")


func test_drip_trail_rival() -> void:
	await from_the_other_seat(BATCH)


func _paid(c: Node, form := "bolt") -> bool:
	return t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before
		and c.spec.subject == "metal" and c.spec.payload == "water" and c.spec.form == form, "paid " + form)


func test_drip_trail_facing_ward() -> void:
	var m := await duel()
	await lane(m, 5.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 22)
	var c := await rival_casts(m, BOOK.drip_trail)
	if _paid(c):
		var marks: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(marks.has("ward") and not marks.has("paid_off"), "ward eats both halves")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


## Real rival movement. The first wet cell must remain behind him, so a
## point contact cannot also reach the current position of the slug.
func _walk(m: DuelMatch, c: Node, f: Fighter) -> Vector3:
	var marks: Dictionary = c.told
	if not t.check(await until(HZ, func(): return marks.has("drip")), "slug reaches the floor"):
		return Vector3.INF
	var first: Vector3 = marks.drip
	var ci: CasterInput = m.inputs[1]
	for i in HZ:
		ci.move_axis = Vector2(0.0, -0.66)
		await get_tree().physics_frame
		if first.distance_to(marks.drip) >= 1.44:
			break
	ci.move_axis = Vector2.ZERO
	t.check(first.distance_to(marks.drip) >= 1.04, "walking the controls leaves a real line")
	return first


func test_drip_trail_connected_return() -> void:
	var m := await duel()
	await lane(m, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.drip_trail, "bolt", f.torso.global_position)
	if _paid(c):
		var marks: Dictionary = c.told
		var start := await _walk(m, c, f)
		if start.is_finite():
			t.check(c.iron_wet(f) and float(marks.get("weight_N", 0.0)) > 1.0, "a real lodged load and conductor")
			t.check(pairs_of(m).soaked(start) and c.wet_at(marks.drip), "both ends are actual room water")
			var options := ArcWire.conductors(c, c.ev.tip)
			t.check(options.any(func(x): return x.kind == "pool" and x.at.distance_to(start) < 0.93), "an arc can select the strip")
			var before: float = c.left_for(f)
			pairs_of(m).touch("lightning", "burn", start, 0.0, c.ev.tip, null, 0)
			t.check(marks.has("conducted") and marks.get("returned_arc") == f, "discharge returns only by connected wet footing")
			t.check(c.left_for(f) < before and c.left_for(f) >= -0.001, "the return spends reserved real momentum")
			t.check(marks.has("knocked_off") and not c.iron_wet(f), "lightning dislodges the weight")
			var after: float = c.left_for(f)
			pairs_of(m).touch("lightning", "burn", start, 0.0, c.ev.tip, null, 0)
			t.eq(c.left_for(f), after, "no recursive damage")
	await Kit.close(self, m)


func test_drip_trail_ice_arrives_at_the_real_slug() -> void:
	var m := await duel()
	await lane(m, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.drip_trail, "bolt", f.torso.global_position)
	if _paid(c):
		var marks: Dictionary = c.told
		var start := await _walk(m, c, f)
		if start.is_finite():
			pairs_of(m).touch("ice", "blunt", start)
			t.check(marks.has("crust") and c.ice != null and c.ice.has(start) and c.ice.has(marks.drip), "ice travels up that trail")
			t.check(not c.wet_at(start) and not c.iron_wet(f), "an iced shell and frozen floor do not supply a wet path")
			pairs_of(m).touch("lightning", "burn", start, 0.0, c.ev.tip, null, 0)
			t.check(not marks.has("returned_arc"), "no shock from ice")
	await Kit.close(self, m)


func test_drip_trail_floor_gap_and_expiry() -> void:
	var m := await duel()
	await lane(m, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.drip_trail, "bolt", f.torso.global_position)
	if _paid(c):
		var marks: Dictionary = c.told
		var start := await _walk(m, c, f)
		if start.is_finite():
			c.flame(start.lerp(marks.drip, 0.5), 0.38)
			var from_first: Dictionary = c.trail.network(start, 0.19, Tuning.f("lightning.chain_range_m"))
			t.check(marks.has("gap") and not from_first.is_empty() and not c.trail.feet_in(f, from_first), "a real dry break stops the circuit")
			if t.check(await until(3 * HZ, func(): return marks.has("shed_slug")), "the iron falls free on its own"):
				t.check(c.slugs.is_empty() and c.wet_at(start), "a wet step outlives the weight")
			await Kit.steps(self, ceili(float(Tuning.value("lab.lift_water").pool_s) * HZ))
			t.check(not pairs_of(m).soaked(start), "each step expires")
	await Kit.close(self, m)


func test_drip_trail_turn_and_deflection() -> void:
	var m := await duel({"wands":[0, 2]})
	await lane(m, 6.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.drip_trail, "bolt", f.torso.global_position + Vector3.UP * 0.63)
	if _paid(c) and t.check(not c.thrown.is_empty(), "a physical slug has left the tip"):
		var p: SolidPieces.Piece = c.thrown[0]
		var marks: Dictionary = c.told
		t.check(await until(14, func(): return c.told.has("bent")), "an iron pin attracts the shot")
		var before := p.vel
		pairs_of(m).touch("lightning", "burn", p.pos, 0.0, c.ev.tip, null, 1)
		t.check(c.told.has("deflected") and p.vel.angle_to(before) > 0.48, "lightning turns a live slug")
		await Kit.steps(self, HZ)
		t.check(not marks.has("lodged"), "no reacquisition after a deflection")
	await Kit.close(self, m)


func test_drip_trail_coat_blocks_tracks_even_after_impact() -> void:
	var m := await lab_match(BOOK.drip_trail, {"pairs_both_seats":true, "foe":"still"})
	await lane(m, 5.0)
	var me := m.wizard(0).f
	var coat := await cast_pair(m, BOOK.drip_trail, "imbue", m.wizard(1).f.torso.global_position, 0.16)
	if _paid(coat, "imbue"):
		var marks: Dictionary = coat.told
		var rival := await rival_casts(m, BOOK.drip_trail)
		if _paid(rival):
			var incoming: Dictionary = rival.told
			if t.check(await until(HZ, func(): return incoming.has("lodged")), "the guard does not cancel a real impact"):
				await Kit.steps(self, HZ / 3)
				t.check(marks.has("dry_step") and marks.has("shed"), "the first impact sheds the coat, leaving dry boots")
				t.check(not incoming.has("drip") and not rival.wet_at(foot_of(me)), "the attached slug cannot lay a path through dry boots")
	await Kit.close(self, m)
