extends "res://tests/pair_duel_kit.gd"
## The four ribbons of the spellbook (docs/tech/spellbook.md): put in and taken out with a real mouse, keys and a pad on the solid
## book, kept in the profile, and the same four, in the same order, in the book in his hand. F with 1 to 4. What may never happen:
## more than four, one he does not know, a spell that works less for want of a ribbon, a page cut from cells while he fights.
const Grimoire := preload("res://scripts/ordan/book/grimoire.gd")
const Pages := preload("res://scripts/ordan/book/glance_pages.gd")
const Volume := preload("res://scripts/ordan/book/held_volume.gd")
const Cloth := preload("res://scripts/ordan/book/spell_cloth.gd")
const Book := preload("res://scripts/ordan/book/off_hand_book.gd")
const Stage := preload("res://scripts/ordan/book/book_stage.gd")
const Commands := preload("res://scripts/duel/duel_commands.gd")
const Ledger := preload("res://scripts/duel/league/queue_view.gd")
const Lab := preload("res://scripts/ordan/book/spell_lab.gd")
const SAVED := ["grimoire", "grimoire_ribbons", "trial_read_v1", "academy_story_glyphs_v1"]
const SIX := [["telekinesis", "", "bolt"], ["ice", "water", "beam"], ["earth", "fire", "wall"], ["fire", "", "bolt"], ["air", "", "burst"], ["water", "fire", "bolt"]]
var _before := {}
var _room: Node3D
var _view: Control
var _aspect := Window.CONTENT_SCALE_ASPECT_EXPAND


func _fresh() -> void:
	for key: String in SAVED:
		_before[key] = Save.get_value(key, null)
		Save.set_value(key, [] if key.begins_with("grimoire") else {})
	for p: Array in SIX:
		Grimoire.record({"subject": p[0], "payload": p[1], "form": p[2], "outcome": "known"})


func _forget() -> void:
	for key: String in SAVED:
		Save.set_value(key, _before[key] if _before[key] != null else ([] if key.begins_with("grimoire") else {}))


func _keys() -> Array:
	return SIX.map(func(p: Array) -> String: return Grimoire.key_for(p[0], p[1], p[2]))


# ------------------------------------------------------------------------------------------------ the solid book and a real hand on it

func _open() -> void:
	_aspect = get_window().content_scale_aspect          # (the headless window is square)
	get_window().content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	_room = Node3D.new()
	add_child(_room)
	_view = Stage.read(_room, false)
	await frames(3)


func _shut() -> void:
	_view.queue_free()
	_room.queue_free()
	get_window().content_scale_aspect = _aspect
	await frames(2)


func _stage() -> Node3D:
	return _room.get_node("BookStage")


## Where a control of the page is on the screen.
func _at(c: Control) -> Vector2:
	var p := c.position + c.size * 0.5
	var side: int = Stage.side_of(Rect2(c.position, c.size))
	var hinge: Node3D = _stage()._hinge(side)
	return get_viewport().get_camera_3d().unproject_position(hinge.to_global(Stage.spot(p, side) + Vector3(0, 0, 0.004)))


func _mouse(at: Vector2, down: Variant) -> void:
	var ev: InputEventMouse = InputEventMouseMotion.new() if down == null else InputEventMouseButton.new()
	if down != null:
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = down
	ev.button_mask = MOUSE_BUTTON_MASK_LEFT if down is bool and down or (down == null and _held) else 0
	ev.position = at
	ev.global_position = at
	get_viewport().push_input(ev, true)
	if down != null:
		_held = down


var _held := false


func _click(id: String) -> void:
	var c := _view.sheet.get_node_or_null(id) as Control
	if not t.check(c != null, "%s is on the page" % id):
		return
	var at := _at(c)
	_mouse(at, null)
	_mouse(at, true)
	_mouse(at, false)
	await frames(2)


func _drag(from: String, to: String) -> void:
	var a := _at(_view.sheet.get_node(from))
	var b := _at(_view.sheet.get_node(to))
	_mouse(a, null)
	_mouse(a, true)
	for k in 5:
		_mouse(a.lerp(b, (k + 1) / 5.0), null)
	_mouse(b, false)
	await frames(3)


