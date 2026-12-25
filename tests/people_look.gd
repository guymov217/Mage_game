extends Node
## The people of the academy beside the player's own wizard (docs/tech/academy_people.md):
##   godot --path . -- --probe people_look
## VIEWS=court,bram,...  which cameras (VIEWS below; "all");  SHOT_DIR=dir  a still of each;  COST=1  the frame cost of each
## CLOCK=s  the school's clock at the still (the classes are at the same beat in every run).
## Prints LOOK lines (JSON) and quits.
const VIEWS := {
	"arrival": [],                                    # the player's own camera, as he comes in
	"bram": [Vector3(-0.35, 1.5, -0.35), Vector3(-0.8, 1.15, -2.9), 48.0],
	"court": [Vector3(0.0, 2.6, 1.6), Vector3(0.0, 1.3, -14.0), 62.0],
	"table0": [Vector3(4.4, 1.75, -3.7), Vector3(4.4, 1.1, -7.0), 52.0],
	"table1": [Vector3(-3.0, 1.75, -10.5), Vector3(-5.1, 1.1, -13.4), 52.0],
	"table2": [Vector3(4.2, 1.75, -12.9), Vector3(5.8, 1.1, -16.0), 52.0],
	"table3": [Vector3(-6.0, 1.75, -2.2), Vector3(-8.5, 1.1, -4.4), 52.0],
	"lio": [Vector3(3.2, 1.75, -8.2), Vector3(5.4, 1.1, -10.45), 52.0],
	"rector": [Vector3(-10.4, 3.0, -36.0), Vector3(-13.3, 2.55, -36.5), 52.0],
	"class": [Vector3(7.0, 1.75, -34.0), Vector3(4.6, 1.3, -38.5), 58.0],
	"hall": [Vector3(0.0, 3.6, -27.0), Vector3(0.0, 2.0, -42.0), 66.0],
	"gate": [Vector3(0.0, 2.2, -59.0), Vector3(0.0, 1.2, -72.0), 66.0],
}
var session: Node
var hub: AcademyHub
var life: Node3D
var dir := OS.get_environment("SHOT_DIR")


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	seed(5)
	_run.call_deferred()


## ROW=id,id,...  only these people beside the player's wizard, in the academy's evening light (quick to draw).
func _row(ids: PackedStringArray) -> void:
	var hub_light := AcademyHub.new()
	add_child(hub_light)
	hub_light._light()
	var floor_ := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(40, 40)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("4a4e66")
	plane.material = mat
	floor_.mesh = plane
	add_child(floor_)
	for x: float in [-3.0, 0.0, 3.0]:
		HubKit.lamp(hub_light, Vector3(x, 2.9, -0.4), Color("ffd388"), 2.6, 6.4)
	Wizard.stage(hub_light, false)
	var gap := 0.86
	var x0 := -gap * ids.size() * 0.5
	const BACK := Vector3(0, 0, -3)
	var turn := deg_to_rad(float(OS.get_environment("TURN")))
	var w := Wizard.spawn(hub_light, Vector3(x0, 0.02, 0) + BACK, Vector3(x0 + 2.0 * sin(turn), 0, 2.0 * cos(turn)) + BACK, Color.WHITE, 0, "ice", "Wizard", "adept", LookData.default_look())
	w.process_mode = Node.PROCESS_MODE_DISABLED
	for i in ids.size():
		var p := AcademyPerson.make(ids[i], {}, i)
		add_child(p)
		p.position = Vector3(x0 + gap * (i + 1), 0, 0) + BACK
		p.rotation.y = turn
		if OS.get_environment("ARM") == "wave":
			p.reach(Basis(Vector3.BACK, -0.55) * Basis(Vector3.RIGHT, -1.7))
		elif OS.get_environment("ARM") == "point":
			p.point(Vector3(0.6, 0.1, 0.8))
	var cam := Camera3D.new()
	add_child(cam)
	var span := gap * (ids.size() + 1)
	cam.fov = 30.0
	cam.look_at_from_position(Vector3(0, 1.45, maxf(span * 0.62 / (tan(deg_to_rad(15.0)) * 16.0 / 9.0), 4.6)) + BACK, Vector3(0, 1.08, 0) + BACK)
	if OS.get_environment("HEADS") == "1":
		cam.fov = 12.0
		cam.look_at_from_position(Vector3(0, 1.6, span * 0.5 / (tan(deg_to_rad(6.0)) * 16.0 / 9.0)) + BACK, Vector3(0, 1.5, 0) + BACK)
	cam.current = true
	for i in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(dir.path_join("row.png"))
	get_tree().quit(0)


