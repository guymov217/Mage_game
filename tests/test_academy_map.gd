extends Node
## The academy map (docs/tech/academy_guidance.md): every place of the built academy is on it, it opens and closes with M
## without leaving a mark on the game, choosing a place only sends the star, and its words fit in every language.
const Sheet := preload("res://scripts/ordan/hub/academy_map.gd")
const Places := preload("res://scripts/ordan/hub/academy_places.gd")
const Journal := preload("res://scripts/ordan/hub/academy_journal.gd")
const Path := Places.Path
const Course := Path.Course
const Walk := Sheet.Walk
const KEYS := ["first_lesson_done", "settings", "hub_place", "guide_last", "academy_graduation_v1", "academy_map_known"]
const LONGEST_WALK_S := 60.0        # the longest way between two places; beyond this the owner is asked about fast travel
var t
var _kept := {}


func _save(lesson: bool, story := 0) -> void:
	_kept = {}
	for k: String in KEYS + Course.BOOK + [Course.KEY, Course.MASTER, Path.Lesson.KEY]:
		_kept[k] = Save.get_value(k, null)
	Save.set_value("settings", {"arrive": "court"})
	Save.set_value("hub_place", "court")
	Save.set_value("academy_graduation_v1", "")
	Save.set_value("academy_map_known", false)
	Save.set_value("first_lesson_done", lesson)
	for i in Course.BOOK.size():
		Save.set_value(Course.BOOK[i], Course.pages(i) if i < story else 0)
	for k: String in [Course.KEY, Course.MASTER]:
		Save.set_value(k, "")
	Save.set_value(Path.Lesson.KEY, 0)


func _restore() -> void:
	for k: String in _kept:
		var blank: Variant = false if k in ["first_lesson_done", "academy_map_known"] else ({} if k == "settings" else ("court" if k == "hub_place" else (0 if k in Course.BOOK or k == Path.Lesson.KEY else "")))
		Save.set_value(k, blank if _kept[k] == null else _kept[k])


func _open() -> AcademySession:
	var s := AcademySession.start(self, true)
	await _frames(6)
	return s


func _close(s: AcademySession) -> void:
	s.queue_free()
	await get_tree().process_frame
	Physique.forced = ""
	_restore()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _key(code: Key) -> void:
	for down in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = code
		ev.pressed = down
		get_viewport().push_input(ev)
	await get_tree().process_frame


func _pad(button: JoyButton) -> void:
	for down in [true, false]:
		var ev := InputEventJoypadButton.new()
		ev.button_index = button
		ev.pressed = down
		get_viewport().push_input(ev)
	await get_tree().process_frame


## Until the sheet is folded away, and how long that took.
func _gone(s: AcademySession) -> float:
	var n := 0
	while s.overlay is Sheet and n < 120:
		await get_tree().process_frame
		n += 1
	t.check(not s.overlay is Sheet, "the map is away")
	return n / 120.0


func _item(m: Sheet, id: String) -> int:
	for i in m.items.size():
		if m.items[i].id == id:
			return i
	return -1


func test_every_place_of_the_academy_is_on_the_map() -> void:
	_save(true, 8)
	var s := await _open()
	var hub := s.scene as AcademyHub
	var places := Places.places()
	var inside := func(p: Vector2) -> bool: return places.any(func(q: Dictionary) -> bool: return (q.area as Rect2).has_point(p))
	var found := {}
	for spot: HubSpot in hub.spots + hub.study_spots + [hub.astronomy_spot, hub.mirror_spot]:
		found["the spot '%s'" % spot.verb] = Vector2(spot.global_position.x, -spot.global_position.z)
	for id: String in AcademyHub.ARRIVALS:
		found["arrival " + id] = AcademyHub.ARRIVALS[id][0]
	for id: String in hub.daises:
		found["dais " + id] = Vector2(hub.daises[id].pos.x, -hub.daises[id].pos.z)
	for spec: Array in AcademyHub.TOWERS:
		found[spec[2]] = spec[1]
	for what: String in found:
		t.check(inside.call(found[what]), "%s at %s belongs to a place of the map" % [what, found[what]])
	var ids := {}
	var longest := 0.0
	var ends := ""
	for a in places:
		t.check(not ids.has(a.id), "%s is there once" % a.id)
		ids[a.id] = true
		t.check(Sheet.ART.has(a.id), "%s has its drawing" % a.id)
		t.check(Loc.t(a.name) != "" and a.line != "", "%s has a name and a line" % a.id)
		for b in places:
			if a.id == b.id:
				continue
			var way: PackedVector2Array = s.guide.walk.route(a.goal, b.goal)
			t.check(not way.is_empty() and way[-1].distance_to(b.goal) < 0.8, "a wizard can walk from %s to %s" % [a.id, b.id])
			if Walk.length(way) > longest:
				longest = Walk.length(way)
				ends = "%s to %s" % [a.id, b.id]
			for d: String in hub.daises:
				if way.size() > 1:
					for i in way.size() - 1:
						var at := Vector2(hub.daises[d].pos.x, -hub.daises[d].pos.z)
						t.check(Geometry2D.get_closest_point_to_segment(at, way[i], way[i + 1]).distance_to(at) > 1.6, "from %s to %s no circle queues the player" % [a.id, b.id])
	var secs := longest / Tuning.f("hub.stride_mps")
	var out := 0.0
	for a in places:
		out = maxf(out, Walk.length(s.guide.walk.route(AcademyHub.ARRIVALS.court[0], a.goal)))
	print("academy map: the longest walk is %s, %.0f m, %.1f s; from the arrival %.1f s" % [ends, longest, secs, out / Tuning.f("hub.stride_mps")])
	t.check(secs < LONGEST_WALK_S, "the longest walk is %.0f s" % secs)
	for i in Sheet.Ink.REACH.size():
		var id: String = Sheet.Ink.REACH.keys()[i]
		t.check(id == "tower" or ids.has(id), "the drawing %s is of a place" % id)
	await _close(s)