func _tap(code: Key) -> void:
	await key_ev(code, true)
	await key_ev(code, false)
	await frames(1)


func _pad(b: int) -> void:
	for down: bool in [true, false]:
		var ev := InputEventJoypadButton.new()
		ev.button_index = b
		ev.pressed = down
		Input.parse_input_event(ev)
		await frames(1)
	await frames(1)


## Turns to the list's page with this spell and clicks its line.
func _choose(key: String) -> void:
	if _view.sheet.get_node_or_null(_row_of(key)) == null:
		for b: Node in _view.sheet.find_children("*", "Button", true, false):
			if not b.is_queued_for_deletion() and b.text in [Loc.t("Next"), Loc.t("Previous")]:
				b.name = "Over"
		await _click("Over")
	await _click(_row_of(key))
	t.eq(_view.rows[_view.active].get("key"), key, "the line opens its page")


## How many ribbons of sound cells lie on the right leaf (one that is laid flat was once cut from no numbers at all).
func _loose() -> int:
	var n := 0
	for s: Dictionary in _view.solids:
		n += int(s.kind == "loose" and Stage.Model.ribbon(s.cloths, 116, 0.00066, Vector2i(116, 50)).get_aabb().is_finite())
	return n


func _row_of(key: String) -> String:
	return "Row%d" % _view.rows.find_custom(func(r: Dictionary) -> bool: return r.get("key") == key)


func test_four_are_chosen_with_the_mouse_and_a_fifth_asks() -> void:
	_fresh()
	var k := _keys()
	await _open()
	t.eq(Grimoire.ribbons(), [], "a fresh profile has none")
	for i: int in [5, 3, 0]:          # (five lines on a page: the sixth is the last one's)
		await _choose(k[i])
		await _click("RibbonButton")
	t.eq(Grimoire.ribbons(), [k[5], k[3], k[0]], "three put in, in the order he did it, and saved at once")
	t.eq(_view.rows.slice(0, 3).map(func(r: Dictionary) -> String: return r.key), [k[5], k[3], k[0]], "they stand first in the list")
	await _choose(k[1])
	await _click("RibbonButton")
	await _choose(k[2])
	await _click("RibbonButton")
	t.eq(_view.asking, k[2], "a fifth: the book asks which one leaves")
	t.eq(Grimoire.ribbons(), [k[5], k[3], k[0], k[1]], "and nothing is changed before he answers")
	await _click("RibbonButton")
	t.check(_view.asking == "" and Grimoire.ribbons() == [k[5], k[3], k[0], k[1]], "not now")
	await _click("RibbonButton")
	t.check(_loose() == 4, "the four lie there to be chosen from (%d)" % _loose())
	await _click("Out2")
	t.eq(Grimoire.ribbons(), [k[5], k[3], k[2], k[1]], "the third leaves, the new one hangs in its place")
	t.check(_view.asking == "" and _view.rows[_view.active].key == k[2], "on his page, and no question")
	# With the keys: to a place, a swap, and the question answered.
	await _tap(KEY_1)
	t.eq(Grimoire.ribbons(), [k[2], k[3], k[5], k[1]], "1: it changes places with the first")
	await _tap(KEY_4)
	t.eq(Grimoire.ribbons(), [k[1], k[3], k[5], k[2]], "4: with the last")
	# The mouse: a line is taken to another place.
	await _choose(k[5])
	await _drag("Row0", "Row2")
	t.eq(Grimoire.ribbons(), [k[5], k[3], k[1], k[2]], "the first line dragged to the third place")
	await _drag("Row1", "Row0")
	t.eq(Grimoire.ribbons(), [k[3], k[5], k[1], k[2]], "and the second up")
	await _click("Row0")
	await _click("RibbonButton")
	t.eq(Grimoire.ribbons(), [k[5], k[1], k[2]], "taken out: the others move up")
	await _shut()
	# Another evening.
	await _open()
	t.eq(_view.favourites, [k[5], k[1], k[2]], "the book opens with the ribbons he left in it")
	t.eq(_view.rows[0].key, k[5], "first in the list")
	await _shut()
	_forget()


