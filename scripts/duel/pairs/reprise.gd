extends "res://scripts/duel/pairs/pair_forms.gd"
## Chaos before Time. No target or moving object is stored in a replay.
## It strikes the original coordinates with the next roll, whoever is there.
const Roll := preload("res://scripts/duel/pairs/reprise_roll.gd")
const Art := preload("res://scripts/duel/pairs/reprise_art.gd")
var first := ""
var hint := ""
var delay := 1.0
var pending := []
var flashes := []
var posts := []
var jet := {}
var rewind := {}
var _sequence := 0
var _next := 0.0
var _answer := -1
var _second := {}
var _boost := 1.0


func _draw() -> void:
	if not first.is_empty():
		return
	var draw := Roll.opening(cfg.pool, cast_id, home.room.seed_of(), float(cfg.tell_k))
	first = draw.id
	hint = draw.hint


func release_look() -> Dictionary:
	_draw()
	var tell := Roll.color(hint)
	return {"chunks": [Art.PINK, Art.VIOLET, tell], "sparks": [Art.GOLD, tell], "light": tell, "n": 15}


func start() -> void:
	_draw()
	delay = Tuning.f("combo.time.replay_s")
	_boost = Tuning.f("chaos.power_ranked" if duel != null and duel.opts.get("ranked", false) else "chaos.power")
	super()


func busy() -> bool:
	return not posts.is_empty() or not pending.is_empty() or not flashes.is_empty() or not rewind.is_empty() or _answer >= 0


func bolt() -> void:
	# Keep Chaos as the physical counter identity until it lands.
	var p := throw_body("chaos", budget * float(cfg.first_k) * _boost, _arrive, Art.flight.bind(hint), ev.tip, ev.aim_dir, by_size("speed_mps"))
	if p != null:
		p.hits = p.bounces + 1
		p.can_sever = false


