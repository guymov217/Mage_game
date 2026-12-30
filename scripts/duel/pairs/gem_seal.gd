extends "res://scripts/duel/pairs/transmute_cast.gd"
## A whole-piece lease follows object identity, never an inventory
## slot. A floor screen also has to survive each physical collision.
const Socket := preload("res://scripts/duel/pairs/emerald_socket.gd")
const Garden := preload("res://scripts/duel/pairs/sight_garden.gd")
const LOCK := &"transmute_locked"
const GREEN := Color("0c9763")
const FACET := Color("83ffb3")
var gems := {}
var blocks := {}
var _cover_flight: SolidPieces.Piece
var wand_lease := {}
var screen: SolidPieces
var helpers := {}


func _expiry() -> float:
	var span := Tuning.f("combo.alch_arcane.seal_s")
	return INF if span<=0.0 else age+span


func eligible(f: Fighter,single := 0) -> bool:
	return super(f,single) and Garden.opponent(self,f)


func _arrive(p: SolidPieces.Piece,hit: Dictionary) -> void:
	if p.caster==source and not p.has_meta(&"catcher_hold"):
		_cover_flight = p
		super(p,hit)
		_cover_flight = null


func _bind(f: Fighter,p: VoxelPart,at: Vector3,cell: Dictionary) -> void:
	if retired or not is_instance_valid(f) or not f.alive or not is_instance_valid(p) or p.fighter!=f or p.missing or p.severed or p.has_meta(LOCK) or p.has_meta(&"ord_lens"):
		return
	if not friend(f) and not Garden.opponent(self,f):
		return
	for key: StringName in [&"ord_fools_gold",&"ord_charcoal",&"kiln_skin",&"ord_glass_plate",&"ord_steel_stitch",&"ord_calcified"]:
		if p.has_meta(key):
			return
	var base := ""
	if not cell.is_empty():
		if not Plate.take(self,cell,true):
			return
		base = str(cell.ad.mat)
		cell.ad["transmute_locked"] = get_instance_id()
		cell.ad.mat = "emerald"
		f.armor_changed()
	elif not f is Creature and not Plate.pick(f,p,at,float(cfg.plate_m)*f.S,false).is_empty():
		return
	var id := p.get_instance_id()
	p.set_meta(LOCK,self)
	var lp: Vector3 = p.to_local(at) if cell.is_empty() else cell.lp
	gems[id] = {"f":f,"p":p,"cell":cell,"base":base,"lp":lp,"end":_expiry(),"born":age}
	note("sealed",p)
	note("whole",not cell.is_empty())
	cue("orb_seat",at)


func _assist(f: Fighter,p: VoxelPart,at: Vector3) -> void:
	if not is_instance_valid(f) or not friend(f) or f is Creature or not f.alive or DuelDodge.passing(f) or helpers.has(f.get_instance_id()):
		return
	helpers[f.get_instance_id()] = true
	_bind(f,p,at,Plate.pick(f,p,at,float(cfg.plate_m)*f.S,false))


func _impact(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,k: float,frozen: bool) -> bool:
	if not is_instance_valid(f) or not is_instance_valid(p) or p.fighter!=f or not f.alive or not home.can_hit(f):
		return false
	if friend(f):
		_assist(f,p,at)
		return false
	var cell := Plate.pick(f,p,at,float(cfg.plate_m)*f.S,false)
	if not super(f,p,at,d,k,frozen):
		return false
	if not stamps.is_empty() and stamps.back().p==p:
		var pending: Dictionary = stamps.back()
		pending.cell = cell
		if not f is Creature:
			if not court.hits.landed.is_connected(_gem_receipt):
				court.hits.landed.connect(_gem_receipt)
			pending["original_due"] = pending.due
			pending.due = age+0.21
	return true


func _gem_receipt(h: HitEvent,f: Fighter,p: VoxelPart,result: Dictionary) -> void:
	if retired or h.get_meta(&"transmute_owner",0)!=get_instance_id() or f is Creature:
		return
	for q: Dictionary in stamps.duplicate():
		if q.f!=f or q.p!=p or not q.has("original_due"):
			continue
		if result.is_empty() or result.get("blocked",false) or result.get("clot",false) or result.get("cocoon",false) or age>=float(q.due):
			stamps.erase(q)
		else:
			q.due = q.original_due
			q.erase("original_due")
		return


