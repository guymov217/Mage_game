extends "res://scripts/duel/pairs/cold_relic.gd"
## He meets himself in ice: his own hat, beard and folds, a head taller, a skeleton standing inside. It glides at him without
## moving a limb, leans over him and falls like a statue. Its heading is fixed once it has risen, and the lean can be walked
## out from under. A fallen body or a severed limb near it is frozen instead, when there is one.
const Touch := preload("res://scripts/duel/pairs/bone_touch.gd")
const Statue := preload("res://scripts/duel/pairs/ice_statue.gd")
const Look := preload("res://scripts/duel/pairs/ice_statue_art.gd")
const Print := preload("res://scripts/duel/pairs/body_print.gd")
const WAITS := ["raise", "wall", "guard"]     # stands where it is until somebody comes
var statues := []
var stores := []
var pinned := {}
var _pin_s := 0.0
var _target := Vector3.INF
var _timer := 0.0
var _faces := {}                              # fighter id -> his likeness, read once a cast
var _shoved := {}


func start() -> void:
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
	var n := 0
	for item: Array in near(at + UP * 0.9, float(cfg.nova_m)):
		var f: Fighter = item[0]
		if n >= int(cfg.nova_n) or not eligible(f):
			continue
		var way := (f.torso.global_position - at).slide(UP).normalized()
		if way.is_zero_approx():
			way = flat_aim()
		if not _bring(_foot(f) - way * 1.15, way, "nova", f).is_empty():
			n += 1


func imbue() -> void:
	super()
	_keep_own()
	var back := -_facing(source)
	_bring(feet_point() + back * float(cfg.guard_m), -back, "guard", source)


func _keep_own() -> void:
	for q: Dictionary in _parts(true):
		if feet_point().distance_to(q.at) <= float(cfg.stock_m):
			_keep(q)


func wall() -> void:
	super()
	var way := flat_aim()
	var f := _nearest(spot_ahead(), 40.0)
	for at: Vector3 in posts.duplicate():
		if not _bring(at, -way if f == null or (f.torso.global_position - at).dot(way) < 0.0 else way, "wall", f, true).is_empty():
			posts.erase(at)               # (where no statue has room, a lance of ice stands as before)


static func _facing(f: Fighter) -> Vector3:
	return Print.facing(f)


func _foot(f: Fighter) -> Vector3:
	var at := ground(f.torso.global_position)
	return at if at.is_finite() else Print.foot_of(f)


func _nearest(at: Vector3, r: float) -> Fighter:
	var best: Fighter = null
	for f: Fighter in others():
		if eligible(f) and at.is_finite() and f.torso.global_position.distance_to(at) < r:
			r = f.torso.global_position.distance_to(at)
			best = f
	return best


func _likeness(f: Fighter) -> RefCounted:
	var id := f.get_instance_id()
	if not _faces.has(id):
		_faces[id] = Print.of(f, float(cfg.cell_m))
	return _faces[id]


## One statue comes up at `at` (or the nearest place beside it with room for it), facing `way`. {} when there is none.
func _bring(at: Vector3, way: Vector3, mode: String, of: Fighter, exact := false, print_ := [], origin := Vector3.INF) -> Dictionary:
	if statues.size() >= int(cfg.most) or (mode == "raise" and not _space()):
		note("full")
		return {}
	way = way.slide(UP).normalized()
	if way.is_zero_approx():
		way = flat_aim()
	var side := way.cross(UP)
	var small := mode == "burst"
	var body := Statue.new()
	body.size_to(float(cfg.small_m if small else cfg.tall_m), 0.36 if small else 0.5)
	for off: Vector3 in ([Vector3.ZERO] if exact else [Vector3.ZERO, way * 0.45, side * 0.6, -side * 0.6, way * 0.8, side * 1.1, -side * 1.1, -way * 0.5]):
		var foot := ground(at + off + UP * 0.21, 4.0)
		if not foot.is_finite() or not body.room_for(self, foot) or preload("res://scripts/duel/pairs/bone_hands.gd").buried(self, foot):
			continue
		body.wake(self, foot, way, origin if origin.is_finite() else foot, float(cfg.shatter_J))
		if mode == "raise":
			if duel == null:
				home.room.d.projectiles.register_summon(body)
		else:
			body.remove_meta(&"raised_by")
		if mode == "beam":
			body.collision_mask = MASK            # (it meets a man by his trunk, in _ram, not by an arm in the air)
			for f: Fighter in others():
				if not f is Creature:
					body.pass_by(f)
		if mode == "guard":
			body.pass_by(source)
			body.stands_s = spec.duration_s + 1.0
		var e := {"body": body, "mode": mode, "start": foot, "way": way, "print": print_, "top": -1.0, "struck": false, "small": small, "of": of, "born": age, "tilt": 0.0, "trail": foot}
		e.look = Look.stand(home, _likeness(of), body.tall / 1.8) if print_.is_empty() and is_instance_valid(of) and not of is Creature else null
		if e.look == null and print_.is_empty() and is_instance_valid(of):
			e.print = Frost.capture(of.torso)
		statues.append(e)
		note("frozen", foot)
		if is_instance_valid(of) and print_.is_empty():
			note("likeness", of)
		cue("ice_grow", foot)
		home.scar.mark(foot, 0.5, "frost")
		return e
	body.free()
	note("no_room")
	return {}


