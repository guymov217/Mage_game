extends "res://scripts/duel/pairs/fourfold.gd"
## Three early shams, one late root. The last stretch belongs to
## the defender. A jumping foe can still land clear of the crack.
const Bloom := preload("res://scripts/duel/pairs/petal_trick.gd")
const Leaf := preload("res://scripts/duel/pairs/grove_art.gd")
var cracks := {}
var knots := []
var shoots := []


func release_look() -> Dictionary:
	return {"chunks":Leaf.BARK,"sparks":[Bloom.Petals[2],Leaf.LEAVES[2]],"light":Bloom.Petals[2],"n":13}


func deliver(f: Fighter,p: VoxelPart) -> void:
	if not _allowed(f) or not _live(p) or cracks.has(f.get_instance_id()):
		return
	var a := ground(f.torso.global_position,2.81)
	if not Bloom.soil(self,a) or not sees(a+UP*0.17,f.torso.global_position):
		note("air_gap")
		return
	var delay := Tuning.f("combo.illusion_nature.wait_s")
	var id := f.get_instance_id()
	var q := {"id":id,"f":f,"base":a,"at":a,"path":[a],"commit":age+delay-float(cfg.tell_s),"due":age+delay,"latched":false}
	cracks[id] = q
	note("crack",a)
	if not opened and not Reveal.marked(f):
		for i in 3:
			var d := flat_aim().rotated(UP,i*TAU/3.0)
			var pt := ground(a+d*0.64+UP*0.43,0.91)
			if Bloom.soil(self,pt) and sees(a+UP*0.17,pt+UP*0.17):
				shoots.append({"at":pt,"born":age,"d":d})
		note("early",shoots.size())


func _follow(q: Dictionary,dt: float) -> void:
	var f: Fighter = q.f
	var a: Vector3 = q.at
	if q.latched:
		return
	if age>=float(q.commit):
		q.latched = true
		note("locked",a)
		return
	var goal := ground(f.torso.global_position,3.12)
	if not Bloom.soil(self,goal) or flat_gap(f,q.base)>float(cfg.leash_m):
		return
	var delta := (goal-a).slide(UP)
	if delta.length()<0.026:
		return
	var step := delta.limit_length(float(cfg.chase_mps)*dt)
	var next := ground(a+step+UP*0.25,0.51)
	if Bloom.soil(self,next) and sees(a+UP*0.12,next+UP*0.12):
		q.at = next
		if next.distance_to(q.path.back())>0.111:
			q.path.append(next)
			if q.path.size()>13:
				q.path.pop_front()


func _rise(q: Dictionary) -> void:
	var f: Fighter = q.f
	var at: Vector3 = q.at
	if not _allowed(f) or f.in_air() or flat_gap(f,at)>float(cfg.grasp_m) or not sees(at+UP*0.13,f.torso.global_position):
		note("clear",at)
		return
	var grip := Bloom.bind(self,f,at)
	if is_instance_valid(grip):
		knots.append(grip)
	else:
		note("resisted",at)


func advance(dt: float) -> void:
	super(dt)
	knots = knots.filter(func(g):return is_instance_valid(g) and not g.done)
	shoots = shoots.filter(func(s):return age-float(s.born)<float(cfg.fake_s))
	for q: Dictionary in cracks.values():
		if not is_instance_valid(q.f) or not q.f.alive or not is_instance_valid(q.f.torso) or not Bloom.soil(self,q.at):
			cracks.erase(q.id)
			continue
		_follow(q,dt)
		if age>=float(q.due):
			cracks.erase(q.id)
			_rise(q)


func _expose() -> void:
	super()
	shoots.clear()


func lit_segment(a: Vector3,b: Vector3,width: float,skin: Fighter) -> void:
	super(a,b,width,skin)
	for q: Dictionary in shoots:
		if _crosses(a,b,q.at+UP*0.25,width+0.44):
			_expose()
			return


