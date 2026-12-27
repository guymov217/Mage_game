extends "res://scripts/duel/pairs/blood_razor.gd"
## Blades then Blood. A hooked edge tears a real wound, then catches
## one crossing cut. It cannot draw bonus blood from cloth or armour.
const Teeth := preload("res://scripts/duel/pairs/ripsaw_art.gd")
var _raking := false
var _raked := false


func release_look() -> Dictionary:
	return {"chunks": Teeth.GOLD, "sparks": Teeth.RUST, "light": Teeth.GOLD[2], "n": 14}


func _flash() -> Dictionary:
	return {"kind": "plaster", "colors": Teeth.RUST, "fill": 0.12, "size": 0.056,
		"climb_s": 0.17, "burn_s": 0.26, "linger_s": 1.27, "top": 0.67}


func _drawing() -> Callable: return Teeth.flying
func _impact_colors() -> Array: return Teeth.RUST


func _slice(f: Fighter, p: VoxelPart, at: Vector3, way: Vector3, k: float, turn := 0.0) -> void:
	if spec.form == "raise" and not _raking:
		k *= 1.0 - float(cfg.rake_k)
	super(f, p, at, way, k, turn)


func gain(_s: Dictionary, fresh: float) -> float:
	return fresh * (Tuning.f("blades.serrated_bleed_mult") - 1.0)


func factor() -> float:
	if spec.form == "wall" or spec.size_class >= 1:
		return 0.0
	return 1.0 / Tuning.f("combo.sawtooth.clot_mult")


func opened(s: Dictionary, h: HitEvent) -> void:
	var f: Fighter = s.p.fighter
	s["tug"] = spec.form == "raise"
	s["anchor"] = h.point
	s["limp"] = spec.form == "rune" and not Knockback.guarded(f) and RuneTrap.claim_control(f, float(cfg.limp_claim_s))
	if s.limp:
		note("caught_leg", s.p)
	note("ragged", s.p)
	cue("blade_air", h.point)


func again(s: Dictionary, h: HitEvent, _fresh: float) -> void:
	if spec.form == "beam":
		s.len = minf(s.p.half_ext.length(), float(s.len) + 0.027)
		note("sawed", s.p)
	if spec.form == "raise" and _raked:
		note("raked", s.p)
	splash(h.point, h.normal, 6, 2.13, 0.041, Teeth.RUST)


func crossed(s: Dictionary, h: HitEvent) -> void:
	if s.crossed or not Flow.across(s, h, float(cfg.cross_m), float(cfg.cross_cos)):
		return
	s.crossed = true
	var q: Dictionary = s.pool.rows[spec.subject]
	# Reopen only the old teeth, once. The new cut keeps its own flow.
	var fresh := float(h.get_meta(&"edge_delta", 0.0))
	var regained := _pay(s.p, minf(float(s.full), float(s.full) - float(q.amount) + fresh))
	q.amount = minf(float(s.full), float(q.amount) + regained)
	note("crossed", s.p)
	note("reopened", regained)
	splash(Lips.place(s), UP, 12, 2.71, 0.045, Teeth.RUST, 0.19, 0.8)
	cue("mud_suck", Lips.place(s))


func follow(s: Dictionary, f: Fighter, _dt: float) -> void:
	if s.limp and not Knockback.guarded(f) and f.state == "stand" and f.slow_timer < 0.03:
		# A sore leg shortens the step. It never puts him into ragdoll or
		# takes away his input, and an existing stronger slow wins.
		var first := float(s.t) < float(cfg.limp_claim_s)
		var factor_ := float(cfg.limp_k) if first else lerpf(1.0, float(cfg.limp_k), 0.5)
		# After the initial catch the limp only bites on alternate steps.
		if (first or fposmod(float(s.t), 0.56) < 0.16) and (f.slow_timer <= 0.0 or f.slow_factor >= factor_):
			f.slow(0.08, factor_)
	if not s.tug or _raked or float(s.t) < float(cfg.rake_s):
		return
	s.tug = false
	_raked = true
	var point := Lips.place(s)
	var normal: Vector3 = s.p.global_basis * (s.out as Vector3)
	var tooth := point + normal * 0.26
	if point.distance_to(s.anchor) > float(cfg.rake_move_m) or not sees(tooth, point):
		note("escaped")
		return
	_raking = true
	_slice(f, s.p, point, -normal, float(cfg.rake_k), 0.66)
	_raking = false


func felt(school: String, at: Vector3, r: float, energy: float, from: Vector3) -> void:
	if retired:
		return
	super(school, at, r, energy, from)
	if school == "life" or school == "fire":
		tend(at, r, "seared" if school == "fire" else "sewn")
	elif school == "earth":
		for s: Dictionary in seams:
			if s.tug and Lips.live(s) and Lips.place(s).distance_to(at) <= r:
				s.tug = false
				note("dislodged")


func paint(out: Array) -> void:
	Teeth.paint(out, self)


func glows() -> Array:
	return Teeth.glow(self)
