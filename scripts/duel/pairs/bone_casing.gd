extends RefCounted
## One original plate, cloth panel or patch of hide. A later blunt blow
## can shatter these specific cells. Reversal never repairs damage.
const Forge := preload("res://scripts/duel/pairs/forge_contact.gd")
const Wall := preload("res://scripts/duel/pairs/cut_panel.gd")
const Hands := preload("res://scripts/duel/pairs/bone_hands.gd")
const Rib := preload("res://scripts/duel/pairs/rib_walker_art.gd")
const Wands := preload("res://scripts/duel/pairs/wand_fastener.gd")
const BIND := &"ord_calcified"
const ROD := &"calcified_rod"
const UP := Vector3.UP
const GREEN := Color("81f8ab")
const MARROW := Color("bf764c")
var cast: Node
var coats := []
var panels := []
var rods := []
var bits := []


func bind(c: Node) -> void:
	cast = c
	c.court.hits.landed.connect(_land)


func active() -> bool:
	return not coats.is_empty() or not panels.is_empty() or not rods.is_empty() or not bits.is_empty()


func wand(f: Fighter,at: Vector3,grabbed := false) -> bool:
	var wizard := Wands.wizard_of(cast,f)
	if not is_instance_valid(wizard):
		return false
	var w := wizard.held_wand()
	if not is_instance_valid(w) or w.is_stub() or w.has_meta(ROD) or w.has_meta(&"ord_scavenged"):
		return false
	var a := w.global_position
	var b := w.tip_world()
	var s := a if a.is_equal_approx(b) else Geometry3D.get_closest_point_to_segment(at,a,b)
	if not cast.sees(at,s) or (not grabbed and s.distance_to(at)>float(cast.cfg.rod_m)):
		return false
	var q := {"f":f,"w":w,"wiz":wizard,"side":wizard.wand_side(),"until":cast.age+float(cast.cfg.wear_s)}
	w.set_meta(ROD,{"owner":cast.get_instance_id(),"power":float(cast.cfg.rod_k)})
	rods.append(q)
	cast.note("ivory_wand",w)
	cast.cue("bone_click",s)
	return true


func _free_rod(q: Dictionary) -> void:
	rods.erase(q)
	if is_instance_valid(q.w) and q.w.get_meta(ROD,{}).get("owner",0)==cast.get_instance_id():
		q.w.remove_meta(ROD)


func _live(q: Dictionary) -> bool:
	if not is_instance_valid(q.f) or not q.f.alive or not is_instance_valid(q.p) or q.p.missing or q.p.severed or q.p.fighter!=q.f:
		return false
	if q.p.get_meta(BIND,0)!=cast.get_instance_id():
		return false
	if not q.gear.is_empty():
		# The follow-up can knock out the central cell before its
		# contact callback. Test the real plate and surviving patch.
		if not Forge.attached(q.gear) or q.gear.ad.get("forge_owner",0)!=cast.get_instance_id():
			return false
		for i: int in q.cells:
			if q.gear.ad.on[i]:
				return true
		return false
	return q.robe==null or (q.robe.live() and ClothLayer.surface(q.p,false)==q.robe)


