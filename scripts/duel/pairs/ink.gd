extends "res://scripts/duel/pairs/shade_body.gd"
## Water + Shadow. A face stain moves with the body, the black pool
## never moves with its maker. Light reveals a drawing, air cannot.
const Trace := preload("res://scripts/duel/pairs/wet_trace.gd")
const Art := preload("res://scripts/duel/pairs/ink_art.gd")
const Visor := preload("res://scripts/duel/pairs/ink_visor.gd")
var pool: Trace
var faces := []
var stained := {}
var exposed := {}
var sparks := {}
var arc_time := -1.0
var _charged := {}
var _soaked := {}
var _next_well := 0.0
var _sweep := Vector3.INF


func start() -> void:
	pool = Trace.new(self, float(cfg.run_mps))
	pool.width = float(cfg.lane_m)
	make_ice(float(cfg.ice_s))
	add_to_group(&"pair_conceals_trace")
	super()


func release_look() -> Dictionary:
	return {"chunks": [Art.SEA, Art.BLACK], "sparks": [Art.JADE, Art.WHITE], "light": Art.JADE, "n": 17}


func busy() -> bool:
	return super() or not faces.is_empty() or not pool.cells.is_empty() or pool.running()


func bolt() -> void:
	launch(ev.tip, ev.aim_dir, float(cfg.ball_k), Art.flight)
	cue("mud_out", ev.tip)


func burst() -> void:
	for i in [0, 1, -1]:
		var d := ev.aim_dir.rotated(UP, float(i) * deg_to_rad(float(cfg.fan_deg)))
		launch(ev.tip, d, float(cfg.ball_k) / 3.0, Art.flight.bind(0.68))
	cue("mud_out", ev.tip)


func stream_path(line: Dictionary) -> void:
	var hit: Dictionary = line.hit
	if hit.get("fighter") != null:
		touch_body(hit.fighter, hit.part, line.to, line.dir, float(cfg.beam_k))
		if blocked.has(hit.fighter.get_instance_id()):
			return
	var from := ground(line.from)
	var to := ground(line.to)
	if from.is_finite() and to.is_finite() and (not _sweep.is_finite() or to.distance_to(_sweep) > Trace.CELL):
		pool.draw_segment(from, to)
		_sweep = to
		note("lane", to)


func nova() -> void:
	var a := feet_point()
	var r := float(cfg.nova_m)
	_spill(a, r)
	for item: Array in near(a + UP * 0.6, r):
		var p: VoxelPart = item[2]
		touch_body(item[0], p, p.global_position, a.direction_to(p.global_position), float(cfg.ball_k))
	for i in 19:
		var d := flat_aim().rotated(UP, TAU * i / 19.0)
		fling(a + d * 0.32 + UP * 0.16, d * 5.7 + UP * 2.0, 0.114, Art.BLACK, 0.04, 0.87)
	cue("mud_splat", a)


func wall() -> void:
	posts = row(int(cfg.curtain_n), maxf(1.85, spec.radius_m))
	for foot: Vector3 in posts:
		_spill(foot, float(cfg.curtain_m))
	if not posts.is_empty():
		cue("mud_out", posts[posts.size() / 2])


func raise() -> void:
	rise = spot_ahead()
	if rise.is_finite():
		_spill(rise, float(cfg.pool_m))
		cue("mud_out", rise)


func stepped(f: Fighter, at: Vector3) -> void:
	var p := brushes(f, at, float(cfg.rune_m)) if f is Creature else f.head
	if not is_instance_valid(p) or p.severed or p.missing:
		p = leg(f)
	if p != null:
		touch_body(f, p, p.global_position, at.direction_to(p.global_position), float(cfg.ball_k))
	_spill(at, float(cfg.pool_m))


func answer(f: Fighter, p: VoxelPart, at: Vector3) -> void:
	if not f is Creature and is_instance_valid(f.head) and not f.head.missing and not f.head.severed and sees(at, f.head.global_position):
		p = f.head
	touch_body(f, p, p.global_position, at.direction_to(p.global_position), float(cfg.ball_k))


func on_ground(at: Vector3, k: float) -> void:
	_spill(at, float(cfg.pool_m) * sqrt(k / float(cfg.ball_k)))
	_splat(at)


func _splat(at: Vector3) -> void:
	splash(at, UP, 21, 2.86, 0.079, [Art.BLACK, Art.BLACK, Art.BLUE, Art.JADE], 0.17)
	cue("mud_splat", at)


func _spill(at: Vector3, r: float) -> void:
	var floor_ := ground(at)
	if not floor_.is_finite() or not sees(at + UP * 0.087, floor_ + UP * 0.087):
		return
	if not ice.has(floor_):
		pool.pour(floor_, r)
		note("pool", floor_)


