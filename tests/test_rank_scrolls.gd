extends Node
const Ink := preload("res://scripts/ordan/book/ink_scrolls.gd")
const Page := preload("res://scripts/ordan/book/book_view.gd")
const Trial := preload("res://scripts/ordan/book/scroll_duel.gd")
const Course := preload("res://scripts/ordan/hub/academy_course.gd")
const Store := preload("res://scripts/duel/league/league_store.gd")
const Guest := preload("res://scripts/duel/league/league_client.gd")
const Hall := preload("res://scripts/duel/league/queue_view.gd")
var t


func _profile(rating: float, placements := 5) -> Dictionary:
	return {"eligible":true, "wins":10, "lesson":true, "games":16, "season":"2026-Q4",
		"rating":rating, "placements":placements, "rank":Store.rank_for(rating, placements), "rd":120.0}


func _settle(ranked: bool, won: int, trial := false, probe := false, state := "play") -> Array:
	var client := Guest.new()
	var old := _profile(1480.0, 4)
	var next := _profile(1540.0)
	client.state = state
	client.ranked = ranked
	client.evaluate_maps = trial
	client._options = {"probe":probe}
	client._session = 7
	old.evaluate_maps = trial
	next.evaluate_maps = trial
	client.profile = old
	var result := {"op":"result", "session":7, "won":won, "score":[3, 2], "profile":next,
		"reason":"Match cancelled" if won == -2 else "", "delta":60.0, "ranked":ranked, "party":false}
	client._message("duel_out", result, 2)
	t.eq(client.state, state, "only the authority can settle")
	client._message("duel_out", result, 1)
	t.eq(client.state, "result", "normal result path")
	var gift := client.rank_scrolls.duplicate()
	client.free()
	return gift


func test_first_settlement_reveals_two_pages_without_story_credit() -> void:
	var before := Page.scroll_progress()
	t.eq(_settle(true, 1), ["lightning","blood"], "both new ranks grant their own scroll")
	Save.load_save()
	t.eq(Ink.prizes(), {"Student":"lightning", "Scholar":"blood"}, "persists on a fresh read")
	t.eq(Ink.next_page(), Vector2i(2, 0), "journal opens at the first unlocked hint")
	t.eq(Page.scroll_progress(), before, "no automatic tracing or story credit")
	t.check(Trial.options("lightning").is_empty(), "trace before attempting the duel")
	t.check(not Ink.decipher("gravity", Ink.pattern("gravity")), "other scrolls in that chapter stay closed")
	t.check(not Ink.decipher("lightning", Ink.pattern("time")), "the drawing still matters")
	t.check(Ink.decipher("lightning", Ink.pattern("lightning")), "actual paid rank page is writable")
	t.check(Trial.options("lightning").has("scroll_trial"), "normal stamp challenge available")
	t.eq(Ink.next_page(), Vector2i(4, 0), "remaining ranked exercise")
	t.eq(_settle(true, 1), [], "no second gift after dropping and rising again")
	Save.set_value(Course.BOOK[2], Course.pages(2))
	t.eq(Ink.record(), {"lightning":true}, "the chapter merges without losing or duplicating ink")
	t.eq(Ink.next_page(), Vector2i(2, 1), "sibling scrolls become available through the story")


func test_no_scroll_for_invalid_or_noncompetitive_snapshots() -> void:
	for attempt in [_settle(false, 1), _settle(true, -2), _settle(true, 1, true),
			_settle(true, 1, false, true), _settle(true, 1, false, false, "leaving")]:
		t.check(attempt.is_empty(), "only live competitive settlements count")
	var start := _profile(1490.0)
	var other := _profile(1510.0)
	other.season = "2027-Q1"
	t.eq(Ink.promote(start, other, false), [], "no rewards from a season reset")
	other = _profile(1510.0)
	other.rank = "Archmage"
	t.eq(Ink.promote(start, other, false), [], "impossible standing")
	t.eq(Ink.promote(start, _profile(1498.0), false), [], "rating without promotion")
	t.eq(Ink.promote(start, _profile(1510.0), true), [], "team results need their own standings")
	t.eq(Ink.prizes(), {}, "empty ledger")
	Save.set_value(Ink.PROMOTIONS, {"Ghost":"blood", "Scholar":1, "Student":"fire"})
	t.eq(Ink.prizes(), {}, "filter malformed entries")


func test_team_rank_skips_open_chapters_and_shares_awards() -> void:
	Save.set_value(Course.BOOK[4], Course.pages(4))
	var start := _profile(1460.0)
	var end := start.duplicate()
	start.doubles = _profile(1490.0)
	end.doubles = _profile(1510.0)
	t.eq(Ink.promote(start, end, true), ["light"], "try a closed chapter instead of reissuing Blood")
	t.eq(Ink.promote(start, end.doubles, false), [], "same rank in singles and doubles")
	t.eq(Ink.available(5), ["light"], "only one pad on an early page")
	var view := Page.new()
	add_child(view)
	await get_tree().process_frame
	view._scroll_page(5, 0)
	await get_tree().process_frame
	var pads := view.sheet.get_children().filter(func(child): return child is Ink and child.visible)
	t.check(pads.size() == 1 and pads[0].scope == "light", "actual book opens the awarded stencil")
	view.queue_free()
	var ui := Hall.open(self) as Hall
	ui.show_result(end, 1, [3,2], 20.0, true, "", false, true, 1)
	t.check(ui.page.has_node("RankScrolls") and ui.page.get_node("RankScrolls").text.contains("+1"), "shown with rating")
	ui.show_result(end, 1, [3,2], 20.0, true, "", false, true)
	t.check(not ui.page.has_node("RankScrolls"), "no stale award on the next result")
	ui.queue_free()
	await get_tree().process_frame


func test_fifth_team_placement_from_a_real_ledger_unlocks_only_new_ranks() -> void:
	var store := Store.new()
	var path := "user://league_tests/scrolls-%d-%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
	if not t.check(store.open(path), "fresh isolated league"):
		return
	var ids := []
	for seat in 4:
		var id := store.issue()
		t.check(store.lesson(id), "first lesson complete")
		ids.append(id)
	for group in 2:
		for i in 20:
			t.check(store.settle("ordinary-%d-%d" % [group, i], ids.slice(group*2, group*2+2), i%2, false), "qualify both seats")
	for i in Store.PLACEMENTS:
		var prev := store.profile(ids[0])
		prev.doubles = store.doubles_profile(ids[0])
		t.check(store.settle_doubles("team-%d" % i, ids, 0), "settled ranked result")
		var next := store.profile(ids[0])
		next.doubles = store.doubles_profile(ids[0])
		var player := Guest.new()
		player.ranked = true
		player.teams = true
		player.doubles = true
		player.players = 4
		player.state = "play"
		player._session = i+1
		player.profile = prev
		player._message("duel_out", {"op":"result", "session":i+1, "won":1, "score":[3, 0], "profile":next,
			"reason":"", "delta":next.doubles.rating-prev.doubles.rating, "ranked":true, "doubles":true, "party":false}, 1)
		var unlocked := Store.RANKS.find(next.doubles.rank)
		t.eq(player.rank_scrolls.size(), unlocked, "only the placement threshold unlocks new pages")
		t.eq(Ink.prizes().size(), unlocked, "one scroll per crossed threshold")
		t.eq(next.rank, "Initiate", "solo record unchanged")
		player.free()
	t.check(not Ink.prizes().is_empty() and Ink.record().is_empty(), "there are new stencils to trace")
	for suffix: String in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(path + suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix))
