extends "res://scripts/duel/pairs/wind_lane.gd"
## A HUNDRED YEARS GO BY ON WHAT THE WIND TOUCHES. Wood, straw and ice do not break: they go grey from the side of the wind,
## crack along the grain and shed dust, and stand there looking like cover for ten seconds. The first body that leans on it,
## lands on it, sits on it or runs into it, or the first shot, and all of it runs down in splinters and dust. That goes for
## whoever cast it too. Stone only loses a skin; clay and stone are still cover. Nobody is held by it.
const Room := preload("res://scripts/duel/pairs/loose_room.gd")
const Push := preload("res://scripts/duel/pairs/true_push.gd")
const Years := preload("res://scripts/duel/pairs/weather_age.gd")
const Wear := preload("res://scripts/duel/pairs/weather_art.gd")
var faces := {}
var weather_marks := []
var _aged := {}
var _scrambled := false
var _pulse := 0.0
var _shoe := 0.0
var _once := {}
var old := []             # what has been aged: {b, id, end, hp, from, born, wear: ShaderMaterial, box}
var aged_n := 0
var boards := {}          # the rune's old boards: {at, r, step, gone}
var clouds := []          # dust of what has run down: {at, r, born}
var _next_age := 0.0
var _tapped := {}


func release_look() -> Dictionary:
	return {"chunks": Wear.AMBER, "sparks": Wear.THREAD, "light": Wear.THREAD[1], "n": 13}


func trace_look() -> Dictionary:
	return {"kind": "plaster", "colors": Wear.THREAD, "fill": 0.11, "size": 0.051, "top": 0.93,
		"climb_s": 0.19, "burn_s": 0.08, "linger_s": 0.79}


func bolt() -> void:
	wind(ev.tip, ev.aim_dir, float(cfg.far_m), 0.0, float(cfg.half_deg), float(cfg.span_s))
	cue("snow_wind", ev.tip)


func burst() -> void:
	var at := source.torso.global_position
	wind(at, flat_aim(), float(cfg.ring_m), 1.37, 0.0, float(cfg.span_s), 1.0, true)
	cue("snow_wind", at)


func nova() -> void:
	var at := source.torso.global_position - UP * 0.31
	wind(at, flat_aim(), maxf(spec.radius_m, float(cfg.ring_m)), 1.43, 0.0, float(cfg.span_s), 1.0, true)
	cue("snow_wind", at)


func beam_wide() -> float:
	return float(cfg.ray_m)


func wall() -> void:
	posts = row(int(cfg.post_n), float(cfg.wall_half_m))
	lasting = not posts.is_empty()
	_pulse = float(cfg.arm_s)
	cue("orb_seat", ev.lock_point)


func raise() -> void:
	mouth = spot_ahead()
	lasting = mouth.is_finite()
	_pulse = float(cfg.rise_s)
	if lasting:
		cue("orb_seat", mouth)


func strike(f: Fighter, p: VoxelPart, at: Vector3, d: Vector3, j: float, school: String, kind := "blunt", heat := 0.0) -> HitEvent:
	var h := super(f, p, at, d, j, school, kind, heat)
	if h != null:
		h.set_meta(&"school_trial", true)
	return h


func begin(f: Fighter, d: Vector3, q: Dictionary) -> void:
	var id := f.get_instance_id()
	var axis := d.slide(UP).normalized()
	if axis.is_zero_approx():
		axis = flat_aim()
	if spec.form == "burst":
		axis = axis.rotated(UP, 0.76)
	var speed := minf(Step.speed(self), float(cfg.push_mps) * clampf(spec.power, 0.56, 1.16))
	if not Step.anchored(self, f) and not Knockback.guarded(f):
		var mass := Knockback.body_mass(f)
		if f is Creature:
			mass = minf(mass, Knockback.body_mass(source))
		Knockback.push_only(f, mass * speed * float(home.room.yields(f)), axis, f.torso.global_position, "air")
	if _scrambled or _aged.has(id):
		return
	_aged[id] = true
	Years.body(self, f, false)
	if q.is_empty():
		Years.ground(self, ground(f.torso.global_position), 0.77)


func _face(a: Vector3, b: Vector3) -> void:
	if a.distance_squared_to(b) < 0.001 or faces.size() >= int(cfg.wear_n):
		return
	var h := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, MASK))
	if h.is_empty():
		return
	var prop := SolidPieces.breakable_of(h.collider)
	if is_instance_valid(prop):
		Years.erode(self, prop, h.position, a.direction_to(b))


