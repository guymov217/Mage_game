extends "res://scripts/duel/pairs/gravity_cast.gd"
## A ringing joint follows one real edge of the support graph. Nothing
## travels from one support to a nearby but independent block.
const Garden := preload("res://scripts/duel/pairs/sight_garden.gd")
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const COPPER := Color("e2a14f")
const MINT := Color("95efd6")
var affected := {}
var muted := {}
var flashes := []
var pending := {}
var landed_on := {}


func start() -> void:
	court.hits.landed.connect(_receive)
	super()


func release_look() -> Dictionary:
	return {"chunks":[COPPER,MINT],"light":COPPER,"sparks":[MINT,Color.WHITE],"n":15}


func eligible(f: Fighter,single := 0) -> bool:
	return Garden.opponent(self,f) and super(f,single)


func _answer() -> void:
	if coat>0.0 and is_instance_valid(source.grabbed_by) and source.grabbed_by is Wizard and eligible(source.grabbed_by.f):
		_reply = coat_grab(source.grabbed_by.f,source.torso.global_position)
		coat = 0.0
		note("shed")
	super()


func _support(at: Vector3) -> Breakable:
	var ray := PhysicsRayQueryParameters3D.create(at+UP*0.16,at-UP*0.41,MASK)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty() or hit.normal.y<0.54:
		return null
	var b := SolidPieces.breakable_of(hit.collider)
	return b if _live(b) else null


func _live(b: Breakable) -> bool:
	return is_instance_valid(b) and not b.broken and b.carrying and not b.is_queued_for_deletion() and b.is_inside_tree() and court.is_ancestor_of(b) and b.get_world_3d()==get_world_3d() and (b.masonry or b.kind in ["glass","crystal","ice","stone","marble"])


func _face(b: Breakable,at: Vector3) -> Vector3:
	if b.local_box.has_volume():
		return b.to_global(b.to_local(at).clamp(b.local_box.position,b.local_box.end))
	var box := Growth.box_of(b)
	return at.clamp(box.position,box.end)


func _joints(b: Breakable,at: Vector3) -> Array:
	if not _live(b):
		return []
	var list := [b]
	var house: Structure = b.structure
	if not is_instance_valid(house) or b.node<0 or b.node>=house.blocks.size() or house.blocks[b.node]!=b or house.state[b.node]!=Structure.SLEEP:
		return list
	var g := house.graph
	var adjacent := {}
	for group: PackedInt32Array in [g.rests_on[b.node],g.carries[b.node],g.hangs[b.node],g.hung_by[b.node]]:
		for i: int in group:
			if i>=0 and i!=b.node and i<house.blocks.size() and house.state[i]==Structure.SLEEP and g.alive[i]:
				adjacent[i] = true
	var ordered := adjacent.keys()
	ordered.sort()
	for i: int in ordered:
		var item: Breakable = house.blocks[i]
		if _live(item) and item.structure==house and item.node==i and at.distance_to(_face(item,at))<=Tuning.f("combo.structure_boom.max_m"):
			list.append(item)
			if list.size()>=int(cfg.node_n):
				break
	return list


func _open(q: Dictionary) -> void:
	landed_on = q
	super(q)
	landed_on = {}


func blow(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,j: float,school: String,kind := "blunt",heat := 0.0) -> HitEvent:
	var before: int = (f as Creature).visual.cell_count() if f is Creature else 0
	var h := super(f,p,at,d,j,school,kind,heat)
	if h!=null and not landed_on.is_empty() and not landed_on.get("quiet",false):
		pending[h.get_instance_id()] = {"f":f,"p":p,"before":before,"until":age+0.23,"floor":not f.in_air(),"q":landed_on}
	return h


func _receive(h: HitEvent,f: Fighter,p: VoxelPart,res: Dictionary) -> void:
	var id := h.get_instance_id()
	if not pending.has(id):
		return
	var stamp: Dictionary = pending[id]
	pending.erase(id)
	if res.get("stone",false) or (f is Creature and (f.visual.cell_count()>=int(stamp.before) or (trial_id>0 and f.last_spell_id!=trial_id))):
		return
	if stamp.f==f and stamp.p==p and h.caster_id==source.slot and not res.is_empty() and not res.get("blocked",false) and not res.get("stopped",false) and not res.get("clot",false) and not res.get("cocoon",false):
		_jolt(stamp)


func _jolt(stamp: Dictionary) -> void:
	var f: Fighter = stamp.f
	if age>=float(stamp.until) or not stamp.floor or stamp.q.get("quiet",false) or not eligible(f) or not mobile(f) or not is_instance_valid(stamp.p) or stamp.p.severed or stamp.p.missing or stamp.p.stone or stamp.p.freeze or stamp.p.fighter!=f:
		return
	var id := f.get_instance_id()
	var quiet := spec.form=="nova" and not f is Creature
	if quiet and RuneTrap.has_status(f,"silenced"):
		return
	var span := control(f,Tuning.f("sound.nova_silence_s")*Tuning.f("combo.payload_share") if quiet else float(cfg.daze_s))
	if span<=0.0:
		return
	if quiet:
		if not RuneTrap._status.has(id):
			RuneTrap._status[id] = {}
		var until := RuneTrap.clock()+span
		RuneTrap._status[id]["silenced"] = until
		muted[id] = until
		note("silenced",id)
	else:
		f.daze(span)
		note("rung",id)


