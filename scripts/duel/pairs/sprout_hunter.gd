extends "res://scripts/duel/pairs/sized_hunter.gd"
## The dying animal owns the one handoff. Eviction, a dispel, fire
## and scene cleanup never manufacture healing on the empty floor.


func _contact(p: SolidPieces.Piece,h: Dictionary) -> void:
	if dead or not is_instance_valid(pair) or pair.retired or p.caster==pair.source or p.ward_hit or h.get("collider")!=self or not h.get("first",false):
		return
	if p.school=="fire":
		retire("scorched")
		return
	super(p,h)


func retire(reason := "evicted") -> void:
	if dead:
		return
	var drop: bool = reason in ["slain","withered"] and is_instance_valid(pair) and not pair.retired
	var spot := floor_at(global_position,3.1) if drop else Vector3.INF
	super(reason)
	if spot.is_finite():
		pair.seedling(spot)
