extends "res://scripts/duel/pairs/field_runner.gd"
## Only the paid hull can curl or support a leash. Cleanup includes
## eviction by a newer summon and control changes outside this cast.


func _contact(p: SolidPieces.Piece,h: Dictionary) -> void:
	if dead or not exposed or p.ward_hit or p.caster==pair.source or not h.get("first",false) or h.get("collider")!=self:
		return
	if p.school=="psychic":
		pair.repel(self)
	elif p.school=="fire":
		retire("burned")
	elif pair.spec.subject=="nature" and p.kind in ["cut","stab"] and p.school=="":
		pair.curl(self)
	else:
		super(p,h)


func retire(reason := "evicted") -> void:
	if dead:
		return
	if is_instance_valid(pair) and pair.has_method("loosen"):
		pair.loosen(self,reason)
	super(reason)
