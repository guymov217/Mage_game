extends Node
## The hall and the player's HUD both use a local-first view of the
## server's seats. Seat D is neither the leader nor first in the room.
const Hall := preload("res://scripts/duel/league/queue_view.gd")
const Kit := preload("res://tests/duel_c_kit.gd")
const Pose := preload("res://scripts/duel/duel_pose.gd")
var t


func test_pairing_tracks_departures_and_restores_the_solo_room() -> void:
	var hall := Hall.open(self) as Hall
	var page := hall.page
	hall.show_friends(3, 4, "library", true, 2)
	await get_tree().process_frame
	t.check(Loc.t("Team battle") in page.get_node("Title").text and "120" in page.get_node("Rules").text, "team rules")
	t.check("50" in page.get_node("Friendly").text and "0.8" in page.get_node("Shared").text, "both tuning values")
	t.check(page.get_node("Seat2").position.x < page.get_node("Seat0").position.x, "friendly side first")
	t.check(page.get_node("Seat3").modulate.a < 0.5, "partner has not joined yet")
	var count := page.get_node("FriendsCount")
	hall.show_friends(4, 4, "library", true, 2)
	t.check(count.text == "4 / 4" and page.get_node("Seat3").modulate.a == 1.0, "new arrival fills the remaining place")
	t.eq(page.get_node("Waiting").text, Loc.t("Preparing the arena"), "match preparation follows a full room")
	hall.show_friends(3, 4, "library", true, 1)
	t.check(page.get_node("You").get_rect().get_center().x == page.get_node("Seat1").get_rect().get_center().x,
		"seat updates when someone earlier in the line leaves")
	t.check(page.get_node("Seat1").position.x < page.get_node("Seat2").position.x, "A and B now on local side")
	hall.show_friends(3, 4, "lake")
	t.check(not page.has_node("Team0") and page.has_node("ArenaHint"), "ordinary group UI restored")
	hall.queue_free()
	await get_tree().process_frame


func test_both_partners_win_and_can_rejoin_together() -> void:
	var hall := Hall.open(self) as Hall
	var requests := []
	hall.party_requested.connect(func(): requests.append("again"))
	for seat in 4:
		hall.show_standings([1, 1, 2, 2], seat, 2, "", true)
		var page := hall.page
		t.eq(page.get_node("Outcome").text, Loc.t("Victory") if seat >= 2 else Loc.t("Defeat"), "same verdict per pair")
		t.eq(page.get_node("WinningPair").text, "C + D", "winning partners")
		t.eq(page.get_node("Score0").text, "2" if seat >= 2 else "1", "one local score")
		t.check(not page.has_node("Score2") and not page.has_node("Delta"), "no per-player scores or rating in a private game")
	hall.page.get_node("Again").pressed.emit()
	hall.page.get_node("Again").pressed.emit()
	t.eq(requests, ["again"], "a single request returns to friends")
	hall.show_standings([1, 1, 1, 1], 3, -1, "", true)
	t.check(not hall.page.has_node("Winner") and hall.page.get_node("Outcome").text == Loc.t("Draw"), "tied teams")
	hall.show_standings([0, 0, 0, 0], 1, -2, "Match cancelled", true)
	t.eq(hall.page.get_node("Outcome").text, Loc.t("Match cancelled"), "room dissolved")
	hall.queue_free()
	await get_tree().process_frame


func test_team_instructions_fit_every_language() -> void:
	var previous := Loc.code()
	var hall := Hall.open(self) as Hall
	for lang: Array in Loc.LANGS:
		Loc.apply(lang[0])
		hall.show_friends(2, 4, "lake", true, 1)
		await get_tree().process_frame
		for id: String in ["Shared", "Friendly", "Rules", "Team0", "Team1", "Waiting"]:
			var label := hall.page.get_node(id) as Label
			var font := label.get_theme_font("font")
			var px := label.get_theme_font_size("font_size")
			t.check(font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x <= label.size.x, "%s fits %s" % [id, lang[0]])
		hall.show_standings([0, 0, 2, 2], 1, 2, "", true)
		t.eq(hall.page.get_node("Team0").text, Loc.t("Your team"), "local team in " + lang[0])
	hall.queue_free()
	await get_tree().process_frame
	Loc.apply(previous)


func test_guest_can_only_follow_their_own_partner() -> void:
	var m := Kit.start(self, {"arena": "lake", "mode": "net", "players": 4, "party": true,
		"teams": true, "replica": true, "local_slot": 3})
	var pose := Pose.new()
	pose.freeze(m, 3)
	var hud := m.court.hud
	await Kit.steps(self, 3)
	t.check(Loc.t("Team battle") in hud.caption_text() and Loc.t("Last wizard standing") not in hud.caption_text(), "team bow")
	m._set_phase("fight")
	var snap := pose.capture(m, 3)
	snap.fighters[3].out = true
	pose.apply(m, snap)
	await Kit.steps(self, 3)
	t.check(hud.roster.watching == 2 and m.cams[2].current, "D skips A and B and follows C")
	t.check(hud.slot == 3 and hud.caster == m.casters[3] and hud._end_k() == 0.0, "D keeps control of D only")
	snap.fighters[2].out = true
	pose.apply(m, snap)
	await Kit.steps(self, 3)
	t.check(hud.roster.watching == -1 and m.cams[3].current, "no enemy camera after both partners are out")
	hud._on_round_ended({"winner_slot": 2, "cause": "hands"})
	t.check("C + D" in hud.caption_text() and Loc.t("Your team") in hud.caption_text(), "the full pair won the round")
	hud._on_round_ended({"winner_slot": 0, "cause": "time"})
	t.eq(hud.caption_text(), Loc.t("Time. %s lost fewer voxels.") % "A + B", "time verdict uses the team total")
	hud._on_match_ended(2, [1, 1, 2, 2])
	t.eq(hud.word.text, Loc.t("Victory"), "D wins when C is the server's winner")
	hud._on_match_ended(0, [2, 2, 1, 1])
	t.eq(hud.word.text, Loc.t("Defeat"), "D loses when A wins")
	await Kit.close(self, m)
