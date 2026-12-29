extends "res://scripts/duel/pairs/mirage_wind.gd"
## Send a paid pressure front, then let the thorn fringe scratch
## crossings. Each stem is real wood, each opening stays walkable.
const Copse := preload("res://scripts/duel/pairs/dry_copse.gd")
var stand: Copse
var placed := false
var next_read := 0.0
var last_foot := Vector3.INF
var fringes := {}
var scratches := {}


func start() -> void:
	stand = Copse.new(self)
	lasting = true
	super()


func release_look() -> Dictionary:
	return {"chunks":[MINT,WHITE,Copse.Art.LEAVES[0]],"sparks":[WHITE,Copse.Art.LEAVES[3]],"light":MINT,"n":14}


func contact(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,k: float,context := {}) -> bool:
	if not is_instance_valid(f) or struck.has(f.get_instance_id()):
		return false
	return super(f,p,at,d,k*float(cfg.body_k),context)


func _sow(point: Vector3,from: Vector3,k := 1.0) -> bool:
	if stand.planted>=Tuning.i("combo.thistledown.bushes"):
		return false
	return stand.plant(point,k,from)


func _scatter(a: Vector3,r: float) -> void:
	for j: int in Tuning.i("combo.thistledown.bushes"):
		var d := side.rotated(UP,TAU*j/Tuning.i("combo.thistledown.bushes")+0.17)
		_sow(a+d*r,a+UP*0.39,0.88+0.084*(j%3))


func lane_effect(q: Dictionary,_dt: float) -> void:
	if placed:
		return
	var a: Vector3 = q.from
	if spec.form=="beam":
		var gap := maxf(float(cfg.spacing_m)+0.15,float(q.far)/(Tuning.i("combo.thistledown.bushes")+1))
		for i in range(1,Tuning.i("combo.thistledown.bushes")+1):
			if i*gap>float(q.far):
				break
			_sow(a+q.dir*gap*i+side*(0.27 if i%2 else -0.27),a,0.83)
		placed = true
	elif spec.form=="nova" and float(q.head)>=float(q.far)*0.77:
		_scatter(feet_point(),float(cfg.ring_m)*0.76)
		placed = true
	elif spec.form in ["burst","bolt"]:
		var goal := minf(float(q.far),a.distance_to(ev.lock_point))
		goal = minf(goal,reach(a,q.dir,float(q.far)))
		if float(q.head)+0.092<goal or goal<0.34:
			return
		var end: Vector3 = a+q.dir*goal
		var radius := minf(2.46,goal*tan(float(q.half)))
		for i in 5:
			var offset := side*radius*(i-2)*0.5-flat_aim()*(0.17+0.53*(i%2))
			_sow(end+offset,a,0.89 if i%2 else 1.12)
		placed = true


func wall() -> void:
	posts = row(5,float(cfg.wall_m))
	if not posts.is_empty():
		cue("snow_wind",posts[0])


func spring_images(a: Vector3) -> void:
	if spec.form=="rune":
		_scatter(a,1.28)
	elif spec.form=="raise":
		var foot := ground(a)
		if not _sow(foot,a,1.69):
			_sow(foot+flat_aim()*0.91,a,1.51)


func plume(dt: float) -> void:
	if spec.form=="wall" and not placed and age>=float(cfg.arm_s):
		for foot: Vector3 in posts:
			_sow(foot,ev.tip,1.07)
		placed = true
	if spec.form=="imbue" and coat>0.0:
		var foot := feet_point()
		if foot.is_finite() and source.on_ground:
			if not last_foot.is_finite():
				last_foot = foot
			elif last_foot.distance_to(foot)>float(cfg.drop_m):
				if last_foot.distance_to(foot)<float(cfg.drop_m)*2.0:
					_sow(last_foot,foot+UP*0.25,0.81)
				last_foot = foot
	stand.step(dt)
	if placed and spec.form=="wall" and age>=float(cfg.arm_s)+float(cfg.rise_s):
		_prune_posts()
	if age>=next_read:
		next_read = age+float(cfg.read_s)
		_brush()


func _prune_posts() -> void:
	# A chopped opening no longer carries an invisible wall pulse.
	for foot: Vector3 in posts.duplicate():
		var found := false
		for s: Dictionary in stand.trees:
			if is_instance_valid(s.body) and not s.body.broken and foot.distance_to(s.at)<0.28:
				found = true
				break
		if not found:
			posts.erase(foot)


func _brush() -> void:
	var near_now := {}
	for f: Fighter in others():
		if not valid_foe(f) or not f.alive or (not f is Creature and f.in_air()):
			continue
		var id := f.get_instance_id()
		if blocked.has(id) or scratches.has(id):
			continue
		var p := leg(f)
		if not is_instance_valid(p) or p.missing or p.severed:
			continue
		for s: Dictionary in stand.trees:
			if not is_instance_valid(s.body) or s.body.broken or float(s.rise)<0.75:
				continue
			var toward: Vector3 = (p.global_position-s.at).slide(UP)
			if toward.length()>float(s.width)*1.61+0.197 or absf(p.global_position.y-s.at.y)>float(s.tall)+0.13:
				continue
			var d := toward.normalized()
			var edge: Vector3 = s.at+d*(float(s.width)*0.5+0.031)+UP*(p.global_position.y-s.at.y)
			if d.is_zero_approx() or not sees(edge,p.global_position):
				continue
			near_now[id] = true
			if fringes.has(id) or float(s.t)<float(cfg.arm_s) or warded(f,d,p.global_position,"nature"):
				continue
			var share_ := Tuning.f("combo.payload_share")
			var h := blow(f,p,p.global_position,d,budget*0.30*share_,"nature","stab")
			if h!=null:
				h.set_meta(&"bone_safe",true)
				eats(h,float(cfg.thorn_m))
				scratches[id] = true
				splash(h.point,d,6,1.39,0.061,Copse.Art.LEAVES)
				note("scratched",p)
				break
	fringes = near_now


func flame(at: Vector3,r: float) -> void:
	stand.fire(at,r)


func blade(a: Vector3,b: Vector3,r: float) -> void:
	stand.cut(a,b,r)


func water(at: Vector3,r: float) -> void:
	stand.water(at,r)


func cold(at: Vector3,r: float) -> void:
	stand.freeze(at,r)


func ice_points() -> Array:
	return stand.ice_points() if stand!=null else []


func shatter(at: Vector3,r: float) -> void:
	stand.shatter(at,r)


func linger() -> bool:
	return stand!=null and not stand.trees.is_empty()


func retire() -> void:
	if stand!=null:
		stand.clear()
	super()


func _exit_tree() -> void:
	if stand!=null:
		stand.dispose()
	super()


func paint(out: Array) -> void:
	super(out)
	if retired or stand==null:
		return
	stand.paint(out,0.0 if quiet else age,true)
	for q: Dictionary in fronts:
		if q.ring:
			continue
		var head: Vector3 = q.from+q.dir*q.head
		for i in 11:
			var stem := side.rotated(q.dir,i*2.399)
			var seed_at := head+stem*(0.19+float(q.head)*0.046)*(0.59+0.41*sin(i*3.183))
			Ink.line(out,seed_at-q.dir*0.27,seed_at,0.039,WHITE)
			out.append(VoxelShape.cube(seed_at,0.112,Copse.Art.LEAVES[i%4],0.92))
