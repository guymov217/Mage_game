extends Node3D
## Shows the next step in the world (docs/tech/academy_guidance.md): one gold star over the person or the door that
## matters, a path of small gold inlays to it, the porter who sends you, and the person who calls you over.
## It lives in the hub and reads AcademySession; the line on the screen is class_guide.gd's. In a headless run it does
## all of it but the drawing.
## A new player is led all the way. Once the first chapter is read there is only a small star over the next person or
## door, until the player asks to be led ("Follow the star" in the journal, or a class picked there).
const Path := preload("res://scripts/ordan/hub/academy_path.gd")
const Walk := preload("res://scripts/ordan/hub/hub_walk.gd")
const Places := preload("res://scripts/ordan/hub/academy_places.gd")
const Porter := preload("res://scripts/ordan/hub/academy_porter.gd")
const GOLD := Color("ff9a1f")
const PALE := Color("ffd27a")
## The star in cubes, seen from the front.
const STAR := ["......#......", "......#......", ".....###.....", ".....###.....", "....#####....", "..#########..", "#############",
	"..#########..", "....#####....", ".....###.....", ".....###.....", "......#......", "......#......"]
const STAR_CUBE := 0.075
const PASSED_M := 0.3
const COURT := Rect2(-13.0, -3.0, 26.0, 22.0) # plan: the court, whose edge the quiet mark hangs at for a place beyond it
const PUPIL := Vector3(0.89, 0, 0) # the one of a table's two who asks (academy_life.gd seats them this far apart)

var session: Node
var hub: AcademyHub
var walk: RefCounted
var step := {}                    # what the star is for now (academy_path.gd), {} for nothing
var errand := {}                  # the step the story asks for, also while the star leads to a place picked on the map
var led := true                   # star, path, porter and lines (a new player, or one who asked); else the quiet mark
var way := PackedVector2Array()   # the way there, plan points
var reach := 0.0                  # its length (m)
var along := 0.0                  # how far down it the player is
var star_at := Vector3.ZERO       # where the star hangs
var arrived := false              # the star hangs over its goal, not over a corner on the way
var said := ""                    # the line in the bubble (already in the player's language)
var said_by := ""
var said_at := Vector3.ZERO
var porter: Porter
var _visit := {}                  # a place or a person picked on the map (academy_places.gd)
var _met := false                 # and the player has reached it
var _asked := ""                  # the step the player asked to be led to
var _said_t := 0.0
var _call_t := 0.0
var _called := ""
var _poll := 0.0
var _goal := Vector3.INF           # what the prompt is on: a table, a door, a desk
var _time := 0.0
var _still := false
var _star: Node3D
var _beam: MeshInstance3D
var _ring: MeshInstance3D
var _glow: OmniLight3D
var _inlays: MultiMeshInstance3D
var _studs := PackedVector3Array() # every inlay of the way, from the goal back
var _voice: AudioStreamPlayer3D


func setup(s: Node, h: AcademyHub) -> void:
	session = s
	hub = h
	name = "academy_guide"
	walk = Walk.open()
	for point: Vector3 in Path.Lesson.Life.class_spots():
		walk.keep_clear(Vector2(point.x, -point.z), Tuning.f("guide.crowd_m"))
	for d: Dictionary in hub.daises.values():      # a way never crosses a circle that would queue the player
		walk.keep_clear(Vector2(d.pos.x, -d.pos.z), 2.2)
	add_to_group(&"ordan_motion_preferences")
	var prefs: Variant = Save.get_value("settings", {})
	set_motion_preference(str(prefs.get("camera_motion", "normal")) if prefs is Dictionary else "normal")
	porter = Porter.new()
	add_child(porter)
	porter.setup(self, hub.get_node_or_null("evening_classes"))
	hub.spots.append(porter.spot)
	if hub.visuals:
		preload("res://scripts/ordan/hub/academy_map_ink.gd").plan(walk.rows, walk.origin, Walk.CELL)   # (the map opens without a hitch)
		_build()


func set_motion_preference(mode: String) -> void:
	_still = mode in ["reduced", "off"]


