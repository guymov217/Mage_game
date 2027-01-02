class_name MagisterCam
extends Camera3D
## The magister camera (docs/DESIGN.md, "כיוון, מצלמה וידיים" / "מצלמת המגיסטר"): free, behind the wizard and ABOVE him
## (higher than a shoulder camera), so he sits in the lower third of the picture with both hands in sight; a small rune-shaped
## crosshair in the middle of the screen. The mouse turns it (yaw and pitch); WASD moves the wizard relative to it
## (CasterInput). No lock-on: the player aims every spell himself.
## It is a ball swept from his head to its place: a wall or a body on the way stops it short (never inside them); pulled in,
## it comes in at once and lets out again slowly. While a stroke is drawn it is frozen (`frozen`): the mouse draws, the
## camera does not turn.
## Numbers: data/tuning.json camera.* and aim.crosshair_px (impl).

## Visual layers 13 through 20 reserve one private aim preview per wizard.
const CASTER_LAYER_FIRST := 12
const CASTER_COUNT := 8
const ALL_LAYERS := 0xFFFFF

var wizard: Wizard
var creature_ray: Callable
var yaw := 0.0                  # where it looks, round the vertical (the wizard's convention: forward = (sin, 0, cos))
var pitch := 0.0                # and up (+) or down (-), radians
var frozen := false             # a stroke is being drawn: the mouse does not turn it
var frame_clock := false        # virtual players place and sample the camera on physics steps
var arm_k := 1.0                # how much of its reach back from his head the walls and bodies leave it (1: all)
var overlay: RuneCrosshair      # the crosshair (and the pen while drawing), on the screen
var _ui: CanvasLayer
var _pivot_y := NAN
var sight: Fighter              # the man who is out, once the round is decided (_step_aside)
var _aside := Vector2.ZERO      # how far to the right and up from its own place it stands to see him
var _aside_to := Vector2.ZERO
var _aside_n := 0
var _at := Vector3.INF          # where it stands since then (_glide), where it wants to, and what it last turned about
var _place := Vector3.INF
var _about := Vector3.ZERO
var _low_k := 0.0               # how far it has come down to look at him (0 to 1)
var _turned := 0.0              # how far the mouse has turned it since the last frame, radians


## The visual layer of the marks only `slot`'s caster sees.
static func caster_layer(slot: int) -> int:
	return 1 << (CASTER_LAYER_FIRST + clampi(slot, 0, CASTER_COUNT - 1))


## All eight seats see the same world. Only the local aiming preview is private.
static func view_mask(slot: int) -> int:
	var previews := ((1 << CASTER_COUNT) - 1) << CASTER_LAYER_FIRST
	return (ALL_LAYERS & ~previews) | caster_layer(slot)


## A magister camera on `w`, looking the way he faces, made the current camera if `make_current`.
static func attach(w: Wizard, make_current := true) -> MagisterCam:
	var c := MagisterCam.new()
	c.name = "MagisterCam_" + w.name
	c.wizard = w
	c.yaw = w.face_yaw
	c.pitch = deg_to_rad(Tuning.f("camera.pitch_default_deg"))
	w.get_parent().add_child(c)
	c.current = make_current
	c.place(0.0)
	return c


func _ready() -> void:
	# Moved every frame after the bodies' interpolated places, not by the physics.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	top_level = true
	fov = Tuning.f("camera.fov_deg")
	near = Tuning.f("camera.near_m")
	cull_mask = view_mask(wizard.slot if wizard != null else 0)
	_ui = CanvasLayer.new()
	_ui.name = "MagisterUI"
	add_child(_ui)
	overlay = RuneCrosshair.new()
	_ui.add_child(overlay)


func reset_life(fresh: Wizard) -> void:
	wizard = fresh
	frozen = false
	arm_k = 1.0
	_pivot_y = NAN
	sight = null
	_at = Vector3.INF
	_aside = Vector2.ZERO
	_aside_to = Vector2.ZERO
	yaw = fresh.face_yaw
	pitch = deg_to_rad(Tuning.f("camera.pitch_default_deg"))
	place(0.0)


