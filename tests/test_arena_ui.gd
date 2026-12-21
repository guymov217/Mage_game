extends Node
## The server selects one arena per match. Only local training gets a picker.
const Draft := preload("res://scripts/duel/draft_view.gd")
const Hall := preload("res://scripts/duel/league/queue_view.gd")
const Arenas := preload("res://scripts/duel/duel_arenas.gd")
var t


func _key(code: Key) -> void:
	for down in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = code
		ev.pressed = down
		get_viewport().push_input(ev)
	await get_tree().process_frame


func _click(button: Button) -> void:
	var point := button.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = point
	get_viewport().push_input(motion, true)
	for down in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.position = point
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = down
		get_viewport().push_input(ev, true)
	await get_tree().process_frame


func test_network_arena_is_visible_and_fixed_through_reveal() -> void:
	var view := Draft.open(self, 1, "library") as Draft
	var title := view.page.get_node("Arena") as Label
	t.check(title.visible and Loc.t("Great Library").to_upper() in title.text, "the actual arena is announced before the ban")
	await _key(KEY_LEFT)
	await _key(KEY_1)
	await _key(KEY_ENTER)
	await _key(KEY_RIGHT)
	t.check(view.locked and title.visible and not view.page.has_node("ArenaTabs"), "network arena cannot be changed locally")
	view.show_result(["water", "fire"])
	t.check(view.revealed and view.arena == "library" and title.visible, "arena persists through simultaneous reveal")
	view.queue_free()
	await get_tree().process_frame
	var old := Draft.open(self, 0) as Draft
	t.check(Loc.t("Courtyard").to_upper() in old.page.get_node("Arena").text, "older callers keep the courtyard")
	old.queue_free()
	await get_tree().process_frame


func test_training_tabs_keyboard_mouse_and_lock() -> void:
	var view := Draft.open(self, 0, "library") as Draft
	view.offer_arenas(["courtyard", "library", "lake", "library", "unknown"])
	await get_tree().process_frame
	var tabs := view.page.get_node("ArenaTabs") as Control
	t.check(tabs.visible and not tabs.has_node("unknown") and view.arena == "library", "only offered, recognised maps")
	await _key(KEY_RIGHT)
	t.eq(view.arena, "lake", "advance one map")
	await _key(KEY_RIGHT)
	t.eq(view.arena, "courtyard", "wrap without duplicates")
	await _click(tabs.get_node("library") as Button)
	t.eq(view.arena, "library", "click selects the named arena")
	t.check(view.selection == "" and view.submit.disabled, "arena choice does not ban a school")
	await _key(KEY_2)
	await _key(KEY_RIGHT)
	var locked := []
	view.chosen.connect(func(school: String): locked.append([view.arena, school]))
	await _key(KEY_ENTER)
	await _key(KEY_LEFT)
	t.eq(locked, [["lake", view.schools[1]]], "caller reads the chosen arena at confirmation")
	t.check(view.arena == "lake" and not tabs.visible, "choice locked")
	var title := view.page.get_node("Arena") as Label
	t.check(title.visible and Loc.t("Frozen Lake").to_upper() in title.text, "selected map replaces the controls")
	view.queue_free()
	await get_tree().process_frame
	var all_maps := Draft.open(self, 0) as Draft
	all_maps.offer_arenas(Arenas.CASUAL)
	await get_tree().process_frame
	var row := all_maps.page.get_node("ArenaTabs") as Control
	for child: Button in row.get_children():
		var start := row.position.x + child.position.x
		t.check(start >= 0 and start + child.size.x <= all_maps.page.size.x, "every map and both arrows fit")
	await _key(KEY_LEFT)
	t.eq(all_maps.arena, "graveyard", "wrap to the last of six maps")
	for id: String in ["alchemy_lab", "greenhouse", "graveyard"]:
		await _click(row.get_node(id) as Button)
		t.eq(all_maps.arena, id, "choose " + id)
		t.eq(all_maps.page.get_node("ArenaHint").text, Draft.arena_hint(id), "tip follows map selection")
	all_maps.queue_free()
	await get_tree().process_frame


