extends "res://tests/gravity_kit.gd"


func flue_bot(first: bool) -> void:
	var m := await duel({"foe":"bot", "bot_tier":5})
	await lane(m, 8.6, 5.0)
	if t.check(await until(HZ, func(): return m.bot._pairs != null), "live rival book"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1), m.casters[1])
		aim_at(m, m.wizard(0).f.torso.global_position, 1)
		var eyes := BotEyes.new(0.0)
		t.check(eyes.see(m.court, m.inputs[1], 10.0).is_empty(), "reaction gap")
		var foe: Dictionary = eyes.see(m.court, m.inputs[1], 10.0 + eyes.reaction_s).get("foe", {})
		if t.check(foe.has("drawing") and foe.has("ward"), "actual delayed snapshot"):
			var axis := ((foe.pos as Vector3) - (me.pos as Vector3)).normalized()
			foe.merge({"airborne": false, "vel": Vector3.ZERO, "ward":false, "drawing":false, "down":false}, true)
			var pair := "fire+space" if first else "space+fire"
			var offer := func() -> String:
				for row: Dictionary in m.bot._pairs.reasons(me, foe):
					if row.pair == pair:
						return row.form
				return ""
			t.eq(offer.call(), "bolt", "stationary target across the room")
			foe.ward = true
			t.eq(offer.call(), "" if first else "bolt", "the far Ward faces the caster")
			foe.ward = false
			foe.airborne = true
			t.eq(offer.call(), "", "wait for a foot")
			foe.airborne = false
			foe.pos = me.pos + axis * 5.1
			t.eq(offer.call(), "" if first else "bolt", "a still foot in the middle lane")
			foe.vel = axis * 4.2
			t.eq(offer.call(), "wall", "across a run")
			foe.pos = me.pos + axis * 2.31
			t.eq(offer.call(), "nova" if first else "burst", "close beats near")
			foe.ward = true
			t.eq(offer.call(), "" if first else "burst", "only a back exit still threatens")
	await Kit.close(self, m)


func flue_cover(court: Courtyard, pos: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var block := BoxShape3D.new()
	block.size = size
	shape.shape = block
	body.add_child(shape)
	body.collision_layer = VoxelPart.LAYER_WORLD
	court.add_child(body)
	body.global_position = pos
	return body


func friendly_flue(id: String, order: String) -> void:
	var m := await duel()
	await lane(m, 5.83, 5.0)
	var f := m.wizard(1).f
	for body: Fighter in [f, m.wizard(0).f]:
		body.set_meta(&"duel_side", 0)
		body.set_meta(&"duel_players", 4)
	var hits := gravity_hits(m, f, order)
	if id in ["mind_lot","view_lot"]:
		call("mind_seed",m,order,"gravity" if id=="mind_lot" else "psychic")
	var c := await cast_pair(m, BOOK[id], "bolt", f.torso.global_position)
	if windy_paid(c, id, "bolt"):
		var notes: Dictionary = c.told
		if id in ["startled_release", "iron_mind", "gaze_vine", "ringing_gaze", "gaze_lift", "heavy_head", "marble_gaze", "evil_eye", "mind_lot", "view_lot"]:
			# A gaze lens names its harmless crossing "passed". It must continue
			# through this teammate, without a brow strike or moving the ally.
			var lens: Node = c.actor if id in ["mind_lot","view_lot"] else c
			if not t.check(is_instance_valid(lens) and lens.source==c.source and lens.cast_id==c.cast_id and lens.trial_id==c.trial_id,"actual installed viewer"):
				await Kit.close(self,m)
				return
			var crossed: Dictionary = lens._turned
			var struck: Dictionary = c.struck
			var start := f.torso.global_position
			await Kit.steps(self, HZ)
			var at: Vector3 = notes.get("passed", Vector3.INF)
			t.check(at.is_finite() and at.distance_to(start)<1.0 and crossed.has(f.get_instance_id()), "lens crossed the actual ally")
			t.check(hits.is_empty() and struck.is_empty() and not notes.has("pressure") and not notes.has("burned")
				and not notes.has("brow") and not notes.has("paid_off") and start.distance_to(f.torso.global_position)<0.5,
				"no wound, fire or warp on a teammate")
		else:
			await Kit.steps(self, HZ)
			t.check(hits.is_empty() and not notes.has("pressure") and not notes.has("burned") and not notes.has("passed"), "no wound, fire or warp on a teammate")
	await Kit.close(self, m)
