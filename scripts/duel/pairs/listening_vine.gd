extends "res://scripts/duel/pairs/rescue_seed.gd"
## Only real moving feet close to solid floor leave a team-visible
## impression. Smoke and decoys never enter the ground query.
const AQUA := Color("76ffe6")
const SEED := Color("b9f675")
var ears := []
var strides := {}
var traces := []
var cracks := {}
var next_listen := 0.0
var next_lash := 0.0
var carried := false
var spent := false
var private_shape: VoxelShape


func palette() -> Array:
	return [Color("245950"),SEED,AQUA,Color("ebf3ae")]


func _limit() -> void:
	var previous := []
	for other: Node in home._alive():
		if other!=self and other.source==source and not other.retired and other.has_method(&"stop_listening") and not other.spent and not other.ears.is_empty():
			previous.append(other)
	previous.sort_custom(func(a,b):return a.age>b.age)
	while previous.size()>=2:
		var old: Node = previous.pop_front()
		old.stop_listening()


func stop_listening() -> void:
	spent = true
	ears.clear()
	strides.clear()
	traces.clear()
	if is_instance_valid(private_shape):
		private_shape.visible = false
	note("quiet",true)


func _ear(floor_at: Vector3,scale: float,follow := false) -> void:
	if retired or spent or not floor_at.is_finite():
		return
	for q: Dictionary in ears:
		if q.a.distance_to(floor_at)<float(cfg.spacing_m):
			return
	if ears.is_empty():
		_limit()
	if ears.size()>=int(cfg.ear_n):
		return
	ears.append({"a":floor_at,"end":age+float(cfg.listen_s),"reach":Tuning.f("combo.life_sound.radius_m")*scale,"follow":follow})
	note("root",floor_at)


func _brittle(at: Vector3) -> void:
	if carried or cracks.size()>=int(cfg.shatter_n):
		return
	for prop: Breakable in Breakable.all.duplicate():
		if not is_instance_valid(prop) or prop.broken or prop.is_queued_for_deletion() or not prop.is_inside_tree() or prop.kind not in ["ice","glass","crystal"] or prop.get_world_3d()!=get_world_3d():
			continue
		var box := Growth.box_of(prop)
		var pt := at.clamp(box.position,box.end)
		if cracks.has(prop.get_instance_id()) or pt.distance_to(at)>float(cfg.pop_m) or box.size[box.size.min_axis_index()]>0.29:
			continue
		var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at,box.get_center(),MASK))
		if not hit.is_empty() and SolidPieces.breakable_of(hit.collider)!=prop:
			continue
		cracks[prop.get_instance_id()] = true
		prop.burst_now(pt,flat_aim(),budget*0.065)
		note("cracked",pt)
		if cracks.size()>=int(cfg.shatter_n):
			break


func _pop(at: Vector3) -> void:
	if carried:
		return
	_brittle(at)
	splash(at,UP,9,1.7,0.044,[AQUA,SEED,Hedge.LEAF],0.47)
	cue("splinter_burst",at)
	note("pop",at)


func received(f: Fighter,_p: VoxelPart,at: Vector3,_d: Vector3,_k: float) -> void:
	if spec.form in ["bolt","burst"]:
		_ear(ground(at),1.0 if spec.form=="bolt" else 0.77)
	if not carried:
		_pop(at)
		var span := control(f,float(cfg.pop_s))
		if span>0.0:
			f.stagger = maxf(f.stagger,span)
			note("stagger",f.get_instance_id())


func aid(_f: Fighter,p: VoxelPart,_d: Vector3) -> void:
	if spec.form=="rune":
		assisted.erase(_f.get_instance_id())
		return
	if spec.form in ["bolt","burst"]:
		_ear(ground(p.global_position),0.78)


func on_surface(hit: Dictionary,_k: float) -> void:
	var at: Vector3 = hit.at+hit.get("normal",UP)*0.076
	_ear(ground(at),1.0 if spec.form=="bolt" else 0.77)
	_pop(at)


func _lane(dt: float) -> void:
	super(dt)
	if jet.is_empty() or age<next_lash:
		return
	next_lash = age+0.24
	var from: Vector3 = jet.from
	var span := from.distance_to(jet.to)
	var count := clampi(ceili(span/float(cfg.beam_step_m)),1,int(cfg.ear_n))
	for i: int in count:
		var site: Vector3 = from.lerp(jet.to,float(i+1)/count)
		var foot := ground(site)
		if foot.is_finite() and sees(site,foot+UP*0.076):
			_ear(foot,0.51)


