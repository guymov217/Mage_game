extends RefCounted
## HIS WAND IS A FISH. Two and a half seconds long the thing in his fist is wet, silver and alive: it squirts up, he snatches it out of the air,
## it squirts again, and in the end it is on the floor and going away from him in jumps. It is the same Weapon the whole time: let go by
## the hand (as Pry and the wet grip do it), hidden, and given back whole. What he was drawing or had waiting at the tip waits too.
## A row: {id, f, w, side, pen, saved, from, born, phase, at, v, way, twist, stroke, charge, ...}
const UP := Vector3.UP
const Recall := preload("res://scripts/duel/pairs/iron_skid.gd")
const TAG := &"ord_wand_fish"
const LEAPS := [0.35, 0.8, 1.25]
const LEAP_S := 0.36
const BACK := Color("41586a")
const FLANK := Color("cfe3ea")
const BELLY := Color("f8fcff")
const FIN := Color("e79a6a")
const EYE := Color("14181c")
var c: Node
var rows := {}


func _init(cast: Node) -> void:
	c = cast


func turn(f: Fighter) -> bool:
	if f is Creature or not is_instance_valid(f) or not f.alive or f.has_meta(TAG):
		return false
	var pen: Caster = c.home.room.hand(f.slot)
	if not is_instance_valid(pen) or pen.wizard.f != f or not is_instance_valid(pen.input):
		return false
	var side := pen.wizard.wand_side()
	var w := pen.wizard.held_wand()
	if w == null or w != pen.wizard._wand or w.holder != f or w.freeze or f.fixed_hand[side] or w.stuck != null:
		return false
	if c.control(f, float(c.cfg.fish_s)) < float(c.cfg.fish_s) * 0.4:
		c.note("immune", f)
		return false
	# Put by before the hand is empty: an empty hand drops a stroke and a waiting spell for good.
	var input := pen.input
	var row := {"id": f.get_instance_id(), "f": f, "w": w, "side": side, "pen": pen, "stroke": null, "charge": null, "t": 0.0, "leap": -1,
		"phase": "hand", "at": w.global_position, "v": Vector3.ZERO, "way": UP, "gone": 0.0, "drops": 0.0, "seen": w.visible,
		"saved": {"layer": w.collision_layer, "mask": w.collision_mask}, "start": w.global_transform, "swap": false}
	if input.drawing and input.stroke != null and input.human:
		row.stroke = input.stroke
		row["t0"] = input.now() - input._t0
		input.drawing = false
		input.cam.frozen = false      # (he may look about while he has nothing to draw with)
	if pen.charge != null:
		row.charge = pen.charge
		pen.charge = null
		pen.pool.charged = false
	if f.release(side) != w:
		_give_waiting(row)
		return false
	pen.lost_wand(input.dominant_hand)
	w.freeze = true
	w.collision_layer = 0
	w.collision_mask = 0
	w.linear_velocity = Vector3.ZERO
	w.angular_velocity = Vector3.ZERO
	w.visible = false
	# (his wand is drawn by the wizard himself, wherever the Weapon is: Wizard._update_wand asks this)
	row["grip"] = w.get_meta(&"aq_grip") if w.has_meta(&"aq_grip") else null
	w.set_meta(&"aq_grip", Transform3D(Basis.from_scale(Vector3.ONE * 0.001), Vector3.ZERO))
	f.set_meta(TAG, c)
	rows[row.id] = row
	c.note("wand_fish", w)
	c.cue("mud_splat", w.global_position)
	c.splash(w.global_position, UP, 10, 2.2, 0.03, [BELLY, FLANK], 0.5)
	return true


func fist(q: Dictionary, side := "") -> Vector3:
	return (q.f as Fighter).hand_world(q.side if side == "" else side)


func step(dt: float) -> void:
	for q: Dictionary in rows.values():
		_one(q, dt)


