extends "res://scripts/duel/pairs/door_cast.gd"
## He and the thing beside the caster trade matter (traded_matter.gd): two thin rings turn once, then his whole robe is what the thing was
## and the thing hangs there in his cloth. The struck plate's patch is the small, exact part of the same trade:
## both patches retain the identity of their actual material. The
## receiver may lose cells naturally. An unrelated replacement never
## inherits their weight, colour, wear or hardness.
const Forge := preload("res://scripts/duel/pairs/forge_contact.gd")
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const SOURCE_TAG := &"ord_entry_trade"
const RECEIVER := &"ord_receiving_trade"
const HONEY := Color("f9c954")
var entry := {}
var pending := []
var swaps := []
const Traded := preload("res://scripts/duel/pairs/traded_matter.gd")
var traded: RefCounted
var rings := []                       # {f, at, kind, thing, born, due, secs}: turning; whoever is no longer there when they close is spared
var _climb := {}
var _opening := Vector3.INF           # from the place struck to the ring that opens for it
var fizzles := []                     # {at, born}: where no ring had room
const MOUTH_R := 0.31                 # (the aperture door_cast asks for)




func start() -> void:
	traded = Traded.new(self)
	entry = _read_entry()
	super()


func spend_leaf(f: Fighter,ev_: HitEvent,part: VoxelPart) -> bool:
	return traded.hit_on(f,ev_,part)


## (asked by the fighter while his robe is iron or bronze): a light edge only scores it, and it weighs.
func mail_load(_f: Fighter) -> float:
	return float(cfg.iron_kg)


func turn_edge(f: Fighter,part: VoxelPart,_at: Vector3,J: float) -> bool:
	return traded.has(f) and part!=f.head and J<float(cfg.iron_turns_J)


## The thing nearest to `at` that has a matter to give.
func _thing_by(at: Vector3,r: float,but: Array = []) -> Breakable:
	var best: Breakable = null
	for b: Breakable in Breakable.all:
		if not is_instance_valid(b) or b.broken or not b.is_inside_tree() or not court.is_ancestor_of(b) or b.family=="tile" or not Traded.MATTER.has(b.kind) or b in but or b.has_meta(&"cloth_thing"):
			continue
		var box := Growth.box_of(b)
		if box.size.y<0.3:
			continue
		var d := at.clamp(box.position,box.end).distance_to(at)
		if d<r:
			r = d
			best = b
	return best


func _donor() -> Breakable:
	var b: Variant = entry.get("body")
	return b if is_instance_valid(b) and not b.broken and Growth.box_of(b).size.y>0.3 else null


func _ring_on(f: Fighter) -> void:
	if f.has_meta(Traded.TAG) or rings.any(func(q): return q.f==f):
		return
	var kind := String(entry.get("kind","stone"))
	var thing := _donor()
	if spec.form in ["burst","wall","nova"]:
		var by: Breakable = _thing_by(f.torso.global_position,3.0,rings.map(func(q): return q.thing)) if spec.form!="nova" else null
		if by!=null:
			kind = by.kind
			thing = by
		elif spec.form=="nova":
			var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(f.torso.global_position,f.torso.global_position-UP*2.4,VoxelPart.LAYER_WORLD))
			var under: Breakable = SolidPieces.breakable_of(hit.collider) as Breakable if not hit.is_empty() else null
			kind = under.kind if under!=null and Traded.MATTER.has(under.kind) else "stone"
			thing = null
	if not Traded.MATTER.has(kind):
		kind = "stone"
	if thing!=null and thing.has_meta(&"cloth_thing"):
		thing = null
	rings.append({"f":f,"at":f.torso.global_position,"kind":kind,"thing":thing,"born":age,"due":age+float(cfg.turn_s),
		"secs":float(cfg.long_s) if spec.form in ["bolt","rune","imbue","beam"] else float(cfg.short_s)})
	note("rings",f)
	cue("prism_ray",f.torso.global_position)
	if thing!=null:
		cue("prism_ray",thing.global_position+UP)


func _close_rings() -> void:
	for q: Dictionary in rings.duplicate():
		if age<float(q.due):
			continue
		rings.erase(q)
		if not is_instance_valid(q.f) or not q.f.alive or q.f.torso.global_position.distance_to(q.at)>float(cfg.ring_hold_m):
			note("slipped_out",true)
			continue
		if q.thing!=null and (not is_instance_valid(q.thing) or q.thing.broken):
			note("no_donor",true)
			continue
		traded.put(q.f,q.kind,float(q.secs)*(1.0 if q.f==source else float(home.room.dazes(q.f))),q.thing)


