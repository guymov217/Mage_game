extends "res://tests/duel_a_kit.gd"
## Paid gestures and real projectile sweeps. A later surface wins only
## in the cells it covers. Ordinary floor control is restored on exit.
const Kit := preload("res://tests/duel_c_kit.gd")
const Trial := preload("res://scripts/duel/school_bolt.gd")
const Picker := preload("res://scripts/duel/school_picker.gd")
const Kiln := preload("res://scripts/duel/alchemy_floor.gd")
const Inlay := preload("res://scripts/duel/alchemy_floor_art.gd")
const LAND := Vector3(6.0, 0.0, -1.5)


class Pen extends StrokeSynth:
	func _tail(_end: String, _glyph: PackedVector2Array, pen: Vector2, box: Rect2, _st: Stroke,
			_hand: int, _noise: float) -> PackedVector2Array:
		var out := PackedVector2Array([pen])
		_line_to(out, pen + Picker.flick("triangle").normalized() * box.size.length() * 0.65, 10)
		return out


func _room() -> DuelMatch:
	var m := Kit.start(self, {"mode":"bot", "party":true, "school_lab":true, "probe":true,
		"clear_lane":true, "round_s":120.0, "final_test_at_s":110.0, "school_symbols":["S", "triangle"]})
	t.check(await Kit.fight(self, m), "lab open")
	m.wizard(0).f.teleport(Vector3(6, 0, 3), true)
	m.wizard(1).f.teleport(Vector3(6, 0, -6.0), true)
	await Kit.steps(self, 48)
	m.inputs[0].frame_clock = true
	m.inputs[0].human = false
	m.cams[0].frame_clock = true
	return m


func _cast(m: DuelMatch, symbols: Array, at: Vector3, mirror := false) -> SolidPieces.Piece:
	var cs: Caster = m.casters[0]
	var lab: Trial = m.court.get_node("PartyMagic").lab
	# Changing recipe in F2 rebuilds the two permitted templates.
	var picker := m.court.get_node("SchoolPicker") as Picker
	picker._choices = symbols.duplicate()
	picker._apply()
	var pen := Pen.new(12)
	var polarity := RecognitionResult.Polarity.MIRRORED if mirror else RecognitionResult.Polarity.NORMAL
	# Refill between cases so later gestures have the same input accuracy.
	# Each real cast must still debit its own cost.
	cs.pool.mana = Tuning.f("mana.max")
	cs.pool.focus = Tuning.f("focus.max")
	for attempt in 24:
		var path := pen.draw({"symbols":symbols, "ending":"bolt", "noise":0.0, "size":0.23, "speed":1.2,
			"polarity":"mirrored" if mirror else "normal", "comma_s":0.55, "events":true})
		var r := cs.recognizer.recognize(path, cs.read_opts())
		if r.ending != "bolt" or r.quality != RecognitionResult.Quality.CLEAN or r.glyphs.size() != symbols.size() \
				or r.subject().symbol != symbols[0] or r.subject().polarity != polarity:
			continue
		if symbols.size() == 2 and (r.glyphs[1].symbol != symbols[1] or r.glyphs[1].polarity != polarity):
			continue
		await draw(m.court, path)
		if not t.check(cs.charge != null and cs.fire({"point":at}), "paid gesture " + str(symbols)):
			return null
		var ev := cs.last_event
		t.check(ev.mana_before > ev.mana_after and ev.spec.subject == GlyphBank.school_of(symbols[0]), "paid once")
		var p := lab.last_body
		if symbols.size() == 2 and symbols[0] == "S":
			if not t.check(Kiln.accepts(ev) and lab.kiln != null and p != null, "ordered pair accepted"):
				return null
			t.check(p.g > 0.0 and p.vel.y > ev.aim_dir.y * p.vel.length(), "physical arc at launch")
			lab.launch(ev)
			t.check(lab.last_body == p, "replaying a paid event cannot create a second field")
		for i in 90:
			await Kit.steps(self, 1)
			if p == null or p.contacts > 0 or not p.in_flight():
				break
		await Kit.steps(self, 3)
		return p
	t.check(false, "recognize " + str(symbols))
	return null


