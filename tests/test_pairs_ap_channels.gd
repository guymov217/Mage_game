extends "res://tests/measure_kit.gd"
## Observe the paid CastEvent, physical stream and SoundDirector from the same
## live drawing. The event log only records cues for which a player was taken.
const AP_ORDERS := ["bone_porter", "behemoth", "waxing", "felled_tree", "spark_fork", "hanging_lens"]


func test_ap_bolts_are_single_releases() -> void:
	for id: String in AP_ORDERS:
		await _listen(id, "bolt")


func test_ap_rays_follow_the_held_hand_and_fade_on_release() -> void:
	for id: String in AP_ORDERS:
		await _listen(id, "beam")


func _listen(id: String, form: String) -> void:
	var m := await duel()
	await lane(m, 5.0, 5.0)
	var pen: Caster = m.casters[0]
	var ci := m.court.caster
	var sd := m.court.sound
	var label := id + "/" + form
	if not t.check(is_instance_valid(sd), label + " needs live sound"):
		await Kit.close(self, m)
		return
	var who := String(m.wizard(0).name)
	var start := sd.events_log.size()
	var c := await cast_pair(m, BOOK[id], form, m.wizard(1).f.torso.global_position)
	if windy_paid(c, id, form):
		var ev: CastEvent = c.ev
		var lead := "spell.%s.cast" % ev.spec.subject
		var reply := "spell.%s.cast" % ev.spec.payload
		var ray := "spell.%s.ray" % ev.spec.subject
		var channelled := form == "beam"
		t.eq(pen.beam_held(), channelled, label + " state at release")
		await Kit.steps(self, 18)
		var heard := PackedStringArray()
		var times := {}
		for entry: Dictionary in sd.events_log.slice(start):
			if entry.who == who:
				heard.append(entry.ev)
				times[entry.ev] = entry.t
		for cue: String in [lead, "form." + form, reply]:
			t.eq(heard.count(cue), 1, label + " one " + cue)
		t.eq(heard.count("form.bolt" if channelled else "form.beam"), 0, label + " no other gesture")
		t.eq(heard.count(ray), int(channelled), label + " only a held Ray starts its loop")
		if times.has(lead) and times.has(reply):
			var delay := float(times[reply]) - float(times[lead])
			t.check(delay >= 0.07 and delay <= 0.095, label + " second school answers after the first")
		if channelled:
			t.check(pen.beam_held() and pen.beam_state().get("ev") == ev, label + " same paid cast")
			t.check(is_instance_valid(c) and c.held > 0.0 and not c.jet.is_empty()
				and c.jet.from.distance_to(c.jet.to) > 0.1, label + " ray occupies space")
			var channel := {}
			if t.check(sd._streams.size() == 1, label + " one sound channel"):
				channel = sd._streams[0]
				t.check(channel.source == pen and channel.ev == ev and channel.who == who,
					label + " loop belongs to this hand")
				t.check(sd.busy(channel.player) and channel.player.stream != null
					and channel.info.ev == ray and channel.player.bus == &"SFX", label + " live Ray audio")
			ci.unpress(ci.wand_hand())
			await Kit.steps(self, 18)
			t.check(not is_instance_valid(c) or (c.held < 0.0 and c.jet.is_empty()), label + " stream stopped")
			if not channel.is_empty():
				t.check(not sd.busy(channel.player) or not is_same(sd._info.get(channel.player), channel.info),
					label + " release finished fading even if player was reused")
		t.check(not pen.beam_held() and sd._streams.is_empty(), label + " no lingering Ray")
	await Kit.close(self, m)
