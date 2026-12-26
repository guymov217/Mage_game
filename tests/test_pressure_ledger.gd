extends Node
const Bench := preload("res://tests/ink_balance_kit.gd")
const Lane := preload("res://tests/test_school_pressure.gd")
const Kit := preload("res://tests/duel_c_kit.gd")
var t


func test_paid_pressure_tracks_actual_contact_and_rejects_a_duplicate_piece() -> void:
	var scene := Lane.new()
	scene.t = t
	add_child(scene)
	for mode in ["topple","ward","slam","leave"]:
		var m := await scene._room()
		var ledger := Bench.Ledger.new()
		ledger.symbols = ["spiral","anchor"] if mode in ["topple","ward"] else ["anchor","spiral"]
		ledger.test = m.wizard(0).f
		ledger.foe = m.wizard(1).f
		ledger.lab = m.court.get_node("PartyMagic").lab
		(m.court.get_node("DuelSpells") as DuelSpells).released.connect(ledger._release.bind(m))
		m.court.solid.contacted.connect(ledger._contact)
		await scene._case(m,mode)
		var serial := ledger.lab.serial
		if t.check(ledger.by_id.get(serial) == m.casters[0].last_event,"identity of paid front"):
			var impostor := SolidPieces.Piece.new()
			impostor.cast = serial
			impostor.form = "bolt"
			impostor.caster = ledger.test
			ledger._contact(impostor,{"first":true,"kind":"pebble","J":1.0})
			t.check(ledger.impacts.is_empty(), "another piece cannot claim it")
			var left := DuelBot.new()
			left.caster = m.casters[0]
			var row := ledger.report(left)
			left.free()
			t.check(row.exact == 1 and row.unlinked == 0 and row.bills[0].ok, "one paid pressure release")
			t.eq(row.direct,int(mode in ["topple","slam"]),"direct only for the actual pressure blow")
			t.eq(row.blocked,int(mode == "ward"),"blocked only at Ward")
		await Kit.close(self,m)
	scene.queue_free()
