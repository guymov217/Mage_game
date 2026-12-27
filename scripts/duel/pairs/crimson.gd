extends "res://scripts/duel/pairs/blood_razor.gd"
## Blood then Blades. A narrow wet cut with a deep, slow bleed.
## The blood belongs to the casting arm and the edge never stages a limb.
const Ruby := preload("res://scripts/duel/pairs/crimson_art.gd")
var _levels := {}
var _next_song := 0.0


func release_look() -> Dictionary:
	return {"chunks": Ruby.WINE, "sparks": Ruby.PEARL, "light": Ruby.WINE[2], "n": 15}


func _flash() -> Dictionary:
	return {"kind": "plaster", "colors": Ruby.WINE, "fill": 0.14, "size": 0.057,
		"climb_s": 0.14, "burn_s": 0.2, "linger_s": 1.41, "top": 0.76}


func _impact_colors() -> Array: return Ruby.WINE
func _drawing() -> Callable: return Ruby.flying


func start() -> void:
	super()
	if spec.form != "bolt":
		cue("stone_whistle", ev.tip)


func dress(p: SolidPieces.Piece) -> void:
	p.mass_kg = float(cfg.capacity)


func _prepare(h: HitEvent) -> void:
	super(h)
	h.wet = float(Grammar.element("blood").wet) * float(cfg.wet_k)
	var depth := minf(Tuning.f("combo.crimson.depth"), by_size("depth") * Tuning.f("blood.power"))
	h.set_meta(&"depth_k", depth)
	h.set_meta(&"blood_lip", true)


func _slice(f: Fighter, p: VoxelPart, at: Vector3, way: Vector3, k: float, turn := 0.0) -> void:
	if not is_instance_valid(f) or not is_instance_valid(p) or budget <= 0.0:
		return
	var id := f.get_instance_id()
	if spec.form == "beam":
		if not _levels.has(id):
			_levels[id] = {"part": p, "point": p.to_local(at), "t": age, "n": 0}
		var q: Dictionary = _levels[id]
		if q.part != p or p.to_global(q.point).distance_to(at) > by_size("half_m") or int(q.n) >= 4:
			return
		q.n += 1
	# Keep this one wizard hit under the threshold for a through-slice.
	# HitChips still takes a real slice at the point through any torn
	# cloth. The deep effect is its bleeding, never a free sever stage.
	if not f is Creature:
		var hardness := maxf(SpellHits.hardness_of("blood"), Tuning.f("spell.cut_hardness_min"))
		var edge := Fighter.HIT_SCALE * hardness * SpellHits.sharpness_of("blood", "edge")
		k = minf(k, float(cfg.surface) / maxf(0.001, budget * edge))
	super(f, p, at, way, k, turn)


func _target() -> float:
	var large := float(Tuning.arr("blades.bleed")[2]) * Tuning.f("blood.power")
	var part := Tuning.f("combo.payload_share") if spec.form == "burst" else 1.0
	return large * part * clampf(spec.power, 0.47, 1.0)


func gain(_s: Dictionary, fresh: float) -> float:
	var target := _target()
	if spec.form == "beam":
		target *= 0.42
	return maxf(0.0, target - fresh)


func factor() -> float:
	return 1.0 / float(cfg.clot_mult)


func opened(s: Dictionary, h: HitEvent) -> void:
	s["level"] = 0.42 if spec.form == "beam" else 1.0
	note("crimson", s.p)
	note("deep", s.full)
	cue("rain_blown", h.point)


func again(s: Dictionary, _h: HitEvent, fresh: float) -> void:
	if spec.form != "beam":
		return
	var q: Dictionary = s.pool.rows[spec.subject]
	var u := minf(1.0, float(s.t) / Tuning.f("blades.beam_full_depth_s"))
	s.level = lerpf(0.42, 1.0, u)
	var want := _target() * float(s.level) - float(q.amount)
	var gain_ := _pay(s.p, maxf(0.0, want - fresh))
	q.amount = float(q.amount) + minf(fresh + gain_, maxf(0.0, want))
	note("deep", q.amount)


func felt(school: String, at: Vector3, r: float, _energy: float, _from: Vector3) -> void:
	if retired:
		return
	if school == "life":
		close_price(at, r, "sealed")
		tend(at, r, "mended")
	if school not in ["earth", "ice"]:
		return
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and p.pos.distance_to(at) <= r and sees(at, p.pos):
			p.state = SolidPieces.GONE
			note("brittle", p.pos)
			splash(p.pos, UP, 12, 2.53, 0.056, Ruby.WINE, 0.22, 0.76)
			cue("brand_clang", p.pos)
	for foot: Vector3 in posts.duplicate():
		var axis := Geometry3D.get_closest_point_to_segment(at, foot, foot + UP * float(cfg.wall_high_m))
		if at.distance_to(axis) <= r and sees(at, axis):
			posts.erase(foot)
			note("gap", foot)
			splash(axis, UP, 8, 1.94, 0.065, Ruby.PEARL, 0.23)


func work(dt: float) -> void:
	super(dt)
	if not retired and not saw.is_empty() and age >= _next_song:
		_next_song = age + 0.49
		cue("stone_whistle", saw.from)


func paint(out: Array) -> void:
	Ruby.paint(out, self)


func glows() -> Array:
	return Ruby.glow(self)