## Where a contact calls it up. A body that already lies near is frozen; else he meets his own likeness, a few steps behind him.
func follow(at: Vector3, mode: String) -> void:
	if mode == "beam" and statues.any(func(e): return e.mode == "beam"):
		return
	var stock := {}
	var r := float(cfg.stock_m)
	for q: Dictionary in _parts(false):
		var distance := at.distance_to(q.at)
		if distance > r or not sees(at + UP * 0.24, q.at + UP * 0.06):
			continue
		stock = q
		r = distance
	var f := _nearest(at, float(cfg.know_m))
	if stock.is_empty() and f == null:
		note("bare")
		return
	if not stock.is_empty():
		var anchor: Vector3 = at if mode in ["raise", "rune"] else stock.at
		var d := _to(anchor, f, mode)
		var print_ := Frost.capture(stock.part)
		if print_.is_empty():
			return
		var e := _bring(anchor, d, mode, f, false, print_, stock.at)
		if not e.is_empty():
			Hands.spend(stock)
		return
	match mode:
		"bolt":
			var away := (f.torso.global_position - feet_point()).slide(UP).normalized()
			if away.is_zero_approx():
				away = flat_aim()
			for turn: float in [0.0, 0.7, -0.7, 1.57, -1.57]:
				var d := away.rotated(UP, turn)
				var gap := float(cfg.behind_m)
				var hit := thing_ahead(f, d, gap + 0.4)
				if hit.is_empty() and not _bring(_foot(f) + d * gap, -d, mode, f).is_empty():
					return
			_bring(_foot(f) + away * 1.4, -away, mode, f)
		"rune":
			var d := _facing(f)
			_bring(_foot(f) + d * 1.15, -d, mode, f)
		"burst":
			for turn: float in [0.0, 0.38, -0.38]:
				var d := flat_aim().rotated(UP, turn)
				_bring(feet_point() + d * 1.35, _to(feet_point() + d * 1.35, f, mode), mode, f)
		_:
			_bring(at, _to(at, f, mode), mode, f)


func _to(from: Vector3, f: Fighter, mode: String) -> Vector3:
	var d := ((f.torso.global_position if f != null else _target) - from).slide(UP)
	if mode == "beam" and not jet.is_empty():
		d = (jet.dir as Vector3).slide(UP)
	return d.normalized() if d.is_finite() and d.length() > 0.3 else flat_aim()


## The Ray's statue comes up in the ray itself, before its man, and goes along it like a battering post.
func beam() -> void:
	super()
	var f := _nearest(_target, 6.0)
	if f != null:
		var d := flat_aim()
		_bring(feet_point() + d * 1.5, d, "beam", f)


