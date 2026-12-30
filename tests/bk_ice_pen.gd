extends "res://tests/pair_duel_kit.gd"
# Two distinct observations. The second never contributes to bot statistics.
const AuditCast := preload("res://scripts/duel/pairs/pair_cast.gd")
const AuditDuel := preload("res://tests/duel_bot_kit.gd")


func _ready() -> void:
	get_tree().node_added.connect(_observe_caster)
	var duel_row := await AuditDuel.play(self,5,4,14,Tuning.f("duel.round_s"),false,false,wide(),["animation+ice"])
	get_tree().node_added.disconnect(_observe_caster)
	print("BOT_AUDIT ",JSON.stringify(duel_row))
	var sample: Dictionary = JSON.parse_string(OS.get_environment("ORDAN_PEN_SAMPLE"))
	await _replay_packet(sample.packet)
	get_tree().quit(0)


func _observe_caster(who: Node) -> void:
	if who is Caster:
		who.cast.connect(_report_cast.bind("fire"))
		who.charged.connect(_report_cast.bind("charged"))
		who.refused.connect(_report_cast.bind("refused"))
		who.cancelled.connect(func(_s: Stroke,info: Dictionary) -> void:
			print("CANCEL_AUDIT ",JSON.stringify([who.wizard.slot,who.clock,info.get("reason","")])))
		who.fizzled.connect(func(_s: Stroke,_p: Vector3,why: String) -> void:
			print("FIZZLE_AUDIT ",JSON.stringify([who.wizard.slot,who.clock,why])))


func _report_cast(ev: CastEvent,stage: String) -> void:
	print("EVENT_AUDIT ",JSON.stringify({"slot":ev.slot,"t":ev.time,"stage":stage,"result":ev.result.to_dict(),
		"pair":ev.spec.subject+"+"+ev.spec.payload,"form":ev.spec.form,"packet":ev.stroke.to_net(),
		"mana":[ev.mana_before,ev.mana_after],"quality":ev.spec.quality,"actor":ev.get_meta(&"unique_pair",0)}))


func _replay_packet(wire: Dictionary) -> void:
	var m := await duel({"seed":14})
	await lane(m,6.0)
	var ci: CasterInput = m.inputs[0]
	var wand := ci.wand_hand()
	var pen: Caster = m.casters[0]
	var old := pen.events.size()
	var paid := {}
	var launched := []
	var u := pairs_of(m)
	u.child_entered_tree.connect(func(node: Node) -> void:
		if node is AuditCast and node.ev != null and node.ev.has_meta(&"unique_pair"):
			launched.append(node.ev))
	ci.press(wand)
	if ci.drawing:
		var ink := Stroke.from_net(wire,ci.stroke.screen_height())
		var frame := 0
		for i in range(1,ink.size()):
			var tick := roundi(ink.times[i]*float(HZ))
			while frame<tick:
				await frames(1)
				frame += 1
			ci.look(ink.points[i]-ink.points[i-1])
		while frame<roundi(ink.released_at*float(HZ)):
			await frames(1)
			frame += 1
		ci.unpress(wand)
		await frames(1)
		if ci.charged():
			await frames(6)
			await tap(m.court,wand)
		var ev: CastEvent = pen.last_event
		if ev != null and ev.stroke != null and ev.spec != null:
			paid={"result":ev.result.to_dict(),"packet":ev.stroke.to_net(),"pair":ev.spec.subject+"+"+ev.spec.payload,
				"form":ev.spec.form,"events":pen.events.size()-old,"slot":ev.slot,"mana":[ev.mana_before,ev.mana_after],
				"fired":ev.fired_at,"charged":ev.charged_at,"quality":ev.spec.quality,"actor":ev.get_meta(&"unique_pair",0),
				"launched":launched.size()==1 and launched[0]==ev and ev.has_meta(&"unique_pair")}
	print("PAID_AUDIT ",JSON.stringify(paid))
	await Kit.close(self,m)
