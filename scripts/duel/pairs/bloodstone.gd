extends "res://scripts/duel/pairs/transmute_cast.gd"
## The settled loss has one owner. A ruby bed retires the real deposits
## once and stays with this room after the loose, short-lived grit ends.
const Facet := preload("res://scripts/duel/pairs/ruby_socket.gd")
const Bank := preload("res://scripts/duel/pairs/blood_ledger.gd")
const Garden := preload("res://scripts/duel/pairs/sight_garden.gd")
const Cuts := preload("res://scripts/duel/pairs/life_suture.gd")
const STONE := &"ord_bloodstone"
var gem := Facet.new()
var book: Node
var grains := []
var pricked := {}
var patches := {}
var reserve: Garden
var screen: Breakable
var ends := -1.0
var next_read := 0.0


func start() -> void:
	book = Bank.ensure(home)
	super()


func release_look() -> Dictionary:
	return {"chunks":[Etch.GOLD,Facet.RED,Facet.DARK],"sparks":[Facet.WHITE,Facet.RED],"light":Facet.RED,"n":13}


func eligible(f: Fighter,single := 0) -> bool:
	return is_instance_valid(f) and super(f,single) and Garden.opponent(self,f)


func _arrive(p: SolidPieces.Piece,hit: Dictionary) -> void:
	if p.caster==source and not p.has_meta(&"catcher_hold"):
		super(p,hit)


func _impact(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,k: float,frozen: bool) -> bool:
	if not eligible(f) or not is_instance_valid(p):
		return false
	var existing := []
	if spec.form!="imbue":
		for wound: VoxelPart in Cuts.wounds(f):
			existing.append({"cut":wound,"flow":wound.bleed+wound.artery})
	var cell := Plate.pick(f,p,at,float(cfg.plate_m)*f.S,false)
	if not super(f,p,at,d,k,frozen):
		return false
	if not stamps.is_empty() and stamps.back().p==p:
		var pending: Dictionary = stamps.back()
		pending.cell = cell
		if f is Creature:
			_prior_flow(f,existing)
		else:
			pending["earliest"] = pending.due
			pending["wounds"] = existing
			pending.due = age+0.21
			if not court.hits.landed.is_connected(_bed_receipt):
				court.hits.landed.connect(_bed_receipt)
	if spec.form in ["bolt","burst"]:
		var foot := ground(at)
		if foot.is_finite() and sees(at,foot+UP*0.18):
			_harden(foot,Tuning.f("alchemy.disc_m"))
	return true


func _prior_flow(f: Fighter,prior: Array) -> void:
	for old: Dictionary in prior:
		if is_instance_valid(old.cut) and old.cut.fighter==f:
			_mark(old.cut,false,old.flow)


func _bed_receipt(h: HitEvent,f: Fighter,p: VoxelPart,result: Dictionary) -> void:
	if retired or h.get_meta(&"transmute_owner",0)!=get_instance_id() or f is Creature:
		return
	for q: Dictionary in stamps.duplicate():
		if q.f!=f or q.p!=p or not q.has("earliest"):
			continue
		if not eligible(f) or result.is_empty() or result.get("blocked",false) or result.get("clot",false) or result.get("cocoon",false) or age>=float(q.due):
			stamps.erase(q)
		else:
			q.due = q.earliest
			q.erase("earliest")
			_prior_flow(f,q.wounds)
			q.erase("wounds")
		return


func dress(q: Dictionary) -> void:
	if q.has("earliest") or gem.claimed or not eligible(q.f) or (not q.cell.is_empty() and (not Plate.attached(q.cell) or not q.cell.ad.on[q.cell.ci])):
		return
	var at: Vector3 = q.p.to_global(q.lp)
	var current := Plate.pick(q.f,q.p,at,float(cfg.plate_m)*q.f.S,false)
	if current.is_empty()!=q.cell.is_empty() or (not current.is_empty() and not is_same(current.ad,q.cell.ad)):
		return
	gem.fit(self,q.f,q.p,at,true)


func _mark(p: VoxelPart,own: bool,limit := INF) -> void:
	if not is_instance_valid(p) or p.missing or p.severed or p.stone or p.freeze or p.bleed+p.artery<=0.0 or p.has_meta(STONE):
		return
	patches[p.get_instance_id()] = {"p":p,"f":p.fighter,"end":age+float(cfg.crust_s),"own":own,"rate":minf(limit,p.bleed+p.artery)}
	p.set_meta(STONE,self)
	note("crust" if own else "flush",p)


func imbue() -> void:
	super()
	for cut: VoxelPart in Cuts.wounds(source):
		_mark(cut,true)


func _release_cut(id: int) -> void:
	var q: Dictionary = patches[id]
	if is_instance_valid(q.p) and q.p.has_meta(STONE) and q.p.get_meta(STONE)==self:
		q.p.remove_meta(STONE)
	patches.erase(id)