func _reaction(m: DuelMatch, at: Vector3, id: String) -> void:
	SpellPhysics.bolt({"cast":7001, "school":id, "from":at + Vector3.UP * 1.4, "to":at,
		"size":0, "J":5.0, "speed":16.0, "caster":m.wizard(1).f})
	await Kit.steps(self, 20)


func test_paid_glass_changes_real_footing_and_breaks_once() -> void:
	var m := await _room()
	var lab: Trial = m.court.get_node("PartyMagic").lab
	var f := m.wizard(1).f
	var hits := []
	m.court.hits.landed.connect(func(_ev, who, _part, _result): hits.append(who.slot))
	var p := await _cast(m, ["S", "triangle"], LAND)
	var kiln := lab.kiln
	if p != null and t.check(kiln.fields.size() == 1 and kiln.last.result == "glass", "glass on flagstones " + str(kiln.last)):
		var tile := kiln.fields[0]
		t.check(tile.cast == p.cast and tile.tiles.size() > 32 and kiln.slide._patches.is_empty(), "one distinct surface")
		var base := float(f.mods.accel)
		f.teleport(tile.point, true)
		await Kit.steps(self, 10)
		t.check(kiln.riders.has(f.get_instance_id()) and float(f.mods.accel) < base, "actual planted feet lose traction")
		f.teleport(Vector3(6, 0, -6), true)
		await Kit.steps(self, 8)
		t.check(is_equal_approx(float(f.mods.accel), base), "exit restores exactly our factor")
		f.teleport(tile.point, true)
		await Kit.steps(self, 7)
		t.check(kiln.riders.is_empty() and tile.spent.has(f.get_instance_id()), "one control per body")
		f.teleport(Vector3(6, 0, -6), true)
		await Kit.steps(self, 8)
		await _reaction(m, tile.point, "fire")
		t.check(tile.warm > m.clock and kiln.last.result == "molten" and kiln.slide._patches.is_empty(), "hot glass without water")
		await Kit.steps(self, 150)
		t.check(tile.warm < m.clock and kiln.fields.size() == 1, "sets back into glass")
		await _reaction(m, tile.point, "sound")
		t.check(kiln.fields.is_empty() and kiln.last.result == "shattered", "actual sound contact shatters glass")
		t.check(hits.is_empty() and is_equal_approx(float(f.mods.accel), base), "no free blow or penalty")
	await Kit.close(self, m)


func test_petrify_masks_only_the_overlap_and_a_mirrored_bead_uncovers_it() -> void:
	var m := await _room()
	var lab: Trial = m.court.get_node("PartyMagic").lab
	var right := LAND + Vector3.RIGHT * 1.14
	var a := await _cast(m, ["S", "triangle"], LAND)
	var b := await _cast(m, ["S", "square"], right)
	var kiln := lab.kiln
	if a != null and b != null and t.check(kiln.fields.size() == 2, "two layers " + str(kiln.last)):
		var left: Vector3 = kiln.fields[0].point - Vector3.RIGHT * 0.90
		var centre: Vector3 = kiln.fields[0].point.lerp(kiln.fields[1].point, 0.5)
		t.check(kiln.surface(centre).get("kind", "") == "stone" and kiln.surface(left).get("kind", "") == "glass", "partial overlap")
		var lane := {"start":centre, "end":centre + Vector3.BACK * 3.0, "radius":0.45}
		t.check(not kiln.slide._touches(lane, [centre]) and kiln.slide._touches(lane, [lane.end]), "only the covered part of an ice lane is masked")
		var c := await _cast(m, ["S"], right, true)
		if t.check(c != null and kiln.fields.size() == 1 and kiln.last.result == "restored", "peel only the top via real mirrored S"):
			t.eq(kiln.surface(centre).get("kind", ""), "glass", "lower glass survives")
			kiln.fields[0].end = m.clock
			await Kit.steps(self, 3)
			t.check(kiln.fields.is_empty() and kiln.slide._touches(lane, [centre]), "expiry reopens native lane")
	await Kit.close(self, m)


