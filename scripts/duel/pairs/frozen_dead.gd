extends "res://scripts/duel/pairs/cold_relic.gd"
## A cold likeness of an actual fallen body or detached limb, never
## loose magic bone. The glide direction is fixed when it rises.
const Touch := preload("res://scripts/duel/pairs/bone_touch.gd")
var statues := []
var stores := []
var pinned := {}
var _speed := 0.0
var _pin_s := 0.0
var _target := Vector3.INF
var _timer := 0.0


func start() -> void:
	_speed = Tuning.f("combo.frozen_dead.speed")
	_pin_s = Tuning.f("combo.frozen_dead.pin_s")
	_target = ev.lock_point
	super()


func _parts(own: bool) -> Array:
	var bodies: Array = [source] if own else Growth.bodies().duplicate()
	if not own and duel == null:
		for f: Creature in home.room.d.fallen:
			if is_instance_valid(f) and f not in bodies:
				bodies.append(f)
	var out := []
	for f: Fighter in bodies:
		if not is_instance_valid(f):
			continue
		for p: VoxelPart in f.parts:
			if not is_instance_valid(p) or not (p.severed or (not own and not f.alive and p == f.torso)):
				continue
			var q := {"part":p,"piece":null}
			var at := Hands.position(q)
			if at.is_finite() and court.is_ancestor_of(p) and not Hands.buried(self, at):
				q.at = at
				out.append(q)
	return out


func _keep(q: Dictionary) -> void:
	var p: VoxelPart = q.part
	var span := float(cfg.deny_s)
	p.set_meta(&"cold_kept", get_instance_id())
	p.set_meta(&"ossuary_spent", true)
	var until := VoxelPart.clock() + span
	stores.append({"p":p, "end":age + span, "until":until, "prior":p.frozen_until})
	p.frozen_until = maxf(float(p.frozen_until), until)
	note("kept", q.at)


func _release(e: Dictionary) -> void:
	stores.erase(e)
	if not is_instance_valid(e.p):
		return
	var p: VoxelPart = e.p
	if p.get_meta(&"cold_kept", 0) != get_instance_id():
		return
	p.remove_meta(&"cold_kept")
	p.remove_meta(&"ossuary_spent")
	if is_equal_approx(float(p.frozen_until), float(e.until)):
		p.frozen_until = e.prior


func nova() -> void:
	var at := feet_point()
	volley(at + UP * 0.68, float(cfg.nova_m))
	for q: Dictionary in _parts(false):
		if q.part.severed and at.distance_to(q.at) <= float(cfg.nova_m) and sees(at + UP * 0.47, q.at):
			_keep(q)


func imbue() -> void:
	super()
	_keep_own()


func _keep_own() -> void:
	for q: Dictionary in _parts(true):
		if feet_point().distance_to(q.at) <= float(cfg.stock_m):
			_keep(q)


func wall() -> void:
	super()
	for at: Vector3 in posts:
		if _space():
			follow(at, "wall")


func follow(at: Vector3, mode: String) -> void:
	if not _space():
		note("full")
		return
	var stock := {}
	var r := float(cfg.stock_m)
	for q: Dictionary in _parts(false):
		var distance := at.distance_to(q.at)
		if distance > r or not sees(at + UP * 0.24, q.at + UP * 0.06):
			continue
		if mode == "burst" and not q.part.severed:
			continue
		stock = q
		r = distance
	if stock.is_empty():
		note("bare")
		return
	var anchor: Vector3 = at if mode in ["raise", "wall", "rune"] else stock.at
	var d := (_target - anchor).slide(UP)
	if mode == "beam" and not jet.is_empty():
		d = (jet.dir as Vector3).slide(UP)
	if not d.is_finite() or d.length() < 0.35:
		d = flat_aim()
	d = d.normalized()
	var side := d.cross(UP)
	var body := Walker.new()
	for offset: Vector3 in [Vector3.ZERO, -d * 1.02, side * 0.91, -side * 0.91, -d * 1.53]:
		var a := ground(anchor + offset + UP * 0.21, 4.0)
		if not body.can_stand(self, a) or not sees(anchor + UP * 0.11, a + UP * 0.43):
			continue
		var print_ := Frost.capture(stock.part)
		if print_.is_empty() or not Hands.spend(stock):
			break
		if mode != "beam" and _target.is_finite() and (_target - a).slide(UP).length() > 0.25:
			d = (_target - a).slide(UP).normalized()
		body.wake(self, a, d, stock.at, float(cfg.shatter_J))
		if duel == null:
			home.room.d.projectiles.register_summon(body)
		var hand := mode == "burst"
		statues.append({"body":body, "mode":mode, "start":a, "way":d, "print":print_, "hand":hand, "top":-1.0, "struck":false})
		note("frozen", a)
		cue("ice_grow", a)
		return
	body.free()
	note("no_room")


