extends "res://scripts/duel/pairs/bound_ice.gd"
## One stand per cast. A fired shard can melt before landing.
## Once a bed is laid, the same heat wakes it instead.
const Stand := preload("res://scripts/duel/pairs/grove_wood.gd")
const Willow := preload("res://scripts/duel/pairs/grove_art.gd")
const Stem := preload("res://scripts/duel/pairs/wing_etch.gd")
const BERRY := Color("ff696c")
const GOLD := Color("ffdc78")
const MOSS := Color("248261")
const MINT := Color("a4ef99")
var stand: Stand
var kernels := []
var bindings := []
var scratched := {}
var next_check := 0.0
var awake_at := -1.0
var timeout := INF
var spent := false
var beam_done := false
var seed_reply := {}


func start() -> void:
	stand = Stand.new(self)
	super()


func _freeze_bed(at: Vector3,radius: float) -> void:
	if retired or spent or not at.is_finite() or kernels.size()>=int(cfg.bud_n):
		return
	var foot := ground(at+UP*0.048)
	if not foot.is_finite() or not sees(at+UP*0.066,foot+UP*0.078):
		return
	for centre: Vector3 in kernels:
		if centre.distance_to(foot)<0.51:
			return
	if ice==null:
		var owners := []
		for c: Variant in home.casts:
			if is_instance_valid(c) and c!=self and not c.retired and c.source==source and c.spec.subject=="ice" and c.spec.payload=="nature" and c.get("ice")!=null:
				owners.append(c)
		while owners.size()>=2:
			owners.pop_front().retire()
		make_ice(Tuning.f("spell.duration_s.rune"),float(cfg.freeze_mps))
		timeout = age+Tuning.f("spell.duration_s.rune")
	ice.pour(foot,radius)
	kernels.append(foot)
	note("dormant",foot)


func _impact(p: SolidPieces.Piece,hit: Dictionary,k: float) -> void:
	var live: bool = not retired and hit.get("first",false)==true and not hit.get("curtain",false) and not p.ward_hit and not hit.get("ward",false)
	super(p,hit,k)
	if not live or is_instance_valid(hit.get("fighter")):
		return
	var b := SolidPieces.breakable_of(hit.get("collider"))
	if is_instance_valid(b) and b.kind=="stone":
		return
	_freeze_bed(hit.at+hit.normal*0.086,float(cfg.radius_m))


func _touch(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,k: float,post := {}) -> bool:
	if not super(f,p,at,d,k,post):
		return false
	note("pressure",f.get_instance_id())
	if spec.form in ["bolt","burst","rune","imbue"]:
		_freeze_bed(at,float(cfg.radius_m))
		if spec.form=="rune" or (spec.form=="imbue" and _burning(f)):
			_bloom(at)
	return true


func _channel(dt: float) -> void:
	super(dt)
	if beam_done or jet.is_empty() or _disarmed or jet.hit.get("ward",false) or told.has("ward"):
		return
	beam_done = true
	var count := clampi(ceili((jet.from as Vector3).distance_to(jet.to)/1.28),1,int(cfg.bud_n))
	for i: int in count:
		_freeze_bed((jet.to as Vector3).lerp(jet.from,(i+0.025)/count),float(cfg.stream_m))


func nova() -> void:
	super()
	for p: Vector3 in ring(int(cfg.bud_n),float(cfg.ring_m)):
		if sees(ev.tip,p+UP*0.08):
			_freeze_bed(p,float(cfg.stream_m))


func rune() -> void:
	super()
	if not trap.is_empty():
		_freeze_bed(trap.at,float(cfg.radius_m))


func _add_post(at: Vector3) -> void:
	var n := posts.size()
	super(at)
	if posts.size()>n:
		_freeze_bed(at,float(cfg.radius_m if spec.form=="raise" else cfg.stream_m))


func _shed(h: HitEvent,p: VoxelPart) -> void:
	if retired or not _live(p) or coat<=0.0:
		return
	coat = 0.0
	note("shed",p)
	# Do not add a second hit while the incoming queue is draining.
	seed_reply = coat_hit(h,p.global_position)
	seed_reply["fire"] = h.school=="fire"


