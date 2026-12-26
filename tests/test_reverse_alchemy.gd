extends Node
## Use the same free-aim lab, paid glyphs and real sweeps as the forward
## orders. No invented cast, overriding collision callbacks or fake targets.
const Kit := preload("res://tests/duel_c_kit.gd")
const Lane := preload("res://tests/test_alchemy_floor.gd")
const Lab := preload("res://scripts/duel/school_bolt.gd")
const Etch := preload("res://scripts/duel/reverse_alchemy.gd")
const View := preload("res://scripts/duel/reverse_alchemy_art.gd")
const FACE := Vector3(6.0, 1.16, -4.26)
var t


func _pilot() -> Lane:
	var pilot := Lane.new()
	add_child(pilot)
	pilot.t = t
	return pilot


func _cover(m: DuelMatch, at: Vector3, depth := 0.30) -> Breakable:
	return Breakable.make(m.court, "sp_wall_stone", "stone", at, 0.0,
		Courtyard._box(Vector3(2.1, 2.30, depth)), Vector3.ZERO, [], {}, false, 4.0)


func test_ice_first_cracks_thin_cover_and_spends_only_the_reserve() -> void:
	var pilot := _pilot()
	var m := await pilot._room()
	var lab: Lab = m.court.get_node("PartyMagic").lab
	var slab := _cover(m, FACE)
	var contacts := []
	m.court.solid.contacted.connect(func(piece: SolidPieces.Piece, hit: Dictionary):
		if piece.has_meta(&"school_trial") and hit.first:
			contacts.append(hit.collider))
	var p := await pilot._cast(m, ["triangle","S"], FACE)
	var layer := lab.reverse_alchemy
	if t.check(p != null and layer != null and not layer.pane.is_empty(), "Ice first armed a real pane"):
		var ev: CastEvent = m.casters[0].last_event
		var report: Dictionary = layer.last
		var budget := float(Lab.recipe(ev.spec, lab.cfg).momentum)
		t.check(Etch.matches(ev) and layer.pane.host == slab and lab.kiln == null, "cover, never slippery ground")
		t.check(report.reserve > 0.0 and is_equal_approx(p.p0 + float(report.reserve), budget), "same launch budget")
		var mana: float = m.casters[0].pool.mana
		lab.launch(ev)
		t.check(lab.last_body == p and m.casters[0].pool.mana == mana, "replaying the event is inert")
		await Kit.steps(self, 46)
		t.check(report.claims == 0 and report.result == "cracking", "time to sidestep")
		await Kit.steps(self, 58)
		t.check(report.result == "shards" and report.claims == 1, "one victim directly behind the cover " + str(report))
		t.check(report.impulse.length() > 0.0 and report.impulse.length() <= budget - p.p0 + 0.001, "bounded shard impulse")
		t.check(contacts == [slab] and lab.contact.pending.is_empty() and layer.pane.is_empty(), "one actual sweep, no second contact")
	await Kit.close(pilot, m)
	pilot.queue_free()


func test_secondary_cover_fire_and_a_thick_wall_answer_glaze() -> void:
	var pilot := _pilot()
	for mode in ["second", "thick", "melt", "escape", "ward", "lost"]:
		var m := await pilot._room()
		var lab: Lab = m.court.get_node("PartyMagic").lab
		var wall := _cover(m, FACE, 1.55 if mode == "thick" else 0.30)
		var p := await pilot._cast(m, ["triangle","S"], FACE)
		var layer := lab.reverse_alchemy
		if t.check(p != null and layer != null, "paid Ice and Alchemy " + mode):
			var report: Dictionary = layer.last
			if mode == "second":
				_cover(m, Vector3(6, 1.16, -5.16), 0.12)
			elif mode == "melt":
				SpellPhysics.bolt({"cast":7581,"school":"fire","from":FACE + Vector3.BACK * 1.45,
					"to":FACE, "size":0, "J":4.0, "speed":18.0, "caster":m.wizard(1).f})
			elif mode == "ward":
				var ci: CasterInput = m.inputs[1]
				var toward := FACE - m.wizard(1).f.torso.global_position
				m.cams[1].yaw = atan2(toward.x, toward.z)
				ci.press(1 - ci.wand_hand())
			elif mode == "lost":
				wall.queue_free()
			elif mode == "escape":
				m.wizard(1).f.teleport(Vector3(7.7, 0.0, -6.0), true)
			await Kit.steps(self, 104)
			var expected := {"second":"blocked","thick":"miss","melt":"melted","escape":"escaped","ward":"protected","lost":"lost"}
			t.eq(report.result, expected[mode], mode)
			t.check(layer.pane.is_empty() and report.claims == 0 and report.impulse == Vector3.ZERO, "no hidden blow " + mode)
		await Kit.close(pilot, m)
	pilot.queue_free()


