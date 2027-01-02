extends "res://scripts/duel/pairs/pair_forms.gd"
## SPINNER (Animation + Air). The hall's own table stands up on its edge, comes down the lane turning like a coin, slaps him out of it
## SIDEWAYS, and rings down flat, quicker and quicker: then it is cover. Right or left as the flick of the drawing went. How it
## stands and strikes is CoinSpin's, who holds it WholeMover's. Where the hall has none that fits (or may not be touched: ranked,
## exams, campaign), a round oak table of the spell's own stands beside the caster from the first tick.
## The hall's table is looked for up to find_m away. It goes straight at him, or round one corner (`bend`) where something is between.
const Coin := preload("res://scripts/duel/pairs/coin_spin.gd")
const Whole := preload("res://scripts/duel/pairs/whole_mover.gd")
var mover: Whole
var coins: Array = []
var side := 1.0              # right of the aim, or left
var centre := Vector3.ZERO
var slots: Array = []        # wall: where each stands
var along := Vector3.ZERO
var handed := {}             # body id -> {body, to, t, mps} on his way along the row or round the ring
var spun := 0
var stand := Vector3.ZERO    # where the thing chosen last stands up
var bend := Vector3.INF      # and the corner it goes round on its way (INF: none)
var _last := -9.0


func start() -> void:
	mover = Whole.of(court)
	var dir := Vector2.ZERO
	if ev.result != null:
		dir = ev.result.ending_direction
	side = -1.0 if dir.x < -0.05 else 1.0
	super()


func release_look() -> Dictionary:
	return {"chunks": [Color("8a5a32"), Color("b07a48")], "sparks": [Color("eef3f0"), Color("fff6dd")], "light": Color("eef3f0"), "n": 9}


# ------------------------------------------------------------------------------------------------ which thing

## A table, a crate, a chest: wide enough to be seen, not so long that it is a bench.
func _round(b: Breakable, size: Vector3) -> bool:
	var long := maxf(size.x, size.z)
	var broad := minf(size.x, size.z)
	return long < broad * float(cfg.ratio) and long <= float(cfg.long_m) and broad >= float(cfg.broad_m) and size.y <= float(cfg.high_m) and not b.has_meta(Whole.HOLD) \
		and not (b.has_method(&"kg") and float(b.call(&"kg")) < float(cfg.light_kg))


func _small(b: Breakable, size: Vector3) -> bool:
	return maxf(size.x, maxf(size.y, size.z)) < 0.75 and minf(size.x, size.z) > 0.2


## The nearest of the hall's that has room to stand up and a free way to `to` which does not lead through the caster: straight if
## one has that, else round one corner by a point of the lane (`bend`). Where it is to stand up is left in `stand`: a table against
## a column comes out from it first.
func _hall(from: Vector3, reach: float, to: Vector3, ok: Callable) -> Breakable:
	bend = Vector3.INF
	var near_ := mover.find(from, reach, ok, null, source.slot)
	if not to.is_finite():
		return near_[0] if not near_.is_empty() else null
	var rows := []      # [thing, its radius, where it may stand up]
	for b: Breakable in near_.slice(0, 4):
		var box := _box(b)
		var r := maxf(box.size.x, box.size.z) * 0.5
		var skip: Array[RID] = [b.get_rid()]
		var mid := b.global_transform * Vector3(box.get_center().x, 0, box.get_center().z)
		var stands := []
		for k in 33:
			var off: Vector3 = Vector3.ZERO if k == 0 else Vector3(cos(TAU * k / 8.0), 0, sin(TAU * k / 8.0)) * float([0.45, 0.85, 1.5, 2.2][(k - 1) / 8])
			if k > 8 and (not _free_way(mid + off * 0.4, off * 0.6, 0.3, skip) or stands.size() > 5):
				continue
			if not _free_way(mid + off, Vector3.ZERO, r, skip):
				continue
			if (to - mid - off).slide(UP).length() < float(cfg.hall_m) and _leg(mid + off, to, r, skip, r + 0.2):
				stand = mid + off
				return b
			# (Places that are no better than one already noted are left out: what bars one of them bars them all.)
			if not stands.any(func(s: Vector3) -> bool: return s.distance_to(mid + off) < 0.8):
				stands.append(mid + off)
		rows.append([b, r, stands, skip])
	# (Where his foe stands close behind something, it may end up to 2.4 m short of him: it rings down there.)
	for short: float in [0.2, 2.4]:
		for row: Array in rows:
			if _round_corner(row[2], to, row[1], row[3], short + (float(row[1]) if short < 1.0 else 0.0)):
				return row[0]
	return null


