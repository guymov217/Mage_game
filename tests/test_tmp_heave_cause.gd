extends "res://tests/party_furniture_kit.gd"
const OPTS2 := {"mode": "net", "party": true, "dedicated": true, "probe": true, "clear_lane": true}


func _case(how: String, aside: float) -> void:
	var m: DuelMatch = await (_bare() if how == "neither" else _room())
	if how == "props":
		var h := m.court.get_node_or_null("PartyHeave")
		print("   rule node there: ", h != null)
		if h != null:
			h.set_physics_process(false)
			h.set_process(false)
			h.free()
	var tea := _find(m, "party_tea")
	var row := await _throw(m, tea, Vector3(5.5, 0, Z - aside), PI / 2.0)
	print("CAUSE ", how, " aside ", aside, " in ", row.speed_in, " after ", row.speed_after, " blows ", row.blows, " by ", row.paired)
	await Kit.close(self, m)


func test_cause() -> void:
	for aside: float in [0.0, 1.76, 1.8, 1.84]:
		for how in ["both", "props", "neither"]:
			await _case(how, aside)
	t.check(true, "told")


func test_near() -> void:
	var m := Kit.start(self, OPTS2)
	await Kit.fight(self, m)
	for b: Breakable in m.find_children("*", "Breakable", true, false):
		print("NEAR ", b.model, " ", b.global_position, " turn ", b.global_rotation.y)
	print("SEATS ", m.wizard(0).f.torso.global_position, m.wizard(1).f.torso.global_position)
	t.check(true, "told")
	await Kit.close(self, m)
