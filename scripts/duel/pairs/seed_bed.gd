extends "res://scripts/duel/pairs/pair_forms.gd"
## Shared seed mechanics. The two recipes have different timing, terrain,
## handling of wounds and shoot geometry. No control comes from a visual.
const Suture := preload("res://scripts/duel/pairs/life_suture.gd")
const Wet := preload("res://scripts/duel/pairs/arc_path.gd")
var grips := []
var bound := {}
var jet := {}
var beat_at := 0.0
var scan_at := 0.0


func eligible(f: Fighter) -> bool:
	return home.can_hit(f) and not DuelDodge.passing(f) and not blocked.has(f.get_instance_id())


func on_bed(f: Fighter, at: Vector3, radius: float) -> bool:
	if not eligible(f) or flat_gap(f, at) > radius:
		return false
	var foot := leg(f)
	if not is_instance_valid(foot):
		return false
	var y := foot.global_position.y - foot.half_ext.y - at.y
	if y < -0.5 or y > (1.1 if f is Creature else 0.61):
		return false
	return sees(at + UP * 0.24, foot.global_position)


## Only an enemy can spend this trap. Friends sharing its tile cannot
## prevent another body from springing it. Recheck a landing next step.
func intruder() -> Fighter:
	if trap.is_empty() or age < float(trap.arm):
		return null
	for f: Fighter in others():
		if Suture.friendly(self, f) or f.in_air() or not on_bed(f, trap.at, float(trap.r)):
			continue
		if trap.get("landing", 0) != f.get_instance_id():
			trap.landing = f.get_instance_id()
			return null
		note("sprung", f)
		return f
	trap.erase("landing")
	return null


func fly(body: String, land: Callable, art: Callable) -> void:
	var p := throw_body(body, budget, land, art, ev.tip, ev.aim_dir, float(cfg.strike_mps))
	if p != null:
		p.can_sever = false
		p.g = 0.0
		p.hits = p.bounces + 1


## A friendly hit must occur before the ordinary projectile collision.
## Do not intercept a friend through the last few inches of a wall.
func help_in_flight(land: Callable) -> void:
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and sees(p.pos, p.pos + p.vel * get_physics_process_delta_time() * 2.5):
			var touch := meet_friend(p)
			if not touch.is_empty():
				land.call(p, touch)


func impact(f: Fighter, part: VoxelPart, at: Vector3, dir: Vector3, mark: Dictionary, cauterize: bool) -> bool:
	if not eligible(f) or not is_instance_valid(part) or part.missing or part.severed:
		return false
	if struck.has(f.get_instance_id()) or Suture.friendly(self, f):
		return false
	var way := dir.normalized() if not dir.is_zero_approx() else flat_aim()
	if warded(f, way, at, spec.subject):
		return false
	var h := blow(f, part, at, way, budget * float(cfg.hit_k), spec.subject)
	if h == null:
		return false
	h.set_meta(&"bone_safe", true)
	h.set_meta(&"school_trial", true)
	if cauterize:
		h.set_meta(&"char_s", float(cfg.seal_s))
	eats(h, float(cfg.pit_m))
	var flat := way.slide(UP).normalized()
	var speed := float(cfg.push_mps) * clampf(spec.power, 0.65, 1.18) / maxf(0.1, Tuning.f("knockback.gain_hit"))
	pay_off(f, flat if not flat.is_zero_approx() else flat_aim(), speed, mark, spec.subject)
	return true


func singe(part: VoxelPart, at: Vector3) -> void:
	# A single sub-tick skin burn cannot spread to adjacent parts.
	var seconds := Fire.SPOT_EVERY * clampf(spec.power * Tuning.f("combo.payload_share"), 0.0, 1.0)
	if not Fire.add_spot(part, "fire", seconds, at).is_empty():
		note("singe", part)


func kindle(hit: Dictionary) -> void:
	var wood := Growth.fuel_of(hit.get("collider"))
	if is_instance_valid(wood) and is_instance_valid(Matter.current):
		Matter.current.contact_prop(wood, hit.at, "fire", null, spec.power * Tuning.f("combo.payload_share"))
		note("kindled", wood)


## One claim per body per cast even where two roots overlap. A boss keeps
## its feet. The creature drive is paused only while its physical grip
## holds and resumes on the next tick when cut.
func bind_legs(f: Fighter, span: float, style: Dictionary, burns: bool) -> bool:
	if not eligible(f) or bound.has(f.get_instance_id()) or Suture.friendly(self, f):
		return false
	if f is Creature and ((f as Creature).boss or (f as Creature).reactor().guarded()):
		return false
	var part := leg(f)
	if not is_instance_valid(part):
		return false
	var floor_at := ground(part.global_position)
	if not floor_at.is_finite() or not on_bed(f, floor_at, 1.24):
		return false
	span *= clampf(float(home.room.dazes(f)), 0.0, 1.0)
	if span <= 0.02:
		return false
	var knot := hold(f, floor_at, span, style)
	if knot == null:
		return false
	if burns:
		knot.burn()
	grips.append(knot)
	bound[f.get_instance_id()] = true
	note("gripped", f)
	cue("root_creep", floor_at)
	return true


func roots_step(dt: float) -> void:
	for knot: Grip in grips.duplicate():
		if not is_instance_valid(knot) or knot.done:
			grips.erase(knot)
		elif retired:
			knot.release("spent")
		elif is_instance_valid(knot.f) and knot.f is Creature and knot.f.alive:
			knot.f.stagger = maxf(knot.f.stagger, dt * 1.5)


func snip(a: Vector3, b: Vector3, radius: float, why: String) -> void:
	for knot: Grip in grips:
		if not is_instance_valid(knot) or knot.done:
			continue
		var foot := knot.anchor + UP * 0.2
		var q := a if a.is_equal_approx(b) else Geometry3D.get_closest_point_to_segment(foot, a, b)
		if q.distance_to(foot) <= radius + 0.43 and sees(q, foot):
			knot.release(why)
			cue("root_snap", foot)
			note("released", why)


func flame(at: Vector3, r: float) -> void:
	snip(at, at, r, "burnt")


func blade(a: Vector3, b: Vector3, r: float) -> void:
	snip(a, b, r, "cut")


func retire() -> void:
	super()
	held = -1.0
	coat = 0.0
	jet = {}
	trap = {}
	for knot: Grip in grips:
		if is_instance_valid(knot):
			knot.release("spent")