func dress(q: Dictionary) -> void:
	if q.has("original_due") or not home.can_hit(q.f):
		return
	if not q.cell.is_empty() and not Plate.attached(q.cell):
		return
	if Garden.still_opposed(source,q.f):
		_bind(q.f,q.p,q.p.to_global(q.lp),q.cell)


func _live_gem(q: Dictionary) -> bool:
	return not retired and age<float(q.end) and is_instance_valid(q.p) and not q.p.severed and not q.p.missing and is_instance_valid(q.f) and q.f.alive and q.p.fighter==q.f and q.p.has_meta(LOCK) and q.p.get_meta(LOCK)==self and (q.cell.is_empty() or Plate.live(self,q.cell))


func _remove_gem(id: int) -> void:
	var q: Dictionary = gems[id]
	gems.erase(id)
	if is_instance_valid(q.p) and q.p.has_meta(LOCK) and q.p.get_meta(LOCK)==self:
		q.p.remove_meta(LOCK)
	if not q.cell.is_empty() and q.cell.ad.get("transmute_locked",0)==get_instance_id():
		q.cell.ad.erase("transmute_locked")
		if q.cell.ad.mat=="emerald":
			q.cell.ad.mat = q.base
		Plate.release(self,q.cell)
		if is_instance_valid(q.f):
			q.f.armor_changed()


func turn_edge(p: VoxelPart,near: Array,kind: String,j: float) -> bool:
	var id := p.get_instance_id()
	if not gems.has(id):
		return false
	var q: Dictionary = gems[id]
	if not _live_gem(q):
		_remove_gem(id)
		return false
	if not q.cell.is_empty() and (near.is_empty() or not is_same(near[0][0],q.cell.ad)):
		return false
	if kind=="blunt" and j>=float(cfg.split_j):
		_remove_gem(id)
		note("cracked",p)
		cue("splinter_burst",p.global_position)
		return false
	if kind=="edge" and j<=float(cfg.stop_j):
		note("glanced",p)
		cue("brand_clang",p.global_position)
		return true
	return false


func _sweep(q: Dictionary) -> void:
	if q.has("gem_hp") and float(q.gem_hp)<=0.0:
		return
	super(q)


func _lane(dt: float) -> void:
	super(dt)
	if jet.is_empty():
		return
	for f: Fighter in others():
		if not friend(f) or not is_instance_valid(f.torso):
			continue
		var a := f.torso.global_position
		if a.distance_to(Geometry3D.get_closest_point_to_segment(a,jet.from,jet.to))<=float(cfg.beam_width) and sees(jet.from,a):
			_assist(f,f.torso,a)


func nova() -> void:
	super()
	var pieces := [source.torso,source.head]
	for s: String in ["R","L"]:
		if source.arm.has(s):
			pieces.append(source.arm[s].fore)
	var n := 0
	for f: Fighter in others():
		if not eligible(f) or not is_instance_valid(f.torso) or not sees(source.torso.global_position,f.torso.global_position):
			continue
		if n>=pieces.size():
			break
		var p: VoxelPart = pieces[n]
		n += 1
		if is_instance_valid(p):
			_bind(source,p,p.global_position,Plate.pick(source,p,p.global_position,0.59*source.S,false))


func imbue() -> void:
	super()
	var w := Socket.wand(source)
	if not is_instance_valid(w) or w.has_meta(LOCK):
		return
	var saved := Socket.set_gem(self,w,true)
	if not saved.is_empty():
		w.set_meta(LOCK,self)
		wand_lease = {"w":w,"base":saved,"end":_expiry()}
		note("wand_lock",w)


func _drop_wand() -> void:
	if wand_lease.is_empty():
		return
	var w: Weapon = wand_lease.w
	if is_instance_valid(w) and w.has_meta(LOCK) and w.get_meta(LOCK)==self:
		w.remove_meta(LOCK)
	Socket.restore(self,w,wand_lease.base)
	wand_lease.clear()