func test_m_opens_and_closes_it_and_nothing_else_happens() -> void:
	_save(true, 1)
	var s := await _open()
	var hub := s.scene as AcademyHub
	var at := hub.player_plan()
	await _key(KEY_M)
	t.check(s.overlay is Sheet, "M opens the map")
	t.check(Save.get_value("academy_map_known", false), "and it is known from now on")
	for k: Key in [KEY_M, KEY_ESCAPE]:
		if s.overlay == null:
			await _key(KEY_M)
		await _frames(40)
		t.check(s.overlay.modulate.a > 0.99, "it is open")
		await _key(k)
		t.check(s.overlay is Sheet, "it folds first")
		t.check(await _gone(s) <= Tuning.f("guide.map_open_s") + 0.1, "in about 0.2 s")
	await _pad(JOY_BUTTON_BACK)
	t.check(s.overlay is Sheet, "View on a pad opens it")
	for b: JoyButton in [JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_DOWN]:
		await _pad(b)
	await _pad(JOY_BUTTON_B)
	await _gone(s)
	# A held stroke and a held key end with the map, and none begins under it.
	var strokes := [0]
	hub.caster.stroke_started.connect(func(_hand: int, _at: Vector3) -> void: strokes[0] += 1)
	hub.caster.stroke_released.connect(func(_stroke: Stroke, _at: Vector3) -> void: strokes[0] += 1)
	await _key(KEY_M)
	for down in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_RIGHT
		ev.pressed = down
		ev.position = Vector2(20, 20)
		get_viewport().push_input(ev)
	var walk := InputEventKey.new()
	walk.keycode = KEY_W
	walk.physical_keycode = KEY_W
	walk.pressed = true
	Input.parse_input_event(walk)
	await _frames(30)
	t.check(hub.player_plan().distance_to(at) < 0.4, "the wizard stands where they stood")
	walk = walk.duplicate()
	walk.pressed = false
	Input.parse_input_event(walk)
	await _key(KEY_M)
	await _gone(s)
	t.eq(strokes[0], 0, "no spell was drawn")
	s.open_pause()
	await _key(KEY_M)
	t.check(not s.overlay is Sheet, "not over the pause menu")
	t.check(s.ui.items.has(["map", "Academy map"]), "which lists it")
	s._on_pause("map")
	await _frames(2)
	t.check(s.overlay is Sheet and not s.ui.paused, "and opens it")
	hub.found = true
	await _gone(s)
	t.check(s.overlay == null, "an opponent found folds the map")
	await _key(KEY_M)
	t.check(s.overlay == null, "and it stays away before a duel")
	hub.found = false
	await _close(s)


func test_choosing_a_place_only_sends_the_star() -> void:
	_save(true, 1)
	var s := await _open()
	var hub := s.scene as AcademyHub
	var at := hub.player_plan()
	await _key(KEY_M)
	var m := s.overlay as Sheet
	t.eq(m.picked().state, Places.State.GOAL, "the map opens on the goal")
	var errand: String = s.guide.step.id
	m._select(_item(m, "wand"))
	await _key(KEY_ENTER)
	await _gone(s)
	await _frames(4)
	t.eq(s.guide.step.get("place_id", ""), "wand", "the star is for the wand house")
	t.check(s.guide.led and s.guide.way.size() > 1, "and leads there")
	t.check(hub.player_plan().distance_to(at) < 0.4, "nobody was moved")
	t.eq(s.guide.errand.get("id", ""), errand, "the story keeps its own next step")
	await _key(KEY_M)
	m = s.overlay as Sheet
	t.eq(m.picked().id, "wand", "the map shows it as the goal")
	await _key(KEY_ESCAPE)
	await _gone(s)
	hub.wizard.f.torso.global_position = HubKit.at(16.5, -4.5, 1.0)
	s.guide._visited()
	s.guide.refresh()
	t.eq(s.guide.step.get("id", ""), errand, "there, the star goes back to the story")
	# With the guide off the map still leads.
	Path.set_enabled(false)
	await _key(KEY_M)
	m = s.overlay as Sheet
	var i := _item(m, "library")
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	ev.position = m.corner + (Sheet.SHEET.position + m.spot(i)) * m.scale_ui
	m.handle_input(ev)
	await _gone(s)
	await _frames(4)
	t.eq(s.guide.step.get("place_id", ""), "library", "a click chooses, also with the guidance off")
	await _close(s)