func test_two_zones_and_the_cue_cannot_pass_cover() -> void:
	var m := await _room()
	var lab: Trial = m.court.get_node("PartyMagic").lab
	var a := await _cast(m, ["S", "square"], LAND)
	var b := await _cast(m, ["S", "triangle"], LAND + Vector3.RIGHT)
	var c := await _cast(m, ["S", "square"], LAND + Vector3.LEFT)
	var kiln := lab.kiln
	if a != null and b != null and c != null and t.check(kiln.fields.size() == 2, "per-player cap"):
		t.check(kiln.fields[0].cast == b.cast and kiln.fields[1].cast == c.cast, "oldest retired")
		var slab := StaticBody3D.new()
		slab.collision_layer = VoxelPart.LAYER_WORLD
		var collider := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(4.0, 3.0, 0.25)
		collider.shape = box
		slab.add_child(collider)
		m.court.add_child(slab)
		slab.global_position = Vector3(6, 1.45, 1.35)
		var blocked := await _cast(m, ["S", "triangle"], LAND)
		t.check(blocked != null and kiln.last.result == "blocked" and kiln.fields.size() == 2, "first wall stops the bead")
	await Kit.close(self, m)


func test_reverse_orders_keep_their_original_bodies() -> void:
	var m := await _room()
	var lab: Trial = m.court.get_node("PartyMagic").lab
	var cs: Caster = m.casters[0]
	for first in ["triangle", "square"]:
		# The needle can reach the floor before the wand accepts a new
		# press. Wait for the same input state a player would see.
		var before := cs.events.size()
		for tick in ceili(Tuning.f("casting.fire_grace_s") * Engine.physics_ticks_per_second) + 2:
			if not cs.in_grace():
				break
			await Kit.steps(self, 1)
		t.check(not cs.in_grace() and cs.events.size() == before, "wand ready without an extra cast")
		var p := await _cast(m, [first, "S"], LAND)
		t.eq(cs.events.size(), before + 1, "exactly one paid release from this gesture")
		t.check(p != null and p.school == GlyphBank.school_of(first) and lab.kiln == null, "no alchemical floor from the reverse")
	await Kit.close(self, m)


func test_two_animated_materials_share_the_physical_tile_list() -> void:
	for glass in [false, true]:
		var art := Inlay.new()
		add_child(art)
		art.setup(LAND, 1.52, 0.32, glass)
		var mat := art.material_override as StandardMaterial3D
		t.eq(mat.transparency, BaseMaterial3D.TRANSPARENCY_ALPHA if glass else BaseMaterial3D.TRANSPARENCY_DISABLED, "only glass blends over the background")
		art.show_tiles(PackedVector3Array([LAND, LAND + Vector3.RIGHT * 0.32]))
		art._process(0.16)
		t.eq(art.pen.get_surface_count(), 1, "single surface")
		art.melt(0.45)
		art.finish(glass)
		art._process(0.10)
		t.eq(art.pen.get_surface_count(), 1, "single animated surface")
		art.show_tiles(PackedVector3Array())
		t.eq(art.pen.get_surface_count(), 0, "no exposed plates")
		art.queue_free()


func test_paid_glass_and_needle_cannot_be_replayed_after_the_other() -> void:
	var m := await _room()
	var lab: Trial = m.court.get_node("PartyMagic").lab
	var first_serial := lab.serial
	var p := await _cast(m, ["S", "triangle"], LAND)
	var old: CastEvent = m.casters[0].last_event
	if t.check(p != null and old.has_meta(&"unique_pair") and old.get_meta(&"ord_paving", -1) == p.cast, "paid Glass Run owns the actual kiln bead"):
		t.eq(lab.serial, first_serial, "a retry of the current paid event consumes no native serial")
		var needle := await _cast(m, ["triangle", "S"], LAND + Vector3.RIGHT)
		var recent: CastEvent = m.casters[0].last_event
		if t.check(needle != null and recent != old and recent.get_meta(&"unique_pair", -1) == needle.cast and needle.school == "ice", "a distinct paid Sight Glass owns the reverse body"):
			var meter: float = m.casters[0].pool.mana
			var serial := lab.serial
			var tiles := lab.kiln.fields.size()
			lab.launch(old)
			lab.launch(recent)
			t.eq(lab.serial, serial, "neither replay acquires a new throw")
			t.check(lab.last_body == needle and is_equal_approx(m.casters[0].pool.mana, meter), "no substitute body and no second payment")
			await Kit.steps(self, 12)
			t.eq(lab.kiln.fields.size(), tiles, "replaying either event cannot add a tile")
	await Kit.close(self, m)
