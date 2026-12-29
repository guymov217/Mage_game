extends "res://scripts/duel/pairs/cold_stage.gd"
## Only the physical splinter spends a control request. False sleeves
## are draw geometry. They never touch frozen_until or the hit queue.
const Rule := preload("res://scripts/duel/pairs/frost_seam.gd")
const KEY := &"false_frost_lock"
var cuffs := {}
var shells := []
var exposed := false
var snapped := false
var threshold: Dictionary


func start() -> void:
	threshold = Tuning.value("lab.frostbite")
	super()


func burst() -> void:
	_launch(ev.aim_dir.normalized(),1.0)
	cue("shard_out",ev.tip)


func _offset(i: int) -> Vector3:
	return flat_aim().rotated(UP,TAU*(i+0.43)/3.0)*float(cfg.copy_m)


func imbue() -> void:
	super()
	for i in 3:
		var clone := Twin.new()
		add_child(clone)
		clone.place(source,source.torso.global_position+_offset(i),coat)
		shells.append(clone)
	note("copies",shells.size())


func _parts(f: Fighter,p: VoxelPart) -> Array:
	var out := []
	if f is Creature:
		if _live(p):
			out.append(p)
	else:
		for key: String in ["forearmL","forearmR","shinL","shinR"]:
			var limb: VoxelPart = f.by_name.get(key)
			if _live(limb) and limb.fighter==f:
				out.append(limb)
	return out


func bind_part(f: Fighter,p: VoxelPart,h: HitEvent,_post: Dictionary) -> void:
	var id := f.get_instance_id()
	if retired or cuffs.has(id) or not _allowed(f) or not _live(p):
		return
	var limbs := _parts(f,p)
	var nearest := INF
	var chosen: VoxelPart
	for part: VoxelPart in limbs:
		if part.has_meta(KEY) or part.has_meta(Rule.MARK) or part.frozen_until>VoxelPart.clock():
			continue
		var gap := part.global_position.distance_to(h.point)
		if gap<nearest and sees(h.point,part.global_position):
			chosen = part
			nearest = gap
	if chosen==null:
		return
	var seconds := float(cfg.lock_s)*clampf(spec.power*Tuning.f("combo.payload_share"),0.53,1.0)*float(home.room.dazes(f))
	if seconds<0.08 or not controls(f,seconds):
		note("immune",id)
		return
	var until := VoxelPart.clock()+seconds
	var q := {"id":id,"f":f,"p":chosen,"born":age,"end":age+seconds,"until":until,"before":chosen.frozen_until,"shells":limbs}
	cuffs[id] = q
	chosen.set_meta(KEY,get_instance_id())
	chosen.frozen_until = until
	if f is Creature:
		f.stagger = maxf(f.stagger,minf(0.16,seconds))
	note("lock",chosen)
	note("cuffs",limbs.size())
	cue("ice_crack",chosen.global_position)


func _free(q: Dictionary,why: String) -> void:
	cuffs.erase(q.id)
	if is_instance_valid(q.p) and q.p.get_meta(KEY,0)==get_instance_id():
		q.p.remove_meta(KEY)
		if is_equal_approx(q.p.frozen_until,q.until):
			q.p.frozen_until = q.before
	note(why,q.id)


func _landed(h: HitEvent,f: Fighter,p: VoxelPart,res: Dictionary) -> void:
	super(h,f,p,res)
	if retired or snapped or not is_instance_valid(f) or f is Creature or not cuffs.has(f.get_instance_id()):
		return
	if h.get_meta(&"bound_ice",0)==get_instance_id() or not _live(p) or res.is_empty() or res.get("blocked",false) or res.get("clot",false) or res.get("cocoon",false):
		return
	var q: Dictionary = cuffs[f.get_instance_id()]
	if p!=q.p or p.fighter!=f or p==f.torso or p==f.head or p.get_meta(KEY,0)!=get_instance_id():
		return
	if age<float(q.born)+float(threshold.show_s) or p.frozen_until<=VoxelPart.clock() or not home.can_hit(f):
		return
	if h.get_meta(&"bone_safe",false) or not Rule.breaks(h,false,false,threshold):
		return
	snapped = true
	h.set_meta(&"severed_part",String(p.part_name))
	if h.has_meta(&"cast"):
		SpellHits.spell_state(h)["severed_part"] = String(p.part_name)
	var pieces: Dictionary = res if res.has("severed") else {"severed":[],"removed":[]}
	_free(q,"snapped")
	f.detach_limb(p,pieces,true)
	SpellHits.send_off(p,{"dir":h.velocity.normalized(),"axis":SpellHits.edge_line(h,-h.normal)})
	cue("ice_crack",p.global_position)


func _undress() -> void:
	for image: Node3D in shells:
		if is_instance_valid(image):
			image.hide()
			image.queue_free()
	shells.clear()