func test_fossil_binds_on_stone_only_and_restores_speed() -> void:
	var pilot := _pilot()
	for mode in ["expire","break","miss"]:
		var m := await pilot._room()
		var lab: Lab = m.court.get_node("PartyMagic").lab
		var f := m.wizard(1).f
		var pace := float(f.mods.speed)
		var point := Lane.LAND if mode == "miss" else f.torso.global_position
		var p := await pilot._cast(m, ["square","S"], point)
		var layer := lab.reverse_alchemy
		if t.check(p != null and layer != null and lab.kiln == null, "real Earth first " + mode):
			var ev: CastEvent = m.casters[0].last_event
			var original := ev.spec.quality
			ev.spec.quality = RecognitionResult.Quality.CRUMBLE
			t.check(not Etch.matches(ev), "a weak spell never claims the effect")
			ev.spec.quality = original
			ev.spec.copies = 2
			t.check(not Etch.matches(ev), "multiple dots cannot double the control")
			ev.spec.copies = 1
			if mode == "miss":
				var wood := Breakable.make(m.court, "ac_wood_screen", "wood", Lane.LAND + Vector3.UP * 0.36,
					0.0, Courtyard._box(Vector3(1.30, 0.18, 1.30)), Vector3.ZERO, [], {}, false)
				await Kit.steps(self, 3)
				var top := wood.global_position + Vector3.UP * 0.09
				t.check(layer._ray(top + Vector3.UP * 0.2, top - Vector3.UP * 0.1).get("collider") == wood \
					and layer._stone(top).is_empty(), "wood cannot fuse a boot")
				t.check(layer.last.claims == 0 and layer.cuff.is_empty(), "a floor hit never traps someone nearby")
			elif t.check(not layer.cuff.is_empty(), "one boot locked on stone " + str(layer.last)):
				t.check(f.mods.speed > 0.0 and f.mods.speed < pace and layer.last.claims == 1, "bounded, never immobilized")
				t.check(lab.contact.pending.is_empty(), "no generic second beat")
				var art := View.new()
				m.court.add_child(art)
				art.boot(layer.cuff.anchor, layer.cuff.boot, 0.0)
				t.check(art.pen.get_surface_count() == 1 and art.pen.get_aabb().size.y > 0.09, "a raised articulated boot")
				art.queue_free()
				if mode == "break":
					f.teleport(Vector3(7.5,0,-6.0), true)
					await Kit.steps(self, 3)
					t.eq(layer.last.result, "broken", "displacement tears the weld")
				else:
					await Kit.steps(self, 118)
				t.check(layer.cuff.is_empty() and is_equal_approx(f.mods.speed, pace), "exact speed restored")
		await Kit.close(pilot, m)
	pilot.queue_free()


func test_glaze_visual_is_local_and_restores_the_original_material() -> void:
	var stage := Node3D.new()
	add_child(stage)
	var block := Breakable.new()
	stage.add_child(block)
	var model := MeshInstance3D.new()
	model.mesh = BoxMesh.new()
	block.visual = model
	block.add_child(model)
	var saved := StandardMaterial3D.new()
	model.material_override = saved
	var art := View.new()
	stage.add_child(art)
	art.cover(block, Vector3.ZERO, Vector3.FORWARD * 0.32, Vector3.FORWARD)
	art.crack(0.87)
	t.check(model.material_override == art.glass and art.glass.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA, "transparent cover")
	t.check(art.pen.get_surface_count() == 1 and art.pen.get_aabb().size.z >= 0.32, "two faces, one draw")
	art.finish(false)
	t.check(model.material_override == saved, "restored, no permanent recoloring")
	stage.queue_free()
