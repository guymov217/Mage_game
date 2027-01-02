extends CanvasLayer
## The duel hall ledger. The client only displays the server's decision on
## eligibility, placement, rating and outcome. A button sends one request.
signal join_requested(ranked: bool)
signal party_requested
signal doubles_requested
signal cancel_requested
signal leave_requested

const DraftView := preload("res://scripts/duel/draft_view.gd")
const CoopView := preload("res://scripts/duel/coop_view.gd")
const Teams := preload("res://scripts/duel/team_insignia.gd")
const Stage := preload("res://scripts/ordan/book/book_stage.gd")
const SIDE_X := [394, 1206]
const SIZE := Vector2(1600, 900)
const NIGHT := Color("0c1423")
const SLATE := Color("16283a")
const INK := Color("16202e")
const GOLD := Color("e1b875")
const PAPER := Color("f8ebd1")
const SOFT := Color("b5c5cf")
const SEA := Color("93e5d5")
const LILAC := Color("d6b3ff")
const ROSE := Color("f4a99d")
const DULL := Color("728295")
const CASUAL_X := 302
const RANKED_X := 800
const PARTY_X := 1298
const COLUMN := 410

var state := ""
var ranked := false
var _party := false
var _doubles := false
var _profile := {}
var _buttons: Array[Button] = []
var _blocked := false
var _frame: Control
var _status_art: Control
var page: Control
var _emblem: Control
var _clock: Label
var _elapsed := 0.0
var _tick := 0.0
var _display: Font
var _queue_position: Label
var _friends_count: Label
var _friends_total := 0
var _desk: SubViewportContainer          # (the academy's book, open while he waits for his friends)
var _team_seat := -1
var _open_seat := -1
var _coop_level := 0
var _joined := 0
var _pool: Label
var _room_tip: Label


## Shared with the direct host / guest status label. The landscape has its
## own draw clock so showing a connection message never drives queue time.
class StatusLandscape extends Control:
	const Painter := preload("res://scripts/ordan/hub/travel_landscape.gd")
	const DESIGN := Vector2(1600, 900)
	var _time := 0.0
	var _frame_index := -1

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		visibility_changed.connect(_sync)
		_sync()

	func _sync() -> void:
		set_process(is_visible_in_tree())
		if is_visible_in_tree():
			queue_redraw()

	func _process(dt: float) -> void:
		_time += dt
		var frame := floori(_time * 24.0)
		if frame != _frame_index:
			_frame_index = frame
			queue_redraw()

	func _draw() -> void:
		var k := maxf(size.x / DESIGN.x, size.y / DESIGN.y)
		if k <= 0.0:
			return
		draw_set_transform((size - DESIGN * k) * 0.5, 0.0, Vector2.ONE * k)
		Painter.paint(self, "league", _time)
		draw_rect(Rect2(Vector2.ZERO, DESIGN), Color("050d2163"))


static func status_background(parent: Node) -> Control:
	var art := StatusLandscape.new()
	art.hide()
	parent.add_child(art)
	return art


static func open(parent: Node) -> Node:
	var ledger := new()
	ledger.name = "DuelHall"
	parent.add_child(ledger)
	return ledger


func _ready() -> void:
	layer = 118
	process_mode = Node.PROCESS_MODE_ALWAYS
	Loc.apply()
	_display = load("res://art/fonts/Cinzel.ttf") if Loc.code() == "en" else HubFonts.face(true)
	var background := ColorRect.new()
	background.color = NIGHT
	add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_frame = background
	# Keep the full-bleed image outside the letterboxed ledger page.
	if DisplayServer.get_name() != "headless":
		_status_art = status_background(_frame)
	page = Control.new()
	_frame.add_child(page)
	page.size = SIZE
	page.draw.connect(_draw_ledger)
	_frame.resized.connect(_fit)
	visibility_changed.connect(_visibility)
	_fit()
	show_status("")


func _fit() -> void:
	var k := minf(_frame.size.x / SIZE.x, _frame.size.y / SIZE.y)
	page.scale = Vector2.ONE * k
	page.position = (_frame.size - SIZE * k) * 0.5


func _visibility() -> void:
	if _status_art:
		_status_art.visible = visible and state == "status"
	if visible:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		_focus_first()
	else:
		close_book()


## The academy's book on a dark desk of its own, for who waits: the ribbons for the coming battle. It shuts when the room goes on.
func open_book() -> void:
	if state != "friends" or is_instance_valid(_desk):
		return
	get_viewport().gui_release_focus()          # (a pad's button is the book's now, not "Leave"'s)
	_desk = SubViewportContainer.new()
	_desk.name = "BookDesk"
	_desk.stretch = true
	_frame.add_child(_desk)
	_desk.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var port := SubViewport.new()
	port.own_world_3d = true
	port.msaa_3d = Viewport.MSAA_4X
	_desk.add_child(port)
	var room := Node3D.new()
	port.add_child(room)
	var air := WorldEnvironment.new()
	air.environment = Environment.new()
	air.environment.background_mode = Environment.BG_COLOR
	air.environment.background_color = NIGHT
	air.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	air.environment.ambient_light_color = Color("8f86b8")
	air.environment.ambient_light_energy = 0.9
	air.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	room.add_child(air)
	var view: Control = Stage.read(room, true)          # (there is no lab to go to from here: "Resume")
	view.closed.connect(close_book)


func close_book() -> void:
	if is_instance_valid(_desk):
		_desk.queue_free()
	_desk = null
	_focus_first()


## True: the open book had this key.
func _book_key(ev: InputEventKey) -> bool:
	var code: Key = ev.physical_keycode if ev.physical_keycode != KEY_NONE else ev.keycode
	if not is_instance_valid(_desk):
		if state != "friends" or code not in [KEY_B, KEY_F]:
			return false
		open_book()
	else:
		var view := _desk.find_child("Spellbook", true, false) as Control
		var writing: bool = view != null and view.get_viewport().gui_get_focus_owner() is LineEdit
		if code == KEY_ESCAPE and writing:
			view.get_viewport().gui_release_focus()
		elif not writing and code in [KEY_ESCAPE, KEY_B, KEY_F]:
			close_book()
		else:
			return true          # (its own keys: the page has had them)
	get_viewport().set_input_as_handled()
	return true


