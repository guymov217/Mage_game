extends Node
## Campaign route through the real bestiary encounters. A loss or an exit
## never advances the student's record. Free bestiary practice is separate.
# Bookmarks are offsets within a chapter. Extending the story must not
# invalidate a completed chapter or award battles on a direct visit.
const BOOK := ["academy_page_v1","academy_seed_v1","academy_storm_v1","academy_atlas_v1","academy_ink_v1","academy_moth_v1","academy_mirror_v1","academy_lecture_v1"]
const PATHS := ["story","garden","sky","atlas","ink","moth","mirror","lecture"]
const TITLES := ["The missing page","The dry canal","The observatory","The living atlas","The ink vault","The Moth Hall","The Mirror Hall","The Lecture Hall"]
const ROOMS := [0,0,1,2,3,3,4,5,5,6,6,7,7,8,8,9,10,10,11,11,12,13,13,14,14,15,15,16,16,17,18,18,19,19]
const TASKS := ["scribe","","","","canal","","","frost","","prism","","lift","","seal","","","bones","","sluice","","","eyes","","loom","","pulse","","chimes","","","pipes","","quill",""]
const BREAK := 4
const STARTS := [0,BREAK,7,11,16,21,25,30]
const MASTER := "academy_master_v1"
var expert := false
var mode := ""
var beat := 0
const KEY := "academy_trials_v1"
const Parts := preload("res://scripts/duel/wand_parts.gd")
signal returned
signal rector_requested
signal chapter_duel_requested
signal story_glyph_requested(chapter: int)
signal casual_hall_requested
var index := 0
var trial: CreatureDirector
var _changing := false
var _end := 0
var headless := true


static func route() -> Array:
	var list := []
	for row: Dictionary in CreatureDirector.encounters():
		list.append(String(row.id))
		if row.id == "foldling_crane":
			list.append("ink_and_paper")
	return list


static func checkpoint(slot := KEY) -> int:
	var value: Variant = Save.get_value(slot, "")
	if value is String and value == "completed":
		return route().size()
	return maxi(0,route().find(value)) if value is String else 0


## Each row is a half-open interval in the existing saved route. The mixed
## encounter belongs to the same chapter as the solo paper lesson.
static func chapters() -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	var n := 0
	for row: Dictionary in CreatureDirector.encounters():
		var chapter := int(row.stats.chapter.value)
		if chapter > result.size():
			result.append(Vector2i(n, n))
		n += 2 if row.id == "foldling_crane" else 1
		result[-1].y = n
	return result


static func pages(chapter: int) -> int:
	var end: int = STARTS[chapter+1] if chapter+1<STARTS.size() else ROOMS.size()
	return end-STARTS[chapter]


static func story_completed() -> int:
	var count := 0
	for chapter in BOOK.size():
		count += bookmark(chapter)
	return count


static func resume_chapter() -> int:
	for i in BOOK.size():
		if bookmark(i)<pages(i):
			return i
	return 0


static func bookmark(chapter: int) -> int:
	if chapter<0 or chapter>=BOOK.size():
		return 0
	var value: Variant = Save.get_value(BOOK[chapter],0)
	var limit := pages(chapter)
	if (value is int or value is float) and value >= 0 and value <= limit and value == int(value):
		return int(value)
	return 0


static func hub_stage() -> int:
	if bookmark(7) > 0 or bookmark(6) > 0 or bookmark(5) > 0 or bookmark(4) > 0 or bookmark(3) > 0 or bookmark(2) == pages(2) or checkpoint() >= 7:
		return 3
	if bookmark(1) == pages(1) or checkpoint() >= 5:
		return 2
	return int(bookmark(0) == BREAK or checkpoint() >= 3)


func start(silent: bool, restart := false, review := -1, path := "") -> void:
	prepare(silent,restart,review,path)
	open_prepared()


