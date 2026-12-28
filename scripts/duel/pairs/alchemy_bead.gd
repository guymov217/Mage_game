extends RefCounted
## The same low ballistic solution as the plain school kiln. The
## original cast owns the path, payment and one contact callback.
const UP := Vector3.UP
const GOLD := Color("ffd861")
const Ownership := preload("res://scripts/duel/pairs/forge_contact.gd")
const INK := Color("683427")


static func _look(t: float, speed: float, tint: Color, still: bool) -> Array:
	var out := []
	var spin := t * 6.0 if not still else 0.0
	for i in 10:
		var d := Vector3(cos(TAU * i / 10.0 + spin), sin(TAU * i / 10.0 + spin), 0.0)
		out.append(VoxelShape.cube(d * 0.101, 0.075, GOLD if i % 3 else INK, 0.93, 0.9, 0.78))
		if i % 2 == 0:
			out.append(VoxelShape.cube(d * 0.063 + Vector3.BACK * 0.047, 0.067, tint, 0.76))
	out.append(VoxelShape.cube(Vector3.ZERO, 0.126, Color("fff3b9"), 1.17))
	for j in 7:
		var p := Vector3.BACK * j * clampf(speed * 0.006, 0.061, 0.094)
		p += Vector3(cos(spin + j), sin(spin + j), 0.0) * j * 0.0087
		out.append(VoxelShape.cube(p, 0.082 - j * 0.008, tint if j % 2 else GOLD, 0.76))
	return out


static func _touch(p: SolidPieces.Piece, hit: Dictionary, c: Node, on_hit: Callable) -> void:
	if not Ownership.own_flight(c, p) or not hit.get("first", false) or hit.get("curtain", false):
		return
	p.state = SolidPieces.GONE
	p.fade = 0.0
	if not is_instance_valid(c) or c.retired or not c.home.live() or not is_instance_valid(c.source) or not c.source.alive:
		return
	if p.ward_hit or hit.get("ward", false):
		c.note("ward")
		return
	if on_hit.is_valid():
		on_hit.call(p, hit)


static func cast(c: Node, goal: Vector3, on_hit: Callable, share := 1.0, tint := Color("fb7b35")) -> SolidPieces.Piece:
	if not goal.is_finite() or c.retired or not on_hit.is_valid() or share <= 0.0:
		return null
	var cfg: Dictionary = Tuning.value("lab.alchemy_bead")
	var d: Vector3 = goal - c.ev.tip
	if d.length_squared() < 0.0001:
		return null
	if c.spec.form == "bolt" and not c.ev.aim_dir.is_zero_approx():
		d = (c.ev.aim_dir as Vector3).normalized() * d.length()
	var held := is_instance_valid(c.court.hud) and bool(c.court.hud.reduce_motion)
	var speed := float(cfg.speed_mps)
	var p: SolidPieces.Piece = c.throw_body("alchemy", float(c.budget) * minf(1.0, share), _touch.bind(c, on_hit),
		_look.bind(tint, held), c.ev.tip, d.normalized(), speed)
	if p == null:
		return null
	p.hits = p.bounces + 1
	p.can_sever = false
	p.set_meta(&"alchemy_bead", c.get_instance_id())
	var g := minf(float(Tuning.value("lab.alchemy_floor").arc_mps2), 0.45 * speed * speed / d.length())
	var a := speed * speed - g * d.y
	var disc := a * a - g * g * d.length_squared()
	if disc > 0.0:
		var time := sqrt(2.0 * d.length_squared() / (a + sqrt(disc)))
		p.g = g
		p.vel = d / time + UP * (0.5 * g * time)
		p.basis = SolidPieces.basis_fwd(p.vel.normalized())
	c.note("bead", p.id)
	return p


static func deflect(c: Node, at: Vector3, r: float) -> bool:
	if c.retired or not at.is_finite():
		return false
	var moved := false
	for p: SolidPieces.Piece in c.thrown:
		if not Ownership.own_flight(c, p) or not p.in_flight() or p.get_meta(&"alchemy_bead", 0) != c.get_instance_id() or p.has_meta(&"bead_turned"):
			continue
		if p.pos.distance_to(at) > r + p.radius or not c.sees(at, p.pos):
			continue
		p.set_meta(&"bead_turned", true)
		p.vel = p.vel.rotated(UP, float(Tuning.value("lab.alchemy_bead").turn_rad))
		p.basis = SolidPieces.basis_fwd(p.vel.normalized())
		moved = true
		c.note("deflected", p.id)
		c.cue("brand_clang", p.pos)
	return moved


static func reverse(ev: CastEvent) -> bool:
	if ev == null or ev.spec == null or ev.result == null or ev.result.glyphs.size() != 1 or ev.has_meta(&"unique_pair"):
		return false
	var s := ev.spec
	return s.subject == "alchemy" and s.payload == "" and s.form == "bolt" and s.quality == RecognitionResult.Quality.CLEAN \
		and s.polarity in [RecognitionResult.Polarity.MIRRORED, RecognitionResult.Polarity.REVERSED] \
		and not ev.result.echo and not s.homing and not s.backfire and s.power > 0.0 and s.copies == 1 and s.bounces == 0 \
		and not Grammar.extras(s).get("echo", false) and ev.stroke != null
