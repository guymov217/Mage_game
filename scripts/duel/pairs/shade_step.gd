extends "res://scripts/duel/pairs/loom_wisp.gd"
## The preview is the promise. If either end stops being safe, there is
## no substitute destination. The rig never intersects a floor or wall.
const Plot := preload("res://scripts/duel/pairs/dark_plot.gd")
const Route := preload("res://scripts/duel/pairs/shell_routes.gd")
const Floor := preload("res://scripts/duel/pairs/open_grave_exit.gd")
const Pass := preload("res://scripts/duel/pairs/portal_transit.gd")
const Reveal := preload("res://scripts/duel/pairs/flare_reveal.gd")
const TEAL := Color("55dcc2")
var gates := []
var exits := {}
var self_step := false


func _ready_to_go(f: Fighter) -> bool:
	if not is_instance_valid(f) or not f.alive or not is_instance_valid(f.torso) or f.has_meta(Pass.OWNER) or f.has_meta(Pass.DODGE):
		return false
	if Reveal.marked(f) or not Route.eligible(self,f):
		return false
	if f!=source and not Pass.allowed(self,f):
		return false
	return int(Tuning.value("lab.freefall").pass_limit)>0 and Tuning.i("combo.zone_control_hits")>0


func _find(f: Fighter,base: Vector3) -> Vector3:
	var dir := (base-source.torso.global_position).slide(UP).normalized()
	if dir.is_zero_approx() or f==source:
		dir = -flat_aim()
	var best := INF
	var exit := Vector3.INF
	var far := Tuning.f("combo.shade_step.range_m")
	# Stable sampling. Prefer a longer passage on a tie. The extra checks
	# are paid only for a candidate darker than the last valid floor.
	for n in 14:
		var axis := dir.rotated(UP,n*TAU/14.0)
		if spec.form=="nova" and axis.dot(dir)<0.18:
			continue
		var step := far*(0.94 if n%2==0 else 0.67)
		var foot := Floor._floor(self,base+axis*step)
		if not foot.is_finite() or absf(foot.y-base.y)>0.18 or not Route.clear_line(self,base,foot):
			continue
		var overlap := false
		for g: Dictionary in gates:
			if g.to.distance_to(foot)<1.45:
				overlap = true
				break
		if overlap:
			continue
		var value := Plot.lux(self,foot+UP*0.74)
		if value>=float(cfg.shade_lux) or value>=best:
			continue
		if not Floor.clear(self,f,base,foot,float(cfg.rise_m)):
			continue
		best = value
		exit = foot
		if is_zero_approx(best):
			break
	return exit


func _offer(f: Fighter) -> void:
	if retired or not _ready_to_go(f) or gates.size()>=int(cfg.gate_n) or exits.has(f.get_instance_id()):
		return
	var base := ground(f.torso.global_position)
	if not base.is_finite() or not Floor._stand(self,base):
		return
	var to := _find(f,base)
	if not to.is_finite():
		note("bright_or_blocked",f)
		return
	var g := {"id":f.get_instance_id(),"f":f,"base":base,"to":to,"rise":float(cfg.rise_m),"bone":{},
		"born":age,"passed":false,"due":age+float(cfg.wait_s)}
	gates.append(g)
	exits[g.id] = true
	note("passage",to)
	cue("bubble_in",base)


func _after_contact(f: Fighter,_at: Vector3,_k: float) -> void:
	if spec.form!="imbue":
		_offer(f)


func _snag(h: HitEvent,p: VoxelPart) -> void:
	if coat>0.0 and is_instance_valid(p) and h.momentum()>0.0:
		self_step = true
	super(h,p)


func snag_grab(holder: Node,at: Vector3) -> void:
	if coat>0.0:
		self_step = true
	super(holder,at)