func _return_seed() -> void:
	var strike_from := seed_reply
	seed_reply = {}
	var at: Vector3 = strike_from.at
	_freeze_bed(at,float(cfg.radius_m))
	for f: Fighter in others():
		if not coat_from(f,strike_from) or not _allowed(f):
			continue
		if (f is Creature and int(f.memory.get("summoner",-1))==source.slot) or (not f is Creature and friend(f)):
			break
		var limb := brushes(f,at,float(cfg.reach_m))
		if _live(limb) and sees(at,limb.global_position):
			_touch(f,limb,limb.global_position,limb.global_position-at,0.83)
		break
	if strike_from.fire:
		_bloom(at)


static func _burning(f: Fighter) -> bool:
	for p: VoxelPart in f.parts:
		if _live(p) and (p.spots.any(func(s):return s.kind=="fire") or (is_instance_valid(Matter.current) and float(Matter.current.read(p).heat)>0.015)):
			return true
	return false


func _over(f: Fighter) -> bool:
	if not _allowed(f) or f.in_air() or not is_instance_valid(f.torso):
		return false
	if ice!=null and not ice.under(f).is_empty():
		return true
	var p := leg(f)
	if _live(p):
		for at: Vector3 in kernels:
			if p.global_position.distance_to(at+UP*0.32)<float(cfg.reach_seed_m) and sees(at+UP*0.26,p.global_position):
				return true
	return false


func _thorn(f: Fighter) -> void:
	var id := f.get_instance_id()
	if scratched.has(id) or not _over(f):
		return
	var p := leg(f)
	if not _live(p):
		return
	var tip := p.global_position
	var base := ground(tip)
	if not base.is_finite() or not sees(base+UP*0.094,tip) or warded(f,UP,tip,"nature"):
		return
	var h := blow(f,p,tip,UP,budget*float(cfg.scratch_k),"nature","stab")
	if h==null:
		return
	h.set_meta(&"bone_safe",true)
	h.set_meta(&"school_trial",true)
	eats(h,float(cfg.prick_m))
	scratched[id] = true
	note("thorn",id)
	var g := hold(f,base,float(cfg.hold_s)*home.room.dazes(f),{"colors":[MOSS,MINT,BERRY,GOLD],"turns":1.7,"bulk":1.29,"emit":0.32})
	if g!=null:
		bindings.append(g)
		note("gripped",id)
	splash(tip,UP,9,2.6,0.056,[MINT,GOLD,BERRY])
	cue("root_creep",base)


func _clear_ice() -> void:
	if ice!=null:
		ice.let_go()
		ice = null
	for post: Dictionary in posts.duplicate():
		_drop(post)
	trap.clear()


func _bloom(at: Vector3) -> void:
	if retired or spent or kernels.is_empty():
		return
	spent = true
	awake_at = age
	note("bloom",at)
	# Test the actual footprint before clearing the frozen cells.
	for f: Fighter in others():
		_thorn(f)
	_clear_ice()
	for foot: Vector3 in kernels:
		if spec.form=="raise":
			stand.seed(foot,1.46)
		for j: int in (4 if kernels.size()<3 else 2):
			var d := flat_aim().rotated(UP,TAU*j/(4.0 if kernels.size()<3 else 2.0)+0.34)
			var base := ground(foot+d*float(cfg.thorn_m)+UP*0.21)
			if base.is_finite() and sees(foot+UP*0.23,base+UP*0.23):
				stand.seed(base,1.0)
		splash(foot,UP,8,2.9,0.053,[MOSS,MINT,GOLD,BERRY])
	cue("ice_crack",at)


func _break_seeds(at: Vector3) -> void:
	if spent:
		return
	spent = true
	note("shattered",at)
	_clear_ice()
	kernels.clear()
	splash(at,UP,13,1.85,0.057,Art.COLD)
	cue("ice_crack",at)


func _near_bed(at: Vector3,r: float) -> bool:
	if spent or ice==null:
		return false
	if not ice.around(at,r+0.16).is_empty():
		return true
	for p: Dictionary in posts:
		var base: Vector3 = p.at
		var end := base+UP*float(cfg.post_h)
		if Geometry3D.get_closest_point_to_segment(at,base,end).distance_to(at)<=r+0.43:
			return true
	return false