func _floor(a: Vector3, p: Vector3, r: float) -> void:
	if not sees(a, p):
		return
	var foot := ground(p)
	if not foot.is_finite() or not sees(p, foot + UP * 0.11):
		return
	var key := Vector3i((foot * 1.25).round())
	if _once.has(key):
		return
	_once[key] = true
	Years.ground(self, foot, r)


func lane_effect(q: Dictionary, _dt: float) -> void:
	if _scrambled or age < float(q.next):
		return
	q.next = age + 0.064
	_touch_things(q)
	var a: Vector3 = q.from
	var d: Vector3 = q.dir
	var head := float(q.head)
	for f: Fighter in Growth.bodies():
		if not is_instance_valid(f.torso) or not f.alive or _aged.has(f.get_instance_id()) or not Years.Stitch.friendly(self, f):
			continue
		var here := f.torso.global_position
		if contains(q, here) and sees(a, here):
			_aged[f.get_instance_id()] = true
			Years.body(self, f, true)
	if q.ring:
		for i in 12:
			var b := a + d.rotated(UP, TAU * float(i) / 12.0) * head
			_face(a, b)
			_floor(a, b, 0.99)
		return
	var side := d.cross(UP).normalized()
	if float(q.half) > 0.0:
		var span := tan(float(q.half)) * head
		for i in range(-3, 4):
			var b := a + d * head + side * span * i / 3.0
			_face(a, b)
			if i % 2 == 0:
				_floor(a, b, 1.08)
	else:
		_face(a, a + d * (head + 0.06))
		for i in clampi(ceili(head), 1, 18):
			_floor(a, a + d * minf(head, i + 0.52), 0.77)


# ------------------------------------------------------------------------------------------------ old things

func _can_age(b: Variant) -> bool:
	return is_instance_valid(b) and b is Breakable and not b.broken and b.is_inside_tree() and court.is_ancestor_of(b) and b.kind in ["wood", "straw", "ice"] \
			and not b.masonry and not b.has_meta(&"years") and not b.has_meta(&"transmute_locked") and b.collision_layer != 0


## The wind goes over the room: what it reaches first is first to grow old, up to the ending's own number.
func _touch_things(q: Dictionary) -> void:
	var most := int((cfg.ages as Dictionary).get(spec.form, 0))
	if aged_n >= most or (spec.form == "beam" and age < _next_age):
		return
	var found := []
	for b: Variant in Breakable.all:
		if not _can_age(b):
			continue
		var box: AABB = b.global_transform * Room.box_of(b)
		var near_: Vector3 = (q.from as Vector3).clamp(box.position, box.end) if q.ring else Geometry3D.get_closest_point_to_segment(box.get_center(), q.from, q.from + q.dir * float(q.far)).clamp(box.position, box.end)
		# (the wind has width and a table is low: he aims at the man behind it and it blows over the top as well)
		var low := absf(near_.y - (q.from as Vector3).y) < (float(q.r) + 0.4 if q.ring else 1.3)
		var flat := near_
		flat.y = (q.from as Vector3).y + (q.dir as Vector3).y * (near_ - (q.from as Vector3)).slide(UP).length()
		if low and (contains(q, near_) or contains(q, flat)) and _first_met(q.from, b, box):
			found.append([b, near_.distance_to(q.from)])
	found.sort_custom(func(x, y): return x[1] < y[1] if not is_equal_approx(x[1], y[1]) else x[0].pid < y[0].pid)
	for e: Array in found:
		if aged_n >= most:
			return
		grow_old(e[0], (e[0].global_position - (q.from as Vector3)).slide(UP).normalized())
		if spec.form == "beam":
			_next_age = age + float(cfg.beam_age_s)
			return


## Nothing of the room stands between the wind and it, at its middle or its top.
func _first_met(a: Vector3, b: Breakable, box: AABB) -> bool:
	for k: float in [0.5, 0.92]:
		var to := box.position + box.size * Vector3(0.5, k, 0.5)
		var h := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, to, MASK))
		if h.is_empty() or SolidPieces.breakable_of(h.collider) == b:
			return true
	return false


