extends "res://scripts/duel/pairs/sized_hunter.gd"
## The resistance belongs to the hit hull. It disappears immediately
## on a Space contact, even between two contacts in the same step.


func _contact(p: SolidPieces.Piece,h: Dictionary) -> void:
	if dead or not is_instance_valid(pair) or pair.retired or p.ward_hit or p.caster==pair.source or not h.get("first",false) or h.get("collider")!=self:
		return
	if p.school=="space":
		pair.unbind(self)
		return
	if p.school in ["psychic","size"]:
		super(p,h)
		return
	var damage := clampf(p.mass_kg*float(h.get("speed",p.vel.length()))*0.22,0.27,3.54)
	pair.take_contact(self,p.school,p.kind,damage)
