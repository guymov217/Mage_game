class_name DuelMatch
extends Node
## A duel, offline (docs/DESIGN.md "מצבים": the best of three rounds of 90 s, the final test after 60 s; "לולאות המשחק";
## docs/tech/duel_core.md, package C): the round controller. Phases are NetMsg.ROUND's ("bow", "fight", "final_test",
## "over") plus "match_over". Each round is a fresh Courtyard (bodies whole again, the map whole again), seeded from the
## match seed and the round number; the score, the phase and the clock are this node's. A round ends when RoundRules says
## one side is out (a dead body: decap, bisect, brain, heart, bleed, wounds; both hands off; out of the arena), or at
## duel.round_s by the fewer voxels lost. Offline duels keep the hitstop; networked ones never have one (Guy, 18 Dec).
## INTERFACE STUB (committed with the plan): package C owns this file and fills it in. Package D reads `current`, `phase`
## and the signals; package B is told seal() through DuelWard at the final test.

signal phase_changed(phase: String, round_i: int)
signal round_ended(info: Dictionary)          ## {round, winner_slot (-1 draw), loser_slot, cause, time_s, voxels_lost: [a, b], score: [a, b]}
signal match_ended(winner_slot: int, score: Array)

static var current: DuelMatch

var opts: Dictionary = {}          ## {mode: "bot", bot_tier: 1..5, seed: int, headless: bool, rounds_to_win: int}
var phase := "bow"
var round_i := 0                   ## 1-based once the first round starts
var score: Array = [0, 0]
var clock := 0.0                   ## the round's physics time, from the end of the bow
var court: Courtyard


## A duel under `parent` with `o` (see opts). Package C fills it in.
static func start(parent: Node, o: Dictionary) -> DuelMatch:
	var m := DuelMatch.new()
	m.name = "DuelMatch"
	m.opts = o.duplicate()
	parent.add_child(m)
	return m


func _enter_tree() -> void:
	current = self


func _exit_tree() -> void:
	if current == self:
		current = null


## Whether the final test is on (Wards sealed, mana refills x duel.final_test_mana_regen).
func final_test() -> bool:
	return phase == "final_test"


## Seconds left in the round (the HUD's dial).
func time_left() -> float:
	return maxf(0.0, Tuning.f("duel.round_s") - clock)


## The round's state as NetMsg.ROUND carries it: {t, phase, round, score, winner, reason}.
func round_msg() -> Dictionary:
	return {"t": NetMsg.ROUND, "phase": phase, "round": round_i, "score": score.duplicate(), "winner": -1, "reason": ""}