func grow_old(b: Breakable, from: Vector3) -> void:
	aged_n += 1
	if from.is_zero_approx():
		from = flat_aim()
	b.set_meta(&"years", get_instance_id())
	var e := {"b": b, "id": b.get_instance_id(), "end": age + float(cfg.old_s), "hp": b.hp, "from": from, "born": age, "wear": null, "box": Room.box_of(b), "dust": age, "creak": age + float(cfg.grey_s) * 0.5}
	b.hp = minf(b.hp, 1.0)       # (the first shot is enough)
	b.broke.connect(_run_down.bind(e), CONNECT_ONE_SHOT)
	if DisplayServer.get_name() != "headless":
		e.wear = Wear.wear(b, from)
	old.append(e)
	note("old", b)
	note("eroded", b.kind)
	cue("wood_groan", b.global_position)


## The years are taken back: it is what it was.
func _young(e: Dictionary) -> void:
	old.erase(e)
	var b: Variant = e.b
	if not is_instance_valid(b) or b.broken:
		return
	b.hp = maxf(b.hp, float(e.hp))
	b.remove_meta(&"years")
	for c: Dictionary in b.broke.get_connections():
		if (c.callable as Callable).get_object() == self:
			b.broke.disconnect(c.callable)
	Wear.unwear(b, e.wear)


## It had only been standing out of habit.
func _run_down(b: Breakable, e: Dictionary) -> void:
	old.erase(e)
	if e.wear != null:
		Wear.wreck(b, e.wear)
	var box: AABB = b.global_transform * (e.box as AABB)
	clouds.append({"at": box.get_center(), "r": clampf(box.size.length() * 0.42, 0.35, 1.5), "born": age, "h": box.size.y})
	splash(box.get_center(), UP, 34, 1.4, 0.07, Wear.GREY)
	note("ran_down", box.get_center())
	cue("splinter_burst", box.get_center())
	cue("wood_groan", box.get_center())


## In the order of the map: whoever moves into an old thing, or puts his weight on it, goes through it.
func _lean(_dt: float) -> void:
	for e: Dictionary in old.duplicate():
		if not is_instance_valid(e.b) or e.b.broken:
			old.erase(e)
			continue
		if age >= float(e.end):
			_young(e)
			continue
		if age - float(e.born) < float(cfg.creak_s):
			continue
		var b: Breakable = e.b
		if age >= float(e.creak):
			# (the cracks run on with a sound each, and a pinch of dust jumps out of them)
			e.creak = age + (float(cfg.crack_s) * 0.3 if age - float(e.born) < float(cfg.grey_s) + float(cfg.crack_s) else 1.7)
			cue("wood_groan", b.global_position)
			var top: AABB = b.global_transform * (e.box as AABB)
			splash(top.position + top.size * Vector3(0.2 + 0.6 * rnd(int(age * 20.0), 3), 0.95, 0.2 + 0.6 * rnd(int(age * 20.0), 5)), UP, 7, 0.9, 0.04, Wear.GREY)
		if e.wear != null and age >= float(e.dust):
			e.dust = age + 0.14
			var box: AABB = b.global_transform * (e.box as AABB)
			var k := int(age * 50.0)
			for i in 2:
				var a := box.position + box.size * Vector3(rnd(i, k), 0.55 + 0.45 * rnd(i, k + 1), rnd(i, k + 2))
				fling(a, Vector3(0.0, -0.25, 0.0) + (e.from as Vector3) * 0.15, 0.028 + 0.03 * rnd(i, k + 3), Wear.GREY[(k + i) % Wear.GREY.size()], 0.0, 0.9)
		var hit := _touch_of(b, e, _dt)
		if hit.is_empty():
			continue
		var f: Fighter = hit.f
		note("gave_way", f.get_instance_id())
		note("leaned", hit.at)
		b.collapse(hit.at, (hit.v as Vector3).normalized() if (hit.v as Vector3).length() > 0.1 else Vector3.DOWN, float(cfg.fall_J))
		if not f is Creature and f.state == "stand" and not is_instance_valid(f.grabbed_by):
			# He was counting on it. One step of nothing under his shoulder: his own misstep, no blow, so no guard holds him up.
			var way := (hit.v as Vector3).slide(UP)
			var to := (b.global_transform * (e.box as AABB).get_center() - f.torso.global_position).slide(UP)
			if f != source and not friend(f) and _goes_through(f, to.normalized() if to.length() > 0.1 else way.normalized()):
				note("through", f.get_instance_id())
			else:
				_stumble(f, way.limit_length(1.4) if way.length() > 0.3 else (e.from as Vector3) * 0.6, 0.3)
				note("stumbled", f.get_instance_id())


