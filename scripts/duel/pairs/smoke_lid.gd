extends "res://scripts/duel/pairs/loom_wisp.gd"
## A flat lake of dark smoke at the height of the eyes. Heads vanish in it, legs do not, and every hat that comes into it lifts off
## and floats on top like a boat, so above the smoke only hats say who stands where. It never touches anybody's controls or view.
## Only the slice between its two faces is ink. Gravity drops it, light thins it, wind drives it on.
const Press := preload("res://scripts/duel/pairs/press_lift.gd")
const LILAC := Color("a58fd8")
const DEEP := [Color("16131f"), Color("1d1928"), Color("231f31")]
var boats: Array = []                # {hat, body, q, from, born, way}
var tray: StaticBody3D               # the Raise: loose things lie on it


func start() -> void:
	add_to_group(&"pair_conceals_trace")
	super()


func plume(q: Dictionary) -> void:
	q.end = float(q.armed) + float({"wall": cfg.wall_s, "burst": cfg.burst_s, "nova": cfg.burst_s, "raise": cfg.raise_s}.get(q.kind, cfg.zone_s))
	if q.kind == "coat":
		q.end = age + coat
	q["lid"] = float({"wall": cfg.band_m, "burst": cfg.round_m, "nova": cfg.ring_m, "raise": cfg.table_m, "coat": cfg.cap_m, "shelf": cfg.shelf_m}.get(q.kind, q.r))
	q["seed"] = q.at
	q["dropped"] = -1.0
	q["width"] = 0.18
	q["plane"] = q.seed
	q["pale"] = -1.0
	q["blown"] = Vector3.ZERO
	note("float", q.at)


func on_ground(at: Vector3, k: float) -> void:
	if spec.form == "beam":
		_shelf(at)
		return
	super(at, k)


func _deliver_wisp(f: Fighter, part: VoxelPart, h: HitEvent, at: Vector3, way: Vector3, k: float) -> void:
	if spec.form == "beam":
		_shelf(at)
	var had := mounts.size()
	super(f, part, h, at, way, k)
	# The blow pushes him: while it rises the lid goes with him, so that his own head comes into it.
	if mounts.size() > had and spec.form in ["bolt", "rune"]:
		mounts[-1]["after"] = f


## The Beam lays one long shelf from the hand to where it ends, once.
func _shelf(to: Vector3) -> void:
	if told.has("shelf"):
		return
	note("shelf", to)
	var a := feet_point() + UP
	var line := (to - a).slide(UP)
	var far := minf(line.length(), float(cfg.shelf_long_m))
	var n := clampi(ceili(far / 0.85), 1, 11)
	for i in n:
		_bloom(a + line.normalized() * far * (i + 1.0) / n, float(cfg.shelf_m), "shelf", 0.05 * i)


func _upkeep(q: Dictionary) -> void:
	var t := age - float(q.start)
	if not (q.blown as Vector3).is_zero_approx():
		var step := (q.blown as Vector3).limit_length(float(cfg.blow_mps) * get_physics_process_delta_time())
		q.blown -= step
		q.foot += step
		q.at += step
		q.seed += step
	if q.get("after") != null:
		var him: Fighter = q.after if is_instance_valid(q.after) else null
		if him == null or not him.alive or not is_instance_valid(him.torso) or t > float(cfg.after_s):
			q.after = null
		else:
			var to := (him.torso.global_position - (q.foot as Vector3)).slide(UP).limit_length(float(cfg.after_mps) * get_physics_process_delta_time())
			q.foot += to
			q.at += to
			q.seed += to
	var crown: Vector3 = q.foot + UP * Tuning.f("combo.smoke_lid.height_m")
	if q.kind == "coat" and is_instance_valid(source) and Brow.point(source).is_finite():
		crown = Brow.point(source) + UP * 0.06
	var a := smoothstep(0.0, float(cfg.rise_s), t)
	q.plane = (q.seed as Vector3).lerp(crown, a)
	q.width = lerpf(0.18, float(q.lid), a)
	if q.dropped >= 0.0:
		q.plane = (q.fall as Vector3).lerp(q.foot + UP * 0.09, smoothstep(0.0, 0.24, age - float(q.dropped)))
	elif q.kind == "raise" and tray == null and age > float(q.armed) + float(cfg.rise_s):
		_set_tray(q)


