extends "res://tests/pair_wave_kit.gd"
## The observable effect is one wizard missing for one particular viewer.
## Check camera layers and the bot's sight line, not just a control flag.
const BATCH := ["blind_spot"]


func test_all_eight_blind_spot_forms() -> void:
	t.eq(Pairs.forms_of(BOOK.blind_spot), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "Blind Spot endings")
	await forms_on_a_man(BATCH)


func test_blind_spot_on_a_moving_beast() -> void:
	await forms_on_a_beast(BATCH)


func test_blind_spot_from_the_other_seat() -> void:
	await from_the_other_seat(BATCH)


func _paid(c: Node) -> bool:
	return t.check(c != null and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before and c.spec.subject == "psychic" and c.spec.payload == "shadow", "the pen paid for eye then crescent")


func _mesh(host: Node) -> MeshInstance3D:
	# A lightweight body detail in headless mode, where the wizard's fine
	# skin may be skipped. The real holder still moves with the anatomy.
	var piece := MeshInstance3D.new()
	piece.mesh = BoxMesh.new()
	piece.layers = 5
	host.add_child(piece)
	return piece


func test_only_the_affected_camera_loses_the_caster_and_light_restores_it() -> void:
	var m := await duel()
	await lane(m, 6.0)
	var w := m.wizard(0)
	var f := m.wizard(1).f
	var shirt := _mesh(w.f.torso)
	var trace := _mesh(m.court)
	var cam: MagisterCam = m.inputs[1].cam
	var eyes := BotEyes.new(0.12)
	var before := cam.cull_mask
	t.check(eyes.visible(cam, w.f.torso.global_position), "both wizards start in plain sight")
	var c := await cast_pair(m, BOOK.blind_spot, "bolt", f.torso.global_position)
	if _paid(c):
		var told: Dictionary = c.told
		if t.check(await until(HZ, func(): return told.has("lost")), "the looking rival lost sight"):
			t.check(told.get("brow") == f.head and told.get("lost") == f, "the psychic contact is at the brow")
			t.check(not RuneTrap.claim_control(f, 0.1), "one shared control claim")
			t.check((shirt.layers & cam.cull_mask) == 0 and cam.cull_mask == before, "the viewer loses only the body, no camera filter")
			t.check((shirt.layers & MagisterCam.view_mask(0)) != 0 and (shirt.layers & MagisterCam.view_mask(2)) != 0, "the owner and a witness keep seeing the wizard")
			if is_instance_valid(w.hat) and not w.hat.flown and is_instance_valid(w.hat.mi):
				t.check((w.hat.mi.layers & cam.cull_mask) == 0, "his hat disappears too")
			t.check(trace.layers == 5 and not pairs_of(m).blinded(f), "the rest of the room stays clear")
			t.check(not eyes.visible(cam, w.f.torso.global_position), "the bot cannot reacquire a missing torso")
			var air := w.f.torso.global_position + Vector3.UP * 0.38
			t.check(eyes.visible(cam, air) and not c.obscures(cam.global_position, air), "the trace beside the body stays visible")
			var painted := []
			c.paint(painted)
			t.check(painted.size() >= 15, "the outside viewer sees the cloud across his eyes")
			pairs_of(m).touch("light", "", c.brow(f))
			t.check(told.has("restored") and shirt.layers == 5 and eyes.visible(cam, w.f.torso.global_position), "a Light contact immediately restores the original layers and sight")
	await Kit.close(self, m)


func test_the_target_can_turn_after_release_to_avoid_every_part_of_the_blow() -> void:
	var m := await duel()
	await lane(m, 7.0)
	var f := m.wizard(1).f
	var whole := _voxels(f)
	var c := await cast_pair(m, BOOK.blind_spot, "bolt", f.torso.global_position)
	if _paid(c):
		var told: Dictionary = c.told
		var p: SolidPieces.Piece = c.thrown[0]
		var after := f.torso.global_position + Vector3.RIGHT * 10.0
		aim_at(m, after, 1)
		if t.check(await until(HZ, func(): return told.has("passed")), "the ripple met a turned back"):
			t.check(p.in_flight() and p.vel.x > 0.0, "it continues on the far side")
		await Kit.steps(self, HZ / 2)
		t.check(not told.has("paid_off") and not told.has("lost") and _voxels(f) == whole, "no wound and no hidden wizard")
	await Kit.close(self, m)


