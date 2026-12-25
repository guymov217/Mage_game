extends Node
## Probe: the academy map's sheet on its own, for judging the drawing in any language without the academy behind it.
##   STAGE=en,de,ru,th  SHOT_DIR=...
const Sheet := preload("res://scripts/ordan/hub/academy_map.gd")
const Path := preload("res://scripts/ordan/hub/academy_path.gd")


func _ready() -> void:
	get_viewport().disable_3d = true
	Save.set_value("first_lesson_done", true)
	Save.set_value(Path.Course.BOOK[0], Path.Course.pages(0))
	for code: String in OS.get_environment("STAGE").split(","):
		Loc.apply(code)
		var m := Sheet.new()
		m.me = Vector2(3, -1)
		m.facing = Vector2(-0.6, 0.8)
		m.step = Path.next()
		if m.step.kind in ["chapter", "class"]:
			var at: Vector3 = Path.Lesson.Life.class_spots()[int(m.step.station)]
			m.way = Sheet.Walk.open().route(m.me, Vector2(at.x, -at.z))
		var t0 := Time.get_ticks_usec()
		add_child(m)
		print("MAP built in %.1f ms" % ((Time.get_ticks_usec() - t0) / 1000.0))
		for i in 30:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOT_DIR") + "/map_" + code + ".png")
		m.queue_free()
		await get_tree().process_frame
	get_tree().quit()