## Hats, books and splinters lie on the thick lid as on a table; a body goes through it like the smoke it is.
func _set_tray(q: Dictionary) -> void:
	tray = StaticBody3D.new()
	tray.collision_layer = VoxelPart.LAYER_DEBRIS
	tray.collision_mask = 0
	var cs := CollisionShape3D.new()
	var plate := CylinderShape3D.new()
	plate.radius = float(q.lid)
	plate.height = 0.12
	cs.shape = plate
	tray.add_child(cs)
	add_child(tray)
	tray.global_position = q.plane + UP * float(cfg.top_m)
	note("table", tray.global_position)


# ------------------------------------------------------------------------------------------------ the hats

func _over(q: Dictionary, at: Vector3) -> bool:
	return q.alive and q.dropped < 0.0 and age >= float(q.armed) and age < float(q.end) and (at - (q.plane as Vector3)).slide(UP).length() <= float(q.width)


func _lift_hats() -> void:
	for w: Wizard in court.wizards:
		if not is_instance_valid(w) or not is_instance_valid(w.f) or not w.f.alive or not is_instance_valid(w.hat):
			continue
		if w.hat.flown:
			_catch_hat(w)
			continue
		if not is_instance_valid(w.f.head) or w.f.head.severed or blocked.has(w.f.get_instance_id()):
			continue
		var brim := w.f.head.global_position + UP * w.f.head.half_ext.y
		for q: Dictionary in mounts:
			if age < float(q.armed) + float(cfg.rise_s) * 0.6 or not _over(q, brim) or not _at_face(q, brim):
				continue
			w.hat.fly()
			_launch_boat(w, q, brim)
			break


## From just under the sheet to a hop above it: the blow throws him up through the smoke.
func _at_face(q: Dictionary, at: Vector3) -> bool:
	var over := at.y - float(q.plane.y)
	return over > -float(cfg.plane_m) - 0.1 and over < float(cfg.catch_m)


## A hat that was knocked off him and comes down on the lid lands on it too.
func _catch_hat(w: Wizard) -> void:
	var body: RigidBody3D = w.hat.body_ if is_instance_valid(w.hat.body_) else null
	if body == null or body.freeze or body.has_meta(&"lid_cast") or body.linear_velocity.y > 0.0 or blocked.has(w.f.get_instance_id()):
		return
	var mid: Vector3 = body.global_transform * (body.get_meta(&"middle", UP * 0.2) as Vector3)
	for q: Dictionary in mounts:
		if age > float(q.armed) + float(cfg.rise_s) * 0.6 and _over(q, mid) and _at_face(q, mid):
			_launch_boat(w, q, mid)
			return


func _launch_boat(w: Wizard, q: Dictionary, at: Vector3) -> void:
	if not is_instance_valid(w.hat.body_):
		return
	var body: RigidBody3D = w.hat.body_
	body.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	body.freeze = true
	body.set_meta(&"lid_cast", cast_id)
	var away := (at - (q.plane as Vector3)).slide(UP)
	var n := boats.size() + cast_id
	boats.append({"hat": w.hat, "body": body, "q": q, "from": body.global_transform, "born": age, "at": at,
		"way": (away.normalized() if away.length() > 0.2 else Vector3.RIGHT.rotated(UP, n * 2.4)).rotated(UP, 1.1), "n": n})
	note("afloat", w.f.get_instance_id())
	cue("bubble_out", at)