## What he leaned on is not there any more: head first after it, arms out, and he lies in its dust.
func _goes_through(f: Fighter, way: Vector3) -> bool:
	if way.is_zero_approx() or not RuneTrap.claim_control(f, float(cfg.sprawl_s)) or not Push.launch(self, f, way * float(cfg.sprawl_mps) + UP * 0.5, -1.0, float(cfg.sprawl_s)):
		return false
	var high := maxf(0.3, f.torso.global_position.y - f.ground_level)
	for p: VoxelPart in f.parts:
		if is_instance_valid(p) and not p.missing and not p.severed and not p.freeze:
			p.apply_central_impulse(p.mass * way * float(cfg.sprawl_mps) * clampf((p.global_position.y - f.ground_level) / high - 1.0, -1.0, 0.8))
	return true


static func _stumble(f: Fighter, v: Vector3, lean: float) -> void:
	var way := v.normalized() if v.length() > 0.05 else Vector3(sin(f.torso.global_rotation.y), 0.0, cos(f.torso.global_rotation.y))
	f.reel(v, 0.4, 0.0, UP.cross(way) * lean, 0.44, 0.25)


func _touch_of(b: Breakable, e: Dictionary, dt: float) -> Dictionary:
	var q := PhysicsShapeQueryParameters3D.new()
	var s := BoxShape3D.new()
	var box: AABB = e.box
	s.size = box.size + Vector3.ONE * 0.09
	q.shape = s
	q.transform = Transform3D(b.global_basis.orthonormalized(), b.global_transform * box.get_center())
	q.collision_mask = VoxelPart.LAYER_BODY
	var best := {}
	var strongest := 0.0
	var top := (b.global_transform * box).end.y
	var pressing := {}        # who stands against it and walks into it: {slot: seconds}
	var pressed: Dictionary = e.get("press", {})
	for h: Dictionary in get_world_3d().direct_space_state.intersect_shape(q, 24):
		var part := h.collider as VoxelPart
		if part == null or not is_instance_valid(part.fighter):
			continue
		part = part.host_part(int(h.shape))
		if not is_instance_valid(part) or part.missing or part.severed:
			continue
		var f: Fighter = part.fighter
		var mid := b.global_transform * box.get_center()
		var at := part.global_position.clamp((b.global_transform * box).position, (b.global_transform * box).end)
		var into := (at - part.global_position)
		var v := part.linear_velocity
		var press := v.dot(into.normalized()) if into.length() > 0.01 else v.length()
		# His weight on it, or a part of him that comes into it faster than a brush.
		var weight := f.torso.global_position.y > top + 0.25 and part.global_position.y > top - 0.12 and absf(f.torso.global_position.x - mid.x) < box.size.x and f.torso.linear_velocity.y > -9.0
		# (or he already stands against it and leans: nothing of him moves, and still he puts himself on it)
		var near_ := f.torso.global_position.clamp((b.global_transform * box).position, (b.global_transform * box).end)
		if f.state == "stand" and f.last_move.slide(UP).dot((near_ - f.torso.global_position).slide(UP).normalized()) > 0.3:
			if not pressing.has(f.slot):
				pressing[f.slot] = float(pressed.get(f.slot, 0.0)) + dt
			if float(pressing[f.slot]) > float(cfg.lean_s):
				weight = true
				v = f.last_move.slide(UP) if v.length() < 0.3 else v
		var force := maxf(press / float(cfg.lean_mps), 1.01 if weight else 0.0)
		if force > 1.0 and (force > strongest or (is_equal_approx(force, strongest) and f.slot < (best.f as Fighter).slot)):
			strongest = force
			best = {"f": f, "at": at, "v": v, "part": part}
	e.press = pressing
	return best


