extends "res://scripts/duel/pairs/loom_wisp.gd"
## A veil with lightning trapped in its folds. The first shadow spends
## the pressure share. Only connected mist earns a weaker secondary arc.
const Ground := preload("res://scripts/duel/pairs/ground_arc.gd")
const Circuit := preload("res://scripts/duel/pairs/cloud_circuit.gd")
const Weave := preload("res://scripts/duel/pairs/lab_weave.gd")
var wire: Node
var sparks := []
var _grounded := false
var _linking := false
var _lab_contact := false
var _lab_route := {}


func start() -> void:
	add_to_group(&"pair_conceals_trace")
	super()


func busy() -> bool:
	return super() or not sparks.is_empty()


func _launched(p: SolidPieces.Piece) -> void:
	wire = Weave.begin(self, p)
	if is_instance_valid(wire):
		var bounds: Dictionary = wire.lab.cfg
		var speed := clampf(spec.speed_mps, float(bounds.speed_min), float(bounds.speed_max))
		p.vel = p.vel.normalized() * speed
		p.mass_kg = budget / maxf(1.0, speed)


func _arrived(p: SolidPieces.Piece, hit: Dictionary, k: float) -> void:
	if p.caster != source or p.cast != cast_id or p.ward_hit or hit.get("ward", false) or p.has_meta(&"catcher_hold"):
		super(p, hit, k)
		return
	if not retired and is_instance_valid(wire) and hit.get("first", false) and not hit.get("curtain", false):
		var f: Fighter = hit.get("fighter")
		var at: Vector3 = hit.at + hit.normal * 0.045
		var way: Vector3 = hit.dir
		if not _grounded and (f == null or (targetable(f) and not DuelWard.covers(f, way))) and not Ground.stop(court, ev.tip, at).is_finite():
			if hit.body:
				_lab_route = {"piece":p, "hit":hit.duplicate(), "track":wire.reserve(p)}
			else:
				var previous: Dictionary = wire.last
				wire.resolve(p, hit, way, clampf(spec.power * k, 0.0, 1.0))
				_lab_contact = not is_same(previous, wire.last)
	super(p, hit, k)


func plume(q: Dictionary) -> void:
	var active: bool = q.kind in ["wall", "raise", "burst", "nova", "coat"] or (q.kind == "touch" and spec.form == "rune")
	q["conducting"] = active and not _grounded
	if not active:
		q.end = age + 0.29
		q.r = 0.52
	elif q.kind == "burst":
		q.at += flat_aim() * float(q.r) * 0.43
		q.r *= 0.68
		q.end = age + 0.88
	elif q.kind == "nova":
		q.end = age + 0.84


func charged_mist(q: Dictionary, p: Vector3) -> bool:
	return q.alive and q.conducting and age >= float(q.armed) and age < float(q.end) and p.distance_to(q.at) < float(q.r) and sees(q.at, p)


func obscures(a: Vector3, b: Vector3) -> bool:
	for q: Dictionary in mounts:
		var p := Geometry3D.get_closest_point_to_segment(q.at, a, b)
		if charged_mist(q, p):
			return true
	return false


func hides_trace(viewer: Wizard, author: Wizard) -> bool:
	return is_instance_valid(viewer) and is_instance_valid(author) and viewer != author and obscures(author.tip(), author.tip() + UP * 0.003)


func _rider(f: Fighter, p: VoxelPart, _h: HitEvent, at: Vector3, k: float) -> void:
	if _grounded:
		return
	var root := ev.tip
	if spec.form in ["wall", "rune", "raise"]:
		root = at - UP * 0.89
	var rod := Ground.stop(court, root, at)
	if rod.is_finite():
		_drain(rod)
		return
	_lab_contact = false
	if not _lab_route.is_empty() and is_instance_valid(wire) and _lab_route.hit.fighter == f:
		var previous: Dictionary = wire.last
		var hit: Dictionary = _lab_route.hit
		hit.part = p
		hit.at = at
		wire.resolve_reserved(_lab_route.piece, hit, hit.dir, clampf(spec.power * k, 0.0, 1.0), _lab_route.track)
		_lab_contact = not is_same(previous, wire.last)
		_lab_route.clear()
	if not _lab_contact:
		_limp(f, p, k)
	else:
		# The lab thread owns its one control and its real surface charge.
		if wire.last.get("via") == "limp":
			note("limp", f.get_instance_id())
	_flash(at - UP * 0.41, at + UP * 0.46)


func _limp(f: Fighter, p: VoxelPart, k: float) -> void:
	var rev := Tuning.f("combo.payload_share") * clampf(k * spec.power, 0.18, 1.0)
	if not f is Creature:
		court.matter.add_part(p, "charge", rev)
	var span := float(cfg.limp_s) * rev * float(home.room.dazes(f))
	if span > 0.0 and not Knockback.guarded(f) and RuneTrap.claim_control(f, span):
		f.stagger = maxf(f.stagger, span)
		note("limp", f.get_instance_id())


func _flash(a: Vector3, b: Vector3) -> void:
	sparks.append({"a":a, "b":b, "start":age})
	if sparks.size() == 1:
		cue("prism_split", b)


func on_ground(at: Vector3, k: float) -> void:
	super(at, k)
	if _lab_contact and wire.last.get("via") == "cloud":
		_flash(at, wire.last.at)
		note("link", wire.last.at)
		return
	_chain(at + UP * 0.046, k)