## A way in two legs, from one of `stands` by a point of the lane or beside him and on to `to`: `stand` and `bend`.
func _round_corner(stands: Array, to: Vector3, r: float, skip: Array[RID], short: float) -> bool:
	var a := feet_point()
	var line := (to - a).slide(UP)
	var side_ := line.cross(UP).normalized()
	var ways := []
	for on: float in [0.35, 0.5, 0.2, 0.65, 0.8, 1.0, 1.2]:
		for wide: float in [0.0, 0.9, -0.9, 1.8, -1.8, 2.7, -2.7, 3.6, -3.6]:
			var p := a + line * on + side_ * wide
			if (to - p).slide(UP).length() > 1.6 + maxf(0.0, short - 1.2) and _free_way(p, Vector3.ZERO, r, skip) and _leg(p, to, r, skip, short):
				ways.append(p)
	for s: Vector3 in stands.slice(0, 6):
		for p: Vector3 in ways:
			if s.distance_to(p) > 0.8 and s.distance_to(p) + p.distance_to(to) < float(cfg.hall_m) + 2.0 and _leg(s, p, r, skip):
				stand = s
				bend = p
				return true
	return false


## One straight leg of its way, free of the hall and of its caster. `short`: it need not come quite there.
func _leg(a: Vector3, to: Vector3, r: float, skip: Array[RID], short := 0.0) -> bool:
	var d := (to - a).slide(UP)
	if d.length() < 1.2:
		return false
	var me := (source.torso.global_position - a).slide(UP)
	var on := me.dot(d.normalized())
	if on > -0.5 and on < d.length() and absf(me.cross(d.normalized()).y) < r + float(cfg.clear_m):
		return false
	return _free_way(a, d.limit_length(maxf(0.1, d.length() - short)), r, skip)


## A turning thing of that radius can go from `a` along `d`.
func _free_way(a: Vector3, d: Vector3, r: float, skip: Array[RID]) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var c := CylinderShape3D.new()
	c.radius = r * 0.97
	c.height = 0.5
	q.shape = c
	q.transform.origin = a + UP * (float(cfg.step_m) + 0.3)
	q.collision_mask = VoxelPart.LAYER_WORLD
	q.exclude = skip
	var space := get_world_3d().direct_space_state
	if not space.intersect_shape(q, 1).is_empty():
		return false
	q.motion = d
	return space.cast_motion(q)[0] > 0.999


## One of the spell's own, near `at`.
func _own(kind: String, spot: Vector3, yaw := 0.0) -> Breakable:
	for k in 17:
		var off := Vector3.ZERO if k == 0 else Vector3(cos(TAU * k / 8.0), 0, sin(TAU * k / 8.0)) * (0.5 if k < 9 else 1.0)
		var foot := ground(spot + off + UP * 0.4)
		if foot.is_finite() and sees(source.torso.global_position, foot + UP * 0.7):
			var b := mover.bring(kind, foot, yaw)
			if b != null:
				stand = foot
				return b
	return null