func touch_body(f: Fighter, part: VoxelPart, at: Vector3, way: Vector3, k: float) -> void:
	if not targetable(f) or not is_instance_valid(part) or part.missing or part.severed:
		return
	way = flat_aim() if way.is_zero_approx() else way.normalized()
	if warded(f, way, at, "water"):
		return
	var h := blow(f, part, at, way, budget * k, "water")
	if h == null:
		return
	h.set_meta(&"bone_safe", true)
	h.set_meta(&"school_trial", true)
	h.wet = float(cfg.wet_k)
	eats(h, float(cfg.pit_m) * sqrt(k))
	_douse(f, part)
	var d := way.slide(UP).normalized()
	pay_off(f, flat_aim() if d.is_zero_approx() else d, float(cfg.recoil_mps) * clampf(sqrt(spec.power), 0.72, 1.0), Art.stain(), "water")
	_splat(h.point)
	_spill(at, float(cfg.pool_m) * sqrt(k))
	note("stained", part)
	if f is Creature:
		# No screen effect for a beast. The sting breaks one stride.
		if not Knockback.guarded(f):
			f.stagger = maxf(f.stagger, float(cfg.beast_s) * home.room.dazes(f))
	elif is_instance_valid(f.head) and not f.head.severed and not f.head.missing:
		if part == f.head or h.point.distance_to(f.head.global_position) <= float(cfg.face_m) * f.S:
			_face(f)


func _douse(f: Fighter, p: VoxelPart) -> void:
	if not is_instance_valid(p) or p.missing or p.severed or _soaked.has(p):
		return
	_soaked[p] = true
	if is_instance_valid(Matter.current):
		Matter.current.wet_part(p, float(cfg.wet_k))
	if not f is Creature:
		Matter.douse_part(p)
		ClothLayer.soak(f, p, p.global_position, float(cfg.wet_k))


func _face(f: Fighter) -> void:
	if stained.has(f) or Knockback.guarded(f) or home.blinded(f):
		return
	var span := Tuning.f("combo.ink.blind_s") * clampf(spec.power, 0.61, 1.0) * float(home.room.dazes(f))
	if not RuneTrap.claim_control(f, span):
		return
	stained[f] = true
	home.blind(f, span)
	var mark := {"f": f, "born": age, "end": age + span, "token": f.get_meta(&"pair_blind"), "wipe": 0.0, "view": null}
	if home.room.mine(f) and DisplayServer.get_name() != "headless":
		mark.view = Visor.attach(self, span)
	mark.wash_frame = Engine.get_physics_frames()
	faces.append(mark)
	note("ink_face", f)


func offer_rinse(f: Fighter, options: Array) -> void:
	for mark: Dictionary in faces:
		if is_instance_valid(mark.f) and mark.f == f:
			options.append({"tick": mark.wash_frame, "kind": "ink", "remove": _clear.bind(mark, "washed")})


func _clear(mark: Dictionary, why: String) -> void:
	var f: Fighter = mark.f if is_instance_valid(mark.f) else null
	if is_instance_valid(f):
		if f.get_meta(&"pair_blind", -1.0) == mark.token:
			f.remove_meta(&"pair_blind")
		if f.has_meta(&"wipe_ink"):
			f.remove_meta(&"wipe_ink")
	if is_instance_valid(mark.view):
		mark.view.queue_free()
	faces.erase(mark)
	note(why)


func _follow(mark: Dictionary, dt: float) -> void:
	var f: Fighter = mark.f if is_instance_valid(mark.f) else null
	if not is_instance_valid(f) or not f.alive or age >= float(mark.end) or not is_instance_valid(f.head) or f.head.severed:
		_clear(mark, "faded")
		return
	for foot: Vector3 in Growth.feet(f):
		if home.water_floor.wet_at(foot):
			_clear(mark, "washed")
			return
		for other in home._alive():
			if other != self and other.has_method("wet_at") and not other.has_method("hides_trace") and not other.has_method(&"cleanse_one") and other.wet_at(foot):
				_clear(mark, "washed")
				return
	var hand: Caster = home.room.hand(f.slot)
	if is_instance_valid(hand) and is_instance_valid(hand.input) and hand.input.ward_held():
		var side := "L" if hand.wizard.wand_side() == "R" else "R"
		if CastBody.hand_there(hand.wizard, side) and not hand.wizard.hauled.has(side):
			mark.wipe += dt
			var u := float(mark.wipe) / Tuning.f("combo.ink.wipe_s")
			f.set_meta(&"wipe_ink", minf(1.0, u))
			if u >= 1.0:
				_clear(mark, "wiped")
			return
	mark.wipe = 0.0
	if f.has_meta(&"wipe_ink"):
		f.remove_meta(&"wipe_ink")


func _inside(f: Fighter) -> bool:
	if not is_instance_valid(f) or f.in_air() or not f.alive:
		return false
	for p: Vector3 in Growth.feet(f):
		var k := Trace.key_of(p)
		if (pool.has(p) or ice.has(p)) and age >= float(exposed.get(k, 0.0)):
			return true
	return false


func hides_trace(viewer: Wizard, author: Wizard) -> bool:
	return not retired and is_instance_valid(author) and viewer != author and _inside(author.f) \
		and (not is_instance_valid(viewer) or not _inside(viewer.f))


