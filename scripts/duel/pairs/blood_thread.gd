extends "res://scripts/duel/pairs/buried_iron.gd"
## A physical needle props open one specific cut. Calculate the extra
## external flow at the clot step, never by ratcheting up a stored rate.
const Suture := preload("res://scripts/duel/pairs/life_suture.gd")
const THREAD := &"ord_blood_thread"


func start() -> void:
	accents = Color("ff665e")
	outer = Color("681230")
	super()


func eligible(f: Fighter,single := 0) -> bool:
	if not is_instance_valid(f) or not is_instance_valid(source) or not super(f,single):
		return false
	if f is Creature:
		var summoner_slot := int(f.memory.get("summoner",-1))
		return summoner_slot<0 or (summoner_slot!=source.slot and not SpellHits.teammate(summoner_slot,source))
	return not friend(f)


func _arrive(p: SolidPieces.Piece,hit: Dictionary) -> void:
	if p.caster==source and not p.has_meta(&"catcher_hold"):
		super(p,hit)


func setup_site(_q: Dictionary) -> void: pass


func upkeep(dt: float) -> void:
	super(dt)
	if spec.form not in ["bolt","burst"]:
		return
	for p: SolidPieces.Piece in thrown:
		if not p.in_flight() or p.caster!=source or p.ward_hit or p.has_meta(&"catcher_hold") or p.has_meta(&"lightning_bent"):
			continue
		var cuts := []
		for f: Fighter in others():
			if not eligible(f) or f is Creature:
				continue
			for limb: VoxelPart in Suture.wounds(f):
				if not limb.stone and not limb.freeze and not SpellHits.cauterized(limb):
					cuts.append({"at":limb.global_position,"f":f})
		if not cuts.is_empty() and Iron.steer(self,p,cuts,dt,float(cfg.seek_deg_s)):
			note("scent",p.id)


func _pin_contact(f: Fighter,p: VoxelPart,h: HitEvent,d: Vector3,k: float) -> void:
	super(f,p,h,d,k)
	if spec.form=="beam" and changes.has(p.get_instance_id()):
		var q: Dictionary = changes[p.get_instance_id()]
		q["strand"] = minf(1.0,float(q.strand)+0.16)


func seated(q: Dictionary) -> void:
	var p: VoxelPart = q.p
	q["strand"] = 0.68 if spec.form=="beam" else 1.0
	q["reach"] = 0.0
	q["line_end"] = Vector3.INF
	q["born"] = age
	if q.cell!=null or p.stone or p.freeze or p.prosthetic!="" or SpellHits.cauterized(p) or p.has_meta(&"clot_cuff"):
		return
	if p.has_meta(THREAD) and is_instance_valid(p.get_meta(THREAD)):
		return
	p.bleed = maxf(p.bleed,float(cfg.nick))
	p.set_meta(THREAD,self)
	note("stitched",q.id)


func unseat(q: Dictionary) -> void:
	if is_instance_valid(q.p) and q.p.has_meta(THREAD) and q.p.get_meta(THREAD)==self:
		q.p.remove_meta(THREAD)


func _iron_end(q: Dictionary) -> Vector3:
	var min_kg := Tuning.f("combo.blood_thread.min_iron_kg")
	var list := []
	for piece: SolidPieces.Piece in court.solid.live():
		if piece.state not in [SolidPieces.LOOSE,SolidPieces.REST] or piece.mass_kg<min_kg or piece.has_meta(&"catcher_hold"):
			continue
		if piece.school=="metal" or piece.mat.begins_with("metal"):
			list.append({"at":piece.pos})
	for b: Breakable in Breakable.all:
		if not is_instance_valid(b) or b.broken or b.kind!="iron" or not b.is_inside_tree() or b.get_world_3d()!=get_world_3d():
			continue
		var box := Growth.box_of(b)
		if box.get_volume()*7800.0>=min_kg:
			list.append({"at":box.get_center(),"prop":b})
	if spec.form in ["wall","raise"] and float(cfg.mass_kg)>=min_kg:
		for site: Dictionary in fields:
			list.append({"at":site.at+UP*0.92})
	return Iron.nearest(self,q.at,list,Tuning.f("combo.blood_thread.range_m"))