func _begin(next: String) -> void:
	state = next
	close_book()
	if _status_art:
		_status_art.visible = visible and state == "status"
	_blocked = false
	_buttons.clear()
	_emblem = null
	_clock = null
	_queue_position = null
	_friends_count = null
	_team_seat = -1
	_open_seat = -1
	_coop_level = 0
	_pool = null
	_room_tip = null
	_elapsed = 0.0
	_tick = 0.0
	for child in page.get_children():
		child.hide()
		child.name = "Retired" + str(child.get_instance_id())
		child.queue_free()
	if visible:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	page.queue_redraw()
	var brand: String = "O R D A N   /   MAP TEST" if _profile.get("evaluate_maps") == true else "O R D A N"
	_text("Ordan", brand, 800, 54, 480, 35, 22, GOLD, true)


func _text(id: String, line: String, x: int, y: int, w: int, h: int, px: int, col: Color,
		bold := false, display := false) -> Label:
	var label := Label.new()
	label.name = id
	label.text = line
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.clip_text = true
	var face := _display if display else HubFonts.face(bold)
	px = HubFonts.size_for(px)
	while px > 17 and face.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > w - 4:
		px -= 1
	label.add_theme_font_override("font", face)
	label.add_theme_font_size_override("font_size", px)
	label.add_theme_color_override("font_color", col)
	page.add_child(label)
	label.position = Vector2(x - w * 0.5, y)
	label.size = Vector2(w, h)
	return label


func _box(col: Color, edge: Color, width := 1) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = col
	style.border_color = edge
	style.set_corner_radius_all(4)
	style.set_border_width_all(width)
	return style


func _button(id: String, caption: String, x: int, y: int, w: int, call: Callable,
		primary := false, locked := false) -> Button:
	var b := Button.new()
	b.name = id
	b.text = caption
	b.clip_text = true
	b.disabled = locked
	b.focus_mode = Control.FOCUS_NONE if locked else Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_ARROW if locked else Control.CURSOR_POINTING_HAND
	b.add_theme_stylebox_override("normal", _box(GOLD if primary else SLATE, GOLD if primary else Color(GOLD, 0.66)))
	b.add_theme_stylebox_override("hover", _box(PAPER if primary else Color("265061"), PAPER, 2))
	b.add_theme_stylebox_override("pressed", _box(GOLD.darkened(0.12) if primary else NIGHT, GOLD))
	b.add_theme_stylebox_override("disabled", _box(NIGHT, Color(DULL, 0.7)))
	var outline := _box(Color.TRANSPARENT, PAPER, 2)
	outline.set_expand_margin_all(5.0)
	b.add_theme_stylebox_override("focus", outline)
	for prop in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(prop, INK if primary else PAPER)
	b.add_theme_color_override("font_disabled_color", SOFT)
	var face := HubFonts.face(true)
	var px := HubFonts.size_for(25)
	while px > 17 and face.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > w - 40:
		px -= 1
	b.add_theme_font_override("font", face)
	b.add_theme_font_size_override("font_size", px)
	page.add_child(b)
	b.size = Vector2(w, 60)
	b.position = Vector2(x - w * 0.5, y)
	b.pressed.connect(call)
	if not locked:
		_buttons.append(b)
	return b


func _focus_first() -> void:
	if visible and not _buttons.is_empty():
		_buttons.front().grab_focus()


func _mode() -> String:
	if _doubles:
		return Loc.t("Ranked duel") + "    /    " + Teams.title(4)
	if _party:
		return Loc.t("Party duel")
	return Loc.t("Ranked duel") if ranked else Loc.t("Casual duel")


func _wins() -> String:
	return Loc.t("Casual wins") + "    " + str(int(_profile.get("wins", 0)))


func _rating(pair := false) -> String:
	var p: Dictionary = _profile.doubles if pair else _profile
	if int(p.get("placements", 0)) < 5:
		return Loc.t("Placements") + "    %d / 5" % int(p.get("placements", 0))
	return Loc.t(String(p.get("rank", ""))) + "     /     " + Loc.t("Rating") + "    %d" % roundi(p.get("rating", 0.0))


func _eligible() -> bool:
	return _profile.get("eligible", false) == true


func _arena_names(is_ranked: bool, social := false) -> String:
	var ids: Variant = _profile.get("arenas", [])
	if is_ranked:
		ids = _profile.get("ranked_arenas", ids)
	elif social:
		ids = _profile.get("party_arenas", ids)
	var names := PackedStringArray()
	for id in DraftView.known_arenas(ids):
		names.append(DraftView.arena_title(id))
	return "  ·  ".join(names)


func _rotation(y: int, names: String) -> bool:
	if names.is_empty():
		return false
	_text("Arenas", Loc.t("Arena rotation") + "   /   " + names.replace("  ·  ", " · "), 800, y, 1390, 38, 23, GOLD)
	return true


