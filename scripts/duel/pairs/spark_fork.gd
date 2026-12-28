extends "res://scripts/duel/pairs/size_current.gd"
## Size first. The ball stays blue until it discharges at its actual
## reached scale. Only conductors in that radius can carry the fork.


func react_to_arc(f: Fighter, _p: VoxelPart, _flat: Vector3, linked: bool, k: float) -> void:
	var span := control(f,float(cfg.limp_s) * (0.76 if linked else 1.0))
	if span <= 0.0:
		return
	if f is Creature:
		f.stagger = maxf(f.stagger,span)
	else:
		f.fall(span)
	note("link_limp" if linked else "limp",f.get_instance_id())
	note("reach_at_contact",radius_of(k))


func _stage(q: Dictionary) -> void:
	super(q)
	if spec.form in ["raise","wall"]:
		q.r = float(q.peak)*clampf(float(q.measure)*0.65,0.47,1.0)
		q.radius = q.r


func stopped_front(p: SolidPieces.Piece, to: Vector3) -> bool:
	if EarthPin.stop(court,p.prev,to).is_finite():
		note("grounded",to)
		return true
	return false


func _size(p: SolidPieces.Piece) -> void:
	super(p)
	if p.in_flight() and EarthPin.stop(court,p.prev,p.pos).is_finite():
		p.state = SolidPieces.GONE
		note("grounded",p.pos)


func setup_site(q: Dictionary) -> void:
	if spec.form == "raise":
		cue("charge_hum_rise",q.at)


func details(out: Array) -> void:
	for q: Dictionary in fields:
		if spec.form == "raise":
			var top: Vector3 = q.at + UP * (0.86 + float(q.measure)*0.93)
			Gauge.Ink.line(out,q.at,top,0.13,Gauge.GOLD)
			Gauge.spark(out,top,float(q.measure),0.0 if quiet else age)
