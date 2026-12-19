class_name RoundRules
extends Node
## A round's end by the body (docs/DESIGN.md "מצבי משחק" and "ידיים: יד אחת ממשיכה, בלי ידיים מפסידים"): a wizard is out
## of the round when he dies (his head off: "decap", the brain, the heart, bled out...) or when both his hands are off
## ("hands"); the round is over when one wizard (a slot) is left. It only listens and tells: Fighter.died and the hands
## (Fighter.hand_off, checked each physics step) -> `out` per wizard, then `round_over` once. The duel's scoring, timer
## and the next round are the duel controller's (Step 7). One per courtyard (Courtyard.build).

signal wizard_out(w: Node, cause: String)
signal round_over(winner_slot: int, loser_slot: int, cause: String)

var wizards: Array = []     # the Wizard nodes it watches
var out := {}               # Wizard instance id -> cause
var over := false
var cause := ""             # the cause that ended the round ("decap", "hands", "bleed", ...)
var winner_slot := -1


static func attach(holder: Node) -> RoundRules:
	var r := RoundRules.new()
	r.name = "RoundRules"
	holder.add_child(r)
	return r


## Watch `w` (a Wizard: its `f` is the Fighter).
func watch(w: Node) -> void:
	if wizards.has(w):
		return
	wizards.append(w)
	var fi: Fighter = w.get("f")
	if fi != null:
		fi.died.connect(func(_f: Fighter, why: String) -> void: _out(w, why))


func _physics_process(_dt: float) -> void:
	for w in wizards:
		if not is_instance_valid(w) or out.has(w.get_instance_id()):
			continue
		var fi: Fighter = w.get("f")
		if fi != null and is_instance_valid(fi) and fi.arm.has("L") and fi.hand_off("L") and fi.hand_off("R"):
			_out(w, "hands")   # (both hands off: he cannot cast, and he has lost the round, as if he fell)


func _out(w: Node, why: String) -> void:
	if not is_instance_valid(w) or out.has(w.get_instance_id()):
		return
	out[w.get_instance_id()] = why
	wizard_out.emit(w, why)
	if over:
		return
	var left := []
	for o in wizards:
		if is_instance_valid(o) and not out.has(o.get_instance_id()):
			left.append(o)
	var slots := {}
	for o in left:
		slots[int(o.get("slot"))] = true
	if slots.size() <= 1:
		over = true
		cause = why
		winner_slot = int(slots.keys()[0]) if slots.size() == 1 else -1
		round_over.emit(winner_slot, int(w.get("slot")), why)
