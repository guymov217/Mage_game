extends Node
## The league owns the profile. The ledger issues intent only, once.
const View := preload("res://scripts/duel/league/queue_view.gd")
var t


func _profile(unlocked := false, played := 0) -> Dictionary:
	return {"eligible": unlocked, "lesson": unlocked, "wins": 11 if unlocked else 7, "games": 15,
		"placements": played, "rating": 1711.0, "rd": 110.0, "rank": "Scholar", "season": "2026 Q4"}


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


func _close(view: View) -> void:
	view.queue_free()
	await get_tree().process_frame


func test_deathmatch_hall_updates_and_winner_keeps_their_letter() -> void:
	var hall := View.open(self) as View
	hall.show_friends(6, 8, "lake", false, 5, true)
	var waiting := hall.page
	t.eq(waiting.get_node("FriendsCount").text, "6 / 8", "counts friends in the new mode")
	t.check(waiting.get_node("Seat7").modulate.a < 1.0, "empty seat is dimmed")
	t.eq(waiting.get_node("You").get_rect().get_center().x, waiting.get_node("Seat5").get_rect().get_center().x, "local seat")
	hall.show_friends(8, 8, "lake", false, 5, true)
	t.check(hall.page == waiting and waiting.get_node("Seat7").modulate.a == 1.0, "last friend joins in place")
	t.eq(waiting.get_node("Waiting").text, Loc.t("Preparing the arena"), "room full")
	hall.show_standings([3, 9, 4, 9, 13, 2, 10, 15], 7, 7, "", false, true)
	t.eq(hall.page.get_node("Outcome").text, Loc.t("Victory"), "local wizard wins")
	t.eq(hall.page.get_node("Seat7").text, "H", "still H at the top")
	t.check(hall.page.get_node("Seat7").position.y < hall.page.get_node("Seat4").position.y, "highest score first")
	t.eq(hall.page.get_node("Score7").text, "15", "points stay with the winner")
	hall.show_standings([8, 8, 0, 0], 1, -1, "", false, true)
	t.check(not hall.page.has_node("Winner") and not hall.page.has_node("Score7"), "draw resets standings")
	hall.show_friends(4, 4, "lake", false, 3, true)
	hall.show_friends(4, 4, "lake")
	t.eq(hall.page.get_node("Title").text, Loc.t("Last wizard standing"), "classic lobby restores its own rules")
	await _close(hall)


func test_deathmatch_instructions_fit_every_language() -> void:
	var previous := Loc.code()
	var hall := View.open(self) as View
	for lang: Array in Loc.LANGS:
		Loc.apply(lang[0])
		hall.show_friends(8, 8, "library", false, 7, true)
		await get_tree().process_frame
		for id: String in ["Title", "Rules", "Knockout", "Hands", "Respawn", "Protection"]:
			var label := hall.page.get_node(id) as Label
			var font := label.get_theme_font("font")
			var px := label.get_theme_font_size("font_size")
			t.check(font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x <= label.size.x, "%s fits %s" % [id, lang[0]])
		hall.show_standings([0, 0, 1, 2, 2, 5, 9, 10], 7, 7, "", false, true)
		t.eq(hall.page.get_node("Mode").text, Loc.t("Deathmatch"), "results in " + lang[0])
	await _close(hall)
	Loc.apply(previous)


func test_lobby_requires_server_eligibility_and_only_emits_once() -> void:
	var view := View.open(self) as View
	var joins := []
	view.join_requested.connect(func(choice: bool): joins.append(choice))
	var p := _profile()
	view.show_lobby(p)
	await get_tree().process_frame
	t.check(view.page.get_node("Ranked").disabled and "7 / 10" in view.page.get_node("NeedWins").text, "visible progress and locked button")
	t.check("0 / 1" in view.page.get_node("Course").text, "missing first lesson")
	await _key(KEY_2)
	p.lesson = true
	p.wins = 11
	view.show_lobby(p)
	await _key(KEY_2)
	t.check(joins.is_empty(), "local progress cannot overrule the server")
	await _key(KEY_ENTER)
	await _key(KEY_1)
	t.eq(joins, [false], "Enter on the focused casual button, no duplicate request")
	view.show_lobby(_profile(true, 2))
	await get_tree().process_frame
	t.check(not view.page.get_node("Ranked").disabled and "2 / 5" in view.page.get_node("Standing").text, "server unlocked placements")
	await _key(KEY_RIGHT)
	await _key(KEY_ENTER)
	t.eq(joins, [false, true], "keyboard navigation to ranked")
	await _close(view)


