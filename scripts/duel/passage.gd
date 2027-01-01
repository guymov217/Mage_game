extends Node3D
## ONE TORN OPENING THAT A BODY REALLY PASSES THROUGH. Any spell that moves somebody through space opens this, and only the
## spell decides who goes and when: the passage draws the hole, keeps his two halves adding up to one man, and shuts.
##   var p := Passage.open(self, {"at": floor, "shift": UP * 3.0, "r": 1.4, "seed": cast_id, "warn_s": 0.6})
##   p.tear(from_where_he_stands)          the slabs snap; before this the floor only cracks
##   p.enter(f); Passage.carry(f, shift)   he stands at the near mouth: his body is put `shift` on, his image stays and sinks
##   p.hurry(f, 0.1)                       he leaves the line half way: the rest of him is out in a moment
##   p.leave(f)                            he is whole
##   p.shut(0.08, true)                    the slabs ram together        p.struck(at, 1.0)   and a body lands on them
## The far mouth hangs over the near one or over another floor; both lie flat. The near mouth takes, the far one gives.
## Without a screen it holds the same state and draws nothing. Nothing in it is random, solid or paid.
const Art := preload("res://scripts/duel/passage_art.gd")
const Twin := preload("res://scripts/duel/passage_twin.gd")
const Path := preload("res://scripts/duel/pairs/open_grave_exit.gd")
const UP := Vector3.UP
const N := 9
const NEAR := 1
const FAR := 2
const BOTH := 3
const OPENS_S := 0.085

static var second_drawings := 0      # bodies drawn twice now, over the whole arena

var at := Vector3.ZERO
var shift := UP * 3.0
var r := 1.4
var warn_s := 0.6
var clock := 0.0
var art: Art
var inside := {}                     # fighter id -> {f, twin, drift, most, t, secs}
var loose := []                      # what fell off him and falls beside him: {n, rounds}
var torn_at := -1.0
var narrow := 1.0                    # how far the slabs still stand open
var rush := 1.0                      # how fast the grains fall
var tint := Color(0, 0, 0, 0)        # something soft holds it (alpha: how much)
var shutting := [{}, {}]             # {from, t, secs, hard} per mouth
var done := [false, false]
var struck_at := -1.0
var going := -1.0
var _going_s := 0.6
var _bite := PackedFloat32Array()    # how far each slab opens, of the radius
var _wide := 1.0
var _lift := PackedFloat32Array()
var _islands: Array = []
var _hat_twin: Twin
var late := false                    # the far mouth is torn only once somebody goes through (many wells at once)
var used_at := -1.0
var alone := false                   # only the far mouth is there: a picture of a way out that nothing comes out of
var _slot := 0


static func open(host: Node, o: Dictionary) -> Node3D:
	var p: Node3D = (load("res://scripts/duel/passage.gd") as GDScript).new()
	p.name = "Passage"
	p.top_level = true
	p.at = o.at
	p.shift = o.get("shift", UP * 3.0)
	p.r = float(o.get("r", 1.4))
	p.warn_s = maxf(0.05, float(o.get("warn_s", 0.6)))
	p._slot = int(o.get("seed", 0))
	p.late = bool(o.get("late", false))
	p.alone = bool(o.get("alone", false))
	p.tint = o.get("tint", Color(0, 0, 0, 0))
	p._bite = PackedFloat32Array(o.get("reach", []))
	# (in its place before it is in the tree: the drawing is built there, in the world)
	p.transform = Transform3D(Basis.IDENTITY, p.at)
	host.add_child(p)
	return p


func _ready() -> void:
	if _bite.size() != N:
		_bite.resize(N)
		_bite.fill(1.0)
	_lift.resize(N)
	for s in N:
		_lift[s] = 0.03 + 0.10 * pow(Art.h(s, _slot + 3), 2.0)
	if DisplayServer.get_name() != "headless":
		art = Art.new()
		art.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(art)
		var host := get_parent()
		art.setup(r, _slot, host.get("court") if host.get("court") is Node else null, at, shift)


func _exit_tree() -> void:
	for id: int in inside.keys():
		_free(id)
	if is_instance_valid(_hat_twin):
		_hat_twin.whole()
	loose.clear()


func far() -> Vector3:
	return at + shift


func is_torn() -> bool:
	return torn_at >= 0.0