func imbue() -> void:
	super()
	_ear(ground(source.torso.global_position),0.68,true)


func setup_site(q: Dictionary) -> void:
	super(q)
	if spec.form in ["wall","raise","rune","nova"]:
		_ear(q.at,1.32 if spec.form=="raise" else (0.76 if spec.form=="wall" else 1.0))


func layer_for_team() -> int:
	var mask := MagisterCam.caster_layer(source.slot)
	for f: Fighter in Growth.bodies():
		if f!=source and not f is Creature and f.slot>=0 and f.slot<MagisterCam.CASTER_COUNT and Suture.friendly(self,f):
			mask |= MagisterCam.caster_layer(f.slot)
	return mask


func _sole(f: Fighter) -> Vector3:
	if f.in_air() or not f.on_ground or f.state!="stand" or is_instance_valid(f.grabbed_by):
		return Vector3.INF
	var best := Vector3.INF
	var gap := float(cfg.touch_m)
	for sole: Vector3 in Growth.feet(f):
		var point := ground(sole,0.31)
		if point.is_finite() and point.distance_to(sole)<=gap:
			gap = point.distance_to(sole)
			best = point
	return best


func _hears(foot: Vector3) -> bool:
	if not foot.is_finite():
		return false
	for q: Dictionary in ears:
		var root: Vector3 = q.a
		if not root.is_finite() or root.distance_to(foot)>float(q.reach) or absf(foot.y-root.y)>0.58:
			continue
		if sees(root+UP*0.13,foot+UP*0.13):
			return true
	return false


func _listen() -> void:
	for id: int in strides.keys():
		var walker := instance_from_id(id) as Fighter
		if not is_instance_valid(walker) or not eligible(walker):
			strides.erase(id)
	for f: Fighter in others():
		if not eligible(f) or not is_instance_valid(f.torso):
			continue
		var id := f.get_instance_id()
		var speed := f.torso.linear_velocity.slide(UP).length()
		if speed<float(cfg.step_mps):
			strides.erase(id)
			continue
		var foot := _sole(f)
		if not _hears(foot):
			strides.erase(id)
			continue
		var pt := f.torso.global_position
		if not strides.has(id):
			strides[id] = {"last":pt,"next":age,"lead":true}
			continue
		var q: Dictionary = strides[id]
		var last: Vector3 = q.last
		if age<float(q.next) or (pt-last).slide(UP).length()<float(cfg.step_m):
			continue
		q.last = pt
		q.next = age+float(cfg.step_s)
		q.lead = not q.lead
		traces.append({"at":foot+UP*0.075,"born":age,"axis":f.torso.linear_velocity.slide(UP).normalized(),"left":q.lead})
		if traces.size()>int(cfg.trace_n):
			traces.pop_front()
		note("footstep",foot)


func upkeep(dt: float) -> void:
	super(dt)
	traces = traces.filter(func(q):return age-float(q.born)<float(cfg.trace_s))
	if spent or age<next_listen:
		return
	next_listen = age+float(cfg.read_s)
	for q: Dictionary in ears.duplicate():
		if age>=float(q.end) or (q.follow and coat<=0.0):
			ears.erase(q)
			continue
		if q.follow:
			q.a = ground(source.torso.global_position) if source.on_ground else Vector3.INF
		if spec.form in ["wall","raise"] and not roots.any(func(root):return root.at==q.a):
			ears.erase(q)
	if not ears.is_empty():
		_listen()


func gust(at: Vector3,r: float) -> void:
	if retired:
		return
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and p.pos.distance_to(at)<r+p.radius and sees(at,p.pos):
			carried = true
	if not trap.is_empty() and trap.at.distance_to(at)<r+0.31:
		carried = true
	for q: Dictionary in ears:
		if q.a.is_finite() and q.a.distance_to(at)<r+0.41 and sees(at,q.a+UP*0.12):
			carried = true
	if carried:
		note("hushed",at)


