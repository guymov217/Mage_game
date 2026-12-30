extends RefCounted
## A patch retains all other cell materials. A full transmutation owns
## one real fitting. Removal, reversal or replacement ends the lease.
const Forge := preload("res://scripts/duel/pairs/forge_contact.gd")
const HidePatch := preload("res://scripts/duel/pairs/hide_patch.gd")
const Tissue := preload("res://scripts/duel/pairs/edge_flow.gd")
const Garden := preload("res://scripts/duel/pairs/sight_garden.gd")
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const KEY := &"ord_plumb_seat"
const DARK := Color("3b4156")
const GREY := Color("68728a")
const GOLD := Color("ffdc79")
const SHINE := Color("a6b9c7")
const UP := Vector3.UP
var pending := {}
var worn := {}


func watch(c: Node,h: HitEvent,f: Fighter,p: VoxelPart,before: int) -> void:
	if h==null or h.caster_id!=c.source.slot:
		return
	var cell := Forge.pick(f,p,h.point,float(c.cfg.plate_m)*f.S,false)
	pending[h.get_instance_id()] = {"h":h,"f":f,"p":p,"cell":cell,"at":p.to_local(h.point),"before":before,"until":c.age+0.22,"ok":false}


func confirm(h: HitEvent,f: Fighter,p: VoxelPart,res: Dictionary) -> void:
	var id := h.get_instance_id()
	var q: Dictionary = pending.get(id,{})
	if q.is_empty():
		return
	if q.f!=f or q.p!=p or not is_instance_valid(p) or p.fighter!=f or res.is_empty() or res.get("clot",false) or res.get("stone",false) or res.get("cocoon",false) or (res.get("blocked",false) and not res.get("armor",false)):
		pending.erase(id)
		return
	q.ok = f is Creature or (res.get("armor",false) and not q.cell.is_empty()) or Tissue.tissue(res,p)
	if not q.ok:
		pending.erase(id)


func _lease(c: Node,f: Fighter,p: VoxelPart,at: Vector3,cell: Dictionary,whole: bool,own := false) -> bool:
	if not is_instance_valid(f) or not is_instance_valid(p) or p.fighter!=f or p.freeze or not HidePatch.clear(p) or f.has_meta(KEY) or p.stone or not f.alive or not is_instance_valid(c.source):
		return false
	if not own and (not c.eligible(f) or not c.mobile(f)):
		return false
	var id := f.get_instance_id()
	if worn.has(id) or (own and f!=c.source):
		return false
	var patch := {}
	var base := ""
	if not cell.is_empty():
		if not Forge.attached(cell) or cell.p!=p or cell.f!=f or cell.ad.mat=="lead" or cell.ad.has("transmute_locked"):
			return false
		if not cell.ad.on[cell.ci]:
			var other := Forge.pick(f,p,p.to_global(at),float(c.cfg.plate_m)*f.S,false)
			if other.is_empty() or not is_same(other.ad,cell.ad):
				return false
			cell = other
		if not Forge.take(c,cell,whole):
			return false
		var reach := maxf(0.051,Tuning.f("combo.alchemy.patch_m")*f.S*Tuning.f("combo.payload_share"))
		for i: int in cell.ad.on.size():
			if cell.ad.on[i] and (whole or cell.lp.distance_to(cell.ad.pts[i])<=reach):
				patch[i] = true
		base = str(cell.ad.mat)
		at = cell.lp
	var span := 0.0
	if not own:
		span = c.control(f,minf(float(c.cfg.drag_s),Tuning.f("rune.control_max_s")))
		if span<=0.0:
			Forge.release(c,cell)
			return false
	if not cell.is_empty():
		cell.ad["plumb_cells"] = patch
		if whole:
			cell.ad.mat = "lead"
		f._armor_dirty = true
		f.armor_changed()
		c.note("lead_plate",p)
	else:
		# On exposed flesh the bead itself sticks. Flesh never changes
		# material. This smaller ballast can also be lifted clear.
		c.note("lead_bead",p)
	var time := float(c.cfg.wear_s)*(1.0 if not cell.is_empty() or own else 0.71)
	var mass := minf(float(c.cfg.cap_kg),p.mass*0.16) if cell.is_empty() else 0.0
	p.mass += mass
	f.set_meta(KEY,c)
	worn[id] = {"f":f,"p":p,"at":at,"cell":cell,"patch":patch,"base":base,"own":own,"whole":whole,"mass":mass,
		"end":c.age+time,"drag":c.age+span,"born":c.age}
	c.cue("impact_floor",p.global_position)
	c.note("leaden",id)
	return true


func buckle(c: Node) -> bool:
	var f: Fighter = c.source
	if not is_instance_valid(f) or not f.alive or not is_instance_valid(f.torso):
		return false
	var p := f.torso
	var cell := Forge.pick(f,p,p.global_position,0.56*f.S,false)
	return _lease(c,f,p,Vector3.ZERO,cell,true,true)


func live(c: Node,q: Dictionary) -> bool:
	if q.is_empty() or c.retired or c.age>=float(q.end) or not is_instance_valid(q.f) or not is_instance_valid(q.p) or not is_instance_valid(c.source):
		return false
	var p: VoxelPart = q.p
	var f: Fighter = q.f
	if not f.alive or not c.source.alive or p.fighter!=f or not f.has_meta(KEY) or f.get_meta(KEY)!=c or p.missing or p.freeze or p.severed or p.stone:
		return false
	if not (f==c.source if q.own else (Garden.still_opposed(c.source,f) and c.home.can_hit(f))):
		return false
	if q.cell.is_empty():
		return true
	return Forge.live(c,q.cell) and q.cell.ad.mat==("lead" if q.whole else q.base) and q.cell.ad.has("plumb_cells") and is_same(q.patch,q.cell.ad.plumb_cells)