func test_hall_uses_the_server_pool_in_order_in_both_queues() -> void:
	var hall := Hall.open(self) as Hall
	hall.show_lobby({"arenas": ["invalid", 14, null]})
	t.check(not hall.page.has_node("Arenas"), "no invented rotation")
	var p := {"arenas": ["library", "courtyard", "library", "unknown"], "eligible": true}
	hall.show_lobby(p)
	await get_tree().process_frame
	var caption := hall.page.get_node("Arenas") as Label
	var line := caption.text
	t.check(line.count(Loc.t("Great Library")) == 1 and line.count(Loc.t("Courtyard")) == 1, "deduplicated arena list")
	t.check(line.find(Loc.t("Great Library")) < line.find(Loc.t("Courtyard")) and Loc.t("Frozen Lake") not in line and "unknown" not in line,
			"server order, only participating maps")
	t.check(caption.get_rect().end.y < hall.page.get_node("Leave").position.y, "clear of the exit button")
	for ranked in [false, true]:
		hall.show_queue(ranked, 2, 11)
		hall.show_queue(ranked, 1, 11)
		t.eq(hall.page.get_node("Arenas").text, line, "rotation remains visible while waiting")
	p.arenas = PackedStringArray(["lake"])
	hall.show_lobby(p)
	t.check(Loc.t("Frozen Lake") in hall.page.get_node("Arenas").text, "an explicitly offered lake can appear")
	p.arenas = ["courtyard", "library", "lake"]
	p.ranked_arenas = ["courtyard", "library"]
	hall.show_lobby(p)
	await get_tree().process_frame
	var casual := hall.page.get_node("CasualArenas") as Label
	var ranked_maps := hall.page.get_node("RankedArenas") as Label
	t.check(Loc.t("Frozen Lake") in casual.text and Loc.t("Frozen Lake") not in ranked_maps.text, "lake remains casual")
	t.check(Loc.t("Great Library") in ranked_maps.text, "ranked pool includes the library")
	t.check(casual.position.y > hall.page.get_node("Casual").get_rect().end.y, "map names sit below the button")
	hall.show_queue(true, 1)
	t.check(Loc.t("Frozen Lake") not in hall.page.get_node("Arenas").text, "queued player sees only the ranked list")
	hall.show_queue(false, 1)
	t.check(Loc.t("Frozen Lake") in hall.page.get_node("Arenas").text, "casual queue includes all three arenas")
	hall.queue_free()
	await get_tree().process_frame


func test_arena_labels_use_the_active_language() -> void:
	var previous := Loc.code()
	Loc.apply("de")
	t.eq(Draft.arena_title("library"), "Große Bibliothek", "translated library")
	Loc.apply("ja")
	t.eq(Draft.arena_title("lake"), "氷結湖", "translated lake")
	var hall := Hall.open(self) as Hall
	for lang: Array in Loc.LANGS:
		Loc.apply(lang[0])
		hall.show_lobby({"arenas": Arenas.CASUAL, "ranked_arenas": Arenas.RANKED})
		var label := hall.page.get_node("CasualArenas") as Label
		var font := label.get_theme_font("font")
		var px := label.get_theme_font_size("font_size")
		for line in label.text.split("\n"):
			t.check(font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x <= label.size.x, "map row fits " + lang[0])
		for id: String in ["alchemy_lab", "greenhouse", "graveyard"]:
			t.check(Draft.arena_title(id) in label.text and not Draft.arena_hint(id).is_empty(), "map and tip " + id)
		t.check(str(roundi(Tuning.f("relics.fog_m"))) in Draft.arena_hint("graveyard"), "fog range in " + lang[0])
		await get_tree().process_frame
	hall.queue_free()
	await get_tree().process_frame
	Loc.apply(previous)
	t.eq(Draft.arena_title("unrecognised"), "", "never print a peer-supplied name")


