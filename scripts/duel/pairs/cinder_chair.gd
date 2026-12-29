extends "res://scripts/duel/pairs/figure_cast.gd"
## Water slows the same living object and stops its fuel loss.
var incoming: SolidPieces.Piece


func imbue() -> void:
	court.solid.contacted.connect(_intercept)
	super()


func _intercept(p: SolidPieces.Piece,contact: Dictionary) -> void:
	if retired or coat<=0.0 or p.cast==cast_id or p.energy or p.ward_hit or not contact.get("first",false):
		return
	if contact.get("fighter")==source and valid(p.caster):
		incoming = p


func deliver(f: Fighter,p: VoxelPart,from: Vector3,k: float) -> void:
	if spec.form=="imbue" and incoming!=null and incoming.caster==f and incoming in court.solid.pieces:
		if incoming.state in [SolidPieces.REST,SolidPieces.LOOSE] and not incoming.has_meta(&"ord_scavenged") and Slots.enough(self):
			var aim := (f.torso.global_position-from).slide(UP).normalized()
			var actor := Figure.new()
			var exclude: Array[RID] = []
			var spot := actor.fit(self,from+aim*0.66,exclude)
			if spot.is_finite() and spot.distance_to(incoming.pos)<=float(cfg.reach_m) and sees(spot,incoming.pos):
				var mass := maxf(0.09,incoming.mass_kg)
				var strength := clampf(sqrt(mass/float(Tuning.value("combo.animation").weight_kg)),0.26,1.0)
				var item := {"id":incoming.id,"kg":mass,"k":strength,"kind":incoming.mat,"at":incoming.pos}
				incoming.set_meta(&"ord_scavenged",true)
				incoming.state = SolidPieces.GONE
				actor.assemble(self,item,spot,aim if not aim.is_zero_approx() else flat_aim(),f.get_instance_id())
				walkers.append(actor)
				note("turned",incoming.id)
				return
			actor.free()
	super(f,p,from,k)


func water(at: Vector3,r: float) -> void:
	_divert(at,r)
	for body: Variant in walkers:
		if is_instance_valid(body) and not body.dead and body.global_position.distance_to(at)<=r+0.49:
			body.soak()


func felt(school: String,at: Vector3,r: float,_energy: float,_from: Vector3) -> void:
	if school!="necromancy" or retired:
		return
	for body: Variant in walkers:
		if is_instance_valid(body) and not body.dead and body.global_position.distance_to(at)<=r+0.49:
			note("unmade",body.origin_id)
			body.retire()


func hazard(at: Vector3) -> Vector3:
	for body: Variant in walkers:
		if is_instance_valid(body) and not body.dead and body.global_position.distance_to(at)<1.1+body.pace*0.67:
			return body.global_position
	return Vector3.INF