func _one(q: Dictionary, dt: float) -> void:
	var f: Fighter = q.f if is_instance_valid(q.f) else null
	if f == null or not f.alive or not is_instance_valid(q.w) or is_instance_valid(q.w.holder) or not is_instance_valid(q.pen):
		give_back(q)
		return
	q.t += dt
	if q.charge != null:
		q.charge.t0 += dt
	var t: float = q.t
	var hand := fist(q)
	match q.phase:
		"hand":
			q.at = hand
			q.way = UP.lerp(c.flat_aim(), 0.35 * sin(t * 21.0)).normalized()
			if q.leap + 1 < LEAPS.size() and t >= float(LEAPS[q.leap + 1]):
				q.leap += 1
				q.phase = "air"
				q["up"] = t
				q["from"] = hand
				q["side_k"] = 0.12 * (1.0 if q.leap % 2 == 0 else -1.0)
				c.note("leap", hand)
				c.told["leaps"] = int(c.told.get("leaps", 0)) + 1
				c.cue("mud_splat", hand)
				c.splash(hand, UP, 9, 2.6, 0.028, [BELLY, Color("9fd3e6")], 0.6)
			elif q.leap == LEAPS.size() - 1 and t >= 1.6:
				_drop(q)
		"air":
			var u := clampf((t - float(q.up)) / LEAP_S, 0.0, 1.0)
			var right := _front(f).cross(UP)
			q.at = (q.from as Vector3).lerp(hand, u) + UP * 4.0 * float(c.cfg.leap_m) * u * (1.0 - u) + right * float(q.side_k) * sin(u * PI)
			q.way = UP.rotated(right, u * TAU * 0.9)
			_reach(f, q.side, q.at if u > 0.45 else q.at - UP * 0.12, dt)
			_reach(f, "L" if q.side == "R" else "R", q.at - UP * 0.1, dt)
			if q.swap or float(q.pen.input.swap_t) >= 0.0:
				q.side = "L" if q.side == "R" else "R"
				c.note("caught_dry", q.side)
				give_back(q)
				return
			if u >= 1.0:
				q.phase = "hand"
				c.note("snatched", hand)
				c.cue("hand_open", hand)
		"floor":
			_skid(q, dt)
			_reach(f, q.side, q.at, dt * 0.5)
			var gap: Vector3 = (q.at - f.torso.global_position).slide(UP)
			if q.down and gap.length() < float(c.cfg.pick_m):
				c.note("picked_up", q.at)
				give_back(q)
				return
	if t >= float(c.cfg.fish_s) + 0.2:
		give_back(q)


func _front(f: Fighter) -> Vector3:
	var w := f.get_parent() as Wizard
	var yaw: float = w.face_yaw if w != null else f.yaw
	return Vector3(sin(yaw), 0.0, cos(yaw))


func _drop(q: Dictionary) -> void:
	q.phase = "floor"
	var f: Fighter = q.f
	var d := _front(f).rotated(UP, 0.7 if q.side == "R" else -0.7)
	q.v = d * float(c.cfg.skid_mps) + Vector3.DOWN * 0.8   # (it has just been up three times: now it goes down)
	q["down"] = false
	c.note("fell", q.at)


## Down, two flat bounces, then it goes on in jumps of its own, a little shorter each time.
func _skid(q: Dictionary, dt: float) -> void:
	var v: Vector3 = q.v
	v.y -= 9.8 * dt
	var next: Vector3 = q.at + v * dt
	var flat: Vector3 = (next - q.at).slide(UP)
	if float(q.gone) + flat.length() > float(c.cfg.skid_m) or not c.sees(q.at + UP * 0.04, next + UP * 0.04):
		v = Vector3(0.0, v.y, 0.0)
		next = q.at + v * dt
	else:
		q.gone += flat.length()
	var floor_at: Vector3 = c.ground(next + UP * 0.3, 1.7)
	if floor_at.is_finite() and next.y <= floor_at.y + 0.05:
		next.y = floor_at.y + 0.05
		if not q.down:
			q.down = true
			c.note("slap", next)
		c.cue("mud_splat", next)
		c.splash(next, UP, 7, 1.7, 0.026, [BELLY, Color("9fd3e6")], 0.5)
		v = v.slide(UP) * 0.8 + UP * maxf(0.75, 1.35 - float(q.gone) * 0.4)
	c.told["skid_m"] = maxf(float(c.told.get("skid_m", 0.0)), float(q.gone))
	q.at = next
	q.v = v
	var d := v.slide(UP).normalized()
	q.way = (d if not d.is_zero_approx() else c.flat_aim()).rotated(UP, sin(float(q.t) * 13.0) * 0.5)


## His arm goes after it: the forearm is drawn to the thing, no more than an arm's own strength.
func _reach(f: Fighter, side: String, at: Vector3, dt: float) -> void:
	var fore: VoxelPart = f.arm[side].fore
	if not is_instance_valid(fore) or fore.severed or fore.missing or fore.freeze:
		return
	var hand := f.hand_world(side)
	var want := ((at - hand) * 13.0).limit_length(4.5) + f.torso.linear_velocity
	fore.apply_impulse((want - fore.linear_velocity).limit_length(130.0 * dt) * fore.mass, hand - fore.global_position)


