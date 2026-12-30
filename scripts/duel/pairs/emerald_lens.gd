extends "res://scripts/duel/pairs/force_order.gd"
## The physical contact remains the authority. A lens can change a
## single real push, never emit a second impact or spend a distant plate.
const Garden := preload("res://scripts/duel/pairs/sight_garden.gd")
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const Socket := preload("res://scripts/duel/pairs/emerald_socket.gd")
const Forge := preload("res://scripts/duel/pairs/forge_contact.gd")
const GREEN := Color("11ac6e")
const MINT := Color("9effb2")
const LENS := &"ord_lens"
const WAND := &"ord_lens_wand"
var response := {}
var lenses := {}
var waiting_lens := {}
var stars := []
var own := {}
var expiry := -1.0


func _allowed(f: Fighter) -> bool:
	return super(f) and Garden.opponent(self,f)


func release_look() -> Dictionary:
	return {"chunks":[GREEN,Art.WHITE],"light":MINT,"sparks":[MINT,Art.WHITE],"n":13}


func _contact(p: SolidPieces.Piece,hit: Dictionary,k: float) -> void:
	if p.caster==source and not p.has_meta(&"catcher_hold"):
		super(p,hit,k)


func _expand(q: Dictionary) -> void:
	if q.cell.is_empty():
		return
	var ad: Dictionary = q.cell.ad
	for i: int in ad.on.size():
		if ad.on[i] and q.lp.distance_to(ad.pts[i])<=float(q.r):
			q.indices[i] = true
	ad["emerald_cells"] = q.indices


func _touch(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,k: float) -> bool:
	if not _allowed(f) or not _live(p) or p.fighter!=f:
		return false
	var id := f.get_instance_id()
	if _touched.has(id) or waiting_lens.has(id):
		return false
	var pos := _comes_in(p,at,d.normalized()) if not f is Creature and not d.is_zero_approx() else at
	var cell := Forge.pick(f,p,pos,float(cfg.plate_m)*f.S,false)
	waiting_lens[id] = {"part":p,"cell":cell,"lp":p.to_local(pos)}
	if not super(f,p,at,d,k):
		waiting_lens.erase(id)
		return false
	note("pressure",id)
	if spec.form=="imbue":
		note("returned",id)
	return true


func deliver(f: Fighter,p: VoxelPart) -> void:
	if not _allowed(f) or not _live(p) or p.fighter!=f:
		return
	var id := f.get_instance_id()
	var pick: Dictionary = waiting_lens.get(id,{})
	if pick.is_empty() or pick.part!=p:
		return
	waiting_lens.erase(id)
	if p.has_meta(LENS) or p.has_meta(&"transmute_locked") or p.has_meta(&"ord_fools_gold"):
		return
	# Never replace a dislodged plate with bare skin or new equipment.
	var pos := p.to_global(pick.lp)
	var cell: Dictionary = pick.cell
	if cell.is_empty():
		if not Forge.pick(f,p,pos,float(cfg.plate_m)*f.S,false).is_empty():
			return
	elif not Forge.take(self,cell,false):
		return
	var lp: Vector3 = p.to_local(pos) if cell.is_empty() else cell.lp
	var normal := lp.normalized() if not lp.is_zero_approx() else -(p.global_basis.inverse()*flat_aim())
	var q := {"p":p,"f":f,"cell":cell,"lp":lp,"n":normal,"indices":{},"spent":false,
		"r":float(cfg.plate_m)*f.S*Tuning.f("combo.payload_share"),"grow":0.0,"end":age+Tuning.f("combo.emerald_lens.hold_s")}
	_expand(q)
	p.set_meta(LENS,self)
	lenses[id] = q
	note("lens",p)
	note("seat","plate" if not cell.is_empty() else "surface")
	cue("orb_seat",pos)


func _valid_lens(q: Dictionary) -> bool:
	if retired or q.is_empty() or not _live(q.p) or not is_instance_valid(q.f) or not q.f.alive or not q.p.has_meta(LENS) or q.p.get_meta(LENS)!=self or q.p.fighter!=q.f or not Garden.still_opposed(source,q.f):
		return false
	return q.cell.is_empty() or Forge.live(self,q.cell)


func sustain(f: Fighter,dt: float) -> void:
	var q: Dictionary = lenses.get(f.get_instance_id(),{})
	if not _valid_lens(q) or q.spent or ray.is_empty() or ray.hit.get("part")!=q.p:
		return
	var extra := minf(float(cfg.grow_m)-float(q.grow),dt*float(cfg.grow_m))
	if extra>0.0:
		q.grow += extra
		q.r += extra
		_expand(q)
		note("wide",q.r)


func clothe() -> void:
	var w := Socket.wand(source)
	if not is_instance_valid(w) or source.has_meta(WAND):
		return
	var saved := Socket.set_gem(self,w,false)
	if not saved.is_empty():
		own = {"w":w,"base":saved,"spent":false}
		expiry = age+Tuning.f("combo.emerald_lens.hold_s")
		source.set_meta(WAND,self)
		add_to_group(&"ord_lens_wands")
		note("lens_wand",w)


func _drop_wand() -> void:
	if is_instance_valid(source) and source.has_meta(WAND) and source.get_meta(WAND)==self:
		source.remove_meta(WAND)
	if is_in_group(&"ord_lens_wands"):
		remove_from_group(&"ord_lens_wands")
	if not own.is_empty():
		Socket.restore(self,own.w,own.base)
		own.clear()


func _on_patch(q: Dictionary,p: VoxelPart,at: Vector3) -> bool:
	if not _valid_lens(q) or q.p!=p or q.spent or age>=float(q.end):
		return false
	var lp := p.to_local(at)
	if lp.distance_to(q.lp)>float(q.r)+0.043:
		return false
	if not q.cell.is_empty():
		var near := Forge.pick(q.f,p,at,float(cfg.plate_m)*q.f.S,false)
		return not near.is_empty() and is_same(near.ad,q.cell.ad) and q.indices.has(near.ci)
	return true


