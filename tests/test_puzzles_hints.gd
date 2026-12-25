extends "res://tests/puzzle_kit.gd"
## The rules every campaign puzzle keeps (docs/tech/campaign_puzzles.md): the room asks and nothing on screen answers; only the
## first chapter teaches; three hints, only when asked for; and asking for everything always finishes the page.
const Coach := preload("res://scripts/creatures/trial_view.gd")
const Card := preload("res://scripts/creatures/puzzles/riddle_card.gd")
const Course := preload("res://scripts/ordan/hub/academy_course.gd")
const Travel := preload("res://scripts/ordan/hub/travel_screen.gd")
const STOPS := {"scribe": "lamp", "canal": "seed", "frost": "dial", "prism": "jar"}
const FORMS := ["Bolt", "Wall", "Imbue", "Burst", "Nova", "Beam", "Rune", "Pillar", "Lance", "draw ", "Draw "]


## A spell form, or a school written as a school (a capital inside the sentence). "Water runs out" names no spell.
func _names_a_spell(text: String) -> String:
	for word: String in FORMS:
		if text.contains(word):
			return word
	for school: String in Grammar._schools:
		var name := school.capitalize()
		var at := text.find(" " + name)
		if at > 0 and text[at - 1] not in [".", "!", "?"]:
			return name
	return ""


func _card(d: CreatureDirector) -> Node:
	var card := Card.new()
	card.puzzle = d.mystery
	add_child(card)
	return card


func test_no_room_tells_its_answer() -> void:
	for activity: String in ACTORS:
		var d := await open(activity)
		var m = d.mystery
		var card := _card(d)
		var view := Coach.new()
		view.d = d
		card.read()
		t.check(card.sign_shown and view._guide().is_empty() and m.lesson().is_empty(), activity + ": one small sign, no glyph, no goal")
		t.check(m.focus() == m.overview, activity + ": the camera takes in the room, and nothing is marked")
		t.eq(card.lines.size(), 1 if activity == "scribe" else 0, activity + ": only the first chapter puts words on the room")
		var story: String = Coach.STORY[Course.TASKS.find(activity)]
		var said := [story, m.riddle(), m.clues()[0], m.clues()[1]]
		said.append(Travel.PAGES[STOPS.get(activity, activity)][1])
		for line: String in said:
			t.check(_names_a_spell(line) == "", "%s: \"%s\" names a spell (%s)" % [activity, line, _names_a_spell(line)])
		var step: Dictionary = m.answer()
		t.check(step.is_empty() or _names_a_spell(step.goal) != "", activity + ": the last hint does say it")
		view.free()
		card.queue_free()
		await close(d)


## Seen from where the scene opens, no instrument stands in front of another: what the player aims at is what is hit.
func test_every_target_can_be_reached_from_the_first_step() -> void:
	const BEHIND := {"prism": [3], "loom": [2]}       # the jar's window is meant to be walked to; the loom stands behind its veils
	for activity: String in ACTORS:
		var d := await open(activity)
		for slot: int in d.mystery._areas:
			if slot in BEHIND.get(activity, []):
				continue
			var ray := PhysicsRayQueryParameters3D.create(d.hand(), d.mystery.spot(slot), 0xffffffff)
			ray.collide_with_areas = true
			ray.collide_with_bodies = false
			var got := d.get_world_3d().direct_space_state.intersect_ray(ray)
			var first = got.collider.get_meta("lesson_target", -1) if got else -1
			t.eq(first, slot, "%s: target %d is in the open" % [activity, slot])
		await close(d)


func test_only_the_first_chapter_offers_help_by_itself() -> void:
	for activity: String in ACTORS:
		var d := await open(activity)
		var m = d.mystery
		m.tries = 50
		m.opened = -10000.0
		var card := _card(d)
		card.read()
		t.eq(m.offers(), activity == "scribe", activity + ": offers a hint")
		t.eq(card.lines.size(), 2 if activity == "scribe" else 0, activity + ": lines on screen after many wrong tries")
		card.queue_free()
		await close(d)


func test_three_steps_and_only_when_asked() -> void:
	var d := await open("frost")
	var m = d.mystery
	var card := _card(d)
	var view := Coach.new()
	view.d = d
	for i in 2:
		m.ask()
		card.read()
		t.check(card.lines.size() == 1 and card.lines[0].text == m.clues()[i] and view._guide().is_empty(), "hint %d is a clue" % (i + 1))
	m.ask()
	card.read()
	t.check(card.lines.is_empty() and view._guide().get("school") == m.answer().school and m.focus() == m.answer().at, "the third shows the glyph and the place")
	m.ask()
	t.check(m.lesson().is_empty() and m.focus() == m.overview, "asked again, it folds away")
	m.ask()
	var step: Dictionary = m.answer()
	var opened: float = m.opened
	await cast(d, step.school, step.at, step.form)
	if m.completed < 0.0:
		t.check(m.opened > opened and not m.revealed() and m.lesson().is_empty(), "the next step is the player's again")
		m.ask()
		t.check(m.revealed(), "and one press away")
	view.free()
	card.queue_free()
	await close(d)