func test_the_marks_tell_what_is_open_done_and_later() -> void:
	_save(true, 1)
	var seen := {}
	for p in Places.all(Path.next()):
		seen[p.state] = int(seen.get(p.state, 0)) + 1
		if p.id == "lab":
			t.eq(p.state, Places.State.DONE, "the first lesson is done")
	t.eq(seen.get(Places.State.GOAL, 0), 1, "one goal")
	for state: int in [Places.State.OPEN, Places.State.DONE, Places.State.LATER]:
		t.check(seen.get(state, 0) > 0, "state %d is on the map" % state)
	for row: Array in [[false, 0, "lab"], [true, 8, "hall"]]:
		_restore()
		_save(row[0], row[1])
		if row[1] == 8:
			Save.set_value(Path.Lesson.KEY, 15)
		var goals := Places.all(Path.next()).filter(func(p: Dictionary) -> bool: return p.state == Places.State.GOAL)
		t.check(goals.size() == 1 and goals[0].id == row[2], "the goal is %s" % row[2])
	_restore()


func test_arrows_reach_every_mark() -> void:
	_save(true, 1)
	var m := Sheet.new()
	m.step = Path.next()
	add_child(m)
	await get_tree().process_frame
	var seen := {m.sel: true}
	var open: Array[int] = [m.sel]
	while not open.is_empty():
		var from: int = open.pop_back()
		for d: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
			m.sel = from
			m._move(d)
			if not seen.has(m.sel):
				seen[m.sel] = true
				open.append(m.sel)
	for i in m.items.size():
		t.check(seen.has(i), "the arrows reach %s" % m.items[i].id)
		t.eq(m.hit(m.corner + (Sheet.SHEET.position + m.spot(i)) * m.scale_ui), i, "the mouse finds %s" % m.items[i].id)
	m.queue_free()
	_restore()


func test_the_words_fit_in_every_language() -> void:
	_save(true, 1)
	var was := Loc.setting()
	for lang: Array in Loc.LANGS:
		var code: String = lang[0]
		Loc.apply(code)
		var m := Sheet.new()
		m.step = Path.next()
		add_child(m)
		var small := []
		for i in m.items.size():
			var p := m.items[i]
			if not p.person:
				small += _bad(m, Loc.t(p.name), m.label_box(i), Sheet.FACE_PX, true, 2, 13)
			small += _bad(m, p.name if p.person else Loc.t(p.name), Rect2(0, 0, Sheet.SIDE.size.x - 58, 50), 25, true, 2, 17)
			small += _bad(m, Loc.t(p.line), Rect2(0, 0, Sheet.SIDE.size.x - 8, 120), 20, false, 5, 16)
		for row: Array in Sheet.MARKS + Sheet.KINDS:
			small += _bad(m, Loc.t(row[1]), Rect2(0, 0, Sheet.SIDE.size.x * 0.5 - 40, 28), 16, false, 1, 12)
		t.check(small.is_empty(), "%s: %s" % [code, small])
		m.queue_free()
	Loc.apply(was)
	await get_tree().process_frame
	_restore()


func _bad(m: Sheet, s: String, r: Rect2, px: int, bold: bool, lines: int, least: int) -> Array:
	var got := m.fit(s, r, px, bold, lines)
	return [] if got.px >= least and got.size.x <= r.size.x + 1.0 and got.size.y <= r.size.y + 1.0 else ["'%s' at %d px in %s" % [s, got.px, r.size]]


func test_bram_tells_a_new_player_of_it_once() -> void:
	_save(false)
	var s := await _open()
	var told := 0
	var last := ""
	for i in 1300:
		await get_tree().physics_frame
		if s.guide.said != last:
			last = s.guide.said
			if last == Loc.t("Lost? Press %s for the map.") % 'M':
				told += 1
	t.eq(told, 1, "once")
	t.check(Save.get_value("academy_map_known", false), "and it is saved")
	await _close(s)
	_save(true, 1)
	s = await _open()
	for i in 900:
		await get_tree().physics_frame
		t.check(s.guide.said != Loc.t("Lost? Press %s for the map.") % 'M', "never after the first chapter") if s.guide.said != "" else null
	await _close(s)


func test_the_journal_lists_it() -> void:
	_save(true, 1)
	var s := await _open()
	await _key(KEY_F4)
	t.check(s.overlay is Journal and s.overlay.buttons.has(48) or not s.ui.visible or s.headless, "the journal has the map's button")
	await _key(KEY_M)
	await _frames(2)
	t.check(s.overlay is Sheet, "M in the journal turns to the map")
	await _key(KEY_ESCAPE)
	await _gone(s)
	await _close(s)
