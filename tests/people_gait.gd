extends Node
## Film probe of how the academy's people move (docs/tech/academy_people.md, "Moving"), on a floor of half-metre tiles so that a
## sliding foot shows. MODE=walk: three of them go by from the side. MODE=habits: everyone plays their habits side by side.
##   godot --path . --fixed-fps 24 --quit-after 240 --write-movie x.avi -- --probe people_gait
const Motion := preload("res://scripts/ordan/hub/people_motion.gd")
var crowd: Array[AcademyPerson] = []
var speeds: Array[float] = []
var walking := true
var t := 0.0


func _ready() -> void:
	var stage := AcademyHub.new()
	add_child(stage)
	stage._light()
	for i in 24:
		for j in 12:
			var tile := MeshInstance3D.new()
			var box := BoxMesh.new()
			box.size = Vector3(0.5, 0.05, 0.5)
			var mat := StandardMaterial3D.new()
			mat.albedo_color = Color("5a6080") if (i + j) % 2 == 0 else Color("3f4460")
			box.material = mat
			tile.mesh = box
			tile.position = Vector3(i * 0.5 - 6.0, -0.025, j * 0.5 - 5.0)
			add_child(tile)
	for x: float in [-3.0, 0.0, 3.0]:
		HubKit.lamp(stage, Vector3(x, 2.9, 1.4), Color("ffd388"), 2.6, 6.4)
	walking = OS.get_environment("MODE") != "habits"
	var ids := ["nera", "senior", "stout"] if walking else ["nera", "lio", "senior", "liri", "tavi", "stout", "iva", "bram"]
	for i in ids.size():
		var p := AcademyPerson.make(ids[i], {}, i)
		add_child(p)
		crowd.append(p)
		if walking:
			p.position = Vector3(-3.4 - 0.5 * i, 0, 0.6 - 1.2 * i)
			p.rotation.y = PI / 2
			speeds.append([1.05, 0.75, 1.35][i])
		else:
			p.position = Vector3((i - 3.5) * 1.02, 0, 0)
			p.motion._next = INF
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 34.0
	if walking:
		cam.look_at_from_position(Vector3(0.0, 1.35, 6.2), Vector3(0, 0.95, 0))
	else:
		cam.look_at_from_position(Vector3(0.0, 1.5, 7.6), Vector3(0, 1.12, 0))
	cam.current = true


func _process(dt: float) -> void:
	t += dt
	for i in crowd.size():
		if walking:
			crowd[i].position.x += speeds[i] * smoothstep(0.2, 0.9, t) * dt
		elif t > 0.6:
			var list := Motion.HABITS.keys()
			if crowd[i].motion.habit == "" and fposmod(t, 5.4) < 0.7:
				crowd[i].motion.play(list[(i + int(t / 5.4) * 5) % list.size()])
