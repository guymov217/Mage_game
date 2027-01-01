extends "res://tests/test_thing_boiler.gd"
func test_zz_flat() -> void:
	for j in 44:
		var i: int = j % 22
		Tuning.value("party.boiler").lead_m = [0.3, 9.0][j / 22]
		var m := _room({"players": 2} if i < 20 else {})
		var b := _b(m)
		var th: Variant = m.court.things
		var hit: bool = await _throw(m, 0, 1, 2.8 if i >= 20 else 2.2 + 0.2 * (i % 9), 0.6 if i >= 20 else 0.35 * i, 810000 + (0 if i >= 20 else i))
		if hit:
			var f := m.wizard(1).f
			var path := []
			for a: float in [0.1, 0.2, 0.3, 0.42, 0.55]:
				await _until(m, a)
				var worst := 0.0
				var who := ""
				for q: VoxelPart in f.parts:
					if Boiler.SPLAYED.has(String(q.part_name)) and th.held(f):
						var d := q.global_position.distance_to(b.carrier(th.age_of(b)) * (th.holds[f.get_instance_id()].rel[q] as Transform3D).origin)
						if d > worst:
							worst = d
							who = q.part_name
				path.append("%s %.2f" % [who, worst])
			print("FLAT %s %d %s %s" % [Tuning.value("party.boiler").lead_m, i, path, m.court.knock.crash.log.map(func(e): return "%s %d" % [e.part, e.took])])
		await Kit.close(self, m)
	t.check(true, "x")