## The slabs snap apart. Toward `from` (where he stands) the hole bites up to `more` metres further.
func tear(from := Vector3.INF, more := 0.4) -> void:
	if is_torn():
		return
	torn_at = clock
	if from.is_finite():
		var off := (from - at).slide(UP)
		var past := clampf(off.length() + 0.3 - r, 0.0, more)
		var a := atan2(off.z, off.x)
		for s in N:
			var d := absf(angle_difference(a, (s + 0.5) / N * TAU))
			_bite[s] = minf(1.3, _bite[s] * (1.0 + past / r * clampf(1.4 - d, 0.0, 1.0)))


## Solid stone stays under these places: whom the hole does not take, it does not drop.
func cover(points: Array) -> void:
	_islands = points.slice(0, 3)


## He goes through: from now on his body and his image are cut at the two mouths.
func enter(f: Fighter) -> void:
	var id := f.get_instance_id()
	if inside.has(id):
		return
	if used_at < 0.0:
		used_at = clock
	var row := {"f": f, "twin": null, "drift": 0.0, "most": 0.0, "t": -1.0, "secs": 0.0}
	if art != null and second_drawings < (2 if art.low else 4):
		var twin := Twin.new()
		add_child(twin)
		twin.start(f, at, shift)
		row.twin = twin
		second_drawings += 1
	inside[id] = row


func leave(f: Fighter) -> void:
	_free(f.get_instance_id())


func _free(id: int) -> void:
	if not inside.has(id):
		return
	var twin: Variant = inside[id].twin
	inside.erase(id)
	if is_instance_valid(twin):
		second_drawings -= 1
		twin.whole()
		twin.queue_free()


## He leaves the line of the fall with a part of him still on this side. What is left goes through at once: the image sinks
## and the far mouth is drawn up over his head by the same length, then he is whole.
func hurry(f: Fighter, seconds := 0.1) -> void:
	var id := f.get_instance_id()
	if not inside.has(id) or inside[id].t >= 0.0:
		return
	var top := far().y
	for p: VoxelPart in f.parts:
		if is_instance_valid(p) and not p.severed and not p.missing:
			top = maxf(top, p.global_position.y + p.half_ext.length())
	inside[id].most = top - far().y + 0.12
	inside[id].t = 0.0
	inside[id].secs = maxf(0.02, seconds)
	if inside[id].most <= 0.13:
		_free(id)


## His whole body, wand and joints at once, keeping every limb's own speed and spin.
static func carry(f: Fighter, by: Vector3, dv := Vector3.ZERO) -> void:
	for body: RigidBody3D in Path.limbs(f):
		var v := body.linear_velocity
		var spin := body.angular_velocity
		body.global_position += by
		body.linear_velocity = v + dv
		body.angular_velocity = spin
		body.snap_drawing()
		# (Elbows, knees and sleeves are drawn from the interpolated places: told of the new one, then that there was no other.)
		body.get_global_transform_interpolated()
		body.reset_physics_interpolation()


## On which sides a point of his at height `y` is drawn: [himself at the far mouth, his image at the near one].
func sides(f: Fighter, y: float) -> Array:
	var row: Dictionary = inside.get(f.get_instance_id(), {})
	if row.is_empty():
		return [true, false]
	var d := float(row.drift)
	return [y <= far().y + d, y - shift.y - d > at.y]


## A thing that came off him and falls down the same line, `rounds` times through at most.
func follow(n: Node3D, rounds := 9) -> void:
	if not is_instance_valid(n) or loose.any(func(q): return is_same(q.n, n)):
		return
	loose.append({"n": n, "rounds": rounds})
	if art != null:
		if not is_instance_valid(_hat_twin):
			_hat_twin = Twin.new()
			add_child(_hat_twin)
			_hat_twin.start(null, at, shift)
		_hat_twin.loose = loose.map(func(q): return q.n)


## It falls out of the far mouth for the last time and stays in the arena.
func let_go(n: Node3D) -> void:
	for q: Dictionary in loose:
		if is_same(q.n, n):
			q.rounds = 0


func holds() -> bool:
	return not inside.is_empty() or not loose.is_empty()


## The slabs come together in `seconds`: `hard`, faster and faster until they ram; else they sink shut.
func shut(seconds: float, hard := true, which := BOTH) -> void:
	for i in 2:
		if which & (i + 1) and not done[i] and (shutting[i] as Dictionary).is_empty():
			shutting[i] = {"from": _wide, "t": 0.0, "secs": maxf(0.01, seconds), "hard": hard}


func is_shut(which := NEAR) -> bool:
	return done[0 if which == NEAR else 1]


