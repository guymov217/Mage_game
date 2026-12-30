extends "res://tests/root_floor_kit.gd"
## Two genuine opposing bodies in a local training room. The ordinary
## factory limits auto-attachment to two seats. Supply the room here.
func conductors(id: String) -> DuelMatch:
	var m := DuelMatch.start(self,{"arena":"lake","mode":"bot","foe":"bot","training":true,"players":4,"teams":true,"headless":true,"seed":7,"local_slot":0})
	for ci: CasterInput in m.inputs:
		ci.human = false
		ci.frame_clock = true
		if is_instance_valid(ci.cam):
			ci.cam.frame_clock = true
	m.inputs[0].press(m.inputs[0].wand_hand())
	m.inputs[0].unpress(m.inputs[0].wand_hand())
	if not t.check(await Kit.wait_phase(self,m,"fight",240),"four active wizards"):
		await Kit.close(self,m)
		return null
	for bot: DuelBot in m.training_bots:
		bot.set_physics_process(false)
	var room_ := Pairs.Rooms.Duel.new()
	room_.court = m.court
	room_.duel = m
	var manager := Pairs._join(m.court,room_)
	t.check(is_instance_valid(manager) and manager.live(),"local four-body room")
	await Kit.steps(self,48)
	m.casters[0].symbols = BOOK[id].duplicate()
	m.wizard(0).f.teleport(Vector3(-3.21,0.0,4.25),true)
	m.wizard(1).f.teleport(Vector3(-3.56,0.0,-3.71),true)
	m.wizard(2).f.teleport(Vector3(-0.81,0.0,4.25),true)
	m.wizard(3).f.teleport(Vector3(0.17,0.0,2.63),true)
	for seat in 4:
		m.wizard(seat).f.set_armor_pieces([])
	await Kit.steps(self,38)
	return m
