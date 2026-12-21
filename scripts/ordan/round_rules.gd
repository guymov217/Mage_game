class_name RoundRules
extends Node
## A round's end by the body (docs/DESIGN.md "מצבי משחק", "מצבים" and "ידיים: יד אחת ממשיכה, בלי ידיים מפסידים"): a
## wizard is out of the round when he dies (every Fighter.died cause: his head off "decap", cut in two "bisect", the brain,
## the heart, bled out "bleed", "wounds", "ko"), when both his hands are off ("hands"), or when his trunk fell
## duel.ring_out_below_m under the arena's floor ("ring_out": "זריקה מהמפה"; the courtyard's academy ward makes it
## impossible there, maps with drops have it). The round is over when one wizard (a slot) is left; outs in the same physics
## step are SIMULTANEOUS: a drawn round (winner -1). At the time (DuelMatch calls time_up) the round goes to the one who
## lost fewer voxels ("time"), and a difference of duel.time_tie_voxels or fewer is a drawn round nobody scores ("draw";
## Guy, 20 Dec). It only listens and tells: Fighter.died and the hands (checked each physics step) -> `wizard_out` per
## wizard, then `round_over` once. The score, the timer and the next round are DuelMatch's (scripts/duel/duel_match.gd).
## One per courtyard (Courtyard.build).

signal wizard_out(w: Node, cause: String)
signal round_over(winner_slot: int, loser_slot: int, cause: String)

var wizards: Array = []     # the Wizard nodes it watches
var out := {}               # Wizard instance id -> cause
var over := false
var teams := false          # first seat represents its side even after elimination
var open_arena := false     # the match clock and points decide, even if every wizard is out
var cause := ""             # the cause that ended the round ("decap", "hands", "time", "draw", ...)
var winner_slot := -1
var loser_slot := -1
var floor_y := 0.0          # the arena's floor (the spawns' height): ring-out is measured from it
var ring_out := true        # (a map without drops may keep it on: nothing ever falls that far)
var _start := {}            # Wizard instance id -> {part instance id: alive voxels when he was watched}
var _out_frame := {}        # Wizard instance id -> the physics frame he went out on
var _decide_frame := -1     # >= 0: the outs of this physics frame are in; the round is decided on a later step


static func attach(holder: Node) -> RoundRules:
	var r := RoundRules.new()
	r.name = "RoundRules"
	holder.add_child(r)
	return r


## Watch `w` (a Wizard: its `f` is the Fighter). His voxels now are what voxels_lost counts from.
func watch(w: Node) -> void:
	if wizards.has(w):
		return
	wizards.append(w)
	var fi: Fighter = w.get("f")
	if fi != null:
		fi.died.connect(func(_f: Fighter, why: String) -> void: _out(w, why))
		var counts := {}
		for p: VoxelPart in fi.parts:
			counts[p.get_instance_id()] = p.alive_count
		_start[w.get_instance_id()] = counts


func replace_wizard(old: Wizard, fresh: Wizard) -> void:
	var id := old.get_instance_id()
	_start.erase(id)
	_out_frame.erase(id)
	out.erase(id)
	var index := wizards.find(old)
	wizards.erase(old)
	watch(fresh)
	if index >= 0:
		wizards.insert(index, wizards.pop_back())


## Every body voxel `w` lost since he was watched (this round): a severed or missing part counted whole.
func voxels_lost(w: Node) -> int:
	if w == null or not is_instance_valid(w):
		return 0
	var counts: Dictionary = _start.get(w.get_instance_id(), {})
	var fi: Fighter = w.get("f")
	if fi == null or not is_instance_valid(fi):
		return 0
	var lost := 0
	for p: VoxelPart in fi.parts:
		if not is_instance_valid(p):
			continue
		var n0 := int(counts.get(p.get_instance_id(), p.alive_count))
		var now := 0 if (p.severed or p.missing) else p.alive_count
		lost += maxi(0, n0 - now)
	return lost


## ABC fight DEF in trios, AB fight CD in pairs. A side's score belongs
## to all its members, including anyone already spectating this round.
static func team_leader(slot: int, players: int) -> int:
	if slot < 0 or slot >= players or players not in [4, 6]:
		return -1
	var half := players >> 1
	return 0 if slot < half else half


## The watched wizard in `slot` (null if none).
func wizard_of(slot: int) -> Node:
	for w in wizards:
		if is_instance_valid(w) and int(w.get("slot")) == slot:
			return w
	return null