func collect_focus(f: Fighter,p: VoxelPart,at: Vector3,slot: int,outgoing: bool) -> bool:
	if retired or not home.live() or not Garden.still_opposed(source,f) or not home.can_hit(f) or DuelDodge.passing(f):
		return false
	if outgoing:
		if source.slot!=slot or own.is_empty() or own.spent or age>=expiry or not is_instance_valid(own.w) or Socket.wand(source)!=own.w:
			return false
		own.spent = true
		note("wand_spent",p)
	else:
		var q: Dictionary = lenses.get(f.get_instance_id(),{})
		if not _on_patch(q,p,at):
			return false
		q.spent = true
		note("focused",p)
	stars.append({"a":at,"d":at.direction_to(f.torso.global_position),"born":age})
	cue("brand_clang",at)
	return true


func bump(f: Fighter,p: VoxelPart,at: Vector3) -> void:
	var q: Dictionary = lenses.get(f.get_instance_id(),{})
	if _on_patch(q,p,at):
		q.spent = true
		note("spent_on_bump",p)
		cue("orb_seat",at)


func _drop(id: int) -> void:
	var q: Dictionary = lenses[id]
	lenses.erase(id)
	if is_instance_valid(q.p) and q.p.has_meta(LENS) and q.p.get_meta(LENS)==self:
		q.p.remove_meta(LENS)
	if not q.cell.is_empty() and q.cell.ad.get("forge_owner",0)==get_instance_id():
		q.cell.ad.erase("emerald_cells")
		Forge.release(self,q.cell)


func answer(h: HitEvent,p: VoxelPart) -> void:
	response = coat_hit(h,p.global_position)
	coat = 0.0


func _reply() -> void:
	if coat>0.0 and is_instance_valid(source.grabbed_by):
		var grabbing_body: Node = source.grabbed_by.f if source.grabbed_by is Wizard else source.grabbed_by
		response = coat_grab(grabbing_body,source.torso.global_position)
		coat = 0.0
		note("shed")
	if response.is_empty():
		return
	for f: Fighter in others():
		if not _allowed(f) or not coat_from(f,response):
			continue
		var p := brushes(f,response.at,float(cfg.coat_m))
		if _live(p) and sees(response.at,p.global_position):
			_touch(f,p,p.global_position,p.global_position-response.at,0.88)
		break
	response.clear()


func advance(_dt: float) -> void:
	if not home.live():
		retire()
		return
	_reply()
	for id: int in lenses.keys():
		var q: Dictionary = lenses[id]
		if not _valid_lens(q):
			_drop(id)
		elif age>=float(q.end):
			q.spent = true
	if not own.is_empty() and (not is_instance_valid(own.w) or Socket.wand(source)!=own.w):
		_drop_wand()
	stars = stars.filter(func(q):return age-float(q.born)<float(cfg.flare_s))


func unmake(at: Vector3,r: float) -> void:
	for id: int in lenses.keys():
		var q: Dictionary = lenses[id]
		if _valid_lens(q) and q.p.to_global(q.lp).distance_to(at)<=r+float(q.r):
			_drop(id)
			note("undone",id)
	if not own.is_empty() and is_instance_valid(own.w) and own.w.global_position.distance_to(at)<=r+0.63:
		_drop_wand()
		note("undone",source.get_instance_id())


func cancel_at(at: Vector3,r: float,_school: String) -> void:
	if coat>0.0 and source.torso.global_position.distance_to(at)<=r+0.47:
		coat = 0.0
		response.clear()
		_drop_wand()


func clear_objects() -> void:
	waiting_lens.clear()
	for id: int in lenses.keys():
		_drop(id)
	_drop_wand()
	response.clear()
	stars.clear()


func active() -> bool:
	return not lenses.is_empty() or not stars.is_empty() or not own.is_empty() or not response.is_empty()


func _glass(out: Array,a: Vector3,n: Vector3,r: float,hot: bool,t: float) -> void:
	var side := n.cross(UP).normalized()
	if side.is_zero_approx():
		side = Vector3.RIGHT
	for i in 10:
		var from := side.rotated(n,TAU*i/10.0)*r
		var to := side.rotated(n,TAU*(i+1)/10.0)*r
		Ink.line(out,a+from,a+to,0.055,GREEN,0.8)
		Ink.line(out,a+from,a+n*0.087,0.049,MINT if i%3==0 else GREEN,0.77)
	if hot:
		var tip := a+n*0.11
		Ink.line(out,tip-side*0.068,tip+side*0.068,0.08,Art.WHITE,1.27+0.25*cos(4.9*t))


func picture(out: Array,t: float) -> void:
	for q: Dictionary in lenses.values():
		if _valid_lens(q):
			var n: Vector3 = (q.p.global_basis*q.n).normalized()
			_glass(out,q.p.to_global(q.lp)+n*0.044,n,float(q.r),not q.spent,t)
	for q: Dictionary in sites:
		_glass(out,q.at+UP*1.21,-flat_aim(),0.261,true,t)
	for q: Dictionary in stars:
		var u := (age-float(q.born))/float(cfg.flare_s)
		var axis: Vector3 = flat_aim() if q.d.is_zero_approx() else q.d
		var side := axis.cross(UP).normalized()
		for i in 7:
			var b: Vector3 = q.a+side.rotated(axis,TAU*i/7.0)*0.37*(1.0-u)
			Ink.line(out,b,q.a+axis*(0.45+u),0.061,Art.WHITE if i%2 else MINT,1.1-u)