## What is thrown at the curtain, or at a sleeve that wears the years, arrives as dust and a tap.
func _wear_thrown(hit: Callable) -> void:
	for l: RefCounted in Room.moving:
		if not l.done and l.alive() and l.flying and l.b.kind in ["wood", "straw", "ice"] and hit.call(l.mid(), l.vel, l.box.size.length() * 0.4):
			note("dusted", l.b.kind)
			clouds.append({"at": l.mid(), "r": 0.6, "born": age, "h": 0.6})
			splash(l.mid(), (l.vel as Vector3).normalized(), 20, 2.0, 0.06, Wear.GREY)
			_tap(l.mid(), l.vel, l.kg)
			l.smash(l.mid(), (l.vel as Vector3).normalized() * 0.3, 1.0)
	for b: Variant in Breakable.pieces:
		if is_instance_valid(b) and b is RigidBody3D and not b.freeze and b.linear_velocity.length() > 3.0 and not b.has_meta(&"dusted") and hit.call(b.global_position, b.linear_velocity, 0.2):
			b.set_meta(&"dusted", true)
			b.linear_velocity *= Tuning.f("combo.weathering.blow_k")
			splash(b.global_position, b.linear_velocity.normalized(), 5, 1.4, 0.05, Wear.GREY)
			note("dusted", "splinter")
	for p: SolidPieces.Piece in court.solid.live():
		if p.state == SolidPieces.FLY and p.caster != source and not p.has_meta(&"dusted") and (p.cls in ["organic", "brittle"] or p.mat.begins_with("wood") or p.mat.begins_with("ice") or p.mat.begins_with("bone")) and hit.call(p.pos, p.vel, p.radius):
			p.set_meta(&"dusted", true)
			var k := Tuning.f("combo.weathering.blow_k")
			p.mass_kg *= k
			p.p0 *= k
			p.can_sever = false
			splash(p.pos, p.vel.normalized(), 7, 1.8, 0.05, Wear.GREY)
			note("dusted", p.mat)


## A third of its blow, no more.
func _tap(at: Vector3, v: Vector3, kg: float) -> void:
	for f: Fighter in Growth.bodies():
		if not is_instance_valid(f) or not f.alive or not is_instance_valid(f.torso) or f.torso.global_position.distance_to(at) > 1.1 or _tapped.has(f.get_instance_id()) or not valid_foe(f):
			continue
		_tapped[f.get_instance_id()] = true
		blow(f, f.torso, skin_at(f, at), v.normalized(), minf(budget, kg * v.length() * 0.5 * Tuning.f("combo.weathering.blow_k")), "air")


func _guards() -> void:
	if _scrambled:
		return
	if not posts.is_empty():
		var n := flat_aim()
		var side := n.cross(UP)
		var mid := Vector3.ZERO
		for p: Vector3 in posts:
			mid += p / float(posts.size())
		var half := (posts[0] as Vector3).distance_to(posts[posts.size() - 1]) * 0.5 + 0.3
		_wear_thrown(func(at: Vector3, v: Vector3, r: float) -> bool:
			var gap := (at - mid).dot(n)
			return absf((at - mid).dot(side)) < half and at.y - mid.y < 2.6 and gap * v.dot(n) <= 0.0 and absf(gap) < absf(v.dot(n)) * 0.02 + r + 0.05)
	if coat > 0.0:
		var chest := source.torso.global_position
		_wear_thrown(func(at: Vector3, v: Vector3, r: float) -> bool:
			return at.distance_to(chest) < 1.0 + r and v.dot(chest - at) > 0.0)


## Two old boards over nothing much. They bear one step; the second goes through.
func wake(f: Fighter) -> void:
	var at: Vector3 = trap.at
	var r: float = trap.r
	super(f)
	boards = {"at": at, "r": r, "born": age, "f": f, "near": true, "off": f.torso.global_position, "gone": -1.0}
	note("creaked", f.get_instance_id())
	cue("wood_groan", at)


func _boards() -> void:
	if boards.is_empty():
		return
	if float(boards.gone) >= 0.0:
		if age - float(boards.gone) > 3.0:
			boards = {}
		return
	if age - float(boards.born) > float(cfg.boards_s):
		boards = {}
		return
	if age - float(boards.born) < 0.28:
		return
	for f: Fighter in Growth.bodies():
		if not is_instance_valid(f) or not f.alive or not is_instance_valid(f.torso) or f.in_air() or flat_gap(f, boards.at) > float(boards.r) or f == source or not (valid_foe(f) or f == boards.f):
			continue
		if f == boards.f and f.torso.global_position.distance_to(boards.off) < 0.3 and age - float(boards.born) < 1.1:
			continue
		boards.gone = age
		splash(boards.at + UP * 0.05, UP, 26, 2.3, 0.09, Wear.GREY)
		clouds.append({"at": boards.at + UP * 0.25, "r": 0.9, "born": age, "h": 0.4})
		cue("splinter_burst", boards.at)
		note("gave_way", f.get_instance_id())
		if f.state == "stand" and not Knockback.guarded(f) and not f is Creature:
			_stumble(f, f.torso.linear_velocity.slide(UP).limit_length(1.2), 0.42)
			note("stumbled", f.get_instance_id())
		return


