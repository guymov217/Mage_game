extends "res://scripts/duel/pairs/psychic_gaze.gd"
## The gaze predicts a real place in the arena. A shoot has to fit
## there, grow and stand in the way before a shot can be intercepted.
const Garden := preload("res://scripts/duel/pairs/sight_garden.gd")
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const LEAF := Color("97e542")
const MOSS := Color("388241")
const ROSE := Color("ff7291")
const BARK := Color("763f28")
var stand: Garden
var watchers := {}
var reply := {}
var quiet := false


func start() -> void:
	stand = Garden.new(self)
	lasting = true
	quiet = is_instance_valid(court.hud) and court.hud.reduce_motion
	super()


func core() -> Color:
	return MOSS


func _strike_eye(f: Fighter) -> bool:
	return Garden.opponent(self,f) and super(f)


func _meet(p: SolidPieces.Piece,hit: Dictionary) -> void:
	if p.caster==source and not p.has_meta(&"catcher_hold"):
		super(p,hit)


func _shed(h: HitEvent,p: VoxelPart) -> void:
	if retired or not is_instance_valid(p) or coat<=0.0:
		return
	coat = 0.0
	if h.school!="light":
		reply = coat_hit(h,p.global_position)
	note("shed")


func gazed(f: Fighter,_brow: VoxelPart,_at: Vector3,first: bool) -> void:
	var id := f.get_instance_id()
	if not first:
		if spec.form=="beam" and watchers.has(id) and stand.planted<Tuning.i("combo.gaze_vine.max"):
			watchers[id].until = maxf(float(watchers[id].until),age+Tuning.f("combo.gaze_vine.dwell_s"))
		return
	note("pressure",id)
	if spec.form=="imbue":
		note("returned",id)
	if not Garden.opponent(self,f) or f is Creature and f.boss or Knockback.guarded(f):
		return
	watchers[id] = {"f":f,"until":age+Tuning.f("combo.gaze_vine.s"),"focus":0.0,"d":Vector3.ZERO,"start":Vector3.ZERO,"at":Vector3.INF,"old":Vector3.INF}
	note("rooted_gaze",id)


func _forget_look(q: Dictionary) -> void:
	q.focus = 0.0
	q.at = Vector3.INF
	q.d = Vector3.ZERO


func _watch(q: Dictionary,dt: float) -> void:
	var f: Fighter = q.f
	var eye := Sight.point(f)
	var d := Garden.direction(self,f)
	var flat := d.slide(UP)
	if not eye.is_finite() or flat.length()<0.64:
		_forget_look(q)
		return
	var tip := eye+d*Tuning.f("combo.gaze_vine.dist_m")/flat.length()
	var foot := ground(tip,4.6)
	if not foot.is_finite() or tip.y-foot.y<0.35 or tip.y-foot.y>2.74 or not sees(eye,tip) or not sees(foot+UP*0.12,tip):
		_forget_look(q)
		return
	if q.old.is_finite() and q.old.distance_to(foot)<float(cfg.spacing_m):
		_forget_look(q)
		return
	if q.d.is_zero_approx() or d.dot(q.d)<cos(deg_to_rad(float(cfg.jitter_deg))) or q.start.distance_to(eye)>float(cfg.move_m):
		if float(q.focus)>0.05:
			note("shifted",f.get_instance_id())
		q.start = eye
		q.at = foot
		q.focus = 0.0
		q.d = d
		return
	q.focus += dt
	if float(q.focus)<Tuning.f("combo.gaze_vine.dwell_s"):
		return
	var s := stand.plant(foot,tip.y-foot.y+float(cfg.post_m))
	if not s.is_empty():
		s["front"] = flat.normalized()
		q.old = foot
		cue("root_creep",foot)
		note("rooted",foot)
		note("count",stand.planted)
	_forget_look(q)


func work(dt: float) -> void:
	if retired:
		return
	if not home.live():
		retire()
		return
	if coat>0.0 and is_instance_valid(source.grabbed_by) and source.grabbed_by is Fighter:
		reply = coat_grab(source.grabbed_by,source.torso.global_position)
		coat = 0.0
		note("shed")
	super(dt)
	if retired:
		return
	if not reply.is_empty():
		for f: Fighter in others():
			if coat_from(f,reply) and flat_gap(f,feet_point())<=float(gaze.coat_m):
				_strike_eye(f)
				break
		reply.clear()
	if not stand.trees.is_empty():
		stand.step(dt)
	for id: int in watchers.keys():
		var q: Dictionary = watchers[id]
		if age>=float(q.until) or not is_instance_valid(q.f) or not Garden.opponent(self,q.f) or stand.planted>=Tuning.i("combo.gaze_vine.max") or is_instance_valid(stand.cover) and stand.cover.done:
			watchers.erase(id)
			continue
		_watch(q,dt)


