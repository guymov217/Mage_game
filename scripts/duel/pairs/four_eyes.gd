extends "res://scripts/duel/pairs/false_lens.gd"
## The blunt hit needs no gaze. The single confusion samples the
## real threat's line on contact before the defender is displaced.
const Mind := preload("res://scripts/duel/pairs/mind_motion.gd")
const Sight := preload("res://scripts/duel/pairs/psychic_sight.gd")
var watched := {}
var turns := {}


func _touch(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,k: float) -> bool:
	if not _allowed(f) or _touched.has(f.get_instance_id()):
		return false
	var from := Sight.point(source)
	if spec.form in ["wall","raise","rune"]:
		from = at-d.slide(UP).normalized()*0.61
	watched[f.get_instance_id()] = Sight.sees(self,f,from) and not home.blinded(f)
	return super(f,p,at,d,k)


func deliver(f: Fighter,_p: VoxelPart) -> void:
	var id := f.get_instance_id()
	if not watched.get(id,false):
		note("averted",id)
		return
	if Mind.invert(self,f,minf(Mind.span(self),float(cfg.limit_s))):
		# Only the viewed lens bends a sidestep. The defender can
		# always back out of the lane or advance, even after a turn.
		var turn := Mind.current(f)
		turn.sideways = true
		turns[id] = f
		note("confused",id)
	else:
		note("resisted",id)


func _clear(id: int) -> void:
	if is_instance_valid(turns[id]):
		Mind.clear_cast(self,turns[id])
	turns.erase(id)


func lit_segment(a: Vector3,b: Vector3,width: float,skin: Fighter) -> void:
	super(a,b,width,skin)
	for id: int in turns.keys():
		var f: Fighter = turns[id]
		if not is_instance_valid(f) or skin==f or _crosses(a,b,Sight.point(f),width+0.42) or _crosses(a,b,f.torso.global_position,width+0.56):
			_clear(id)
			_expose()
			note("cleared",id)


func advance(dt: float) -> void:
	super(dt)
	for id: int in turns.keys():
		var f: Fighter = turns[id]
		if not is_instance_valid(f) or not Mind.owns(self,f) or Reveal.marked(f):
			_clear(id)


func active() -> bool:
	return super() or Mind.busy(self)


func clear_objects() -> void:
	for id: int in turns.keys():
		_clear(id)
	watched.clear()
	super()


func _orb(out: Array,a: Vector3,d: Vector3,scale_: float) -> void:
	var side := d.cross(UP).normalized()
	if side.is_zero_approx():
		side = Vector3.RIGHT
	var iris := [Color("fd99b6"),Color("fbdd82"),Color("80dbd6"),Color("ad87ff")]
	for j in 12:
		var x := side.rotated(d,TAU*j/12.0)
		var y := side.rotated(d,TAU*(j+1)/12.0)
		var frame := a-d*(0.15+0.034*sin(j*PI/3.0))*scale_
		Etch.line(out,a+x*0.219*scale_,a+y*0.219*scale_,0.044,iris[j/3],1.06)
		Etch.line(out,frame+x*0.142*scale_,frame+y*0.142*scale_,0.033,spare,0.83)
	out.append(VoxelShape.cube(a+d*0.053,0.109*scale_,Snowglass,1.31))


func picture(out: Array,t: float) -> void:
	super(out,t)
	for f: Fighter in turns.values():
		var eye := Sight.point(f)
		if eye.is_finite():
			for i in 5:
				var axis := flat_aim().rotated(UP,t*3.64+i*TAU/5.0)
				var tip := eye+axis*0.294+UP*0.28
				Etch.line(out,tip,tip+axis.cross(UP)*0.137,0.057,ink,0.83)
