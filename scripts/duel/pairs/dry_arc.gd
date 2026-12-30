extends "res://scripts/duel/pairs/force_order.gd"
## An isolated shock. Find the closest visible body for a pulse.
## A spent front cannot spend another control or chain to a conductor.
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const WHITE := Color("fffbff")
var reply := {}
const GOLD := Color("ffe846")
var spent := false
var waiting := {}
var flashes := []
var earthed := false


func _allowed(f: Fighter) -> bool:
	if not is_instance_valid(f) or not f.alive or not is_instance_valid(f.torso) or not super(f):
		return false
	if f is Creature:
		var summoner_slot := int(f.memory.get("summoner",-1))
		return summoner_slot<0 or (summoner_slot!=source.slot and not SpellHits.teammate(summoner_slot,source))
	return not friend(f)


func _contact(p: SolidPieces.Piece,hit: Dictionary,k: float) -> void:
	if p.caster==source and not p.has_meta(&"catcher_hold"):
		super(p,hit,k)


func answer(h: HitEvent,p: VoxelPart) -> void:
	if reply.is_empty() and coat>0.0:
		reply = coat_hit(h,p.global_position)
		coat = 0.0


func _return_hit() -> void:
	if coat>0.0 and is_instance_valid(source.grabbed_by):
		var other: Node = source.grabbed_by.f if source.grabbed_by is Wizard else source.grabbed_by
		if other is Fighter:
			reply = coat_grab(other,source.torso.global_position)
			coat = 0.0
	if reply.is_empty():
		return
	var hit := reply
	reply = {}
	for f: Fighter in others():
		if not _allowed(f) or not coat_from(f,hit):
			continue
		var p := brushes(f,hit.at,float(cfg.coat_m))
		if _live(p) and sees(hit.at,p.global_position):
			_touch(f,p,p.global_position,p.global_position-hit.at,0.85)
		break


func release_look() -> Dictionary:
	return {"chunks":[WHITE,GOLD],"light":WHITE,"sparks":[GOLD,Art.LILAC],"n":13}


func burst() -> void:
	_send(ev.aim_dir,1.0)
	cue("hand_open",ev.tip)


func _pick(a: Vector3,r: float) -> void:
	var list := near(a,r)
	list.sort_custom(func(x,y):return x[1]<y[1])
	for b: Array in list:
		if not _allowed(b[0]):
			continue
		var pt := skin_at(b[0],a)
		if sees(a,pt):
			_touch(b[0],b[2],pt,pt-a,1.0)
			break


func nova() -> void:
	_pick(source.torso.global_position,float(cfg.nova_m))
	cue("hand_open",source.torso.global_position)


func _watch() -> void:
	if spent:
		sites.clear()
		return
	if spec.form!="raise":
		super()
		return
	for site: Dictionary in sites.duplicate():
		if age>=spec.duration_s:
			sites.erase(site)
		elif age>=float(site.ready):
			_pick(site.at+UP*0.95,float(cfg.rise_m))


func _touch(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,k: float) -> bool:
	if spent or not _allowed(f) or not _live(p) or p.fighter!=f:
		return false
	spent = true
	waiting = {"f":f,"p":p,"until":age+0.24}
	if not super(f,p,at,d,k):
		waiting.clear()
		return false
	note("pressure",f.get_instance_id())
	if spec.form=="imbue":
		note("returned",f.get_instance_id())
	return true


func _grounded(f: Fighter) -> bool:
	if earthed:
		return true
	var a := f.torso.global_position
	var end := a-UP*1.79
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a,end,MASK))
	var b := SolidPieces.breakable_of(hit.get("collider"))
	if b!=null and not b.broken and b.kind in ["earth","stone"] and f.on_ground:
		return true
	for prop: Breakable in Breakable.all:
		if not is_instance_valid(prop) or prop.broken or not prop.is_inside_tree() or prop.get_world_3d()!=get_world_3d() or prop.kind not in ["earth","stone"]:
			continue
		var box := Growth.box_of(prop)
		var pt := a.clamp(box.position,box.end)
		if a.distance_to(pt)>float(cfg.brace_m):
			continue
		var test := PhysicsRayQueryParameters3D.create(a,box.get_center(),MASK)
		var first := get_world_3d().direct_space_state.intersect_ray(test)
		if SolidPieces.breakable_of(first.get("collider"))==prop:
			return true
	return false


