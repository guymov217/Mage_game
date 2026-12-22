extends Node
## Optional start-up sample, for a fresh editor/debug process. -- --probe boot_footprint [2|4|8]
## Run the same probe before and after changing the loader. Godot's allocator
## count is not Windows private commit. Release templates can return zero.
## Optional seats build a dedicated match locally up to the bow only. No
## ENet peer, socket, combat or player save is involved.


func _sample() -> Dictionary:
	var legacy: Variant = Data.get("_legacy")
	return {"since_start_ms":Time.get_ticks_msec(), "godot_bytes":OS.get_static_memory_usage(),
		"legacy":legacy.keys() if legacy is Dictionary else ["original_loader"],
		"builds":(FineBody._tpl.get("builds", {}) as Dictionary).size()}


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() not in [2,3] or args[0]!="--probe" or args[1]!="boot_footprint" \
			or (args.size()==3 and args[2] not in ["2","4","8"]) \
			or DisplayServer.get_name()!="headless" or Save.path!="user://test_save_%d.json" % OS.get_process_id():
		printerr("Run --headless -- --probe boot_footprint [2|4|8]")
		get_tree().quit(2)
		return
	var seats := int(args[2]) if args.size()==3 else 0
	var report := {"seats":seats, "ready":_sample()}
	if seats>0:
		var m := DuelMatch.start(self, {"mode":"net","arena":"lake","players":seats,
			"party":seats>2,"open_arena":seats==8,"dedicated":true,"headless":true,"probe":true,"seed":7})
		if m.phase!="bow" or m.court.wizards.size()!=seats:
			printerr("Could not build the requested room")
			get_tree().quit(1)
			return
		report.bow = _sample()
	# For an unchanged loader these reads should already be warm. In a
	# fresh Ordan build the difference isolates the work no longer on boot.
	var before := _sample()
	var start := Time.get_ticks_usec()
	var bodies := Data.beasts.size()
	var ladder := Data.campaign.size()
	report.legacy_read_us = Time.get_ticks_usec()-start
	report.legacy_read_bytes = OS.get_static_memory_usage()-int(before.godot_bytes)
	report.after_read = _sample()
	report.species = bodies
	report.ladder_keys = ladder
	print("BOOT_FOOTPRINT ", JSON.stringify(report))
	get_tree().quit(0 if bodies>0 and ladder>0 else 1)