func thread_flow(p: VoxelPart,pb: float) -> float:
	if retired or pb<=0.0 or not changes.has(p.get_instance_id()) or not p.has_meta(THREAD) or p.get_meta(THREAD)!=self:
		return 0.0
	var q: Dictionary = changes[p.get_instance_id()]
	if not _attached(q) or not eligible(q.f) or age>=float(q.end) or p.stone or p.freeze or SpellHits.cauterized(p):
		return 0.0
	for claim: StringName in [&"ord_red_hedge",&"ord_wound_briar",&"edge_flow",&"ord_steel_stitch",&"clot_cuff",&"chilblain_hold",&"blood_finger",&"deep_bruise",&"ord_blood_paint",&"scented_cut"]:
		if p.has_meta(claim):
			return 0.0
	var tip := _iron_end(q)
	q.line_end = tip
	if not tip.is_finite():
		return pb
	var near := clampf(1.0-tip.distance_to(q.at)/Tuning.f("combo.blood_thread.range_m"),0.0,1.0)
	return pb+minf(pb,float(cfg.flow_cap))*near*float(q.strand)*(Tuning.f("combo.blood_thread.bleed_mult")-1.0)


func tick_pin(q: Dictionary,dt: float) -> void:
	var p: VoxelPart = q.p
	if q.cell==null and (p.bleed<=0.0 or p.stone or SpellHits.cauterized(p) or not p.has_meta(THREAD) or p.get_meta(THREAD)!=self):
		shrink_back(q)
		return
	var ring: Dictionary = Tuning.value("lab.iron_edge")
	if Iron.nearest(self,q.at,Field.active(self),float(ring.catch_m)).is_finite():
		shrink_back(q)
		note("drawn_out",q.id)
		return
	if q.cell!=null:
		# A living cell has no human blood store. Tension pulls the
		# actual pinned section toward exposed iron instead.
		q.line_end = _iron_end(q)
		if q.line_end.is_finite() and mobile(q.f) and age-float(q.born)<float(cfg.tug_s):
			var d: Vector3 = q.at.direction_to(q.line_end)
			p.apply_central_impulse(d*p.mass*float(cfg.tug_mps2)*dt)
		return
	var held_near := false
	var f: Fighter = q.f
	for side: String in ["L","R"]:
		if f.arm[side].fore!=p and f._hand_can_take(side) and f.hand_world(side).distance_to(q.at)<float(cfg.hand_m):
			held_near = true
			break
	q.reach = float(q.reach)+dt if held_near else 0.0
	if float(q.reach)>=float(cfg.extract_s):
		shrink_back(q)
		note("by_hand",q.id)


func felt(school: String,at: Vector3,r: float,_energy: float,_from: Vector3) -> void:
	if retired or school!="life":
		return
	for q: Dictionary in changes.values():
		if _attached(q) and at.distance_to(q.at)<=r+0.16 and sees(at,q.at):
			if q.cell==null and q.p.has_meta(THREAD) and q.p.get_meta(THREAD)==self:
				Suture.close(q.p)
			shrink_back(q)


func details(out: Array) -> void:
	if spec.form=="beam" and held>=0.0 and not retired and not jet.is_empty():
		for filament: int in 8:
			var thread_a: Vector3 = jet.from.lerp(jet.to,filament/8.0)
			var thread_b: Vector3 = jet.from.lerp(jet.to,(filament+1)/8.0)
			Ink.line(out,thread_a,thread_b,0.092,Color("ff9887") if filament%3==1 else Color("ffdfbf"),1.09)
	super(out)
	for q: Dictionary in changes.values():
		if not _attached(q) or not q.line_end.is_finite():
			continue
		var t := 0.0 if quiet else age
		var prev: Vector3 = q.at
		for j in range(1,10):
			var u := j/9.0
			var knot: Vector3 = q.at.lerp(q.line_end,u)-UP*0.12*sin(PI*u)
			var bright := pow(maxf(0.0,cos(TAU*(u-t*1.7))),4.0)
			Ink.line(out,prev,knot,0.039*float(q.strand),outer,0.87)
			out.append(VoxelShape.cube(knot,0.043+bright*0.043,accents,0.82+bright))
			prev = knot