func dress(f: Fighter,p: VoxelPart,at: Vector3,whole: bool,receipt: Dictionary) -> bool:
	if cast.retired or not is_instance_valid(p) or p.fighter!=f or p.missing or p.severed or not f.alive:
		return false
	for tag: StringName in [BIND,&"kiln_skin",&"ord_glass_plate",&"ord_charcoal",&"ord_steel_stitch"]:
		if p.has_meta(tag):
			return false
	if not whole and wand(f,at):
		return true
	var lp := p.to_local(at).clamp(-p.half_ext,p.half_ext)
	var reach := float(cast.cfg.plate_m)*Tuning.f("combo.payload_share")*f.S
	var cells := {}
	var skin := PackedInt32Array()
	var robe: ClothSurface
	var gear := receipt
	var delta := 0.0
	if not gear.is_empty():
		if gear.p!=p or not Forge.take(cast,gear,whole):
			return false
		lp = gear.lp
		for i: int in gear.ad.on.size():
			if gear.ad.on[i] and (whole or lp.distance_to(gear.ad.pts[i])<=reach):
				cells[i] = true
		gear.ad["ossified_cells"] = cells
		var difference := float(Data.material("bone").mass)-float(Data.material(gear.ad.mat).get("mass",0.02))
		delta = clampf(difference*cells.size(),-p.mass*0.14,p.mass*0.18)
	elif not f is Creature:
		robe = ClothLayer.surface(p)
		if robe!=null and robe.live():
			for i: int in robe.n:
				if not robe.opened(i) and robe.is_cloth(i) and robe.over_live(i) and (whole or lp.distance_to(robe.lay.pos[i])<=reach):
					skin.append(i)
			if skin.is_empty():
				robe = null
		else:
			robe = null
	if gear.is_empty():
		delta = minf(p.mass*0.095,float(Data.material("bone").mass)*(5 if whole else 2))
	if p.freeze or (f is Creature and f.boss):
		delta = 0.0
	p.mass += delta
	p.set_meta(BIND,cast.get_instance_id())
	coats.append({"f":f,"p":p,"lp":lp,"gear":gear,"robe":robe,"cloth":skin,"cells":cells,"delta":delta,"r":reach,
		"whole":whole,"until":cast.age+float(cast.cfg.wear_s),"born":cast.age})
	cast.note("ossified",p)
	cast.note("whole" if whole else "patch",f.get_instance_id())
	cast.cue("bone_click",p.to_global(lp))
	return true


func _remove(q: Dictionary,destroy := false,dust := false) -> void:
	var live := _live(q)
	coats.erase(q)
	var here := Vector3.INF
	if is_instance_valid(q.p) and q.p.get_meta(BIND,0)==cast.get_instance_id():
		q.p.remove_meta(BIND)
		q.p.mass = maxf(0.001,float(q.p.mass)-float(q.delta))
		if q.p.is_inside_tree():
			here = q.p.to_global(q.lp)
	if not q.gear.is_empty():
		var ad: Dictionary = q.gear.ad
		if ad.get("forge_owner",0)==cast.get_instance_id():
			ad.erase("ossified_cells")
			if destroy and live:
				for i: int in q.cells:
					if ad.on[i]:
						q.f._knock_plate(q.p,ad,i,Vector3.DOWN,1.0,false)
				q.f.armor_changed()
			Forge.release(cast,q.gear)
	elif destroy and live and q.robe!=null:
		q.robe.open_all(q.cloth)
	if live and destroy and here.is_finite():
		crack(here,dust)
		cast.note("dusted" if dust else "shattered",q.p)


func crack(at: Vector3,dust: bool) -> void:
	cast.cue("bone_crack",at)
	cast.splash(at,UP,11,1.91,0.043,[Hands.IVORY,Hands.BONE,GREEN])
	if dust or Hands.buried(cast,at):
		return
	# One real chunk for either caster. The little flecks never count.
	var cubes := []
	Rib.bone(cubes,UP*0.063,-UP*0.063,0.058)
	var piece: SolidPieces.Piece = cast.court.solid.spawn({"cls":"bone","mat":"bone_chunk","school":"necromancy","kind":"blunt",
		"form":"bolt","cast":cast.cast_id,"size_m":0.16,"mass_kg":0.094,"pos":at,"vel":UP*0.47,"can_sever":false,"cubes":cubes,"clash":false})
	if piece!=null:
		piece.state = SolidPieces.LOOSE
		piece.hits = piece.bounces+1
		piece.set_meta(&"calcified_stock",cast.get_instance_id())
		cast.note("stock",piece)


func _land(h: HitEvent,f: Fighter,p: VoxelPart,_outcome: Dictionary) -> void:
	if cast.retired or h.kind!="blunt" or h.momentum()<float(cast.cfg.crack_J):
		return
	if h.get_meta(&"transmute_owner",0)==cast.get_instance_id() or h.get_meta(&"chalk_owner",0)==cast.get_instance_id():
		return
	for q: Dictionary in coats.duplicate():
		if _live(q) and q.f==f and q.p==p and (q.whole or q.p.to_local(h.point).distance_to(q.lp)<=float(q.r)+0.056):
			_remove(q,true)


