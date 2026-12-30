extends "res://scripts/duel/pairs/mind_lot.gd"
## The other order has no private history read. Its public signal
## comes from a snapshot of visible, unobstructed physical work.


func release_look() -> Dictionary:
	_seed()
	var hue := Die.color(hint) if not hint.is_empty() else PINK
	return {"chunks":[hue,PINK],"sparks":[hue,hue],"light":PINK,"n":11}


func _marks(out: Array) -> void:
	super(out)
	if retired or age>float(cfg.mark_s):
		return
	var t := age/float(cfg.mark_s)
	var i := 0
	for card: Dictionary in ticket.tickets:
		for id: String in card.seen:
			var p: Vector3 = card.seen[id]
			var u := 0.55 if quiet else clampf(1.0-absf(t-0.14*float(i%5)-0.14)*3.31,0.0,1.0)
			i += 1
			if u<=0.05:
				continue
			var d := flat_aim().cross(UP)
			for s: float in [1.0,-1.0]:
				var start := p+UP*(0.13+u*0.11)
				Etch.line(out,start,start+d*0.28*s+UP*0.22,0.054,PINK,0.71)
				Etch.line(out,start,start+d*0.16*s-UP*0.17,0.046,Die.color(id),0.84)
