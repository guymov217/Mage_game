extends "res://scripts/duel/pairs/hammer_throw.gd"
## Steel supplies the crater and the real weight. The mint blast spends its
## momentum close to the floor. No swinging hand or magnetic armour pull.

const Slide := preload("res://scripts/duel/pairs/ram_slide.gd")
const Ram := preload("res://scripts/duel/pairs/low_ram_art.gd")
var slides := []
var tracks := []
var blasts := []
var _closed := false
var _grappler := 0


func release_look() -> Dictionary:
	return {"chunks": Ram.IRON, "sparks": Ram.FOAM, "light": Ram.FOAM[1], "n": 14, "shape": "block"}


func _launch_slug(a: Vector3, d: Vector3, k: float, speed_: float) -> void:
	var p := throw_body("metal", budget * k, _hit.bind(k), Ram.jet, a, d, speed_)
	if p == null:
		return
	p.hits = p.bounces + 1
	p.can_sever = false
	p.kind = "blunt"
	p.g = 0.0
	p.g_after = 0.0
	p.mass_kg = float(cfg.iron_kg) * k
	p.p0 = p.mass_kg * p.vel.length()
	p.set_meta(&"iron_edge", true)
	p.set_meta(&"ram_origin", a)


func _send(d: Vector3, k: float) -> void:
	_launch_slug(ev.tip, d, k, float(cfg.speed_mps))


func _shed(h: HitEvent, p: VoxelPart) -> void:
	if retired or coat <= 0.0 or not is_instance_valid(p):
		return
	coat = 0.0
	note("shed", p.global_position)
	if h.school != "lightning":
		_answer = coat_hit(h, p.global_position)
	if h.school == "earth":
		_closed = true


func _sleeve() -> void:
	if coat > 0.0 and is_instance_valid(source.grabbed_by):
		var holder := source.grabbed_by as Fighter
		if holder != null:
			coat = 0.0
			_answer = coat_grab(holder, source.torso.global_position)
			_grappler = holder.get_instance_id()
			note("shed")
	if _answer.is_empty():
		return
	var token := _answer
	_answer = {}
	if not source.alive:
		return
	var a: Vector3 = token.at
	for f: Fighter in others():
		if not coat_from(f, token):
			continue
		var p := brushes(f, a, float(cfg.parry_m))
		if p != null:
			var at := p.to_global(p.to_local(a).clamp(-p.half_ext, p.half_ext))
			if sees(a, at):
				var d := a.direction_to(at)
				_pin(f, p, at, d if not d.is_zero_approx() else flat_aim(), 1.0)
		break


func _posts() -> void:
	if spec.form != "raise":
		super()
		return
	if age > spec.duration_s:
		fist.clear()
		return
	if age < _next or fist.is_empty():
		return
	var a: Vector3 = fist.at
	_next = age + float(cfg.rack_s)
	for item: Array in near(a, float(cfg.rod_m)):
		var f: Fighter = item[0]
		if not _valid(f):
			continue
		var end := skin_at(f, a)
		if not sees(a, end):
			continue
		var d := a.direction_to(end)
		if a.distance_to(end) < 0.27:
			_pin(f, item[2], end, flat_aim(), 1.0)
		else:
			_launch_slug(a, d, 1.0, float(cfg.rush_mps))
		cue("brand_out", a)
		note("ram", a)
		fist.clear()
		return


func _valid(f: Fighter) -> bool:
	if not is_instance_valid(f) or not home.can_hit(f) or f == source or DuelDodge.passing(f):
		return false
	if f is Creature:
		return not _allied_summon(f)
	return not friend(f)