func _ring_tile(q: Dictionary,b: Breakable,main: bool) -> void:
	if not _live(b) or affected.has(b.get_instance_id()) or affected.size()>=int(cfg.tile_n):
		return
	var at := _face(b,q.at)
	affected[b.get_instance_id()] = true
	flashes.append({"from":q.at+UP*0.09,"at":at+UP*0.09,"end":age+float(cfg.flash_s)})
	var energy := float(cfg.kick_j)*clampf(spec.power,0.69,1.08)*float(q.k)*(1.0 if main else 0.72)
	if b.kind in ["glass","crystal","ice"]:
		b.collapse(at,Vector3.DOWN,energy)
		note("shattered",at)
	elif energy>=Breakable.J_MIN:
		b.struck(at,energy,Vector3.DOWN)
		note("weakened",at)


func opened(q: Dictionary) -> void:
	if q.get("quiet",false):
		return
	var support := _support(q.at)
	var joints := _joints(support,q.at)
	for f: Fighter in others():
		if not eligible(f,q.single) or struck.has(f.get_instance_id()) or f.in_air() or flat_gap(f,q.at)>Tuning.f("combo.structure_boom.max_m"):
			continue
		var foot := leg(f)
		if not is_instance_valid(foot):
			continue
		var floor_at := ground(foot.global_position,1.34)
		if not floor_at.is_finite() or _support(floor_at) not in joints or not sees(floor_at+UP*0.08,foot.global_position):
			continue
		_impact(f,foot,foot.global_position,Vector3.DOWN,float(q.k)*float(cfg.joint_k),false)
	for b: Breakable in joints:
		_ring_tile(q,b,b==support)
	if joints.is_empty():
		note("bedrock",q.at)
	cue("splinter_burst",q.at)


func gust(at: Vector3,r: float) -> void:
	for q: Dictionary in marks+fields:
		if at.distance_to(q.at+UP*0.35)<r+float(q.r) and sees(at,q.at+UP*0.13):
			q["quiet"] = true
			note("muffled",q.at)
	# A sky drop is removed from marks before the hit queue flush.
	# Air in that interval still muffles the joint, not the blow.
	if not landed_on.is_empty() and at.distance_to(landed_on.at+UP*0.35)<r+float(landed_on.r) and sees(at,landed_on.at+UP*0.13):
		landed_on["quiet"] = true
		note("muffled",landed_on.at)
	for id: int in muted.keys():
		var f := instance_from_id(id) as Fighter
		if is_instance_valid(f) and is_instance_valid(brushes(f,at,r)) and sees(at,f.torso.global_position):
			_unmute(id)


func _unmute(id: int) -> void:
	var status: Dictionary = RuneTrap._status.get(id,{})
	if status.get("silenced",-1.0)==muted[id]:
		status.erase("silenced")
	muted.erase(id)


func after(_dt: float) -> void:
	for id: int in pending.keys():
		var q: Dictionary = pending[id]
		if age>=q.until or not eligible(q.f):
			pending.erase(id)
		elif q.f is Creature and trial_id>0 and q.f.last_spell_id==trial_id and q.f.visual.cell_count()<q.before:
			pending.erase(id)
			_jolt(q)
	for id: int in muted.keys():
		if RuneTrap.clock()>=muted[id]:
			_unmute(id)
	flashes = flashes.filter(func(q):return age<q.end)


func busy() -> bool:
	return super() or not pending.is_empty() or not muted.is_empty() or not flashes.is_empty()


func retire() -> void:
	if is_instance_valid(court) and is_instance_valid(court.hits) and court.hits.landed.is_connected(_receive):
		court.hits.landed.disconnect(_receive)
	pending.clear()
	for id: int in muted.keys():
		_unmute(id)
	flashes.clear()
	super()


func details(out: Array) -> void:
	for q: Dictionary in marks:
		if q.get("quiet",false):
			continue
		var a: Vector3 = q.at+UP*(1.51+0.14*cos(age*11.0))
		var axis := flat_aim()
		for i in 6:
			var d := axis.rotated(UP,i*TAU/6.0)
			Ink.line(out,a+d*0.11,a+d*0.31-UP*0.46,0.091,COPPER,0.73)
		out.append(VoxelShape.cube(a-UP*0.5+axis*0.105*sin(age*12.0),0.151,MINT,0.88))
	for q: Dictionary in flashes:
		var a: Vector3 = q.from
		var b: Vector3 = q.at
		var phase := 1.0-(float(q.end)-age)/float(cfg.flash_s)
		for i in 4:
			var d := flat_aim().rotated(UP,i*TAU/4.0)
			var mid := a.lerp(b,0.52)+d*0.17+UP*(1.0-phase)*0.26
			Ink.line(out,a,mid,0.066,COPPER)
			Ink.line(out,mid,b+d*(0.34+phase*0.12),0.054,MINT)
