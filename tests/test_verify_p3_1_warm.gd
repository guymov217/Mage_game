extends Node
## Verifier probe for P3-1 (in the gate, a measurement only): what the headless warm-up costs at build (fresh process, cold shapes).

var t


func test_warm_cost() -> void:
	var t0 := Time.get_ticks_usec()
	var c := Courtyard.open(self, true)
	var open_ms := float(Time.get_ticks_usec() - t0) / 1000.0
	var keys := Breakable._shapes.keys().filter(func(k): return String(k).begins_with("ac_column") or String(k).begins_with("ac_low_wall")).size()
	# The same open again, shapes already warm (what the warm-up costs is the difference).
	c.queue_free()
	await get_tree().physics_frame
	await get_tree().physics_frame
	var t1 := Time.get_ticks_usec()
	var c2 := Courtyard.open(self, true)
	var open2_ms := float(Time.get_ticks_usec() - t1) / 1000.0
	var t2 := Time.get_ticks_usec()
	Breakable.warm("ac_wood_screen", true)
	var screen_ms := float(Time.get_ticks_usec() - t2) / 1000.0
	print("     Courtyard.open headless cold %.0f ms (%d column/wall shapes made), warm %.0f ms; wood screen warm-up %.0f ms" % [open_ms, keys, open2_ms, screen_ms])
	t.check(true, "measured")
	c2.queue_free()
	Physique.forced = ""