func _physics_process(_dt: float) -> void:
	for w in wizards:
		if not is_instance_valid(w) or out.has(w.get_instance_id()):
			continue
		var fi: Fighter = w.get("f")
		if fi == null or not is_instance_valid(fi):
			continue
		if fi.arm.has("L") and fi.hand_off("L") and fi.hand_off("R"):
			_out(w, "hands")   # (both hands off: he cannot cast, and he has lost the round, as if he fell)
		elif ring_out and fi.torso != null and is_instance_valid(fi.torso) and fi.torso.global_position.y < floor_y - Tuning.f("duel.ring_out_below_m"):
			_out(w, "ring_out")
	if not over and _decide_frame >= 0 and Engine.get_physics_frames() > _decide_frame:
		_decide()


func _out(w: Node, why: String) -> void:
	if not is_instance_valid(w) or out.has(w.get_instance_id()) or not wizards.has(w):
		return
	# A later step cannot turn a result from the previous step into a draw.
	if _decide_frame >= 0 and Engine.get_physics_frames() > _decide_frame:
		_decide()
	if over:
		return
	out[w.get_instance_id()] = why
	_out_frame[w.get_instance_id()] = Engine.get_physics_frames()
	wizard_out.emit(w, why)
	if over or open_arena:
		return
	# (decided on the next step, so a second out in this same step is simultaneous: a drawn round)
	if _decide_frame < 0:
		_decide_frame = Engine.get_physics_frames()
	if not is_physics_processing() or not is_inside_tree():
		_decide()


## Who is left after the outs: one slot left wins; none left (simultaneous) is a drawn round.
func _decide() -> void:
	if over:
		return
	var left := {}
	var last_out: Node = null
	var last_cause := ""
	var last_frame := -1
	for o in wizards:
		if not is_instance_valid(o):
			continue
		var id: int = o.get_instance_id()
		if out.has(id):
			var fr := int(_out_frame.get(id, 0))
			if fr > last_frame:
				last_frame = fr
				last_out = o
				last_cause = String(out[id])
		else:
			var slot := int(o.get("slot"))
			left[team_leader(slot, wizards.size()) if teams else slot] = true
	if left.size() > 1:
		_decide_frame = -1
		return
	over = true
	cause = last_cause
	winner_slot = int(left.keys()[0]) if left.size() == 1 else -1
	loser_slot = int(last_out.get("slot")) if last_out != null and winner_slot >= 0 else -1
	round_over.emit(winner_slot, loser_slot, cause)


## Voxel losses always use seat order, including already eliminated players.
func losses() -> Array:
	var totals := []
	for slot in wizards.size():
		totals.append(voxels_lost(wizard_of(slot)))
	return totals


## Only living seats can win on time. Compare the two lowest losses so a
## tie for first is a draw regardless of how badly the others were hurt.
func time_up() -> Dictionary:
	if not over and _decide_frame >= 0:
		_decide()
	var lost := losses()
	var res := {"winner": -1, "loser": -1, "cause": "draw", "voxels_lost": lost}
	if over:
		res.winner = winner_slot
		res.loser = loser_slot
		res.cause = cause
		return res
	if teams:
		var half := lost.size() >> 1
		var delta := 0
		for i in half:
			delta += int(lost[i]) - int(lost[i + half])
		if absi(delta) > Tuning.i("duel.time_tie_voxels"):
			res.cause = "time"
			res.winner = 0 if delta < 0 else half
			res.loser = half - res.winner
		return _finish_time(res)
	var live := []
	for slot in lost.size():
		var w := wizard_of(slot)
		if is_instance_valid(w) and not out.has(w.get_instance_id()):
			live.append(slot)
	live.sort_custom(func(a, b): return lost[a] < lost[b])
	if live.size() == 1 or (live.size() >= 2 and lost[live[1]] - lost[live[0]] > Tuning.i("duel.time_tie_voxels")):
		res.cause = "time"
		res.winner = live[0]
		res.loser = live[1] if live.size() == 2 else -1
	return _finish_time(res)


func _finish_time(res: Dictionary) -> Dictionary:
	over = true
	cause = String(res.cause)
	winner_slot = int(res.winner)
	loser_slot = int(res.loser)
	round_over.emit(winner_slot, loser_slot, cause)
	return res