## Resolve the bookmark once, before we paint the destination or build the room.
func prepare(silent: bool, restart := false, review := -1, path := "") -> void:
	headless = silent
	expert = path == "expert"
	mode = "" if expert else path
	if mode == "visitors":
		index = 3
		beat = 0
		_end = 1
		return
	if mode in PATHS:
		var chapter := resume_chapter() if mode=="story" else PATHS.find(mode)
		var mark := bookmark(chapter)
		beat = STARTS[chapter]+(0 if mark==pages(chapter) else mark)
		# F5 resumes the unfinished pages, which can end before the lecture
		# after a direct visit. A full replay still runs through every page.
		_end = ROOMS.size()
		if mode == "story" and mark < pages(chapter):
			var last := BOOK.size()-1
			while last > chapter and bookmark(last) == pages(last):
				last -= 1
			_end = STARTS[last]+pages(last)
		return
	index = checkpoint(MASTER if expert else KEY)
	_end = route().size()
	var groups := chapters()
	# Replaying a completed chapter stays inside it. Current and locked
	# chapters always resume the real checkpoint, even for a stale UI event.
	if review >= 0 and review < groups.size() and groups[review].y <= index:
		index = groups[review].x
		_end = groups[review].y
	elif restart or index >= _end:
		index = 0


func destination() -> String:
	var story := mode in PATHS
	if story:
		match TASKS[beat]:
			"scribe": return "lamp"
			"canal": return "seed"
			"frost": return "dial"
			"prism": return "jar"
			"lift","seal","bones","sluice","eyes","loom","pulse","chimes","pipes","quill": return TASKS[beat]
	var next: int = ROOMS[beat] if story else index
	match next:
		0,1,2: return "library"
		3,4: return "greenhouse"
		5: return "observatory"
		6: return "storm"
		7: return "snake"
		8: return "orbit"
		9: return "atlas"
		10: return "leech"
		11: return "eater"
		12: return "whale"
		13: return "moth"
		14: return "mother"
		15: return "echo"
		16: return "toad"
		17: return "double"
		18: return "bell"
		19: return "lecturer"
	return "trials"


func open_prepared() -> void:
	var task := "expert" if expert else ""
	if mode == "visitors":
		task = mode
	elif mode != "":
		index = ROOMS[beat]
		task = TASKS[beat]
	var step := String(route()[index])
	var mixed := step=="ink_and_paper"
	trial = CreatureDirector.open(self,CreatureDirector.index_of("foldling_crane" if mixed else step),headless,mixed,AcademySession.saved_look(),task)
	trial.caster.draw_then_aim = true
	trial.caster.ctx.wand_code = Parts.saved(Save)
	trial.wizard.show_wand_build(trial.caster.ctx.wand_code)
	var page := index+1
	var total := route().size()
	if mode == "visitors":
		page = 1
		total = 1
	elif mode != "":
		trial.set_meta("story_beat",beat)
		var chapter := STARTS.bsearch(beat,false)-1
		trial.set_meta("replay",mode in PATHS and beat-STARTS[chapter] < bookmark(chapter))
		if mode in PATHS and beat+1-STARTS[chapter] == pages(chapter):
			trial.set_meta("chapter_end",chapter)
		if beat in [14,17]:
			preload("res://scripts/creatures/paired_hunt.gd").open(trial)
		page = beat+1
		total = ROOMS.size()
	else:
		trial.set_meta("replay",index < checkpoint(MASTER if expert else KEY))
	trial.set_meta("course_step",page)
	trial.set_meta("course_total",total)
	trial.set_meta("course_end",_end)
	trial.set_meta("one_way",mode == "story")      # (a won page of the story names the way on and the way out, nothing else)
	trial.resolved.connect(_record,CONNECT_ONE_SHOT)
	trial.guide.open()
	_changing=false
	if not headless:
		Input.mouse_mode=Input.MOUSE_MODE_CAPTURED