func drop(c: Node,id: int) -> void:
	var q: Dictionary = worn[id]
	worn.erase(id)
	if is_instance_valid(q.f) and q.f.has_meta(KEY) and q.f.get_meta(KEY)==c:
		q.f.remove_meta(KEY)
	if is_instance_valid(q.p) and q.p.fighter==q.f and float(q.mass)>0.0:
		q.p.mass = maxf(0.001,q.p.mass-float(q.mass))
	if not q.cell.is_empty() and q.cell.ad.get("forge_owner",0)==c.get_instance_id():
		if q.whole and q.cell.ad.mat=="lead":
			q.cell.ad.mat = q.base
		q.cell.ad.erase("plumb_cells")
		Forge.release(c,q.cell)
		if is_instance_valid(q.f):
			q.f._armor_dirty = true
			q.f.armor_changed()
	c.note("shed_lead",id)


func centre(q: Dictionary) -> Vector3:
	var p: VoxelPart = q.p
	if not q.cell.is_empty() and q.whole and not q.cell.ad.on[q.cell.ci]:
		var i: int = q.cell.ad.on.find(1)
		if i>=0:
			return p.to_global(q.cell.ad.pts[i])
	return p.to_global(q.at)


func step(c: Node,whole: bool) -> void:
	for id: int in pending.keys():
		var q: Dictionary = pending[id]
		var f: Fighter = q.f
		if c.retired or c.age>=float(q.until) or not is_instance_valid(q.p) or not is_instance_valid(f) or not c.eligible(f) or q.p.fighter!=f or q.h.caster_id!=c.source.slot:
			pending.erase(id)
			continue
		if f is Creature:
			if not (q.ok or (c.trial_id>0 and f.last_spell_id==c.trial_id)) or f.visual.cell_count()>=int(q.before):
				continue
		elif not q.ok:
			continue
		pending.erase(id)
		_lease(c,f,q.p,q.at,q.cell,whole)
	for id: int in worn.keys():
		var q: Dictionary = worn[id]
		if not live(c,q):
			drop(c,id)
			continue
		var f: Fighter = q.f
		if c.age<float(q.drag) and c.mobile(f) and f.slow_timer<0.035:
			f.slow(0.07,float(c.cfg.bare_pace if q.cell.is_empty() else c.cfg.plate_pace))


func undo(c: Node,at: Vector3,r: float,bare_only := false) -> void:
	for id: int in pending.keys():
		var q: Dictionary = pending[id]
		if is_instance_valid(q.p) and (not bare_only or q.cell.is_empty()) and q.p.global_position.distance_to(at)<r+0.28 and c.sees(at,q.p.global_position):
			pending.erase(id)
	for id: int in worn.keys():
		var q: Dictionary = worn[id]
		if live(c,q) and (not bare_only or q.cell.is_empty()):
			var p := centre(q)
			if at.distance_to(p)<r+0.28 and c.sees(at,p):
				drop(c,id)
				c.note("unmade",p)


func clear(c: Node) -> void:
	pending.clear()
	for id: int in worn.keys():
		drop(c,id)


func draw(c: Node,out: Array) -> void:
	for q: Dictionary in worn.values():
		if not live(c,q):
			continue
		var pos := centre(q)
		# The spent blow has to have survived the native landed checks.
		# No shower on a block, a dispelled lease or the caster's own buckle.
		var elapsed: float = c.age-float(q.born)
		var calm: bool = is_instance_valid(c.court.hud) and c.court.hud.reduce_motion
		if not q.own and q.cell.is_empty() and not calm and elapsed>=0.0 and elapsed<0.31:
			var fade := 1.0-elapsed/0.31
			if elapsed<0.096:
				out.append(VoxelShape.cube(pos,0.37*fade,Color("fff6c6"),1.52+fade))
			for ember_i in 15:
				var spin := 2.39996*ember_i
				var spoke := Vector3.RIGHT.rotated(UP,spin)
				var velocity := spoke*(1.41+0.37*(ember_i%5))+UP*(3.15-0.57*(ember_i%7))
				var star := pos+velocity*elapsed-UP*6.1*elapsed*elapsed
				var streak := star-(velocity-UP*12.2*elapsed)*minf(0.048,elapsed)
				Ink.line(out,streak,star,0.042+fade*0.039,GOLD,0.42+fade)
				out.append(VoxelShape.cube(star,0.064+0.063*fade,SHINE if ember_i%3 else GOLD,0.55+fade*1.45))
		if not q.cell.is_empty():
			var period := maxi(1,ceili(q.patch.size()/94.0))
			var at := 0
			for i: int in q.patch:
				at += 1
				if at%period==0 and q.cell.ad.on[i]:
					var spot: Vector3 = q.p.to_global(q.cell.ad.pts[i])
					out.append(VoxelShape.cube(spot,0.065*q.f.S,GREY if i%3 else DARK,0.14))
		out.append(VoxelShape.cube(pos,0.14,GREY,0.37))
		var bead := pos-UP*0.16
		Ink.line(out,pos,bead,0.055,GOLD,0.79)
		out.append(VoxelShape.cube(bead,0.122,DARK,0.18))
		out.append(VoxelShape.cube(bead+UP*0.064,0.063,SHINE,0.9))