func flame(at: Vector3,r: float) -> void:
	if not retired:
		stand.sever(at,at,r,"burnt")


func blade(a: Vector3,b: Vector3,r: float) -> void:
	if not retired:
		stand.sever(a,b,r,"cut")


func felt(school: String,at: Vector3,r: float,power: float,from: Vector3) -> void:
	super(school,at,r,power,from)
	if retired or school!="light":
		return
	for id: int in watchers.keys():
		var q: Dictionary = watchers[id]
		if not is_instance_valid(q.f):
			watchers.erase(id)
			continue
		var eye := Sight.point(q.f)
		if eye.is_finite() and eye.distance_to(at)<=r+0.37 and sees(at,eye):
			watchers.erase(id)
			note("cleared",id)


func busy() -> bool:
	return super() or not reply.is_empty() or not watchers.is_empty() or stand!=null and not stand.trees.is_empty()


func retire() -> void:
	if retired:
		return
	if stand!=null:
		stand.clear()
	reply.clear()
	watchers.clear()
	super()


func _exit_tree() -> void:
	if stand!=null:
		stand.dispose()
	super()


func paint(out: Array) -> void:
	if not pane.is_empty():
		var rim_axis: Vector3 = pane.side
		var rim_span := float(pane.r)
		var rim_mid: Vector3 = pane.at
		var rim_age := 0.0 if quiet else age
		# Branches open in pairs along the upright shoots.
		for shoot: int in [-1,1]:
			var flank := rim_axis*float(shoot)
			var root_at := rim_mid+flank*(rim_span*0.73)-UP*float(gaze.wall_h)
			var stem_at := root_at
			for bud: int in range(1,8):
				var nod := sin(rim_age*3.1+bud*0.83)
				var leaf_at := root_at+UP*(0.49*bud)+flank*(0.19*nod)
				Ink.line(out,stem_at,leaf_at,0.118,BARK,0.36)
				var leaf_dir := flank*(1.0 if bud%2 else -1.0)
				var tip_at := leaf_at+leaf_dir*(0.47+0.11*nod)+UP*0.21
				Ink.line(out,stem_at,tip_at,0.123,MOSS,0.46)
				Ink.line(out,tip_at,leaf_at,0.14,LEAF,0.79)
				stem_at = leaf_at
			out.append(VoxelShape.cube(stem_at,0.239,ROSE,1.04))
	super(out)
	if retired:
		return
	var t := 0.0 if quiet else age
	for q: Dictionary in watchers.values():
		if not q.at.is_finite():
			continue
		var u := clampf(float(q.focus)/Tuning.f("combo.gaze_vine.dwell_s"),0.0,1.0)
		var a: Vector3 = q.at+UP*0.049
		for j in 6:
			var d := flat_aim().rotated(UP,j*TAU/6.0)
			Ink.line(out,a+d*0.28,a+d*0.087+UP*(0.076+0.31*u),0.066,ROSE if j%2 else LEAF,0.87)
	for s: Dictionary in stand.trees:
		var height := float(s.tall)*float(s.rise)
		var r := float(s.width)*0.49
		var right: Vector3 = s.front.cross(UP)
		for j in 7:
			var prev: Vector3 = s.at+right.rotated(UP,j*TAU/7.0)*r
			for i in range(1,7):
				var a := i/6.0
				var d := right.rotated(UP,j*TAU/7.0+a*2.19)
				var next: Vector3 = s.at+d*r+UP*height*a
				Ink.line(out,prev,next,0.181,BARK if i%2 else MOSS)
				var tip := next+d*0.13+UP*(0.117+0.039*sin(t*3.39+i))
				Ink.line(out,next,tip,0.132,LEAF,0.61)
				if i==5:
					out.append(VoxelShape.cube(tip,0.137,ROSE,1.03))
				prev = next
		var crown: Vector3 = s.at+UP*height
		for j in range(-3,4):
			var v := right*j*0.117
			var lift := (1.0-absf(j/3.0))*0.21
			Ink.line(out,crown+v-UP*lift,crown+v+UP*lift,0.103,ROSE if j else MOSS,0.77)
