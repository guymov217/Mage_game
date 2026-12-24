extends Node3D
## Matter closed round a limb. It is tied to a point in the world: he can lean and turn, a blow or a dash tears it,
## and whatever burns it, melts it or cuts it lets him go. One control claim, never renewed.
signal ended(why: String)
const UP := Vector3.UP
var pair: Node3D
var f: Fighter
var limbs: Array = []
var anchor := Vector3.ZERO
var body0 := Vector3.ZERO
var left := 0.0
var span := 0.0
var age := 0.0
var done := false
var why := ""
var burning := false
var burnt_at := -1.0
var look := {}
var shape: VoxelShape
var scraps: Array = []


func setup(cast: Node3D, victim: Fighter, at: Vector3, seconds: float, style: Dictionary) -> void:
	pair = cast
	f = victim
	anchor = at
	left = seconds
	span = seconds
	look = style
	limbs = style.get("limbs", [])
	if limbs.is_empty():
		limbs = RuneTrap.shins_of(victim)
	if limbs.is_empty():
		limbs = [pair.Growth.lowest(victim)]
	body0 = victim.torso.global_position


func _ready() -> void:
	add_to_group("pair_grips")
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	if DisplayServer.get_name() != "headless":
		shape = VoxelShape.new()
		shape.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(shape)


func burn() -> void:
	if not burning and not done:
		burning = true
		burnt_at = age
		left = minf(left, float(pair.cfg.grip_burn_s))


func release(reason: String) -> void:
	if done:
		return
	done = true
	why = reason
	if is_instance_valid(f) and f.slow_timer > 0.0 and f.slow_factor <= float(look.get("slow", 0.0)) + 0.01:
		f.slow_timer = 0.0
	if shape != null:
		for c: Array in _coils():
			var k := scraps.size()
			scraps.append({"c": c, "v": Vector3(sin(k * 2.4), 1.1 + sin(k * 5.1) * 0.5, cos(k * 3.7)) * 1.6})
	age = 0.0
	ended.emit(reason)


func _physics_process(dt: float) -> void:
	age += dt
	if done:
		if age > 0.7:
			queue_free()
		return
	left -= dt
	if not is_instance_valid(f) or not f.alive or not is_instance_valid(f.torso):
		release("gone")
		return
	var torn := (float(look.get("slow", 0.0)) <= 0.0 and f.torso.global_position.distance_to(body0) > float(pair.cfg.tear_m)) or DuelDodge.passing(f) or f.state != "stand"
	if torn or left <= 0.0:
		release("torn" if torn else ("burnt" if burning else "time"))
		return
	f.slow(dt * 3.0, float(look.get("slow", 0.0)))   # (0 holds him; more only drags at him)
	if float(look.get("slow", 0.0)) > 0.0:
		return
	# The knot is tied down: the leg is drawn back to it, with no lift and no extra blow.
	for p: Variant in limbs:
		if not is_instance_valid(p) or p.severed or p.freeze:
			continue
		var d: Vector3 = (anchor - p.global_position).slide(UP)
		if d.length() > float(pair.cfg.grip_slack_m):
			p.apply_central_impulse(d.normalized() * p.mass * float(pair.cfg.grip_mps2) * dt)


func _process(_dt: float) -> void:
	if shape == null:
		return
	if not done:
		shape.set_cubes(_coils())
		return
	var out := []
	for s: Dictionary in scraps:
		var c: Array = (s.c as Array).duplicate()
		c[0] = (c[0] as Vector3) + (s.v as Vector3) * age - UP * 4.9 * age * age
		c[1] = float(c[1]) * maxf(0.05, 1.0 - age * 1.3)
		out.append(c)
	shape.set_cubes(out)


## Two strands wound against each other from the floor up the limb, in the limb's own frame, so they turn with him.
func _coils() -> Array:
	var out := []
	var cols: Array = look.get("colors", [Color("5d4a26"), Color("6f5b30"), Color("6f9a35")])
	var w := float(look.get("width_m", 0.062))
	var turns := float(look.get("turns", 2.3))
	var grow := clampf(age / float(look.get("wrap_s", 0.16)), 0.0, 1.0)
	for li in limbs.size():
		var p: Variant = limbs[li]
		if not is_instance_valid(p) or p.severed:
			continue
		var t: Transform3D = p.global_transform.orthonormalized()
		var half: Vector3 = p.half_ext
		var r := maxf(half.x, half.z) * float(look.get("bulk", 1.28)) + w * 0.35
		var n := 22
		for s in 2:
			for i in int(n * grow):
				var u := float(i) / n
				var a := (TAU * turns * u + PI * s) * (1.0 if s == 0 else -1.0)
				var pinch := 1.0 + 0.10 * sin(age * 7.0 + u * 5.0)
				var at := t * Vector3(cos(a) * r * pinch, lerpf(-half.y, half.y * 0.85, u), sin(a) * r * pinch)
				var c: Color = cols[(i + s) % cols.size()]
				var emit := float(look.get("emit", 0.0))
				if burning:
					var k := clampf((age - burnt_at) / float(pair.cfg.grip_burn_s) * 1.6 - u * 0.5, 0.0, 1.0)
					c = c.lerp(Color("17110f"), k)
					if fposmod(sin(i * 12.9 + li + floorf(age * 14.0)) * 437.5, 1.0) < 0.45:
						c = Color("ff8a1a")
						emit = 1.6
						out.append(VoxelShape.cube(at + UP * (0.06 + 0.16 * fposmod(age * 3.0 + u * 3.0, 1.0)), 0.075, Color("ffb52e"), 1.7))
				out.append(VoxelShape.cube(at, w * (1.0 - 0.35 * u), c, emit))
	return out
