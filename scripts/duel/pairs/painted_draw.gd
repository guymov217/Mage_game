extends "res://scripts/duel/pairs/crooked_tell.gd"
## The native actor owns all collision and sound. These four pigments
## simply follow its physical lane and its non-colliding pictures.
var ringing := false


func start() -> void:
	super()
	if retired or not is_instance_valid(actor):
		return
	note("palette",inks.duplicate())


func _center() -> Vector3:
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and p.caster==source:
			return p.pos
	if not is_instance_valid(actor):
		return Vector3.INF
	if not trap.is_empty():
		return trap.at+UP*0.22
	if coat>0.0 and is_instance_valid(source.torso):
		return source.torso.global_position
	if "ray" in actor and not actor.ray.is_empty():
		return actor.ray.to
	if "jet" in actor and not actor.jet.is_empty():
		return actor.jet.to
	if "sites" in actor and not actor.sites.is_empty():
		var spot: Variant = actor.sites[0]
		if spot is Dictionary and spot.has("at"):
			return spot.at+UP*0.59
	if spec.form=="nova":
		return source.torso.global_position
	return ev.tip+ev.aim_dir*0.86


func step(dt: float) -> void:
	super(dt)
	if retired or not is_instance_valid(actor) or ringing:
		return
	var center := _center()
	if center.is_finite() and (spec.form not in ["bolt","burst"] or age>=0.046):
		ringing = true
		note("audible_lane",center)
		cue("prism_ray",center)


func _marks(out: Array) -> void:
	if retired or inks.size()!=4 or not is_instance_valid(actor):
		return
	var at := _center()
	if not at.is_finite():
		return
	_tell_crest(out,at,Die.color(card_id),1.03)
	if masks_off or ("opened" in actor and actor.opened):
		return
	var targets := []
	if "pictures" in actor and actor.pictures is Array:
		for q: Variant in actor.pictures:
			if q is Dictionary and q.get("at") is Vector3:
				targets.append(q.at)
	if targets.is_empty() and "offsets" in actor and actor.offsets is Array:
		for delta: Variant in actor.offsets:
			if delta is Vector3:
				targets.append(at+delta*(0.52 if spec.form=="nova" else 1.0))
	var side := flat_aim().cross(UP)
	for i in 3:
		var pos: Vector3 = targets[i] if i<targets.size() else at+side*float(cfg.ink_m)*[-1.0,1.0,2.0][i]
		if sees(at,pos):
			_tell_crest(out,pos,Die.color(inks[i+1]),1.03)
	if not fixed and not revealed and not quiet and age<float(cfg.mark_s):
		var tint := Die.color(inks[posmod(inks.find(hint)+floori(age*6.0),4)])
		_tell_crest(out,ev.tip+ev.aim_dir*0.54,tint,0.54)