## The player may see and be led: walking in the court, not queued, no page open.
func active() -> bool:
	return session != null and session.state == "hub" and is_instance_valid(hub) and hub.wizard != null \
		and hub.queued == "" and session.overlay == null and session.ui.book == null


## Read the saves again and point at the next step (a class picked in the journal comes first).
func refresh() -> void:
	var before := String(step.get("id", ""))
	var picked := -1
	if is_instance_valid(session.class_guide):
		picked = int(session.class_guide.target)
	if picked >= 0:
		step = Path.class_step(Path.Lesson.SUBJECTS.find(Path.Lesson.Life.school_at(picked)), picked)
		step.picked = true
		_visit = {}
	elif not _visit.is_empty():
		step = Places.step_to(_visit)
	else:
		step = Path.next() if Path.enabled() else {}
	errand = (Path.next() if Path.enabled() else {}) if step.get("kind", "") == "place" else step
	if _asked != String(step.get("id", "")):
		_asked = ""
	led = Path.newcomer() or step.get("picked", false) or _asked != ""
	_offers()
	var goal := goal_of(step)
	if String(step.get("id", "")) != before or not goal.is_equal_approx(_goal):
		_goal = goal
		_route()


## The player asks the way: this step is led like a newcomer's, once.
func lead() -> void:
	_visit = {}
	refresh()
	_asked = String(step.get("id", ""))
	led = _asked != ""
	porter.again()


## The star leads to a place or a person picked on the map, then goes back to the story.
func visit(p: Dictionary) -> void:
	_visit = p
	_met = false
	refresh()
	porter.again()


func visiting() -> bool:
	return not _visit.is_empty()


## The one picked is reached: a place at once, a person once the player walks on.
func _visited() -> void:
	if _visit.is_empty():
		return
	var gap := hub.player_plan().distance_to(_visit.goal)
	if gap < Tuning.f("guide.visit_near_m"):
		_met = true
	if _met and (not _visit.person or gap > Tuning.f("guide.visit_leave_m")):
		_visit = {}
		session.show_guidance()


## Who offers what: with the guide on, only the four teachers and the person the star is for have a prompt.
func _offers() -> void:
	var on := Path.enabled()
	var wanted := int(errand.get("station", -1))
	var visited := int(step.get("station", -1))
	for i in hub.study_spots.size():
		var spot := hub.study_spots[i]
		var own: bool = errand.get("kind", "") == "chapter" and i == wanted
		spot.enabled = not on or i < Path.TEACHERS or i == wanted or i == visited
		spot.who = Path.who_at(i)
		spot.verb = String(errand.title) if own else Path.CLASS_NAMES[i % Path.CLASS_NAMES.size()]
	var lio: bool = errand.get("kind", "") == "chapter" and wanted == Path.LIO
	hub.astronomy_spot.who = 'Lio'
	hub.astronomy_spot.verb = String(errand.title) if lio else "Ask about the storm"
	porter.show_for(on)
	for s: HubSpot in hub.spots:
		if s.has_meta("lab_door"):
			s.verb = "First lesson" if errand.get("kind", "") == "lesson" else "Enter the lab"
		elif s.has_meta("waystand"):
			s.verb = "Master trials" if errand.get("kind", "") == "master" else "Academy trials"


## The place in the world a step is about.
func goal_of(s: Dictionary) -> Vector3:
	var station := int(s.get("station", -1))
	match String(s.get("kind", "")):
		"class", "chapter":
			return hub.astronomy_spot.global_position if station == Path.LIO else hub.study_spots[station].global_position
		"place":
			if station != -1:
				return hub.astronomy_spot.global_position if station == Path.LIO else hub.study_spots[station].global_position
			var p: Vector2 = Places.find(String(s.place_id)).goal
			return HubKit.at(p.x, p.y, walk.height(p) + 1.2)
		"lesson":
			return _spot_with("lab_door")
		"trials", "master":
			return _spot_with("waystand")
		"rector":
			return _spot_with("rector")
	return Vector3.INF


func _spot_with(meta: String) -> Vector3:
	for s: HubSpot in hub.spots:
		if s.has_meta(meta):
			return s.global_position
	return Vector3.INF


