extends "res://scripts/duel/pairs/water_garden.gd"
## Life first. Care needs wet feet, not a timer tied to the patient.
## Even the owner standing in a healing spring can be frozen or shocked.
const SpringArt := preload("res://scripts/duel/pairs/spring_art.gd")
var _heals := {}
var _coat_mended := false


func release_look() -> Dictionary:
	return {"chunks": Art.PETAL, "sparks": Art.SURF, "light": Art.PETAL[2], "n": 11}


func bolt() -> void:
	_shot(SpringArt.pod)
	cue("bubble_in", ev.tip)


func beam() -> void:
	super()
	cue("rain_blown", ev.tip)


func burst() -> void:
	# A fan of separate channels, never a disk behind the caster.
	rain(true)
	var foot := feet_point()
	for i in 5:
		var way := flat_aim().rotated(UP, lerpf(-0.82, 0.82, i / 4.0))
		var a := foot + way * 0.62
		var b := foot + way * (float(cfg.burst_m) - absf(i - 2.0) * 0.36)
		if sees(foot + UP * 0.15, b + UP * 0.15):
			pool.draw_segment(a, b)
	note("trickle", pool.cells.size())


func nova() -> void:
	basin(feet_point(), float(cfg.nova_m))
	rain(false)


func wall() -> void:
	fence()
	cue("chunk_rise", ev.lock_point)


func rune() -> void:
	_rune()


func raise() -> void:
	spring(spot_ahead())


func imbue() -> void:
	set_coat(_shed)
	_cool()
	cue("rain_fall", source.torso.global_position)


func _cool() -> void:
	Rain.soak(self, source)
	if not _coat_mended:
		_coat_mended = mend(source, source.torso.global_position)


func shedding(request: Dictionary) -> void:
	_cool()
	for q: Array in near(request.at, float(cfg.coat_m)):
		var f: Fighter = q[0]
		if coat_from(f, request) and not Suture.friendly(self, f):
			var at := skin_at(f, request.at)
			if _touch(f, q[2], at, at - request.at):
				Rain.soak(self, f)
			break
	splash(request.at, UP, 11, 2.4, 0.065, Art.PETAL)


func on_water(f: Fighter, at: Vector3) -> void:
	if not Suture.friendly(self, f):
		snag(f, at, float(cfg.weed_slow), float(cfg.weed_s))
		return
	var id := f.get_instance_id()
	Rain.soak(self, f)
	if age < float(tended.get(id, 0.0)) or int(_heals.get(id, 0)) >= int(cfg.mend_cap):
		return
	if mend(f, at):
		tended[id] = age + Tuning.f("combo.life_water.heal_s")
		_heals[id] = int(_heals.get(id, 0)) + 1


func flame(at: Vector3, r: float) -> void:
	if retired:
		return
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and at.distance_to(p.pos) <= r + p.radius and sees(at, p.pos):
			p.state = SolidPieces.GONE
			splash(p.pos, UP, 12, 2.23, 0.083, [Color("a4401b"), Color("ffb150"), Art.BARK])
			cue("steam_hiss", p.pos)
			note("burnt_seed")
	super(at, r)


func paint(out: Array) -> void:
	Art.common(self, out, true)
	SpringArt.paint(self, out)