func _valid(q: Dictionary) -> bool:
	if retired or not is_instance_valid(source) or not source.alive or age>=float(q.end) or not is_instance_valid(q.p) or not is_instance_valid(q.f) or q.p.fighter!=q.f or q.p.severed or q.p.missing or q.p.stone or q.p.freeze or q.p.bleed+q.p.artery<=0.0:
		return false
	return q.p.has_meta(STONE) and q.p.get_meta(STONE)==self and (q.f==source if q.own else eligible(q.f))


func stone_delta(p: VoxelPart,flow: float) -> float:
	var q: Dictionary = patches.get(p.get_instance_id(),{})
	if q.is_empty() or not _valid(q) or flow<=0.0:
		return 0.0
	for slot: StringName in [&"clot_cuff",&"blood_finger",&"chilblain_hold",&"ord_blood_bubble",&"ord_red_hedge",&"ord_wound_briar",&"ord_blood_thread",&"scented_cut",&"ord_blood_paint"]:
		if p.has_meta(slot):
			return 0.0
	var base := minf(flow,float(q.rate))
	if q.own:
		return -base
	var bleed_factor := (Tuning.f("blades.serrated_bleed_mult")-1.0)*Tuning.f("combo.payload_share")
	return clampf(base*bleed_factor*minf(1.0,spec.power),0.0,maxf(0.0,Tuning.f("blades.wound_bleed_cap")-flow))


func present(q: Dictionary) -> void:
	_harden(q.at,float(q.r) if spec.form=="nova" else Tuning.f("alchemy.disc_m"))


func _inside(a: Vector3,b: Vector3,r: float) -> bool:
	return absf(a.y-b.y)<0.49 and (a-b).slide(UP).length()<=r and sees(a+UP*0.13,b+UP*0.13)


func _harden(a: Vector3,r: float) -> void:
	if not is_instance_valid(book) or retired:
		return
	var chips := []
	for patch: Dictionary in book.pool_marks.duplicate():
		if not _inside(a,patch.at,r) or float(patch.v)<=0.0 or float(patch.end)<=book.age:
			continue
		chips.append(patch.at)
		book.pool_marks.erase(patch)
	for other: Node in book.get_children():
		if not other.has_method(&"_dab") or not "points" in other:
			continue
		for item: Dictionary in other.points.duplicate():
			if _inside(a,item.at,r):
				chips.append(item.at)
				other.points.erase(item)
				other.rebuild = true
	for other: Node in home._alive():
		if other==self or other.retired or not other.has_method(&"trails_here") or not "ink" in other:
			continue
		for key: Vector2i in other.ink.keys():
			var at: Vector3 = other.ink[key].at
			if _inside(a,at,r):
				chips.append(at)
				other.ink.erase(key)
	book.crystal_bed(a,r)
	note("bed",a)
	if chips.is_empty():
		return
	for at: Vector3 in chips:
		_scatter(at)
	if spec.form in ["wall","raise"] and not is_instance_valid(screen):
		_barrier(chips[0])
	note("grit",chips.size())
	cue("prism_split",a)


func _barrier(a: Vector3) -> void:
	var w := 1.72 if spec.form=="wall" else 0.41
	var h := 1.58 if spec.form=="wall" else 1.84
	var d := flat_aim()
	var centre := a+UP*h*0.5
	var slab := BoxShape3D.new()
	slab.size = Vector3(w,h,0.135)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = slab
	query.transform = Transform3D(Basis.looking_at(d,UP),centre)
	query.collision_mask = MASK|VoxelPart.LAYER_BODY
	if not get_world_3d().direct_space_state.intersect_shape(query,1).is_empty():
		return
	if reserve==null:
		reserve = Garden.new(self)
	if not reserve.reserve():
		return
	screen = Breakable.new()
	screen.kind = "ruby"
	screen.has_chunk_model = false
	screen.hp_max = 40.0
	screen.hp = screen.hp_max
	screen.collision_layer = VoxelPart.LAYER_WORLD
	screen.whole_shape = CollisionShape3D.new()
	screen.whole_shape.shape = slab
	screen.add_child(screen.whole_shape)
	court.add_child(screen)
	screen.global_transform = query.transform
	ends = age+float(cfg.span_s)
	gem.surface(self,centre-d*0.079,d,w*0.5,h*0.5)
	note("barrier",screen)


func _scatter(at: Vector3) -> void:
	for i in 5:
		if grains.size()>=int(cfg.grit_n) or not Debris.room():
			return
		var p := Breakable.Piece.new()
		p.mass = 0.067
		p.collision_layer = VoxelPart.LAYER_DEBRIS
		p.collision_mask = VoxelPart.LAYER_WORLD
		p.set_meta(&"kind","ruby")
		p.set_meta(&"litres",0.034)
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(0.084,0.099,0.076)
		shape.shape = box
		p.add_child(shape)
		court.add_child(p)
		p.global_position = at+UP*(0.09+0.02*i)
		p.linear_velocity = Vector3.RIGHT.rotated(UP,TAU*i/5.0)*(0.56+0.1*i)+UP*1.2
		p.angular_velocity = Vector3(2.2,-4.3,3.6)
		p.add_to_group(&"ammo")
		Debris.count(p)
		grains.append({"p":p,"end":age+float(cfg.grit_s)})