func _route() -> void:
	way = PackedVector2Array()
	if _goal.is_finite():
		way = walk.route(hub.player_plan(), Vector2(_goal.x, -_goal.z))
	reach = Walk.length(way)
	along = 0.0
	_studs.clear()
	if way.size() < 2:
		return
	var gap := Tuning.f("guide.inlay_gap_m")
	for i in floori(reach / gap):
		var p := point_at(reach - gap * (i + 1))
		_studs.append(HubKit.at(p.x, p.y, floor_at(p)))


## The floor under a plan point: the real one, or the map's where nothing is hit.
func floor_at(p: Vector2) -> float:
	var h: float = walk.height(p)
	var top := HubKit.at(p.x, p.y, h + 1.2)
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(top, top + Vector3.DOWN * 2.0, VoxelPart.LAYER_WORLD))
	return h if hit.is_empty() else (hit.position as Vector3).y


func point_at(s: float) -> Vector2:
	for i in way.size() - 1:
		var leg := way[i].distance_to(way[i + 1])
		if s <= leg or i == way.size() - 2:
			return way[i].lerp(way[i + 1], clampf(s / maxf(leg, 0.001), 0.0, 1.0))
		s -= leg
	return way[-1] if not way.is_empty() else Vector2.ZERO


## How far along the way a point is, and how far off it: (arc, gap).
func measure(p: Vector2) -> Vector2:
	var best := Vector2(0.0, INF)
	var s := 0.0
	for i in way.size() - 1:
		var on := Geometry2D.get_closest_point_to_segment(p, way[i], way[i + 1])
		if on.distance_to(p) < best.y:
			best = Vector2(s + way[i].distance_to(on), on.distance_to(p))
		s += way[i].distance_to(way[i + 1])
	return best


## Where the star belongs: over the goal when nothing is in between, else over the next corner of the way.
func _star_goal() -> Vector3:
	var high := Tuning.f("guide.star_h_m")
	if not led:
		var door := _door_out()
		if door.is_finite():
			arrived = false
			return HubKit.at(door.x, door.y, walk.height(door) + Tuning.f("guide.star_door_h_m"))
		return _over_goal(high)
	var s := 0.0
	for i in range(1, way.size() - 1):
		s += way[i - 1].distance_to(way[i])
		var left := s - along
		# It leaves a corner only once the next one can be walked to in a straight line: chasing it never ends at a wall.
		if left > Tuning.f("guide.corner_m") or (left > PASSED_M and not walk.clear(hub.player_plan(), way[i + 1])):
			arrived = false
			return HubKit.at(way[i].x, way[i].y, walk.height(way[i]) + high)
	return _over_goal(high)


func _over_goal(high: float) -> Vector3:
	arrived = true
	var over := person()
	if not has_person():
		high = Tuning.f("guide.star_door_h_m")
	return Vector3(over.x, walk.height(Vector2(over.x, -over.z)) + high, over.z)


## From inside the court, the doorway to a goal that is well beyond it (INF: the goal itself is in view or near).
func _door_out() -> Vector2:
	var end := way[-1]
	if not COURT.has_point(hub.player_plan()) or COURT.grow(Tuning.f("guide.beyond_m")).has_point(end):
		return Vector2.INF
	for i in range(1, way.size()):
		if not COURT.has_point(way[i]):
			var inside := way[i - 1]
			var out := way[i]
			for k in 12:
				var mid := inside.lerp(out, 0.5)
				if COURT.has_point(mid):
					inside = mid
				else:
					out = mid
			return out
	return Vector2.INF


## Somebody waits there, not only a door or a board.
func has_person() -> bool:
	return String(step.get("kind", "")) in ["chapter", "class"] or int(step.get("station", -1)) != -1


## Where the one who matters stands (the goal itself for a door).
func person() -> Vector3:
	return _goal + PUPIL if has_person() and int(step.station) >= 0 else _goal


