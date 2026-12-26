extends "res://scripts/duel/pairs/razor.gd"
## Air then Blades. The blades are in the wind from the wand onwards.
## A pressure front and a finite comb of tiny teeth share each body's budget.
const Gale := preload("res://scripts/duel/pairs/gale.gd")
const Lane := preload("res://scripts/duel/pairs/scythe_lane.gd")
const Silk := preload("res://scripts/duel/pairs/scythe_silk.gd")
const Face := preload("res://scripts/duel/pairs/shear_face.gd")
const Breeze := preload("res://scripts/duel/pairs/shear_art.gd")
var wind: Gale
var fabric := Silk.new()
var pending := []
var wisps := []
var throat := {}
var _watch: SolidPieces
var _edges := true
var _last_trim := 0.0
var _payload := 0.0
var _jam := 0.0


func start() -> void:
	wind = Gale.new(self, float(cfg.mps))
	wind.on_body = _caught
	fabric.setup(home, court)
	var edge := float(share.get("blades", 0.0))
	_payload = edge / maxf(0.001, edge + float(share.get("air", 0.0)))
	super()


func release_look() -> Dictionary:
	return {"chunks": [Breeze.WHITE, Breeze.SILVER], "sparks": [Breeze.STRAW], "light": Breeze.STRAW, "n": 17}


func _flash() -> Dictionary:
	return {"kind": "plaster", "colors": [Breeze.WHITE, Breeze.STRAW],
		"size": 0.042, "fill": 0.043, "climb_s": 0.095, "burn_s": 0.06, "linger_s": 0.33, "top": 0.78}


func busy() -> bool:
	return super() or not wind.gusts.is_empty() or not pending.is_empty() or not wisps.is_empty() or not fabric.hems.is_empty()


func _prepare(h: HitEvent) -> void:
	h.can_sever = false
	h.set_meta(&"bone_safe", true)
	h.set_meta(&"pair", "air+blades")
	if h.kind == "blunt":
		h.set_meta(&"crush", float(cfg.crush_m))


func _blow(at: Vector3, d: Vector3, half: float, far: float, duration: float) -> Dictionary:
	var g := wind.blow(at, d, half, far, duration)
	g.armed = true
	g.trim = 0.0
	g.ribs = []
	cue("snow_wind", at)
	cue("stone_whistle", at)
	note("gust", at)
	return g


func bolt() -> void:
	_blow(ev.tip, ev.aim_dir, float(cfg.cone_deg), float(cfg.far_m), float(cfg.blow_s))


func burst() -> void:
	_blow(source.torso.global_position, flat_aim(), 180.0, float(cfg.burst_m), float(cfg.burst_s))


func nova() -> void:
	_blow(source.torso.global_position - UP * 0.16, flat_aim(), 180.0, spec.radius_m, float(cfg.nova_s))


func raise() -> void:
	super()
	if hunt.is_finite():
		_watch = court.solid
		_watch.blade_walls.append(self)


func _exit_tree() -> void:
	if is_instance_valid(_watch):
		_watch.blade_walls.erase(self)
	super()


func _caught(f: Fighter, way: Vector3, k: float, _dt: float, g: Dictionary) -> void:
	if struck.has(f.get_instance_id()):
		return
	var target := skin_at(f, g.from)
	if spec.form == "rune":
		var shin := leg(f)
		if shin != null:
			target = shin.global_position
	_hit_front(f, g.from, target, way, k, g)


func _hit_front(f: Fighter, eye: Vector3, target: Vector3, way: Vector3, k: float, g := {}) -> void:
	if not home.can_hit(f) or struck.has(f.get_instance_id()) or DuelDodge.passing(f):
		return
	# At the centre of a rune the radial gust may be shorter than
	# a centimetre. The impulse scale belongs to k, the blade needs a unit axis.
	way = flat_aim() if way.is_zero_approx() else way.normalized()
	var hit := Face.through(self, eye, target, f)
	if hit.is_empty() and f is Creature:
		# A creature can have a hollow visual skin. Use its nearest exposed
		# collision volume, still clipped by the room's real masonry.
		var p := brushes(f, target, 0.34)
		if p != null and sees(eye, target):
			hit = {"p": p, "at": target, "way": way}
	if hit.is_empty() or warded(f, way, hit.at, "air"):
		return
	var front := blow(f, hit.p, hit.at, way, budget * k * (1.0 - _payload), "air", "blunt")
	if front == null:
		return
	var away := eye.direction_to(target).slide(UP).normalized()
	if away.is_zero_approx():
		away = flat_aim()
	pay_off(f, away, float(cfg.recoil_mps) * k, _flash(), "air")
	f.stagger = maxf(f.stagger, float(cfg.daze_s) * k * float(home.room.dazes(f)))
	note("pressure", hit.at)
	cue("impact_air_body", hit.at)
	if _edges and g.get("armed", true):
		Face.comb(self, f, eye, target, k * _payload, g)