## The table for a thing that is to go to `to`: the hall's or its own beside him.
func _table(to: Vector3, reach := -1.0) -> Breakable:
	var b := _hall(source.torso.global_position, float(cfg.find_m) if reach < 0.0 else reach, to, _round)
	if b != null:
		note("hall", b.get_instance_id())
		return b
	bend = Vector3.INF
	# Beside him, from where it has a free way, straight or round a corner; where there is none at all, simply beside him.
	var f := flat_aim()
	var spots := []
	for a: float in [1.1, -1.1, 0.75, -0.75, 1.5, -1.5, 2.0, -2.0]:
		for far: float in [1.55, 2.2]:
			var spot := feet_point() + f.rotated(UP, a * -side) * far
			if sees(source.torso.global_position, spot + UP * 0.7) and _free_way(spot, Vector3.ZERO, 0.75, []):
				spots.append(spot)
	var first := spots.filter(func(p: Vector3) -> bool: return _free_way(p, (to - p).slide(UP).limit_length(maxf(0.1, (to - p).slide(UP).length() - 0.95)), 0.75, []))
	if first.is_empty() and _round_corner(spots, to, 0.75, [], 0.95):
		first = [stand]
	for spot: Vector3 in first + spots:
		b = mover.bring("round", ground(spot + UP * 0.4), ev.caster.face_yaw)
		if b != null:
			stand = b.global_position
			note("own", b.get_instance_id())
			return b
		bend = Vector3.INF
	note("no_room")
	return null


func _spin(b: Breakable, o: Dictionary) -> Coin:
	if b == null:
		return null
	o.merge({"side": side})
	var c: Coin = Coin.take(self, b, o)
	if c == null:
		note("no_room")
		return null
	coins.append(c)
	spun += 1
	note("stands", b.get_instance_id())
	return c


## Where it is to go: to the floor he points at, or to the feet of whom his look passes on the way there. Read once.
func _mark() -> Vector3:
	var at := ground(ev.lock_point + UP * 0.2, 6.0)
	if not at.is_finite():
		at = feet_point() + flat_aim() * 8.0
	var a := feet_point()
	var d := (at - a).slide(UP)
	var best := INF
	for f: Fighter in others():
		var to := (f.torso.global_position - a).slide(UP)
		var on := to.dot(d.normalized())
		if on > 0.5 and on < best and on < d.length() + 1.5 and absf(to.cross(d.normalized()).y) < float(cfg.look_m):
			var foot := ground(f.torso.global_position, 4.0)
			if foot.is_finite():
				best = on
				at = foot
	return at


# ------------------------------------------------------------------------------------------------ the eight

func bolt() -> void:
	var to := _mark()
	if to.distance_to(feet_point()) < 1.5:
		to = feet_point() + flat_aim() * 6.0
	var b := _table(to)
	if b != null:
		_spin(b, {"way": to - stand, "at": stand, "m": maxf(float(cfg.run_m), (to - stand).slide(UP).length() + 0.5), "bend": bend, "to": to})


## Up to four small round things low over the floor in a fan: each one ankle.
func burst() -> void:
	var f := (_mark() - feet_point()).slide(UP).normalized()
	var near_ := mover.find(source.torso.global_position, float(cfg.burst_find_m), _small, null, source.slot)
	for i in 4:
		var way := f.rotated(UP, deg_to_rad(float(cfg.fan_deg)) * [0.0, 1.0, -1.0, 2.0][i])
		var b: Breakable = near_.pop_front() if not near_.is_empty() else _own("stool", feet_point() + way * 0.95)
		if b != null:
			var to := feet_point() + way * float(cfg.burst_m)
			_spin(b, {"way": to - b.global_position, "m": (to - b.global_position).slide(UP).length(), "side": side if i % 2 == 0 else -side, "mps": float(cfg.burst_mps), "bats": 0.0})


