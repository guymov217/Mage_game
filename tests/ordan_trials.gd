extends Node
## A fixed-clock inspection of actual trial scenes. Run with --fixed-fps 30 -- --probe ordan_trials.
## TRIALS is an optional comma-separated list of enemy ids. SHOT_DIR receives unedited captures.

func _ready() -> void:
	var ids := OS.get_environment("TRIALS")
	var dest := OS.get_environment("SHOT_DIR")
	var headless := DisplayServer.get_name() == "headless"
	for i in CreatureDirector.encounters().size():
		var key: String = CreatureDirector.encounters()[i].id
		if ids != "" and key not in ids.split(","):
			continue
		var d := CreatureDirector.open(self,i,headless)
		for frame in (740 if headless else 16):
			await get_tree().physics_frame
		print("Trial ",key," active=",d.active.size()," at ",d.clock)
		if not headless and dest != "":
			await RenderingServer.frame_post_draw
			var code := get_viewport().get_texture().get_image().save_png(dest.path_join(key+".png"))
			if code != OK:
				push_error("Unable to save trial image")
				get_tree().quit(1)
				return
		d.yard.queue_free()
		await get_tree().process_frame
		await get_tree().physics_frame
	get_tree().quit()