func _process(dt: float) -> void:
	_time += dt
	if session == null or not is_instance_valid(hub):
		return
	_poll -= dt
	if _poll <= 0.0:
		_poll = Tuning.f("guide.poll_s")
		if hub.wizard != null:
			_visited()
			refresh()
	var on := active() and way.size() >= 2
	if on:
		var here := hub.player_plan()
		var m := measure(here)
		if m.y > Tuning.f("guide.leave_way_m"):
			_route()
			m = measure(here)
		along = m.x
		var to := _star_goal()
		if star_at == Vector3.ZERO or _still or star_at.distance_to(to) > 60.0:
			star_at = to
		star_at = star_at.move_toward(to, Tuning.f("guide.star_fly_mps") * dt)
	_talk(dt)
	porter.tick(dt)
	if _star != null:
		_draw_world(on)


# ================================================================================================ who speaks

func say(who: String, line: String, at: Vector3) -> void:
	said = line
	said_by = who
	said_at = at
	_said_t = Tuning.f("guide.bubble_s")
	mumble(at)


## Nobody in the academy speaks a language: a short murmur, and the line in writing.
func mumble(at: Vector3) -> void:
	if not hub.visuals:
		return
	if _voice == null:
		_voice = AudioStreamPlayer3D.new()
		_voice.bus = 'SFX'
		_voice.max_distance = 16.0
		_voice.unit_size = 3.2
		_voice.volume_db = -5.0
		add_child(_voice)
	var files := SoundBank.files_of("voice.mumble", "scholar")
	if files.is_empty():
		return
	_voice.stream = SoundBank.stream(files[int(_time * 7.0) % files.size()])
	_voice.global_position = at
	_voice.play()


func hush() -> void:
	said = ""
	_said_t = 0.0


## The person the star is for calls when the player comes near.
func _talk(dt: float) -> void:
	_said_t = maxf(0.0, _said_t - dt)
	if _said_t <= 0.0 or not active():
		said = ""
	var life := hub.get_node_or_null("evening_classes")
	if life != null:
		life.set("someone_speaks", said != "")
	if not active() or not Path.enabled():
		return
	_call_t = maxf(0.0, _call_t - dt)
	var station := int(step.get("station", -1))
	if not step.get("kind", "") in ["chapter", "class"] or _call_t > 0.0:
		return
	if hub.player_pos().distance_to(_goal) > Tuning.f("guide.call_m"):
		return
	_call_t = Tuning.f("guide.call_gap_s")
	if life != null and station >= 0 and (led or _called != String(step.id)):
		life.call("beckon", station)
	if _called != String(step.id):
		_called = String(step.id)
		var line := Path.ask(step) if led else ""
		if line != "":
			say(String(step.who), Loc.t(line), person() + Vector3.UP * 1.95)
		elif led:
			mumble(_goal)


# ================================================================================================ what is drawn