func maintain(_dt: float) -> void:
	for q: Dictionary in cuffs.values():
		if age>=float(q.end) or not is_instance_valid(q.f) or not q.f.alive or not _live(q.p) or q.p.fighter!=q.f or q.p.frozen_until<=VoxelPart.clock():
			_free(q,"thawed")
	if coat<=0.0 or Reveal.marked(source):
		_undress()
	for i: int in shells.size():
		var image = shells[i]
		var a := source.torso.global_position
		var b := a+_offset(i)
		image.visible = sees(a,b) and ground(b).is_finite()
		image.global_position = b
		image.track(coat)


func _probe(a: Vector3,b: Vector3,point: Vector3,r: float) -> bool:
	var at := a if a.is_equal_approx(b) else Geometry3D.get_closest_point_to_segment(point,a,b)
	return point.distance_to(at)<=r and sees(point,at)


func _lit(a: Vector3,b: Vector3,r: float,skin: Fighter) -> bool:
	for q: Dictionary in cuffs.values():
		if is_instance_valid(q.f) and q.f==skin:
			return true
		for limb: VoxelPart in q.shells:
			if _live(limb) and _probe(a,b,limb.global_position,r+0.31):
				return true
	for image: Node3D in shells:
		if is_instance_valid(image) and _probe(a,b,image.global_position,r+0.76):
			return true
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and _probe(a,b,p.pos,r+float(cfg.ripple_m)):
			return true
	var anchors := posts.duplicate()
	if not trap.is_empty():
		anchors.append(trap)
	if not front.is_empty():
		anchors.append(front)
	for q: Dictionary in anchors:
		if _probe(a,b,q.at+UP*0.48,r+float(cfg.copy_m)):
			return true
	if not jet.is_empty() and _probe(a,b,jet.to,r+float(cfg.ripple_m)):
		return true
	return false


func lit_segment(a: Vector3,b: Vector3,r: float,skin: Fighter) -> void:
	if not retired and not exposed and _lit(a,b,r,skin):
		exposed = true
		_undress()
		note("revealed")


func felt(school: String,at: Vector3,r: float,_energy: float,_from: Vector3) -> void:
	if school=="light":
		lit_segment(at,at,r,null)


func flame(at: Vector3,r: float) -> void:
	super(at,r)
	for q: Dictionary in cuffs.values():
		if _live(q.p) and q.p.global_position.distance_to(at)<=r+0.26:
			_free(q,"thawed")


func waiting() -> bool:
	return super() or not cuffs.is_empty()


func retire() -> void:
	for q: Dictionary in cuffs.values():
		_free(q,"thawed")
	_undress()
	super()


func _exit_tree() -> void:
	retire()
	super()


func _frost(out: Array,q: Dictionary,t: float) -> void:
	if not is_instance_valid(q.f):
		return
	for limb: VoxelPart in q.shells:
		if not _live(limb) or (limb!=q.p and (exposed or Reveal.marked(q.f))):
			continue
		for i in 7:
			var d := Vector3.RIGHT.rotated(UP,i*TAU/7.0)
			var local := d*maxf(limb.half_ext.x,limb.half_ext.z)+UP*(0.091*sin(i*3.7))
			out.append(VoxelShape.cube(limb.to_global(local),0.084,PEARL if i%2 else CYAN,0.49))
		if limb==q.p:
			for i in 4:
				var u := fposmod(0.25*i+t*1.7,1.0)
				out.append(VoxelShape.cube(limb.global_position+UP*(u*0.27)+flat_aim()*(0.12+u*0.13),0.059*(1.0-u),PEARL,0.41))


func paint(out: Array) -> void:
	super(out)
	var t := 0.0 if quiet else age
	for q: Dictionary in cuffs.values():
		_frost(out,q,t)
	if exposed:
		return
	for i in 3:
		var d := _offset(i)
		for p: SolidPieces.Piece in thrown:
			if p.in_flight() and not p.ward_hit:
				var off := flat_aim().cross(UP)*(i-1)*0.31+UP*(0.31 if i==1 else -0.27)
				_crystal(out,p.pos+off,p.vel.normalized(),1.0,LILAC)
		if not jet.is_empty():
			Line.line(out,jet.from,jet.to+d*float(cfg.ripple_m),0.064,LILAC)
		if not front.is_empty():
			for j in 15:
				var axis := flat_aim().rotated(UP,j*TAU/15.0)
				_crystal(out,front.at+axis*(float(front.r)+0.21*i)+UP*(i-1)*0.29,axis,0.61,LILAC)
		if not trap.is_empty():
			for j in 6:
				var axis := flat_aim().rotated(UP,j*TAU/6.0)
				_crystal(out,trap.at+d+axis*0.46+UP*0.096,axis,0.65,LILAC)
		for post: Dictionary in posts:
			var a: Vector3 = post.at+d
			Line.line(out,a+UP*0.08,a+UP*float(cfg.post_h),0.19,LILAC)
			for j in 3:
				_crystal(out,a+UP*(0.43+j*0.48),UP.rotated(flat_aim(),j-0.81),0.79,LILAC)
		if i<shells.size() and is_instance_valid(shells[i]) and shells[i].visible:
			for j in 8:
				var axis := flat_aim().rotated(UP,j*TAU/8.0)
				_crystal(out,shells[i].global_position+axis*0.37,(UP+axis*0.23).normalized(),0.75,LILAC)