func _contact(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if retired or not hit.get("first", false):
		return
	for e: Dictionary in statues.duplicate():
		if hit.get("collider") != e.body:
			continue
		var force := maxf(float(hit.get("J", 0.0)), p.mass_kg * float(hit.get("speed", 0.0)))
		if p.school == "life" or p.school == "fire":
			_break(e, "rest")
		elif p.kind == "blunt" and force >= float(cfg.shatter_J):
			_break(e, "shattered")


func _break(e: Dictionary, why: String) -> void:
	if e not in statues:
		return
	var body: Walker = e.body
	note(why, body.global_position)
	cue("steam_hiss" if why == "melted" else "ice_crack", body.global_position)
	splash(body.global_position + UP * 0.7, UP, 13, 2.32, 0.072, Frost.ICE)
	body.retire()


func dismiss(body: Walker) -> void:
	for e: Dictionary in statues.duplicate():
		if e.body == body:
			statues.erase(e)
			if pinned.get("body") == body:
				_unpin()


# Reach invites the wind-up only. The falling edge chooses the actual hit.
func _victim(body: Walker, e: Dictionary) -> Fighter:
	var at := body.global_position + UP * 0.73
	var best: Fighter = null
	var range_m := float(cfg.reach_m)
	for f: Fighter in others():
		if not eligible(f):
			continue
		var point := skin_at(f, at)
		var d := (point - at).slide(UP)
		if d.length() > float(cfg.reach_m) or absf(point.y - at.y) > 1.23 or not body.clear_to(point):
			continue
		if is_instance_valid(best) and preload("res://scripts/duel/pairs/scent_hunt.gd").prefer(best, source, f, range_m, d.length()):
			continue
		if e.mode not in ["raise", "wall", "rune"]:
			var forward: Vector3 = e.way
			if d.dot(forward) < -0.13 or absf(d.dot(forward.cross(UP))) > 0.58:
				continue
		best = f
		range_m = d.length()
	return best


func _unpin() -> void:
	if pinned.is_empty():
		return
	# Only ease the short fall acquired here. Never cancel a subsequent impact.
	if is_instance_valid(pinned.f):
		var f: Fighter = pinned.f
		var expected := maxf(0.0, float(pinned.end) - age)
		if f.state == "down" and f.down_timer <= expected + 0.035:
			f.down_timer = 0.0
	pinned.clear()
	note("freed")


func _sweep_fall(e: Dictionary, u: float) -> Dictionary:
	var sweep: Touch = e.probe
	var last := float(e.fall_u)
	if e.hand:
		var knuckles: Vector3 = e.way * 0.18
		var a := Frost.fall_root(e, last) + knuckles
		var b := Frost.fall_root(e, u) + knuckles
		e.fall_u = u
		return sweep.first(a, b)
	# The ice spine turns faster near the ground. Bound its tip travel
	# between successive casts even when a physics step takes a long time.
	var steps := maxi(1, ceili((u - last) * 34.0))
	for i in steps:
		var t := lerpf(last, u, float(i + 1) / steps)
		var root := Frost.fall_root(e, t)
		var axis := Frost.fall_axis(e.way, t)
		e.fall_u = t
		var hit := sweep.first(root + axis * 0.18, root + axis * 1.51)
		if not hit.is_empty():
			return hit
	return {}


func _fall_on(e: Dictionary, hit: Dictionary) -> void:
	var body: Walker = e.body
	var p: VoxelPart = hit.part
	var f: Fighter = p.fighter
	if not prick(f, p, hit.at, e.way, true, true):
		return
	var span := _pin_s * float(home.room.dazes(f))
	if not pinned.is_empty() or Knockback.guarded(f) or span <= 0.0 or f.state != "stand":
		return
	if e.hand or f is Creature:
		var ankle_span := float(cfg.ankle_s) * float(home.room.dazes(f))
		if RuneTrap.claim_control(f, ankle_span):
			f.slow(ankle_span, 0.42)
			note("ankle")
	elif RuneTrap.claim_control(f, span):
		f.fall(span)
		if f.state == "down":
			pinned = {"f":f, "body":body, "end":age + span}
			note("pin", f)


func _statue(e: Dictionary, dt: float) -> void:
	var body: Walker = e.body
	if not body.step(dt):
		return
	if e.hand:
		body.shape.size.y = 0.36
		body.shell.position.y = 0.22
	if float(e.top) >= 0.0:
		var stage := (age - float(e.top)) / float(cfg.tilt_s)
		var u := minf(stage, 1.0)
		if not e.struck:
			var hit := _sweep_fall(e, u)
			if hit.is_empty() and u < 1.0:
				return
			e.struck = true
			if hit.get("blocked", false):
				_break(e, "blocked")
				return
			if hit.is_empty():
				note("dodged")
			else:
				_fall_on(e, hit)
			# It cannot become an invisible obstacle during recovery.
			body.collision_layer = 0
			body.collision_mask = 0
			cue("ice_crack", body.global_position)
		if not e.hand:
			e.fall_u = u
		if stage >= 1.0 + _pin_s / float(cfg.tilt_s):
			_break(e, "thawed")
		return
	var f := _victim(body, e)
	if f != null:
		if e.mode in ["raise", "wall", "rune"]:
			var dir := (f.torso.global_position - body.global_position).slide(UP).normalized()
			if not dir.is_zero_approx():
				e.way = dir
		var probe := Touch.new()
		probe.mount(body, body, 0.15 if e.hand else 0.195)
		e.probe = probe
		e.fall_u = 0.0
		e.claw_m = maxf(0.0, float(cfg.reach_m) - 0.18)
		e.top = age
		note("tipping")
		return
	if e.mode in ["raise", "wall", "rune"]:
		return
	var a := body.global_position
	var next := body.floor_at(a + e.way * dt * _speed)
	if not next.is_finite() or body.move_and_collide(next - a) != null:
		_break(e, "blocked")
	elif not told.has("glide") and body.global_position.distance_to(e.start) > 0.24:
		note("glide")


func work(dt: float) -> void:
	super(dt)
	if retired:
		return
	if coat > 0.0 and age >= _timer:
		_timer = age + 0.13
		_keep_own()
	for e: Dictionary in stores.duplicate():
		if age >= e.end or not is_instance_valid(e.p):
			_release(e)
	for e: Dictionary in statues.duplicate():
		if is_instance_valid(e.body):
			_statue(e, dt)
		else:
			statues.erase(e)
	if not pinned.is_empty():
		if not is_instance_valid(pinned.f) or age >= float(pinned.end):
			_unpin()
		else:
			var f: Fighter = pinned.f
			if f.state != "down" or f.help_t > 0.0 or float(f.jab_t.L) > 0.0 or float(f.jab_t.R) > 0.0:
				_unpin()


func _undo(at: Vector3, r: float, why: String) -> void:
	for e: Dictionary in statues.duplicate():
		if is_instance_valid(e.body) and e.body.gap(at) <= r:
			_break(e, why)
	for e: Dictionary in stores.duplicate():
		if is_instance_valid(e.p) and at.distance_to(e.p.global_position) <= r:
			_release(e)


func felt(school: String, at: Vector3, r: float, energy: float, from: Vector3) -> void:
	super(school, at, r, energy, from)
	if school == "life":
		_undo(at, r, "rest")


func flame(at: Vector3, r: float) -> void:
	super(at, r)
	_undo(at, r, "melted")


func busy() -> bool:
	return super() or not statues.is_empty() or not stores.is_empty()


func hazard(at: Vector3) -> Vector3:
	for e: Dictionary in statues:
		if is_instance_valid(e.body) and e.body.gap(at) <= float(cfg.reach_m):
			return e.body.global_position
	return super(at)


func _clear_all() -> void:
	_unpin()
	for e: Dictionary in stores.duplicate():
		_release(e)
	for e: Dictionary in statues:
		if is_instance_valid(e.body):
			e.body.pair = null
			e.body.retire()
	statues.clear()


func retire() -> void:
	_clear_all()
	super()


func _exit_tree() -> void:
	_clear_all()
	super()


func paint(out: Array) -> void:
	super(out)
	for e: Dictionary in statues:
		if is_instance_valid(e.body):
			Frost.statue(self, e, out)
	for e: Dictionary in stores:
		if is_instance_valid(e.p):
			Frost.seal(out, e.p.global_position, age)