## Held: a round shield that turns before him. Let go, it runs.
func beam() -> void:
	super()
	var spot := feet_point() + flat_aim() * float(cfg.shield_m)
	var b := _hall(spot, float(cfg.near_m), Vector3.INF, _round)
	if b == null:
		b = _own("round", spot)
	var c := _spin(b, {"at": spot, "then": Coin.HOLD, "bats": float(cfg.small_J)})
	if c == null:
		held = -1.0


func wall() -> void:
	along = flat_aim().cross(UP).normalized()
	slots = row(3, float(cfg.wall_m) * 0.33)
	for i in slots.size():
		var b := _hall(slots[i], float(cfg.near_m), Vector3.INF, _round)
		if b == null:
			b = _own("round", slots[i])
		var c := _spin(b, {"at": slots[i], "then": Coin.HOLD, "side": side if i % 2 == 0 else -side})
		if c != null:
			c.end = float(cfg.wall_s)
			c.hands = _hand_on
	lasting = not coins.is_empty()


func nova() -> void:
	centre = feet_point()
	for i in 2:
		var spot := centre + flat_aim().rotated(UP, PI * (0.5 + i)) * float(cfg.ring_m)
		var b := _hall(spot, float(cfg.near_m), Vector3.INF, _round)
		if b == null:
			b = _own("round", spot)
		var c := _spin(b, {"at": spot, "then": Coin.HOLD})
		if c != null:
			c.end = INF
			c.hands = _hand_round
			c.set_meta(&"turn", PI * (0.5 + i))


## One corner of the nearest table is lifted already: who crosses the mark has it come through him from the side.
func rune() -> void:
	var at := spot_ahead()
	if not at.is_finite():
		note("no_room")
		return
	var b := _hall(at, float(cfg.rune_find_m), at, _round)
	if b == null:
		var r := flat_aim().cross(UP).normalized() * side
		b = _own("round", at - r * 2.4)
		if b == null:
			b = _own("round", at + r * 2.4)
	if _spin(b, {"way": at - stand, "at": stand, "wait": true}) != null:
		set_trap(at, float(cfg.rune_r))


func raise() -> void:
	var at := spot_ahead()
	if not at.is_finite():
		at = feet_point() + flat_aim() * 3.0
	var b := _hall(at, float(cfg.near_m), Vector3.INF, _round)
	if b == null:
		b = _own("round", at)
	var c := _spin(b, {"at": at, "then": Coin.HOLD})
	if c != null:
		c.w = -side * TAU / float(cfg.raise_turn_s)
		c.end = float(cfg.raise_s)
		lasting = true


## For a while the next loose thing his foot finds gets up and goes where he looks.
func imbue() -> void:
	coat = float(cfg.coat_s)
	lasting = true
	if mover.find(source.torso.global_position, 1.2, _either, null, source.slot).is_empty():
		_own("stool", feet_point() + flat_aim() * 1.1)


func _either(b: Breakable, size: Vector3) -> bool:
	return _small(b, size) or _round(b, size)


# ------------------------------------------------------------------------------------------------ each step

func work(dt: float) -> void:
	match spec.form:
		"beam": _shield(dt)
		"nova": _ring(dt)
		"rune": _sleep()
		"imbue": _kick()
	_passing(dt)
	for c: Coin in coins:
		if retired:
			c.let_down()
		c.step(dt)
	coins = coins.filter(func(c: Coin) -> bool: return c.alive())


func busy() -> bool:
	return not coins.is_empty() or not handed.is_empty()