func test_keys_and_pad_alone() -> void:
	_fresh()
	var k := _keys()
	Grimoire.set_ribbons([k[0], k[1], k[2], k[3]])
	await _open()
	await _choose(k[4])
	await _tap(KEY_2)
	t.check(_view.asking == k[4] and Grimoire.ribbons()[1] == k[1], "a digit on a full book asks first")
	await _tap(KEY_2)
	t.eq(Grimoire.ribbons(), [k[0], k[4], k[2], k[3]], "and the second digit says which one")
	# His own name for a spell may have digits in it.
	await _click("Title")
	var line: LineEdit = _view.edit
	if t.check(line != null, "a name can be written"):
		line.grab_focus()
		await frames(1)
		for down: bool in [true, false]:
			var ev := InputEventKey.new()
			ev.keycode = KEY_4
			ev.physical_keycode = KEY_4
			ev.unicode = 52
			ev.pressed = down
			get_viewport().push_input(ev, true)
		await frames(1)
		t.check(line.text.contains("4") and Grimoire.ribbons()[1] == k[4], "a 4 in a name is a letter (%s)" % line.text)
		line.release_focus()
	await _pad(JOY_BUTTON_RIGHT_SHOULDER)
	t.eq(Grimoire.ribbons(), [k[0], k[2], k[4], k[3]], "the pad's shoulder moves it down")
	await _pad(JOY_BUTTON_LEFT_SHOULDER)
	await _pad(JOY_BUTTON_LEFT_SHOULDER)
	t.eq(Grimoire.ribbons(), [k[4], k[0], k[2], k[3]], "and up")
	await _pad(JOY_BUTTON_X)
	t.eq(Grimoire.ribbons(), [k[0], k[2], k[3]], "X takes it out")
	await _pad(JOY_BUTTON_X)
	t.eq(Grimoire.ribbons(), [k[0], k[2], k[3], k[4]], "and puts it in again, last")
	await _shut()
	_forget()


# ------------------------------------------------------------------------------------------------ the profile

func test_what_a_profile_may_hold() -> void:
	_fresh()
	var k := _keys()
	Save.data.erase(Grimoire.RIBBON_KEY) if "data" in Save else Save.set_value(Grimoire.RIBBON_KEY, null)
	t.eq(Grimoire.ribbons(), [], "a save from before the ribbons loads")
	for junk: Variant in [null, 7, "fire", {"a": 1}, [1, {}, null, ""], ["nosuch>/bolt"]]:
		Save.set_value(Grimoire.RIBBON_KEY, junk)
		t.eq(Grimoire.ribbons(), [], "nonsense in it is no ribbon: %s" % [junk])
	t.eq(Grimoire.set_ribbons(k), k.slice(0, 4), "never more than four")
	Save.set_value(Grimoire.RIBBON_KEY, k)
	t.eq(Grimoire.ribbons(), k.slice(0, 4), "however many the file says")
	t.eq(Grimoire.set_ribbons([k[1], k[1], k[0]]), [k[1], k[0]], "one ribbon a spell")
	t.eq(Grimoire.set_ribbons([Grimoire.key_for("blood", "ice", "nova"), k[2]]), [k[2]], "never one he has not discovered")
	Grimoire.record({"subject": "ice", "payload": "", "form": "wall", "outcome": "tried"})
	t.eq(Grimoire.set_ribbons([Grimoire.key_for("ice", "", "wall"), k[2]]), [k[2]], "nor one he only tried")
	# A spell that is not in the game any more.
	Grimoire.set_ribbons([k[0], k[1], k[2]])
	Save.set_value(Grimoire.SAVE_KEY, (Save.get_value(Grimoire.SAVE_KEY, []) as Array).filter(func(r: Dictionary) -> bool: return Grimoire._key(r) != k[1]))
	t.eq(Grimoire.ribbons(), [k[0], k[2]], "a spell that is gone leaves its place to the next")
	await _open()
	t.eq(_view.favourites, [k[0], k[2]], "and the book opens")
	await _shut()
	_forget()