func _tooth(s: Dictionary) -> void:
	if not is_instance_valid(s.f) or not home.can_hit(s.f) or not s.gust.get("armed", true) or not _edges:
		return
	var f: Fighter = s.f
	if DuelDodge.passing(f):
		return
	var hit := Face.through(self, s.eye, s.to, f)
	if hit.is_empty() or warded(f, hit.way, hit.at, "blades"):
		return
	var p: VoxelPart = hit.p
	var at: Vector3 = hit.at
	var dir: Vector3 = hit.way
	if Face.plate(f, p, at, dir, float(cfg.plate_m)):
		splash(at, -dir, 6, 3.7, 0.031, [Breeze.STRAW, Breeze.WHITE], 1.3)
		cue("brand_clang", at)
		note("turned", p)
		return
	_sheet = float(s.turn)
	var h := blow(f, p, at, dir, budget * float(s.power), "blades", "cut")
	if h == null:
		return
	var edge := SpellHits.edge_of(h)
	if not f is Creature:
		var cells := ClothLayer.sweep(f, at - dir * 0.21, at + dir * 0.012, float(cfg.cloth_m), "cut", 0.0, edge)
		if cells > 0:
			note("threads", cells)
	floss(at, dir)
	note("slivers", int(told.get("slivers", 0)) + 1)


func floss(at: Vector3, dir: Vector3) -> void:
	wisps.append({"at": at, "dir": dir, "born": age})
	if wisps.size() > 21:
		wisps.pop_front()


func _snag(h: HitEvent, sleeve: VoxelPart) -> void:
	if coat <= 0.0 or not is_instance_valid(sleeve):
		return
	var at := sleeve.global_position
	for f: Fighter in others():
		if f.slot == h.caster_id:
			_nick(f, at)
			break
	if coat > 0.0:
		# A long-range blow sheds a few teeth, never hits the remote owner.
		floss(at, -h.velocity.normalized())
		note("shed", at)


func _nick(f: Fighter, at: Vector3) -> void:
	var p := Lips.hand(f, at) if not f is Creature else brushes(f, at, float(cfg.reach_m))
	if p == null or at.distance_to(p.global_position) > float(cfg.reach_m) or not sees(at, p.global_position):
		return
	coat = 0.0
	var d := at.direction_to(p.global_position)
	if not Face.plate(f, p, p.global_position, d, float(cfg.plate_m)):
		_slice(f, p, p.global_position, d, _payload)
		floss(p.global_position, d)
	note("burst_coat", at)


func work(dt: float) -> void:
	fabric.step(dt)
	for w: Dictionary in wisps.duplicate():
		if age - float(w.born) >= float(cfg.shred_s):
			wisps.erase(w)
	for s: Dictionary in pending.duplicate():
		if age >= float(s.due):
			pending.erase(s)
			_tooth(s)
	if retired or age > spec.duration_s:
		hunt = Vector3.INF
		posts.clear()
	if coat > 0.0 and source.grabbed_by is Fighter:
		_nick(source.grabbed_by as Fighter, source.torso.global_position)
	var ray := stream(dt)
	if not ray.is_empty() and age >= _jam:
		if throat.is_empty():
			throat = _blow(ray.from, ray.dir, float(cfg.beam_deg), float(cfg.beam_m), spec.duration_s)
		throat.from = ray.from
		throat.dir = ray.dir
	elif not throat.is_empty():
		wind.still(throat)
		throat = {}
	var f := sprung()
	if f != null:
		var at: Vector3 = trap.at + UP * 0.12
		var g := _blow(at, UP, 180.0, float(trap.r) + 0.45, float(cfg.blow_s))
		var p := leg(f)
		if p != null and sees(at, p.global_position):
			_hit_front(f, at, p.global_position, (UP + at.direction_to(p.global_position) * 0.38).normalized(), 1.0, g)
		trap.clear()
	wind.step(dt)
	if age >= _last_trim:
		_last_trim = age + float(cfg.trim_s)
		for g: Dictionary in wind.gusts:
			_trim(g)
		if not posts.is_empty():
			_curtain()
		if hunt.is_finite() and age >= float(cfg.devil_rise_s):
			_devil()


func _curtain() -> void:
	var d := flat_aim()
	for f: Fighter in others():
		if struck.has(f.get_instance_id()):
			continue
		for base: Vector3 in posts:
			var mid := base + UP * 0.93
			if flat_gap(f, base) > float(cfg.wall_half_m):
				continue
			var at := skin_at(f, mid)
			if absf(at.y - mid.y) > float(cfg.wall_high_m) * 0.5:
				continue
			var way := d if d.dot(at - mid) >= 0.0 else -d
			_hit_front(f, mid - way * 0.65, at, way, 1.0)
			break


func _devil() -> void:
	var pivot := hunt + UP * 0.87
	for entry: Array in near(pivot, float(cfg.devil_m)):
		var f: Fighter = entry[0]
		var at := skin_at(f, pivot)
		var d := pivot.direction_to(at).slide(UP).normalized()
		d = flat_aim() if d.is_zero_approx() else d
		_hit_front(f, pivot - d * 0.5, at, (d + d.cross(UP) * 0.38).normalized(), 1.0)


