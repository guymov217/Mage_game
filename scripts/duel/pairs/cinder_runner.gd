extends "res://scripts/duel/pairs/sized_hunter.gd"
## A summon has one swept hull, one slot and one journey. Reversal
## sends it out of combat, not back onto its caster or either team.
var ember := false
var fleeing := false
var ash_mark := 0.0
var fuel := 0
var visit := -1.0
var turning := false
var start_k := 1.0
var aim := Vector3.ZERO


func _contact(p: SolidPieces.Piece,h: Dictionary) -> void:
	if dead or not is_instance_valid(pair) or pair.retired or p.ward_hit or p.caster==pair.source or not h.get("first",false) or h.get("collider")!=self:
		return
	if is_instance_valid(p.caster) and pair.friend(p.caster):
		return
	if p.school=="water":
		retire("doused")
	elif p.school=="psychic":
		flee()
	elif ember and p.school not in ["earth","ice"]:
		return
	else:
		super(p,h)


func flee() -> void:
	if dead or fleeing:
		return
	fleeing = true
	face = -face
	waiting = false
	ready_at = pair.age
	until = minf(until,float(pair.age)+0.77)
	pair.trap.clear()
	pair.coat = 0.0
	pair.note("turned",global_position)


func retire(reason := "evicted") -> void:
	if is_in_group(&"ord_ember_hull"):
		remove_from_group(&"ord_ember_hull")
	super(reason)