func test_party_is_an_independent_queue_for_any_player() -> void:
	var hall := Hall.open(self) as Hall
	var requests := []
	hall.party_requested.connect(func(): requests.append("party"))
	hall.join_requested.connect(func(ranked: bool): requests.append("ranked" if ranked else "casual"))
	var profile := {"eligible": false, "games": 1, "wins": 1,
		"arenas": ["courtyard", "library", "lake"], "ranked_arenas": ["courtyard", "library"]}
	hall.show_lobby(profile)
	await get_tree().process_frame
	var page := hall.page
	var party := page.get_node("Party") as Button
	t.check(not party.disabled and "[3]" in party.text and page.get_node("Ranked").disabled, "party is open before eligibility")
	t.check("45" in page.get_node("PartyTime").text and "90" in page.get_node("RankedTime").text
		and "90" in page.get_node("CasualTime").text, "the doors announce the correct round duration")
	t.check(page.get_node("PartyTitle").text == Loc.t("Party duel") and page.get_node("Unranked").text == Loc.t("Unranked"),
		"party clearly marked unranked")
	t.eq(page.get_node("PartyArenas").text, page.get_node("CasualArenas").text, "all ordinary maps can host events")
	t.check(party.position.x > page.get_node("Ranked").get_rect().end.x, "separate action beside ranked")
	await _key(KEY_3)
	await _key(KEY_1)
	t.eq(requests, ["party"], "party shortcut locks the request without a casual join")
	hall.show_queue(false, 3, 1)
	var old_clock := page.get_node("Clock")
	hall.show_queue(false, 2, 1, true)
	var clock := page.get_node("Clock")
	hall.show_queue(false, 1, 1, true)
	t.check(page.get_node("Title").text == Loc.t("Party duel") and Loc.t("Frozen Lake") in page.get_node("Arenas").text,
		"current queue and its arenas")
	t.check(old_clock != clock and clock == page.get_node("Clock"), "only a change of mode resets the timer")
	t.check(not page.has_node("Pool") and not page.has_node("PrivateRoom"), "no casual grouping in party")
	var events: String = page.get_node("EventTypes").text
	t.check(Loc.t("Gravity pull") in events and Loc.t("Sky launch") in events and Loc.t("Repulsion") in events,
		"event names match the combat warnings")
	hall.show_result(profile, 1, [2, 1], 0.0, false, "", true)
	await get_tree().process_frame
	t.eq(page.get_node("Mode").text, Loc.t("Party duel"), "party remains identified on the score screen")
	t.check(not page.has_node("Wins") and not page.has_node("Delta") and not page.has_node("Standing"),
		"neither ranked nor ordinary progress on party results")
	await _key(KEY_ENTER)
	t.eq(requests, ["party", "party"], "requeue preserves party")
	hall.show_lobby(profile)
	await get_tree().process_frame
	await _click(page.get_node("Party"))
	t.eq(requests, ["party", "party", "party"], "mouse joins party independently")
	hall.show_queue(false, 1, 1)
	t.check(page.has_node("Pool") and not page.has_node("EventTypes"), "ordinary queue restores newcomer details")
	hall.queue_free()
	await get_tree().process_frame


func test_draft_keeps_the_mode_beside_the_arena() -> void:
	for party in [true, false]:
		var view := Draft.open(self, 0, "library", party, not party) as Draft
		var mode := Loc.t("Party duel") if party else Loc.t("Ranked duel")
		var title := view.page.get_node("Arena") as Label
		var before := title.text
		t.check(mode.to_upper() in before and Loc.t("Great Library").to_upper() in before, "mode and map before picks")
		view.show_result(["water", "fire"])
		t.check(title.visible and title.text == before, "same mode and map after reveal")
		view.queue_free()
		await get_tree().process_frame


