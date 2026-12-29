extends "res://scripts/duel/pairs/gust_deck.gd"
## A gust shows honest cargo at the leading lip. The coloured core
## may lie until Time fixes it. The roll does not pay extra hits.
var showing := false
var material := ""


func start() -> void:
	_setup()
	if ticket.is_empty() or ticket.tickets.size()!=1:
		retire()
		return
	var art: Dictionary = Tuning.value("combo.chaos.air_carry_fx")
	material = art.get(truth,"")
	note("leading_edge",material)
	if spec.form in ["bolt","burst"]:
		showing = true
		return
	super()


func step(dt: float) -> void:
	super(dt)
	if not retired and showing and age>=float(cfg.show_s):
		showing = false
		super.start()


func over() -> bool:
	return not showing and super()


func retire() -> void:
	showing = false
	super()


func _lip() -> Vector3:
	var k := clampf(age/float(cfg.show_s),0.0,1.0)
	return ev.tip+ev.aim_dir*(0.29+k*0.83)


func felt(school: String,at: Vector3,r: float,energy: float,from_: Vector3) -> void:
	if retired:
		return
	if school=="time" or school=="earth":
		var axis := Geometry3D.get_closest_point_to_segment(at,ev.tip,_lip())
		var width := 0.26+0.44*clampf(age/float(cfg.show_s),0.0,1.0)
		var held := showing and at.distance_to(axis)<=r+width and sees(at,axis)
		for native: Node in _live_plays():
			if _hit_roll(native,at,r):
				held = true
		if held:
			if school=="earth":
				note("grounded",at)
				retire()
				return
			fixed = true
			hint = truth
			note("fixed",truth)
			cue("prism_ray",at)
		if school=="time":
			return
	super(school,at,r,energy,from_)


func _cargo(out: Array,at: Vector3,d: Vector3,side: Vector3,n: int) -> void:
	var color := Die.color(truth)
	match material:
		"droplets","blood":
			out.append(VoxelShape.cube(at,0.085,color,0.74))
			out.append(VoxelShape.cube(at-d*0.075+UP*0.052,0.052,color,1.16))
		"frost":
			for i in 3:
				var spoke := side.rotated(d,i*PI/3.0)*0.095
				Etch.line(out,at-spoke,at+spoke,0.033,color,1.18)
		"sparks","embers":
			var end := at+d*0.094+UP*0.069
			Etch.line(out,at-d*0.081,end,0.035,color,1.33)
			Etch.line(out,end,end+d*0.047-UP*0.063,0.029,GLINT,1.36)
		"petals","feathers","paper":
			var slant := side.rotated(d,n*1.713)
			for edge: float in [-1.0,1.0]:
				Etch.line(out,at+slant*0.091,at+edge*d*0.089,0.059,color,0.83)
		"notes":
			out.append(VoxelShape.cube(at,0.088,color,1.1))
			Etch.line(out,at,at+UP*0.136,0.031,color,1.23)
		_:
			out.append(VoxelShape.cube(at,0.084+0.027*(n%2),color,0.67))
			out.append(VoxelShape.cube(at+side*0.079-d*0.071,0.061,color,0.42))


func _front(out: Array,pt: Vector3,d: Vector3,r: float) -> void:
	var side := d.cross(UP).normalized()
	if side.is_zero_approx():
		side = flat_aim().cross(UP)
	var t := 0.0 if quiet else age
	var hue := Die.color(truth if fixed or told.has("pressure") else hint)
	for i in 13:
		var radial := side.rotated(d,TAU*i/13.0+t*3.41)
		var tip := pt+radial*r*(0.62+0.22*sin(i*4.03+2.1*t))
		var root := pt-d*(0.38+0.19*sin(t*12+i))
		Etch.line(out,root+radial*r*0.19,tip,0.039,GLINT if i%3 else MINT,0.81)
		_cargo(out,tip+d*(0.097+0.047*sin(i+7*t)),d,side,i)
		out.append(VoxelShape.cube(root+radial*r*0.11,0.076,hue if i%3 else PINK,1.3))


func _marks(out: Array) -> void:
	if retired or material.is_empty():
		return
	var k := clampf(age/float(cfg.show_s),0.0,1.0)
	if showing or age<float(cfg.mark_s):
		_front(out,_lip(),ev.aim_dir,0.16+0.51*k)
	for p: SolidPieces.Piece in thrown:
		if p.in_flight():
			_front(out,p.pos,p.vel.normalized() if not p.vel.is_zero_approx() else flat_aim(),0.46)
	if not trap.is_empty():
		_front(out,trap.at+UP*0.61,UP,0.68)
	if coat>0.0 and is_instance_valid(casting_arm()):
		_front(out,casting_arm().global_position+UP*0.34,UP,0.29)