func test_h_asks_on_the_course_page() -> void:
	var c := Course.new()
	add_child(c)
	c.start(true, false, -1, "garden")
	await frames(12)
	c.press(KEY_H)
	t.eq(c.trial.mystery.asked, 1, "H asks the room for one hint")
	var ev := InputEventKey.new()
	ev.keycode = KEY_TAB
	ev.pressed = true
	c.trial.guide._input(ev)
	t.eq(c.trial.mystery.asked, 2, "Tab, the hint key of the fights, asks for the next one")
	t.check(not c.trial.guide.asking and not get_tree().paused, "and opens no answer page over the puzzle")
	c.queue_free()
	await frames(2)


func test_the_sign_glows_once_after_a_long_quiet() -> void:
	var d := await open("frost")
	var m = d.mystery
	var from: float = maxf(m.opened, 0.0) + m.hint_num("nudge_s")
	var lit: float = m.hint_num("nudge_glow_s")
	for row: Array in [[from - 1.0, false], [from + lit * 0.5, true], [from + lit + 0.1, false], [from * 3.0, false]]:
		d.clock = row[0]
		t.check((m.nudge() > 0.5) == row[1] and m.asked == 0, "at %.0f s the sign glows: %s, and no hint opens" % row)
	m.ask()
	d.clock = from + lit * 0.5
	t.eq(m.nudge(), 0.0, "a player who asked is not reminded")
	await close(d)


func _all_the_way(activities: Array) -> void:
	for activity: String in activities:
		var d := await open(activity)
		var casts := await solve(d, 30)
		t.check(d.mystery.completed >= 0.0, "%s: the shown steps finish it (%d)" % [activity, casts])
		await close(d)


func test_asking_for_everything_finishes_chapters_one_to_four() -> void:
	await _all_the_way(["scribe", "canal", "frost", "prism", "lift", "seal"])


func test_asking_for_everything_finishes_chapters_five_and_six() -> void:
	await _all_the_way(["bones", "sluice", "eyes", "loom"])


func test_asking_for_everything_finishes_chapters_seven_and_eight() -> void:
	await _all_the_way(["pulse", "chimes", "pipes", "quill"])


func test_the_illustrated_hook_equips_real_fire_in_the_loom() -> void:
	var d := await open("loom")
	await walk(d, d.mystery.answer().from)
	var line := Coach.icon_line(GlyphShapes.build(d.glyph("fire")))
	var end := Coach.mantle_nib(line, Coach.M_END)
	t.eq(end, line[-1], "the pause starts at the lower-right corner")
	t.eq(Coach.mantle_nib(line, Coach.M_LIFT), end, "the mouse stays still for the entire stop")
	t.check(is_equal_approx(Coach.M_LIFT - Coach.M_END, 0.20) and Coach.M_PAUSE < Tuning.f("casting.comma_pause_s"), "shorter than a comma")
	t.check(Coach.mantle_span(line) > 0.0 and Coach.mantle_span(line.slice(0, floori(line.size() * 0.55))) == 0.0, "live guide waits for both peaks")
	var top := Coach.mantle_nib(line, Coach.M_LIFT + 0.20)
	var tip := Coach.mantle_nib(line, Coach.M_RELEASE)
	t.check(top.y < end.y and top.x > end.x and tip.y > end.y, "the hook bends right then passes the base of M")
	t.check(tip.is_equal_approx(Coach._hook_point(end, Coach.mantle_span(line), 0.45)), "the player's guide matches the illustrated hook")
	var pen := d.yard.caster
	pen.begin(pen.wand_hand())
	var start := pen.pen
	var span := get_viewport().get_visible_rect().size.y * 0.22 / 42.0
	while pen.drawing and pen.stroke_time() < Coach.M_RELEASE:
		await get_tree().physics_frame
		if pen.drawing:
			var point := start + (Coach.mantle_nib(line, pen.stroke_time()) - line[0]) * span
			if not point.is_equal_approx(pen.pen):
				pen.pen_to(point)   # a still mouse produces no motion packets
	pen.release()
	await frames(60)
	t.check(d.last_cast != null and d.last_cast.spec.subject == "fire" and d.last_cast.spec.form == "imbue" and not pen.charged(), "shown shape makes a Fire Mantle on release")
	t.check(d.last_cast != null and d.last_cast.spec.payload == "" and true in d.mystery.lit, "and the wearer lights the brazier")
	await close(d)
