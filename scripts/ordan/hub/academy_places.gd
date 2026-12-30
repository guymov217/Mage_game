extends RefCounted
## The landmarks and the people on the academy map (docs/tech/academy_guidance.md): where each is, what is done there and
## how it stands for this player. Every position comes from the academy's own constants, and test_academy_map fails when
## something the player can use lies in no place of this list.
const Path := preload("res://scripts/ordan/hub/academy_path.gd")
const Tower := preload("res://scripts/ordan/hub/tower_lesson.gd")
const Stage := preload("res://scripts/ordan/hub/memory_stage.gd")
const Life := Path.Lesson.Life
const Exam := Path.Exam

enum State { LATER, DONE, OPEN, GOAL }
const TOWER_R := 4.83               # an octagon tower's inner radius (m), as academy_hub._towers builds it
const HALL_FROM_TOWERS := Vector2(0.0, 41.5)


## Every place: {id, kind, name, line, goal (plan, where the compass leads), area (plan Rect2: what belongs to it)}.
static func places() -> Array[Dictionary]:
	var out: Array[Dictionary] = [
		_place("court", "class", "Courtyard", "Join a class, start the creature trials or ask Bram the way.", Vector2(-3.6, 4.4),
			AcademyHub.COURT.grow(0.4)),
		_place("hall", "story", "The Great Hall", "Train against the academy. The Rector waits here when the story is read.",
			AcademyHub.HALL_DOOR + Vector2(0, 4), Rect2(-15, 19, 30, 39.5)),
		_place("duel", "duel", "Duel", "Step onto the circle to join the queue.", Vector2(0, 42.4), Rect2(-7.5, 41, 15, 9)),
		_place("library", "book", "The Library", "Open the book at the lectern. Meet Nera at the door behind it.",
			AcademyHub.LIBRARY_DOOR - Vector2(2.6, 0), Rect2(-45, -2, 32.6, 26)),
		_place("lab", "practice", "The Lab Tower", "Practice spells and compare their order at the tower door.",
			AcademyHub.LAB_DOOR + Vector2(1.6, 0), Rect2(12.4, 3, 20, 14)),
		_place("robing", "gear", "The Robing Room", "Change your robe, your hat and your face. It costs nothing.",
			AcademyHub.ROBING_DAIS - Vector2(1.3, 0), Rect2(12.4, -2.4, 7.2, 5)),
		_place("wand", "gear", "The Wand House", "Build your wand at the counter.", AcademyHub.WAND_DOOR + Vector2(0, 1.5),
			Rect2(13.5, -18.5, 18, 15.5)),
		_place("yard", "practice", "The Practice Yard", "Cast freely. What breaks, the academy repairs.",
			AcademyHub.YARD_GATE - Vector2(2.4, 1.2), AcademyHub.YARD.grow_individual(1, 1, 3, 1)),   # with the path before its gate
		_place("stage", "story", "The Student Stage", "Stand on the star to watch us.", Vector2(Stage.STAR.x, -Stage.STAR.z),
			Rect2(-14, 61, 28, 11)),
	]
	for spec: Array in AcademyHub.TOWERS:
		var c: Vector2 = spec[1]
		var way := (HALL_FROM_TOWERS - c).normalized()
		out.append(_place("tower_" + String(spec[0]), "practice", String(spec[2]), "Practice this tower's glyphs at its door.",
			c + way * (TOWER_R + 1.8), Rect2(c - Vector2.ONE * 7.0, Vector2.ONE * 14.0)))
	return out


static func _place(id: String, kind: String, title: String, line: String, goal: Vector2, area: Rect2) -> Dictionary:
	return {"id": id, "kind": kind, "name": title, "line": line, "goal": goal, "area": area, "station": -1, "person": false,
		"state": State.OPEN}


static func find(id: String) -> Dictionary:
	for p in places():
		if p.id == id:
			return p
	return {}


## Everything on the map for this save: the places, then the people who teach or ask. `step` is what the compass is for.
static func all(step: Dictionary) -> Array[Dictionary]:
	var out := places()
	var goal := ""
	match String(step.get("kind", "")):
		"lesson": goal = "lab"
		"rector": goal = "hall"
		"trials", "master": goal = "court"
		"place": goal = String(step.place_id)
	for p in out:
		p.state = State.GOAL if p.id == goal else (State.DONE if _done(p.id) else State.OPEN)
	var stations := range(Path.TEACHERS)
	for station: int in Path.GIVERS:
		if not station in stations:
			stations.append(station)
	for station: int in stations:
		out.append(person(station, step))
	return out


static func _done(id: String) -> bool:
	if id == "lab":
		return bool(Save.get_value("first_lesson_done", false))
	if id == "hall":
		return Exam.graduated()
	if id.begins_with("tower_"):
		var stamps := Tower.record()
		return Tower.WINGS[id.trim_prefix("tower_")].all(func(school: String) -> bool: return stamps.has(school))
	return false


## A teacher or a giver: the chapter they ask for now, else their class, else what is behind or ahead of the player.
static func person(station: int, step: Dictionary) -> Dictionary:
	var at := Life.STARGAZER if station == Path.LIO else (Life.class_spots()[station] as Vector3)
	var chapter := Path.GIVERS.find(station)
	var read: bool = chapter >= 0 and Path.Course.bookmark(chapter) == Path.Course.pages(chapter)
	var teaches := station >= 0 and station < Path.TEACHERS
	var sealed := teaches and bool(Path.Lesson.saved_seals() & (1 << station))
	var errand := Path.next()
	var out := _place("person_%d" % station, "story", Path.who_at(station), "", Vector2(at.x, -at.z), Rect2(at.x - 1, -at.z - 1, 2, 2))
	out.person = true
	out.station = station
	var wanted: bool = errand.get("station", -1) == station and errand.get("kind", "") in ["chapter", "class"]
	if wanted:
		out.line = String(errand.title)
		out.kind = "class" if errand.kind == "class" else "story"
	elif teaches and not sealed:
		out.kind = "class"
		out.line = String(Path.CLASS_NAMES[station])
	elif chapter >= 0:
		out.line = String(Path.Course.TITLES[chapter])
		out.state = State.DONE if read else State.LATER
	else:
		out.kind = "class"
		out.line = String(Path.CLASS_NAMES[station])
		out.state = State.DONE
	if (step.get("kind", "") in ["chapter", "class"] and int(step.station) == station) or step.get("place_id", "") == out.id:
		out.state = State.GOAL
	return out


## A step for the compass that leads to any of these.
static func step_to(p: Dictionary) -> Dictionary:
	return {"id": "place_" + String(p.id), "kind": "place", "place_id": p.id, "title": p.line if p.person else p.name,
		"who": p.name if p.person else "", "place": Path.place_of(int(p.station)) if p.person else "", "station": p.station,
		"chapter": -1, "subject": -1, "done": false, "open": true, "picked": true}