func _shield(dt: float) -> void:
	var s := stream(dt)
	if coins.is_empty():
		held = -1.0
		return
	var c: Coin = coins[0]
	if s.is_empty() or held > float(cfg.beam_s):
		held = -1.0
		if c.state == Coin.HOLD and c.end == INF:
			var mark: Vector3 = ev.aim_fn.call() if ev.aim_fn.is_valid() else ev.lock_point
			c.way = (mark - c.at).slide(UP).normalized() if (mark - c.at).slide(UP).length() > 0.5 else flat_aim()
			c.left = float(cfg.beam_run_m)
			c.bats = float(cfg.bat_J)
			c.state = Coin.RUN
			c.t = 0.0
			note("released")
		elif c.state == Coin.STAND:
			c.then = Coin.RUN
			c.left = float(cfg.beam_run_m)
		return
	if c.state != Coin.HOLD:
		return
	var d: Vector3 = s.dir.slide(UP).normalized()
	c.way = d
	var goal: Vector3 = feet_point() + d * float(cfg.shield_m)
	var next: Vector3 = c.at.move_toward(goal, float(cfg.shield_mps) * dt)
	if c.bar(next).is_empty():
		c.at = next


func _ring(dt: float) -> void:
	for c: Coin in coins:
		if c.state != Coin.HOLD or not c.has_meta(&"turn"):
			continue
		var a := float(c.get_meta(&"turn")) - side * TAU / float(cfg.nova_s) * dt
		c.set_meta(&"turn", a)
		var next := centre + flat_aim().rotated(UP, a) * float(cfg.ring_m)
		var floor_: Vector3 = c._floor(next, 1.2)
		c.way = (next - c.at).slide(UP).normalized()
		if c.t >= float(cfg.nova_s) or not floor_.is_finite() or absf(floor_.y - centre.y) > 0.4 or not c.bar(next).is_empty():
			c.ring()
			continue
		c.at = Vector3(next.x, floor_.y, next.z)


func _sleep() -> void:
	if coins.is_empty():
		trap = {}
		return
	var c: Coin = coins[0]
	if trap.is_empty():
		if c.state == Coin.WAIT:
			c.let_down()
		return
	var at: Vector3 = trap.at
	if sprung() != null:
		trap = {}
		cue("rune_trigger", at)
		c.go(at, float(cfg.rune_s))


func _kick() -> void:
	if coat <= 0.0 or spun >= 2 or age - _last < 0.5 or not source.alive:
		return
	var me := source.torso.global_position
	for b: Breakable in mover.find(me, float(cfg.kick_m), _either, null, source.slot):
		var box: AABB = _box(b)
		var near_ := b.global_transform * (b.global_transform.affine_inverse() * Vector3(me.x, b.global_position.y + 0.2, me.z)).clamp(box.position, box.end)
		if (near_ - me).slide(UP).length() > float(cfg.touch_m):
			continue
		var look := Vector3(sin(ev.caster.face_yaw), 0, cos(ev.caster.face_yaw))
		_last = age
		note("kicked", b.get_instance_id())
		_spin(b, {"way": look, "m": float(cfg.imbue_m), "side": side if spun % 2 == 0 else -side})
		return


static func _box(b: Breakable) -> AABB:
	var h := Whole.Held.new()
	h.b = b
	Whole.measure(h)
	return h.box


# ------------------------------------------------------------------------------------------------ handing on

## The row turns like cogs: whom the first touches is handed from one to the next and put out at the far end.
func _hand_on(c: Coin, f: Fighter, _parts: Array) -> void:
	if handed.has(f.get_instance_id()) or warded(f, flat_aim(), c.h.middle(), "animation"):
		return
	var mid: Vector3 = slots[slots.size() / 2]
	var s := (f.torso.global_position - mid).dot(along)
	var way := along * (-1.0 if s > 0.0 else 1.0)
	if absf(s) < 0.4:
		way = along * side
	var far := float(cfg.wall_m) * 0.5 + 0.9
	_pass(f, {"way": way, "left": far + absf(s) if s * way.dot(along) < 0.0 else far - absf(s), "mps": float(cfg.wall_m) / float(cfg.pass_s), "mid": mid})