func imbue() -> void:
	super()
	_ring_on(source)


## The Ray creeps up him from the feet for as long as it is held on him.
func _creep(dt: float) -> void:
	if held<0.0 or jet.is_empty():
		_climb.clear()
		return
	var f: Fighter = jet.hit.get("fighter") if not jet.hit.is_empty() else null
	if f==null or not eligible(f):
		return
	if not _climb.has("f") or _climb.f!=f:
		if f.has_meta(Traded.TAG) or DuelWard.covers(f,jet.dir) or not traded.put(f,String(entry.get("kind","stone")),float(cfg.long_s),_donor(),0.05):
			return
		_climb = {"f":f}
		note("rings",f)
	for e: Dictionary in traded.rows:
		if e.f==f:
			e.rise = minf(1.0,float(e.rise)+dt/float(cfg.creep_s))


func raise() -> void:
	super()
	var at := spot_ahead()
	if not at.is_finite():
		return
	var b := _thing_by(at+UP*0.8,2.6)
	if b==null:
		b = _donor()
	if b==null:
		return
	var other := _thing_by(at+UP*0.8,6.0,[b])
	traded.things(b,float(cfg.thing_s),Traded.robe_of(source))
	if other!=null and other.kind!=b.kind:
		traded.things(other,float(cfg.thing_s),Color.WHITE,b.kind)
	cue("prism_ray",b.global_position+UP)


func _read_entry() -> Dictionary:
	var a := source.torso.global_position
	var best := float(cfg.reach_entry_m)
	var chosen := {}
	for b: Breakable in Breakable.all:
		if not is_instance_valid(b) or not b.is_inside_tree() or b.is_queued_for_deletion() or b.broken or b.has_meta(SOURCE_TAG) or b.collision_layer==0 or not court.is_ancestor_of(b):
			continue
		if b.family=="tile" or b.kind not in ["stone","wood","ice","iron","bronze","marble","clay"] or b.global_position.distance_to(a)>best+4.1:
			continue
		var box := Growth.box_of(b)
		var at := a.clamp(box.position,box.end)
		var dist := at.distance_to(a)
		if dist<0.19 or dist>best or not sees(a,at.move_toward(a,0.05)):
			continue
		chosen = {"at":at,"kind":b.kind,"body":b}
		best = dist
	if chosen.is_empty():
		var ray := PhysicsRayQueryParameters3D.create(a,a-UP*3.1,VoxelPart.LAYER_WORLD)
		var hit := get_world_3d().direct_space_state.intersect_ray(ray)
		if hit.is_empty() or hit.normal.y<0.64:
			return {}
		var b := SolidPieces.breakable_of(hit.collider)
		if is_instance_valid(b) and b.has_meta(SOURCE_TAG):
			return {}
		var mat := "stone"
		if is_instance_valid(b) and b.kind in ["stone","wood","ice","iron","bronze","marble","clay"]:
			mat = b.kind
		chosen = {"at":hit.position,"kind":mat,"body":b,"fixed":not is_instance_valid(b)}
	note("donor",chosen.kind)
	return chosen


func exit_vector(at: Vector3) -> Vector3:
	return _opening if _opening.is_finite() else flat_aim().cross(UP)*float(cfg.approach_m)+UP*float(cfg.side_h)


## The ring opens wherever there is room for it: first at his side as it always did, then round him, then nearer, higher, and at last
## over his head; and if the very place is crowded by furniture, half a step beside it. {at, step} or {}.
func _way_in(at: Vector3) -> Dictionary:
	var side := flat_aim().cross(UP)
	for off: Vector3 in [Vector3.ZERO,-flat_aim()*float(cfg.aside_m),side*float(cfg.aside_m),-side*float(cfg.aside_m),flat_aim()*float(cfg.aside_m)]:
		var foot := at if off.is_zero_approx() else ground(at+off+UP*0.2)
		if not foot.is_finite() or not sees(at+UP*0.9,foot+UP*0.9):
			continue
		for high: float in [float(cfg.side_h),float(cfg.side_top_m)]:
			for far: float in [float(cfg.approach_m),float(cfg.near_side_m)]:
				for turn: float in [0.0,PI,0.8,-0.8,PI-0.8,PI+0.8,PI*0.5,-PI*0.5]:
					var step := side.rotated(UP,turn)*far+UP*high
					if Mouth.clear(self,foot,foot+step,MOUTH_R):
						return {"at":foot,"step":step}
		if Mouth.clear(self,foot,foot+UP*float(cfg.drop_m),MOUTH_R):
			return {"at":foot,"step":UP*float(cfg.drop_m)}
	return {}