func deliver(f: Fighter,p: VoxelPart) -> void:
	if waiting.is_empty() or waiting.f!=f or waiting.p!=p or not _allowed(f) or not _live(p):
		return
	waiting.clear()
	if Knockback.guarded(f) or f.state in ["down","rising"] or is_instance_valid(f.grabbed_by) or Tuning.i("combo.zone_control_hits")<1:
		return
	if f is Creature and (f.boss or f.reactor().guarded() or home.room.yields(f)<=0.0):
		return
	var span := float(cfg.hold_s if spec.form=="beam" else cfg.shock_s)*clampf(home.room.dazes(f),0.0,1.0)
	if _grounded(f):
		span *= 0.5
		note("grounded",f.get_instance_id())
	if span<0.04 or not RuneTrap.claim_control(f,span):
		return
	f.stagger = maxf(f.stagger,span)
	flashes.append({"p":p,"end":age+span})
	note("shock",span)
	cue("fuse_spit",p.global_position)


func advance(_dt: float) -> void:
	_return_hit()
	if not waiting.is_empty() and age>=float(waiting.until):
		waiting.clear()
	flashes = flashes.filter(func(q):return age<float(q.end) and is_instance_valid(q.p))


func cancel_at(at: Vector3,r: float,school: String) -> void:
	if school!="space":
		return
	if coat>0.0 and is_instance_valid(brushes(source,at,r)):
		coat = 0.0
	if not waiting.is_empty() and _live(waiting.p) and at.distance_to(waiting.p.global_position)<r+0.21:
		waiting.clear()


func felt(school: String,at: Vector3,r: float,power: float,origin: Vector3) -> void:
	super(school,at,r,power,origin)
	if school!="earth" or retired:
		return
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and p.pos.distance_to(at)<=r+p.radius and sees(at,p.pos):
			earthed = true
	if not waiting.is_empty() and _live(waiting.p) and at.distance_to(waiting.p.global_position)<r+0.21:
		earthed = true


func active() -> bool:
	return not waiting.is_empty() or not flashes.is_empty() or not reply.is_empty()


func clear_objects() -> void:
	waiting.clear()
	flashes.clear()
	reply.clear()


func picture(out: Array,t: float) -> void:
	if spec.form=="wall":
		# A separate zigzag per live palm. Dry arcs do not chain between sites.
		var spark_side := flat_aim().cross(UP)
		for post: Dictionary in sites:
			var flash_tip: Vector3 = post.at+UP*(2.21+0.11*sin(t*8.2))+spark_side*0.17
			var elbow_at: Vector3 = post.at+UP*1.57-spark_side*0.36
			var kink_at: Vector3 = post.at+UP*1.61+spark_side*0.25
			var palm_at: Vector3 = post.at+UP*0.86-spark_side*0.14
			Ink.line(out,flash_tip,elbow_at,0.137,GOLD,1.1)
			Ink.line(out,elbow_at,kink_at,0.114,WHITE,1.2)
			Ink.line(out,kink_at,palm_at,0.124,GOLD,1.13)
			out.append(VoxelShape.cube(flash_tip,0.18,WHITE,1.3))
	for q: Dictionary in flashes:
		if not _live(q.p):
			continue
		var at: Vector3 = q.p.global_position
		for i in 5:
			var n := Vector3.RIGHT.rotated(UP,t*4.6+TAU*i/5.0)
			var mid := at+n*0.39
			Ink.line(out,at+UP*0.33,mid+UP*0.14,0.051,WHITE,1.17)
			Ink.line(out,mid+UP*0.14,mid-UP*0.16-n*0.16,0.068,GOLD,1.26)
			Ink.line(out,mid-UP*0.16-n*0.16,at-UP*0.27,0.054,WHITE,1.24)
