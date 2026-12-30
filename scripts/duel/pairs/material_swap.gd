extends "res://scripts/duel/pairs/door_cast.gd"
## Both patches retain the identity of their actual material. The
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


func start() -> void:
	entry = _read_entry()
	super()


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
	var axis := flat_aim().cross(UP)
	var step := axis*float(cfg.approach_m)
	if not sees(at+UP*float(cfg.side_h),at+UP*float(cfg.side_h)+step):
		step = -step
	return step+UP*float(cfg.side_h)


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
		var h := blow(f,p,at,d,budget*float(cfg.hit_k)*float(q.k),"space")
		if h==null:
			continue
		h.set_meta(&"school_trial",true)
		h.set_meta(&"bone_safe",true)
		eats(h,float(cfg.pit_m)*sqrt(float(q.k)))
		pay_off(f,d,float(cfg.push_mps)*sqrt(float(q.k)),Lip.mark(false),"space")
		note("pressure",f.get_instance_id())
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


func after(_dt: float) -> void:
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


func unmake(at: Vector3,r: float) -> void:
	var near_entry: bool = not entry.is_empty() and entry.at.distance_to(at)<=r+float(cfg.face_m)
	for q: Dictionary in pending.duplicate():
		if near_entry or is_instance_valid(q.p) and q.p.to_global(q.lp).distance_to(at)<=r+0.26:
			pending.erase(q)
	for q: Dictionary in swaps.duplicate():
		if near_entry or is_instance_valid(q.p) and q.p.to_global(q.lp).distance_to(at)<=r+0.26:
			_restore(q)


func busy() -> bool:
	return super() or not swaps.is_empty() or not pending.is_empty()


func retire() -> void:
	pending.clear()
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
	if entry.is_empty():
		return
	var t := 0.0 if is_instance_valid(court.hud) and court.hud.reduce_motion else age
	Lip.lip(out,entry.at+UP*0.042,UP,float(cfg.face_m),t,0.77)
	for q: Dictionary in swaps:
		if not is_instance_valid(q.p):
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