## Something stands between him and every place it could open at: then it ends there, and one sees it end.
func _shut_out(from: Vector3,goal: Vector3) -> void:
	if retired or not marks.is_empty() or not fizzles.is_empty():
		return
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from,goal,MASK))
	_fizzle((hit.position if not hit.is_empty() else goal)-from.direction_to(goal)*0.15-UP*0.95)


func bolt() -> void:
	super()
	_shut_out(ev.tip,ev.lock_point if ev.lock_point.is_finite() else ev.tip+ev.aim_dir*float(cfg.drop_m))


func burst() -> void:
	super()
	var chest := feet_point()+UP*0.95
	_shut_out(chest,chest+flat_aim()*float(cfg.blast_m))


func _point(at: Vector3,r: float,k: float,wait := 0.0,single := 0) -> void:
	_opening = Vector3.INF
	if not retired and at.is_finite() and _count<int(cfg.damage_n):
		var found := _way_in(at)
		if found.is_empty():
			_fizzle(at)
		else:
			_opening = found.step
			at = found.at
	super(at,r,k,wait,single)


## No room for a ring anywhere: it shows, and it shows where. Two small rings begin to turn and fall in.
func _fizzle(at: Vector3) -> void:
	fizzles.append({"at":at+UP*0.95,"born":age})
	splash(at+UP*0.95,UP,12,1.6,0.05,[HONEY,Color("a874ff"),Color("5b5470")],0.5)
	note("fizzled",at)
	cue("prism_split",at+UP)


func _stamp(q: Dictionary) -> void:
	for f: Fighter in others():
		if not eligible(f,q.single) or struck.has(f.get_instance_id()) or flat_gap(f,q.at)>float(q.r):
			continue
		var p := brushes(f,q.at+UP*0.94,float(q.r)+0.59) if f is Creature else f.torso
		if not is_instance_valid(p) or p.fighter!=f or p.severed or p.missing:
			continue
		var at := p.to_global(p.to_local(q.exit).clamp(-p.half_ext,p.half_ext))
		if not sees(q.exit,at) or Mouth.guarded(self,f,q.gate,at,"space"):
			continue
		var d: Vector3 = q.exit.direction_to(at)
		var cell := Forge.pick(f,p,at,float(cfg.plate_m)*f.S,false)
		Knockback._hold_hat(f)                               # (hat and all turns to stone)
		var h := blow(f,p,at,d,budget*float(cfg.hit_k)*float(q.k),"space")
		if h==null:
			continue
		h.set_meta(&"school_trial",true)
		h.set_meta(&"bone_safe",true)
		eats(h,float(cfg.pit_m)*sqrt(float(q.k)))
		pay_off(f,d,float(cfg.push_mps)*sqrt(float(q.k)),Lip.mark(false),"space")
		note("pressure",f.get_instance_id())
		if spec.form not in ["imbue","raise","beam"]:
			_ring_on(f)
		if spec.form=="imbue":
			note("returned",f.get_instance_id())
		if not entry.is_empty():
			pending.append({"cell":cell,"p":p,"f":f,"lp":p.to_local(at),"due":age+float(cfg.delay_s)})


func unfold(q: Dictionary) -> void:
	if spec.form in ["wall","raise"]:
		q.end = age+1.72
	_stamp(q)


func refresh(q: Dictionary,_dt: float,read: bool) -> void:
	if read and spec.form in ["wall","raise"]:
		_stamp(q)


func _donor_live() -> bool:
	if entry.is_empty():
		return false
	if entry.get("fixed",false):
		return true
	if not is_instance_valid(entry.body):
		return false
	var b: Breakable = entry.body
	return court.is_ancestor_of(b) and not b.broken and not b.is_queued_for_deletion() and b.is_inside_tree() and b.collision_layer!=0 and (not b.has_meta(SOURCE_TAG) or b.get_meta(SOURCE_TAG)==self)


