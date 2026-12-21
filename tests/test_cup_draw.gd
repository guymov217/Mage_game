extends Node
const Cup := preload("res://scripts/duel/league/cup_draw.gd")
const Arenas := preload("res://scripts/duel/duel_arenas.gd")
var t


func test_opening_seeds_cover_every_entrant_once_and_separate_friends() -> void:
	var draw := Cup.new()
	var same := Cup.new()
	for capacity: int in [8, 16]:
		for humans in range(1, capacity + 1):
			t.check(draw.setup(capacity, humans, 190) and same.setup(capacity, humans, 190), "supported field")
			t.eq(draw.snapshot(), same.snapshot(), "reproducible draw")
			t.check(Cup.valid_snapshot(draw.snapshot()), "whole bracket before the first duel")
			t.eq(draw.pair()[0], 0, "first registrant opens")
			var entries := []
			for i in capacity >> 1:
				var bout: Dictionary = draw.bouts[i]
				entries.append_array([bout.a, bout.b])
				if humans <= (capacity >> 1):
					t.check(bout.a >= humans or bout.b >= humans, "enough bots for separate opponents")
			entries.sort()
			t.eq(entries, range(capacity), "no duplicate or missing seat")
			if humans == 2:
				t.eq(draw.bouts[capacity >> 2].a, 1, "second human starts on opposite half")
	var before := draw.snapshot()
	for bad in [[4, 4], [9, 1], [8, 0], [16, 17]]:
		t.check(not draw.setup(bad[0], bad[1], 0), "reject invalid capacity")
	t.eq(draw.snapshot(), before, "invalid setup cannot erase a draw")


func test_winners_progress_to_a_longer_final_and_score_only_wins() -> void:
	for capacity: int in [8, 16]:
		var draw := Cup.new()
		draw.setup(capacity, capacity, 17)
		for i in capacity - 1:
			var pair := draw.pair()
			var target := 3 if i == capacity - 2 else 2
			t.eq(draw.best_of(), target * 2 - 1, "only the final is best of five")
			if i >= (capacity >> 1):
				var source: int = i * 2 - capacity
				t.eq(pair, [draw.bouts[source].winner, draw.bouts[source + 1].winner], "both winners move forward")
			var before := draw.snapshot()
			t.check(not draw.record(pair[0], "played", "library", [target - 1, target - 1]), "a tie needs another round")
			t.check(not draw.record(pair[0], "played", "library", [0, target]), "wrong victor")
			t.check(not draw.record(pair[0], "played", "lake", [target, 0]), "ranked maps only")
			t.check(not draw.record(capacity, "played", "library", [target, 0]), "no extra entrant")
			t.eq(draw.snapshot(), before, "bad result cannot move the bracket")
			var score := [target, 1]
			t.check(draw.record(pair[0], "played", "library", score), "winner and full score")
			score[0] = 0
			t.check(Cup.valid_snapshot(draw.snapshot()), "score detached from live match")
			t.eq(draw.index, i + 1, "one bout consumed")
		t.check(draw.done() and draw.pair().is_empty() and draw.champion == 0, "one champion")
		t.eq(draw.points(0), 3 if capacity == 8 else 4, "one point per win")
		t.eq(draw.points(Cup.PENDING), 0, "unknown seats never earn points")
		t.check(not draw.record(0, "played", "courtyard", [3, 0]), "no duplicate settlement")


func test_cpu_results_and_conflicting_vetoes_are_stable() -> void:
	var draw := Cup.new()
	draw.setup(8, 1, 7)
	t.eq(draw.choose_map("library", "library"), "courtyard", "shared veto")
	t.eq(draw.choose_map("", "courtyard"), "library", "one veto")
	t.eq(draw.choose_map("lake", ""), "", "reject unranked id")
	var selected := draw.choose_map("library", "courtyard")
	t.check(selected in Arenas.RANKED, "opposite vetoes resolve inside the competitive pool")
	t.eq(draw.choose_map("courtyard", "library"), selected, "selection independent of order")
	t.eq(draw.bot_winner(), Cup.PENDING, "never simulate a human")
	var bot: int = draw.pair()[1]
	t.check(not draw.record(bot, "simulated", selected, [1, 2]), "server must run a real human duel")
	t.check(not draw.record(0, "absent", "", [0, 0]), "bot cannot be absent")
	t.check(draw.record(bot, "played", selected, [1, 2]), "human loses the opener")
	for i in range(1, 7):
		var winner := draw.bot_winner()
		var arena := draw.choose_map("", "")
		t.check(winner in draw.pair() and arena in Arenas.RANKED, "valid simulated bout")
		t.eq(winner, draw.bot_winner(), "repeated requests cannot reroll")
		var target := 3 if i == 6 else 2
		var score := [target, 0] if winner == draw.pair()[0] else [0, target]
		t.check(draw.record(winner, "simulated", arena, score), "advance bots")
	t.check(draw.champion >= 1 and Cup.valid_snapshot(draw.snapshot()), "bot champion")


func test_absences_propagate_as_explicit_byes_and_cannot_create_a_winner() -> void:
	var draw := Cup.new()
	draw.setup(8, 8, 23)
	t.check(draw.record(Cup.BYE, "absent", "", [0, 0]), "neither wizard arrived")
	var survivor: int = draw.pair()[1]
	t.check(draw.record(survivor, "forfeit", "library", [1, 0]), "departure with a partial score")
	for i in 2:
		t.check(draw.record(Cup.BYE, "absent", "", [0, 0]), "second half empty")
	t.eq(draw.pair(), [Cup.BYE, survivor], "bye waits for the referee")
	t.check(not draw.record(survivor, "played", "library", [2, 0]), "no duel against a bye")
	t.check(draw.record(survivor, "absent", "", [0, 0]), "walkover to final")
	t.eq(draw.points(survivor), 1, "no second point for an empty slot")
	t.check(draw.record(Cup.BYE, "absent", "", [0, 0]), "empty semifinal")
	t.eq(draw.pair(), [survivor, Cup.BYE], "surviving finalist")
	t.check(draw.record(Cup.BYE, "absent", "", [0, 0]), "last player missing")
	t.check(draw.done() and draw.champion == Cup.BYE and Cup.valid_snapshot(draw.snapshot()), "cup ends without a champion")


func test_snapshot_validation_covers_partial_trees_and_corrupted_feeders() -> void:
	var draw := Cup.new()
	draw.setup(16, 16, 88)
	draw.record(0, "played", "courtyard", [2, 1])
	var snap := draw.snapshot()
	t.check(Cup.valid_snapshot(snap), "one seat of the quarterfinal is known")
	for key in ["size", "humans", "index", "champion", "bouts"]:
		var bad := snap.duplicate(true)
		bad[key] = null
		t.check(not Cup.valid_snapshot(bad), key + " has required type")
	for edit in [[0, "b", 0], [0, "winner", -1], [0, "reason", "simulated"], [0, "arena", "lake"],
			[0, "score", [2, -1]], [0, "score", [2.0, 1]], [0, "score", [2]], [1, "winner", 0],
			[8, "a", snap.bouts[0].b], [8, "b", 0], [14, "a", 0], [14, "arena", "library"]]:
		var bad := snap.duplicate(true)
		bad.bouts[edit[0]][edit[1]] = edit[2]
		t.check(not Cup.valid_snapshot(bad), "reject invalid " + str(edit))
	snap.champion = 0
	t.check(not Cup.valid_snapshot(snap), "winner before final")
	snap.bouts[0].score[0] = -8
	t.eq(draw.bouts[0].score, [2, 1], "client snapshot cannot edit the draw")
