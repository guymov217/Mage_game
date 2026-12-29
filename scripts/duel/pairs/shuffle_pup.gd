extends "res://scripts/duel/pairs/sized_hunter.gd"
## Once tamed this actor obeys the ordinary hunter contact law.
func _contact(p: SolidPieces.Piece,h: Dictionary) -> void:
	if dead or not is_instance_valid(pair) or pair.retired or p.ward_hit or p.caster==pair.source or not h.get("first",false) or h.get("collider")!=self:
		return
	if p.caster is Fighter and pair.friend(p.caster):
		return
	if pair.has_method("trade") and p.school not in ["psychic","size","light"] and pair.trade(self):
		return
	super(p,h)
