extends Node
## -- --probe puzzle_shots    pictures of campaign puzzles from the player's own camera, through the real course.
## ORDAN_SHOT_BEATS=0,4,7  ORDAN_SHOT_DIR=/abs/dir  ORDAN_SHOT_TAG=before  ORDAN_SHOT_WAIT=1.5
const Course := preload("res://scripts/ordan/hub/academy_course.gd")


func _ready() -> void:
	var dir := OS.get_environment("ORDAN_SHOT_DIR")
	var tag := OS.get_environment("ORDAN_SHOT_TAG")
	var wait := float(OS.get_environment("ORDAN_SHOT_WAIT")) if OS.has_environment("ORDAN_SHOT_WAIT") else 1.5
	for s in OS.get_environment("ORDAN_SHOT_BEATS").split(",",false):
		var c := Course.new()
		add_child(c)
		var beat := int(s)
		c.prepare(false,false,-1,"story")
		c.beat = beat
		c._end = Course.ROOMS.size()
		c.open_prepared()
		c.trial.yard.caster.capture_mouse = false
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		var until := c.trial.clock + wait
		RenderingServer.render_loop_enabled = false      # only the last frames need drawing
		while c.trial.clock < until:
			await get_tree().process_frame
		RenderingServer.render_loop_enabled = true
		for i in 3:
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s_%02d_%s.png" % [dir,tag,beat,Course.TASKS[beat]])
		print("SHOT ",beat," ",Course.TASKS[beat])
		c.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
	get_tree().quit()
