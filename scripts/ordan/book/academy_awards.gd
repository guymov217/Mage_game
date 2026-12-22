extends RefCounted
## A read-only view of existing Ordan records. No unlock state, achievements
## file, account, network requests or grants. Old profiles work immediately.
const Book := preload("res://scripts/ordan/book/grimoire.gd")
const Casts := preload("res://scripts/ordan/book/cast_record.gd")
const Scrolls := preload("res://scripts/ordan/book/ink_scrolls.gd")
const Course := preload("res://scripts/ordan/hub/academy_course.gd")
const Students := preload("res://scripts/ordan/hub/lesson_panel.gd")
const Exam := preload("res://scripts/ordan/hub/exam_board.gd")

const TITLES := ["First lesson","Four seals","Field notes","Paired spells",
	"Ink scrolls","Bestiary","Chapters","Academy seal"]
const TASKS := ["Finish the first lesson in the lab.",
	"Earn the Fire, Earth, Water and Air seals.",
	"Discover five different spells.",
	"Discover a spell with two different schools.",
	"Decipher every ink scroll in the spellbook.",
	"Collect every creature entry in the bestiary.",
	"Complete all eight story chapters.",
	"Finish the story and defeat the Rector in the Academy trials."]


static func _positive(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value)) \
		and value>=1 and value<=2147483647 and value==int(value)


static func _discoveries() -> Vector2i:
	# The reader normalizes old or incomplete rows for display. For a medal,
	# require the original resolution evidence before any such defaults.
	var seen := {}
	var found := Vector2i.ZERO
	for raw: Variant in Book._saved():
		if not raw is Dictionary or not raw.get("state") is String or raw.state not in Book.STATES:
			continue
		var key := Book._key(raw)
		if key.is_empty() or not raw.get("key") is String or raw.key!=key or seen.has(key):
			continue
		seen[key] = true
		if raw.state!="known" or not _positive(raw.get("hits")) or not _positive(raw.get("attempts")):
			continue
		if raw.hits>raw.attempts or not raw.get("surface") is String or raw.surface not in Casts.SURFACES:
			continue
		found.x += 1
		var payload: String = raw.get("payload","")
		if not payload.is_empty() and payload!=raw.subject:
			found.y = 1
		if found.x>=5 and found.y>0:
			break
	return found


static func _entries(encounters: Array) -> int:
	var book: Variant = Save.get_value("ordan_bestiary",{})
	if not book is Dictionary:
		return 0
	var count := 0
	for creature: Dictionary in encounters:
		var row: Variant = book.get(creature.id)
		if not row is Dictionary or not is_same(row.get("core"),creature.boss):
			continue
		if _positive(row.get("chapter")) and row.chapter==creature.stats.chapter.value:
			count += 1
	return count


static func snapshot() -> Array[Dictionary]:
	return _read(not OS.get_cmdline_user_args().has("--probe"))


static func _read(use_profile: bool) -> Array[Dictionary]:
	var catalogue := CreatureDirector.encounters()
	var targets := [1,Students.SUBJECTS.size(),5,1,Scrolls.CLUES.size(),catalogue.size(),Course.BOOK.size(),1]
	var values := [0,0,0,0,0,0,0,0]
	if use_profile:
		values[0] = int(is_same(Save.get_value("first_lesson_done"),true))
		var seals := Students.saved_seals()
		for i in Students.SUBJECTS.size():
			if (seals & (1<<i))!=0:
				values[1] += 1
		var studied := _discoveries()
		values[2] = studied.x
		values[3] = studied.y
		values[4] = Scrolls.record().size()
		values[5] = _entries(catalogue)
		for chapter in Course.BOOK.size():
			if Course.bookmark(chapter)==Course.pages(chapter):
				values[6] += 1
		values[7] = int(Exam.graduated())
	var out: Array[Dictionary] = []
	for i in TITLES.size():
		var count := mini(values[i],targets[i])
		out.append({"title":Loc.t(TITLES[i]),"task":Loc.t(TASKS[i]),"count":count,
			"total":targets[i],"earned":targets[i]>0 and count==targets[i]})
	return out
