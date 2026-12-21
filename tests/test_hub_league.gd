extends Node
## The academy remains fully offline without explicit server configuration.
## The connected test uses only loopback and leaves before any pairing.
const Client := preload("res://scripts/duel/league/league_client.gd")
const View := preload("res://scripts/duel/league/queue_view.gd")
const ADDRESS := "ORDAN_DUEL_ADDRESS"
var t


func _start(address: String) -> AcademySession:
	var was_set := OS.has_environment(ADDRESS)
	var previous := OS.get_environment(ADDRESS)
	OS.set_environment(ADDRESS, address)
	Save.set_value("hub_place", "hall")
	var s := AcademySession.start(self, true)
	if was_set:
		OS.set_environment(ADDRESS, previous)
	else:
		OS.unset_environment(ADDRESS)
	return s


func _key(code: Key) -> void:
	for down in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = code
		ev.pressed = down
		get_viewport().push_input(ev)
	await get_tree().process_frame


func _until(s: AcademySession, state: String) -> bool:
	for i in 600:
		if s.state == state and not s._busy:
			return true
		await get_tree().process_frame
	return false


func _done(s: AcademySession) -> void:
	s.queue_free()
	for i in 3:
		await get_tree().process_frame
	Physique.forced = ""


func test_blank_address_keeps_the_ranked_dais_sealed() -> void:
	var s := _start("  ")
	var hub := s.scene as AcademyHub
	t.check(hub.daises.ranked.locked and not hub.daises.ranked.spot.enabled, "no online entrance without an address")
	t.check(not hub.daises.duel.locked and not hub.daises.training.locked, "local modes remain available")
	await _done(s)


func test_walk_to_league_leave_and_resume_hub_controls() -> void:
	var s := _start("127.0.0.1")
	var h := s.scene as AcademyHub
	t.check(not h.daises.ranked.locked and not h.daises.duel.locked, "online entrance and local duel coexist")
	for i in 30:
		await get_tree().physics_frame
	h.walk_path([Vector2(4.0, 30.0), Vector2(4.5, 44.0)])
	for i in 1400:
		if not h.walking():
			break
		await get_tree().physics_frame
	await get_tree().process_frame
	if not t.check(s.focus != null and s.focus.verb == "Duel hall" and h.queued == "" and not h.entered,
		"step onto the right-hand dais without connecting or starting a bot match"):
		await _done(s)
		return
	await _key(KEY_E)
	if not t.check(await _until(s, "league") and s.scene is Client, "E opens the embedded client"):
		await _done(s)
		return
	var client := s.scene as Client
	t.check(client._options.embedded and client._options.address == "127.0.0.1" and client._options.port == 27643,
		"the guest connects to the configured server")
	t.check(not is_instance_valid(h) and not s.in_hub and s.theme == null and not s.input.can_process(),
		"academy scene, music and controls were released")
	# Headless clients omit their CanvasLayer. Use the same view and real Esc path.
	if not is_instance_valid(client.view):
		client.view = View.open(client)
		client.view.leave_requested.connect(client._leave)
		client.view.show_status("Connecting to the duel server")
	await _key(KEY_ESCAPE)
	if not t.check(await _until(s, "hub") and s.in_hub, "leaving the lobby returns to the academy"):
		await _done(s)
		return
	await get_tree().process_frame
	h = s.scene as AcademyHub
	t.check(not is_instance_valid(client) and not Net.duel_room and h.queued.is_empty() and not h.entered, "no lingering peer or autoqueue")
	t.check(s.input.can_process() and is_instance_valid(s.theme) and is_equal_approx(s.theme.entry_s, 118.4),
		"hub controls and Ordan theme resume at the loop")
	t.check(s.focus != null and s.focus.verb == "Duel hall", "same dais is ready for explicit re-entry")
	await _key(KEY_ESCAPE)
	t.check(s.ui.paused, "Esc controls the academy again")
	await _key(KEY_ESCAPE)
	await _done(s)


func test_cancelled_match_is_distinct_from_a_draw() -> void:
	var view := View.open(self) as View
	view.show_result({"eligible": true}, -2, [0, 0], 0.0, true, "Match cancelled")
	await get_tree().process_frame
	t.eq(view.page.get_node("Outcome").text, Loc.t("Match cancelled"), "cancelled heading")
	t.check(view.page.get_node("Reason").text == "" and not view.page.has_node("Delta"),
		"no repeated reason or fictitious rating change")
	view.show_result({"eligible": true}, -2, [0, 0], 0.0, true, "Result could not be saved")
	await get_tree().process_frame
	t.eq(view.page.get_node("Reason").text, Loc.t("Result could not be saved"), "a distinct reason still appears")
	view.queue_free()
	await get_tree().process_frame