## Somebody comes down on the shut slabs: they break up and jump.
func struck(where: Vector3, k: float) -> void:
	if struck_at >= 0.0:
		return
	struck_at = clock
	if art != null:
		art.rim(0, "shock_at", Vector3(where.x, at.y, where.z))
		art.rim(0, "shock_k", k)


## The pieces crumble away and the passage goes with them (whatever is half through is whole first).
func finish(seconds := 0.7) -> void:
	if going >= 0.0:
		return
	for i in 2:
		if not done[i] and (shutting[i] as Dictionary).is_empty():
			shut(0.12, true, i + 1)
	going = 0.0
	_going_s = maxf(0.05, seconds)


## Light for the neighbourhood: [{at, c, e, r}], the near mouth from below, the far one from above.
func lamps() -> Array:
	var out := []
	for i in range(1 if alone else 0, 2):
		var e := _open_k(i) if i == 0 or not late or used_at >= 0.0 else 0.0
		if e > 0.03:
			var c := Art.TEAL.lerp(Color(tint, 1.0), tint.a)
			out.append({"at": (at + UP * 0.32) if i == 0 else (far() - UP * minf(1.2, shift.y * 0.4)), "c": c, "e": (1.3 if i == 0 else 0.7) * e * (0.25 if struck_at >= 0.0 else 1.0), "r": 2.2 + r})
	return out


func _open_k(i: int) -> float:
	if done[i]:
		return 0.0
	if torn_at < 0.0:
		return 0.22 * clampf(clock / warn_s, 0.0, 1.0)
	var s: Dictionary = shutting[i]
	return clampf((clock - torn_at) / OPENS_S, 0.0, 1.0) * (1.0 if s.is_empty() else clampf(1.0 - float(s.t) / float(s.secs), 0.0, 1.0))


func _physics_process(dt: float) -> void:
	clock += dt
	_wide = move_toward(_wide, narrow, dt * 6.0)
	for i in 2:
		var s: Dictionary = shutting[i]
		if not s.is_empty() and not done[i]:
			s.t = float(s.t) + dt
			if float(s.t) >= float(s.secs):
				done[i] = true
	for id: int in inside.keys():
		var row: Dictionary = inside[id]
		if not is_instance_valid(row.f) or not (row.f as Fighter).is_inside_tree():
			_free(id)
			continue
		if float(row.t) >= 0.0:
			row.t = float(row.t) + dt
			row.drift = float(row.most) * clampf(float(row.t) / float(row.secs), 0.0, 1.0)
			if float(row.t) >= float(row.secs):
				_free(id)
	for q: Dictionary in loose.duplicate():
		if not is_instance_valid(q.n) or not (q.n as Node3D).is_inside_tree():
			loose.erase(q)
			continue
		var n: Node3D = q.n
		var down: bool = not n is RigidBody3D or (n as RigidBody3D).linear_velocity.y < 0.0
		if down and n.global_position.y < at.y + 0.1 and not done[0] and int(q.rounds) > 0:
			q.rounds = int(q.rounds) - 1
			n.global_position += shift
			n.reset_physics_interpolation()
		elif int(q.rounds) <= 0 and n.global_position.y < far().y - 0.35:
			loose.erase(q)
	if is_instance_valid(_hat_twin):
		_hat_twin.loose = loose.map(func(q): return q.n)
		if loose.is_empty():
			_hat_twin.whole()
			_hat_twin.queue_free()
			_hat_twin = null
	if going >= 0.0:
		going += dt
		if going >= _going_s:
			queue_free()


# ------------------------------------------------------------------------------------------------ the picture