## The mouse moved `rel` pixels (not while a stroke is drawn): right turns right, up looks up.
func turn(rel: Vector2) -> void:
	if frozen:
		return
	var k := deg_to_rad(Tuning.f("camera.sensitivity_deg_per_px"))
	_turned += rel.length() * k
	yaw = wrapf(yaw - rel.x * k, -PI, PI)
	pitch = clampf(pitch - rel.y * k, deg_to_rad(Tuning.f("camera.pitch_min_deg")), deg_to_rad(Tuning.f("camera.pitch_max_deg")))


## Where it looks, in the world.
func look_dir() -> Vector3:
	return _held_direction(global_position if is_inside_tree() else Vector3.ZERO)


func _held_direction(origin: Vector3) -> Vector3:
	var free_dir := _free_direction()
	if is_instance_valid(wizard) and is_instance_valid(wizard.f) and wizard.f.has_meta(&"ord_heavy_brow"):
		var brow := wizard.f.get_meta(&"ord_heavy_brow") as Node
		if is_instance_valid(brow):
			return brow.low_gaze(self,wizard.f,free_dir)
	if is_instance_valid(wizard) and is_instance_valid(wizard.f) and wizard.f.has_meta(&"ord_fixation"):
		var glare := wizard.f.get_meta(&"ord_fixation") as Node
		if is_instance_valid(glare):
			return glare.view_for(self,wizard.f,origin,free_dir)
	return free_dir


func _free_direction() -> Vector3:
	return Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))


## Its forward and right along the ground (WASD moves the wizard by these).
func flat_forward() -> Vector3:
	if is_instance_valid(wizard) and is_instance_valid(wizard.f) and wizard.f.has_meta(&"ord_fixation"):
		var fixed := look_dir().slide(Vector3.UP)
		if not fixed.is_zero_approx():
			return fixed.normalized()
	return Vector3(sin(yaw), 0.0, cos(yaw))


func flat_right() -> Vector3:
	return flat_forward().cross(Vector3.UP)


## The point it turns about: over the wizard's trunk, as high as his head (the trunk's drawn, interpolated place).
func pivot() -> Vector3:
	if wizard == null or wizard.f == null or wizard.f.torso == null:
		return global_position
	var tp := wizard.f.torso.global_position if frame_clock else wizard.f.torso.get_global_transform_interpolated().origin
	# (Falling round and round between two mouths of a passage, his eye stays where he stood: he sees himself go by.)
	if wizard.f.has_meta(&"passage_y"):
		tp.y = float(wizard.f.get_meta(&"passage_y"))
	var y := tp.y - wizard.f.torso_y + Tuning.f("camera.pivot_h_m") * wizard.f.grown * wizard.f.draw_grow
	# (The trunk bobs as he walks: the camera does not.)
	_pivot_y = y if is_nan(_pivot_y) else lerpf(_pivot_y, y, 0.15)
	return Vector3(tp.x, _pivot_y, tp.z)


## Where it wants to stand: behind and above the pivot, along the look.
func wanted(p: Vector3) -> Vector3:
	# (out to his wand side: the right, a left-hander's left)
	var side := -1.0 if wizard != null and wizard.wand_side() == "L" else 1.0
	var shoulder := Vector3(sin(yaw),0.0,cos(yaw)).cross(Vector3.UP)
	if wizard == null or not is_instance_valid(wizard.f) or wizard.f.grown * wizard.f.draw_grow == 1.0:
		# (At his own size the sum stays in this order, to the bit: where the lens stands is what a bot's shot is aimed from, and the last
		# digit of it made another duel of the same seed.)
		return p - _free_direction() * Tuning.f("camera.distance_m") + Vector3.UP * Tuning.f("camera.height_m") + shoulder * Tuning.f("camera.side_m") * side
	# (Farther off a wizard who is larger for now: GrowingWizard.)
	var size := lerpf(1.0, wizard.f.grown * wizard.f.draw_grow, float(Tuning.value("growing.body").camera_k))
	return p + (-_free_direction() * Tuning.f("camera.distance_m") + Vector3.UP * Tuning.f("camera.height_m") + shoulder * Tuning.f("camera.side_m") * side) * size