func _swap(q: Dictionary) -> void:
	if not is_instance_valid(q.f) or not is_instance_valid(q.p):
		return
	var f: Fighter = q.f
	var p: VoxelPart = q.p
	if not _donor_live() or not eligible(f) or p.fighter!=f or p.missing or p.severed or p.has_meta(RECEIVER):
		return
	var old := "leather"
	var patch := {}
	var lease: Dictionary = q.cell
	if lease.is_empty():
		var covered := false
		if ClothLayer.on():
			for layer: ClothSurface in ClothLayer.surfaces_of(f):
				if layer.live() and layer.p==p:
					covered = true
					break
		if not covered:
			return
	else:
		if not Forge.attached(lease):
			return
		var fresh := Forge.pick(f,p,p.to_global(q.lp),float(cfg.plate_m)*f.S,false)
		if fresh.is_empty() or not is_same(fresh.ad,lease.ad) or not Forge.take(self,fresh):
			return
		lease = fresh
		old = String(lease.ad.mat)
		q.lp = lease.lp
	var delta := float(Data.material(entry.kind).get("mass",0.045))-float(Data.material(old).get("mass",0.035))
	var n := mini(int(cfg.swap_n),floori(p.mass*float(cfg.share_kg)/maxf(absf(delta),0.0001)))
	if not lease.is_empty():
		n = mini(n,int(lease.ad.alive)-1)
		var radius := Tuning.f("combo.alchemy.patch_m")*Tuning.f("combo.payload_share")*f.S
		for row: Array in f._armor_near(p,q.lp,radius):
			if patch.size()>=n:
				break
			if is_same(row[0],lease.ad) and lease.ad.on[row[1]] and not lease.ad.get("anvil",{}).has(row[1]):
				patch[int(row[1])] = entry.kind
		n = patch.size()
		if n<=0:
			Forge.release(self,lease)
			return
		lease.ad["swapped_cells"] = patch
	if n<=0:
		return
	q["cell"] = lease
	q["patch"] = patch
	q["old"] = old
	q["n"] = n
	q["kg"] = delta*n
	q["end"] = age+float(cfg.span_s)
	p.mass += float(q.kg)
	p.set_meta(RECEIVER,self)
	if is_instance_valid(entry.body):
		entry.body.set_meta(SOURCE_TAG,self)
	swaps.append(q)
	note("patch",n)
	note("exchanged",old)
	note("delta",q.kg)
	cue("brand_clang",p.global_position)


func entry_wear(b: Breakable,at: Vector3) -> float:
	if retired or swaps.is_empty() or not _donor_live() or entry.body!=b or at.distance_to(entry.at)>float(cfg.face_m):
		return 1.0
	var before := float(Data.material(entry.kind).get("hardness",0.6))
	var after_ := float(Data.material(swaps[0].old).get("hardness",0.6))
	return clampf((0.2+before)/(0.2+after_),0.42,1.84)


func _restore(q: Dictionary) -> void:
	swaps.erase(q)
	if is_instance_valid(q.p) and q.p.has_meta(RECEIVER) and q.p.get_meta(RECEIVER)==self:
		q.p.remove_meta(RECEIVER)
		q.p.mass = maxf(0.01,q.p.mass-float(q.kg))
	var lease: Dictionary = q.cell
	if not lease.is_empty() and lease.ad.get("forge_owner",0)==get_instance_id():
		lease.ad.erase("swapped_cells")
		Forge.release(self,lease)
	if swaps.is_empty() and is_instance_valid(entry.body) and entry.body.has_meta(SOURCE_TAG) and entry.body.get_meta(SOURCE_TAG)==self:
		entry.body.remove_meta(SOURCE_TAG)
	note("restored",q.n)


func after(dt: float) -> void:
	fizzles = fizzles.filter(func(q): return age-float(q.born)<float(cfg.fizzle_s))
	_close_rings()
	_creep(dt)
	traded.step(dt)
	for q: Dictionary in pending.duplicate():
		if age>=float(q.due):
			pending.erase(q)
			_swap(q)
	for q: Dictionary in swaps.duplicate():
		if age>=float(q.end) or not _donor_live() or not is_instance_valid(q.f) or not q.f.alive or not is_instance_valid(q.p) or q.p.missing or q.p.severed or not q.cell.is_empty() and (not Forge.attached(q.cell) or q.cell.ad.get("forge_owner",0)!=get_instance_id()):
			_restore(q)
		elif not q.cell.is_empty():
			var left := 0
			for i: int in q.patch:
				if q.cell.ad.on[i]:
					left += 1
			if left==0:
				_restore(q)
			elif left<int(q.n):
				var kg := float(q.kg)*left/int(q.n)
				q.p.mass += kg-float(q.kg)
				q.kg = kg
				q.n = left


func arcane(at: Vector3,r: float) -> void:
	super(at,r)
	for q: Dictionary in rings.duplicate():
		if is_instance_valid(q.f) and q.f.torso.global_position.distance_to(at)<=r+0.9 or not entry.is_empty() and entry.at.distance_to(at)<=r+0.6:
			rings.erase(q)
			note("sealed",at)


