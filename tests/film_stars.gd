extends "res://tests/film_harder.gd"
## Film of who meets masonry with his head and sees stars (PartyThrow.Stars), and one look at a broken Ice Bolt in the library.
## Not a suite.
##   -- --probe film_stars film      ORDAN_FILM_ONLY=...  ORDAN_FILM_HARD=<JSON rows as film_harder's>: also headless, to learn who sees them
##   -- --probe film_stars ice       ORDAN_FILM_OUT=<folder>: ice_library.png
const STARS := [
	["wall", "courtyard", 2, [5.2, -4.4], [7.3, -4.8], "torso", [7.6, 1.35, -8.0], [8.5, 1.1, -4.9], 56.0, [9.95, 1.35, -4.9], 2.0, true],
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