func wet_at(at: Vector3) -> bool:
	return not retired and pool.has(at)


func water(at: Vector3, r: float) -> void:
	for mark: Dictionary in faces.duplicate():
		var f: Fighter = mark.f if is_instance_valid(mark.f) else null
		if is_instance_valid(f) and brushes(f, at, r) != null:
			_clear(mark, "washed")


func cold(at: Vector3, r: float) -> void:
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and p.pos.distance_to(at) <= r + p.radius and not p.has_meta(&"deflected"):
			p.vel = p.vel.rotated(UP, float(cfg.deflect_rad))
			p.set_meta(&"deflected", true)
			note("deflected")
	for k: Vector2i in pool.around(at, r):
		var tile: Dictionary = pool.cells[k]
		tile.t = 0.0
		ice.cells[k] = tile
		pool.cells.erase(k)
		note("black_ice")
	for foot: Vector3 in posts.duplicate():
		if near_flat(at, foot, r):
			posts.erase(foot)
	if rise.is_finite() and near_flat(at, rise, r):
		rise = Vector3.INF


func flame(at: Vector3, r: float) -> void:
	melt(at, r)
	var dry := pool.around(at, r)
	if dry.is_empty():
		return
	for k: Vector2i in dry:
		pool.cells.erase(k)
	splash(at, UP, 11, 1.46, 0.053, [Art.BLACK, Art.DRY])
	note("flaked", dry.size())


func _reveal(k: Vector2i) -> void:
	exposed[k] = age + float(cfg.reveal_s)
	note("exposed", k)


func felt(school: String, at: Vector3, r: float, _energy: float, _from: Vector3) -> void:
	if school == "light":
		for zone in [pool, ice]:
			for k: Vector2i in zone.around(at, r):
				_reveal(k)


func lit_segment(a: Vector3, b: Vector3, width: float, _skin: Fighter) -> void:
	for zone in [pool, ice]:
		for k: Vector2i in zone.cells:
			var p: Vector3 = zone.place(k)
			if p.distance_to(Geometry3D.get_closest_point_to_segment(p, a, b)) <= width + Trace.CELL:
				_reveal(k)


func spark(at: Vector3, r: float) -> void:
	conduct(at, r, -1)


func conduct(at: Vector3, r: float, seat: int) -> void:
	if retired or pool.cells.is_empty():
		return
	var path := pool.network(at, r, float(cfg.chain_m))
	if path.is_empty():
		return
	sparks = path
	arc_time = age
	note("conducted", path.size())
	for f: Fighter in Growth.bodies():
		if not home.can_hit(f) or _charged.has(f) or not pool.feet_in(f, path):
			continue
		var p := leg(f)
		var j := minf(left_for(f), budget * float(cfg.arc_k))
		if p == null or j < 0.05:
			continue
		_charged[f] = true
		var h := blow(f, p, p.global_position, UP, j, "lightning", "burn")
		if h != null:
			h.caster_id = seat
			h.charge_e = 0.31
			h.set_meta(&"bone_safe", true)
			note("arc", f)


func work(dt: float) -> void:
	if retired:
		return
	super(dt)
	pool.grow(dt)
	for k: Vector2i in pool.cells.keys():
		if float(pool.cells[k].t) > float(cfg.ink_s) or ice.cells.has(k):
			pool.cells.erase(k)
	for mark: Dictionary in faces.duplicate():
		_follow(mark, dt)
	for f: Fighter in Growth.bodies():
		if home.can_hit(f) and not f.in_air() and not pool.under(f).is_empty():
			_douse(f, leg(f))
	for foot: Vector3 in posts:
		for hit: Array in near(foot + UP * 1.01, float(cfg.curtain_m)):
			var f: Fighter = hit[0]
			var p: VoxelPart = hit[2] if f is Creature else f.head
			if is_instance_valid(p) and p.global_position.y < foot.y + float(cfg.fall_m) and sees(foot + UP * 0.65, p.global_position):
				touch_body(f, p, p.global_position, flat_aim(), float(cfg.ball_k))
	if rise.is_finite():
		if age > float(cfg.well_s):
			rise = Vector3.INF
		elif age >= _next_well:
			_next_well = age + 0.39
			for hit: Array in near(rise + UP * 1.08, float(cfg.geyser_m)):
				var p: VoxelPart = hit[2]
				if targetable(hit[0]):
					var from := rise + UP * 1.08
					launch(from, from.direction_to(p.global_position), float(cfg.ball_k), Art.flight)
					break


func retire() -> void:
	super()
	pool.cells.clear()
	pool.pours.clear()
	for mark: Dictionary in faces.duplicate():
		_clear(mark, "retired")


func _exit_tree() -> void:
	for mark: Dictionary in faces.duplicate():
		_clear(mark, "faded")
	super()


func hazard(at: Vector3) -> Vector3:
	for p: Vector3 in posts:
		if near_flat(p, at, float(cfg.curtain_m)):
			return p
	return ice.near(at, 0.42)


func paint(out: Array) -> void:
	Art.paint(self, out)