func _process(dt: float) -> void:
	if art == null:
		return
	var w := clampf(clock / warn_s, 0.0, 1.0)
	var since := clock - torn_at if torn_at >= 0.0 else -1.0
	var drift := 0.0
	for row: Dictionary in inside.values():
		drift = maxf(drift, float(row.drift))
		if is_instance_valid(row.twin):
			row.twin.shift = shift + UP * float(row.drift)
			row.twin.far_y = far().y + float(row.drift)
	art.place(1, far() + UP * drift)
	for i in 2:
		if i == 1 and late:
			w = clampf((clock - used_at) / 0.05, 0.0, 1.0) if used_at >= 0.0 else 0.0
			since = since if used_at >= 0.0 else -1.0
		var jaw := PackedFloat32Array()
		var lift := PackedFloat32Array()
		var s: Dictionary = shutting[i]
		for k in N:
			var open_ := 0.0
			if since >= 0.0:
				var u := clampf((since - 0.045 * Art.h(k, _slot + 1)) / OPENS_S, 0.0, 1.0)
				open_ = u * u * (3.0 - 2.0 * u) + 0.10 * sin(PI * clampf((since - 0.05) / 0.16, 0.0, 1.0))
				open_ *= float(_bite[k]) * _wide
			if not s.is_empty():
				var v := clampf(float(s.t) / float(s.secs), 0.0, 1.0)
				open_ *= 1.0 - (v * v if s.hard else v * v * (3.0 - 2.0 * v))
			if done[i]:
				open_ = 0.0
			jaw.append(open_)
			# (they strain up before they snap, stand while it is open, and lie flat once it has shut)
			var strain := smoothstep(0.42, 1.0, w) * (1.0 if since >= 0.0 else 0.55 + 0.12 * sin(clock * 41.0 + k * 2.1))
			var flat := 1.0 if s.is_empty() else 1.0 - clampf(float(s.t) / float(s.secs), 0.0, 1.0)
			lift.append(float(_lift[k]) * strain * (0.25 + 0.75 * flat))
		art.set_jaws(i, jaw)
		art.rim(i, "lift", lift)
		var gone := clampf(going / _going_s, 0.0, 1.0) if going >= 0.0 else 0.0
		art.rim(i, "gone", gone)
		var slabs := w > 0.40 if i == 0 else w > 0.12
		var grow := smoothstep(0.40, 0.62, w) if i == 0 else smoothstep(0.12, 0.95, w)
		art.rim(i, "grow", grow)
		art.rim(i, "wedge", 1.0 if i == 0 or w >= 1.0 else grow)
		# (the struck floor shows itself; the far mouth's shut slabs hang as stone until they crumble)
		var hole: bool = (struck_at < 0.0 or i == 1) and going < 0.0 and not (done[i] and i == 1)
		art.show_mouth(i, hole and (i == 0 or since >= 0.0) and not (alone and i == 0), slabs and gone < 1.0 and not (alone and i == 0))
		art.hole(i, "lid", 1.0 if since >= 0.0 or w > 0.42 else 0.0)
	w = clampf(clock / warn_s, 0.0, 1.0)
	since = clock - torn_at if torn_at >= 0.0 else -1.0
	art.hole(0, "crack", floorf(smoothstep(0.0, 0.85, w) * 12.0) / 12.0)
	art.rim(0, "grains", (smoothstep(0.3, 0.9, w) * 0.5 if since < 0.0 else 1.0) * (0.0 if done[0] or shift.slide(UP).length() > 0.5 else 1.0))
	art.rim(0, "rush", 1.0)
	art.rim(0, "shock", clock - struck_at if struck_at >= 0.0 else -1.0)
	var heat := (0.5 + 0.5 * w if since < 0.0 else 1.0 + 0.7 * exp(-since * 7.0))
	# (The blow puts the light out: what is left overhead only smoulders.)
	if struck_at >= 0.0:
		heat *= 0.22 + 0.78 * exp(-(clock - struck_at) * 9.0)
	art.both("glow", heat)
	if tint.a > 0.0:
		var c := Art.TEAL.lerp(Color(tint, 1.0), tint.a).srgb_to_linear()
		art.both("seam", Vector3(c.r, c.g, c.b))
	var isle := []
	for p: Vector4 in _islands:
		isle.append(Vector4(p.x - at.x, p.z - at.z, p.w, 1.0))
	while isle.size() < 3:
		isle.append(Vector4.ZERO)
	art.hole(0, "isle", isle)
	art.hole(1, "plug", _plugs())
	art.tick(dt, rush)
	art.bodies(_limbs(), shift.y)


## The men part way through, each as round limbs in the hole's own frame, dressed in his own colours.
func _limbs() -> Array:
	var out := []
	for row: Dictionary in inside.values():
		if is_instance_valid(row.f) and is_instance_valid((row.f as Fighter).torso) and out.size() < 4:
			out.append(_man(row.f, far() + UP * float(row.drift)))
	return out


## Where the far mouth's lid still stands for an eye above it: round whoever is in its plane at this moment.
func _plugs() -> Array:
	var out := []
	for row: Dictionary in inside.values():
		var f: Fighter = row.f if is_instance_valid(row.f) else null
		if f == null or not is_instance_valid(f.torso) or out.size() >= 4:
			continue
		var y := far().y + float(row.drift)
		for p: VoxelPart in f.parts:
			if is_instance_valid(p) and not p.severed and absf(p.global_position.y - y) < p.half_ext.length() + 0.08:
				var at_ := f.torso.global_position - far()
				# (the quad overhead is turned over: its z runs the other way)
				out.append(Vector4(at_.x, -at_.z, 0.62, 1.0))
				break
	while out.size() < 4:
		out.append(Vector4.ZERO)
	return out


