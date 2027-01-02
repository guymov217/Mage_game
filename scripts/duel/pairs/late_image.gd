extends Node3D
## The light that leaves him is late: one pale figure of him for each quarter second of his way, fixed exactly where he was then,
## the nearest clearest and the oldest faintest. A shot that meets one of them has met him. At the end they run back into him,
## the oldest first, and set him a step on along his own way. Counted on the physics step.
const Print := preload("res://scripts/duel/pairs/light_print.gd")
const UP := Vector3.UP
const PEARL := Color("fffdf4")
const SHADE := Color("3f5aa6")
const BLUE := Color("6db4ff")
var c: Node
var cfg: Dictionary
var f: Fighter
var figs: Array = []                 # oldest first: {at, parts, born, image, from}
var many := 5
var end := 0.0
var strikes := 2                     # how many shots it may still take
var own := false                     # the Imbue: it follows the caster and swallows
var folding := -1.0                  # age at which it began to fold
var gone := false
var _last := -INF
var _way := Vector3.ZERO
var _pushes := false
var _skins := {-1: null}


func follow(cast: Node, whom: Fighter, count: int, seconds: float, hits: int, mine := false) -> void:
	c = cast
	cfg = cast.cfg
	f = whom
	many = count
	strikes = hits
	own = mine
	end = float(c.age) + seconds
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func lasts(seconds: float) -> void:
	if folding < 0.0:
		end = maxf(end, float(c.age) + seconds)


func _take() -> void:
	_last = c.age
	var at := f.torso.global_position
	if not figs.is_empty() and (figs[-1].at as Vector3).distance_to(at) < float(cfg.apart_m):
		return
	var q := {"at": at, "born": c.age, "parts": [], "image": null}
	for p: VoxelPart in f.parts:
		if is_instance_valid(p) and not p.missing and not p.severed:
			(q.parts as Array).append({"p": p, "pose": p.global_transform, "half": p.half_ext})
	if DisplayServer.get_name() != "headless":
		var image := Print.new()
		image.shared = _skins
		image.deep = SHADE
		image.edge = Color("b9d2ff")
		image.rim = BLUE
		image.glow = 0.34
		image.folds = 0.8
		image.alpha = 0.5
		add_child(image)
		image.place(f, at, 99.0)
		q.image = image
	figs.append(q)
	c.note("figure", figs.size())
	while figs.size() > many + 1:         # (the newest still stands inside him)
		_lose(figs.pop_front())


func _lose(q: Dictionary) -> void:
	if is_instance_valid(q.image):
		q.image.queue_free()


func _alive() -> bool:
	return is_instance_valid(f) and f.alive and is_instance_valid(f.torso) and f.is_inside_tree()


func step(dt: float) -> void:
	if gone:
		return
	if not _alive():
		scatter()
		return
	var now := float(c.age)
	if folding >= 0.0:
		_fold(dt, now)
		return
	if now >= _last + Tuning.f("combo.stale_light.lag_s") - 0.0001:
		_take()
	while not figs.is_empty() and now > float(figs[0].born) + Tuning.f("combo.stale_light.lag_s") * (many + 1):
		_lose(figs.pop_front())
	if now >= end:
		folding = now
		var from: Vector3 = figs[0].at if not figs.is_empty() else f.torso.global_position
		_way = (f.torso.global_position - from).slide(UP)
		_pushes = not own and _way.length() > 0.5 and f.state == "stand" and not Knockback.guarded(f) and RuneTrap.claim_control(f, float(cfg.fold_s))
		_way = _way.normalized()
		for q: Dictionary in figs:
			q.from = q.at
		c.note("folds", figs.size())
		c.cue("mark_clear", f.torso.global_position)


## One after another, the oldest first, and each gives him a little of his own way.
func _fold(dt: float, now: float) -> void:
	var u := clampf((now - folding) / float(cfg.fold_s), 0.0, 1.0)
	for i in figs.size():
		var q: Dictionary = figs[i]
		var k := smoothstep(float(i) / (figs.size() + 1.0), float(i + 2) / (figs.size() + 1.0), u)
		q.at = (q.from as Vector3).lerp(f.torso.global_position, k)
		if is_instance_valid(q.image):
			q.image.global_position = q.at
	if _pushes:
		c.carry(f, _way * float(cfg.fold_m) / float(cfg.fold_s), 60.0, dt)
	if u >= 1.0:
		c.note("folded", f.get_instance_id())
		if not figs.is_empty():
			c.splash(f.torso.global_position, UP, 12, 1.5, 0.05, [PEARL, BLUE], 0.9)
		_close()


func scatter() -> void:
	if gone:
		return
	for q: Dictionary in figs:
		c.splash(q.at, UP, 9, 1.9, 0.055, [PEARL, BLUE, SHADE], 0.8)
	_close()


func _close() -> void:
	gone = true
	for q: Dictionary in figs:
		_lose(q)
	figs.clear()


## Where along `motion` a shot first meets one of the figures: {} or {fraction, at, fig, part, local}.
func meets(from: Vector3, motion: Vector3, r: float) -> Dictionary:
	var best := {}
	if gone or strikes <= 0 or not _alive() or motion.is_zero_approx():
		return best
	for i in figs.size():
		var q: Dictionary = figs[i]
		if (q.at as Vector3).distance_to(f.torso.global_position) < float(cfg.clear_m):
			continue                         # (he still stands in it: the shot is his)
		if Geometry3D.get_closest_point_to_segment(q.at, from, from + motion).distance_to(q.at) > 1.5:
			continue
		for piece: Dictionary in q.parts:
			if not is_instance_valid(piece.p) or piece.p.missing or piece.p.severed:
				continue
			var pose: Transform3D = piece.pose
			var inv := pose.affine_inverse()
			var ext: Vector3 = piece.half + Vector3.ONE * minf(r, 0.12)
			var hit: Variant = AABB(-ext, ext * 2.0).intersects_segment(inv * from, inv * (from + motion))
			if hit == null:
				continue
			var at: Vector3 = pose * (hit as Vector3)
			var u := from.distance_to(at) / motion.length()
			if u < float(best.get("fraction", INF)):
				best = {"fraction": u, "at": at, "fig": i, "part": piece.p, "local": (hit as Vector3).clamp(-(piece.half as Vector3), piece.half)}
	return best


func _process(_dt: float) -> void:
	if gone or not _alive():
		return
	var here := f.torso.global_position
	for i in figs.size():
		var q: Dictionary = figs[i]
		if not is_instance_valid(q.image):
			continue
		var back := float(figs.size() - 1 - i) / maxf(1.0, many)
		var see := lerpf(0.9, 0.4, clampf(back, 0.0, 1.0)) * smoothstep(0.34, 0.75, (q.at as Vector3).distance_to(here))
		var lit := maxf(0.0, 1.0 - (float(c.age) - float(q.get("lit", -9.0))) / 0.3)
		q.image.visible = see > 0.02
		q.image.thin(1.0 - clampf(see + lit, 0.0, 1.0))