func _sail(dt: float) -> void:
	for b: Dictionary in boats.duplicate():
		var body: RigidBody3D = b.body if is_instance_valid(b.body) else null
		if body == null or not body.freeze:
			boats.erase(b)
			continue
		var q: Dictionary = b.q
		if not q in mounts or not _over(q, b.at):
			var next := mounts.filter(func(o): return _over(o, b.at))
			if next.is_empty():
				_drop_hat(b)
				continue
			b.q = next[0]
			q = b.q
		# It drifts, and turns back at the rim; over the head of the one who wears the lid it stays with him.
		var off := (b.at as Vector3 - (q.plane as Vector3)).slide(UP)
		if q.kind == "coat":
			b.at = (b.at as Vector3).lerp(q.plane, minf(1.0, dt * 9.0))
		else:
			if off.length() > float(q.width) - 0.3 and off.dot(b.way) > 0.0:
				var over := mounts.filter(func(o): return o != q and _over(o, (b.at as Vector3) + (b.way as Vector3) * 0.3))
				if over.is_empty():
					b.way = (b.way as Vector3).bounce(-off.normalized()).normalized()
				else:
					b.q = over[0]
			b.at += (b.way as Vector3) * float(cfg.drift_mps) * dt
			if not (q.blown as Vector3).is_zero_approx():
				b.at += (q.blown as Vector3).limit_length(float(cfg.blow_mps) * dt)
		var t := age - float(b.born)
		var calm := 0.0 if _quiet else 1.0
		var bob := sin(t * 2.6 + b.n) * float(cfg.bob_m) * calm
		var spot := Vector3(b.at.x, float(q.plane.y) + float(cfg.top_m) + 0.02 + bob, b.at.z)
		var tilt := Basis(Vector3.RIGHT, 0.09 * sin(t * 1.9 + b.n) * calm) * Basis(Vector3.BACK, 0.11 * sin(t * 2.3 + 2.0 * b.n) * calm) * Basis(UP, t * 0.35)
		# (The hat's own frame has its brim half a head above its origin.)
		var brim_up: Vector3 = (body.get_meta(&"middle", UP * 0.2) as Vector3)
		var goal := Transform3D(tilt, spot - tilt * Vector3(brim_up.x, maxf(0.0, brim_up.y - Tuning.f("wizard.hat_body_height_m") * 0.5), brim_up.z))
		var k := smoothstep(0.0, float(cfg.float_s), t)
		body.global_transform = Transform3D(Basis((b.from as Transform3D).basis.get_rotation_quaternion().slerp(goal.basis.get_rotation_quaternion(), k)), (b.from as Transform3D).origin.lerp(goal.origin, k) + UP * 0.16 * sin(PI * k))


func _drop_hat(b: Dictionary) -> void:
	boats.erase(b)
	if is_instance_valid(b.body) and b.body.freeze:
		b.body.freeze = false
		b.body.linear_velocity = Vector3.ZERO
		note("hat_drops")


func work(dt: float) -> void:
	super(dt)
	if retired:
		return
	_lift_hats()
	_sail(dt)
	if tray != null and not mounts.any(func(q): return q.kind == "raise" and q.dropped < 0.0):
		tray.queue_free()
		tray = null


func busy() -> bool:
	return super() or not boats.is_empty()


func _let_all_go() -> void:
	for b: Dictionary in boats.duplicate():
		_drop_hat(b)
	if is_instance_valid(tray):
		tray.queue_free()
	tray = null


func retire() -> void:
	_let_all_go()
	super()


func _exit_tree() -> void:
	_let_all_go()
	super()