func unmake(at: Vector3,r: float) -> void:
	for e: Dictionary in traded.rows.duplicate():
		if is_instance_valid(e.f) and e.f.torso.global_position.distance_to(at)<=r+1.0 or is_instance_valid(e.thing) and at.distance_to(at.clamp(Growth.box_of(e.thing).position,Growth.box_of(e.thing).end))<=r+0.3:
			traded.give_back(e)
	var near_entry: bool = not entry.is_empty() and entry.at.distance_to(at)<=r+float(cfg.face_m)
	for q: Dictionary in pending.duplicate():
		if near_entry or is_instance_valid(q.p) and q.p.to_global(q.lp).distance_to(at)<=r+0.26:
			pending.erase(q)
	for q: Dictionary in swaps.duplicate():
		if near_entry or is_instance_valid(q.p) and q.p.to_global(q.lp).distance_to(at)<=r+0.26:
			_restore(q)


func busy() -> bool:
	return super() or not fizzles.is_empty() or not swaps.is_empty() or not pending.is_empty() or not rings.is_empty() or (traded!=null and not traded.rows.is_empty())


func retire() -> void:
	pending.clear()
	rings.clear()
	fizzles.clear()
	if traded!=null:
		traded.clear()
	for q: Dictionary in swaps.duplicate():
		_restore(q)
	super()


func details(out: Array) -> void:
	const FineInk := preload("res://scripts/duel/pairs/wing_etch.gd")
	if held>=0.0 and not retired and not jet.is_empty():
		var ray_from: Vector3 = jet.from
		var ray_to: Vector3 = jet.to
		for segment in 10:
			FineInk.line(out,ray_from.lerp(ray_to,segment/10.0),ray_from.lerp(ray_to,(segment+1)/10.0),0.074,Color("e2fd92"),1.02)
	for q: Dictionary in rings:
		var u := clampf((age-float(q.born))/float(cfg.turn_s),0.0,1.0)
		if is_instance_valid(q.f):
			_two_rings(out,q.f.torso.global_position-UP*0.1,1.05,u)
		if is_instance_valid(q.thing):
			var box := Growth.box_of(q.thing)
			_two_rings(out,box.get_center().clamp(box.position,Vector3(box.end.x,box.position.y+1.4,box.end.z)),minf(1.5,maxf(box.size.x,box.size.z)*0.5+0.4),u)
	for q: Dictionary in fizzles:
		var u := clampf((age-float(q.born))/float(cfg.fizzle_s),0.0,1.0)
		_two_rings(out,q.at-UP*0.5*u*u,0.5*(1.0-u*u),0.34+0.3*u)
	if entry.is_empty():
		return
	var t := 0.0 if is_instance_valid(court.hud) and court.hud.reduce_motion else age
	Lip.lip(out,entry.at+UP*0.042,UP,float(cfg.face_m),t,0.77)
	for q: Dictionary in swaps:
		if not is_instance_valid(q.p) or traded.has(q.p.fighter):      # (all of him is the thing's now: no patch to show)
			continue
		var p: VoxelPart = q.p
		var steel := Color("bcdced") if ClashSound.is_metal(q.old) else HONEY
		var ink := Color("c68753") if entry.kind=="wood" else Color("9bb2c9")
		var at := p.to_global(q.lp)
		var v := flat_aim().cross(UP)
		for i: int in int(q.n):
			var a: Vector3 = entry.at+UP*0.048+v*float(i%4-2)*0.071+flat_aim()*float(i/4-1)*0.066
			out.append(VoxelShape.cube(a,0.076,steel,0.83))
			var b := at+UP*float(i%3-1)*0.073+v*float(i/3-1)*0.071
			out.append(VoxelShape.cube(b,0.081,ink,0.61))
		Ink.line(out,at-UP*0.18,at+v*0.22,0.048,HONEY,1.04)


## Two thin rings, one gold and one violet, crossing: they turn once, opposite ways.
func _two_rings(out: Array,mid: Vector3,r: float,u: float) -> void:
	var n := clampi(ceili(TAU*r/0.05),24,150)
	for k: float in [1.0,-1.0]:
		var axis := UP.rotated(flat_aim(),k*0.62).rotated(UP,k*u*TAU)
		var a := axis.cross(flat_aim()).normalized()
		var b := axis.cross(a)
		var on := int(n*minf(1.0,u*3.0))
		for i in on:
			var g := TAU*i/n
			out.append(VoxelShape.cube(mid+(a*cos(g)+b*sin(g))*r,0.032 if i%8 else 0.055,Color("ffd36a") if k>0.0 else Color("a874ff"),2.0 if i%8 else 2.8,0.0))