func _pass(f: Fighter, o: Dictionary) -> void:
	if c_braced(f):
		note("braced", f.get_instance_id())
		handed[f.get_instance_id()] = {"f": f, "left": 0.0, "t": 0.0, "mps": 0.0, "way": Vector3.ZERO, "rest": 1.5}
		return
	o.merge({"f": f, "t": 0.0, "rest": 0.8})
	handed[f.get_instance_id()] = o
	struck[f.get_instance_id()] = true
	body_affected.emit(f)
	note("swept", f.get_instance_id())
	cue("log_land", f.torso.global_position)
	if is_instance_valid(duel) and not f is Creature:
		duel.credit(f.slot, source.slot)


func c_braced(f: Fighter) -> bool:
	return not coins.is_empty() and (coins[0] as Coin).braced(f)


## Carried a quarter of the way round with it and left standing.
func _hand_round(c: Coin, f: Fighter, _parts: Array) -> void:
	if handed.has(f.get_instance_id()) or warded(f, (f.torso.global_position - c.at).slide(UP).normalized(), c.h.middle(), "animation"):
		return
	_pass(f, {"ring": true, "left": float(cfg.ring_m) * PI * 0.5, "mps": float(cfg.round_mps)})


func _passing(dt: float) -> void:
	for id: int in handed.keys():
		var e: Dictionary = handed[id]
		e.t = float(e.t) + dt
		if not is_instance_valid(e.f) or not (e.f as Fighter).alive:
			handed.erase(id)
			continue
		var f: Fighter = e.f
		if float(e.left) <= 0.0 or float(e.t) > 2.0:
			if not e.has("out"):
				e.out = e.t
				note("put_out", f.torso.global_position)
			if float(e.t) - float(e.out) > float(e.rest):
				handed.erase(id)
			continue
		var v: Vector3
		if e.has("ring"):
			var r := (f.torso.global_position - centre).slide(UP)
			v = r.normalized().cross(UP) * side * float(e.mps) + r.normalized() * (float(cfg.ring_m) - r.length()) * 2.0
		else:
			var off := (f.torso.global_position - e.mid as Vector3).slide(UP)
			var wide := off - along * off.dot(along)
			v = e.way * float(e.mps) - wide * 1.5
		carry(f, v, float(cfg.pass_mps2), dt)
		e.left = float(e.left) - float(e.mps) * dt
		if f.state == "stand":
			f.reel_v = v
			f.reel_s = maxf(f.reel_s, 0.12)
			f.reel_t = maxf(f.reel_t, 0.12)


# ------------------------------------------------------------------------------------------------ what counters it

func felt(school: String, at: Vector3, r: float, _energy: float, _from: Vector3) -> void:
	if retired or school != "necromancy":
		return
	for c: Coin in coins:
		if c.h != null and c.h.alive() and c.h.middle().distance_to(at) <= r + 0.6:
			note("seized", at)
			cue("hand_close", at)
			c.let_down()


func hazard(at: Vector3) -> Vector3:
	for c: Coin in coins:
		if c.state in [Coin.STAND, Coin.RUN]:
			var d := (at - c.at).slide(UP)
			if d.dot(c.way) > -0.5 and d.dot(c.way) < c.left + 1.0 and absf(d.cross(c.way).y) < c.half + 0.5:
				return at - (d - c.way * d.dot(c.way)).normalized() * 0.5
		elif c.state == Coin.HOLD and at.distance_to(c.at) < c.half + 0.7:
			return c.at
	return Vector3.INF


## The sleeping mark: a bow of pale air over the floor, open toward the table.
func paint(out: Array) -> void:
	if trap.is_empty():
		return
	var k := 0.7 + 0.3 * sin(age * 2.2)
	for i in 15:
		var a := lerpf(-1.9, 1.9, i / 14.0) + age * 0.25
		var p: Vector3 = trap.at + Vector3(cos(a), 0, sin(a)) * float(trap.r) * 0.85 + UP * 0.05
		out.append(VoxelShape.cube(p, 0.05 + 0.03 * sin(PI * i / 14.0), Color("eef3f0"), 0.45 * k))