func panel(b: Breakable,at: Vector3,dir: Vector3,whole: bool) -> void:
	if not panels.is_empty() or not is_instance_valid(b) or b.carrying or b.family=="tile" or b.get_meta("tag","")=="floor":
		return
	var r := Tuning.f("alchemy.disc_m")*(1.0 if whole else Tuning.f("combo.payload_share"))
	var cells := Wall.take(cast,Wall.cut(b,at,dir,r,7 if whole else 3,false))
	if not cells.is_empty():
		panels.append({"at":at,"d":dir,"cells":cells,"until":cast.age+float(cast.cfg.wear_s)})
		cast.note("lattice",cells.size())


func _unmask(q: Dictionary,action: String) -> void:
	panels.erase(q)
	if action in ["life","blunt"] and Wall.remove(cast,q.cells)>0:
		crack(q.at,action=="life")
		cast.note("breach",q.at)
	Wall.release(cast,q.cells)


func convert(p: SolidPieces.Piece,catching: bool) -> void:
	if p.energy or p.cls=="bone" or p.has_meta(&"water_globe") or p.has_meta(&"ord_scavenged") or p.has_meta(BIND):
		return
	if catching:
		if p.state!=SolidPieces.FLY or p.caster==cast.source or p.ward_hit or p.cast==cast.cast_id:
			return
	elif p.state not in [SolidPieces.REST,SolidPieces.LOOSE]:
		return
	var q := {"p":p,"cls":p.cls,"mat":p.mat,"kg":p.mass_kg,"heat":p.heat,"wet":p.wet,"charge":p.charge,"cubes":p.cubes,"half":p.half,"draw_s":p.draw_s,
		"until":cast.age+float(cast.cfg.wear_s)}
	if catching:
		p.state = SolidPieces.LOOSE
		p.hits = p.bounces+1
		p.vel = p.vel.limit_length(0.91)
		p.on_contact = Callable()
		p.draw_fly = true
		cast.note("caught",p.id)
	p.cls = "bone"
	p.mat = "bone_chunk"
	p.mass_kg = clampf(p.mass_kg*0.46,0.021,1.21)
	p.heat = 0.0
	p.wet = 0.0
	p.charge = 0.0
	p.cubes = []
	Rib.bone(p.cubes,UP*p.size_m*0.39,-UP*p.size_m*0.39,clampf(p.size_m*0.39,0.037,0.113))
	SolidPieces.fit(p)
	p.set_meta(BIND,cast.get_instance_id())
	bits.append(q)
	cast.note("converted",p.id)


func _restore(q: Dictionary,dust: bool) -> void:
	bits.erase(q)
	var p: SolidPieces.Piece = q.p
	if p.get_meta(BIND,0)!=cast.get_instance_id():
		return
	p.remove_meta(BIND)
	if p.state==SolidPieces.GONE or p.cls!="bone":
		return
	if dust:
		p.state = SolidPieces.GONE
		return
	p.cls = q.cls
	p.mat = q.mat
	p.mass_kg = q.kg
	p.heat = q.heat
	p.wet = q.wet
	p.charge = q.charge
	p.cubes = q.cubes
	# SolidPieces.fit rebuilds a box from the mesh. It cannot infer
	# a deliberately spherical piece or a hand-set box from its cubes.
	if is_equal_approx(p.draw_s,float(q.draw_s)):
		p.half = q.half
	else:
		SolidPieces.fit(p)


func touch(at: Vector3,r: float,action: String) -> void:
	if action!="blunt":
		for q: Dictionary in coats.duplicate():
			if not _live(q):
				continue
			var p: VoxelPart = q.p
			var point := p.to_global(p.to_local(at).clamp(-p.half_ext,p.half_ext)) if q.whole else p.to_global(q.lp)
			if point.distance_to(at)<=r+float(q.r) and cast.sees(at,point):
				_remove(q,action=="life",true)
				cast.note(action,at)
		for q: Dictionary in rods.duplicate():
			if is_instance_valid(q.w) and q.w.global_position.distance_to(at)<=r+0.43:
				_free_rod(q)
				cast.note(action,at)
	for q: Dictionary in panels.duplicate():
		if at.distance_to(q.at)<=r+0.32:
			_unmask(q,action)
			cast.note(action,at)
	for q: Dictionary in bits.duplicate():
		if at.distance_to(q.p.pos)<=r+q.p.radius:
			_restore(q,action!="undone")
			cast.note(action,at)
	if action in ["life","blunt"]:
		for p: SolidPieces.Piece in cast.court.solid.live():
			if p.get_meta(&"calcified_stock",0)==cast.get_instance_id() and p.pos.distance_to(at)<=r+p.radius:
				p.state = SolidPieces.GONE