static func _man(f: Fighter, from: Vector3) -> Array:
	var out := []
	var cloth := Color("5b4a78")
	var skin := Color("c79c7e")
	var hair := Color("d8d6d0")
	var trim := Color("b48a3c")
	var boot := Color("3a2c22")
	var w := f.get_parent() as Wizard
	if w != null:
		var l := WizardLook.look_of(w)
		cloth = w.robe if l.is_empty() else LookData.color("robe", String(l.robe))
		skin = WizardLook.skin_color(w)
		trim = WizardLook.band_color(w) if l.is_empty() else LookData.color("trim", String(l.trim))
		if not l.is_empty():
			hair = LookData.color("beard_c", String(l.beard_c), l)
			boot = LookData.color("boots", String(l.boots))
	for p: VoxelPart in f.parts:
		if not is_instance_valid(p) or p.severed or p.missing or out.size() >= 18:
			continue
		var e := p.half_ext
		var thick := clampf((e.x + e.z) * 0.5, 0.05, 0.3)
		var turn := p.global_transform.basis.orthonormalized()
		var up := turn.y
		var y := up * maxf(0.01, e.y - thick * 0.6)
		var c := p.global_position - from
		var part := String(p.part_name)
		if w == null:
			out.append([c + y, c - y, thick, skin if p == f.head else cloth.darkened(0.25 if part.begins_with("shin") else 0.0), thick])
		elif part.begins_with("thigh") or part.begins_with("foot") or part == "neck":
			continue
		elif part.to_lower().begins_with("forearm"):
			# (a sleeve that opens towards the hand, and the hand in it)
			out.append([c + y, c - y * 0.7, thick, cloth, thick * 1.7])
			out.append([c - y * 0.8, c - up * (e.y + 0.05), thick * 0.62, skin, thick * 0.55])
		elif part.begins_with("hand"):
			continue
		elif p == f.head:
			# (a face, the hair behind it, a beard below and before it, the shadow of the brows: never a blank peg)
			var fwd := turn.z
			out.append([c + up * e.y * 0.35, c - up * e.y * 0.35, thick * 0.94, skin, thick * 0.86])
			out.append([c + up * e.y * 0.3 - fwd * thick * 0.42, c - up * e.y * 0.6 - fwd * thick * 0.45, thick * 0.85, hair, thick * 0.7])
			out.append([c - up * e.y * 0.42 + fwd * thick * 0.55, c - up * (e.y + 0.14) + fwd * thick * 0.75, thick * 0.66, hair, 0.035])
			for s: float in [-1.0, 1.0]:
				out.append([c + up * e.y * 0.12 + fwd * thick * 0.80 + turn.x * s * thick * 0.24, c + up * e.y * 0.12 + fwd * thick * 0.80 + turn.x * s * thick * 0.5, 0.024, Color("241a18"), 0.02])
			if is_instance_valid(w.hat) and not w.hat.flown:
				var felt := WizardLook.hat_color(w)
				out.append([c + up * (e.y * 0.72), c + up * (e.y + 0.46), thick * 1.3, felt, 0.02])
			else:
				out.append([c + up * e.y * 0.5, c + up * e.y * 0.62, thick * 0.86, skin, thick * 0.8])
		elif p == f.torso:
			# (the trunk, the skirt over his legs, and the bright edge of the robe down the front of both)
			var fwd := turn.z
			out.append([c + y, c - y, thick, cloth, thick])
			# (the skirt hangs where his legs are, as his own does: under a leaning trunk the two halves of him stood a hand's breadth apart)
			var legs := -up
			for n: String in ["thighL", "thighR", "shinL", "shinR"]:
				var q: VoxelPart = f.by_name.get(n)
				if is_instance_valid(q) and not q.severed:
					legs += (q.global_position - p.global_position) * 2.0
			legs = legs.normalized()
			out.append([c - up * (e.y * 0.35), c + legs * (e.y + 0.62) - fwd * thick * 0.7, thick * 1.02, cloth, thick * 1.5])
			out.append([c + up * e.y * 0.7 + fwd * thick * 0.88, c + legs * (e.y + 0.60) + fwd * thick * 0.76, 0.038, trim, 0.05])
		else:
			out.append([c + y, c - y, thick, boot if part.begins_with("shin") else cloth, thick])
	return out
