extends RefCounted
## One physical Piece, still observed by the original paid School Lab thread.
## Its direct and crossing controls are exclusive with the generic pair rider.
const Wire := preload("res://scripts/duel/shadow_wire.gd")


static func begin(c: Node, p: SolidPieces.Piece) -> Node:
	if p == null or not is_instance_valid(c.duel) or not Wire.eligible(c.duel, c.ev):
		return null
	var magic := c.court.get_node_or_null("PartyMagic") as Node
	if not is_instance_valid(magic) or not is_instance_valid(magic.lab):
		return null
	var lab: Node = magic.lab
	if not is_instance_valid(lab.wire):
		lab.wire = Wire.new()
		lab.add_child(lab.wire)
	lab.last_body = p
	lab.wire.watch(p)
	return lab.wire
