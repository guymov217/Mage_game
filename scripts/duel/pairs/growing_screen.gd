extends RefCounted
## The same growing branch defines both the projectile screen and
## the visible thorns. It never disables walking, aiming or jumping.
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const BARK := Color("773b29")
const JADE := Color("458037")
const LEAF := Color("a7ed55")
const GOLD := Color("ffca5e")
const UP := Vector3.UP


static func add(c: Node,a: Vector3,r: float,tall: float,born: float,grow: float,until: float,zone := 0,prop: Breakable = null) -> void:
	if not a.is_finite() or c.roots.size()>=int(c.cfg.max_stems):
		return
	for other: Dictionary in c.roots:
		if other.at.distance_squared_to(a)<0.089:
			return
	c.roots.append({"at":a,"r":r,"high":tall,"born":born,"grow":grow,"end":until,"zone":zone,
		"prop":prop,"wood":prop!=null,"i":c.roots.size()})
	if not c.court.solid.blade_walls.has(c):
		c.court.solid.blade_walls.append(c)
	c.note("wood" if prop!=null else "hedge",a)


static func height(c: Node,q: Dictionary) -> float:
	return float(q.high)*clampf((float(c.age)-float(q.born))/float(q.grow),0.0,1.0)


static func living(c: Node,q: Dictionary) -> bool:
	return not c.retired and float(c.age)<float(q.end) and (not q.wood or (is_instance_valid(q.prop) and not q.prop.broken and not q.prop.is_queued_for_deletion()))


static func detach(c: Node) -> void:
	if is_instance_valid(c.court) and is_instance_valid(c.court.solid):
		c.court.solid.blade_walls.erase(c)


static func cross(c: Node,p: SolidPieces.Piece,motion: Vector3) -> Dictionary:
	if c.retired or not c.home.live() or not is_instance_valid(c.source) or not c.source.alive or p.ward_hit or p.state!=SolidPieces.FLY or motion.is_zero_approx() or p.cast==c.cast_id and p.caster==c.source:
		return {}
	var best := {}
	for q: Dictionary in c.roots:
		var h := height(c,q)
		if h<0.31 or not living(c,q):
			continue
		var half := Vector3(float(q.r),h*0.5,float(q.r))+Vector3.ONE*p.radius
		var box := AABB(q.at+UP*h*0.5-half,half*2.0)
		if box.has_point(p.pos):
			continue
		var a: Variant = box.intersects_segment(p.pos,p.pos+motion)
		if a==null or not c.sees(p.pos,a):
			continue
		var t := p.pos.distance_to(a)/maxf(0.0001,motion.length())
		if t<float(best.get("fraction",INF)):
			best = {"curtain":c,"fraction":t,"at":a,"stem":q}
	return best


static func stop(c: Node,p: SolidPieces.Piece,cut: Dictionary) -> bool:
	if p.state!=SolidPieces.FLY or not cut.has("stem") or not c.roots.has(cut.stem) or not living(c,cut.stem):
		return false
	if p.school in ["fire","blades"] or p.kind=="cut":
		c.roots.erase(cut.stem)
		c.note("burnt" if p.school=="fire" else "cut",cut.at)
		return false
	p.pos = cut.at
	p.state = SolidPieces.GONE
	p.outcome = "blocked"
	c.note("screened",p.cast)
	c.cue("root_snap",cut.at)
	c.splash(cut.at,UP,7,1.55,0.057,[BARK,LEAF,GOLD],0.74)
	return true


static func sever(c: Node,a: Vector3,b: Vector3,r: float,why: String) -> void:
	for q: Dictionary in c.roots.duplicate():
		var mid: Vector3 = q.at+UP*0.24
		var close := a if a==b else Geometry3D.get_closest_point_to_segment(mid,a,b)
		var point: Vector3 = q.at+UP*clampf(close.y-q.at.y,0.08,maxf(0.09,height(c,q)))
		if point.distance_to(close)<=r+float(q.r) and c.sees(close,point):
			c.roots.erase(q)
			c.note(why,q.at)
			c.cue("root_snap",point)
			c.splash(point,UP,6,1.37,0.058,[JADE,BARK,GOLD],0.68)


static func draw(c: Node,out: Array,t: float) -> void:
	for q: Dictionary in c.roots:
		var h := height(c,q)
		if h<0.065 or not living(c,q):
			continue
		var a: Vector3 = q.at+UP*0.041
		var root: Vector3 = c.flat_aim().rotated(UP,2.41*int(q.i))
		var width := float(q.r)
		var bend := root*width*0.46
		var mid := a+UP*h*0.52-bend
		var tip := a+UP*h+bend+root*0.059*sin(t*3.21+int(q.i))
		Ink.line(out,a,mid,0.15,BARK,0.21)
		Ink.line(out,mid,tip,0.127,JADE,0.43)
		for n in 4:
			var axis := root.rotated(UP,n*2.31)
			var leaf := mid.lerp(tip,0.07+0.21*n)
			var point := leaf+axis*width+UP*0.077
			Ink.line(out,leaf,point,0.093,LEAF if n%2 else JADE,0.77)
			Ink.line(out,point,point+axis*0.088+UP*0.094,0.047,GOLD,1.03)