func _trim(g: Dictionary) -> void:
	var head := wind.head(g)
	if not g.ring and (g.ribs.is_empty() or spec.form == "beam"):
		Breeze.sights(self, g)
	if not g.armed or head < 0.03:
		return
	var origin: Vector3 = g.from
	var start := float(g.trim) if spec.form != "beam" else 0.0
	g.trim = head
	if head - start < 0.01:
		return
	if g.ring:
		var v := flat_aim() * head
		var band := Lane.new(origin - v, origin + v, head, 0.48, origin)
		band.flat = true
		band.inner = start
		band.outer = head
		fabric.cut(self, band)
	else:
		# Widen with distance from the wand. Re-use the actual cloth and
		# cord intersections, with a different path from the level Scythe.
		var divisions := maxi(1, ceili((head - start) / 1.3))
		for i in divisions:
			var a := lerpf(start, head, float(i) / divisions)
			var b := lerpf(start, head, float(i + 1) / divisions)
			var width := maxf(0.07, tan(float(g.half)) * (a + b) * 0.5)
			var lane := Lane.new(origin + g.dir * a, origin + g.dir * b, width, minf(width * 0.58, 0.63), origin)
			fabric.cut(self, lane)


## A standing blade-devil clips the actual projectile segment, including a
## step whose two endpoints are both outside it. Stone and ice get through.
func cross_piece(p: SolidPieces.Piece, motion: Vector3) -> Dictionary:
	if not hunt.is_finite() or age < float(cfg.devil_rise_s) or not _edges or retired or motion.is_zero_approx():
		return {}
	if p.energy and p.school not in ["earth", "ice"]:
		return {}
	var base := p.pos - hunt
	var start := base.slide(UP)
	var v := motion.slide(UP)
	var r := float(cfg.devil_m) + p.radius
	var first := 0.0
	var last := 1.0
	if v.length_squared() > 0.000001:
		var near := -start.dot(v) / v.length_squared()
		var d := (start + v * near).length_squared()
		if d > r * r:
			return {}
		var gap := sqrt((r * r - d) / v.length_squared())
		first = maxf(first, near - gap)
		last = minf(last, near + gap)
	elif start.length() > r:
		return {}
	if absf(motion.y) > 0.000001:
		var t0 := -base.y / motion.y
		var t1 := (float(cfg.devil_top_m) - base.y) / motion.y
		first = maxf(first, minf(t0, t1))
		last = minf(last, maxf(t0, t1))
	elif base.y < 0.0 or base.y > float(cfg.devil_top_m):
		return {}
	if first > last:
		return {}
	var at := p.pos + motion * first
	if not sees(hunt + UP * 0.92, at):
		return {}
	return {"curtain": self, "fraction": first, "at": at}


func intercept(p: SolidPieces.Piece, cut: Dictionary) -> bool:
	if not _edges or not hunt.is_finite():
		return false
	if p.school in ["earth", "ice"] or p.mat.begins_with("stone") or p.mat.begins_with("ice"):
		_break_devil(p.school == "earth" or p.mat.begins_with("stone"), cut.at)
		return false
	var out := -p.vel.normalized()
	_watch.cut_at_curtain(p, cut.at, out)
	floss(cut.at, out)
	note("shredded", cut.at)
	cue("impact_blades_body", cut.at)
	return true


func _break_devil(earth: bool, at: Vector3) -> void:
	_edges = false
	if earth:
		hunt = Vector3.INF
	note("stopped" if earth else "bare", at)
	splash(at, UP, 16, 2.8, 0.051, [Breeze.STRAW, Breeze.SILVER])
	cue("brand_clang", at)


func felt(school: String, at: Vector3, r: float, _energy: float, _from: Vector3) -> void:
	if school not in ["earth", "ice"]:
		return
	var earth := school == "earth"
	for g: Dictionary in wind.gusts.duplicate():
		var d: Vector3 = at - g.from
		var near := clampf(d.length(), wind.tail(g), wind.head(g))
		var axis: Vector3 = g.dir
		var width := tan(float(g.half)) * near
		if g.ring:
			axis = d.slide(UP).normalized()
			width = 0.28
		if (d - axis * near).length() > r + width or not sees(g.from, at):
			continue
		g.armed = false
		if earth:
			wind.gusts.erase(g)
		if g == throat:
			throat = {}
			_jam = age + 0.36
			if not earth:
				wind.still(g)
		note("stopped" if earth else "bare", at)
		splash(at, UP, 11, 2.85, 0.051, [Breeze.STRAW, Breeze.SILVER])
		cue("brand_clang", at)
	if hunt.is_finite() and at.distance_to(hunt + UP) <= float(cfg.devil_m) + r and sees(hunt + UP, at):
		_break_devil(earth, at)
	if not trap.is_empty() and at.distance_to(trap.at) <= r:
		trap.clear()
		note("buried", at)
	for point: Vector3 in posts.duplicate():
		if at.distance_to(point + UP) <= r + 0.45:
			posts.erase(point)
			note("gap", point)


func hazard(at: Vector3) -> Vector3:
	if hunt.is_finite() and near_flat(hunt, at, float(cfg.devil_m)):
		return hunt
	return super(at)


func paint(out: Array) -> void:
	Breeze.paint(self, out)


func glows() -> Array:
	return []
