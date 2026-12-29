extends "res://scripts/duel/pairs/night_draw.gd"
## Shadow chooses what rides its wisp. The cast has already committed
## to the school before the observer sees the first, fallible fleck.
var exposed := false
var reveal_at := -1.0
var read_at := 0.0


static func opening(config: Dictionary, cast: int, seed_: int) -> Dictionary:
	var die := VfxSeed.rng(cast,"twilight_lottery",seed_)
	var mind := die.randf()<Tuning.f("combo.chaos.mind_bias")
	var id := Die.pick(config.mind if mind else config.other,die)
	var hint_ := id if die.randf()<float(config.tell) else Die.pick(config.mind+config.other,die,id)
	return {"id":id,"hint":hint_,"mind":mind}


func _seed() -> void:
	if ticket.is_empty():
		ticket = opening(cfg,cast_id,home.room.seed_of())
		hint = ticket.hint


func release_look() -> Dictionary:
	_seed()
	return {"chunks":[Night.INK[0],Night.INK[2],Die.color(hint).darkened(0.54)],
		"sparks":[],"light":Color.BLACK,"n":14}


func start() -> void:
	_setup()
	_delegate(ticket.id)
	if not is_instance_valid(actor):
		return
	# Keep the actual carrier and sweep. Its native school-specific
	# picture would give away the result even in complete darkness.
	if spec.form=="bolt":
		for piece: Node in actor.get_children():
			if piece is Carrier:
				piece.paint = _flight
				piece.glow = Color.BLACK
		_read()
	cue("mud_out",ev.tip)


func _read() -> void:
	if retired or exposed or not is_instance_valid(actor):
		return
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and (actor.look.bright or Plot.lux(self,p.pos)>=float(cfg.expose_lux)):
			exposed = true
			reveal_at = age
			note("exposed",ticket.id)
			cue("snow_glint",p.pos)
			return


func step(dt: float) -> void:
	super(dt)
	if not retired and not exposed and age>=read_at and not thrown.is_empty():
		read_at = age+0.026
		_read()


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	super(school,at,r,energy,from)
	if school=="light":
		_read()


func lit_segment(a: Vector3,b: Vector3,width: float,skin: Fighter) -> void:
	super(a,b,width,skin)
	_read()


func _flight(t: float, speed: float) -> Array:
	var out := []
	if not is_instance_valid(actor):
		return out
	var visible_k := smoothstep(0.0,0.105,age-reveal_at) if exposed else 0.0
	var tint := Die.color(ticket.id) if exposed else Die.color(hint).darkened(0.59)
	var phase := 0.0 if quiet else 3.7*t
	for i in 21:
		var u := i/20.0
		var z := minf(1.31,t*speed+0.31)*u-0.23
		var axis := Vector3(cos(phase+4.3*u),sin(phase+4.3*u),0.0)
		for side: float in [-1.0,1.0]:
			var at := Vector3.BACK*z + axis*(0.036+0.165*sin(PI*u))*side
			var ink: Color = Night.INK[i%3]
			out.append(VoxelShape.cube(at,0.118-u*0.061,ink.lerp(tint,visible_k),0.0))
			if actor.look.haze and i%3==0:
				out.append(VoxelShape.cube(at+axis*side*0.084,0.053,Night.INK[3],0.0))
		if i in [2,3,9,15] or exposed:
			out.append(VoxelShape.cube(Vector3.BACK*z,0.064+visible_k*0.043,tint,0.0))
	return out


func _marks(out: Array) -> void:
	var side := flat_aim().cross(UP)
	var tint := Die.color(hint).darkened(0.43)
	if age<end_at:
		var drift := minf(age*5.7,1.17)
		var k := smoothstep(0.0,0.19,end_at-age)
		for i in 15:
			var u := i/14.0
			var at := ev.tip+ev.aim_dir*(0.58+u*0.71+drift)+side*sin(u*TAU)*0.12
			out.append(VoxelShape.cube(at,0.072*k,tint if i%4==0 else Night.INK[1],0.0))
	if spec.form!="wall" or not is_instance_valid(actor) or actor.retired:
		return
	# Separate drooping strings, one suspended lozenge per real post.
	for q: Dictionary in actor.mounts:
		if q.kind!="wall" or not q.alive:
			continue
		var i: int = actor.posts.find(q.foot)
		# The same school may be rolled underneath this trim. Hang
		# high and low fortune charms above its native silhouette so
		# even a rolled Blackout still reads as a lottery at a distance.
		var high := i % 2 == 0
		var mid: Vector3 = q.foot + UP * (2.91 if high else 2.26)
		if high:
			for k: int in range(-4, 5):
				var crest := mid + side * (k * 0.082) + UP * (0.82 - 0.061 * absf(k))
				out.append(VoxelShape.cube(crest, 0.098, tint if k else Color("ffe6a7"), 0.53))
			out.append(VoxelShape.cube(mid + UP * 0.68, 0.126, Night.INK[2], 0.0))
		for j in 11:
			var p := mid - UP*j*0.091
			out.append(VoxelShape.cube(p,0.087,Night.INK[1],0.0))
		for j in 20:
			var angle := j*TAU/20.0
			var x := cos(angle)
			var y := sin(angle)
			var radial := (side*x*0.34+UP*y*0.57)/(absf(x)+absf(y))
			out.append(VoxelShape.cube(mid+radial,0.124,Night.INK[1] if j%4 else tint,0.0))
		out.append(VoxelShape.cube(mid,0.188,tint.lightened(0.27),0.58))
