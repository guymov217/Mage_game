extends RefCounted
## Marginalia on the missing page, offered one at a time. No chapter, scroll,
## combat entry, loadout or reward is ever changed by drawing in the margin.
const KEY := "academy_story_glyphs_v1"
const CHAPTERS := [
	["fire", "water", "earth", "air"],
	["telekinesis", "nature", "life", "alchemy"],
	["ice", "lightning", "gravity", "space"],
	["levitation", "blades", "size", "metal"],
	["blood", "necromancy", "shadow"],
	["light", "illusion", "beasts"],
	["psychic", "time", "animation"],
	["sound", "arcane", "chaos"]
]

# The speaker is the page itself. Its memories still make sense if a reader
# returns to an earlier margin after finishing the story.
const LINES := {
	"fire": "Nera left me by a cold lamp. A dry wick remembers fire.",
	"water": "See my scorched corner? A splash of water saved the rest of me.",
	"earth": "The flock pecked through my cover. A stone would hit much harder.",
	"air": "One gust scattered my paper birds. One still flies backwards.",
	"telekinesis": "A root caught Liri’s boot. I pushed it away without touching it.",
	"nature": "A vine stopped our fastest runner. He came back on tiptoe.",
	"life": "Liri drew a heart. The colour came back to her cheeks.",
	"alchemy": "See that patch of frost? It used to be a drop of canal water.",
	"ice": "Lio keeps a piece of winter. Even a storm loses charge to ice.",
	"lightning": "The rod crackled, but the dial slept. A spark needs a path.",
	"gravity": "One tug from below and even my highest star fell to earth.",
	"space": "Lio fired into one doorway. The other spat out his shot.",
	"levitation": "A stone letter fell out of the atlas. I made it float like a feather.",
	"blades": "Those ribbons tie themselves. My blade likes a loose end.",
	"size": "The same spell barely lifted Teo, but his little finger shot up.",
	"metal": "Every loose nail in the atlas flew towards the same iron clasp.",
	"blood": "The less ink in my veins, the harder I can pull. It costs a drop.",
	"necromancy": "I heard a bird rattling in the dark. Its bones remembered how to stand.",
	"shadow": "A lamp went dark under my crescent. The moth found another.",
	"light": "Something swallowed the last lantern. One bright stroke broke the dark.",
	"illusion": "Arden slipped away. His double was still standing by the lamp.",
	"beasts": "A spark bounced off the silk. A beast carried its warmth through.",
	"psychic": "My reflection raised a wand. I could see where it was aiming.",
	"time": "The pendulum swung back. The bells sang their song in reverse.",
	"animation": "Even the broken bits of the mirror moved when I called them.",
	"sound": "Wynn swears the organ is asleep. A ripple of sound wakes the bellows.",
	"arcane": "The teacher sent the chalk flying with a loop that never ends.",
	"chaos": "The same three loops gave me frost, then wind. The teacher blamed me."
}


static func line(school: String) -> String:
	return Loc.t(LINES[school]) if LINES.has(school) else ""


static func _notes() -> Dictionary:
	var written: Variant = Save.get_value(KEY, {})
	var out := {}
	if written is Dictionary:
		for school: String in LINES:
			if is_same(written.get(school), true):
				out[school] = true
	return out


## Only call after the pen has accepted the intended school. Keep prior
## evidence at its source instead of copying a whole profile into this slot.
static func note(school: String) -> void:
	if not LINES.has(school):
		return
	var marks := _notes()
	if not marks.has(school):
		marks[school] = true
		Save.set_value(KEY, marks, true)