func _cross_gate(g: Dictionary) -> void:
	var f: Fighter = g.f
	if not _ready_to_go(f) or not is_instance_valid(source) or not source.alive:
		note("escaped")
		return
	var base := ground(f.torso.global_position)
	if not base.is_finite() or base.distance_to(g.to)>Tuning.f("combo.shade_step.range_m") or Plot.lux(self,g.to+UP*0.74)>=float(cfg.shade_lux):
		note("bright_or_blocked",f)
		return
	# Check the current standing plane, complete carried geometry, fixed
	# exit, pass claim and movement again at the actual crossing.
	if (base-(g.base as Vector3)).slide(UP).length()>float(cfg.mouth_m) or absf(base.y-g.base.y)>0.14:
		note("escaped",f)
		return
	# The solver may have moved the feet to another tread during the
	# warning. Translate by the current foot height, not the old one.
	var entry: Vector3 = g.base
	g.base = base
	var outcome := Route.cross(self,g)
	g.base = entry
	if not g.passed:
		note(outcome,f)
		return
	if f!=source:
		var span := float(cfg.fall_s)*clampf(float(home.room.dazes(f)),0.0,1.0)
		if f is Creature:
			(f as Creature).stagger = maxf((f as Creature).stagger,span*0.67)
		elif span>0.0:
			f.reel_t = span
			f.reel_s = span
			f.reel_v = g.base.direction_to(g.to).slide(UP)*0.77
	cue("bubble_out",g.to)
	note("passed",f)


func work(dt: float) -> void:
	super(dt)
	if retired:
		return
	if self_step:
		self_step = false
		_offer(source)
	for g: Dictionary in gates.duplicate():
		if g.passed:
			if age>float(g.born)+0.34:
				gates.erase(g)
			continue
		if not is_instance_valid(g.f) or not g.f.alive or flat_gap(g.f,g.base)>float(cfg.mouth_m):
			gates.erase(g)
			note("escaped")
		elif age>=float(g.due):
			_cross_gate(g)
			if not g.passed:
				gates.erase(g)


func arcane(at: Vector3,r: float) -> void:
	for g: Dictionary in gates.duplicate():
		if not g.passed and (at.distance_to(g.base)<r+0.89 or at.distance_to(g.to)<r+0.89):
			gates.erase(g)
			note("sealed",g.to)


func lit_segment(a: Vector3,b: Vector3,w: float,skin: Fighter) -> void:
	super(a,b,w,skin)
	for g: Dictionary in gates.duplicate():
		if g.passed:
			continue
		var eye: Vector3 = g.to+UP*0.51
		var near_ := Geometry3D.get_closest_point_to_segment(eye,a,b)
		if skin==g.f or (eye.distance_to(near_)<w+0.83 and sees(eye,near_)):
			gates.erase(g)
			note("lit",g.to)


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	super(school,at,r,energy,from)
	if school=="light":
		lit_segment(at,at+UP*0.92,r,null)


func busy() -> bool:
	return super() or not gates.is_empty() or self_step


func retire() -> void:
	self_step = false
	gates.clear()
	super()


func paint(out: Array) -> void:
	super(out)
	var t := 0.0 if _quiet else age
	for q: Dictionary in mounts:
		for i in 8:
			var axis := Vector3.RIGHT.rotated(UP,i*TAU/8.0)
			for j in 5:
				var point: Vector3 = q.foot+axis*float(q.r)*(0.81-0.11*j)+UP*(0.06+(0.42 if q.kind in ["wall","raise"] else 0.096)*j)
				out.append(VoxelShape.cube(point,0.16,TEAL if j==1 and i%2==1 else Night.INK[j%2],0.0))
	for g: Dictionary in gates:
		for is_exit: bool in [false,true]:
			var spot: Vector3 = g.to if is_exit else g.base
			var along: Vector3 = g.base.direction_to(g.to).slide(UP).normalized()
			var spin := 1.0 if is_exit else -1.0
			for i in 6:
				for j in 10:
					var u := j/9.0
					var d := along.rotated(UP,TAU*i/6.0+spin*(1.51*u+t))
					var at := spot+d*(0.08+u*0.71)+UP*(0.058+0.071*u)
					out.append(VoxelShape.cube(at,0.18-0.081*u,TEAL if i%2==0 and j==8 else Night.INK[j%2],0.0))
			var k := clampf((age-float(g.born))/(0.34 if g.passed else float(cfg.wait_s)),0.0,1.0)
			var h := (k if g.passed else 1.0-k) if is_exit else (0.0 if g.passed else k)
			for i in 22:
				var d := along.rotated(UP,TAU*i/22.0+t)
				var lip := spot+d*0.49+UP*(0.083+1.28*h*(0.55+0.44*sin(3.0*i)))
				out.append(VoxelShape.cube(lip,0.157,TEAL if is_exit and i%4==1 else Night.INK[i%2],0.0))