# ------------------------------------------------------------------------------------------------ in his hand

func _cards(m: DuelMatch) -> Array:
	return DuelMatch.Glance.of(m.court).cards.map(func(c: Dictionary) -> String: return Grimoire.key_for(c.school_a, c.school_b, c.form))


func _ready_in(m: DuelMatch) -> void:
	for i in 240:
		if DuelMatch.Glance.of(m.court)._ready_for != null:
			return
		await frames(1)


func test_the_hand_has_the_same_four() -> void:
	_fresh()
	var k := _keys()
	Grimoire.set_ribbons([k[2], k[0], k[4], k[1]])
	var m := Kit.start(self, {"round_s": 60.0, "final_test_at_s": 50.0, "clear_lane": true, "probe": true})
	t.check(await Kit.fight(self, m), "both wizards bowed")
	await Kit.steps(self, 40)
	await _ready_in(m)
	var g := DuelMatch.Glance.of(m.court)
	var b := Book.of(m.wizard(0))
	t.eq(_cards(m), [k[2], k[0], k[4], k[1]], "the ribbons are the pages, in their order")
	var cut := Cloth._cut.size()
	var hung := Volume.Model._made.size()
	# Every key as its own frame's work.
	var ms := []
	var timed := func(ev: InputEvent, down := true) -> void:
		ev.pressed = down
		var t0 := Time.get_ticks_usec()
		m.court.caster.read_book(ev)
		b.volume._follow(0.0)
		ms.append((Time.get_ticks_usec() - t0) / 1000.0)
	var f := InputEventKey.new()
	f.physical_keycode = KEY_F
	timed.call(f)
	t.check(b.open and g.page == 0, "F opens at the first ribbon")
	for i in 5:
		var w := InputEventMouseButton.new()
		w.button_index = MOUSE_BUTTON_WHEEL_DOWN
		timed.call(w)
		await Kit.steps(self, 4)
	m.court.caster.read_book(f)
	f.pressed = false
	m.court.caster.read_book(f)
	print("   F, then five notches of the wheel, ms: ", ms)
	t.check(ms.max() < 16.0, "no frame is lost (%.1f ms at most)" % ms.max())
	t.eq([Cloth._cut.size() - cut, Volume.Model._made.size() - hung], [0, 0], "nothing is cut from cells at F or a notch")
	if b.open:
		m.court.caster.book(false)
	# F held and a digit.
	await key_ev(KEY_F, true)
	t.check(b.open, "open")
	for slot: int in [2, 0, 3, 1, 1]:
		await _tap([KEY_1, KEY_2, KEY_3, KEY_4][slot])
		t.eq(g.page, slot, "F and %d" % (slot + 1))
		t.eq(b.volume._shown, b.volume.key_of(g.cards[slot]), "and that spell is on the leaves")
	await key_ev(KEY_F, false)
	await _tap(KEY_3)
	t.eq(g.page, 1, "without F the digit is not the book's")
	# A spell that has no ribbon works as it did.
	for p: Array in SIX:
		t.check(not m.court.casting.schools_banned.has(p[0]), "nothing is banned for want of a ribbon")
	g.spoke("water", "fire", "bolt")
	t.check(b.open, "a spell without one leaves the book open")
	# A ban takes its page, not its place in the profile.
	m.court.casting.schools_banned.append("earth")
	t.eq(Pages.pages(m.court.casting).map(func(c: Dictionary) -> String: return Grimoire.key_for(c.school_a, c.school_b, c.form)).slice(0, 3), [k[0], k[4], k[1]], "a banned one's page is the next one's")
	t.eq(Grimoire.ribbons().size(), 4, "its ribbon waits")
	m.court.casting.schools_banned.erase("earth")
	# Changed in the academy's book over a court that stands.
	await _open()
	await _choose(k[5])
	await _tap(KEY_1)
	await _tap(KEY_1)
	await _shut()
	for i in 240:
		if _cards(m)[0] == k[5]:
			break
		await frames(1)
	t.eq(_cards(m), [k[5], k[0], k[4], k[1]], "the book in his hand follows")
	_forget()
	await Kit.close(self, m)