func _rider(f: Fighter, _p: VoxelPart, _h: HitEvent, _at: Vector3, k: float) -> void:
	if Knockback.guarded(f) or f.in_air() or f.torso.freeze or f.torso.linear_velocity.y > 0.68:
		return
	var space := float(Press.room_above(self, f, 0.57).space)
	var share_k := Tuning.f("combo.payload_share")
	var span := Tuning.f("levitation.hang_s") * share_k * share_k
	var speed := minf(sqrt(maxf(0.0, 15.5 * space)), float(cfg.hop_mps) * clampf(sqrt(k * spec.power), 0.35, 1.0))
	speed *= clampf(float(home.room.yields(f)), 0.0, 1.0)
	if self.get_meta(&"rolled_receipt","")=="chaos+levitation":
		speed *= preload("res://scripts/duel/pairs/wing_weight.gd").factor(self,f)
		if speed<=0.0:
			return
	if speed <= 0.16:
		return
	for p: VoxelPart in f.parts:
		if is_instance_valid(p) and not p.freeze and not p.missing and not p.severed:
			p.apply_central_impulse(UP * p.mass * speed)
	if not f is Creature:
		f.jump_t = maxf(f.jump_t, minf(span, 2.0 * speed / 9.81))
	note("hop", speed)


func felt(school: String, at: Vector3, r: float, energy: float, from: Vector3) -> void:
	super(school, at, r, energy, from)
	if retired or school not in ["gravity", "air", "light"]:
		return
	for q: Dictionary in mounts:
		if q.dropped >= 0.0 or not sees(q.plane, at):
			continue
		if not near_flat(q.plane, at, float(q.width) + r) or absf(float(q.plane.y) - at.y) > r + Tuning.f("combo.smoke_lid.height_m"):
			continue
		if school == "light":
			q.pale = age + float(cfg.pale_s)
			note("thinned", q.plane)
			continue
		if school == "air":
			var way := ((q.plane as Vector3) - (from if from.is_finite() else at)).slide(UP)
			if (q.blown as Vector3).is_zero_approx() and q.kind != "coat":
				q.blown = (way.normalized() if way.length() > 0.05 else flat_aim()) * float(cfg.blown_m)
				note("blown", q.plane)
				cue("snow_wind", q.plane)
			continue
		q.dropped = age
		q["fall"] = q.plane
		q.end = minf(float(q.end), age + float(cfg.lie_s))
		q.armed = INF
		if q.kind == "coat":
			coat = minf(coat, 0.42)
		note("fell", q.plane)


func _cuts(q: Dictionary, a: Vector3, b: Vector3) -> bool:
	if not q.alive or q.dropped >= 0.0 or age < float(q.armed) or age >= float(q.end) or age < float(q.pale):
		return false
	var m: Vector3 = q.plane
	var h := float(cfg.plane_m)
	var t0 := 0.0
	var t1 := 1.0
	var dy := b.y - a.y
	if absf(dy) < 0.0001:
		if absf(a.y - m.y) > h:
			return false
	else:
		var u := (m.y - h - a.y) / dy
		var v := (m.y + h - a.y) / dy
		t0 = maxf(t0, minf(u, v))
		t1 = minf(t1, maxf(u, v))
		if t1 < t0:
			return false
	var left := a.lerp(b, t0).slide(UP)
	var right := a.lerp(b, t1).slide(UP)
	var flat := m.slide(UP)
	var point := left if left.is_equal_approx(right) else Geometry3D.get_closest_point_to_segment(flat, left, right)
	return point.distance_to(flat) < float(q.width) and sees(m, point + UP * m.y)


func obscures(a: Vector3, b: Vector3) -> bool:
	for q: Dictionary in mounts:
		if _cuts(q, a, b):
			return true
	return false


func hides_trace(viewer: Wizard, author: Wizard) -> bool:
	if not is_instance_valid(viewer) or not is_instance_valid(author) or viewer == author or not is_instance_valid(viewer.f) or not is_instance_valid(author.f):
		return false
	var ink := author.tip()
	if is_instance_valid(duel) and author.slot >= 0 and author.slot < duel.inputs.size() and is_instance_valid(duel.inputs[author.slot]):
		var pen: WandTrace = duel.inputs[author.slot].trace
		if is_instance_valid(pen) and not pen.pts.is_empty():
			ink = pen.world_of(pen.pts[-1])
	return ink.is_finite() and not blocked.has(author.f.get_instance_id()) and obscures(ink, ink + UP * 0.003)