# TrialGuide records page openings, hints and clean casts in the same place.
# A numeric one survives the JSON round trip as a float on some platforms.
static func _casts(found: Dictionary) -> void:
	var logbook: Variant = Save.get_value("trial_read_v1", {})
	if not logbook is Dictionary:
		return
	for key: Variant in logbook:
		if not key is String or not key.begins_with("cast "):
			continue
		var mark: Variant = logbook[key]
		if not (mark is int or mark is float) or mark != 1:
			continue
		var fields: PackedStringArray = key.trim_prefix("cast ").split("/")
		if fields.size() != 2 or fields[1] not in Grammar.FORMS:
			continue
		var pair := fields[0].split(">")
		if pair.size() != 2 or not LINES.has(pair[0]) or (pair[1] != "" and not LINES.has(pair[1])):
			continue
		found[pair[0]] = true
		if pair[1] != "":
			found[pair[1]] = true


# Only inspect the stored drawing if the row could still add a new school.
# A late-game book can contain thousands of traces. Reuse the book's own
# key and trace readers without rebuilding every page, alias and label.
static func _personal_hits(found: Dictionary) -> void:
	var book = load("res://scripts/ordan/book/grimoire.gd")
	for row: Variant in book._saved():
		if found.size() == LINES.size():
			break
		if not row is Dictionary or not is_same(row.get("state"), "known"):
			continue
		var subject: Variant = row.get("subject")
		var payload: Variant = row.get("payload", "")
		if not subject is String or not payload is String or (found.has(subject) and (payload == "" or found.has(payload))):
			continue
		var key: String = book._key(row)
		if key.is_empty() or not is_same(row.get("key"), key) or book._count(row.get("hits")) == 0:
			continue
		# A shared hit without a personal stroke cannot teach both halves.
		if not row.get("surface") is String or row.surface.strip_edges().is_empty():
			continue
		var trace: Array = book._pairs(row.get("trace"))
		if trace.size() < 3 or trace.all(func(point): return point == trace[0]):
			continue
		if LINES.has(subject):
			found[subject] = true
		if LINES.has(payload):
			found[payload] = true


## Take a fresh snapshot on opening or finishing a page, never every frame.
## Resolve UI scripts lazily to keep the course and CreatureDirector out of
## the preload chain when the trial ending and AcademySession load this file.
static func known() -> Dictionary:
	var found := _notes()
	var lessons = load("res://scripts/ordan/hub/lesson_panel.gd")
	var seals: int = lessons.saved_seals()
	for i in lessons.SUBJECTS.size():
		if seals & (1 << i):
			found[lessons.SUBJECTS[i]] = true
	var tower = load("res://scripts/ordan/hub/tower_lesson.gd")
	var scrolls = load("res://scripts/ordan/book/ink_scrolls.gd")
	found.merge(tower.record())
	found.merge(scrolls.record())
	# RivalInk calls learn only for a personal, clean, paid return drawing.
	# Watching an opponent alone never creates the record.
	for school: String in LINES:
		if scrolls.copied(school):
			found[school] = true
	_casts(found)
	_personal_hits(found)
	return found


static func learned_in(chapter: int) -> int:
	if chapter < 0 or chapter >= CHAPTERS.size():
		return 0
	var found := known()
	var count := 0
	for school: String in CHAPTERS[chapter]:
		if found.has(school):
			count += 1
	return count


static func next_school(chapter: int) -> String:
	if chapter < 0 or chapter >= CHAPTERS.size():
		return ""
	var course = load("res://scripts/ordan/hub/academy_course.gd")
	var found := known()
	# The page turns even if the student never takes the optional lesson.
	# Prefer this chapter, then missed earlier ones. A finished course
	# resumes at zero, so also check later chapters already visited.
	var order := range(chapter, -1, -1)
	for i in range(chapter + 1, CHAPTERS.size()):
		if course.bookmark(i) > 0:
			order.append(i)
	for i: int in order:
		var row: Array = CHAPTERS[i]
		var page: int = course.bookmark(i)
		var start := page if i == chapter and page < course.pages(i) else 0
		for j in row.size():
			var school: String = row[(start + j) % row.size()]
			if not found.has(school):
				return school
	return ""