func _run() -> void:
	if OS.get_environment("ROW") != "":
		_row(OS.get_environment("ROW").split(","))
		return
	if OS.get_environment("SAVE") == "read":
		Save.set_value("first_lesson_done", true)
		const Course := preload("res://scripts/ordan/hub/academy_course.gd")
		for i in Course.BOOK.size():
			Save.set_value(Course.BOOK[i], Course.pages(i))
	var t0 := Time.get_ticks_msec()
	session = AcademySession.start(self, DisplayServer.get_name() == "headless", "hub")
	hub = session.scene
	life = hub.get_node("evening_classes")
	print("LOOK ", JSON.stringify({"built_ms": Time.get_ticks_msec() - t0}))
	for i in 40:
		await get_tree().physics_frame
	await get_tree().process_frame
	var cam := Camera3D.new()
	hub.add_child(cam)
	var names: Array = VIEWS.keys() if OS.get_environment("VIEWS") in ["", "all"] else Array(OS.get_environment("VIEWS").split(","))
	if OS.get_environment("WALK") == "1":
		await _walk(cam)
		return
	for id: String in names:
		var v: Array = VIEWS[id]
		if v.is_empty():
			hub.magister.current = true
		else:
			cam.look_at_from_position(v[0], v[1])
			cam.fov = v[2]
			cam.current = true
		life.set("_time", float(OS.get_environment("CLOCK")) if OS.get_environment("CLOCK") != "" else 4.0)
		for i in 2:
			await get_tree().process_frame
		if dir != "":
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(dir.path_join(id + ".png"))
		if OS.get_environment("COST") == "1":
			await _cost(id)
	get_tree().quit(0)


func _cost(id: String) -> void:
	var rid := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid, true)
	var out := {"view": id}
	for people: bool in [true, false]:
		var frames := 3
		var cpu := 0.0
		var gpu := 0.0
		var logic := 0.0
		life.visible = people
		for i in 2:
			await get_tree().process_frame
		for i in frames:
			await RenderingServer.frame_post_draw
			cpu += RenderingServer.viewport_get_measured_render_time_cpu(rid)
			gpu += RenderingServer.viewport_get_measured_render_time_gpu(rid)
		if people:
			life.set_process(false)
			var a := Time.get_ticks_usec()
			for i in 120:
				life._process(1.0 / 60.0)
			logic = (Time.get_ticks_usec() - a) / 120000.0
			life.set_process(true)
		var k := "with" if people else "without"
		out[k] = {"draws": RenderingServer.viewport_get_render_info(rid, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),
			"tris": RenderingServer.viewport_get_render_info(rid, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME),
			"shadow_draws": RenderingServer.viewport_get_render_info(rid, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),
			"shadow_tris": RenderingServer.viewport_get_render_info(rid, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME),
			"cpu_ms": snappedf(cpu / frames, 0.01), "gpu_ms": snappedf(gpu / frames, 0.1)}
		if people:
			out[k].logic_ms = snappedf(logic, 0.001)
			out[k].video_mb = snappedf(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, 0.1)
			out[k].static_mb = snappedf(Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, 0.1)
	life.visible = true
	print("LOOK ", JSON.stringify(out))


## A walk at eye height, past Bram and the classes of the court, into the hall and up to the Rector (for --write-movie).
## Each row: where he is, what he looks at, the second he is there.
const STEPS := [
	[Vector3(0.3, 1.65, 1.2), Vector3(-0.8, 1.35, -2.9), 0.0], [Vector3(0.5, 1.65, -0.6), Vector3(-0.8, 1.35, -2.9), 2.5],
	[Vector3(1.7, 1.65, -3.2), Vector3(4.4, 1.2, -7.0), 5.0], [Vector3(2.6, 1.65, -5.6), Vector3(5.0, 1.25, -8.0), 7.0],
	[Vector3(3.1, 1.65, -10.6), Vector3(5.4, 1.35, -10.7), 9.0], [Vector3(3.2, 1.7, -12.9), Vector3(5.8, 1.2, -16.0), 11.5],
	[Vector3(0.6, 1.9, -16.5), Vector3(-1.0, 2.0, -28.0), 14.0], [Vector3(0.0, 2.9, -24.5), Vector3(0.0, 2.2, -36.0), 17.0],
	[Vector3(-3.2, 2.95, -29.0), Vector3(-5.0, 2.3, -35.0), 19.5], [Vector3(-7.2, 2.95, -32.6), Vector3(-10.0, 2.4, -38.0), 22.0],
	[Vector3(-10.2, 2.95, -35.2), Vector3(-13.25, 2.6, -36.4), 24.5], [Vector3(-11.5, 2.95, -35.8), Vector3(-13.25, 2.7, -36.4), 26.0]]


func _walk(cam: Camera3D) -> void:
	get_viewport().scaling_3d_scale = 0.75
	cam.fov = 58.0
	cam.current = true
	var t := float(OS.get_environment("FROM")) if OS.get_environment("FROM") != "" else 0.0
	life.set("_time", 4.0 + t)
	var last := float(STEPS[-1][2])
	while t < last:
		var i := 1
		while float(STEPS[i][2]) < t:
			i += 1
		var k := (t - float(STEPS[i - 1][2])) / (float(STEPS[i][2]) - float(STEPS[i - 1][2]))
		var rows := [STEPS[maxi(i - 2, 0)], STEPS[i - 1], STEPS[i], STEPS[mini(i + 1, STEPS.size() - 1)]]
		cam.look_at_from_position((rows[1][0] as Vector3).cubic_interpolate(rows[2][0], rows[0][0], rows[3][0], k),
			(rows[1][1] as Vector3).cubic_interpolate(rows[2][1], rows[0][1], rows[3][1], k))
		await get_tree().process_frame
		t += float(OS.get_environment("STRIDE")) if OS.get_environment("STRIDE") != "" else get_process_delta_time()
		if dir != "" and OS.get_environment("STRIDE") != "":
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(dir.path_join("w%05.1f.png" % t))
	get_tree().quit(0)
