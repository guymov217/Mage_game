extends "res://tests/duel_a_kit.gd"
## File-free tests. These synthetic comparisons must never enter playtest evidence.
const Assessment := preload("res://scripts/duel/league/map_assessment.gd")
const Kit := preload("res://tests/duel_c_kit.gd")
const NET := {"mode": "net", "dedicated": true, "ranked": true, "evaluate_maps": true,
	"arena": "lake", "teams": true, "doubles": true, "players": 4}


func test_only_the_authoritative_evaluation_queue() -> void:
	t.check(Assessment.eligible(NET), "ranked test pairs")
	var solo := NET.merged({"teams": false, "doubles": false, "players": 2, "arena": "courtyard"}, true)
	t.check(Assessment.eligible(solo), "ranked test singles")
	for change: Dictionary in [{"ranked": false}, {"evaluate_maps": false}, {"dedicated": false}, {"probe": true},
			{"replica": true}, {"party": true}, {"coop": true}, {"cup": true}, {"open_arena": true}, {"mode": "bot"},
			{"players": 2}, {"teams": false}, {"doubles": false}, {"arena": "courtyard"}, {"arena": "bell_market"}]:
		t.check(not Assessment.eligible(NET.merged(change, true)), "reject " + str(change))


func _offer(a: Assessment, n: int, ids: Array, arena := "lake") -> Dictionary:
	var pads := [Vector3.LEFT, Vector3.FORWARD, Vector3.RIGHT, Vector3.BACK]
	var row := {"arena": arena, "number": n, "mirror_of": null, "half_turn": false}
	a._pair(row, ids, pads)
	return row


func test_pairing_requires_same_teams_and_never_reuses_a_result() -> void:
	var a := Assessment.new()
	var ids := ["playerA", "playerB", "playerC", "playerD"]
	var rev := ["playerC", "playerD", "playerA", "playerB"]
	t.check(_offer(a, 1, ids).mirror_of == null, "single game")
	t.check(_offer(a, 2, rev, "library").mirror_of == null, "different arena")
	t.check(_offer(a, 3, ["playerC", "playerA", "playerD", "playerB"]).mirror_of == null, "different teams")
	var swapped := _offer(a, 4, rev)
	t.check(swapped.mirror_of == 1 and swapped.half_turn, "same teams on opposing lanes")
	t.check("player" not in JSON.stringify(swapped), "the report carries no roster")
	t.check(_offer(a, 5, rev).mirror_of == null, "a game cannot be counted twice")
	var rotated := _offer(a, 6, ["playerB", "playerA", "playerC", "playerD"])
	t.check(rotated.mirror_of == 5 and not rotated.half_turn, "team swap without an exact lane swap")
	t.check(_offer(Assessment.new(), 1, ids, "library").mirror_of == null, "server restart forgets prior teams")


func _contact(m: DuelMatch, src: int, dst: int) -> void:
	var f := m.wizard(dst).f
	var hit := HitEvent.new()
	hit.caster_id = src
	hit.school = "water"
	hit.point = f.torso.global_position
	hit.velocity = Vector3.RIGHT
	hit.mass_kg = 0.1
	m.court.hits.push(hit, f, f.torso)
	m.court.hits.drain()


func _release(m: DuelMatch, src: int) -> void:
	var ev := CastEvent.new()
	ev.slot = src
	ev.caster = m.wizard(src)
	ev.tip = ev.caster.f.torso.global_position + Vector3.UP * 2.0
	ev.aim_dir = Vector3.UP
	ev.lock_point = ev.tip + ev.aim_dir * 12.0
	var ctx := CastContext.new()
	ctx.mana = Tuning.f("mana.max")
	ctx.focus = Tuning.f("focus.max")
	ctx.aim_dir = ev.aim_dir
	var rec := Recognizer.new()
	for seed_v in 32:
		var st := stroke("M", "bolt", 0.25, 0.12, seed_v, {"screen": Vector2(1600, 900)})
		var spec := Grammar.compose(rec.recognize(st, {"symbols": Caster.mvp_symbols()}), ctx)
		if spec != null and spec.subject == "fire" and spec.form == "bolt" and not spec.backfire:
			ev.spec = spec
			ev.stroke = st
			break
	if t.check(ev.spec != null, "drew a real fire bolt"):
		t.check(m.court.get_node("DuelSpells").execute(ev) != null, "the effect was released")


func test_real_ranked_court_separates_release_enemy_hit_and_environment() -> void:
	var a := Assessment.new()
	var m := Kit.start(self, NET)
	var ids := ["privateA", "privateB", "privateC", "privateD"]
	for outcome in [[0, 2, true, "forfeit"], [-2, -1, false, "cancelled"],
			[2, -1, false, "unsaved"], [2, -1, true, "incomplete"]]:
		var discarded := Assessment.new()
		discarded.observe(m)
		var skipped := discarded.collect(m, ids, outcome[0], outcome[1], outcome[2])
		t.check(skipped.status == outcome[3] and skipped.rounds.is_empty() and discarded._waiting.is_empty(),
			"excluded games have no samples or pairing history")
	a.observe(m)
	a.observe(m)
	m._fight()
	await Kit.steps(self, 4)
	var ice: Variant = m.court.get_node("LakeIce")
	var cell: Vector2i = ice.cell_at(Vector3.ZERO)
	t.check(ice.melt(cell) and ice.freeze(cell), "two real terrain changes")
	_contact(m, 0, 0)
	_contact(m, 1, 0)
	_contact(m, -1, 3)
	_release(m, 2)
	await Kit.steps(self, 2)
	_contact(m, 3, 1)
	var first := snappedf(m.clock, 0.001)
	await Kit.steps(self, 3)
	_contact(m, 3, 0)
	for r in [1, 2]:
		if r > 1:
			if not t.check(await Kit.wait_round(self, m, r), "real round rebuild"):
				await Kit.close(self, m)
				return
			a.observe(m)
			m._fight()
			await Kit.steps(self, 3)
		for i in [0, 1]:
			m.court.rules._out(m.wizard(i), "hands")
		await Kit.steps(self, 3)
	var row := a.collect(m, ids, m.winner, -1, true)
	if t.check(row.get("status") == "played" and row.rounds.size() == 2, "one row per completed round"):
		var opening: Dictionary = row.rounds[0]
		t.check(row.winner == 1 and opening.winner == 1, "leader slot 2 belongs to side B")
		t.eq(opening.hit_s, [null, null, null, first], "exclude self, teammate and unknown sources, retain first hit")
		t.check(opening.release_s[2] != null and opening.release_s.count(null) == 3, "casting by itself does not prove a hit")
		t.check(opening.thaws == 1 and opening.refreezes == 1, "lake counters")
		t.check(row.rounds[1].hit_s.count(null) == 4 and row.rounds[1].thaws == 0, "second round starts clean")
		for i in 4:
			t.check(absf(opening.foe_m[i] - Tuning.f("lake.spawn_4_m") * sqrt(2.0)) < 0.002, "nearest enemy")
			t.check(opening.obstacle_m[i] != null and opening.obstacle_m[i] > 0.0, "outside opening cover")
		t.check("private" not in JSON.stringify(row), "no handles or private profile fields")
	t.check(a.collect(m, ids, m.winner, -1, true).is_empty(), "a verdict can be consumed only once")
	await Kit.close(self, m)
