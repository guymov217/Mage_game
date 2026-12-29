extends "res://tests/duel_a_kit.gd"
## A real wall from a drawn glyph and a live projectile sweep. No call to WallFx.watch().
const Objects := preload("res://scripts/spells/mix_objects.gd")
const FOOT := Vector3(5.8, 0, 3.6)


func _wall(c: Courtyard, symbol := "barb", at := FOOT, second := "") -> SpellFx:
	var ci := c.caster
	var cs := c.casting
	var d := stroke(symbol, "wall", 0.25, 0.12) if second.is_empty() else stroke(symbol,
		"wall", 0.25, 0.0, 54, {"symbols":[symbol, second], "comma_s":0.60})
	cs.pool.mana = Tuning.f("mana.max")
	cs.pool.focus = Tuning.f("focus.max")
	var n := cs.events.size()
	var before := cs.pool.mana
	ci.begin(ci.wand_hand())
	if not t.check(ci.drawing, "the hand can start a stroke"):
		return null
	ci.lock_point = at
	cs.wizard.aim_point = at
	for i in range(1, d.size()):
		while ci.stroke_time() < d.times[i]:
			await frames(1)
		ci.pen_to(ci.stroke.crosshair + d.points[i] - d.points[0])
	while ci.stroke_time() < d.released_at:
		await frames(1)
	ci.release()
	if not t.check(cs.events.size() > n and cs.events.back().spec.form == "wall", "a drawn wall"):
		return null
	if not second.is_empty() and not t.check(cs.pool.mana < before, "the mixed wall spends mana"):
		return null
	var fx: SpellFx = SpellPresenter.played.back().fx
	await frames(85)
	if not t.check(is_instance_valid(fx) and fx.wall != null and fx.wall.rows > 0, "the wall rose"):
		return null
	return fx


func _lane() -> Courtyard:
	var c := court(false)
	DuelSpells.attach(c)
	await frames(48)
	return c


func _shot(fx: SpellFx, school: String, cast: int, y := 1.0, speed := 30.0) -> SolidPieces.Piece:
	var origin := fx.wall.origin + Vector3.UP * y
	var n := fx.wall.basis.z
	return SpellPhysics.bolt({"school": school, "from": origin - n, "to": origin + n, "speed": speed, "cast": cast, "J": 12.0})


func test_ice_stops_at_the_real_curtain_and_stone_passes() -> void:
	var c := await _lane()
	var fx := await _wall(c)
	if fx != null:
		t.eq(fx.school, "blades", "native curtain in the duel")
		t.eq(c.solid.blade_walls.size(), 1, "one live curtain")
		var ice := _shot(fx, "ice", 821, 1.0, 360.0)
		await frames(2)
		t.check(ice.state == SolidPieces.GONE and ice.outcome == "shatter", "fast ice cannot tunnel through it")
		t.check((ice.pos - fx.wall.origin).dot(fx.wall.basis.z) <= 0.0, "the shard stopped on the incoming side")
		t.eq(fx.wall.hits.size(), 1, "one wall reaction")
		var rock := _shot(fx, "earth", 822)
		await frames(6)
		t.check(rock.in_flight() and (rock.pos - fx.wall.origin).dot(fx.wall.basis.z) > 0.0, "rock goes through")
		t.eq(fx.wall.hits.size(), 1, "passing stone takes nothing")
	done(c)


func test_water_sheds_half_its_momentum_once_and_expired_wall_passes() -> void:
	var c := await _lane()
	var fx := await _wall(c)
	if fx != null:
		var water := _shot(fx, "water", 823, 1.3)
		await frames(7)
		t.check(water.in_flight(), "the surviving water crosses")
		t.check(is_equal_approx(water.mass_kg * water.vel.length(), water.p0 * 0.5), "the remaining spray carries half the push")
		t.eq(fx.wall.hits.size(), 1, "one crossing, even when it takes several steps")
		var high := _shot(fx, "ice", 824, 3.7)
		await frames(6)
		t.check(high.in_flight(), "above the curtain")
		fx.wall.start_break(false, Vector3.ZERO)
		var late := _shot(fx, "ice", 825)
		await frames(6)
		t.check(late.in_flight(), "no invisible collision after the break begins")
	done(c)


func test_nearer_solid_cover_intercepts_before_the_cut() -> void:
	var c := await _lane()
	var fx := await _wall(c)
	if fx != null:
		var n := fx.wall.basis.z
		var b := Breakable.make(c, "sp_wall_stone", "stone", fx.wall.origin - n * 0.55, atan2(n.x, n.z),
			Courtyard._box(Vector3(1.0, 2.2, 0.2)), Vector3.UP, [], {}, false)
		var before := b.hp
		await frames(3)
		_shot(fx, "ice", 826, 1.0, 360.0)
		await frames(3)
		t.check(not is_instance_valid(b) or b.hp < before, "the first solid took the hit")
		t.eq(fx.wall.hits.size(), 0, "no phantom damage behind the stone")
	done(c)


func test_third_wall_retires_the_oldest_physical_wall() -> void:
	var c := await _lane()
	var first := await _wall(c)
	var second := await _wall(c, "M", FOOT + Vector3.FORWARD * 1.8)
	t.check(is_instance_valid(first) and first.wall.break_f < 0, "two walls can coexist")
	var third := await _wall(c, "barb", FOOT + Vector3.BACK * 1.8)
	t.check(not is_instance_valid(first) or first.wall.break_f >= 0, "the oldest has started its collapse")
	t.check(is_instance_valid(second) and second.wall.break_f < 0, "the middle wall remains physical")
	t.check(is_instance_valid(third) and third.wall.break_f < 0, "the latest wall stands")
	if is_instance_valid(first):
		var p := _shot(first, "ice", 827)
		await frames(7)
		t.check(p.in_flight(), "the oldest curtain no longer catches ice")
	done(c)


