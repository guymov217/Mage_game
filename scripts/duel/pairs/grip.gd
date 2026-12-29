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
	if f.has_meta(&"ord_brace_gap") and left>0.0:
		# Clock keeps running, but the knot follows the displaced boots.
		anchor += (f.torso.global_position-body0).slide(UP)
		body0 = f.torso.global_position
		return
	var torn := (float(look.get("slow", 0.0)) <= 0.0 and f.torso.global_position.distance_to(body0) > float(pair.cfg.tear_m)) or DuelDodge.passing(f) or f.state != "stand"
	if torn or left <= 0.0:
		release("burnt" if burning else ("torn" if torn else "time"))
		return
	f.slow(dt * 3.0, float(look.get("slow", 0.0)))   # (0 holds him; more only drags at him)
	if float(look.get("slow", 0.0)) > 0.0:
		return
	# The knot is tied down: the leg is drawn back to it, with no lift and no extra blow.
	var k: float = pair.home.room.yields(f)
	for p: Variant in limbs:
		if not is_instance_valid(p) or p.severed or p.freeze:
			continue
		var d: Vector3 = (anchor - p.global_position).slide(UP)
		if d.length() > float(pair.cfg.grip_slack_m):
			p.apply_central_impulse(d.normalized() * p.mass * float(pair.cfg.grip_mps2) * k * dt)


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
	if look.has("mound_m"):
		return _mound(cols)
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
		for s in int(look.get("strands", 2)):
			for i in int(n * grow):
				var u := float(i) / n
				var a := (TAU * turns * u + TAU * s / float(look.get("strands", 2))) * (1.0 if s % 2 == 0 else -1.0)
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
	if int(look.get("claws", 0)) > 0:
		_claws(out, grow, w, cols)
	return out


## Heavy wet matter that has closed over his boots and stands up round his shins, sucked in at every pull.
func _mound(cols: Array) -> Array:
	var out := []
	for li in limbs.size():
		var p: Variant = limbs[li]
		if not is_instance_valid(p) or p.severed:
			continue
		var foot: Vector3 = p.global_transform * Vector3(0.0, -p.half_ext.y, 0.0)
		var tall := float(look.mound_m) * clampf(age / 0.18, 0.0, 1.0)
		for j in 5:
			var u := j / 4.0
			var r := lerpf(0.3, 0.13, sqrt(u)) + 0.02 * sin(age * 9.0 + j)
			for i in 9 - j:
				var a := TAU * i / (9 - j) + j * 0.5
				out.append(VoxelShape.cube(foot + Vector3(cos(a) * r, tall * u, sin(a) * r), 0.14 - 0.05 * u, cols[(i * 3 + j + li) % cols.size()], 0.0, 1.0, 0.8))
	return out


## Thick roots that break the floor round his boots and lean in to his knees: from far off this is what holds him.
func _claws(out: Array, grow: float, w: float, cols: Array) -> void:
	if not is_instance_valid(f) or not is_instance_valid(f.torso):
		return
	var n := int(look.claws)
	var knee: float = float(look.get("knee_m", 0.55))
	var mid := Vector3(f.torso.global_position.x, anchor.y, f.torso.global_position.z)
	for c in n:
		var a := TAU * c / n + 0.4
		var d := Vector3(cos(a), 0, sin(a))
		var tall := knee * (0.85 + 0.35 * fposmod(sin(c * 7.3) * 43.7, 1.0))
		for i in int(11 * grow):
			var u := i / 10.0
			var at := mid + d * lerpf(0.52, 0.17, u * u) + d.cross(UP) * 0.16 * sin(u * 3.0 + c) + UP * tall * sin(u * PI * 0.5)
			var s := w * lerpf(2.1, 0.9, u)
			var col: Color = cols[(i + c) % cols.size()]
			var emit := 0.0
			if burning:
				var k := clampf((age - burnt_at) / float(pair.cfg.grip_burn_s) * 1.5 - u * 0.6, 0.0, 1.0)
				col = col.lerp(Color("17110f"), k)
				if fposmod(sin(i * 5.1 + c + floorf(age * 12.0)) * 437.5, 1.0) < 0.35:
					col = Color("ff7a1a")
					emit = 1.0
			out.append(VoxelShape.cube(at, s, col, emit))
			out.append(VoxelShape.cube(at + d * s * 0.5 + UP * s * 0.2, s * 0.7, cols[(i + c + 1) % cols.size()] if not burning else col, emit * 0.6))
