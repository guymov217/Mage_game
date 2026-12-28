extends "res://scripts/duel/pairs/drowned_wade.gd"
## Water first. Its only bones are streams of water. A moving face stays
## attached to the real head until the short gasp ends or a counter lands.
const Veil := preload("res://scripts/duel/pairs/undertide_veil.gd")
var captive: Fighter
var until := -1.0
var drain := 0.0
var ripple := -1.0
var _blind_to := -1.0
var _veil: Veil


func release_look() -> Dictionary:
	return {"chunks": Art.SEA, "sparks": [Art.GLASS], "light": Art.SEA[2], "n": 12}


func bolt() -> void:
	_shot(Art.jet)
	cue("rain_blown", ev.tip)


func beam() -> void:
	super()
	cue("rain_blown", ev.tip)


func burst() -> void:
	_cast_now = true


func nova() -> void:
	_cast_now = true


func wall() -> void:
	_cast_now = true


func raise() -> void:
	_cast_now = true


func rune() -> void:
	_rune()


func imbue() -> void:
	set_coat(_coat)
	Rain.soak(self, source)
	cue("bubble_in", source.torso.global_position)


func opening() -> void:
	var at := feet_point()
	match spec.form:
		"burst":
			var f := _wash(ev.tip, float(cfg.burst_m), true)
			_wave(at, float(cfg.burst_m))
			if is_instance_valid(f):
				at = ground(skin_at(f, ev.tip))
			elif sees(ev.tip, ev.tip + flat_aim() * 1.62):
				at = ground(ev.tip + flat_aim() * 1.62)
		"nova":
			_wash(at + UP, float(cfg.nova_m))
			_wave(at, float(cfg.nova_m))
		"wall":
			_curtain()
			return
		"raise":
			_wave(at, float(cfg.pool_m))
	at_impact(at, null)


func crossing(f: Fighter, at: Vector3) -> void:
	lines.clear()
	at_impact(at, f)


func answers(f: Fighter, _at: Vector3) -> void:
	at_impact(ground(f.torso.global_position), f)


func at_impact(place: Vector3, _victim: Fighter) -> void:
	if not place.is_finite() or _raised:
		return
	if _pool(place).is_empty() or not _can_raise(place):
		note("no_room")
		return
	_rise(place, Tuning.f("necromancy.skeleton_J") * Tuning.f("combo.payload_share"))
	cue("bubble_in", place)


func attached() -> bool:
	return until > 0.0


func meet(f: Fighter, at: Vector3) -> void:
	var part := brushes(f, at + UP * 1.22, float(cfg.reach_m) + 0.45) if f is Creature else f.torso
	var dir := at.direction_to(skin_at(f, at + UP))
	if not struck.has(f.get_instance_id()) and not _slap(f, part, skin_at(f, at + UP), dir, float(cfg.slap_k), "water"):
		return
	var seconds := Tuning.f("combo.drowned.hold_s") * float(home.room.dazes(f))
	if not _claim(f, seconds):
		_release("immune")
		return
	Rain.soak(self, f)
	captive = f
	until = age + seconds
	if f is Creature:
		f.stagger = maxf(f.stagger, seconds * 0.46)
	elif DisplayServer.get_name() != "headless" and home.room.mine(f):
		_veil = Veil.new()
		add_child(_veil)
	if float(f.get_meta(&"pair_blind", -1.0)) <= float(home.room.clock()):
		home.blind(f, seconds)
		_blind_to = float(f.get_meta(&"pair_blind"))
	note("gasp", f)
	cue("bubble_in", f.torso.global_position)


func pry_grip(f: Fighter) -> bool:
	if captive != f or not is_instance_valid(body):
		return false
	_release("rescued")
	return true


func _let_go() -> void:
	if is_instance_valid(_veil):
		_veil.visible = false
		_veil.queue_free()
	_veil = null
	if is_instance_valid(captive) and _blind_to >= 0.0 and float(captive.get_meta(&"pair_blind", -1.0)) == _blind_to:
		captive.remove_meta(&"pair_blind")
	_blind_to = -1.0
	captive = null
	until = -1.0