func _pin(f: Fighter, p: VoxelPart, at: Vector3, dir: Vector3, k: float) -> void:
	if not _valid(f) or not is_instance_valid(p) or p.missing or p.severed:
		return
	var id := f.get_instance_id()
	var fresh := not struck.has(id)
	if not fresh and spec.form not in ["beam", "burst"]:
		return
	var d := dir.slide(UP).normalized()
	if spec.form == "rune":
		d = flat_aim().cross(UP)
	elif d.is_zero_approx():
		d = flat_aim()
	if warded(f, d, at, "metal"):
		return
	var tilt := minf(deg_to_rad(Tuning.f("combo.skid.max_angle_deg")), 0.073)
	var low := d * cos(tilt) + UP * sin(tilt)
	var amount := budget * float(cfg.hit_k) * k
	var h := blow(f, p, at, low, amount, "metal")
	if h == null:
		return
	h.set_meta(&"school_trial", true)
	h.set_meta(&"mark_motion", "metal")
	if spec.form in ["beam", "rune"] or k < 0.78 or p == f.torso or p == f.head:
		h.set_meta(&"bone_safe", true)
	eats(h, float(cfg.pit_m) * maxf(0.51, sqrt(k)))
	cue("brand_clang", h.point)
	if not fresh:
		if spec.form == "beam" and not _closed:
			for q: Dictionary in slides:
				if q.f == f:
					q.d = d
					q.speed = minf(Slide.speed(self), float(q.speed) + 0.19)
		return
	var normal := p.global_position.direction_to(h.point)
	var link := Lodged.new(f, p, h.point, normal if not normal.is_zero_approx() else -d)
	slugs.append({"link": link, "k": k, "until": age + Tuning.f("metal.lodge_s"), "at": h.point, "direction": low,
		"start": age, "spin": {}, "spent": true, "located": false, "entry": Knockback.com_velocity(f).slide(UP)})
	note("lodged", p)
	note("pressure", id)
	if spec.form == "imbue":
		note("returned", id)
		if _grappler == id and source.grabbed_by == f and f.holding is Dictionary:
			var hold_: Dictionary = f.holding
			if hold_.has_all(["limb", "joint", "target", "extra"]) and hold_.target is Dictionary and hold_.target.get("f") == source:
				Social.new(court).let_go(f)
	var blast := 0.0 if _closed else Tuning.f("combo.payload_share") * Tuning.f("spell.payload_push_blast")
	var weight := 1.0 if spec.form == "beam" else k
	var force := float(cfg.recoil_mps) * clampf(sqrt(spec.power * weight), 0.72, 1.0)
	var speed_ := minf(Slide.speed(self), force * (1.0 + blast))
	if not _closed:
		Slide.start(self, f, d, weight)
		blasts.append({"at": h.point, "d": d, "t": age})
		splash(h.point, d, 13, 3.82, 0.073, Ram.FOAM, 0.61)
		cue("snow_wind", h.point)
	pay_off(f, low, speed_ / maxf(0.1, Tuning.f("knockback.gain_hit")), Ram.print_of(), "metal")
	note("low", low)


func _shed_slug(q: Dictionary, why: String) -> void:
	if why == "unseated":
		for slide: Dictionary in slides.duplicate():
			if slide.f == q.link.f:
				Slide.release(self, slide, "scattered")
	super(q, why)


func work(dt: float) -> void:
	if retired:
		return
	if not is_instance_valid(source) or not source.alive or not home.live():
		retire()
		return
	if spec.form == "burst":
		for p: SolidPieces.Piece in thrown:
			if p.in_flight() and p.pos.distance_to(p.get_meta(&"ram_origin")) > float(cfg.burst_m):
				p.state = SolidPieces.GONE
	for slug: Dictionary in slugs.duplicate():
		if _allied_summon(slug.link.f):
			_shed_slug(slug, "spent_iron")
	super(dt)
	for q: Dictionary in slides.duplicate():
		if _allied_summon(q.f):
			Slide.release(self, q, "")
		else:
			Slide.step(self, q, dt)
	tracks = tracks.filter(func(q): return age - float(q.t) < float(cfg.smear_s))
	blasts = blasts.filter(func(q): return age - float(q.t) < 0.38)


func felt(school: String, at: Vector3, r: float, energy: float, from: Vector3) -> void:
	if retired:
		return
	if school == "lightning":
		super(school, at, r, energy, from)
	if school != "earth":
		return
	for q: Dictionary in slides.duplicate():
		if is_instance_valid(q.f) and is_instance_valid(q.f.torso) and near_flat(at, q.f.torso.global_position, r + 0.16) and sees(at + UP * 0.04, q.f.torso.global_position):
			Slide.anchor(self, q)
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and p.pos.distance_to(at) <= r:
			_closed = true
	if not trap.is_empty() and at.distance_to(trap.at) < r:
		_closed = true
	if not fist.is_empty() and near_flat(at, fist.at, r):
		_closed = true
	if coat > 0.0 and at.distance_to(source.torso.global_position) < r:
		_closed = true
	for entry: Dictionary in rack:
		if near_flat(at, entry.at, r):
			_closed = true
	if _closed:
		note("grounded", at)


func busy() -> bool:
	return super() or not slides.is_empty() or not tracks.is_empty() or not blasts.is_empty()


func _clear_ram() -> void:
	for q: Dictionary in slides.duplicate():
		Slide.release(self, q, "")
	slugs.clear()
	rack.clear()
	fist.clear()
	_answer.clear()
	tracks.clear()
	blasts.clear()
	ray.clear()
	coat = 0.0
	trap.clear()
	held = -1.0
	_pending = false
	for p: SolidPieces.Piece in thrown:
		if p.in_flight():
			p.state = SolidPieces.GONE


func retire() -> void:
	super()
	_clear_ram()


func _exit_tree() -> void:
	_clear_ram()
	super()


func paint(out: Array) -> void:
	Ram.paint(self, out)


func glows() -> Array:
	if not blasts.is_empty():
		return [{"at": blasts[0].at, "c": Ram.FOAM[1], "r": 2.71, "e": 0.88}]
	if not fist.is_empty():
		return [{"at": fist.at, "c": Ram.IRON[1], "r": 2.9, "e": 0.71}]
	return []