func _record(won: bool) -> void:
	if not won or mode == "visitors":
		return
	if mode != "":
		var chapter := STARTS.bsearch(beat,false)-1
		var next: int = beat+1-STARTS[chapter]
		if next > bookmark(chapter):
			Save.set_value(BOOK[chapter],next)
		if mode in PATHS and is_instance_valid(trial) and not story_glyph_requested.get_connections().is_empty():
			# Keep the invitation stable while this result page is visible.
			var glyph: String = preload("res://scripts/ordan/hub/story_glyphs.gd").next_school(chapter)
			if not glyph.is_empty():
				trial.set_meta("margin_chapter", chapter)
				trial.set_meta("margin_school", glyph)
		# Only the victory screen offers these exits. The existing bookmark
		# already points beyond the chapter even if the player ignores both.
		# In the story there is one way on, the next page: they are only offered to whoever opened this chapter by name.
		if mode in PATHS and mode != "story" and next == pages(chapter) and is_instance_valid(trial):
			if not chapter_duel_requested.get_connections().is_empty():
				trial.set_meta("chapter_duel",chapter)
			if chapter == 1 and not casual_hall_requested.get_connections().is_empty():
				trial.set_meta("casual_hall",true)
		if TASKS[beat] != "":
			return
	var slot := MASTER if expert else KEY
	if index != checkpoint(slot):
		return
	var path := route()
	Save.set_value(slot,"completed" if index+1==path.size() else path[index+1])


## At a chapter boundary Enter in the story follows the same bookmark as
## leaving and pressing F5. Explicit chapter visits keep their linear route.
func _next_page() -> int:
	var next := beat + 1
	if mode == "story" and next < _end and next in STARTS:
		var chapter := resume_chapter()
		if STARTS[chapter] >= next:
			return STARTS[chapter] + bookmark(chapter)
	return next


func press(key: Key) -> bool:
	if _changing or not is_instance_valid(trial):
		return true
	# The page of a finished room: a key left over from the fight turns nothing.
	if key != KEY_ESCAPE and trial.finished and trial._view != null and trial._view.ending != null and not trial._view.ending.takes(key):
		return true
	if trial.guide != null:
		trial.guide.answer(false)   # (the hint pauses the room: no page turns under it)
	if key == KEY_ESCAPE:
		_changing=true
		returned.emit.call_deferred()
	elif key == KEY_H and trial.mystery and trial.mystery.has_method("ask"):
		trial.mystery.ask()
	elif key == KEY_G and trial.finished and trial.victory and trial.has_meta("margin_school"):
		story_glyph_requested.emit(int(trial.get_meta("margin_chapter")))
	elif key == KEY_T and trial.has_meta("chapter_duel"):
		_changing=true
		chapter_duel_requested.emit.call_deferred()
	elif key == KEY_P and trial.has_meta("casual_hall"):
		_changing=true
		casual_hall_requested.emit.call_deferred()
	elif key==KEY_HOME or (key in [KEY_ENTER,KEY_KP_ENTER] and trial.finished):
		_changing=true
		if key!=KEY_HOME and trial.victory:
			if mode == "":
				index += 1
			else:
				beat = _next_page()
		var done := index>=_end if mode=="" else beat>=_end
		if done:
			if mode in PATHS and trial.victory and trial.get_meta("story_beat",-1)==_end-1 and not rector_requested.get_connections().is_empty():
				rector_requested.emit.call_deferred()
			else:
				returned.emit.call_deferred()
		else:
			_restart.call_deferred()
	else:
		return false
	return true


func _restart() -> void:
	const Travel = preload("res://scripts/ordan/hub/travel_screen.gd")
	var sheet: Travel
	if not headless and DisplayServer.get_name() != "headless":
		sheet = Travel.new()
		await sheet.enter(self,destination())
	trial.yard.queue_free()
	await get_tree().process_frame
	await get_tree().physics_frame
	open_prepared()
	if sheet:
		sheet.leave()