func _exit_tree() -> void:
	for e: Dictionary in old.duplicate():
		_young(e)
	super()


func step_wind(_dt: float) -> void:
	_lean(_dt)
	_guards()
	_boards()
	clouds = clouds.filter(func(c): return age - float(c.born) < 2.4)
	if weather_marks.size() > 0:
		weather_marks = weather_marks.filter(func(m): return age - float(m.born) < float(cfg.fray_s))
	if not _scrambled and coat > 0.0 and age >= _shoe:
		_shoe = age + 0.037
		Years.clot(self, source)
	if age < _pulse:
		return
	_pulse = age + float(cfg.post_s)
	if mouth.is_finite() and age > float(cfg.column_s) + float(cfg.rise_s):
		mouth = Vector3.INF
	if not posts.is_empty() and age > float(cfg.curtain_s) + float(cfg.arm_s):
		posts.clear()
	if mouth.is_finite():
		if not _scrambled and aged_n < int(cfg.ages.raise):
			for b: Breakable in _near_old(mouth, float(cfg.rise_m)).slice(0, 1):
				grow_old(b, (b.global_position - mouth).slide(UP).normalized())
		var a := mouth + UP * 0.89
		wind(a, flat_aim(), float(cfg.rise_m), 1.26, 0.0, float(cfg.span_s), 1.0, true)
		if not _scrambled:
			var y := float(int(age / float(cfg.post_s)) % 3) * 0.61
			_face(mouth + UP * (0.36 + y), mouth + UP * (0.36 + y) + flat_aim() * float(cfg.rise_m))
		note("weather_post", mouth)
	if posts.is_empty():
		return
	for at: Vector3 in posts:
		if not _scrambled:
			Years.ground(self, at, float(cfg.post_m))
		var a := at + UP * 0.97
		for f: Fighter in others():
			if not valid_foe(f) or struck.has(f.get_instance_id()):
				continue
			var p := brushes(f, a, float(cfg.post_m)) if f is Creature else f.torso
			if is_instance_valid(p) and flat_gap(f, at) <= float(cfg.post_m) and absf(p.global_position.y - a.y) <= 1.47 and sees(a, p.global_position):
				contact(f, p, p.global_position, flat_aim(), 1.0)


func _near_old(at: Vector3, r: float) -> Array:
	var out := []
	for b: Variant in Breakable.all:
		if _can_age(b):
			var box: AABB = b.global_transform * Room.box_of(b)
			var gap := (at + UP * 0.9).clamp(box.position, box.end).distance_to(at + UP * 0.9)
			if gap <= r and _first_met(at + UP * 0.95, b, box):
				out.append([b, gap])
	out.sort_custom(func(x, y): return x[1] < y[1] if not is_equal_approx(x[1], y[1]) else x[0].pid < y[0].pid)
	return out.map(func(e): return e[0])


func felt(school: String, at: Vector3, r: float, _energy: float, _from: Vector3) -> void:
	if retired:
		return
	if school == "earth" and shut_wind(at, r, true):
		note("blocked", at)
		cue("brand_clang", at)
	elif school == "chaos":
		var hit := mouth.is_finite() and mouth.distance_to(at) <= r
		hit = hit or (coat > 0.0 and source.torso.global_position.distance_to(at) <= r)
		hit = hit or (not trap.is_empty() and trap.at.distance_to(at) <= r)
		hit = hit or (not steady.is_empty() and near_wind(steady, at, r))
		for q: Dictionary in fronts:
			hit = hit or near_wind(q, at, r)
		for p: Vector3 in posts:
			hit = hit or Geometry3D.get_closest_point_to_segment(at, p, p + UP * float(cfg.wall_h)).distance_to(at) <= r
		for e: Dictionary in old.duplicate():
			if is_instance_valid(e.b) and (e.b as Breakable).global_position.distance_to(at) <= r + 0.7:
				hit = true
		if hit:
			for e: Dictionary in old.duplicate():
				_young(e)
			_scrambled = true
			splash(at, UP, 11, 2.1, 0.061, Wear.AMBER)
			note("scrambled", at)


func linger() -> bool:
	return not weather_marks.is_empty() or not old.is_empty() or not boards.is_empty() or not clouds.is_empty()


func paint(out: Array) -> void:
	Wear.paint(out, self)


func glows() -> Array:
	return Wear.glow(self)
