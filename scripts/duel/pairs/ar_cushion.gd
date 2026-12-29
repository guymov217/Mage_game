extends "res://scripts/duel/pairs/pressure_gauge.gd"
## Life first. The seed, never its victim, takes the size step.
const PodArt := preload("res://scripts/duel/pairs/ar_cushion_art.gd")
var caught := {}
var capacity := 0
var ray_growth := 0.0
var padding := false


func start() -> void:
	court.solid.blade_walls.append(self)
	capacity = int(cfg.catches)
	super()
	_check_scales = true
	court.hits.landed.connect(_measure_reply)
	var spells := court.get_node_or_null("DuelSpells") as DuelSpells
	if spells != null:
		spells.released.connect(_read_size)


func _read_size(event: CastEvent, effects: Array) -> void:
	if retired or event.spec.subject != "size" or event.spec.form != "bolt" or event.spec.backfire or not home.room.paid(event):
		return
	if event.spec.polarity == RecognitionResult.Polarity.REVERSED:
		var lab: Node = home.lab()
		if lab != null:
			var p: SolidPieces.Piece = lab.last_body
			if p != null and p.school == "size" and p.caster == event.caster.f and p.age == 0.0 and p.pos.is_equal_approx(event.tip):
				p.set_meta(&"ar_pinch", true)
		for fx in effects:
			if fx is SpellFx and fx.piece is SolidPieces.Piece:
				fx.piece.set_meta(&"ar_pinch", true)


func release_look() -> Dictionary:
	return PodArt.release()


func burst() -> void:
	_send(ev.aim_dir, 1.0 / 3.0)
	for side: int in [-1, 1]:
		var fan := flat_aim().rotated(UP, side * deg_to_rad(float(cfg.burst_deg)))
		var foot := ground(ev.tip + fan * float(cfg.fan_m))
		_send(ev.tip.direction_to(foot) if foot.is_finite() else fan, 1.0 / 3.0)


func _send(dir: Vector3, part: float) -> void:
	var p := throw_body("life", budget * part, _arrive, PodArt.seed, ev.tip, dir, float(cfg.speed_mps))
	if p != null:
		p.hits = p.bounces + 1
		p.kind = "blunt"
		p.can_sever = false
		p.radius = float(cfg.bolt_m)
		p.half = Vector3.ZERO
		p.clash_r = p.radius
		p.g = 0.0
		p.g_after = 0.0
		note("launched", p.id)


