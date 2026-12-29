extends RefCounted
## Lobed silk panels, a cinched neck and two short ribbon ends.
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const UP := Vector3.UP
const LILAC := Color("cfafff")
const GOLD := Color("ffa535")
const PEARL := Color("fff6df")
const SHADE := Color("784189")
const PALETTE := [LILAC,GOLD,PEARL,SHADE]


static func bulb(out: Array, at: Vector3, r: float, t: float) -> void:
	var tilt := Vector3.RIGHT * (sin(t * 4.0) * 0.14 * r)
	var knot := at - UP * (1.27 * r) - tilt
	for i in 6:
		var u := i / 5.0
		var width: float = [0.16,0.51,0.76,0.83,0.71,0.36][i]
		var centre := at + UP * ((u * 2.0 - 1.04) * r) + tilt * (u - 0.5)
		var n := 8 if i > 0 else 4
		for j in n:
			var spoke := Vector3.RIGHT.rotated(UP,TAU*j/n)
			var color := SHADE if i < 2 else (PEARL if i == 5 or (i == 4 and j == 2) else LILAC)
			out.append(VoxelShape.cube(centre+spoke*(width*r),r*(0.53 if i in [0,5] else 0.66),color,0.41))
			if j % 2 == 0:
				out.append(VoxelShape.cube(centre+spoke*((width+0.34)*r),r*0.23,GOLD,0.99))
	out.append(VoxelShape.cube(knot,0.46*r,GOLD,1.12))
	for side: float in [-1.0,1.0]:
		var end := knot + (Vector3.RIGHT * side * 0.41 - UP * (0.61 + side*0.16)) * r
		Ink.line(out,knot,end,0.19*r,SHADE if side < 0 else GOLD)


static func paint(c: Node, out: Array) -> void:
	var t: float = 0.0 if c.quiet else c.age
	if not c.jet.is_empty():
		Ink.line(out,c.jet.from,c.jet.to,0.066,LILAC)
		for i in 6:
			var u := fposmod(t*1.2 + float(i)/6.0,1.0)
			var point: Vector3 = c.jet.from.lerp(c.jet.to,u)
			bulb(out,point,0.085*c.at_range(c.jet.from.distance_to(point)),t)
	if not c.trap.is_empty():
		var knot: Vector3 = c.trap.at + UP*0.04
		var bud := knot + UP*(0.29+0.034*sin(t*3.6))
		Ink.line(out,knot,bud,0.033,GOLD)
		bulb(out,bud,0.12,t)
	for q: Dictionary in c.marks + c.fields:
		var active := q.has("end")
		var pulse := sin(t*3.8 + q.at.x*3.0)
		if is_instance_valid(q.get("deck")):
			var centre: Vector3 = q.deck.global_position
			var w := float(c.cfg.deck_m)
			for i in 13:
				var edge := centre + Vector3.RIGHT*w*(i-6)/13.0
				Ink.line(out,edge+Vector3.BACK*w*0.5,edge-Vector3.BACK*w*0.5,w/13.0,GOLD if i in [0,12] else SHADE)
			for i in 4:
				bulb(out,centre+Vector3(0.66,-0.27,0.66).rotated(UP,i*PI/2),0.28,t)
		else:
			var high := 1.28 if c.spec.form == "wall" else 0.72
			var tip: Vector3 = q.at + UP*(high + pulse*0.17)
			Ink.line(out,q.at,tip,0.036,GOLD)
			bulb(out,tip,0.33 if active else 0.21,t)
			for i in 5:
				var u := fposmod(t + i*0.2,1.0)
				out.append(VoxelShape.cube(q.at.lerp(tip,u)+Vector3.RIGHT.rotated(UP,i*2.4)*0.19,0.075,PEARL,0.8))
	for q: Dictionary in c.changes.values():
		var f: Fighter = q.f
		if not is_instance_valid(f) or not is_instance_valid(f.torso):
			continue
		var centre := f.torso.global_position
		var bob := sin(t*6.1)*0.04
		var crown := f.head.global_position if is_instance_valid(f.head) else centre
		# Keep the centre open for the face, crosshair and wand.
		for i in 8:
			var axis := Vector3.RIGHT.rotated(UP,TAU*i/8.0)
			var hem := centre + axis*0.19 - UP*0.39
			var belly := centre + axis*(0.38+bob)
			var shoulder := centre + axis*0.27 + UP*0.31
			Ink.line(out,hem,belly,0.052,GOLD)
			Ink.line(out,belly,shoulder,0.064,LILAC)
			var dot := centre + axis*0.49 + UP*(fposmod(t+i*0.31,1.1)-0.4)
			out.append(VoxelShape.cube(dot,0.068,PEARL,0.89))
		var hat := crown + UP*(0.62+bob)
		Ink.line(out,crown+UP*0.23,hat,0.032,GOLD)
		bulb(out,hat,0.16,t)
	for q: Dictionary in c.pops:
		var u := clampf((c.age-float(q.born))/0.48,0.0,1.0)
		if u < 0.39:
			bulb(out,q.at,(1.0-u*2.4)*0.31,t)
		for i in 16:
			var axis := Vector3.RIGHT.rotated(UP,i*2.4) + UP*(sin(i*1.7)+0.22)
			var point: Vector3 = q.at + axis*(0.28 if c.quiet else u*0.93)
			out.append(VoxelShape.cube(point,0.095*(1.0-u),PALETTE[i%4],0.94))