func _door_arenas(id: String, x: int, names: String) -> void:
	# Keep whole arena names together and measure each row independently.
	var pool := names.split("  ·  ")
	var split := mini(3, ceili(pool.size() * 0.5)) if pool.size() > 3 else maxi(1, pool.size())
	var rows := PackedStringArray()
	for i in range(0, pool.size(), split):
		rows.append(" · ".join(pool.slice(i, i + split)))
	var label := _text(id, "\n".join(rows), x, 658, COLUMN, 76 if rows.size() > 2 else 60, 20, SOFT)
	var face := HubFonts.face(false)
	var px := mini(HubFonts.size_for(20), 17) if rows.size() > 2 else HubFonts.size_for(20)
	for row: String in rows:
		while px > 14 and face.get_string_size(row, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > COLUMN - 4:
			px -= 1
	label.add_theme_font_size_override("font_size", px)
	label.add_theme_constant_override("line_spacing", 1)


func show_status(message: String) -> void:
	_begin("status")
	_text("Title", Loc.t("Duel hall"), 800, 102, 1280, 83, 56, PAPER, true, true)
	_seal(Vector2(800, 365), 112.0, GOLD, false)
	var status := _text("Status", Loc.t(message) if message != "" else "", 800, 503, 1200, 115, 33, PAPER, true)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.add_theme_color_override("font_outline_color", NIGHT)
	status.add_theme_constant_override("outline_size", 5)
	_button("Leave", Loc.t("Leave") + "    [Esc]", 800, 724, 316, _leave)
	_focus_first()


func show_lobby(profile: Dictionary) -> void:
	_profile = profile.duplicate(true)
	_doubles = false
	var pairs := _profile.get("doubles") is Dictionary
	_party = false
	ranked = false
	_begin("lobby")
	_text("Title", Loc.t("Duel hall"), 800, 91, 1280, 80, 57, PAPER, true, true)
	_text("Rules", Loc.t("Best of three"), 800, 169, 1100, 38, 23, SOFT)
	_seal(Vector2(CASUAL_X, 311), 60.0, SEA, false)
	_seal(Vector2(RANKED_X, 311), 60.0, GOLD, true)
	_seal(Vector2(PARTY_X, 311), 60.0, LILAC, false, true)
	_text("CasualTime", DraftView.round_duration(false), CASUAL_X, 377, COLUMN, 33, 20, SOFT)
	var clock := DraftView.round_duration(false)
	if pairs:
		clock = "1 × 1    %d s      /      2 × 2    %d s" % [Tuning.i("duel.round_s"), Tuning.i("teams.round_s")]
	_text("RankedTime", clock, RANKED_X, 377, COLUMN, 33, 20, SOFT)
	_text("PartyTime", DraftView.round_duration(true), PARTY_X, 377, COLUMN, 33, 20, LILAC)
	_text("CasualTitle", Loc.t("Casual duel"), CASUAL_X, 410, COLUMN, 61, 41, PAPER, true, true)
	_text("RankedTitle", Loc.t("Ranked duel"), RANKED_X, 410, COLUMN, 61, 41, PAPER, true, true)
	_text("PartyTitle", Loc.t("Party duel"), PARTY_X, 410, COLUMN, 61, 41, PAPER, true, true)
	_text("Games", Loc.t("Duels played") + "    " + str(int(_profile.get("games", 0))), CASUAL_X, 477, COLUMN, 41, 24, SOFT)
	_text("Wins", _wins(), CASUAL_X, 519, COLUMN, 47, 30, SEA, true)
	_text("Unranked", Loc.t("Unranked"), PARTY_X, 477, COLUMN, 41, 24, SOFT)
	_text("Events", Loc.t("Rotating gravity events"), PARTY_X, 519, COLUMN, 47, 30, LILAC, true)
	if _eligible() and pairs:
		_text("Standing", "1 × 1    " + _rating(), RANKED_X, 477, COLUMN, 41, 23, GOLD, true)
		_text("PairStanding", "2 × 2    " + _rating(true), RANKED_X, 519, COLUMN, 47, 23, SEA, true)
		_text("Season", Loc.t("Season") + "    " + str(_profile.get("season", "")), 338, 762, 440, 38, 23, SOFT)
	elif _eligible():
		_text("Season", Loc.t("Season") + "    " + str(_profile.get("season", "")), RANKED_X, 477, COLUMN, 41, 24, SOFT)
		_text("Standing", _rating(), RANKED_X, 519, COLUMN, 47, 30, GOLD, true)
	else:
		var lesson: bool = _profile.get("lesson", false)
		var wins := mini(10, int(_profile.get("wins", 0)))
		var course := Loc.t("Lesson complete") if lesson else Loc.t("First lesson") + "    0 / 1"
		_text("Course", course, RANKED_X, 477, COLUMN, 41, 24, SEA if lesson else SOFT)
		_text("NeedWins", Loc.t("Casual wins") + "    %d / 10" % wins, RANKED_X, 519, COLUMN, 47, 30, SEA if wins == 10 else GOLD, true)
	_button("Casual", "[1]     " + Loc.t("Find opponent"), CASUAL_X, 596, 370, _join.bind(false), true)
	var action := "[2]     " + Loc.t("Find opponent") if _eligible() else Loc.t("Locked")
	if pairs:
		_button("Ranked", "[2]    1 × 1", RANKED_X - 97, 596, 175, _join.bind(true), false, not _eligible())
		_button("Doubles", "[4]    2 × 2", RANKED_X + 97, 596, 175, _join_doubles, false, not _eligible())
	else:
		_button("Ranked", action, RANKED_X, 596, 370, _join.bind(true), false, not _eligible())
	_button("Party", "[3]     " + Loc.t("Find opponent"), PARTY_X, 596, 370, _join_party)
	var casual_maps := _arena_names(false)
	var ranked_maps := _arena_names(true)
	var social_maps := _arena_names(false, true)
	var listed := false
	if casual_maps == ranked_maps and casual_maps == social_maps:
		listed = _rotation(733, casual_maps)
	else:
		_door_arenas("CasualArenas", CASUAL_X, casual_maps)
		if pairs:
			_text("RankedArenas", "1 × 1    " + ranked_maps, RANKED_X, 660, COLUMN, 29, 19, SOFT)
			_text("PairArena", "2 × 2    " + DraftView.arena_title("library"), RANKED_X, 690, COLUMN, 28, 19, SOFT)
		else:
			_door_arenas("RankedArenas", RANKED_X, ranked_maps)
		_door_arenas("PartyArenas", PARTY_X, social_maps)
	var weekend: Dictionary = profile.get("weekend", {})
	if int(weekend.get("points", 0)) > 0 or weekend.get("champion", false):
		_text("CupPoints", Loc.t("Tournament points") + "    " + str(weekend.get("points", 0)), 1262, 742, 472, 38, 22, SOFT)
		if weekend.get("champion", false):
			_text("CupChampion", Loc.t("Academy Champion"), 1262, 778, 472, 42, 25, GOLD, true)
	_button("Leave", Loc.t("Leave") + "    [Esc]", 800, 778 if listed else 750, 316, _leave)
	_focus_first()


func _pool_hint(games: int) -> void:
	if ranked or _party:
		return
	var count := games if games >= 0 else int(_profile.get("games", -1))
	_pool.visible = count >= 0
	_room_tip.visible = count >= 0
	_pool.text = Loc.t("New players only · Fewer than 10 casual duels") if count < 10 else Loc.t("Experienced players only · 10 or more casual duels")


func show_queue(is_ranked: bool, position: int, games: int = -1, party := false, doubles := false) -> void:
	var place := Loc.t("Queue position") + "    " + str(position)
	party = party and not is_ranked
	if state == "queue" and ranked == is_ranked and _party == party and _doubles == doubles:
		_queue_position.text = place
		_pool_hint(games)
		return
	ranked = is_ranked
	_party = party
	_doubles = doubles
	_begin("queue")
	var pool: String = _arena_names(ranked, party)
	if doubles:
		var names := PackedStringArray()
		for id: String in DuelMatch.Arenas.ranked_pool(true, _profile.get("evaluate_maps") == true):
			names.append(DraftView.arena_title(id))
		pool = " · ".join(names)
	var listed := _rotation(158, pool)
	_text("Title", _mode(), 800, 90 if listed else 99, 1170, 65 if listed else 77, 50, PAPER, true, true)
	if ranked:
		_emblem = _seal(Vector2(800, 352), 122.0, GOLD, true)
	else:
		_emblem = _seal(Vector2(800, 305 if listed else 295), 85.0 if listed else 91.0, LILAC if _party else SEA, false, _party)
	_text("Search", Loc.t("Searching for an opponent") + ("    /    2 × 2" if doubles else ""), 800, 511 if ranked else 420, 1150, 62, 42, PAPER, true)
	if _party:
		_text("Events", Loc.t("Rotating gravity events"), 800, 483, 1320, 42, 27, LILAC, true)
		var events := "    ·    ".join([Loc.t("Gravity pull"), Loc.t("Sky launch"), Loc.t("Repulsion")])
		_text("EventTypes", events, 800, 525, 1320, 43, 24, SOFT)
	elif not ranked:
		_pool = _text("Pool", "", 800, 483, 1320, 42, 27, SEA, true)
		_room_tip = _text("PrivateRoom", Loc.t("In different groups? Play together in a private room."), 800, 525, 1320, 43, 24, SOFT)
		_pool_hint(games)
	_queue_position = _text("QueuePosition", place, 800, 583, 960, 44, 27, SOFT)
	_clock = _text("Clock", "00:00", 800, 629, 550, 54, 35, GOLD, true)
	_button("Cancel", Loc.t("Leave the queue") + "    [Esc]", 800, 744, 502, _cancel)
	_focus_first()


func _process(dt: float) -> void:
	if not visible or state not in ["queue", "friends"]:
		return
	_elapsed += dt
	if _elapsed >= _tick:
		_tick = _elapsed + 1.0 / 24.0
		_emblem.queue_redraw()
		if _clock != null:
			_clock.text = "%02d:%02d" % [floori(_elapsed / 60.0), int(_elapsed) % 60]


## A friends server has no public queues. Its only exit is leave_requested.
func show_friends(joined: int, total: int, arena := "lake", teams := false, seat := -1, open_arena := false, doubles := false) -> void:
	var count := "%d / %d" % [joined, total]
	var map_name := Loc.t("Ranked duel") if doubles else Loc.t("Unranked")
	var hint := DraftView.arena_hint(arena)
	if not hint.is_empty():
		map_name = DraftView.arena_title(arena) + "     /     " + map_name
	if open_arena and not teams and total >= 4 and total <= Teams.LETTERS.length() and seat >= 0 and seat < joined:
		_open_room(joined, total, seat, count, map_name, hint)
		return
	if teams and seat < joined and RoundRules.team_leader(seat, total) >= 0:
		_team_room(joined, total, seat, count, map_name, hint)
		return
	_friends_total = total
	if state == "friends" and _team_seat < 0 and _open_seat < 0:
		_friends_count.text = count
		page.get_node("Arena").text = map_name
		page.get_node("ArenaHint").text = hint
		return
	ranked = false
	_party = true
	_begin("friends")
	_text("Title", Loc.t("Last wizard standing"), 800, 101, 1350, 78, 54, PAPER, true, true)
	_text("Arena", map_name, 800, 185, 1280, 41, 25, LILAC, true)
	_emblem = _seal(Vector2(800, 333), 82.0, LILAC, false, true)
	_text("Waiting", Loc.t("Waiting for friends"), 800, 448, 1260, 67, 39, PAPER, true)
	_friends_count = _text("FriendsCount", count, 800, 517, 510, 78, 53, GOLD, true)
	var tip := _text("ArenaHint", hint, 800, 599, 1340, 75, 25, SOFT)
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# (a system's CJK and Thai fallback faces can make the count taller than its box: the tip starts below what it took)
	tip.position.y = maxf(tip.position.y, _friends_count.get_rect().end.y + 4.0)
	_waiting_buttons()
	_focus_first()


func _waiting_buttons() -> void:
	_button("Leave", Loc.t("Leave") + "    [Esc]", 606, 737, 364, _leave)
	_button("Book", Loc.t("The Spellbook") + "    [B]", 994, 737, 364, open_book)


func show_coop(joined: int, total: int, arena: String, seat: int, difficulty: int) -> void:
	var map_name := DraftView.arena_title(arena) + "     /     " + CoopView.level_name(difficulty)
	_open_room(joined, total, seat, "%d / %d" % [joined, total], map_name, DraftView.arena_hint(arena), difficulty)


func _open_room(joined: int, total: int, seat: int, count: String, map_name: String, hint: String, difficulty := 0) -> void:
	var waiting := Loc.t("Preparing the arena") if joined == total else Loc.t("Waiting for friends")
	if state == "friends" and _open_seat == seat and _friends_total == total and difficulty == _coop_level:
		_friends_count.text = count
		page.get_node("Arena").text = map_name
		page.get_node("ArenaHint").text = hint
		page.get_node("Waiting").text = waiting
		_joined = joined
		for i in total:
			page.get_node("Seat%d" % i).modulate.a = 1.0 if i < joined else 0.35
		page.queue_redraw()
		return
	ranked = false
	_party = true
	_begin("friends")
	_open_seat = seat
	_coop_level = difficulty
	_friends_total = total
	_joined = joined
	_text("Title", Loc.t("Co-op") if difficulty else Loc.t("Deathmatch"), 800, 95, 1350, 78, 54, PAPER, true, true)
	_text("Arena", map_name, 800, 172, 1280, 37, 25, GOLD, true)
	if difficulty:
		_text("Rules", Loc.t("Survive 10 waves"), 800, 210, 1280, 35, 23, SOFT)
		for wave: int in [5, 10]:
			var x := 470 if wave == 5 else 1130
			_text("Wave%d" % wave, Loc.t("Wave %d") % wave, x, 268, 412, 39, 22, LILAC, true)
			_text("Boss%d" % wave, CoopView.boss_name(wave), x, 304, 412, 45, 29, PAPER, true)
	else:
		var goal := Loc.t("First to %d points") % Tuning.i("open.score_target")
		_text("Rules", goal + "     ·     " + Teams.time_text(Tuning.f("open.match_s")), 800, 210, 1280, 35, 23, SOFT)
		_text("Knockout", Loc.t("Knockout +%d") % Tuning.i("open.ko_points"), 470, 286, 412, 50, 26, PAPER, true)
		_text("Hands", Loc.t("Both hands severed +%d") % Tuning.i("open.hands_points"), 1130, 286, 412, 50, 26, PAPER, true)
	_emblem = _seal(Vector2(800, 311), 49.0, LILAC, false, true)
	_text("Waiting", waiting, 800, 374, 1140, 40, 25, PAPER, true)
	_friends_count = _text("FriendsCount", count, 800, 414, 305, 54, 36, GOLD, true)
	for i in total:
		var cx := _open_x(i)
		var badge := _text("Seat%d" % i, Teams.LETTERS[i], cx, 479, 60, 56, 32, SEA if i == seat else PAPER, true)
		badge.modulate.a = 1.0 if i < joined else 0.35
		if i == seat:
			_text("You", Loc.t("You"), cx, 542, 145, 36, 21, SEA, true)
	if difficulty:
		_text("Respawn", Loc.t("Fallen allies return after each wave."), 800, 582, 1330, 48, 27, PAPER, true)
		_text("Wipe", Loc.t("If everyone falls, the run ends."), 800, 631, 1340, 44, 24, SEA)
	else:
		var delay := Loc.t("Respawn in %d s") % Tuning.i("open.respawn_s")
		var protection := Loc.t("Protected for %d s") % Tuning.i("open.protection_s")
		_text("Respawn", delay + "     ·     " + protection, 800, 582, 1330, 48, 27, PAPER, true)
		_text("Protection", Loc.t("Drawing ends protection."), 800, 631, 1340, 44, 24, SEA)
	_text("ArenaHint", hint, 800, 676, 1340, 48, 23, GOLD)
	_waiting_buttons()
	_focus_first()


func _open_x(i: int) -> int:
	return 800 + 75 * (2 * i - _friends_total + 1)


func show_coop_result(won: bool, cleared: int, difficulty: int, cancelled := false) -> void:
	ranked = false
	_party = true
	_begin("standings")
	var mode := Loc.t("Co-op") + "     /     " + CoopView.level_name(difficulty)
	var outcome := Loc.t("Victory") if won else Loc.t("Defeat")
	var tint := SEA if won else ROSE
	if cancelled:
		outcome = Loc.t("Match cancelled")
		tint = PAPER
	_text("Mode", mode, 800, 100, 1280, 44, 28, LILAC, true)
	_text("Outcome", outcome, 800, 146, 1240, 100, 71, tint, true, true)
	_seal(Vector2(800, 379), 90.0, tint, won)
	if not cancelled:
		_text("Cleared", Loc.t("Waves cleared"), 800, 498, 1200, 49, 30, SOFT, true)
		_text("Score", "%d / 10" % cleared, 800, 542, 580, 109, 78, GOLD, true, true)
	_button("Again", Loc.t("Play again"), 577, 734, 396, _join_party, true)
	_button("Leave", Loc.t("Leave") + "    [Esc]", 1023, 734, 396, _leave)
	_focus_first()


func _team_room(joined: int, total: int, seat: int, count: String, map_name: String, map_hint: String) -> void:
	var waiting := Loc.t("Preparing the arena") if joined == total else Loc.t("Waiting for friends")
	# Seats may shift if someone exits before the room fills.
	if state == "friends" and _team_seat == seat and _friends_total == total:
		_friends_count.text = count
		page.get_node("Arena").text = map_name
		page.get_node("ArenaHint").text = map_hint
		page.get_node("Waiting").text = waiting
		_joined = joined
		for i in total:
			page.get_node("Seat%d" % i).modulate.a = 1.0 if i < joined else 0.35
		page.queue_redraw()
		return
	ranked = false
	_party = false
	_begin("friends")
	_team_seat = seat
	_friends_total = total
	_joined = joined
	_text("Title", Teams.title(total), 800, 95, 1350, 78, 54, PAPER, true, true)
	var duration := Loc.t("%d seconds per round") % Tuning.i("teams.round_s")
	_text("Arena", map_name, 800, 174, 1280, 37, 25, GOLD, true)
	_text("Rules", Loc.t("Best of three") + "     ·     " + duration, 800, 211, 1280, 35, 22, SOFT)
	_emblem = _seal(Vector2(800, 351), 65.0, GOLD, false)
	_text("Waiting", waiting, 800, 438, 326, 44, 25, PAPER, true)
	_friends_count = _text("FriendsCount", count, 800, 482, 302, 60, 42, GOLD, true)
	_team_labels()
	var hint := Loc.t("Cast one glyph each at the same spot within %s s. The second spell combines both.") % str(Tuning.f("teams.shared_s"))
	_text("Shared", hint, 800, 561, 1360, 57, 27, PAPER, true)
	var warning := Loc.t("Friendly fire deals %d%% damage.") % roundi(Tuning.f("teams.friendly_damage") * 100)
	_text("Friendly", warning, 800, 614, 1340, 48, 24, ROSE)
	_text("ArenaHint", map_hint, 800, 668, 1340, 48, 23, GOLD)
	_waiting_buttons()
	_focus_first()


## Keep badges and their drawn insignia on the same centres in both layouts.
func _badge_x(side: int, member: int) -> int:
	var members := _friends_total >> 1
	var half_step := 69 if members == 3 else 97
	return SIDE_X[side] + half_step * (2 * member - members + 1)


func _team_labels() -> void:
	for side in 2:
		var x: int = SIDE_X[side]
		var captain := Teams.leader(_team_seat, side, _friends_total)
		var nameplate := Loc.t("Your team") if side == 0 else Loc.t("Opponents")
		_text("Team%d" % side, nameplate, x, 296, 398, 50, 32, Teams.ALLY if side == 0 else Teams.FOE, true)
		for j in (_friends_total >> 1):
			var i := captain + j
			var cx := _badge_x(side, j)
			if j > 0:
				var mid := (cx + _badge_x(side, j - 1)) >> 1
				_text("Plus%d" % i, "+", mid, 363, 54, 64, 33, GOLD)
			var badge := _text("Seat%d" % i, Teams.LETTERS[i], cx, 363, 60, 64, 37, PAPER, true)
			badge.modulate.a = 1.0 if i < _joined else 0.35
			if i == _team_seat:
				_text("You", Loc.t("You"), cx, 433, 172, 37, 21, Teams.ALLY, true)


func _team_folios() -> void:
	for side in 2:
		var x: int = SIDE_X[side]
		var captain := Teams.leader(_team_seat, side, _friends_total)
		var tint := Teams.ALLY if side == 0 else Teams.FOE
		_folio(Rect2(x - 235, 273, 470, 336 if state == "standings" else 224), tint)
		if state == "standings":
			_rule(x, 480, 365, tint)
		for j in (_friends_total >> 1):
			Teams.mark(page, Vector2(_badge_x(side, j), 395), 32, side == 0, captain + j >= _joined)


func show_standings(score: Array, seat: int, winner: int, reason: String, teams := false, open_arena := false) -> void:
	ranked = false
	_party = not teams
	_begin("standings")
	if teams:
		_team_seat = seat
		_friends_total = score.size()
		_joined = _friends_total
	var mode := Teams.title(_friends_total) if teams else Loc.t("Last wizard standing")
	if open_arena:
		mode = Loc.t("Deathmatch")
	_text("Mode", mode, 800, 99, 1310, 47, 28, LILAC, true)
	var won := winner == Teams.leader(seat, 0, _friends_total) if teams else winner == seat
	var title := Loc.t("Match cancelled") if winner == -2 else Loc.t("Draw")
	if winner >= 0:
		title = Loc.t("Victory") if won else Loc.t("Defeat")
	var ink := PAPER if winner < 0 else (SEA if won else ROSE)
	_text("Outcome", title, 800, 147, 1240, 101, 71, ink, true, true)
	if teams:
		_team_labels()
		_seal(Vector2(800, 407), 68.0, ink, winner >= 0)
		for side in 2:
			var captain := Teams.leader(seat, side, _friends_total)
			var value := str(int(score[captain])) if captain < score.size() else "–"
			_text("Score%d" % side, value, SIDE_X[side], 484, 286, 110, 79, GOLD if captain == winner else PAPER, true, true)
		if winner >= 0:
			_text("Winner", Loc.t("Winner"), 800, 492, 285, 43, 27, GOLD, true)
			_text("WinningPair", Teams.lineup(winner, _friends_total), 800, 531, 285, 42, 29, PAPER, true)
	elif open_arena:
		_open_scores(score, seat, winner)
	else:
		_solo_scores(score, seat, winner)
	var detail := Loc.t(reason) if reason != "" else ""
	_text("Reason", detail if detail != title else "", 800, 614, 1210, 56, 26, SOFT)
	_button("Again", Loc.t("Play again"), 577, 734, 396, _join_party, true)
	_button("Leave", Loc.t("Leave") + "    [Esc]", 1023, 734, 396, _leave)
	_focus_first()


func _open_scores(score: Array, seat: int, winner: int) -> void:
	var order := Teams.score_order(score)
	# Departed players keep their scores but cannot win at the time limit.
	# Give the referee's winner the first card even in that case.
	if winner >= 0 and winner < score.size():
		order.erase(winner)
		order.push_front(winner)
	var rows := (order.size() + 1) >> 1
	for index in order.size():
		var i: int = order[index]
		var x := 475 if index < rows else 1125
		var y := 442 + (2 * (index % rows) - rows + 1) * 42
		var card := Panel.new()
		var tint := GOLD if i == winner else (SEA if i == seat else DULL)
		card.add_theme_stylebox_override("panel", _box(SLATE.lerp(tint, 0.055), tint, 2 if i == winner else 1))
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		page.add_child(card)
		card.position = Vector2(x - 304, y - 36)
		card.size = Vector2(608, 72)
		_text("Seat%d" % i, Teams.LETTERS[i], x - 239, y - 27, 70, 54, 34, SEA if i == seat else PAPER, true)
		if i == seat:
			_text("You", Loc.t("You"), x - 108, y - 20, 170, 40, 23, SEA, true)
		if i == winner:
			_text("Winner", Loc.t("Winner"), x + 82, y - 20, 188, 40, 23, GOLD, true)
		_text("Score%d" % i, str(score[i]), x + 239, y - 29, 101, 58, 36, GOLD if i == winner else PAPER, true)


func _solo_scores(score: Array, seat: int, winner: int) -> void:
	var count := score.size() if score.size() in [3, 4] else clampi(_friends_total, 3, 4)
	for i in count:
		var x := 800 + 172 * (2 * i - count + 1)
		var card := Panel.new()
		var tint := GOLD if i == winner else (SEA if i == seat else DULL)
		card.add_theme_stylebox_override("panel", _box(SLATE.lerp(tint, 0.055), tint, 3 if i == winner else 1))
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		page.add_child(card)
		card.position = Vector2(x - 151, 296)
		card.size = Vector2(302, 291)
		var nameplate := Teams.LETTERS.substr(i, 1)
		if seat == i:
			nameplate += "    /    " + Loc.t("You")
		_text("Seat%d" % i, nameplate, x, 327, 273, 50, 32, SEA if seat == i else PAPER, true)
		var value := str(int(score[i])) if i < score.size() else "–"
		_text("Score%d" % i, value, x, 379, 286, 121, 86, GOLD if i == winner else PAPER, true, true)
		if i == winner:
			_text("Winner", Loc.t("Winner"), x, 505, 274, 48, 28, GOLD, true)


func show_result(profile: Dictionary, won: int, score: Array, delta: float, is_ranked: bool, reason: String, party := false, doubles := false, scrolls := 0) -> void:
	_doubles = doubles
	_profile = profile.duplicate(true)
	ranked = is_ranked
	_party = party and not ranked
	_begin("result")
	var outcome := Loc.t("Match cancelled") if won == -2 else Loc.t("Draw")
	if won in [0, 1]:
		outcome = Loc.t("Victory") if won == 1 else Loc.t("Defeat")
	var ink := SEA if won == 1 else (ROSE if won == 0 else PAPER)
	_text("Mode", _mode(), 800, 97, 1120, 46, 26, SOFT, true)
	_text("Outcome", outcome, 800, 146, 1200, 100, 72, ink, true, true)
	for i in 2:
		var x := 542 if i == 0 else 1058
		var col := SEA if i == 0 else GOLD
		var label := Loc.t("You") if i == 0 else Loc.t("Opponent")
		if doubles:
			label = Loc.t("Your team") if i == 0 else Loc.t("Opponents")
		_text("Seat%d" % i, label, x, 307, 325, 44, 27, col, true)
		_text("Score%d" % i, str(int(score[i])) if i < score.size() else "–", x, 351, 330, 132, 100, PAPER, true, true)
	_seal(Vector2(800, 392), 73.0, ink, ranked, _party)
	var detail := Loc.t(reason) if reason != "" else ""
	_text("Reason", detail if detail != outcome else "", 800, 501, 1210, 53, 26, SOFT)
	if ranked and won != -2:
		_text("Standing", _rating(doubles), 800, 567, 1220, 59, 37, PAPER, true)
		var colour := SEA if delta > 0.0 else (ROSE if delta < 0.0 else SOFT)
		_text("Delta", "Glicko-2     %+.1f" % delta, 800 if scrolls == 0 else 565, 624, 444, 47, 26, colour, true)
		if scrolls > 0:
			_text("RankScrolls", Loc.t("The Spellbook") + "    ·    " + Loc.t("Ink scrolls") + "   +%d" % scrolls, 1030, 624, 478, 47, 26, GOLD, true)
	elif _party:
		_text("Unranked", Loc.t("Unranked"), 800, 580, 1250, 58, 33, LILAC, true)
	elif not ranked:
		_text("Wins", _wins() + "     /     " + Loc.t("Duels played") + "    " + str(int(_profile.get("games", 0))),
			800, 580, 1250, 58, 33, SEA, true)
	_button("Again", Loc.t("Duel again"), 577, 727, 396, _join_doubles if doubles else (_join_party if _party else _join.bind(ranked)), true, ranked and not _eligible())
	_button("Lobby", Loc.t("Return to lobby") + "    [Esc]", 1023, 727, 396, _back)
	_focus_first()


func _lock() -> void:
	_blocked = true
	for b in _buttons:
		b.disabled = true


func _join(value: bool) -> void:
	if not visible or _blocked or (value and not _eligible()):
		return
	_lock()
	join_requested.emit(value)


func _join_doubles() -> void:
	if visible and not _blocked and _eligible() and _profile.has("doubles"):
		_lock()
		doubles_requested.emit()


func _join_party() -> void:
	if visible and not _blocked:
		_lock()
		party_requested.emit()


func _cancel() -> void:
	if visible and not _blocked:
		_lock()
		cancel_requested.emit()


func _back() -> void:
	if visible and not _blocked:
		show_lobby(_profile)


func _leave() -> void:
	if visible and not _blocked:
		_lock()
		leave_requested.emit()


func _input(ev: InputEvent) -> void:
	if ev is InputEventJoypadButton and ev.pressed and ev.button_index == JOY_BUTTON_B and is_instance_valid(_desk):
		close_book()
		get_viewport().set_input_as_handled()
		return
	if not visible or _blocked or not ev is InputEventKey or not ev.pressed or ev.echo:
		return
	if _book_key(ev):
		return
	var code: Key = ev.physical_keycode if ev.physical_keycode != KEY_NONE else ev.keycode
	if code == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		match state:
			"queue": _cancel()
			"result": _back()
			_: _leave()
	elif state == "lobby" and code in [KEY_1, KEY_2, KEY_3, KEY_4]:
		get_viewport().set_input_as_handled()
		if code == KEY_4:
			_join_doubles()
		elif code == KEY_3:
			_join_party()
		else:
			_join(code == KEY_2)
	elif code in [KEY_RIGHT, KEY_LEFT, KEY_UP, KEY_DOWN, KEY_TAB]:
		get_viewport().set_input_as_handled()
		var backwards: bool = code in [KEY_LEFT, KEY_UP] or (code == KEY_TAB and ev.shift_pressed)
		var at := _buttons.find(get_viewport().gui_get_focus_owner())
		_buttons[posmod(at + (-1 if backwards else 1), _buttons.size())].grab_focus()
	elif code in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
		var focused := get_viewport().gui_get_focus_owner()
		if focused in _buttons:
			get_viewport().set_input_as_handled()
			focused.emit_signal("pressed")

# A double-ruled folio. The corner engraving, seal and inlaid stars use the
# same pair of compass points as the insignia on the three doors.
func _lozenge(c: Control, mid: Vector2, r: float, col: Color) -> void:
	c.draw_colored_polygon([mid + Vector2.UP * r, mid + Vector2.RIGHT * r * 0.65,
		mid + Vector2.DOWN * r, mid + Vector2.LEFT * r * 0.65], col)


func _rule(x: float, y: float, length: float, col: Color) -> void:
	var m := Vector2(x,y)
	for side in [-1.0, 1.0]:
		page.draw_line(m + Vector2(side * 16,0), m + Vector2(side * length * 0.5,0), Color(col, 0.53), 1.3, true)
		_lozenge(page, m + Vector2(side * length * 0.5, 0), 4, col)
	_lozenge(page, m, 7.5, col)


func _folio(rect: Rect2, tint: Color) -> void:
	page.draw_style_box(_box(Color("0a121e"), Color(tint, 0.25)), rect.grow(6))
	page.draw_style_box(_box(SLATE.lerp(tint, 0.027), Color(tint, 0.7)), rect)
	page.draw_rect(rect.grow(-8), Color(tint, 0.2), false, 1.0)
	for x in [1, -1]:
		for y in [1, -1]:
			var corner := rect.get_center() - rect.size * 0.5 * Vector2(x, y)
			page.draw_polyline([corner + Vector2(x * 45, 0), corner + Vector2(x * 20, y * 20),
				corner + Vector2(0, y * 45)], Color(tint, 0.72), 1.5, true)
			_lozenge(page, corner + Vector2(x * 14, y * 14), 5.0, tint)


func _draw_ledger() -> void:
	var mid := SIZE * 0.5
	for i in 12:
		page.draw_circle(mid, 860 - i * 45, Color("38566c", 0.023))
	for r in [508.0, 534.0, 738.0, 744.0]:
		page.draw_arc(mid, r, 0, TAU, 200, Color(GOLD, 0.095), 1.2, true)
	for i in 128:
		var dir := Vector2.from_angle(TAU * i / 128)
		page.draw_line(mid + dir * 534, mid + dir * (550 if i % 4 else 567), Color(GOLD, 0.2), 1.3, true)
	for i in 46:
		# Fixed positions keep the constellation still while the seal turns.
		var star := Vector2(27 + (i * 197) % 1546, 46 + (i * 593) % 805)
		_lozenge(page, star, 1.3 + (i % 5) * 0.8, Color(PAPER, 0.25))
	for center in [406, 1194]:
		_rule(center, 72, 590, GOLD)
	_rule(800, 852, 1378, GOLD)
	if _team_seat >= 0:
		_team_folios()
	elif _open_seat >= 0:
		for i in _friends_total:
			var at := Vector2(_open_x(i), 507)
			var tint := SEA if i == _open_seat else (GOLD if i < _joined else DULL)
			page.draw_circle(at, 31, SLATE)
			page.draw_arc(at, 31, 0, TAU, 36, Color(tint, 1.0 if i < _joined else 0.35), 2.5, true)
	match state:
		"lobby":
			for i in 3:
				var x: int = [CASUAL_X, RANKED_X, PARTY_X][i]
				var col: Color = [SEA, GOLD, LILAC][i]
				_folio(Rect2(x - 230, 232, 460, 490), col)
				_rule(x, 577, 336, col)
			if _eligible() and int(_profile.get("placements", 0)) < 5:
				for i in 5:
					var p := Vector2(RANKED_X + 30 * (i - 2), 577)
					page.draw_circle(p, 12, SLATE)
					_lozenge(page, p, 9, GOLD)
					if i >= int(_profile.get("placements", 0)):
						_lozenge(page, p, 6, INK)
		"result":
			_folio(Rect2(305, 271, 990, 224), GOLD)
			_rule(800, 692, 808, GOLD)
		_:
			if _team_seat < 0 and _open_seat < 0:
				_rule(800, 695, 750, GOLD)


func _seal(center: Vector2, radius: float, col: Color, crown: bool, orbit := false) -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(c)
	c.position = center
	c.scale = Vector2.ONE * radius / 100.0
	c.draw.connect(_draw_seal.bind(c, col, crown, orbit))
	return c


func _draw_seal(c: Control, col: Color, crown: bool, orbit: bool) -> void:
	var z := Vector2.ZERO
	var angle := _elapsed * 0.45
	for i in 8:
		c.draw_circle(z, 126 - i * 5, Color(col, 0.018))
	c.draw_circle(z, 93, NIGHT, true, -1.0, true)
	for radius in [70, 79, 92]:
		c.draw_arc(z, radius, 0, TAU, 100, Color(col, 0.67), 1.5, true)
	for i in 48:
		var direction := Vector2.from_angle(TAU * i / 48 + angle)
		c.draw_line(direction * 82, direction * 87, Color(col, 0.6), 1.5, true)
		if i % 6 == 0:
			_lozenge(c, direction * 92, 7, PAPER)
	for j in 4:
		var a := j * PI * 0.5 - angle
		c.draw_arc(z, 100, a + 0.12, a + PI * 0.5 - 0.12, 30, col, 2.2, true)
	for side in [-1.0, 1.0]:
		for i in 3:
			var wing := Vector2(107 + i * 9, i * 10)
			var tip := Vector2(193 - i * 20, -26 + i * 18)
			var mirror := Vector2(side, 1)
			c.draw_polyline([wing * mirror, (wing + Vector2(23, 0)) * mirror,
				tip * mirror, (wing + Vector2(11, 6)) * mirror], Color(col, 0.64), 1.7, true)
			_lozenge(c, tip * mirror, 3.5, col)
	# An open grimoire below the emblem of the chosen mode.
	var book := PackedVector2Array([Vector2(-47, 21), Vector2(-22, 23), Vector2(0, 34),
		Vector2(22, 23), Vector2(47, 21), Vector2(47, 32), Vector2(22, 36),
		Vector2(0, 46), Vector2(-22, 36), Vector2(-47, 32), Vector2(-47, 21)])
	c.draw_polyline(book, col, 3, true)
	if crown:
		c.draw_polyline([Vector2(-26, 9), Vector2(-40, -30), Vector2(-14, -12),
			Vector2(0, -44), Vector2(14, -12), Vector2(40, -30), Vector2(26, 9),
			Vector2(0, 16), Vector2(-26, 9)], col, 4, true)
		_lozenge(c, Vector2(0, -48), 8, PAPER)
		_lozenge(c, Vector2(0, -3), 9, GOLD)
	elif orbit:
		var focus := Vector2(0, -15)
		_lozenge(c, focus, 14, PAPER)
		for i in 2:
			var path := PackedVector2Array()
			for j in 49:
				var offset := Vector2.from_angle(TAU * j / 48) * Vector2(47, 17)
				path.append(focus + offset.rotated(-0.55 if i == 0 else 0.55))
			c.draw_polyline(path, col, 3, true)
			_lozenge(c, path[posmod(24 * i + int(angle * 24), 48)], 7, GOLD)
	else:
		for side in [-1, 1]:
			c.draw_line(Vector2(-28 * side, 15), Vector2(30 * side, -38), col, 4.5, true)
			_lozenge(c, Vector2(36 * side, -44), 8.0, PAPER)
		_lozenge(c, Vector2(0, -46), 12.0, GOLD)