func test_light_deflects_the_actual_flying_lens() -> void:
	var m := await duel()
	await lane(m, 7.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.blind_spot, "bolt", f.torso.global_position)
	if _paid(c):
		var told: Dictionary = c.told
		var p: SolidPieces.Piece = c.thrown[0]
		var v := p.vel
		pairs_of(m).touch("light", "", p.pos)
		t.check(told.has("deflected") and v.angle_to(p.vel) > 0.9 and is_equal_approx(v.length(), p.vel.length()), "Light redirects the real ripple")
		await Kit.steps(self, HZ)
		t.check(not told.has("brow") and not told.has("lost"), "the deflected ripple misses")
	await Kit.close(self, m)


func test_a_raised_ward_keeps_the_rival_in_sight() -> void:
	var m := await duel()
	await lane(m, 6.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 20)
	var c := await rival_casts(m, BOOK.blind_spot)
	if _paid(c):
		var told: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(told.has("ward") and not told.has("brow") and not told.has("lost"), "the pane turns the ripple")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func test_the_rival_can_hide_but_a_retired_cast_leaves_no_camera_state() -> void:
	var m := await duel()
	await lane(m, 6.0)
	var shirt := _mesh(m.wizard(1).f.torso)
	var c := await rival_casts(m, BOOK.blind_spot)
	if _paid(c):
		var told: Dictionary = c.told
		if t.check(await until(HZ, func(): return told.has("lost")), "the second seat can hide itself"):
			t.check((shirt.layers & MagisterCam.view_mask(0)) == 0 and (shirt.layers & MagisterCam.view_mask(1)) != 0, "only the first seat loses the rival")
			c.retire()
			t.check(shirt.layers == 5 and c.vision.viewers.is_empty(), "the old cast restored the body immediately")
	await Kit.close(self, m)


func test_the_held_ray_stops_hiding_the_body_at_release() -> void:
	var m := await duel()
	await lane(m, 6.0)
	var shirt := _mesh(m.wizard(0).f.torso)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.blind_spot, "beam", f.torso.global_position)
	if _paid(c):
		var told: Dictionary = c.told
		if t.check(await until(HZ / 2, func(): return told.has("lost")), "the held Ray reaches his gaze"):
			t.check((shirt.layers & MagisterCam.view_mask(1)) == 0, "the body is absent while held")
			m.court.caster.unpress(m.court.caster.wand_hand())
			await Kit.steps(self, 4)
			t.check(shirt.layers == 5, "ending the Ray uncovers him")
	await Kit.close(self, m)


func test_the_beast_loses_only_this_wizard_and_can_reacquire_after_light() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var cells := int(a.visual.cell_count())
	var c := await cast_at(d, a, BOOK.blind_spot)
	if _paid(c):
		var told: Dictionary = c.told
		if t.check(await until(2 * HZ, func(): return told.has("lost")), "the moving beast looked into the ripple"):
			t.check(a.brain.find_target() != d.wizard.f, "the hidden wizard is not a fresh target")
			pairs_in(d).touch("light", "", c.brow(a))
			t.check(told.has("restored") and a.brain.find_target() == d.wizard.f, "Light lets the beast see the wizard again")
			t.check(await until(HZ, func(): return not is_instance_valid(a) or not a.alive or a.visual.cell_count() < cells), "the real contact took cells")
	await shut(d)


func test_bot_does_not_guess_an_unseen_gaze() -> void:
	var m := await duel({"foe": "bot", "bot_tier": 5})
	await lane(m, 6.0)
	if t.check(await until(HZ, func(): return m.bot._pairs != null), "the rival knows its book"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1), m.casters[1])
		var seen := {"slot": 0, "pos": me.pos + Vector3.LEFT * 2.0, "vel": Vector3.ZERO,
			"airborne": false, "down": false, "drawing": true, "ward": false}
		var pick := func(extra: Dictionary) -> String:
			for row: Dictionary in m.bot._pairs.reasons(me, seen.merged(extra, true)):
				if row.pair == "psychic+shadow":
					return row.form
			return ""
		t.eq(pick.call({}), "", "no angle reported")
		t.eq(pick.call({"facing": -PI / 2}), "", "the foe is looking away")
		t.eq(pick.call({"facing": PI / 2}), "bolt", "catch a drawing foe looking our way")
		t.eq(pick.call({"facing": PI / 2, "vel": Vector3.RIGHT * 4.0}), "wall", "set a lens across the runner's view")
		t.eq(pick.call({"facing": PI / 2, "ward": true}), "", "a raised Ward makes this a bad choice")
	await Kit.close(self, m)
