extends Node3D
## Knows the next step in the world (docs/tech/academy_guidance.md): who or which door matters, the way there, the porter who
## sends you, and the person who calls you over. It lives in the hub and reads AcademySession; the compass on the screen is
## class_guide.gd's and the mark over the one who matters is hub_signs.gd's: nothing is hung or laid in the world itself (Guy, 25
## December: a compass that points to the next task, not a star to run after).
## The story is always led, up to the diploma. After it there is no compass, until the player asks for one. The porter
## speaks to a new player, or to one who asked; to anyone else he only nods.
const Path := preload("res://scripts/ordan/hub/academy_path.gd")
const Walk := preload("res://scripts/ordan/hub/hub_walk.gd")
const Places := preload("res://scripts/ordan/hub/academy_places.gd")
const Porter := preload("res://scripts/ordan/hub/academy_porter.gd")
const PASSED_M := 0.3
const PUPIL := Vector3(0.89, 0, 0) # the one of a table's two who asks (academy_life.gd seats them this far apart)

var session: Node
var hub: AcademyHub
var walk: RefCounted
var step := {}                    # what the compass points to now (academy_path.gd), {} for nothing
var errand := {}                  # the step the story asks for, also while the compass leads to a place picked on the map
var led := true                   # there is a task: the story, or what the player asked for; else no compass
var voiced := true                # the porter says it as well (a new player, or one who asked)
var way := PackedVector2Array()   # the way there, plan points
var reach := 0.0                  # its length (m)
var along := 0.0                  # how far down it the player is
var toward := Vector3.ZERO        # what the compass points at: the goal, or the next corner on the way to it
var arrived := false              # it is the goal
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
	voiced = Path.newcomer() or step.get("picked", false) or _asked != ""
	led = voiced or String(step.get("kind", "")) in Path.STORY or (_visit != {} and step.get("kind", "") == "place")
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
	voiced = _asked != ""
	led = led or voiced
	porter.again()


## The compass leads to a place or a person picked on the map, then goes back to the story.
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


## Who offers what: with the guide on, only the person the compass leads to has a prompt, and the four teachers once the first
## chapter is read. A newcomer finds one thing to do.
func _offers() -> void:
	var on := Path.enabled()
	var wanted := int(errand.get("station", -1))
	var visited := int(step.get("station", -1))
	for i in hub.study_spots.size():
		var spot := hub.study_spots[i]
		spot.head = PUPIL
		var own: bool = errand.get("kind", "") == "chapter" and i == wanted
		spot.enabled = not on or i == wanted or i == visited or (i < Path.TEACHERS and not Path.newcomer())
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


## Where to go from here: straight to the goal when nothing is in between, else to the next corner of the way.
func _ahead() -> Vector3:
	var s := 0.0
	for i in range(1, way.size() - 1):
		s += way[i - 1].distance_to(way[i])
		var to_go := s - along
		# It leaves a corner only once the next one can be walked to in a straight line: following it never ends at a wall.
		if to_go > Tuning.f("guide.corner_m") or (to_go > PASSED_M and not walk.clear(hub.player_plan(), way[i + 1])):
			arrived = false
			return HubKit.at(way[i].x, way[i].y, walk.height(way[i]))
	arrived = true
	var there := person()
	return Vector3(there.x, walk.height(Vector2(there.x, -there.z)), there.z)


## What is left of the way (m).
func left() -> float:
	return maxf(0.0, reach - along)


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
		var to := _ahead()
		if toward == Vector3.ZERO or _still or toward.distance_to(to) > 60.0:
			toward = to
		toward = toward.move_toward(to, Tuning.f("guide.turn_mps") * dt)
	_talk(dt)
	porter.tick(dt)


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


## The person the compass leads to calls when the player comes near.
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
