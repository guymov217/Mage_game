extends "res://tests/film_harder.gd"
## Film of who meets masonry with his head and sees stars (PartyThrow.Stars), and one look at a broken Ice Bolt in the library.
## Not a suite.
##   -- --probe film_stars film      ORDAN_FILM_ONLY=...  ORDAN_FILM_HARD=<JSON rows as film_harder's>: also headless, to learn who sees them
##   -- --probe film_stars ice       ORDAN_FILM_OUT=<folder>: ice_library.png
## Only the courtyard and the library have walls of stone a man can meet, and both are dark: a lamp of the film's own hangs by the wall.
const STARS := [
	["one", "courtyard", 2, [5.2, -4.4], [7.3, -4.8], "head", [7.6, 1.35, -7.6], [8.9, 1.1, -4.8], 50.0, [9.95, 1.35, -4.9], 2.0, true],
	["two", "courtyard", 2, [5.0, 4.4], [7.6, 4.6], "head", [7.4, 1.4, 7.4], [9.0, 1.1, 4.7], 50.0, [9.95, 1.7, 4.7], 2.0, true],
]


func _film() -> void:
	if OS.get_cmdline_user_args().has("ice"):
		await _ice()
		get_tree().quit()
		return
	if not OS.has_environment("ORDAN_FILM_HARD"):
		OS.set_environment("ORDAN_FILM_HARD", JSON.stringify(STARS))
	await super()


func _ready() -> void:
	super()
	if OS.get_cmdline_user_args().has("ice"):
		_film.call_deferred()


func _court(arena := "courtyard", players := 2) -> DuelMatch:
	var m := await super(arena, players)
	m.court.knock.saw_stars.connect(func(slot: int) -> void: print("FILM stars frame ", frame, " slot ", slot))
	m.court.knock.slammed.connect(func(f: Fighter, hit: Dictionary, _who: int) -> void:
		print("FILM slam ", hit.part.part_name, " %.2f m from his head, %.1f m/s, on " % [(hit.at as Vector3).distance_to(f.head.global_position), hit.speed], hit.wall.name))
	return m


## The throw, and then a look at the face he has after it.
func _smash(m: DuelMatch, row: Array) -> void:
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.9, 0.76)
	lamp.light_energy = float(OS.get_environment("LAMP")) if OS.has_environment("LAMP") else 2.2
	lamp.omni_range = 9.0
	m.court.add_child(lamp)
	lamp.global_position = Vector3(7.2, 3.2, _v(row[6]).z * 0.85)
	await super(m, row)
	_roll(true)
	var f := m.wizard(1).f
	for k in 200:
		await Kit.steps(self, 1)
		var face := f.head.global_basis.z.slide(Vector3.UP).normalized()
		var want := f.head.global_position + face.rotated(Vector3.UP, 0.45) * 1.15 + Vector3.UP * 0.12
		cam_at = cam_at.lerp(want, 0.05)
		cam_to = cam_to.lerp(f.head.global_position, 0.1)
	_roll(false)


## A large Ice Bolt breaks on a bookcase's stone foot or whatever stands there, and lies in the room's own light.
func _ice() -> void:
	var m := await _court("library")
	note.text = ""
	get_viewport().disable_3d = false
	var me := m.wizard(0).f.torso.global_position
	var space := m.court.get_world_3d().direct_space_state
	var best := {}
	for i in 24:
		var way := Vector3.BACK.rotated(Vector3.UP, TAU * i / 24.0)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(me + Vector3.DOWN * 0.3, me + Vector3.DOWN * 0.3 + way * 9.0, VoxelPart.LAYER_WORLD))
		if not hit.is_empty() and absf(hit.normal.dot(way)) > 0.9 and me.distance_to(hit.position) > 2.2 and (best.is_empty() or me.distance_to(hit.position) < me.distance_to(best.position)):
			best = hit
	var at: Vector3 = best.position
	var n: Vector3 = best.normal
	print("ICE at ", at, " on ", best.collider.name)
	for k in 2:
		SpellPhysics.bolt({"school": "ice", "caster": m.wizard(0).f, "from": at + n * 2.0 + Vector3.UP * 0.1, "to": at, "size": 2, "charge": 2.5, "J": 90.0, "speed": 16.0, "cast": 800300 + k})
		await Kit.steps(self, 60)
	await Kit.steps(self, 120)
	var side := n.cross(Vector3.UP).normalized()
	_see(at + n * 2.5 + side * 1.1 + Vector3.UP * 0.55, Vector3(at.x, 0.15, at.z) + n * 0.7, 52.0)
	cam_at = Vector3.ZERO
	await _snap("ice_library")