func _arrive(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if retired or not _original_body(p) or not hit.get("first", false) or hit.get("curtain", false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit or hit.get("ward", false):
		note("ward")
	elif is_instance_valid(hit.get("fighter")):
		_impact(hit.fighter, hit.part, hit.at, hit.dir, 1.0 if spec.form == "bolt" else 0.58, false)
	else:
		_plant(hit.at + hit.normal * 0.09)


func _plant(at: Vector3) -> void:
	var floor_at := ground(at)
	if floor_at.is_finite() and sees(at, floor_at + UP * 0.12):
		_point(floor_at, float(cfg.wall_m), 0.0)


func _drive_pressure(f: Fighter, _p: VoxelPart, at: Vector3, flat: Vector3, _k: float, push: float) -> void:
	# Called only on the matching HitQueue or director receipt.
	if spec.form in ["bolt", "burst", "beam"]:
		_plant(at)
	if spec.form == "imbue":
		note("returned", f.get_instance_id())
	note("pressure", f.get_instance_id())
	pay_off(f, flat, push * minf(1.0, sqrt(spec.power)) / maxf(0.1, Tuning.f("knockback.gain_hit")), PodArt.pay(), "life")


func beam() -> void:
	held = 0.0
	cue("bubble_in", ev.tip)


func _lane(dt: float) -> void:
	jet = stream(dt)
	if jet.is_empty():
		return
	if not _sampled and not jet.hit.is_empty():
		_sampled = true
		if is_instance_valid(jet.hit.get("fighter")):
			_impact(jet.hit.fighter, jet.hit.part, jet.to, jet.dir, 0.88, false)
		else:
			_plant(jet.to - jet.dir * 0.08)
	if not fields.is_empty():
		var q: Dictionary = fields[0]
		var near := Geometry3D.get_closest_point_to_segment(q.mid, jet.from, jet.to)
		if _inside(q, near, 0.05):
			ray_growth = minf(1.0, ray_growth + dt / float(cfg.ray_s))


func nova() -> void:
	for at: Vector3 in ring(int(cfg.ring_n), float(cfg.ring_m)):
		_point(at, float(cfg.nova_m), 0.78, 0.12)


func _stepper() -> void:
	var f := sprung(true)
	if not is_instance_valid(f) or not eligible(f) or not sees(trap.at + UP * 0.17, f.torso.global_position):
		return
	var at := f.torso.global_position
	var behind := ground(at + flat_aim() * float(cfg.behind_m))
	if not behind.is_finite() or not sees(at, behind + UP * 0.5):
		return
	_point(behind, float(cfg.rune_m), 0.87, 0.0, f.get_instance_id())
	trap.clear()


func imbue() -> void:
	set_coat(_shed)
	cue("root_creep", ev.tip)


func _shed(h: HitEvent, p: VoxelPart) -> void:
	super(h, p)
	if coat <= 0.0 and not _reply.is_empty():
		padding = true


func _answer() -> void:
	if padding:
		padding = false
		_brake(source, source.torso.linear_velocity, feet_point())
	super()


func _open(q: Dictionary) -> void:
	q.t = age
	q["end"] = age + float(cfg.zone_s)
	q["small"] = reverse
	q["dent"] = -10.0
	q["axis"] = flat_aim()
	q["spent"] = false
	fields.append(q)
	_shape(q)
	if fields.size() == 1:
		cue("bubble_out", q.at)
	note("inflated", q.at)


func _shape(q: Dictionary) -> void:
	var k := lerpf(0.13, 1.0, smoothstep(0.0, float(cfg.inflate_s), age - float(q.t)))
	if spec.form == "beam":
		k *= lerpf(0.71, 1.46, ray_growth)
	if q.small:
		k *= float(cfg.shrink_k)
	var h := Tuning.f("combo.life_size.pod_m") * 0.5 * k
	if spec.form == "raise":
		h *= float(cfg.tall_k)
	q.radius = float(q.r) * k
	q["ext"] = Vector3(q.radius, h, q.radius)
	q["mid"] = q.at + UP * h


func _inside(q: Dictionary, at: Vector3, margin: float) -> bool:
	return ((at - q.mid) / (q.ext + Vector3.ONE * margin)).length_squared() <= 1.0 and sees(q.mid, at)


func refresh(q: Dictionary, _dt: float, read: bool) -> void:
	_shape(q)
	if q.spent or not read or float(q.k) <= 0.0 or age - float(q.t) > float(cfg.inflate_s) + float(cfg.arm_s):
		return
	for f: Fighter in others():
		if not eligible(f, q.single) or struck.has(f.get_instance_id()):
			continue
		var p := brushes(f, q.mid, maxf(q.radius, q.ext.y) + 0.6) if f is Creature else f.torso
		if not is_instance_valid(p):
			continue
		var at := p.to_global(p.to_local(q.mid).clamp(-p.half_ext, p.half_ext))
		if _inside(q, at, 0.0):
			var d := at - source.torso.global_position
			_impact(f, p, at, d, q.k, false)


func _dent(q: Dictionary, v: Vector3) -> void:
	q.dent = age
	q.axis = v.normalized()
	capacity -= 1
	q.spent = q.small or capacity <= 0
	cue("bubble_in", q.mid)
	splash(q.mid - q.axis * q.radius, -q.axis, 9, 2.0, 0.065, PodArt.INK, 0.6)
	if capacity <= 0 or q.small:
		for other: Dictionary in fields:
			if capacity <= 0 or other == q:
				other.spent = true
				other.end = minf(other.end, age + 0.58)


func _brake(f: Fighter, v: Vector3, at: Vector3) -> void:
	if v.length() < float(cfg.catch_mps) or caught.has(f.get_instance_id()):
		return
	var axis := v.normalized()
	for limb: VoxelPart in f.parts:
		if is_instance_valid(limb) and not limb.freeze and not limb.severed and not limb.missing:
			var speed := maxf(0.0, limb.linear_velocity.dot(axis))
			limb.linear_velocity -= axis * speed * (1.0 + float(cfg.return_k))
	if f.reel_t > 0.0:
		f.reel_v = f.reel_v.slide(axis)
	# A sudden speed loss normally triggers landing damage on the next
	# flight tick. Consume that landing here, leaving CCD cleanup to it.
	if is_instance_valid(Knockback.current):
		var flight: Dictionary = Knockback.current.flights.get(f.get_instance_id(), {})
		if not flight.is_empty() and flight.f == f:
			flight.landed = true
			flight.vy0 = 0.0
			flight.v = f.torso.linear_velocity
	caught[f.get_instance_id()] = true
	note("saved", f.get_instance_id())
	cue("impact_floor", at)


# SolidPieces clips this motion at the nearest solid hit, then sorts all
# curtain intersections. Solve the entry point in the pod's unit sphere.
func _candidate(p: SolidPieces.Piece) -> bool:
	if retired or not home.live() or capacity <= 0 or p.state != SolidPieces.FLY or p.has_meta(&"catcher_hold"):
		return false
	return p.school in ["earth", "fire", "blades"] or p.kind == "cut" or (p.school == "size" and p.get_meta(&"ar_pinch", false))


func cross_piece(p: SolidPieces.Piece, motion: Vector3) -> Dictionary:
	if fields.is_empty() or not _candidate(p) or motion.is_zero_approx():
		return {}
	var best := {}
	for q: Dictionary in fields:
		if q.spent:
			continue
		var ext: Vector3 = q.ext + Vector3.ONE * p.radius
		var rel: Vector3 = (p.pos - q.mid) / ext
		var travel := motion / ext
		var a := travel.length_squared()
		var b := rel.dot(travel)
		var c := rel.length_squared() - 1.0
		var disc := b*b - a*c
		if disc < 0.0 or b >= 0.0 or a <= 0.0:
			continue
		var u := maxf(0.0, (-b - sqrt(disc)) / a)
		if u > 1.0 or u >= float(best.get("fraction", 2.0)):
			continue
		var at := p.pos + motion * u
		if sees(q.mid, at):
			best = {"fraction":u, "at":at, "curtain":self, "pod":q, "start":p.pos, "piece":p.id}
	return best


func intercept(p: SolidPieces.Piece, cut: Dictionary) -> bool:
	if not _candidate(p) or cut.get("curtain") != self or p.id != cut.piece or p.pos != cut.start or not fields.has(cut.pod):
		return false
	var q: Dictionary = cut.pod
	if q.spent or not _inside(q, cut.at, p.radius + 0.00001):
		return false
	var v := p.vel
	p.pos = cut.at
	p.vel = Vector3.ZERO
	p.state = SolidPieces.GONE
	if p.school == "fire" or p.kind == "cut" or p.school == "blades":
		_split(q, p.school == "fire")
	elif p.school == "size":
		_shrink(q)
	else:
		_dent(q, v)
		note("stone", p.id)
	return true


func stop_all() -> void:
	if is_instance_valid(court):
		var spells := court.get_node_or_null("DuelSpells") as DuelSpells
		if spells != null and spells.released.is_connected(_read_size):
			spells.released.disconnect(_read_size)
	if is_instance_valid(court) and is_instance_valid(court.solid):
		court.solid.blade_walls.erase(self)
	caught.clear()


# Rigid mix objects query blade-only cuts on the same list.
func crossing(_start: Vector3, _motion: Vector3, _kind: String, _reach := 0.0) -> Dictionary:
	return {}


func upkeep(_dt: float) -> void:
	if fields.is_empty():
		return
	var bodies := Growth.bodies()
	for q: Dictionary in fields.duplicate():
		if q.spent or capacity <= 0:
			continue
		for f: Fighter in bodies:
			if f is Creature or not home.can_hit(f) or caught.has(f.get_instance_id()) or f.torso.freeze:
				continue
			var v := f.torso.linear_velocity
			if v.length() < float(cfg.catch_mps) or (not f.in_air() and f.state != "down" and f.reel_t <= 0.0):
				continue
			var at := f.torso.global_position
			if v.dot(q.mid - at) > 0.0 and _inside(q, at, 0.12):
				_brake(f, v, at)
				_dent(q, v)
				break


func _shrink(q: Dictionary) -> void:
	q.small = true
	if q.dent >= 0.0:
		q.spent = true
		q.end = minf(q.end, age + 0.58)
	_shape(q)
	cue("bubble_in", q.mid)
	note("shrunk")


func _split(q: Dictionary, burn: bool) -> void:
	cue("root_snap" if not burn else "bubble_pop", q.mid)
	splash(q.mid, UP, 22, 3.6, 0.11, [Color("d46227"), Color("533223")] if burn else PodArt.INK, 0.7)
	if burn:
		home.scar.smoke(q.mid, q.radius, 0.7)
	finish(q)
	note("burned" if burn else "cut")


func flame(at: Vector3, r: float) -> void:
	for q: Dictionary in fields.duplicate():
		if _inside(q, at, r):
			_split(q, true)


func blade(a: Vector3, b: Vector3, r: float) -> void:
	for q: Dictionary in fields.duplicate():
		if _inside(q, Geometry3D.get_closest_point_to_segment(q.mid, a, b) if a != b else a, r):
			_split(q, false)


func paint(out: Array) -> void:
	PodArt.paint(self, out)
