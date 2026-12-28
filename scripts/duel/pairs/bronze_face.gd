extends "res://scripts/duel/pairs/bronze_cast.gd"
## A local patch and one heavy tile. The liquid never lingers as a
## floor hazard. A dry run ends as a piece of solid cover.
const Coal := preload("res://scripts/duel/pairs/coal_well_art.gd")


func _ball(d: Vector3, power: float) -> void:
	var quiet := is_instance_valid(court.hud) and bool(court.hud.reduce_motion)
	var p := throw_body("fire", budget * power, contact, Coal.flight.bind(quiet), ev.tip, d, float(cfg.ball_mps))
	if p != null:
		p.hits = p.bounces + 1
		p.g = 0.0
		p.can_sever = false
		p.set_meta(&"bronze_share", power)


func bolt() -> void:
	_ball(ev.aim_dir, 1.0)
	cue("fire_wave", ev.tip)


func burst() -> void:
	for i: int in [0, -1, 1]:
		_ball(ev.aim_dir.rotated(UP, float(cfg.fan_rad) * i), 0.46 if i == 0 else 0.27)
	cue("fire_wave", ev.tip)


func water(at: Vector3, r: float) -> void:
	if retired:
		return
	super(at, r)
	for p: SolidPieces.Piece in thrown:
		if not Surface.own_flight(self, p) or not p.in_flight() or p.has_meta(&"wet_turned") or p.pos.distance_to(at) > r + p.radius or not sees(at, p.pos):
			continue
		p.set_meta(&"wet_turned", true)
		p.vel = p.vel.rotated(UP, float(cfg.turn_rad))
		p.basis = SolidPieces.basis_fwd(p.vel)
		note("deflected", p.id)
		cue("steam_hiss", p.pos)


func felt(school: String, at: Vector3, r: float, _energy: float, _from: Vector3) -> void:
	if school == "alchemy":
		unmake(at, r)
