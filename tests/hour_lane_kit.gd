extends "res://tests/wind_lane_kit.gd"


func hour_bot(key: String) -> void:
	var m := await duel({"foe": "bot", "bot_tier": 5})
	await lane(m, 8.1, 5.0)
	if t.check(await until(HZ, func(): return m.bot._pairs != null), "clock book ready"):
		m.bot.set_physics_process(false)
		var fan := key == "air+time"
		var toss := key == "telekinesis+time"
		var me := BotEyes.self_state(m.wizard(1), m.casters[1])
		var foe := {"pos": me.pos + Vector3.LEFT * 8.6, "vel": Vector3.ZERO, "slot": 0,
			"airborne": false, "down": false, "drawing": true, "ward": false}
		var offer := func() -> String:
			for row: Dictionary in m.bot._pairs.reasons(me, foe, ["nova", "wall", "bolt", "beam", "burst"]):
				if row.pair == key:
					return row.form
			return ""
		t.eq(offer.call(), "beam" if fan else "bolt", "dry distant caster")
		foe.ward = true
		t.eq(offer.call(), "", "do not spend into a Ward")
		foe.ward = false
		foe.drawing = false
		foe.pos = me.pos + Vector3.LEFT * 4.96
		foe.vel = Vector3.RIGHT * 4.91 if fan or toss else Vector3.ZERO
		t.eq(offer.call(), "burst" if fan else ("wall" if toss else "beam"), "runner or steady target")
		foe.pos = me.pos + Vector3.LEFT * 2.55
		foe.vel = Vector3.RIGHT * 4.91
		foe.drawing = true
		t.eq(offer.call(), "burst" if toss else "nova", "make space against a charge")
	await Kit.close(self, m)


func hour_stone(m: DuelMatch, point: Vector3) -> Breakable.Piece:
	var p := Breakable.Piece.new()
	p.collision_layer = Breakable.LAYER_RUBBLE
	p.mass = 0.77
	p.freeze = true
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3.ONE * 0.12
	shape.shape = box
	p.add_child(shape)
	p.set_meta(&"kind", "stone")
	m.court.add_child(p)
	p.global_position = point
	p.add_to_group(&"ammo")
	Debris.count(p)
	return p