func _knock(p: SolidPieces.Piece,hit: Dictionary) -> void:
	if p.ward_hit or retired or not hit.get("first",false):
		return
	if p.school!="fire" and (p.kind=="blunt" or p.school=="ice") and not thrown.has(p) and _near_bed(hit.at,p.radius+0.16):
		_break_seeds(hit.at)
		return
	super(p,hit)


func flame(at: Vector3,r: float) -> void:
	if _near_bed(at,r):
		_bloom(at)
	elif awake_at>=0.0 and age-awake_at>float(cfg.safe_s):
		stand.fire(at,r)
		for g: Grip in bindings:
			if is_instance_valid(g) and not g.done and g.anchor.distance_to(at)<r+0.58:
				g.burn()
	super(at,r)


func cold(at: Vector3,r: float) -> void:
	if _near_bed(at,r):
		_break_seeds(at)


func shatter(at: Vector3,r: float) -> void:
	cold(at,r)


func blade(a: Vector3,b: Vector3,r: float) -> void:
	stand.cut(a,b,r)
	for g: Grip in bindings:
		if is_instance_valid(g) and not g.done and Geometry3D.get_closest_point_to_segment(g.anchor,a,b).distance_to(g.anchor)<=r+0.46:
			g.release("cut")


func felt(school: String,at: Vector3,r: float,_energy: float,_from: Vector3) -> void:
	if school in ["earth","metal","space","ice"] and _near_bed(at,r):
		_break_seeds(at)


func tend(dt: float) -> void:
	if not seed_reply.is_empty():
		_return_seed()
	stand.step(dt)
	bindings = bindings.filter(func(g):return is_instance_valid(g) and not g.done)
	if age>=timeout and not spent:
		spent = true
		_clear_ice()
		kernels.clear()
		note("melted_away")
	if age<next_check or kernels.is_empty() or spent:
		return
	next_check = age+float(cfg.scan_s)
	for f: Fighter in Growth.bodies():
		if not is_instance_valid(f) or not f.alive or f.in_air() or ice==null or ice.under(f).is_empty():
			continue
		if _burning(f):
			_bloom(f.torso.global_position)
			return


func waiting() -> bool:
	return not seed_reply.is_empty() or not bindings.is_empty() or (stand!=null and not stand.trees.is_empty())


func ice_points() -> Array:
	var points := super()
	if not spent:
		points.append_array(kernels)
	return points


func hazard(at: Vector3) -> Vector3:
	if not spent and ice!=null:
		var p := ice.near(at,0.39)
		if p.is_finite():
			return p
	return super(at)


func retire() -> void:
	super()
	_clear_ice()
	for g: Grip in bindings:
		if is_instance_valid(g) and not g.done:
			g.release("withered")
	bindings.clear()
	if stand!=null:
		stand.clear()


func _exit_tree() -> void:
	if stand!=null:
		stand.dispose()
	super()


func paint(out: Array) -> void:
	super(out)
	if not spent:
		for foot: Vector3 in kernels:
			for i in 5:
				var d := flat_aim().rotated(UP,TAU*i/5.0+0.17)
				var base := foot+d*(0.29 if i%2 else 0.42)+UP*0.078
				var tip := base+d*0.087+UP*(0.085+0.026*sin(age*4.6+i))
				Stem.line(out,base,tip,0.073,MOSS)
				out.append(VoxelShape.cube(tip,0.067,GOLD if i%2 else BERRY,0.79))
	if stand==null:
		return
	for tree: Dictionary in stand.trees:
		Willow._willow(tree,out)
		for j in 6:
			var d := flat_aim().rotated(UP,j*2.4)
			var root: Vector3 = tree.at+UP*float(tree.rise)*(0.26+0.154*j)
			var thorn := root+d*float(tree.rise)*0.43+UP*0.18
			Stem.line(out,root,thorn,0.078,MOSS,0.26)
			Stem.line(out,thorn,thorn-d*0.085+UP*0.136,0.052,BERRY,0.61)
			out.append(VoxelShape.cube(thorn,0.086,GOLD,0.47))
