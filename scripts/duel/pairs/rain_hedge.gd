extends "res://scripts/duel/pairs/water_mirage.gd"
## This order draws cover along the actual wet path. The return order
## sends one travelling root and grows a ring around its destination.
const Wood := preload("res://scripts/duel/pairs/grove_wood.gd")
const Sprout := preload("res://scripts/duel/pairs/grove_art.gd")
const LIME := Color("c0e567")
const LEAF := Color("25764f")
var stand: Wood
var queue := []
var furrows := []
var first_from := Vector3.INF
var last_aim := Vector3.INF
var spent := 0
var severed := false


func start() -> void:
	cfg = cfg.duplicate(true)
	cfg.wet_s = Tuning.f("combo.grove.wet_s")
	stand = Wood.new(self)
	first_from = ev.tip
	super()


func release_look() -> Dictionary:
	return {"chunks":Sprout.LEAVES,"sparks":[WHITE,LIME,BLUE],"shape":"leaf","light":LIME,"n":17}


func _sow(at: Vector3,k: float,due: float) -> void:
	if spent>=int(cfg.sapling_n) or not at.is_finite():
		return
	for a: Vector3 in furrows:
		if (at-a).slide(UP).length()<float(cfg.width_m)*k:
			return
	spent += 1
	furrows.append(at)
	queue.append({"at":at,"due":due,"k":k})
	note("sown",spent)


func _furrow(a: Vector3,b: Vector3,k: float) -> void:
	if severed or retired or not a.is_finite() or not b.is_finite() or spent>=int(cfg.sapling_n):
		return
	var across := (b-a).slide(UP)
	var limit := minf(across.length(),Tuning.f("combo.grove.line_m"))
	if limit<0.72:
		return
	var step := float(cfg.spacing_m)*k
	var along := minf(limit,float(cfg.offset_m))
	var prev := Vector3.INF
	while along<=limit+0.02 and spent<int(cfg.sapling_n):
		var tip := a.lerp(b,minf(1.0,along/across.length()))
		if spec.form=="beam":
			# A held stream waters the near edge of a single bank of trees.
			# The wood stays solid, including against a later sweep into it.
			var bank := tip+across.normalized().cross(UP)*(0.5*float(cfg.width_m)*k+0.20)
			if not sees(tip,bank):
				break
			tip = bank
		var at := ground(tip)
		if not at.is_finite() or at.y>tip.y+0.15 or not sees(tip+UP*0.07,at+UP*0.082):
			break
		if prev.is_finite() and (absf(prev.y-at.y)>0.38 or not sees(prev+UP*0.15,at+UP*0.15)):
			break
		prev = at
		_sow(at,k,age+float(cfg.delay_s)+along/float(cfg.root_mps))
		along += step
	if not furrows.is_empty():
		painted = true


func place(at: Vector3) -> void:
	if retired or severed or not at.is_finite():
		return
	if spec.form=="rune" and not told.has("sprung"):
		return
	if spec.form=="raise":
		_sow(at,float(cfg.great_k),age+float(cfg.arm_s)+0.08)
	elif spec.form=="nova":
		var centre := feet_point()+UP*0.84
		for i: int in int(cfg.spokes):
			var v := flat_aim().rotated(UP,i*TAU/float(cfg.spokes))
			var edge := centre+v*float(cfg.nova_m)
			var ray := PhysicsRayQueryParameters3D.create(centre,edge,MASK)
			var hit := get_world_3d().direct_space_state.intersect_ray(ray)
			_furrow(centre,hit.get("position",edge)-v*0.13,0.87)
	elif spec.form=="wall":
		_furrow(first_from,at,1.18)
		for foot: Vector3 in posts:
			_sow(foot,1.16,age+float(cfg.arm_s)+0.08)
	elif spec.form=="rune":
		_furrow(at-side*float(cfg.rune_m)+UP*0.32,at+side*float(cfg.rune_m)+UP*0.32,0.91)
	else:
		_furrow(first_from,at,1.0)
	_line(first_from,at)
	cue("root_creep",at)