func test_gripped_wood_stops_but_the_stone_keeps_flying() -> void:
	var c := await _lane()
	var wall := await _wall(c)
	if wall == null:
		done(c)
		return
	var centre := wall.wall.origin + Vector3.UP
	var n := wall.wall.basis.z
	for material: String in ["wood", "stone"]:
		var ammo := Breakable.Piece.new()
		ammo.mass = 3.0
		ammo.freeze = true
		ammo.collision_layer = Breakable.LAYER_RUBBLE
		ammo.set_meta("kind", material)
		var box := CollisionShape3D.new()
		box.shape = Courtyard._box(Vector3.ONE * 0.2)
		ammo.add_child(box)
		c.add_child(ammo)
		ammo.global_position = centre - n * 1.0
		Debris.count(ammo)
		var d := SpellPresenter.director(c)
		var fx := d.play({"school": "telekinesis", "form": "bolt", "from": centre - n * 1.7,
			"to": centre + n * 3.0, "draw_only": true, "hold_frames": 0})
		var mix := preload("res://tests/test_mix_objects.gd").Cast.new()
		mix.key = "telekinesis+air"
		mix.kind = "through"
		c.add_child(mix)
		fx.set_meta("mixed_cast", mix)
		fx.at_release()
		await frames(2)
		t.check(Objects.launch(fx), "the grip launched " + material)
		await frames(12)
		if material == "wood":
			t.check(not ammo.has_meta(Objects.BUSY), "wood released by the curtain")
			t.check((ammo.global_position - centre).dot(n) <= 0.0, "wood stays on the near side")
			t.check(mix.surfaces.is_empty(), "a cut throw cannot start a fan past the wall")
		else:
			t.check((ammo.global_position - centre).dot(n) > 0.0, "stone still crosses")
		ammo.queue_free()
		await frames(3)
	t.eq(wall.wall.hits.size(), 1, "only the soft object cost the curtain a hit")
	done(c)


func test_curtain_intercepts_an_extended_limb_outside_the_torso_line() -> void:
	var c := await _lane()
	var fx := await _wall(c)
	if fx == null:
		done(c)
		return
	var f: Fighter = c.wizards[1].f
	var w := fx.wall
	var hits := []
	c.hits.landed.connect(func(h: HitEvent, who: Fighter, p: VoxelPart, result: Dictionary):
		if who == f and h.school == "blades" and h.spell_name == "wall":
			hits.append([p, h.point, h.part, result.get("contact_point", Vector3.INF)]))
	_at_edge(f, w)
	await frames(3)
	if t.check(hits.size() == 1, "one entry, one physical cut"):
		var hit: Array = hits[0]
		t.check(hit[0] != f.torso and hit[2] == String(hit[0].part_name) and hit[1].distance_to(hit[3]) < 0.02,
			"only a real limb crossing the flank is hurt at the recorded point")
	done(c)


func _at_edge(f: Fighter, w: WallFx) -> void:
	# Bring an arm into the edge of the curtain. The trunk remains to
	# one side. Keep the planted feet with the rest of the wizard.
	var side := w.basis.x
	var span := 0.0
	for part: VoxelPart in f.parts:
		if is_instance_valid(part) and not part.missing and not part.severed:
			span = maxf(span, (part.global_position - f.torso.global_position).dot(side))
	var half := float(w.P.L) * 0.5
	var foot := w.origin - side * (half + span - 0.025)
	var shift := foot - f.torso.global_position.slide(Vector3.UP)
	f.teleport(foot, true)
	for pose: Variant in f.feet.values():
		if pose != null:
			for key: String in ["anchor", "from", "land"]:
				pose[key] += shift
	t.check(absf((f.torso.global_position - w.origin).dot(side)) > half + f.torso.half_ext.x,
		"the trunk is outside the actual blade span")



func test_paid_earth_water_wall_touches_the_limb_at_the_edge() -> void:
	var c := await _lane()
	var fx := await _wall(c, "square", FOOT, "wave")
	if fx == null or not t.check(fx.school == "earth" and fx.has_meta("mixed_cast"),
			"the glyphs create the real physical wall and its payload"):
		done(c)
		return
	var mix: Variant = fx.get_meta("mixed_cast")
	if not t.check(is_instance_valid(mix) and mix.kind == "mud_cast", "the order is earth then water"):
		done(c)
		return
	var f: Fighter = c.wizards[1].f
	var hits := []
	c.hits.landed.connect(func(h: HitEvent, who: Fighter, part: VoxelPart, result: Dictionary):
		if who == f and h.school == "earth":
			hits.append([part, h.point, h.part, result.get("contact_point", Vector3.INF)]))
	t.check(not mix.touched.has(f.get_instance_id()), "outside the wall before the step")
	_at_edge(f, fx.wall)
	await frames(4)
	if t.check(hits.size() == 1 and mix.touched.has(f.get_instance_id()) and not mix.blocked.has(f.get_instance_id()),
			"the mixed wall has one physical, unblocked contact"):
		var hit: Array = hits[0]
		t.check(hit[0] != f.torso and hit[2] == String(hit[0].part_name) and hit[1].distance_to(hit[3]) < 0.02,
			"the touched limb receives the payload at its own skin")
	done(c)