## The wizard's own bodies (the camera's ball and the aim's ray pass through him).
func own_rids() -> Array[RID]:
	var out: Array[RID] = []
	if wizard == null or wizard.f == null:
		return out
	for p in wizard.f.parts:
		if is_instance_valid(p):
			out.append((p as CollisionObject3D).get_rid())
	for sd in ["R", "L"]:
		var w = wizard.f.weapons.get(sd)
		if w != null and is_instance_valid(w) and w is CollisionObject3D:
			out.append((w as CollisionObject3D).get_rid())
	return out


## How far along from `from` to `to` a ball of camera.probe_radius_m goes before a wall or a body (not his own): 0..1.
func clear_k(from: Vector3, to: Vector3) -> float:
	if not is_inside_tree() or from.distance_to(to) < 1e-4:
		return 1.0
	var q := PhysicsShapeQueryParameters3D.new()
	var sp := SphereShape3D.new()
	sp.radius = Tuning.f("camera.probe_radius_m")
	q.shape = sp
	q.transform = Transform3D(Basis(), from)
	q.motion = to - from
	q.collision_mask = VoxelPart.LAYER_WORLD | VoxelPart.LAYER_BODY | Breakable.LAYER_RUBBLE   # (fallen pieces are cover: never inside one)
	q.exclude = own_rids()
	var r := get_world_3d().direct_space_state.cast_motion(q)
	if r.is_empty():
		return 1.0
	return clampf(float(r[0]), 0.0, 1.0)


## Whether the lens itself may be there: a smaller ball than the one swept, so that it can pass close by a corner.
func _open_at(at: Vector3) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var sp := SphereShape3D.new()
	sp.radius = Tuning.f("camera.lens_radius_m")
	q.shape = sp
	q.transform = Transform3D(Basis(), at)
	q.collision_mask = VoxelPart.LAYER_WORLD | VoxelPart.LAYER_BODY | Breakable.LAYER_RUBBLE
	q.exclude = own_rids()
	return get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


## A short arm used to scale the height down too. Backed against a wall, the
## wizard's head filled the reticle. Recover the lost height where the swept
## sphere fits. The aim ray must start at this same point when turning.
func _eye(p: Vector3, want: Vector3) -> Vector3:
	var at := p.lerp(want, arm_k)
	if arm_k >= 1.0:
		return at
	var raised := at + Vector3.UP * (Tuning.f("camera.height_m") * (1.0 - arm_k))
	# The original sweep can leave the sphere tangent to a wall. The
	# taller sweep then stops a fraction sooner, even without a ceiling.
	var safe := p.lerp(raised, clear_k(p, raised))
	if safe.y > at.y:
		at = safe
	# A fallen slab can block both sweeps right at the pivot. Try straight
	# up, then the two shoulders under the slab. Keep the same sphere and
	# collision mask for each path so we never jump through a ceiling.
	var radius := Tuning.f("camera.probe_radius_m")
	if at.distance_squared_to(p) < 4.0 * radius * radius:
		var lift := Vector3.UP * Tuning.f("camera.height_m")
		var side := flat_right() * (2.0 * radius)
		for offset: Vector3 in [lift, side, -side]:
			var trial := p + offset * clear_k(p, p + offset)
			if trial.distance_squared_to(p) > at.distance_squared_to(p):
				at = trial
			if at.distance_squared_to(p) >= 4.0 * radius * radius:
				break
	return at


## Once a round is decided it looks at the man who is out: himself, or his foe (`sight`, set by landing_beat.gd). Where he
## landed something may stand between: a rim, a low wall, the player's own back. Then the eye steps aside or up, slowly, to
## the nearest of camera.aside_m from where it has a way back and sees him; it never cuts, and stays there while it does.
func _step_aside(p: Vector3, f: Fighter) -> void:
	_aside_n -= 1
	if _aside_n > 0:
		return
	_aside_n = Tuning.i("camera.aside_every")
	var most := _sees(p, _aside_to, f)
	if most == 2:
		return
	var spots := Tuning.arr("camera.aside_m").map(func(a: Array) -> Vector2: return Vector2(a[0], a[1]))
	var least := INF
	var best := _aside_to
	for a: Vector2 in spots:
		var far := a.distance_to(_aside_to)
		var seen := _sees(p, a, f)
		if seen > most or (seen == most and far < least and best != _aside_to):
			most = seen
			least = far
			best = a
	if most == 0 and f == wizard.f:     # (under rubble: at least never from inside his own robe)
		for a: Vector2 in spots:
			if clear_k(p + Vector3.UP * a.y, wanted(p + Vector3.UP * a.y) + flat_right() * a.x) >= float(Tuning.arr("camera.aside_reach")[0]):
				best = a
				break
	_aside_to = best