func _arrive(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if retired or hit.get("curtain", false) or not hit.get("first", false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit:
		note("ward")
		return
	var f: Fighter = hit.get("fighter")
	var at: Vector3 = hit.at
	if f != null:
		if not _hit(f, hit.part, at, hit.dir, first, false):
			return
	else:
		# Keep the clock on this side of the obstruction.
		at += (hit.get("normal", -hit.dir) as Vector3) * 0.061
	_pin(at, hit.dir, float(cfg.echo_m))


func _hit(f: Fighter, p: VoxelPart, at: Vector3, way: Vector3, school: String, again: bool) -> bool:
	if not home.can_hit(f) or f == source or (not f is Creature and friend(f)) or DuelDodge.passing(f):
		return false
	if not is_instance_valid(p) or p.severed or p.missing or not at.is_finite():
		return false
	var id := f.get_instance_id()
	if _second.has(id) or (not again and struck.has(id)):
		return false
	var axis := way.normalized() if not way.is_zero_approx() else flat_aim()
	if spec.form in ["bolt", "burst", "beam"] and warded(f, axis, at, "chaos"):
		return false
	var dir := Roll.axis(school, axis, again)
	var share_k := float(cfg.second_k if again else cfg.first_k) * _boost
	var h := blow(f, p, at, dir, budget * share_k, school, String(Grammar.school(school).damage))
	if h == null:
		return false
	var k := clampf(sqrt(spec.power * share_k), 0.5, 1.0)
	Roll.dress(h, school, k * 0.56)
	eats(h, float(cfg.groove_m) * k)
	if again:
		_second[id] = true
		note("second_hit", school)
	else:
		var speed := float(cfg.wall_recoil_mps if spec.form == "wall" else cfg.recoil_mps) * k / maxf(0.1, Tuning.f("knockback.gain_hit"))
		pay_off(f, dir, speed, Art.dust(school), school)
		note("first_hit", school)
	return true


## The second roll does not exist yet. A dispelled mark never rolls.
func _pin(at: Vector3, dir: Vector3, radius: float, wall: Array = []) -> void:
	if not at.is_finite() or _sequence >= int(cfg.beats):
		return
	_sequence += 1
	var mark := {"at": at, "dir": dir, "r": radius, "born": age, "beat": _sequence, "wall": wall.duplicate()}
	pending.append(mark)
	_flash(mark, first, false)
	note("pinned", at)


func _flash(mark: Dictionary, school: String, again: bool) -> void:
	flashes.append({"at": mark.at, "dir": mark.dir, "r": mark.r, "id": school, "born": age, "wall": mark.wall, "again": again})
	cue(Roll.sound(school), mark.at)


## A repeated shape (line, ring or surface) has the same reach and
## obstruction checks as the first. It never homes in on a former target.
func _area(at: Vector3, dir: Vector3, r: float, school: String, again: bool) -> void:
	for f: Fighter in others():
		var point := skin_at(f, at)
		var p: VoxelPart
		if spec.form in ["nova", "rune", "wall", "raise"]:
			if flat_gap(f, at) > r or absf(point.y - at.y) > 2.9:
				continue
			p = brushes(f, at, r + 1.65) if f is Creature else f.torso
		else:
			p = brushes(f, at, r)
			if p == null:
				continue
			var tr := p.global_transform
			point = tr * (tr.affine_inverse() * at).clamp(-p.half_ext, p.half_ext)
		if p == null or not sees(at, point):
			continue
		var axis := dir if spec.form in ["bolt", "beam", "burst", "imbue"] else (point - at).slide(UP)
		_hit(f, p, point, axis, school, again)


func _repeat(mark: Dictionary) -> void:
	var next := Roll.repeat(cfg.pool, cast_id, home.room.seed_of(), int(mark.beat), first)
	if mark.wall.is_empty():
		_area(mark.at, mark.dir, float(mark.r), next, true)
	else:
		for post: Vector3 in mark.wall:
			_area(post, mark.dir, float(mark.r), next, true)
	_flash(mark, next, true)
	note("replay", {"at": mark.at, "id": next, "elapsed": age - float(mark.born), "beat": mark.beat})


func burst() -> void:
	var from := source.torso.global_position
	var reach := float(cfg.burst_m)
	var half := deg_to_rad(float(cfg.fan_deg))
	# Each spoke has its own location and independent future roll.
	for i: int in [0, -1, 1]:
		var d := flat_aim().rotated(UP, half * 0.67 * i)
		var mark := from + d * reach
		var best := reach
		var chosen: Fighter
		var part: VoxelPart
		for q: Array in near(from, reach):
			var f: Fighter = q[0]
			if struck.has(f.get_instance_id()):
				continue
			var pos := skin_at(f, from)
			var way := (pos - from).slide(UP)
			if way.angle_to(d) > half * 0.36 or way.length() > best + 0.25 or not sees(from, pos):
				continue
			chosen = f
			part = q[2]
			mark = pos
			best = way.length()
		if chosen != null:
			if _hit(chosen, part, mark, d, first, false):
				_pin(mark, d, float(cfg.echo_m))
		elif sees(from, mark):
			_pin(mark, d, float(cfg.echo_m))


func nova() -> void:
	var at := feet_point() + UP * 0.21
	var r := maxf(float(cfg.nova_m), spec.radius_m)
	_area(at, flat_aim(), r, first, false)
	_pin(at, flat_aim(), r)


func wall() -> void:
	var mid := spot_ahead()
	if not mid.is_finite():
		return
	for at: Vector3 in row(int(cfg.wall_n), spec.radius_m):
		if sees(mid + UP * 0.21, at + UP * 0.21):
			posts.append(at + UP * 0.21)
	lasting = not posts.is_empty()


func raise() -> void:
	var at := spot_ahead()
	if at.is_finite() and sees(at + UP * 0.15, at + UP * 1.95):
		posts.append(at + UP * 0.21)
		lasting = true
		cue("chunk_rise", at)


func rune() -> void:
	var at := spot_ahead()
	if at.is_finite():
		set_trap(at, spec.radius_m)
		cue("rune_carve", at)


func imbue() -> void:
	set_coat(_shed)
	cue("orb_seat", source.torso.global_position)


func _shed(h: HitEvent, p: VoxelPart) -> void:
	if retired or coat <= 0.0 or not is_instance_valid(p):
		return
	coat = 0.0
	_answer = h.caster_id
	note("shed", p)
	splash(p.global_position, -h.velocity.normalized(), 9, 1.74, 0.06, [Art.GOLD, Roll.color(hint)])


func _defend() -> void:
	var from := source.torso.global_position
	var who := _answer
	_answer = -1
	for q: Array in near(from, float(cfg.coat_m)):
		var f: Fighter = q[0]
		if f.slot != who:
			continue
		var pos := skin_at(f, from)
		var dir := from.direction_to(pos)
		if sees(from, pos) and _hit(f, q[2], pos, dir, first, false):
			_pin(pos, dir, float(cfg.echo_m))
		break


func _scan() -> void:
	if not trap.is_empty() and age >= float(trap.arm):
		var f := sprung()
		var at: Vector3 = trap.at + UP * 0.21
		if f != null and sees(at, skin_at(f, at)):
			_area(at, flat_aim(), float(trap.r), first, false)
			if not struck.is_empty():
				_pin(at, flat_aim(), float(trap.r))
				trap.clear()
	# A pair of hands can sidestep the visible hourglasses before
	# the first beat. Starting the echo on spawn skipped this warning.
	if posts.is_empty() or (spec.form == "wall" and age < float(cfg.arm_s)):
		return
	var r := float(cfg.wall_m if spec.form == "wall" else cfg.raise_m)
	for p: Vector3 in posts:
		_area(p, flat_aim(), r, first, false)
	if not struck.is_empty():
		_pin(posts[posts.size() / 2], flat_aim(), r, posts if spec.form == "wall" else [])
		posts = []


func work(dt: float) -> void:
	if retired:
		return
	if _answer >= 0 and is_instance_valid(source) and source.alive:
		_defend()
	elif not is_instance_valid(source) or not source.alive:
		_answer = -1
	if not rewind.is_empty() and age >= float(rewind.born) + float(cfg.rewind_s):
		rewind.clear()
	for p: SolidPieces.Piece in thrown:
		if p.ward_hit and not told.has("ward"):
			note("ward")
	jet = stream(dt)
	if age > spec.duration_s:
		posts.clear()
	if age >= _next:
		if not jet.is_empty() and _sequence < int(cfg.beats):
			_next = age + float(cfg.beat_s)
			var f: Fighter = jet.hit.get("fighter")
			if f != null:
				if _hit(f, jet.hit.part, jet.to, jet.dir, first, false) or (struck.has(f.get_instance_id()) and not blocked.has(f.get_instance_id())):
					_pin(jet.to, jet.dir, float(cfg.echo_m))
			elif not jet.hit.is_empty():
				_pin(jet.to - jet.dir * 0.06, jet.dir, float(cfg.echo_m))
		elif not posts.is_empty() or not trap.is_empty():
			_next = age + float(cfg.check_s)
			_scan()
	for mark: Dictionary in pending.duplicate():
		if age >= float(mark.born) + delay:
			pending.erase(mark)
			_repeat(mark)
	flashes = flashes.filter(func(s): return age - float(s.born) < float(cfg.fade_s))


func _near(at: Vector3, p: Vector3, r: float) -> bool:
	return at.distance_to(p) <= r and sees(at, p)


func felt(school: String, at: Vector3, r: float, _energy: float, _from: Vector3) -> void:
	if retired:
		return
	if school == "time":
		for p: SolidPieces.Piece in thrown:
			if p.in_flight() and _near(at, p.pos, r + p.radius):
				rewind = {"at": p.pos, "born": age, "to": ev.tip}
				p.state = SolidPieces.GONE
				note("rewound", p.pos)
				cue("rain_blown", p.pos)
		return
	if school != "chaos":
		return
	for mark: Dictionary in pending.duplicate():
		var near_mark := _near(at, mark.at, r)
		for point: Vector3 in mark.wall:
			near_mark = near_mark or _near(at, point, r)
		if near_mark:
			pending.erase(mark)
			cue("snow_glint", mark.at)
			note("scrambled", mark.at)


func hazard(at: Vector3) -> Vector3:
	if not trap.is_empty() and near_flat(trap.at, at, float(trap.r)):
		return trap.at
	for p: Vector3 in posts:
		if near_flat(p, at, float(cfg.wall_m if spec.form == "wall" else cfg.raise_m)):
			return p
	for m: Dictionary in pending:
		if m.wall.is_empty() and near_flat(m.at, at, float(m.r)):
			return m.at
		for p: Vector3 in m.wall:
			if near_flat(p, at, float(m.r)):
				return p
	return Vector3.INF


func retire() -> void:
	super()
	pending.clear()
	flashes.clear()
	posts.clear()
	trap.clear()
	jet.clear()
	rewind.clear()
	held = -1.0
	coat = 0.0
	_answer = -1
	for p: SolidPieces.Piece in thrown:
		if p.in_flight():
			p.state = SolidPieces.GONE


func paint(out: Array) -> void:
	Art.paint(self, out)


func glows() -> Array:
	if not flashes.is_empty():
		return [{"at": flashes[-1].at, "c": Roll.color(flashes[-1].id), "e": 2.6, "r": 3.35}]
	return [] if pending.is_empty() else [{"at": pending[0].at, "c": Art.GOLD, "e": 1.1, "r": 2.05}]