func _contact(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if retired or not hit.get("first", false):
		return
	for e: Dictionary in statues.duplicate():
		if hit.get("collider") != e.body:
			continue
		var force := maxf(float(hit.get("J", 0.0)), p.mass_kg * float(hit.get("speed", 0.0)))
		if p.school == "life" or p.school == "fire":
			_break(e, "rest" if p.school == "life" else "melted")
		elif p.kind == "blunt" and force >= float(cfg.shatter_J):
			_break(e, "shattered", hit.get("dir", p.vel.normalized()))
		else:
			splash(hit.at, hit.normal, 6, 2.2, 0.05, Frost.ICE)
			cue("ice_crack", hit.at)


func _break(e: Dictionary, why: String, way := Vector3.ZERO) -> void:
	if e not in statues:
		return
	var body: Statue = e.body
	note(why, body.global_position)
	cue("steam_hiss" if why == "melted" else "ice_crack", body.global_position)
	if why not in ["melted", "rest"]:
		cue("stone_burst", body.global_position)
	var lies: bool = float(e.tilt) > 0.9
	if is_instance_valid(e.look):
		e.look.shatter((e.way as Vector3) if way.is_zero_approx() else way.slide(UP).normalized(), 0.5 if why in ["melted", "rest", "thawed"] else (1.5 if lies else 2.4))
		e.look = null
	else:
		splash(body.global_position + UP * 0.7, UP, 13, 2.32, 0.072, Frost.ICE)
	var along: Vector3 = (e.way as Vector3) * (1.1 if lies else 0.0)
	home.scar.mark(body.global_position + along, 0.8, "frost")
	body.retire()


func dismiss(body: Walker) -> void:
	for e: Dictionary in statues.duplicate():
		if e.body == body:
			statues.erase(e)
			if is_instance_valid(e.look):
				e.look.shatter(e.way, 1.2)
				e.look = null
			if pinned.get("body") == body:
				_unpin()


# Reach invites the wind-up only. The falling edge chooses the actual hit.
func _victim(body: Walker, e: Dictionary) -> Fighter:
	var at := body.global_position + UP * 0.73
	var best: Fighter = null
	var reach: float = float(cfg.touch_m) if e.mode == "wall" else float(cfg.reach_m) * body.tall / float(cfg.tall_m)
	var range_m := reach
	for f: Fighter in others():
		if not eligible(f):
			continue
		var point := skin_at(f, at)
		var d := (point - at).slide(UP)
		if d.length() > (maxf(reach, float(cfg.reach_m)) if f is Creature else reach) or absf(point.y - at.y) > 1.23 or not body.clear_to(point):
			continue
		if is_instance_valid(best) and preload("res://scripts/duel/pairs/scent_hunt.gd").prefer(best, source, f, range_m, d.length()):
			continue
		if e.mode not in WAITS:
			var forward: Vector3 = e.way
			if d.dot(forward) < -0.13 or absf(d.dot(forward.cross(UP))) > 0.58:
				continue
		best = f
		range_m = d.length()
	return best


## Shift pulls him out from under it, once half of the time is over.
func _wriggle(_dir: Vector3) -> void:
	if not pinned.is_empty() and age >= float(pinned.from) + float(pinned.span) * 0.5:
		note("slipped_out", pinned.f)
		_unpin()


func _unpin() -> void:
	if pinned.is_empty():
		return
	if is_instance_valid(pinned.get("pen")) and pinned.pen.dodge_pressed.is_connected(_wriggle):
		pinned.pen.dodge_pressed.disconnect(_wriggle)
	# Only ease the short fall acquired here. Never cancel a subsequent impact.
	if is_instance_valid(pinned.f):
		var f: Fighter = pinned.f
		var expected := maxf(0.0, float(pinned.end) - age)
		if f.state == "down" and f.down_timer <= expected + 0.035:
			f.down_timer = 0.0
	pinned.clear()
	note("freed")


static func _tilt(u: float) -> float:
	return pow(u, 2.3) * PI * 0.5


func _sweep_fall(e: Dictionary, u: float) -> Dictionary:
	var sweep: Touch = e.probe
	var last := float(e.fall_u)
	# The spine turns faster near the ground. Bound its tip travel
	# between successive casts even when a physics step takes a long time.
	var steps := maxi(1, ceili((u - last) * 34.0))
	for i in steps:
		var t := lerpf(last, u, float(i + 1) / steps)
		var root := _root(e, t)
		var tilt := _tilt(t)
		var axis: Vector3 = UP * cos(tilt) + (e.way as Vector3) * sin(tilt)
		e.fall_u = t
		var hit := sweep.first(root + axis * 0.18, root + axis * float(e.body.tall) * 0.93)
		if not hit.is_empty():
			return hit
	return {}


## The edge it turns on. Lying, its back is on the floor and not in it.
func _root(e: Dictionary, u: float) -> Vector3:
	return e.body.global_position + UP * (0.05 + float(e.body.wide) * 0.4 * u) + (e.way as Vector3) * 0.16


func _fall_on(e: Dictionary, hit: Dictionary) -> void:
	var body: Walker = e.body
	var p: VoxelPart = hit.part
	var f: Fighter = p.fighter
	# (His Ward is between them whichever way it leans: it is asked from where the statue stands, and it does not go down with him.)
	var from := (f.torso.global_position - body.global_position).slide(UP).normalized()
	if DuelWard.covers(f, from) and warded(f, from, hit.at, spec.subject):
		return
	if not prick(f, p, hit.at, e.way, true, true):
		return
	var span := _pin_s * float(home.room.dazes(f))
	if not pinned.is_empty() or Knockback.guarded(f) or span <= 0.0 or f.state != "stand":
		return
	if e.small or f is Creature:
		var ankle_span := float(cfg.ankle_s) * float(home.room.dazes(f))
		if RuneTrap.claim_control(f, ankle_span):
			f.slow(ankle_span, 0.42)
			note("ankle")
	elif RuneTrap.claim_control(f, span):
		f.fall(span)
		if f.state == "down":
			pinned = {"f": f, "body": body, "end": age + span, "from": age, "span": span}
			var dash := DuelDodge.of_fighter(f)
			if dash != null and dash.input != null:
				pinned["pen"] = dash.input
				dash.input.dodge_pressed.connect(_wriggle)
			# It takes him down with it: his feet stay, his head goes the furthest.
			var foot := body.global_position.y
			for p_: VoxelPart in f.parts:
				if is_instance_valid(p_) and not p_.severed and not p_.missing and not p_.freeze:
					var high := clampf((p_.global_position.y - foot) / 1.6, 0.0, 1.0)
					p_.apply_central_impulse(((e.way as Vector3) * float(cfg.slam_mps) + Vector3.DOWN * float(cfg.slam_mps) * 0.9) * high * float(home.room.yields(f)) * p_.mass)
			note("pin", f)


func _statue(e: Dictionary, dt: float) -> void:
	var body: Statue = e.body
	if not body.step(dt):
		_show(e)
		# It turns to him while it comes up, and never again after.
		if is_instance_valid(body) and not body.dead and e.mode in ["bolt", "burst", "nova", "rune"] and is_instance_valid(e.of) and eligible(e.of):
			var d := ((e.of as Fighter).torso.global_position - body.global_position).slide(UP)
			if d.length() > 0.3:
				e.way = d.normalized()
		return
	if float(e.top) >= 0.0:
		_topple(e, dt)
	elif e.mode == "guard":
		_guard_step(e, dt)
	elif e.mode == "beam":
		_ram(e, dt)
	else:
		_stand_or_glide(e, dt)
	_show(e)


func _show(e: Dictionary) -> void:
	if is_instance_valid(e.look) and is_instance_valid(e.body):
		var u := float(e.get("fall_u", 0.0))
		e.look.pose(_root(e, u) - (e.way as Vector3) * 0.16 if float(e.top) >= 0.0 else e.body.global_position, e.way, float(e.tilt), float(e.body.growth))


func _lean(e: Dictionary, over := false) -> void:
	var body: Statue = e.body
	var probe := Touch.new()
	probe.mount(body, body, 0.15 if e.small else 0.22)
	if e.mode == "guard":
		for p: VoxelPart in source.parts:
			if is_instance_valid(p):
				probe.add_exception(p)
	for o: Dictionary in statues:
		if o.body != body and is_instance_valid(o.body):
			probe.add_exception(o.body)
	e.probe = probe
	e.fall_u = 0.0
	e.top = age
	if over:
		e["over"] = true
	cue("ice_crack", body.global_position + UP * body.tall * 0.8)
	note("tipping", e.way)


func _topple(e: Dictionary, _dt: float) -> void:
	var body: Statue = e.body
	var stage := (age - float(e.top)) / float(cfg.tilt_s)
	var u := minf(stage, 1.0)
	if not e.struck:
		var hit := _sweep_fall(e, u)
		e.tilt = _tilt(float(e.fall_u))
		if hit.is_empty() and u < 1.0:
			return
		e.struck = true
		e["down_at"] = age
		if hit.get("blocked", false):
			_break(e, "blocked")
			return
		if hit.is_empty():
			note("dodged")
			_break(e, "burst")
			return
		_fall_on(e, hit)
		# It cannot become an invisible obstacle during recovery.
		body.collision_layer = 0
		body.collision_mask = 0
		cue("ice_crack", body.global_position)
		cue("impact_ice_body", hit.at)
	e.fall_u = maxf(float(e.fall_u), u)
	e.tilt = _tilt(float(e.fall_u)) if pinned.get("body") != body else maxf(float(e.tilt), minf(_tilt(float(e.fall_u)), _lies_on(e, pinned.f)))
	if u >= 1.0 and age >= float(e.down_at) + (_pin_s if pinned.get("body") == body else 0.12):
		_break(e, "thawed" if pinned.get("body") == body else "burst")


## How far over it can go while he is under it: it lies on him, not in him.
func _lies_on(e: Dictionary, f: Fighter) -> float:
	var root := _root(e, 1.0)
	var most := PI * 0.5
	for p: VoxelPart in f.parts:
		if not is_instance_valid(p) or p.severed or p.missing or not (p == f.head or p == f.torso or String(p.part_name).begins_with("thigh")):
			continue
		var d := (p.global_position - root).dot(e.way)
		if d > 0.3 and d < float(e.body.tall):
			most = minf(most, PI * 0.5 - atan2(maxf(0.0, p.global_position.y + p.half_ext.x + float(e.body.wide) * 0.35 - root.y), d))
	return most


func _stand_or_glide(e: Dictionary, dt: float) -> void:
	var body: Statue = e.body
	var waits: bool = e.mode in WAITS
	if e.mode == "nova" or e.mode == "rune":
		if age >= float(e.born) + float(cfg.rise_s) + (float(cfg.nova_wait_s) if e.mode == "nova" else 0.12):
			_lean(e)
		return
	if e.mode == "raise":
		var foe := _nearest(body.global_position, 14.0)
		if foe != null:
			var to := (foe.torso.global_position - body.global_position).slide(UP).normalized()
			var turn := clampf((e.way as Vector3).signed_angle_to(to, UP), -2.6 * dt, 2.6 * dt)
			e.way = (e.way as Vector3).rotated(UP, turn)
	var f := _victim(body, e)
	if f != null:
		if waits:
			var dir := (f.torso.global_position - body.global_position).slide(UP).normalized()
			if not dir.is_zero_approx():
				e.way = dir
		_lean(e)
		return
	if waits:
		return
	if (e.start as Vector3).distance_to(body.global_position) > float(cfg.small_go_m if e.small else cfg.go_m):
		_lean(e)
		return
	if not _glide(e, float(cfg.small_mps) if e.small else Tuning.f("combo.frozen_dead.speed"), dt):
		_break(e, "blocked")


func _glide(e: Dictionary, mps: float, dt: float) -> bool:
	var body: Statue = e.body
	var a := body.global_position
	var next := body.floor_at(a + (e.way as Vector3) * dt * mps)
	if not next.is_finite() or body.move_and_collide(next - a) != null:
		return false
	if not told.has("glide") and body.global_position.distance_to(e.start) > 0.24:
		note("glide")
	if (e.trail as Vector3).distance_to(body.global_position) > 0.26:
		e.trail = body.global_position
		home.scar.mark(body.global_position, 0.22 if e.small else 0.34, "frost")
		splash(body.global_position + UP * 0.05, UP - (e.way as Vector3), 3, 1.1, 0.045, Frost.ICE)
	return true


## The Ray's: it does not fall. It takes him along two metres like a post and goes to pieces.
func _ram(e: Dictionary, dt: float) -> void:
	var body: Statue = e.body
	if e.has("shove"):
		var f: Fighter = e.shove.f if is_instance_valid(e.shove.f) else null
		if f == null or age > float(e.shove.end) or not eligible(f) or not carry(f, (e.way as Vector3) * float(cfg.ram_mps), 60.0, dt):
			_break(e, "burst")
			return
		var a := body.global_position
		var next := body.floor_at(a + (e.way as Vector3) * float(cfg.ram_mps) * dt * 0.92)
		if next.is_finite():
			body.global_position = next
		return
	for f: Fighter in others():
		if not eligible(f):
			continue
		var at := body.global_position + UP * 0.9
		var point := skin_at(f, at)
		if (point - at).slide(UP).length() < float(body.wide) * 0.5 + 0.22 and (point - at).dot(e.way) > -0.05 and absf(point.y - at.y) < 1.3:
			var p := brushes(f, at, 1.2) if f is Creature else f.torso
			if p != null:
				prick(f, p, p.global_position, e.way, true, true)     # (the ray has often had its share already: the post still pushes)
			if p == null or blocked.has(f.get_instance_id()):
				_break(e, "blocked")
				return
			var span := float(cfg.ram_m) / float(cfg.ram_mps) * float(home.room.dazes(f))
			if span > 0.0 and not Knockback.guarded(f) and RuneTrap.claim_control(f, span):
				e["shove"] = {"f": f, "end": age + span}
				body.collision_mask = 0
				body.pass_by(f)
				note("rammed", f)
				cue("impact_ice_body", p.global_position)
			else:
				_break(e, "burst")
			return
	if (e.start as Vector3).distance_to(body.global_position) > float(cfg.beam_go_m) or not _glide(e, float(cfg.ram_mps), dt):
		_break(e, "blocked")


## The Imbue's: it keeps behind its owner. Who grips or strikes him from close gets it on his head.
func _guard_step(e: Dictionary, dt: float) -> void:
	var body: Statue = e.body
	if coat <= 0.0 and _answer.is_empty() and not e.has("call"):
		_break(e, "thawed")
		return
	if e.has("call"):
		var foe: Fighter = e.call if is_instance_valid(e.call) and eligible(e.call) else null
		if foe == null:
			_break(e, "thawed")
			return
		var to := (foe.torso.global_position - body.global_position).slide(UP)
		e.way = to.normalized()
		if to.length() < float(cfg.reach_m) or age > float(e.called) + 0.5:
			_lean(e)
			return
		_slip(body, foe.torso.global_position - e.way * float(cfg.reach_m) * 0.8 + (e.way as Vector3).cross(UP) * 0.5, 7.0, dt)
		return
	var back := -_facing(source)
	e.way = -back
	_slip(body, _foot(source) + back * float(cfg.guard_m), float(cfg.guard_mps), dt)


func _slip(body: Statue, to: Vector3, mps: float, dt: float) -> void:
	var step_ := (to - body.global_position).slide(UP).limit_length(mps * dt)
	if step_.length() < 0.0005:
		return
	var next := body.floor_at(body.global_position + step_)
	if next.is_finite():
		body.move_and_collide(next - body.global_position)


func _answer_grab() -> void:
	var asked := _answer.duplicate()
	if asked.is_empty() and coat > 0.0 and is_instance_valid(source.grabbed_by) and source.grabbed_by is Fighter:
		asked = coat_grab(source.grabbed_by, source.torso.global_position)
	super()
	if asked.is_empty():
		return
	for e: Dictionary in statues:
		if e.mode == "guard" and not e.has("call"):
			for f: Fighter in others():
				if coat_from(f, asked) and f.torso.global_position.distance_to(source.torso.global_position) <= float(cfg.grab_m):
					e["call"] = f
					e["called"] = age
					note("called", f)
					break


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
			if is_instance_valid(e.look):
				e.look.queue_free()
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
		if is_instance_valid(e.look):
			e.look.shatter(e.way, 0.8)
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
		if is_instance_valid(e.body) and not (e.print as Array).is_empty():
			_old_print(e, out)
	for e: Dictionary in stores:
		if is_instance_valid(e.p):
			Frost.seal(out, e.p.global_position, age)


## A thing that lay on the floor and stands again: its own cells in ice, no likeness of anybody.
func _old_print(e: Dictionary, out: Array) -> void:
	var d: Vector3 = e.way
	var side := d.cross(UP)
	var tilt := float(e.tilt)
	var up := UP * cos(tilt) + d * sin(tilt)
	var front := up.cross(side)
	var root := _root(e, float(e.get("fall_u", 0.0)))
	var k: float = e.body.tall / 1.78
	for v: Array in e.print:
		var p: Vector3 = v[0] * k
		if p.y > float(e.body.growth) * e.body.tall:
			continue
		out.append(VoxelShape.cube(root + side * p.x + up * p.y + front * p.z, 0.126 * k, v[1], 0.16, 1.0, 0.9))
	for i in 5:
		var rim := side.rotated(up, TAU * i / 5.0)
		Rib.bone(out, root + rim * 0.21 * k, root + rim * 0.15 * k + up * (1.2 + 0.15 * sin(i * 2.04)) * k * float(e.body.growth), 0.077 * k, Frost.CYAN if i % 2 else Frost.WHITE)