func lit_segment(a: Vector3, b: Vector3, width: float, skin: Fighter) -> void:
	super(a, b, width, skin)
	for q: Dictionary in mounts:
		if _cuts(q, a, b):
			q.pale = age + float(cfg.pale_s)
			note("thinned", q.plane)


## One flat sheet over all its lids together: a clean upper face like still water, a ragged underside, a lilac rim.
func paint(out: Array) -> void:
	super(out)
	var s := float(cfg.cell_m)
	var t := 0.0 if _quiet else age
	var done := {}
	for q: Dictionary in mounts:
		var mid: Vector3 = q.plane
		if age < float(q.armed):
			Night.LINE.line(out, q.foot + UP * 0.08, mid, 0.054, Night.color("levitation"), 0.33)
			continue
		var fade := smoothstep(0.0, 0.3, float(q.end) - age)
		var r := float(q.width) * (0.35 + 0.65 * fade)
		var thick := 2 if q.kind == "raise" else 1
		var n := ceili(r / s)
		var cx := roundi(mid.x / s)
		var cz := roundi(mid.z / s)
		for i in range(-n, n + 1):
			for j in range(-n, n + 1):
				var key := Vector2i(cx + i, cz + j)
				var flat := Vector2(key.x * s - mid.x, key.y * s - mid.z)
				var d := flat.length()
				var edge := r - d + 0.07 * sin(flat.angle() * 7.0 + t * 0.8)
				if edge < 0.0 or done.has(key):
					continue
				if age < float(q.pale) and (key.x + key.y) % 2 != 0:
					continue
				done[key] = true
				var rim := edge < s
				var h := 0.5 + 0.5 * sin(key.x * 12.9 + key.y * 7.3)
				# It swells and sinks slowly like a lake of cloud; towards its edge it thins to loose puffs.
				var swell := 0.055 * sin(key.x * 0.62 + t * 0.7) + 0.05 * sin(key.y * 0.81 - t * 0.55 + key.x * 0.3)
				var at := Vector3(key.x * s, mid.y + float(cfg.top_m) - s * 0.5 + swell - (0.07 * h if rim else 0.0), key.y * s)
				var hue: Color = (DEEP[posmod(key.x * 3 + key.y * 5, 3)] as Color).lerp(LILAC, clampf(0.12 + swell * 2.4, 0.0, 0.34))
				# Rings run out from each hat, and nothing else moves on it.
				for b: Dictionary in boats:
					var gap := Vector2(b.at.x - at.x, b.at.z - at.z).length()
					if gap < 0.95 and absf(gap - (0.28 + 0.5 * fposmod(t * 0.45 + b.n * 0.37, 1.0))) < s * 0.55:
						at.y += 0.03
						hue = hue.lerp(Color("8378ad"), 0.6)
				out.append(VoxelShape.cube(at, s * (0.72 + 0.34 * h if rim else 1.03 + 0.12 * h), LILAC.lerp(hue, 0.55) if rim else hue, 0.1 if rim else 0.0))
				if rim and h > 0.45:
					# A lock of it comes off the edge and curls down.
					var drift := fposmod(t * 0.22 + h * 3.1, 1.0)
					var out_ := Vector3(flat.x, 0.0, flat.y) / maxf(0.05, d)
					out.append(VoxelShape.cube(at + out_ * (0.1 + 0.3 * drift) - UP * (0.04 + 0.16 * drift * drift), s * 0.62 * (1.0 - drift), LILAC.lerp(hue, 0.7), 0.05))
				for k in range(1, thick):
					if rim:
						out.append(VoxelShape.cube(at - UP * s * k, s * 1.03, hue, 0.0))
				if posmod(key.x * 7 + key.y * 11, 4) == 0:
					var hang := 0.5 + 0.5 * sin(t * 1.3 + key.x * 1.7 + key.y * 2.3)
					out.append(VoxelShape.cube(at - UP * s * (thick - 0.4 + 0.5 * hang), s * 0.8, DEEP[0], 0.0))
