extends "res://scripts/duel/pairs/living_scale.gd"
## A sapling and its hedge share the same physical branches. Once cut,
## a gap in the hedge also stops its aid and its attacks at that point.
const Hedge := preload("res://scripts/duel/pairs/growing_screen.gd")
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
var roots := []
var seat := Vector3.INF


func eligible(f: Fighter,single := 0) -> bool:
	if not is_instance_valid(f) or not super(f,single):
		return false
	if f is Creature:
		var summoner_slot := int(f.memory.get("summoner",-1))
		return summoner_slot<0 or (summoner_slot!=source.slot and not SpellHits.teammate(summoner_slot,source))
	return not friend(f)


func _arrive(p: SolidPieces.Piece,hit: Dictionary) -> void:
	if p.caster==source and not p.has_meta(&"catcher_hold"):
		super(p,hit)


func _assist(f: Fighter) -> void:
	if not Suture.friendly(self,f) or not home.can_hit(f) or assisted.has(f.get_instance_id()) or not is_instance_valid(f.torso) or DuelDodge.passing(f):
		return
	assisted[f.get_instance_id()] = true
	aid(f,f.torso,flat_aim())


func _impact(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,k: float,frozen: bool) -> bool:
	return is_instance_valid(f) and home.can_hit(f) and super(f,p,at,d,k,frozen)


func _lane(dt: float) -> void:
	jet = stream(dt)
	if jet.is_empty():
		return
	if is_instance_valid(jet.hit.get("fighter")):
		_impact(jet.hit.fighter,jet.hit.part,jet.to,jet.dir,0.84,false)
	if age<beam_due:
		return
	beam_due = age+float(cfg.read_s)
	for f: Fighter in Growth.bodies():
		if f==source or not Suture.friendly(self,f) or not is_instance_valid(f.torso):
			continue
		var at := f.torso.global_position
		if at.distance_to(Geometry3D.get_closest_point_to_segment(at,jet.from,jet.to))<float(cfg.beam_width) and sees(jet.from,at):
			_assist(f)


func _stepper() -> void:
	super()
	if trap.is_empty() or age<float(trap.arm):
		return
	for f: Fighter in Growth.bodies():
		if f==source or not Suture.friendly(self,f) or f.in_air() or not is_instance_valid(f.torso):
			continue
		if flat_gap(f,trap.at)<=float(trap.r) and sees(trap.at+UP*0.17,f.torso.global_position):
			_assist(f)
			if not assisted.has(f.get_instance_id()):
				continue
			note("sprung",f)
			trap.clear()
			return


func setup_site(q: Dictionary) -> void:
	if spec.form in ["wall","raise"]:
		Hedge.add(self,q.at,0.46,1.67 if spec.form=="wall" else 2.53,age,float(cfg.grow_s),q.end)
		q["planted"] = true


func _sweep(q: Dictionary) -> void:
	if q.get("planted",false) and not roots.any(func(v):return v.at==q.at):
		return
	seat = q.at
	super(q)
	seat = Vector3.INF
	if spec.form not in ["wall","raise","nova"]:
		return
	var a: Vector3 = q.at+UP*0.88
	for f: Fighter in Growth.bodies():
		if not Suture.friendly(self,f) or not is_instance_valid(f.torso):
			continue
		var b := f.torso.global_position
		if flat_gap(f,q.at)<=float(q.r) and absf(b.y-a.y)<1.48 and sees(a,b):
			_assist(f)


func upkeep(_dt: float) -> void:
	roots = roots.filter(func(q):return Hedge.living(self,q))
	if roots.is_empty():
		Hedge.detach(self)


func flame(at: Vector3,r: float) -> void:
	if not retired:
		Hedge.sever(self,at,at+UP*0.07,r,"burnt")
		disperse(at,r)


func blade(a: Vector3,b: Vector3,r: float) -> void:
	if not retired:
		Hedge.sever(self,a,b,r,"cut")


func cross_piece(p: SolidPieces.Piece,motion: Vector3) -> Dictionary:
	return Hedge.cross(self,p,motion)


func intercept(p: SolidPieces.Piece,cut: Dictionary) -> bool:
	return Hedge.stop(self,p,cut)


func extra() -> bool:
	return not roots.is_empty()


func stop_all() -> void:
	Hedge.detach(self)
	roots.clear()


func details(out: Array) -> void:
	Hedge.draw(self,out,0.0 if quiet else age)


func _exit_tree() -> void:
	Hedge.detach(self)
	super()
