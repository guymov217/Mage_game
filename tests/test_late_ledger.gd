extends Node
## Use the same real, paid strokes as the school's gameplay regressions.
## Connect only the release and contact observers needed by the ledger.
const Bench := preload("res://tests/ink_balance_kit.gd")
const Kit := preload("res://tests/duel_c_kit.gd")
const Water := preload("res://tests/test_school_tides.gd")
const Gate := preload("res://tests/test_gate_beast.gd")
const Pulse := preload("res://tests/test_school_resonance.gd")
var t


func _watch(m: DuelMatch, index: int) -> Bench.Ledger:
	var ledger := Bench.Ledger.new()
	ledger.symbols = Bench.plan(index)
	ledger.test = m.wizard(0).f
	ledger.foe = m.wizard(1).f
	ledger.lab = m.court.get_node("PartyMagic").lab
	(m.court.get_node("DuelSpells") as DuelSpells).released.connect(ledger._release.bind(m))
	m.court.solid.contacted.connect(ledger._contact)
	return ledger


func _wait(m: DuelMatch, ledger: Bench.Ledger, steps: int) -> void:
	for i in steps:
		await get_tree().physics_frame
		ledger.sample(m)


func _receipt(m: DuelMatch, ledger: Bench.Ledger) -> Dictionary:
	var left := DuelBot.new()
	left.caster = m.casters[0]
	var row := ledger.report(left)
	left.free()
	t.check(row.exact == 1 and row.bills.size() == 1 and row.bills[0].ok, "one exact paid receipt")
	return row


func test_drop_links_on_launch_and_water_first_still_links_immediately() -> void:
	var scene := Water.new()
	scene.t = t
	add_child(scene)
	for index in [506, 74]:
		var m := await scene._room()
		var ledger := _watch(m, index)
		var cs: Caster = m.casters[0]
		if await scene._draw(m, Bench.plan(index)):
			t.check(cs.fire({"point":ledger.foe.torso.global_position if index == 506 else Water.LAND}), "real release")
			var event := cs.last_event
			var serial: int = event.get_meta(&"tide_cast", -1)
			t.check(serial > 0 and ledger.fired.has(event), "paid water ticket")
			if index == 506:
				t.check(ledger.lab.tide.jet == null and not ledger.by_id.has(serial), "the mark is not a shot")
				# A fragment can preserve cast, form and caster. This intentionally
				# misleading contact must not consume the pending drop.
				var fragment := SolidPieces.Piece.new()
				fragment.cast = serial
				fragment.caster = ledger.test
				fragment.form = "bolt"
				fragment.school = "water"
				ledger._contact(fragment, {"first":true, "kind":"shard", "J":0.1})
				t.check(ledger.impacts.is_empty() and not ledger.by_id.has(serial), "no linkage from a shard")
			else:
				t.check(ledger.by_id.get(serial) == event, "ordinary water body already launched")
			var launched := false
			for step in 160:
				await _wait(m, ledger, 1)
				if ledger.lab.tide.jet != null and ledger.by_id.get(serial) == event and ledger.impacts.is_empty():
					launched = true
			var row := _receipt(m, ledger)
			t.check(launched and row.unlinked == 0 and ledger.fired[event].id == serial, "physical launch precedes contact")
			t.check(row.direct == int(index == 506) and ledger.impacts.size() == 1, "drop hits, ground swirl only moves")
		await Kit.close(self, m)
	scene.queue_free()


func test_gate_bite_retry_and_swallowed_opponent_share_no_extra_hit() -> void:
	var scene := Gate.new()
	scene.t = t
	add_child(scene)
	for mode in ["flank", "retry", "box", "gulp"]:
		var m := await scene._room()
		var box: bool = mode in ["box", "gulp"]
		var ledger := _watch(m, 775 if box else 559)
		var beast := await scene._summon(m, box)
		if beast != null:
			var event: CastEvent = m.casters[0].last_event
			var serial: int = event.get_meta(&"beast_ticket", -1)
			# _summon replays the same paid event. lab.serial has advanced.
			t.check(serial == beast.fired.cast and serial != ledger.lab.serial, "original ticket survives a duplicate launch")
			if mode == "retry":
				beast.foe.teleport(beast.foe.torso.global_position + beast.forward.cross(Vector3.UP) * 1.10)
			if mode == "gulp":
				# Deliberately collide serials. The returned bolt still belongs
				# to the other wizard, even when it hits that wizard.
				var foreign := scene._incoming(beast, serial, "water")
				await _wait(m, ledger, 120)
				t.check(beast.last.returned == foreign.get_instance_id() and foreign.caster == ledger.foe, "foreign bolt returned")
				var row := _receipt(m, ledger)
				t.check(row.unlinked == 1 and row.direct == 0 and ledger.impacts.is_empty(), "interception earns no body or hit")
				t.eq(ledger.fired[event].get("unlinked_reason"), "intercepted", "distinct from a missed bite")
			else:
				await _wait(m, ledger, 222)
				var row := _receipt(m, ledger)
				t.eq(beast.attempts, 2 if mode == "retry" else 1, "real attempts")
				t.check(row.unlinked == 0 and ledger.by_id.get(serial) == event, "late bite belongs to its real owner")
				t.check(row.direct == 1 and ledger.impacts.size() == 1, "at most one contact for the payment")
		await Kit.close(self, m)
	scene.queue_free()


func test_pressure_and_return_do_not_add_primary_contacts() -> void:
	var scene := Pulse.new()
	scene.t = t
	add_child(scene)
	for index in [471, 660]:
		var m := await scene._room()
		var ledger := _watch(m, index)
		if index == 660:
			scene._wall(m, Vector3(6, 1.25, -3.75), Vector3(3.3, 2.5, 0.12))
		var hits := []
		var pulse := await scene._launch(m, index == 471, hits)
		if pulse != null:
			var event: CastEvent = m.casters[0].last_event
			var serial: int = event.get_meta(&"resonance", -1)
			await _wait(m, ledger, 195)
			var row := _receipt(m, ledger)
			t.eq(hits.size(), 1 if index == 471 else 2, "actual pressure or wall return reached the opponent")
			t.check(ledger.by_id.get(serial) == event and row.unlinked == 0, "linked to the outgoing body")
			t.check(row.direct == int(index == 660) and ledger.impacts.size() == 1, "no return or ring in direct count")
		await Kit.close(self, m)
	scene.queue_free()