func _snip(a: Vector3,b: Vector3,r: float) -> void:
	for q: Dictionary in ears.duplicate():
		if not q.a.is_finite():
			continue
		var bud: Vector3 = q.a+UP*0.14
		var at := a if a.is_equal_approx(b) else Geometry3D.get_closest_point_to_segment(bud,a,b)
		if at.distance_to(bud)<r+0.33 and sees(at,bud):
			ears.erase(q)
			note("severed",bud)
	if ears.is_empty():
		strides.clear()


func flame(at: Vector3,r: float) -> void:
	super(at,r)
	_snip(at,at,r)


func blade(a: Vector3,b: Vector3,r: float) -> void:
	super(a,b,r)
	_snip(a,b,r)


func extra() -> bool:
	return super() or not ears.is_empty() or not traces.is_empty()


func stop_all() -> void:
	super()
	stop_listening()


func _private_marks() -> void:
	if traces.is_empty():
		if is_instance_valid(private_shape):
			private_shape.visible = false
		return
	if not is_instance_valid(private_shape):
		private_shape = VoxelShape.new()
		private_shape.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(private_shape)
	private_shape.visible = true
	var cubes := []
	for q: Dictionary in traces:
		var fade := clampf((age-float(q.born))/float(cfg.trace_s),0.0,1.0)
		var a: Vector3 = q.at
		var forward: Vector3 = q.axis
		var side := forward.cross(UP)*(1.0 if q.left else -1.0)
		for i in 9:
			var d := forward.rotated(UP,i*TAU/9.0)
			var point := a+d*(0.22+fade*0.51)
			Ink.line(cubes,point,point+d*0.13,0.061,AQUA,1.2-0.8*fade)
		Ink.line(cubes,a-forward*0.095,a+forward*0.13,0.091,AQUA,1.28)
		for i: int in [-1,0,1]:
			cubes.append(VoxelShape.cube(a+forward*0.205+side*i*0.071,0.053,SEED,1.13))
	private_shape.set_cubes(cubes)
	var mask := layer_for_team()
	private_shape.layers = mask
	for child: GeometryInstance3D in private_shape.find_children("*","GeometryInstance3D",true,false):
		child.layers = mask


func paint(out: Array) -> void:
	if spec.form!="wall":
		super(out)
		return
	# Each warning grows at the real planting site. At bloom its live actor takes over.
	var across := flat_aim().cross(UP)
	for site: Dictionary in marks:
		var foot: Vector3 = site.at+UP*0.055
		var reach := clampf(float(site.r)*0.63,0.32,0.55)
		var pulse := 0.65 if quiet else clampf((age-float(site.born))/maxf(0.01,float(site.due)-float(site.born)),0.0,1.0)
		var joint := foot+UP*0.26
		Ink.line(out,foot,joint,0.078,Hedge.BARK,0.18)
		for sign_ in [-1.0,1.0]:
			var funnel: Vector3 = across*sign_*reach
			var mouth := joint+funnel*0.68+UP*(0.11+0.12*pulse)
			var flare := UP*0.17-funnel*0.13
			Ink.line(out,joint,mouth+flare,0.065,SEED,0.35)
			Ink.line(out,joint,mouth-flare,0.065,SEED,0.35)
			Ink.line(out,mouth-flare,mouth+flare,0.078,AQUA,0.84)
			out.append(VoxelShape.cube(mouth+funnel*0.21,0.076,AQUA,1.15))
	details(out)


func details(out: Array) -> void:
	if held>=0.0 and not retired and not jet.is_empty():
		for segment in 8:
			var stem_a: Vector3 = jet.from.lerp(jet.to,segment/8.0)
			var stem_b: Vector3 = jet.from.lerp(jet.to,(segment+1)/8.0)
			Ink.line(out,stem_a,stem_b,0.084,SEED if segment%4==1 else AQUA,1.09)
	super(out)
	if not is_instance_valid(source) or retired:
		return
	_private_marks()
	for q: Dictionary in ears:
		if not q.a.is_finite():
			continue
		var stem: Vector3 = q.a+UP*0.22
		for i in 3:
			var side := flat_aim().rotated(UP,i*TAU/3.0)
			var bud := stem+side*0.31+UP*0.084
			Ink.line(out,stem-UP*0.19,bud,0.071,Hedge.LEAF,0.58)
			Ink.line(out,bud,bud+UP*0.15,0.049,AQUA,1.13)
			Ink.line(out,bud+UP*0.15,bud-side*0.093+UP*0.18,0.043,SEED,1.01)
