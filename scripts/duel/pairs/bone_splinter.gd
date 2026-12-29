extends "res://scripts/duel/pairs/marrow_claws.gd"
## The spent bone chip occupies a real SolidPieces socket. A stitch
## checks the same part and piece at healing time, never a timer alone.
const Wounds := preload("res://scripts/duel/pairs/edge_flow.gd")
const TOKEN := &"ord_bone_splinter"
var chips := []
var bolt_stock := {}


# Remember real stock at impact, before the wound sheds any loose bone.
# A splinter from this same cut cannot pay for a second hit on its host.
func _impact(f: Fighter,p: VoxelPart,at: Vector3,way: Vector3,frac: float,frozen: bool) -> bool:
	if spec.form=="bolt":
		bolt_stock = Fingers.nearest(self,at,float(cfg.bone_m),true)
	return super(f,p,at,way,frac,frozen)


func rouse(at: Vector3,foe: Fighter=null) -> Guard:
	if spec.form=="bolt" and foe!=null:
		var stock := Fingers.nearest(self,at,float(cfg.bone_m),true)
		if bolt_stock.is_empty() or stock.is_empty() or stock.part!=bolt_stock.part or stock.piece!=bolt_stock.piece:
			note("bare")
			return null
	return super(at,foe)


func start() -> void:
	court.hits.landed.connect(_wound)
	super()


func _cut_received(f: Fighter,p: VoxelPart,h: HitEvent,at: Vector3) -> void:
	if not f is Creature:
		return
	var beast := f as Creature
	var key := beast._nearest(at)
	if key.x>=0 and beast.body_for(beast._section(key))==p and beast.cell_world(key).distance_to(at)<0.34:
		var link := Lodged.of_cell(beast,key,h.normal)
		chips.append({"p":p,"piece":null,"link":link,"end":age+Tuning.f("combo.splinter.s")})
		note("skin",beast.get_instance_id())


func _splints() -> Array:
	var art := []
	for i in 3:
		for j in 5:
			var a := Vector3.FORWARD*(j-2)*0.036+Vector3.RIGHT*(i-1)*(0.062-0.011*j)
			art.append(VoxelShape.cube(a,0.035,Fingers.IVORY if j<3 else CRIMSON,0.09))
	return art


func _wound(h: HitEvent,f: Fighter,p: VoxelPart,res: Dictionary) -> void:
	if retired or not _live_foe(f) or f is Creature or int(h.get_meta(&"edge_stamp",0))!=get_instance_id():
		return
	if not is_instance_valid(p) or p.has_meta(TOKEN) or not Wounds.tissue(res,p) or SpellHits.cauterized(p):
		return
	var fresh := float(h.get_meta(&"edge_delta",0.0))
	if fresh<=0.0:
		return
	var opts := {"mat":"bone_chunk","school":"necromancy","cls":"bone","form":spec.form,"cast":cast_id,"caster":source,
		"owner_id":get_instance_id(),"kind":"stab","size_m":0.18,"thick_m":0.049,"mass_kg":0.056,"cubes":_splints()}
	# Probe the lips of the fresh cut when the centre came away with
	# the chip. Never search elsewhere on a protected or hollow limb.
	var piece: SolidPieces.Piece
	var direction := h.velocity.normalized()
	var edge := SpellHits.edge_of(h).normalized()
	for shift: float in [0.0,-0.039,0.039]:
		piece = court.solid.embed_spent(opts,p,h.point+edge*shift,direction)
		if piece!=null:
			break
	if piece==null:
		return
	var bonus := fresh*maxf(0.0,Tuning.f("blades.serrated_bleed_mult")-1.0)
	bonus = minf(bonus,maxf(0.0,Tuning.f("blades.wound_bleed_cap")-p.bleed-p.artery))
	p.bleed += bonus
	p.set_meta(TOKEN,weakref(self))
	chips.append({"p":p,"piece":piece,"link":null,"end":age+Tuning.f("combo.splinter.s"),"boost":bonus})
	note("splinter",p)


func _fixed(q: Dictionary) -> bool:
	if not is_instance_valid(q.p) or q.p.missing or q.p.severed or age>=float(q.end):
		return false
	if q.link!=null:
		return q.link.holds()
	return q.piece.state==SolidPieces.LODGED and q.piece.part==q.p and q.p.bleed+q.p.artery>0.0 and not SpellHits.cauterized(q.p)


func _remove(q: Dictionary,burn: bool=false) -> void:
	chips.erase(q)
	if q.link!=null:
		q.link.gone = true
		return
	if is_instance_valid(q.p) and q.p.has_meta(TOKEN) and q.p.get_meta(TOKEN).get_ref()==self:
		q.p.remove_meta(TOKEN)
	if q.piece.state==SolidPieces.LODGED and is_instance_valid(court) and is_instance_valid(court.solid) and court.solid.is_inside_tree():
		court.solid._fall_out(q.piece,true)
		if burn:
			q.piece.state = SolidPieces.GONE


func extract(p: VoxelPart) -> bool:
	for q: Dictionary in chips:
		if q.p==p and q.piece!=null:
			var caught := _fixed(q)
			_remove(q)
			if caught:
				note("extracted",p)
				cue("bone_click",p.global_position)
			return caught
	return false


func flame(at: Vector3,r: float) -> void:
	for q: Dictionary in chips.duplicate():
		if not _fixed(q):
			_remove(q)
			continue
		var spot: Vector3 = q.link.at() if q.link!=null else court.solid.world_xform(q.piece).origin
		if spot.distance_to(at)<=r and sees(at,spot):
			_remove(q,true)
			if q.link==null:
				q.p.bleed = 0.0
				q.p.artery = 0.0
			note("sealed")


func _after_guard(_dt: float) -> void:
	for q: Dictionary in chips.duplicate():
		if not _fixed(q):
			_remove(q)


func extra() -> bool:
	return not chips.is_empty() or super()


func _leave() -> void:
	for q: Dictionary in chips.duplicate():
		_remove(q)


func _extras(out: Array) -> void:
	for q: Dictionary in chips:
		if q.link==null or not _fixed(q):
			continue
		var xf: Transform3D = q.link.frame()
		for v: Array in _splints():
			v[0] = xf*Vector3(v[0].x,-v[0].z,v[0].y)
			out.append(v)