func tick() -> void:
	for q: Dictionary in coats.duplicate():
		if cast.age>=float(q.until) or not _live(q):
			_remove(q)
	for q: Dictionary in panels.duplicate():
		if cast.age>=float(q.until) or not q.cells.any(func(cell: Dictionary):return Wall.holds(cast,cell)):
			_unmask(q,"timeout")
	for q: Dictionary in bits.duplicate():
		if q.p.state==SolidPieces.GONE or cast.age>=float(q.until):
			_restore(q,false)
	for q: Dictionary in rods.duplicate():
		if cast.age>=float(q.until) or not is_instance_valid(q.f) or not q.f.alive or not is_instance_valid(q.w) or not is_instance_valid(q.wiz) or q.wiz.wand_side()!=q.side or q.wiz.held_wand()!=q.w:
			_free_rod(q)


func clear() -> void:
	for q: Dictionary in coats.duplicate():
		_remove(q)
	for q: Dictionary in panels.duplicate():
		_unmask(q,"timeout")
	for q: Dictionary in bits.duplicate():
		_restore(q,false)
	for q: Dictionary in rods.duplicate():
		_free_rod(q)
	if is_instance_valid(cast.court) and is_instance_valid(cast.court.hits) and cast.court.hits.landed.is_connected(_land):
		cast.court.hits.landed.disconnect(_land)


func paint(out: Array) -> void:
	for q: Dictionary in coats:
		if not _live(q):
			continue
		var p: VoxelPart = q.p
		var spread := clampf((float(cast.age)-float(q.born))/0.19,0.03,1.0)
		var n := 0
		if not q.gear.is_empty():
			for i: int in q.cells:
				if not q.gear.ad.on[i] or i%maxi(1,ceili(q.cells.size()/172.0))!=0:
					continue
				var point: Vector3 = q.gear.ad.pts[i]
				point = p.to_global(q.lp.lerp(point,spread)+point.normalized()*0.024)
				out.append(VoxelShape.cube(point,0.063*float(q.f.S),Hands.IVORY if i%4 else MARROW,0.16))
		elif q.robe!=null:
			for i: int in q.cloth:
				n += 1
				if q.robe.opened(i) or n%maxi(1,ceili(q.cloth.size()/176.0))!=0:
					continue
				var cell: Vector3 = q.robe.lay.pos[i]
				var point := p.to_global(q.lp.lerp(cell,spread)+cell.normalized()*0.022)
				out.append(VoxelShape.cube(point,0.058,Hands.IVORY if n%5 else MARROW,0.15))
		else:
			for i in 39:
				var d := Vector3(cos(2.4*i),sin(i*1.48),sin(i*2.4)).normalized()
				var point: Vector3 = d*p.half_ext*1.7 if q.whole else q.lp+d*float(q.r)
				point = point.clamp(-p.half_ext,p.half_ext)
				out.append(VoxelShape.cube(p.to_global(point+point.normalized()*0.029),0.078,Hands.IVORY if i%3 else Hands.BONE,0.1))
	for q: Dictionary in rods:
		if is_instance_valid(q.w):
			Rib.bone(out,q.w.global_position,q.w.tip_world(),0.084)
	for q: Dictionary in panels:
		var side: Vector3 = q.d.cross(UP).normalized()
		for cell: Dictionary in q.cells:
			if Wall.holds(cast,cell):
				var at: Vector3 = cell.at-q.d*0.193
				for i in 3:
					var stem := at+side*(i-1)*0.156
					Rib.bone(out,stem-UP*0.23,stem+UP*0.23,0.093)
					Rib.bone(out,stem-side*0.13-UP*0.17,stem+side*0.13+UP*0.17,0.076,Hands.BONE)