## Whether it stands where it wants to.
func settled() -> bool:
	return _aside.is_equal_approx(_aside_to) and _at.is_finite() and _at.distance_to(_place) < 0.02


## Once a round is decided this picture is all there is to see, so it never jumps: the turn after the fallen man may swing the
## arm into a bookcase, he may drop behind a rim, a wall may come down beside it. It goes where it should at a walking pace,
## faster only as the player himself moves, or turns it with the mouse, or when something solid comes to where it is.
func _glide(to: Vector3, p: Vector3, dt: float) -> Vector3:
	var speed := Tuning.arr("camera.settle_mps")
	var by := p - _about if _at.is_finite() else Vector3.ZERO
	_about = p
	if not _at.is_finite():
		_at = global_position
	if dt <= 0.0:
		_at = to
		return to
	var free := dt * float(speed[0]) + _turned * Tuning.f("camera.distance_m")
	var far := free + by.length()
	var fast := dt * float(speed[1])
	for next: Vector3 in [(_at + by).move_toward(to, free), _at.move_toward(to, far), _at.move_toward(p, far), _at.move_toward(p, far + fast)]:
		if _open_at(next):     # (straight there, or first back towards his head, round what the arm would swing into)
			_at = next
			return next
	_at = _at.move_toward(to, far + fast)
	return _at


## From there: nothing of him (0), his trunk (1), his trunk and his head (2).
func _sees(p: Vector3, a: Vector2, f: Fighter) -> int:
	var q := p + Vector3.UP * a.y
	var space := get_world_3d().direct_space_state
	if a.y > 0.0 and not space.intersect_ray(PhysicsRayQueryParameters3D.create(p, q, VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE)).is_empty():
		return 0     # (under open air only)
	var want := wanted(q) + flat_right() * a.x
	var k := clear_k(q, want)
	var reach := Tuning.arr("camera.aside_reach")
	if k < float(reach[0 if f == wizard.f else 1]):
		return 0
	var at := q.lerp(want, k)
	var to := f.torso.global_position
	var walls := VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE
	if not space.intersect_ray(PhysicsRayQueryParameters3D.create(at, to, walls)).is_empty():
		return 0
	var whole := 2 if not is_instance_valid(f.head) or f.head.severed or space.intersect_ray(PhysicsRayQueryParameters3D.create(at, f.head.global_position, walls)).is_empty() else 1
	if f == wizard.f:
		return whole
	var me := wizard.f.torso.global_position
	var near := Geometry3D.get_closest_points_between_segments(at, to, me + Vector3.DOWN * 1.2, me + Vector3.UP * 1.0)
	return whole if near[0].distance_to(near[1]) > Tuning.f("camera.aside_back_m") else 0


## How far above the level `to` is, seen from `from`: radians.
static func _rise(to: Vector3, from: Vector3) -> float:
	var d := to - from
	return atan2(d.y, Vector2(d.x, d.z).length())