func test_queue_updates_cancel_and_hidden_input() -> void:
	var view := View.open(self) as View
	var actions := []
	view.cancel_requested.connect(func(): actions.append("cancel"))
	view.leave_requested.connect(func(): actions.append("leave"))
	view.show_status("Connecting to the duel server")
	view.show_queue(true, 4)
	await get_tree().process_frame
	var clock := view.page.get_node("Clock")
	view.show_queue(true, 2)
	t.check(view.page.get_node("Clock") == clock and view.page.get_node("QueuePosition").text.ends_with("2"),
		"position changes without resetting the search timer")
	t.check(not view.page.has_node("Pool"), "ranked opponents are not split by casual experience")
	view.show_queue(false, 1)
	t.check(not view.page.get_node("Pool").visible, "unknown experience does not default to new player")
	view.show_queue(false, 1, 9)
	var pool := view.page.get_node("Pool") as Label
	t.check(pool.visible and pool.text == Loc.t("New players only · Fewer than 10 casual duels"), "still protected at nine games")
	t.eq(view.page.get_node("PrivateRoom").text, Loc.t("In different groups? Play together in a private room."), "suggest a private room across pools")
	view.show_queue(false, 1, 10)
	t.eq(pool.text, Loc.t("Experienced players only · 10 or more casual duels"), "veteran pool from game ten onward")
	view.hide()
	await _key(KEY_ESCAPE)
	t.check(actions.is_empty(), "hidden ledger ignores game input")
	view.show()
	await _key(KEY_ESCAPE)
	await _key(KEY_ESCAPE)
	t.eq(actions, ["cancel"], "one server cancellation")
	view.show_status("Connection lost")
	await get_tree().process_frame
	t.eq(view.page.get_node("Status").text, Loc.t("Connection lost"), "server status localized")
	await _click(view.page.get_node("Leave"))
	t.eq(actions, ["cancel", "leave"], "leave after a disconnect")
	await _close(view)


func test_local_score_ranked_change_and_requeue_from_results() -> void:
	var view := View.open(self) as View
	var joins := []
	view.join_requested.connect(func(choice: bool): joins.append(choice))
	var profile := _profile(true, 5)
	view.show_result(profile, 1, [2, 1], 21.4, true, "Opponent left")
	await get_tree().process_frame
	t.check(view.page.get_node("Score0").text == "2" and view.page.get_node("Score1").text == "1", "local score first")
	t.check(view.page.get_node("Outcome").text == Loc.t("Victory") and "+21.4" in view.page.get_node("Delta").text, "winner and signed change")
	t.check("1711" in view.page.get_node("Standing").text and Loc.t("Scholar") in view.page.get_node("Standing").text,
		"five placements reveal the server rank")
	profile.eligible = false
	await _key(KEY_ESCAPE)
	t.check(view.state == "lobby" and not view.page.get_node("Ranked").disabled, "the stored copy survives a return")
	view.show_result(_profile(true, 4), 0, [0, 2], -18.9, true, "")
	await get_tree().process_frame
	t.check(view.page.get_node("Outcome").text == Loc.t("Defeat") and "-18.9" in view.page.get_node("Delta").text, "loss and signed change")
	await _click(view.page.get_node("Again"))
	view.show_result(_profile(false), -1, [1, 1], 0.0, false, "")
	await get_tree().process_frame
	t.check(view.page.get_node("Outcome").text == Loc.t("Draw") and not view.page.has_node("Delta"), "casual draw does not show a rating")
	await _key(KEY_ENTER)
	t.eq(joins, [true, false], "play again preserves the previous mode")
	await _close(view)