func flame(at: Vector3,r: float) -> void:
	for q: Dictionary in cracks.values():
		if _crosses(at,at,q.at+UP*0.08,r+0.23):
			cracks.erase(q.id)
			note("burnt",q.at)
	for g: Node in knots:
		if is_instance_valid(g) and not g.done and _crosses(at,at,g.anchor+UP*0.08,r+0.39):
			g.burn()


func blade(a: Vector3,b: Vector3,r: float) -> void:
	for q: Dictionary in cracks.values():
		if _crosses(a,b,q.at+UP*0.07,r+0.15):
			cracks.erase(q.id)
			note("cut",q.at)
	for g: Node in knots:
		if is_instance_valid(g) and not g.done and _crosses(a,b,g.anchor+UP*0.17,r+0.33):
			g.release("cut")


func active() -> bool:
	return super() or not cracks.is_empty() or not shoots.is_empty() or not knots.is_empty()


func clear_objects() -> void:
	for g: Node in knots:
		if is_instance_valid(g):
			g.release("time")
	knots.clear()
	cracks.clear()
	shoots.clear()
	super()


func _orb(out: Array,a: Vector3,d: Vector3,scale_: float) -> void:
	var side := d.cross(UP).normalized()
	if side.is_zero_approx():
		side = Vector3.RIGHT
	for stem in 3:
		var axis := side.rotated(d,stem*TAU/3.0)
		for i in 9:
			var offset := axis.rotated(d,i*0.34)*sin(i*PI/9.0)*0.096
			var pt := a+(offset-d*(i-3)*0.048)*scale_
			out.append(VoxelShape.cube(pt,0.094*scale_,Leaf.BARK[1] if i%3 else Bloom.Petals[2],0.48))


func _panel(out: Array,a: Vector3,high: bool,t: float) -> void:
	if spec.form!="wall":
		super(out,a,high,t)
		return
	# Give real and false panels the same hooked bramble silhouette.
	var side := flat_aim().cross(UP)
	var stem := a
	for i in 5:
		var arm := side if i%2==0 else -side
		var fork := a+UP*(0.35+i*0.364)+arm*0.074
		var reach := 0.27 if i==0 or i==4 else 0.39
		var bend := fork+arm*reach+UP*0.14
		var tip := bend-arm*0.092+UP*(0.161+0.029*sin(t*2.44+i))
		Etch.line(out,stem,fork,0.095,Leaf.BARK[1],0.48)
		Etch.line(out,fork,bend,0.081,Leaf.LEAVES[2],0.68)
		Etch.line(out,bend,tip,0.063,Leaf.LEAVES[1],0.76)
		Etch.line(out,bend,bend+arm*0.102-UP*0.082,0.052,Snowglass,0.93)
		out.append(VoxelShape.cube(tip,0.106,Bloom.Petals[2],0.85))
		stem = fork


func picture(out: Array,t: float) -> void:
	super(out,t)
	for q: Dictionary in shoots:
		var h := 0.84 if quiet else 0.82+0.38*sin((age-float(q.born))*PI/float(cfg.fake_s))
		Bloom.burst(out,q.at,q.d,h,true)
	for q: Dictionary in cracks.values():
		for i in range(1,q.path.size()):
			Etch.line(out,q.path[i-1]+UP*0.033,q.path[i]+UP*0.033,0.052,Leaf.BARK[0],0.07)
		var tip: Vector3 = q.at+UP*0.041
		for i in 4:
			var d := flat_aim().rotated(UP,TAU*i/4.0)
			var elbow := tip+d*0.156+d.cross(UP)*0.074
			Etch.line(out,tip,elbow,0.051,Leaf.LEAVES[2] if q.latched else Leaf.BARK[2],0.41)
			Etch.line(out,elbow,tip+d*0.28,0.046,Leaf.BARK[1],0.24)
		if q.latched:
			Bloom.flower(out,q.at,0,0.157)