func obstacle(b: Breakable,at: Vector3,_n: Vector3,_d: Vector3) -> void:
	if retired or not is_instance_valid(b) or b.broken or b.has_meta(LOCK) or b.has_meta(&"ord_empty_case"):
		return
	# The real bead's first collision is still owed to the masonry.
	# Finish only its own cast/block entry before applying the seal.
	if _cover_flight!=null:
		var p := _cover_flight
		if p.cast!=cast_id or p.caster!=source or p.ward_hit or p.get_meta(&"alchemy_bead",0)!=get_instance_id() or p.get_meta(&"unique_pair",null)!=self:
			return
		var receipt: Dictionary = court.solid._brk.get("%d|%d" % [cast_id,b.get_instance_id()],{})
		if not receipt.is_empty():
			if receipt.b==b and receipt.cast==cast_id and not receipt.has("after_gem"):
				receipt["after_gem"] = _seat_cover.bind(at,cast_id,source.get_instance_id())
			return
	_seat_cover(b,at,cast_id,source.get_instance_id())


func _seat_cover(b: Breakable,at: Vector3,serial: int,owner_id: int) -> void:
	if retired or cast_id!=serial or not is_instance_valid(source) or source.get_instance_id()!=owner_id or not source.alive or not home.live():
		return
	if not is_instance_valid(b) or b.broken or b.is_queued_for_deletion() or b.has_meta(LOCK) or b.has_meta(&"ord_empty_case"):
		return
	b.set_meta(LOCK,self)
	blocks[b.get_instance_id()] = {"b":b,"at":at,"end":_expiry()}
	note("cover",b)
	cue("orb_seat",at)


func pave(_piece: SolidPieces.Piece,hit: Dictionary) -> bool:
	return is_instance_valid(SolidPieces.breakable_of(hit.get("collider")))


func _free_block(id: int) -> void:
	var q: Dictionary = blocks[id]
	blocks.erase(id)
	if is_instance_valid(q.b) and q.b.has_meta(LOCK) and q.b.get_meta(LOCK)==self:
		q.b.remove_meta(LOCK)


func defend_prop(b: Breakable,j: float) -> bool:
	if retired or not blocks.has(b.get_instance_id()):
		return false
	if j>=float(cfg.split_j):
		_free_block(b.get_instance_id())
		note("cracked",b)
		return false
	return j<=float(cfg.stop_j)


func present(q: Dictionary) -> void:
	if spec.form not in ["wall","raise","bolt"]:
		return
	q["gem_hp"] = float(cfg.wall_hp)
	if not is_instance_valid(screen) and is_instance_valid(court.solid):
		screen = court.solid
		screen.blade_walls.append(self)


func _box(q: Dictionary) -> AABB:
	var half := Vector3(0.51,0.98,0.51) if spec.form=="wall" else Vector3(0.49,1.33,0.49)
	if spec.form=="bolt":
		half = Vector3(float(q.r)*0.72,0.064,float(q.r)*0.72)
	return AABB(q.at-Vector3(half.x,0,half.z),half*2.0)


func cross_piece(p: SolidPieces.Piece,motion: Vector3) -> Dictionary:
	if retired or motion.is_zero_approx() or p.state!=SolidPieces.FLY or p.ward_hit or not is_instance_valid(p.caster) or p.caster==source or friend(p.caster):
		return {}
	var best := {}
	for q: Dictionary in fields:
		if not q.has("gem_hp") or float(q.gem_hp)<=0.0:
			continue
		var box := _box(q).grow(p.radius)
		if box.has_point(p.pos):
			continue
		var a: Variant = box.intersects_segment(p.pos,p.pos+motion)
		if a==null or not sees(p.pos,a):
			continue
		var u := p.pos.distance_to(a)/motion.length()
		if u<float(best.get("fraction",INF)):
			best = {"curtain":self,"at":a,"fraction":u,"panel":q}
	return best


func intercept(p: SolidPieces.Piece,cut: Dictionary) -> bool:
	if retired or not is_instance_valid(screen) or p.state!=SolidPieces.FLY or not fields.has(cut.panel) or float(cut.panel.gem_hp)<=0.0:
		return false
	if p.school=="space":
		cut.panel.gem_hp = 0.0
		return false
	if p.school!="alchemy":
		cut.panel.gem_hp -= maxf(0.49,p.mass_kg*p.vel.length())
	screen.cut_at_curtain(p,cut.at,-p.vel.normalized())
	note("defended",cut.at)
	return true