func _after_contact(_f: Fighter, at: Vector3, k: float) -> void:
	_chain(at, k)


func _chain(at: Vector3, k: float) -> void:
	if _grounded or _linking or spec.form == "imbue":
		return
	var pool := Circuit.volumes(self)
	if not Circuit.linked(self,pool,at,at):
		return
	_linking = true
	var share_k := k * Tuning.f("combo.chain_link_share")
	for f: Fighter in others():
		if not targetable(f) or not is_instance_valid(f.torso):
			continue
		var p := brushes(f,at,float(cfg.range_m)) if f is Creature else f.torso
		if not is_instance_valid(p):
			continue
		var spot := p.global_position
		if not Circuit.linked(self,pool,at,spot):
			continue
		var rod := Ground.stop(court, at, spot)
		if rod.is_finite():
			_flash(at,rod)
			note("ground", rod)
			continue
		var way := at.direction_to(spot)
		if way.is_zero_approx():
			way = flat_aim()
		if warded(f, way, spot, "lightning"):
			continue
		var h := blow(f, p, spot, way, budget * share_k, "lightning")
		if h == null:
			continue
		h.set_meta(&"bone_safe", true)
		h.set_meta(&"school_trial", true)
		eats(h, float(cfg.pit_m) * sqrt(share_k))
		_watch_wisp(h, f, p, {"at":h.point, "dir":way, "k":share_k, "link":true, "origin":at})
	_linking = false


func _link_reply(f: Fighter, p: VoxelPart, q: Dictionary) -> void:
	if _grounded:
		return
	_limp(f, p, q.k)
	_flash(q.origin, q.at)
	note("link", f.get_instance_id())
	pay_off_at(f, q.dir, float(cfg.shove_mps) * float(q.k), Night.powder("lightning"), "lightning", p, q.at)


func _sweep() -> void:
	if spec.form != "nova":
		super()
		return
	var t := minf(age / float(cfg.sweep_s), 1.0)
	for hit: Array in near(wave, float(cfg.nova_m) * t):
		var part: VoxelPart = hit[2]
		if not targetable(hit[0]):
			continue
		var p := part.global_position
		if not Circuit.linked(self,Circuit.volumes(self),p,p):
			continue
		touch_body(hit[0],part,p,wave.direction_to(p),0.78)
	if t >= 1.0:
		wave = Vector3.INF


func _drain(at: Vector3) -> void:
	_grounded = true
	for q: Dictionary in mounts:
		q.conducting = false
		q.end = minf(float(q.end), age + 0.22)
		q.armed = INF
	posts.clear()
	rise = Vector3.INF
	wave = Vector3.INF
	coat = 0.0
	trap.clear()
	note("ground", at)


func felt(school: String, at: Vector3, r: float, energy: float, from: Vector3) -> void:
	super(school, at, r, energy, from)
	if retired or school != "earth" or _grounded:
		return
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and p.pos.distance_to(at) <= r + p.radius and sees(at, p.pos):
			_drain(at)
			return
	if not trap.is_empty() and (trap.at as Vector3).distance_to(at) < r + float(trap.r):
		_drain(at)
		return
	for q: Dictionary in mounts:
		if (q.at as Vector3).distance_to(at) <= r + float(q.r) and sees(at, q.at):
			_drain(at)
			return


func work(dt: float) -> void:
	super(dt)
	for e: Dictionary in sparks.duplicate():
		if age >= float(e.start) + float(cfg.arc_s):
			sparks.erase(e)


func retire() -> void:
	_lab_route.clear()
	sparks.clear()
	super()


func _zig(out: Array, a: Vector3, b: Vector3, k: float) -> void:
	var last := a
	for i in range(1,7):
		var mid := a.lerp(b, i / 6.0)
		if i < 6:
			var z := 0.58 if _quiet else cos(5.0 * age + i)
			mid += Vector3(0.119 * (1 - 2 * (i % 2)), 0.063 * z, 0.12 * z)
		Night.LINE.line(out,last,mid,0.081*k,Color("9275ff"),0.69)
		Night.LINE.line(out,last+UP*0.037,mid+UP*0.037,0.045*k,Color("f1f8ff"),1.4)
		last = mid


func paint(out: Array) -> void:
	super(out)
	for q: Dictionary in mounts:
		var dim := minf(1.0, maxf(0.0,float(q.end) - age) * 4.5)
		var r := float(q.r)
		var at: Vector3 = q.at
		for j in 26:
			var a := 2.41*j + (0.0 if _quiet else age * 0.11)
			var d := Vector3(cos(a), 0.67 * sin(j * 2.83), sin(a))
			out.append(VoxelShape.cube(at+d*r*(0.22+0.028*j), dim*minf(0.65,r*0.56), Night.INK[j%3], 0.0))
		if q.conducting and age >= float(q.armed):
			_zig(out, at+UP*r*0.61, at+flat_aim().cross(UP)*r*0.81,dim)
		elif not _grounded:
			out.append(VoxelShape.cube(at+UP*r*0.72,0.14*dim,Night.color("lightning"),0.38))
	for e: Dictionary in sparks:
		_zig(out,e.a,e.b,1.0-smoothstep(0.16,float(cfg.arc_s),age-float(e.start)))