func test_two_ribbons_then_the_rest() -> void:
	_fresh()
	var k := _keys()
	Grimoire.set_ribbons([k[1], k[0]])
	var m := Kit.start(self, {"round_s": 60.0, "final_test_at_s": 50.0, "probe": true})
	await Kit.fight(self, m)
	await _ready_in(m)
	var got := _cards(m)
	t.eq(got.size(), 4, "always four pages")
	t.eq(got.slice(0, 2), [k[1], k[0]], "his own first")
	t.check(not got.slice(2).has(k[0]) and not got.slice(2).has(k[1]), "then the latest, none twice")
	# A guest's keys go through the commands.
	var commands := Commands.new()
	var ci: CasterInput = m.inputs[0]
	Input.parse_input_event(_press(KEY_F))
	await frames(1)
	t.check(commands.input(_press(KEY_2), ci), "a guest's 2 is the book's")
	t.eq(DuelMatch.Glance.of(m.court).page, 1, "at the second ribbon")
	Input.parse_input_event(_press(KEY_F, false))
	_forget()
	await Kit.close(self, m)


func _press(code: Key, down := true) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.physical_keycode = code
	ev.pressed = down
	return ev


## The one room in which digits already mean something while he fights: they choose the target, and do so still.
func test_the_labs_digits_are_its_own() -> void:
	_fresh()
	var lab: Variant = Lab.open(self, true)
	await Kit.steps(self, 30)
	await _tap(KEY_2)
	var was: int = lab.selected
	t.eq(was, 1, "2 chooses the second target")
	await key_ev(KEY_F, true)
	await _tap(KEY_3)
	t.eq([lab.selected, DuelMatch.Glance.of(lab.court).page], [1, 2], "with F it is the third ribbon, and the target stays")
	await key_ev(KEY_F, false)
	await _tap(KEY_1)
	t.eq([lab.selected, DuelMatch.Glance.of(lab.court).page], [0, 2], "without F the first target, and the page stays")
	lab.queue_free()
	_forget()
	await frames(3)


# ------------------------------------------------------------------------------------------------ waiting for friends

func test_the_waiting_room_has_the_book() -> void:
	_fresh()
	var k := _keys()
	var hall := Ledger.open(self) as Ledger
	var left := []
	hall.leave_requested.connect(func() -> void: left.append(1))
	hall.show_friends(2, 4, "lake")
	await frames(1)
	for opens: Key in [KEY_F, KEY_B]:
		await _tap(opens)
		t.check(is_instance_valid(hall._desk), "%s opens it" % OS.get_keycode_string(opens))
		await frames(2)
		await _tap(opens)
		t.check(not is_instance_valid(hall._desk) or hall._desk.is_queued_for_deletion(), "and shuts it")
		await frames(1)
	await _tap(KEY_B)
	await frames(2)
	await _tap(KEY_2)
	t.eq(Grimoire.ribbons().size(), 1, "a ribbon is put in here as in the academy")
	await _tap(KEY_ESCAPE)
	t.check(left.is_empty() and not is_instance_valid(hall._desk), "Esc shuts the book and leaves nobody's room")
	await _tap(KEY_B)
	await frames(2)
	hall.show_friends(4, 4, "lake")
	t.check(hall.page.get_node("FriendsCount").text == "4 / 4" and is_instance_valid(hall._desk), "the room fills up behind it")
	await _pad(JOY_BUTTON_A)
	t.check(left.is_empty() and is_instance_valid(hall._desk), "a pad's A is the book's, not the button's behind it")
	await _pad(JOY_BUTTON_B)
	t.check(left.is_empty() and not is_instance_valid(hall._desk), "and B shuts it")
	await _tap(KEY_B)
	hall.show_status("Connecting to the duel server")
	await frames(2)
	t.check(not is_instance_valid(hall._desk), "and it shuts when they go")
	await _tap(KEY_B)
	t.check(not is_instance_valid(hall._desk), "nowhere else in the ledger")
	t.check(k.has(Grimoire.ribbons()[0]), "what he put in stays")
	hall.queue_free()
	_forget()
	await frames(2)
