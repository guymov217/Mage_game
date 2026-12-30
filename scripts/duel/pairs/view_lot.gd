extends "res://scripts/duel/pairs/mind_lot.gd"
## The other order has no private history read. Its public signal
## comes from a snapshot of visible, unobstructed physical work.


func release_look() -> Dictionary:
	_seed()
	var hue := Die.color(hint) if not hint.is_empty() else PINK
	return {"chunks":[hue,PINK],"sparks":[hue,hue],"light":PINK,"n":11}


# Public sight has two raised viewfinder corners and a slow travelling
# prism. It traces the real child's span and vanishes with that pane.
func _memory_frame(out: Array,at: Vector3,side: Vector3,span: float) -> void:
	var crystal := Color("86f4ff")
	var pearl := Color("effaff")
	var w := clampf(0.121*span,0.094,0.181)
	var h := minf(span,1.52)
	for sign_: float in [-1.0,1.0]:
		var across := side*(span*sign_)
		var corner := at+across*0.95+UP*h*0.82
		var start := at+across*0.95+UP*h*0.14
		Etch.line(out,start,corner,w,crystal,0.87)
		Etch.line(out,corner,corner-across*0.54,w,crystal,0.87)
		Etch.line(out,corner-UP*h*0.33,corner-across*0.33,w*0.77,PINK,0.72)
		out.append(VoxelShape.cube(corner,w*1.28,pearl,1.07))
	var scan := 0.0 if quiet else sin(age*2.43)*0.31
	var prism := at+side*(span*scan)+UP*h*0.97
	for j: float in [-1.0,1.0]:
		var wing := prism+side*(span*0.17*j)
		Etch.line(out,wing,prism-UP*h*0.18,w*0.72,PINK,0.69)
		Etch.line(out,wing,prism+UP*h*0.18,w*0.72,pearl,0.88)
	out.append(VoxelShape.cube(prism,w,crystal,1.01))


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
