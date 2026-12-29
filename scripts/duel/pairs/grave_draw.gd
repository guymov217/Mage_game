extends "res://scripts/duel/pairs/grave_deck.gd"
## The spot under the reticle at payment chooses the pool. A moved
## corpse or later change of aim cannot upgrade or refund a paid roll.
var floor_mark := Vector3.INF


func start() -> void:
	super()
	if retired:
		return
	floor_mark = ground(ticket.sample)
	note("open_pool" if ticket.rich else "bare_pool",ticket.count)
	if floor_mark.is_finite():
		cue("bone_click",floor_mark)


func _marks(out: Array) -> void:
	super(out)
	if not floor_mark.is_finite() or ticket.is_empty() or age>float(cfg.mark_s):
		return
	var u := smoothstep(0.0,float(cfg.mark_s),age)
	var n := 3 if ticket.rich else 1
	var side := flat_aim().cross(UP)
	for i: int in n:
		var center := floor_mark+side*(i-(n-1)*0.5)*0.43+UP*(0.17+0.24*sin(PI*u))
		var color := PINK.lerp(Die.color(ticket.tickets[i%ticket.tickets.size()].id),u)
		Bone.Skull.draw(out,center,-flat_aim(),0.63*(1.0-u*0.72),0.68,0.18+0.52*sin(PI*u),color)
		for j in 7:
			var d := side.rotated(UP,j*TAU/7.0)
			var tip := center+d*(0.12+u*0.49)+UP*0.35*sin(u*PI)
			out.append(VoxelShape.cube(tip,0.073*(1.0-u*0.71),color,0.81))
