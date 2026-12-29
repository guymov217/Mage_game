extends "res://scripts/duel/pairs/plate_arc.gd"
## An actual connected plate is the priority conductor. Taking the
## metal off before a Beam pulse removes the gain from that pulse.
var glints := []


func preferred(a: Vector3,b: Vector3) -> Dictionary:
	var choices := []
	for f: Fighter in others():
		if not eligible(f):
			continue
		var p := plate(f)
		if p!=null:
			choices.append({"f":f,"at":p.global_position,"kind":"metal"})
	return Wire.nearest(self,choices,a,a.distance_to(b),a.direction_to(b))


func zap(f: Fighter,p: VoxelPart,a: Vector3,d: Vector3,k: float,linked: bool) -> bool:
	var iron := plate(f)
	var gain := Tuning.f("combo.conduction.mult") if iron!=null else 1.0
	if not super(f,p,a,d,k*gain,linked):
		return false
	if iron!=null:
		note("conducted",iron.part_name)
		glints.append({"p":iron,"local":iron.to_local(a),"end":age+float(cfg.glint_s)})
	else:
		note("plain",f.get_instance_id())
	return true


func tick_images(_dt: float) -> void:
	glints = glints.filter(func(g):return age<float(g.end) and is_instance_valid(g.p) and not g.p.missing and not g.p.severed)


func lingering() -> bool:
	return not glints.is_empty()


func end_images() -> void:
	glints.clear()


func paint(out: Array) -> void:
	super(out)
	if retired:
		return
	var t := 0.0 if quiet else age*7.64
	for q: Dictionary in arcs:
		var axis: Vector3 = q.a.direction_to(q.b)
		var side := axis.cross(UP).normalized()
		for i in range(1,8):
			var at: Vector3 = q.a.lerp(q.b,i/8.0)
			var fin := side.rotated(axis,t+i*0.66)*0.112
			Ink.line(out,at-fin,at+fin,0.061,SKY if i%2 else WHITE,1.09)
	for g: Dictionary in glints:
		var p: VoxelPart = g.p
		if not is_instance_valid(p):
			continue
		var center := p.global_position
		var at := p.to_global(g.local)
		flash(out,at,center,WHITE,0.91,9)
		for i in 5:
			var axis := Vector3.RIGHT.rotated(UP,t+i*TAU/5.0)
			var tip := center+axis*(p.half_ext.length()+0.073)
			Ink.line(out,tip,tip+UP*0.21+axis*0.126,0.046,GOLD,0.82)
	if spec.form=="wall":
		# The bright plate on each live conductor ends in a pair of gilt points.
		var across := flat_aim().cross(UP)
		for post: Vector3 in posts:
			var rim := post+UP*1.42
			var high := rim+UP*0.43
			var low := rim-UP*0.55
			for sign_: float in [-1.0,1.0]:
				var corner := rim+across*(sign_*0.35)
				Ink.line(out,low,corner,0.096,GOLD,0.91)
				Ink.line(out,corner,high,0.086,WHITE,1.06)
				Ink.line(out,corner,corner+UP*0.31,0.067,GOLD,1.17)
			Ink.line(out,rim-across*0.29,rim+across*0.29,0.11,SKY,0.79)
			out.append(VoxelShape.cube(rim,0.174,GOLD,1.16))