func cast_step(dt: float) -> void:
	if not attached():
		if is_instance_valid(body) and attempts > 0 and age >= frozen_to:
			_release("escaped")
		return
	if not _eligible(captive) or age >= until or (not captive is Creature and captive.state != "stand"):
		_release("breathe")
		return
	var top := Rain.crown(captive)
	var step := top - UP * 1.76
	if not sees(body.global_position + UP * 1.23, top - UP * 0.08):
		_release("escaped")
		return
	body.global_position = step
	if not captive is Creature:
		var cost := minf(maxf(0.0, captive.stamina - float(cfg.breath_floor)), float(cfg.breath_s) * dt)
		captive.stamina -= cost
		drain += cost
	if is_instance_valid(_veil):
		var span := Tuning.f("combo.drowned.hold_s")
		_veil.show_water(float(cfg.veil) * (0.71 if Art.quiet(self) else 1.0) * smoothstep(0.0, 0.15, minf(until - age, span - (until - age))))


func hit_by(school: String, kind: String, impulse: float, at: Vector3) -> void:
	if not is_instance_valid(body):
		return
	if school == "fire":
		cue("steam_hiss", at)
		_release("steam")
	elif school == "ice":
		if frozen_to > age:
			return
		if attached():
			_let_go()
			# A frozen face peels away. It cannot make a new hold.
			attempts = maxi(attempts, 1)
		frozen_to = age + float(cfg.freeze_s)
		note("frozen")
		cue("snow_glint", at)
	elif school == "life" or school == "blades" or kind in ["cut", "stab"]:
		if frozen_to > age and school != "life":
			_release("shattered")
		else:
			ripple = age + float(cfg.stream_s)
			note("through", at)
	elif impulse > 0.0:
		hp -= impulse
		if impulse >= Tuning.f("combo.drowned.burst_impulse") or frozen_to > age or hp <= 0.0:
			_release("burst_open")


# A direct bolt clash still belongs to SpellPhysics. A nearby ice impact
# can also turn the travelling jet once, even when a burst reports many cells.
func cold(at: Vector3, r: float) -> void:
	if retired:
		return
	for p: SolidPieces.Piece in thrown:
		if not p.in_flight() or p.has_meta(&"undertide_turned") or at.distance_to(p.pos) > r + p.radius or not sees(at, p.pos):
			continue
		var d := p.vel.normalized()
		if d.is_zero_approx():
			continue
		var side := d.cross(UP if absf(d.y) < 0.98 else Vector3.RIGHT).normalized()
		if (p.pos - at).dot(side) < 0.0:
			side = -side
		p.set_meta(&"undertide_turned", true)
		p.vel = (d + side * float(cfg.ice_turn)).normalized() * p.vel.length()
		p.basis = SolidPieces.basis_fwd(p.vel)
		cue("snow_glint", p.pos)
		note("deflected", p.pos)


func felt(school: String, at: Vector3, r: float, energy: float, _from: Vector3) -> void:
	if retired or not is_instance_valid(body):
		return
	var foot := body.global_position
	var p := Geometry3D.get_closest_point_to_segment(at, foot + UP * 0.16, foot + UP * 1.84)
	if p.distance_to(at) <= r + 0.35 and sees(at, p):
		# Swept objects use measured momentum. An area contact reports
		# energy, which is not momentum. Only dispatch material counters.
		if school in ["fire", "ice", "life", "blades"]:
			hit_by(school, "", 0.0, at)
		elif school == "earth" and energy > 0.0 and frozen_to > age:
			_release("shattered")


func released(why: String, at: Vector3) -> void:
	_let_go()
	if why in ["retired", "evicted"]:
		return
	splash(at + UP, UP, 19, 2.92, 0.071, Art.SEA)
	if why != "steam":
		_pool(ground(at + UP * 0.44))
		cue("bubble_pop", at)


func _exit_tree() -> void:
	_let_go()
	super()


func paint(out: Array) -> void:
	Art.paint(self, out, false)