func _fall_on(f: Fighter) -> void:
	if f.state!="down" or not eligible(f) or pricked.has(f.get_instance_id()):
		return
	for item: Dictionary in grains:
		if not is_instance_valid(item.p) or item.p.is_queued_for_deletion() or item.p.linear_velocity.length()>0.7:
			continue
		var at: Vector3 = item.p.global_position
		var limb := brushes(f,at,float(cfg.prick_m))
		if not is_instance_valid(limb) or not sees(at+UP*0.067,limb.global_position):
			continue
		var h := blow(f,limb,at,UP,budget*0.12,"alchemy","cut")
		if h!=null:
			h.set_meta(&"bone_safe",true)
			h.set_meta(&"school_trial",true)
			eats(h,0.028)
			pricked[f.get_instance_id()] = true
			note("prick",f.get_instance_id())
		return


func _fold() -> void:
	if is_instance_valid(screen):
		screen.collision_layer = 0
		screen.queue_free()
	screen = null
	if reserve!=null:
		if is_instance_valid(reserve.cover) and not reserve.cover.done:
			reserve.clear()
		reserve.dispose()
		reserve = null
	if gem.mount.get("kind","")=="wall":
		gem.remove(self)


func _clear_grain(q: Dictionary) -> void:
	if is_instance_valid(q.p):
		q.p.queue_free()
	grains.erase(q)


func travel(_dt: float) -> void:
	if retired:
		return
	gem.update(self)
	if reserve!=null and (age>=ends or not is_instance_valid(screen) or screen.broken or not reserve.reserve()):
		_fold()
	for id: int in patches.keys():
		if not _valid(patches[id]):
			_release_cut(id)
	for q: Dictionary in grains.duplicate():
		if age>=float(q.end) or not is_instance_valid(q.p):
			_clear_grain(q)
	if not grains.is_empty() and age>=next_read:
		next_read = age+float(cfg.read_s)
		for f: Fighter in others():
			_fall_on(f)


func counter(at: Vector3,r: float) -> void:
	gem.undo(self,at,r)
	if is_instance_valid(screen) and screen.global_position.distance_to(at)<r+0.81:
		_fold()
	for id: int in patches.keys():
		var p: VoxelPart = patches[id].p
		if is_instance_valid(p) and p.global_position.distance_to(at)<r+0.23 and sees(at,p.global_position):
			_release_cut(id)
	for q: Dictionary in grains.duplicate():
		if is_instance_valid(q.p) and q.p.global_position.distance_to(at)<r:
			_clear_grain(q)


func clear_all() -> void:
	_fold()
	for id: int in patches.keys():
		_release_cut(id)
	for q: Dictionary in grains.duplicate():
		_clear_grain(q)
	gem.remove(self)
	gem.beams.clear()


func extra() -> bool:
	return not patches.is_empty() or not grains.is_empty() or reserve!=null or not gem.mount.is_empty() or not gem.beams.is_empty()


func ruby_site(ray: Node,a: Vector3,b: Vector3) -> Vector3:
	return gem.reach(self,ray,a,b)


func shade(at: Vector3,r: float) -> void:
	gem.dim(self,at,r)


func details(out: Array) -> void:
	if held>=0.0 and not jet.is_empty():
		var ray_head: Vector3 = jet.from
		var ray_tail: Vector3 = jet.to
		var steps := clampi(ceili(ray_head.distance_to(ray_tail)/0.066),1,264)
		var phase := 0.0 if quiet else age*3.40
		for bead: int in steps:
			var along := (bead+0.5)/steps
			var lit := fposmod(along*4.0-phase,1.0)<0.21
			var point := ray_head.lerp(ray_tail,along)
			out.append(VoxelShape.cube(point,0.08+(0.019 if lit else 0.0),Facet.WHITE if lit else Facet.RED,1.27 if lit else 0.89))
	gem.draw(self,out)
	for q: Dictionary in grains:
		if is_instance_valid(q.p):
			var tip: Vector3 = q.p.global_position
			var d: Vector3 = q.p.global_basis.y*0.08
			Etch.line(out,tip-d,tip+d,0.079,Facet.RED,1.12)
			out.append(VoxelShape.cube(tip+d,0.052,Facet.WHITE,0.94))
	for q: Dictionary in patches.values():
		if not _valid(q):
			continue
		var tip: Vector3 = q.p.global_position+q.p.global_basis.x*q.p.half_ext.x
		Etch.line(out,tip,tip+UP*0.15,0.074,Facet.DARK,0.97)
		out.append(VoxelShape.cube(tip,0.097,Facet.RED,1.16))
