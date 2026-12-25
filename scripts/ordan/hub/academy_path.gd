extends RefCounted
## The one next thing to do in the academy, read from the saves the lessons, the story, the seals and the trials already
## keep (docs/tech/academy_guidance.md). Nothing here is a lock: it only says what the compass points to.
const Lesson := preload("res://scripts/ordan/hub/lesson_panel.gd")
const Course := preload("res://scripts/ordan/hub/academy_course.gd")
const Exam := preload("res://scripts/ordan/hub/exam_board.gd")

const LIO := -2                    # the stargazer's station number in AcademySession.open_class
## Who asks for each chapter: a table of pupils (academy_life.class_spots), or Lio.
const GIVERS := [0, 2, LIO, 14, 3, 4, 13, 6]
## What they say (one line each).
const ASKS := ["I lost a page. Will you help me find it?", "The greenhouse canal ran dry. Can you wake it?",
	"The storm swallowed my stars. Can you calm it?", "A letter fell out of the atlas. Can you lift it?",
	"Ink is rising in the vault. Come quickly!", "The moths are trapped in their hall. Set them free!",
	"My reflection cast a spell at me. Will you look?", "Someone is still teaching in the empty lecture hall."]
## A class is called by what happened at its table, never by a school: the chapters that begin at the same tables use every
## school, and a player who was told "Fire class" and then had to cast water thought he had read it wrong (Guy, 25 December).
const CLASS_NAMES := ["The spilled ink", "The giant drop", "The burning sleeve", "The stuck paper box"]
## The four teachers in the court, by school: the only tables that offer a class of their own while the guide is on.
const TEACHERS := 4
const STORY := ["lesson", "chapter", "rector"]      # the kinds of step that make the one line of the story
const PLACES := {14: "The Library", 13: "The Wand House", 6: "The Great Hall"}


static func enabled() -> bool:
	var prefs: Variant = Save.get_value("settings", {})
	return not (prefs is Dictionary and prefs.get("guidance") is bool and not prefs.guidance)


static func set_enabled(on: bool) -> void:
	var saved: Variant = Save.get_value("settings", {})
	var prefs: Dictionary = saved.duplicate() if saved is Dictionary else {}
	prefs.guidance = on
	Save.set_value("settings", prefs)


## A new player is led by the hand (the porter, the lines) until the first chapter is read. After that the academy
## only marks who is next, unless the player asks.
static func newcomer() -> bool:
	if Course.bookmark(0) == Course.pages(0) or Exam.graduated():
		return false
	for i in range(1, Course.BOOK.size()):
		if Course.bookmark(i) > 0:
			return false
	return true


static func who_at(station: int) -> String:
	if station == LIO:
		return 'Lio'
	return String(Lesson.PUPILS[station]).capitalize() if station >= 0 and station < Lesson.PUPILS.size() else ""


static func place_of(station: int) -> String:
	return String(PLACES.get(station, "Courtyard"))


static func class_step(subject: int, station := -1) -> Dictionary:
	var at := subject if station < 0 else station
	return {"id": "class_%d" % subject, "kind": "class", "title": CLASS_NAMES[subject], "who": who_at(at), "place": place_of(at),
		"station": at, "chapter": -1, "subject": subject, "done": bool(Lesson.saved_seals() & (1 << subject)), "open": true}


## Every step in order, one line from the first lesson to the diploma: what to do next is never a choice. The teachers' classes
## are beside the way (at their tables and in the journal), not on it (Guy, 25 December: "two or three options opened and I do not know
## what they are"). "done" is finished, "open" is fit to be offered now or later.
static func steps() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var begun := Course.story_completed() > 0 or Course.checkpoint() > 0
	out.append({"id": "lesson", "kind": "lesson", "title": "First lesson", "who": "", "place": "The Lab Tower", "station": -1,
		"chapter": -1, "subject": -1, "done": bool(Save.get_value("first_lesson_done", false)), "open": not begun})
	for i in Course.BOOK.size():
		var station := int(GIVERS[i])
		out.append({"id": "chapter_%d" % i, "kind": "chapter", "title": Course.TITLES[i], "who": who_at(station),
			"place": place_of(station), "station": station, "chapter": i, "subject": -1,
			"done": Course.bookmark(i) == Course.pages(i), "open": true})
	out.append({"id": "rector", "kind": "rector", "title": "Academy seal", "who": "Academy Rector", "place": "The Great Hall",
		"station": -1, "chapter": -1, "subject": -1, "done": Exam.graduated(), "open": true})
	for row: Array in [["trials", "Creature trials", Course.KEY], ["master", "Master trials", Course.MASTER]]:
		out.append({"id": row[0], "kind": row[0], "title": row[1], "who": "", "place": "Courtyard", "station": -1, "chapter": -1,
			"subject": -1, "done": Course.checkpoint(row[2]) >= Course.route().size(), "open": true})
	return out


## What is left, the next one first.
static func ahead() -> Array[Dictionary]:
	return steps().filter(func(s: Dictionary) -> bool: return s.open and not s.done)


static func finished() -> Array[Dictionary]:
	return steps().filter(func(s: Dictionary) -> bool: return s.done)


## The one next step, or {} when the academy has nothing more to ask.
static func next() -> Dictionary:
	var left := ahead()
	return {} if left.is_empty() else left[0]


static func find(id: String) -> Dictionary:
	for s in steps():
		if s.id == id:
			return s
	return {}


## The giver's line for a step (a catalog key), "" when nobody asks.
static func ask(step: Dictionary) -> String:
	return ASKS[int(step.chapter)] if step.get("kind", "") == "chapter" else ""
