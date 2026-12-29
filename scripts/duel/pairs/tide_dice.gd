extends "res://scripts/duel/pairs/wet_deck.gd"
## Early water roll hints are uncertain. A Time contact fixes the
## visible colour without spending or replacing the paid order.


func felt(school: String,at: Vector3,r: float,energy: float,from_: Vector3) -> void:
	if retired:
		return
	if school=="time":
		for native: Node in _live_plays():
			if _hit_roll(native,at,r):
				fixed = true
				hint = truth
				note("fixed",truth)
				cue("prism_ray",at)
		return
	super(school,at,r,energy,from_)


func _marks(out: Array) -> void:
	if retired or hint.is_empty():
		return
	var reveal := fixed or told.has("pressure")
	var hue := Die.color(truth if reveal else hint)
	if age<float(cfg.mark_s):
		_jet(out,ev.tip+ev.aim_dir*minf(1.16,age*4.7),ev.aim_dir,hue)
	for p: SolidPieces.Piece in thrown:
		if p.in_flight():
			_jet(out,p.pos,p.vel.normalized() if not p.vel.is_zero_approx() else flat_aim(),hue)
	if not trap.is_empty():
		_jet(out,trap.at+UP*1.09,UP,hue)
	if coat>0.0 and is_instance_valid(casting_arm()):
		_jet(out,casting_arm().global_position+UP*0.56,UP,hue)
	for q: Dictionary in patches:
		if not q.has("zone"):
			continue
		var t := 0.0 if quiet else age
		for j in 11:
			var d := flat_aim().rotated(UP,TAU*j/11.0)
			var a: Vector3 = q.at+UP*0.076+d*float(q.r)*(0.43+0.18*sin(t*2.71+j))
			Etch.line(out,a,a+d.cross(UP)*0.127,0.037,hue,1.04)
