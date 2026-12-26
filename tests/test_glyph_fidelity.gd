extends Node
## The large human distribution is a probe, not a gate. These two releases
## differ only at the end of a hand-drawn flick, on the complete alphabet.
const Replay := preload("res://tests/casting/glyph_replay.gd")
var t


func test_flick_and_hold_reach_the_wand_as_different_spells() -> void:
	var player := Replay.new(self)
	for form: String in ["bolt","beam"]:
		var options := {"gain":1.0,"size":0.23,"flick_deg":45.0,"blend":false,"end_curl":false,"release_in_motion":false,
			"poll_hz":125.0,"slip_px":0.0,"drift_px_s":0.0,"dwell_s":0.1 if form=="bolt" else Tuning.f("casting.beam_hold_s")+0.25}
		var row := player.draw("M","",form,5,0.0,options)
		t.check(row.get("charged",false) and row.sent==1,"one charged spell leaves the wand")
		t.check(row.read_ok and row.delivered,"Fire %s read and fired as intended: %s"%[form,row])
		t.eq(row.get("hold",-1.0)>=1.0,form=="beam","the ring matches the ending")
	player.close()
	await get_tree().process_frame