## Put it in its place for this frame (dt 0: at once).
func place(dt: float) -> void:
	if wizard == null or not is_instance_valid(wizard):
		return
	var p := pivot()
	if is_instance_valid(wizard.f) and not wizard.f.alive and is_instance_valid(wizard.f.torso) and is_inside_tree():
		sight = wizard.f
	elif sight == wizard.f and is_instance_valid(sight):     # (he is on his feet again: his own camera, as ever)
		sight = null
		_at = Vector3.INF
		_aside = Vector2.ZERO
		_aside_to = Vector2.ZERO
	var decided := is_instance_valid(sight) and is_instance_valid(sight.torso) and sight.torso.is_inside_tree() and is_inside_tree() and is_instance_valid(wizard.f) and is_instance_valid(wizard.f.torso)
	if decided:
		_step_aside(p, sight)
		_aside = _aside.move_toward(_aside_to, dt * minf(Tuning.f("camera.aside_mps"), 0.2 + 3.0 * _aside.distance_to(_aside_to)))
		p.y += _aside.y
	var want := wanted(p) + flat_right() * _aside.x
	var k := clear_k(p, want)
	arm_k = k if (k < arm_k or dt <= 0.0) else minf(k, move_toward(arm_k, k, dt * Tuning.f("camera.ease_out_per_s")))
	var at := _eye(p, want)
	if decided:
		_place = at
		at = _glide(at, p, dt)
	_turned = 0.0
	var look := _held_direction(at)
	_low_k = move_toward(_low_k, 1.0, dt / Tuning.f("camera.low_s")) if decided else 0.0
	if _low_k > 0.0:     # (and down: at himself well into the picture, or at his foe with his own hat still in it)
		var own := sight == wizard.f
		var edge := Tuning.arr("camera.low_edge")
		var low := _rise(wizard.f.torso.global_position if own else p - Vector3.UP * _aside.y, at) + deg_to_rad(fov * float(edge[0 if own else 1]))
		if not own:
			low = maxf(low, _rise(sight.torso.global_position, at) - deg_to_rad(fov * 0.3))
		look = look.rotated(look.cross(Vector3.UP).normalized(), minf(0.0, maxf(low, deg_to_rad(Tuning.f("camera.pitch_min_deg"))) - asin(look.y)) * smoothstep(0.0, 1.0, _low_k))
	global_transform = Transform3D(Basis.looking_at(look, Vector3.UP), at)


func _physics_process(dt: float) -> void:
	if frame_clock:
		place(dt)


func _process(dt: float) -> void:
	if not frame_clock:
		place(dt)
	if _ui != null:
		_ui.visible = current


## The point under the crosshair: a ray from the camera through the middle of the screen against the world, the bodies and fallen rubble (cover)
## (not his own), out to aim.max_range_m. {point, normal, collider (null: nothing hit, the point is on the ray at range)}.
func aim_hit() -> Dictionary:
	return aim_hit_px(Vector2.ZERO)


## The same through a point `off` px from the middle of the screen (a broken wand arm shakes the charged reticle, and the
## spell fires along the shaken ray: DESIGN "זרוע שבורה מרעידה את הכוונת כמו את הקו").
## Taken from where the camera is NOW (yaw / pitch as the mouse left them this frame, not the transform placed last frame:
## a click in the same input batch as a turn fires where the player looks).
func aim_hit_px(off: Vector2) -> Dictionary:
	var from := global_position
	var b: Basis
	if wizard != null and is_instance_valid(wizard) and wizard.f != null and wizard.f.torso != null and not is_nan(_pivot_y):
		var tp := wizard.f.torso.global_position if frame_clock else wizard.f.torso.get_global_transform_interpolated().origin
		var p := Vector3(tp.x, _pivot_y, tp.z)   # (pivot() without its easing step: aiming moves nothing)
		from = _eye(p, wanted(p))
	b = Basis.looking_at(_held_direction(from), Vector3.UP)
	var dir := -b.z
	if off.length_squared() > 1e-6 and is_inside_tree():
		dir = b * (global_transform.basis.inverse() * project_ray_normal(get_viewport().get_visible_rect().size * 0.5 + off))
	var to := from + dir * Tuning.f("aim.max_range_m")
	var q := PhysicsRayQueryParameters3D.create(from, to, VoxelPart.LAYER_WORLD | VoxelPart.LAYER_BODY | Breakable.LAYER_RUBBLE, own_rids())
	var hit: Dictionary = creature_ray.call(from, to) if creature_ray.is_valid() else get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return {"point": to, "normal": -dir, "collider": null}
	return {"point": hit.position, "normal": hit.normal, "collider": hit.collider, "sight_dir": dir}