func _give_waiting(q: Dictionary) -> void:
	var pen: Caster = q.pen if is_instance_valid(q.pen) else null
	if pen == null:
		return
	if q.charge != null:
		if pen.charge == null and is_instance_valid(q.f) and q.f.alive and pen.wizard.held_wand() != null:
			pen.charge = q.charge
			pen.charge.ev.hand = pen.input.wand_hand()
			pen.pool.charged = true
			c.note("spell_waited", true)
		else:
			pen.charge = q.charge
			pen.drop_charge("wand_lost")
		q.charge = null
	if q.stroke != null:
		var input := pen.input
		if not input.drawing and input.stroke == q.stroke:
			input.drawing = true
			input.cam.frozen = true
			input._t0 = input.now() - float(q.t0)
			if q.side != CastBody.side_of(q.stroke.hand) or pen.wizard.held_wand() == null:
				input.cancel("wand_lost")      # (caught with the other hand: that hand never drew it)
			else:
				c.note("stroke_waited", true)
		q.stroke = null


## A wand again, in his hand, from wherever it lay: every way out goes through here.
func give_back(q: Dictionary) -> void:
	if not rows.has(q.id):
		return
	rows.erase(q.id)
	if is_instance_valid(q.w):
		var w: Weapon = q.w
		w.visible = q.seen
		if q.grip == null:
			w.remove_meta(&"aq_grip")
		else:
			w.set_meta(&"aq_grip", q.grip)
		w.global_position = q.at
		var s := {"f": q.f, "w": w, "side": q.side, "saved": q.saved}
		if Recall.retrieve(s) and is_instance_valid(q.f) and w.holder == q.f:
			c.note("wand_back", w)
			c.splash(q.at, UP, 8, 1.8, 0.028, [Color("ffd36a"), BELLY], 0.4)
			c.cue("hand_open", q.at)
	if is_instance_valid(q.f) and q.f.has_meta(TAG) and q.f.get_meta(TAG) == c:
		q.f.remove_meta(TAG)
	_give_waiting(q)


func clear() -> void:
	for q: Dictionary in rows.values():
		give_back(q)


func paint(out: Array) -> void:
	for q: Dictionary in rows.values():
		if is_instance_valid(q.f):
			fish(out, q.at, q.way, float(c.cfg.fish_m), float(q.t), 1.0 if q.phase != "floor" else 1.3)


## A small wet fish of `size` metres, its middle at `at`, its head toward `way`, bending as it beats.
static func fish(out: Array, at: Vector3, way: Vector3, size: float, t: float, beat := 1.0) -> void:
	way = way.normalized()
	var flat := way.cross(UP)
	flat = Vector3.RIGHT if flat.length() < 0.2 else flat.normalized()
	var high := flat.cross(way).normalized()
	var a := size / 13.0
	for i in 14:
		var u := i / 13.0                                          # 0 nose, 1 the root of the tail
		var bend := sin(t * 26.0 - u * 3.4) * u * u * 0.34 * size * beat
		var mid := at + way * (0.5 - u) * size + flat * bend
		var deep := size * 0.17 * pow(sin(PI * clampf(0.1 + u * 0.86, 0.0, 1.0)), 0.72)
		var n := maxi(1, roundi(deep * 2.0 / a))
		for j in n:
			var h := (j + 0.5) / n * 2.0 - 1.0
			var thick := a * (1.0 + 1.1 * (1.0 - h * h) * sin(PI * clampf(u + 0.08, 0.0, 1.0)))
			var tone := BACK if h > 0.45 else (BELLY if h < -0.35 else FLANK)
			if h > -0.4 and h < 0.5 and (i + j) % 3 == 0:
				tone = Color("8fb9c9")
			for s: float in [-1.0, 1.0]:
				out.append(VoxelShape.cube(mid + high * h * deep + flat * s * thick * 0.4, a * 1.06, tone, 0.0, 0.12, 1.0))
		if i in [4, 5, 6, 7, 8]:
			out.append(VoxelShape.cube(mid + high * (deep + a * (1.0 if i in [5, 6] else 0.5)), a, FIN, 0.0, 0.1, 0.6))
		if i == 5:
			out.append(VoxelShape.cube(mid - high * (deep + a * 0.6), a, FIN, 0.0, 0.1, 0.6))
	var lash := sin(t * 26.0 - 3.7) * 0.42 * size * beat
	var root := at - way * 0.52 * size + flat * lash * 0.9
	for k in range(1, 4):
		for s: float in [-1.0, 1.0]:
			out.append(VoxelShape.cube(root - way * a * k + high * s * a * k * 0.95 + flat * lash * 0.12 * k, a * 1.15, FIN, 0.0, 0.1, 0.6))
	for s: float in [-1.0, 1.0]:
		var eye := at + way * size * 0.37 + high * size * 0.045 + flat * s * a * 0.95
		out.append(VoxelShape.cube(eye, a * 1.25, BELLY, 0.0, 0.1, 1.0))
		out.append(VoxelShape.cube(eye + flat * s * a * 0.4 + way * a * 0.1, a * 0.75, EYE, 0.0, 0.1, 1.0))