func _jet_step(dt: float) -> void:
	jet = stream(dt)
	if jet.is_empty() or age<next_jet or severed:
		return
	next_jet = age+float(cfg.beat_s)
	if jet.hit.get("ward",false):
		var defender: Fighter = jet.hit.get("fighter")
		if viable(defender):
			warded(defender,jet.dir,jet.to,spec.subject)
		return
	if is_instance_valid(jet.hit.get("fighter")) and not _wash(jet.hit.fighter,jet.hit.part,jet.to,jet.dir):
		return
	var end: Vector3 = jet.to
	if not last_aim.is_finite():
		_furrow(jet.from,end,1.0)
	elif end.distance_to(last_aim)>float(cfg.spacing_m):
		# Never bridge two ends of a pan across an unseen wall.
		if sees(last_aim,end):
			_furrow(last_aim,end,1.0)
		else:
			_furrow(jet.from,end,1.0)
	last_aim = end


func advance(dt: float) -> void:
	super(dt)
	if stand.cover!=null and stand.cover.done:
		queue.clear()
		posts.clear()
	for item: Dictionary in queue.duplicate():
		if age<float(item.due):
			continue
		queue.erase(item)
		var count := stand.planted
		stand.seed(item.at,item.k)
		if stand.planted>count:
			_spawn(item.at,float(cfg.pool_m))
			splash(item.at,UP,5,1.2,0.055,[LIME,BLUE,WHITE])
	stand.step(dt)
	if (spec.form=="wall" or spec.form=="raise") and queue.is_empty() and age>float(cfg.arm_s)+0.19:
		posts.clear()


func running() -> bool:
	return super() or not queue.is_empty() or (stand!=null and not stand.trees.is_empty())


func flame(at: Vector3,r: float) -> void:
	stand.fire(at,r)


func water(at: Vector3,r: float) -> void:
	stand.water(at,r)


func cold(at: Vector3,r: float) -> void:
	super(at,r)
	stand.freeze(at,r)
	if not jet.is_empty() and Geometry3D.get_closest_point_to_segment(at,jet.from,jet.to).distance_to(at)<=r:
		severed = true
		held = -1.0
		jet.clear()
		note("deflected",at)


func blade(a: Vector3,b: Vector3,r: float) -> void:
	stand.cut(a,b,r)


func shatter(at: Vector3,r: float) -> void:
	stand.shatter(at,r)


func ice_points() -> Array:
	return stand.ice_points()


func felt(school: String,at: Vector3,r: float,_energy: float,_from: Vector3) -> void:
	if school in ["metal","earth","air"]:
		shatter(at,r)


func clean_up() -> void:
	queue.clear()
	if stand!=null:
		stand.clear()


func _exit_tree() -> void:
	if stand!=null:
		stand.dispose()
	super()


func paint(out: Array) -> void:
	super(out)
	if retired or stand==null:
		return
	for bud: Dictionary in queue:
		var at: Vector3 = bud.at+UP*0.051
		var fold := clampf(1.0-(float(bud.due)-age)*1.5,0.14,1.0)
		for s: float in [-1.0,1.0]:
			Ink.line(out,at,at+side*s*0.17+UP*fold*0.22,0.074,LIME,0.48)
		Ink.line(out,at-flat_aim()*0.39,at+flat_aim()*0.39,0.098,BLUE,0.49)
	for tree: Dictionary in stand.trees:
		Sprout._willow(tree,out)
		if float(tree.rise)<0.12 or float(tree.burn)>0.0:
			continue
		var root: Vector3 = tree.at+UP*0.07
		for i in 3:
			var d := side.rotated(UP,i*TAU/3.0+float(tree.n))
			var up := minf(0.72,float(tree.rise)*0.84)
			var elbow := root+d*0.25+UP*up*0.41
			Ink.line(out,root+d*0.44,elbow,0.08,LEAF,0.04)
			Ink.line(out,elbow,root+d*0.38+UP*up,0.061,LIME,0.23)
			if float(tree.wet)>0.0:
				var slide := fposmod(age*1.26+i*0.36,1.0)
				out.append(VoxelShape.cube(elbow+d*0.15+UP*up*(0.72-slide),0.063,WHITE,0.83))