func test_friends_rooms_update_without_entering_the_public_queue() -> void:
	var hall := Hall.open(self) as Hall
	var page := hall.page
	var actions := []
	hall.join_requested.connect(func(_ranked: bool): actions.append("public"))
	hall.party_requested.connect(func(): actions.append("again"))
	hall.leave_requested.connect(func(): actions.append("leave"))
	hall.show_friends(1, 4)
	await get_tree().process_frame
	var count := page.get_node("FriendsCount") as Label
	t.check(count.text == "1 / 4" and Loc.t("Frozen Lake") in page.get_node("Arena").text, "waiting room count and arena")
	hall.show_friends(3, 4)
	t.check(count == page.get_node("FriendsCount") and count.text == "3 / 4", "update the same waiting room")
	await _key(KEY_1)
	await _key(KEY_2)
	await _key(KEY_3)
	t.check(actions.is_empty() and not page.has_node("Lobby"), "friends have no links to the duel queues")
	await _key(KEY_ESCAPE)
	await _key(KEY_ESCAPE)
	t.eq(actions, ["leave"], "one exit from waiting")
	hall.show_standings([0, 1, 2, 0], 3, 2, "")
	await get_tree().process_frame
	t.check(page.get_node("Seat3").text == "D    /    " + Loc.t("You") and page.get_node("Score3").text == "0", "seat D remains local")
	t.check(page.get_node("Winner").get_rect().get_center().x == page.get_node("Score2").get_rect().get_center().x
		and page.get_node("Score2").text == "2" and page.get_node("Outcome").text == Loc.t("Defeat"), "seat C is the winner")
	t.check(not page.has_node("Lobby") and not page.has_node("Delta") and not page.has_node("Wins"), "no route to league or profile progress")
	await _key(KEY_ENTER)
	await _key(KEY_1)
	t.eq(actions, ["leave", "again"], "replay sends one party request")
	hall.show_friends(2, 3)
	t.eq(page.get_node("FriendsCount").text, "2 / 3", "three-player room")
	hall.show_standings([1, 2, 0], 1, 1, "")
	await get_tree().process_frame
	t.check(not page.has_node("Seat3") and Loc.t("You") in page.get_node("Seat1").text
		and page.get_node("Outcome").text == Loc.t("Victory"), "three seats and local victory")
	await _click(page.get_node("Again"))
	hall.show_standings([1, 1, 1], 0, -1, "")
	t.check(page.get_node("Outcome").text == Loc.t("Draw") and not page.has_node("Winner"), "a draw has no winner")
	await _key(KEY_ESCAPE)
	hall.show_standings([0, 0, 0], 1, -2, "Opponent left")
	await get_tree().process_frame
	t.check(page.get_node("Outcome").text == Loc.t("Match cancelled") and page.get_node("Reason").text == Loc.t("Opponent left"),
		"cancellation and reason")
	await _click(page.get_node("Leave"))
	t.eq(actions, ["leave", "again", "again", "leave", "leave"], "play again and exit work with mouse and keyboard")
	hall.queue_free()
	await get_tree().process_frame


func test_friends_room_announces_the_host_map_and_its_cover() -> void:
	var hall := Hall.open(self) as Hall
	hall.show_friends(1, 3, "library")
	await get_tree().process_frame
	var page := hall.page
	var title := page.get_node("Arena") as Label
	var hint := page.get_node("ArenaHint") as Label
	var count := page.get_node("FriendsCount") as Label
	t.check(Loc.t("Great Library") in title.text and Loc.t("Frozen Lake") not in title.text, "host selected the library")
	t.eq(hint.text, Loc.t("Hide behind the shelves. Press Shift to dodge across an aisle."), "library tactics")
	t.check(hint.position.y > count.get_rect().end.y and hint.get_rect().end.y < page.get_node("Leave").position.y,
		"tip has its own space between player count and exit")
	hall.show_friends(2, 3, "library")
	t.check(count.text == "2 / 3" and Loc.t("Great Library") in title.text, "joining a seat preserves the host arena")
	hall.show_friends(2, 4, "lake")
	t.check(Loc.t("Frozen Lake") in title.text and Loc.t("Great Library") not in title.text, "live room update changes arena")
	t.eq(hint.text, Loc.t("Take cover behind pillars. Press Shift while moving to dodge."), "lake tactics")
	hall.show_friends(3, 4, "unrecognised")
	t.check("unrecognised" not in title.text and hint.text.is_empty(), "no stale tips or peer-supplied text")
	for total in [4, 6, 8]:
		for id: String in ["alchemy_lab", "greenhouse", "graveyard"]:
			hall.show_friends(2, total, id, total == 6, 1, total == 8)
			t.check(Draft.arena_title(id) in page.get_node("Arena").text, "map in room of %d" % total)
			t.eq(page.get_node("ArenaHint").text, Draft.arena_hint(id), "tip in room of %d" % total)
	hall.queue_free()
	await get_tree().process_frame