func unmake(at: Vector3,r: float) -> void:
	if not retired:
		Bead.deflect(self,at,r)


func felt(school: String,at: Vector3,r: float,_j: float,_from: Vector3) -> void:
	if retired or school!="space":
		return
	for id: int in gems.keys():
		var q: Dictionary = gems[id]
		if _live_gem(q) and q.p.to_global(q.lp).distance_to(at)<=r+0.37:
			_remove_gem(id)
			note("unbound",id)
	for id: int in blocks.keys():
		if blocks[id].at.distance_to(at)<=r+0.47:
			_free_block(id)
	if not wand_lease.is_empty() and is_instance_valid(wand_lease.w) and wand_lease.w.global_position.distance_to(at)<=r+0.64:
		_drop_wand()
	for q: Dictionary in fields:
		if q.has("gem_hp") and _box(q).grow(r).has_point(at):
			q.gem_hp = 0.0


func travel(dt: float) -> void:
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and p.caster==source and not p.ward_hit and sees(p.pos,p.pos+p.vel*dt*2.5):
			var hit := meet_friend(p)
			if not hit.is_empty():
				_arrive(p,hit)
	for id: int in gems.keys():
		if not _live_gem(gems[id]):
			_remove_gem(id)
	for id: int in blocks.keys():
		var q: Dictionary = blocks[id]
		if not is_instance_valid(q.b) or q.b.broken or age>=float(q.end):
			_free_block(id)
	if not wand_lease.is_empty() and (age>=float(wand_lease.end) or not is_instance_valid(wand_lease.w) or Socket.wand(source)!=wand_lease.w):
		_drop_wand()
	if fields.is_empty() and is_instance_valid(screen):
		screen.blade_walls.erase(self)
		screen = null
	if marks.is_empty() and fields.is_empty() and thrown.is_empty() and trap.is_empty() and held<0.0 and coat<=0.0:
		lasting = false


func extra() -> bool:
	return not gems.is_empty() or not blocks.is_empty() or not wand_lease.is_empty()


func clear_all() -> void:
	for id: int in gems.keys():
		_remove_gem(id)
	for id: int in blocks.keys():
		_free_block(id)
	_drop_wand()
	if is_instance_valid(screen):
		screen.blade_walls.erase(self)
		screen = null


func _exit_tree() -> void:
	clear_all()
	super()


func _facet(out: Array,a: Vector3,r: float,k: float) -> void:
	for i in 8:
		var b := Vector3.RIGHT.rotated(UP,TAU*i/8.0)*r
		Etch.line(out,a+b,a+UP*r,0.061,GREEN,0.77)
		Etch.line(out,a+b,a-UP*r,0.063,FACET if i%3==0 else GREEN,0.68)
		Etch.line(out,a+b,a+b.rotated(UP,TAU/8.0),0.079,Etch.WHITE,0.31+k)


func details(out: Array) -> void:
	for q: Dictionary in gems.values():
		if not _live_gem(q):
			continue
		var a: Vector3 = q.p.to_global(q.lp)
		_facet(out,a,0.191,clampf(1.0-(age-float(q.born))*2,0.0,1.0))
		if not q.cell.is_empty():
			var ad: Dictionary = q.cell.ad
			var jump := maxi(1,ceili(ad.on.size()/91.0))
			for i in range(0,ad.on.size(),jump):
				if ad.on[i]:
					var lp: Vector3 = ad.pts[i]
					out.append(VoxelShape.cube(q.p.to_global(lp+lp.normalized()*0.021),0.065,GREEN if i%3 else FACET,0.45))
	for q: Dictionary in blocks.values():
		_facet(out,q.at,0.36,0.47)
	for q: Dictionary in fields:
		if not q.has("gem_hp") or float(q.gem_hp)<=0.0:
			continue
		var box := _box(q)
		for i in 8:
			for bit: int in [1,2,4]:
				if i&bit:
					continue
				Etch.line(out,box.get_endpoint(i),box.get_endpoint(i|bit),0.081,GREEN,0.83)
		_facet(out,box.get_center(),0.287,0.63)
