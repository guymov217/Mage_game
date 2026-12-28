extends "res://tests/measure_kit.gd"


func gauge_bot(pair: String) -> void:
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
			var linear := pair == "air+size"
			var expanding := pair == "size+air"
			var offer := func() -> String:
				for row: Dictionary in m.bot._pairs.reasons(me, foe):
					if row.pair == pair:
						return row.form
				return ""
			foe.pos = me.pos + axis * 8.6
			t.eq(offer.call(), "beam" if linear else "bolt", "do not offer short cones at distance")
			foe.ward = true
			t.eq(offer.call(), "", "do not spend a paid shot into the pane")
			foe.ward = false
			foe.pos = me.pos + axis * 5.1
			t.eq(offer.call(), "bolt" if linear else "beam", "a near still target")
			foe.vel = axis * 4.1
			t.eq(offer.call(), "rune" if pair == "ice+size" else "wall", "catch his next footfall")
			foe.airborne = true
			t.eq(offer.call(), "", "he is off the floor")
			foe.airborne = false
			foe.pos = me.pos + axis * 2.16
			t.eq(offer.call(), "bolt" if expanding else "burst", "commit to the near answer")
			foe.ward = true
			t.eq(offer.call(), "", "even at short range stop at a ward")
	await Kit.close(self,m)


func loose_chip(m: DuelMatch, at: Vector3) -> Breakable.Piece:
	var b := Breakable.Piece.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.23, 0.22, 0.25)
	var solid := CollisionShape3D.new()
	solid.shape = box
	b.add_child(solid)
	b.mass = 0.81
	b.collision_layer = Breakable.LAYER_RUBBLE
	b.collision_mask = VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE | VoxelPart.LAYER_BODY
	b.freeze = true
	b.position = at
	m.court.add_child(b)
	b.global_position = at
	b.add_to_group(&"ammo")
	Breakable.pieces.append(b)
	return b