func _gold(energy: float, alpha := 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(GOLD.r * energy, GOLD.g * energy, GOLD.b * energy, alpha)
	m.disable_receive_shadows = true
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _mesh(mesh: Mesh, mat: Material) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = mat
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(n)
	return n


func _batch(mesh: Mesh, mat: Material, xfs: Array[Transform3D]) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xfs.size()
	for i in xfs.size():
		mm.set_instance_transform(i, xfs[i])
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	n.material_override = mat
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	return n


func _build() -> void:
	var energy := Tuning.f("guide.star_energy")
	_star = Node3D.new()
	add_child(_star)
	var cube := BoxMesh.new()
	cube.size = Vector3.ONE * STAR_CUBE
	var rim: Array[Transform3D] = []
	var heart: Array[Transform3D] = []
	for y in STAR.size():
		for x in STAR[y].length():
			if STAR[y][x] == "#":
				var off := Vector2(x - 6, 6 - y)
				# Two cubes thick and pale toward the middle: a cut stone, not a flat sign.
				if off.length() < 2.3:
					for z: float in [-0.5, 0.5]:
						heart.append(Transform3D(Basis(), Vector3(off.x, off.y, z) * STAR_CUBE))
				else:
					rim.append(Transform3D(Basis(), Vector3(off.x, off.y, 0.0) * STAR_CUBE))
	_star.add_child(_batch(cube, _gold(energy), rim))
	var pale := _gold(energy)
	pale.albedo_color = PALE * energy
	_star.add_child(_batch(cube, pale, heart))
	_glow = OmniLight3D.new()
	_glow.light_color = GOLD
	_glow.light_energy = 1.1
	_glow.omni_range = 4.5
	_glow.shadow_enabled = false
	_star.add_child(_glow)
	var shaft := BoxMesh.new()
	shaft.size = Vector3(0.05, 1.0, 0.05)
	_beam = _mesh(shaft, _gold(0.8, 0.34))
	var band := TorusMesh.new()
	band.inner_radius = 0.86
	band.outer_radius = 0.93
	band.rings = 32
	band.ring_segments = 4
	_ring = _mesh(band, _gold(0.9))
	_ring.scale.y = 0.25
	var tile := BoxMesh.new()
	tile.size = Vector3.ONE
	var count := ceili((Tuning.f("guide.inlay_to_m") - Tuning.f("guide.inlay_from_m")) / Tuning.f("guide.inlay_gap_m")) + 2
	var none: Array[Transform3D] = []
	none.resize(count)
	none.fill(Transform3D(Basis().scaled(Vector3.ZERO), Vector3.ZERO))
	_inlays = _batch(tile, _gold(1.05), none)
	_inlays.custom_aabb = AABB(Vector3(-60, -2, -100), Vector3(120, 10, 150))
	add_child(_inlays)


func _draw_world(on: bool) -> void:
	_star.visible = on
	_ring.visible = on and led and arrived
	_beam.visible = on and led and not (arrived and has_person())
	_inlays.visible = on and led
	_glow.visible = led
	if not on:
		return
	var cam := get_viewport().get_camera_3d()
	var far := cam.global_position.distance_to(star_at) if cam != null else 1.0
	var grow := clampf(far / Tuning.f("guide.star_far_m"), 1.0, Tuning.f("guide.star_grow_max")) * (1.0 if led else Tuning.f("guide.quiet_k"))
	var bob := 0.0 if _still else 0.07 * sin(_time * 2.1)
	_star.position = star_at + Vector3.UP * (bob + 0.38 * maxf(grow - 1.0, 0.0))
	_star.scale = Vector3.ONE * grow
	# It faces the player and sways, so it is always a star and never its edge.
	var facing := 0.0 if cam == null else atan2(cam.global_position.x - star_at.x, cam.global_position.z - star_at.z)
	_star.rotation.y = facing + (0.0 if _still else 0.5 * sin(_time * TAU / Tuning.f("guide.star_spin_s")))
	var foot: float = walk.height(Vector2(star_at.x, -star_at.z))
	var tall: float = maxf(0.2, _star.position.y - 0.4 * grow - foot)
	_beam.position = Vector3(star_at.x, foot + tall * 0.5, star_at.z)
	_beam.scale = Vector3(grow, tall, grow)
	_ring.position = Vector3(star_at.x, foot + 0.03, star_at.z)
	if not led:
		return
	# The inlays belong to the paving: they are lit from the goal's side, so walking never moves one.
	var gap := Tuning.f("guide.inlay_gap_m")
	var from := along + Tuning.f("guide.inlay_from_m")
	var to := along + Tuning.f("guide.inlay_to_m")
	var half := Tuning.f("guide.inlay_m")
	var mm := _inlays.multimesh
	var n := 0
	for i in _studs.size():
		var s := reach - gap * (i + 1)
		if s < from or s > to or n >= mm.instance_count or reach - s < 0.9:
			continue
		var fade := smoothstep(from, from + 0.9, s) * (1.0 - smoothstep(to - 4.0, to, s))
		var beat := 1.0 if _still else 0.82 + 0.18 * sin(_time * 3.2 - s * 0.9)
		var size := half * fade * beat * sqrt(2.0)
		mm.set_instance_transform(n, Transform3D(Basis(Vector3.UP, PI * 0.25).scaled_local(Vector3(size, 0.02, size)), _studs[i] + Vector3.UP * 0.012))
		n += 1
	mm.visible_instance_count = n
