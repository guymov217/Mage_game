extends "res://scripts/duel/pairs/optical_field.gd"
## The jet breaks up in the light and stands as a rainbow one can walk on (rainbow_arch.gd): solid, slick, up, over and down the
## far side. Its spray still hangs under it and shows what hides there. A little damp on the cloth, never a conductive puddle.
## The ride is the one control of the cast. Shadow drops the arch, wind scatters it, ice makes the jet harmless.
const Arch := preload("res://scripts/duel/pairs/rainbow_arch.gd")
var mist := []
var arches: Array = []
var fans: Array = []                 # {at, way, born}: a shot split on the wall
var _wet := {}
var _span := 0.0
var _radius := 0.0
var _seat := {}                      # who the ride was granted to
var _asked := {}
var _dashed := false
var _drained := false
var _rises := {}                     # the Raise: {at, until}, the spring first and the arch out of it


func start() -> void:
	arc_mult = Tuning.f("combo.glare.arc_mult")
	_span = Tuning.f("combo.glare.mist_s")
	_radius = 3.0 * Tuning.f("spell.radius_m.bolt")
	super()


## The one control goes to the ride: whoever the spell struck is carried over, and no flash takes him too.
func contact(f: Fighter, part: VoxelPart, at: Vector3, dir: Vector3, k := 1.0) -> bool:
	if not super(f, part, at, dir, k):
		return false
	if not f is Creature and may_ride(f):
		_seat[f.get_instance_id()] = true
		if not has_meta(Flash.KEY):
			set_meta(Flash.KEY, {})
		(get_meta(Flash.KEY) as Dictionary)[f.get_instance_id()] = true
	return true


func granted(f: Fighter) -> bool:
	return _seat.has(f.get_instance_id())


## A foe's ride is a control like any other: asked for once, no longer than ride_s, never on top of another.
func may_ride(f: Fighter) -> bool:
	var id := f.get_instance_id()
	if not _asked.has(id):
		_asked[id] = not blocked.has(id) and not Knockback.guarded(f) and RuneTrap.claim_control(f, float(cfg.ride_s))
	return bool(_asked[id]) or granted(f)


func on_body(f: Fighter, part: VoxelPart, at: Vector3) -> void:
	if f is Creature or _wet.has(f.get_instance_id()):
		return
	_wet[f.get_instance_id()] = true
	ClothLayer.soak(f, part, at, float(cfg.wet_cloth))
	note("damp", part)


# ------------------------------------------------------------------------------------------------ where it stands

func arch_rids() -> Array[RID]:
	var out: Array[RID] = []
	for q: Node in home._alive():
		if q.get_script() == get_script():
			for arch: Arch in q.arches:
				for s: Dictionary in arch.segs:
					if is_instance_valid(s.node):
						out.append((s.node as StaticBody3D).get_rid())
	return out


## The length of floor free before `at` along `way`: an arch needs its far foot on something, higher or lower does not matter.
func _room(at: Vector3, way: Vector3, far: float) -> float:
	var d := far
	var space := get_world_3d().direct_space_state
	for h: float in [0.7, 1.5]:
		var ask := PhysicsRayQueryParameters3D.create(at + UP * h, at + UP * h + way * (far + 0.5), MASK)
		ask.exclude = arch_rids()
		var hit := space.intersect_ray(ask)
		if not hit.is_empty():
			d = minf(d, at.distance_to(hit.position - UP * h) - 0.5)
	while d > 2.0 and not ground(at + way * d + UP * 0.4).is_finite():
		d -= 0.4
	return d


## One arch from `at` along `way`. With a wall behind him it turns to where there is room.
func span(at: Vector3, way: Vector3, length: float, height: float, wide := 1.2, turn := true) -> Arch:
	var foot := ground(at + UP * 0.3)
	if not foot.is_finite() or arches.size() >= 9 or _drained:
		return null
	var best := _room(foot, way, length)
	var go := way
	if turn and best < length * 0.75:
		for deg: float in [45.0, -45.0, 90.0, -90.0]:
			var d := _room(foot, way.rotated(UP, deg_to_rad(deg)), length)
			if d > best + 0.5:
				best = d
				go = way.rotated(UP, deg_to_rad(deg))
	if best < float(cfg.least_m):
		note("no_room", foot)
		return null
	var far := ground(foot + go * best + UP * 0.4)
	if not far.is_finite():
		return null
	var arch := Arch.new()
	add_child(arch)
	arch.bands_out = wide > 2.0
	arch.lay(self, foot, far, height * clampf(best / length, 0.6, 1.0), wide, float(cfg.stand_s))
	arches.append(arch)
	lasting = true
	note("arch", foot)
	cue("wall_rise", foot)
	return arch


## Behind whoever was struck, so that the push itself puts him on it.
func _past(way: Vector3, at: Vector3) -> Vector3:
	for f: Fighter in others():
		if granted(f) and flat_gap(f, at) < 1.1:
			return f.torso.global_position + way * float(cfg.behind_m)
	return at + way * 0.2


func leave(a: Vector3, b: Vector3, kind: String) -> void:
	var way := flat_aim()
	match kind:
		"nova":
			var turns := []
			for f: Fighter in others():
				if granted(f):
					var d := (f.torso.global_position - a).slide(UP)
					turns.append(atan2(d.x, d.z))
					span(a + d.normalized() * maxf(1.5, d.length() + float(cfg.behind_m)), d.normalized(), float(cfg.small_m), float(cfg.small_high_m), 1.2, false)
			for i in int(cfg.ring_n):
				var yaw := atan2(way.x, way.z) + TAU * (i + 0.5) / int(cfg.ring_n)
				if turns.all(func(t): return absf(wrapf(t - yaw, -PI, PI)) > 0.6):
					var d := Vector3(sin(yaw), 0, cos(yaw))
					span(a + d * 1.5, d, float(cfg.small_m), float(cfg.small_high_m), 1.2, false)
			for i in 9:
				var at := a + way.rotated(UP, TAU * i / 9.0) * float(cfg.nova_m) * 0.68
				if sees(a, at):
					_hang(at, at, _radius, kind)
			return
		"wall":
			var push := way * 0.72
			span(a.lerp(b, 0.5) - way * float(cfg.wall_long_m) * 0.5, way, float(cfg.wall_long_m), float(cfg.wall_high_m), float(cfg.wall_wide_m), false)
			_hang(a + push, b + push, _radius + 0.47, kind)
			return
		"burst":
			for i in [-1, 0, 1]:
				var d := way.rotated(UP, deg_to_rad(float(cfg.burst_deg) * 0.55 * i))
				var from := a + d * 1.5
				for f: Fighter in others():
					var to := (f.torso.global_position - a).slide(UP)
					if granted(f) and to.normalized().dot(d) > 0.9 and to.length() < float(cfg.burst_m) + 0.5:
						d = to.normalized()
						from = f.torso.global_position + d * float(cfg.behind_m)
				span(from, d, float(cfg.small_m), float(cfg.small_high_m), 1.2, false)
		"beam":
			if not told.has("arch") and not told.has("no_room"):
				var line := (b - a).slide(UP)
				var hit := others().filter(granted)
				if hit.is_empty():
					span(a + way * 1.4, way, clampf(line.length() - 1.6, 3.0, float(cfg.beam_long_m)), float(cfg.beam_high_m))
				else:
					span(_past(way, hit[0].torso.global_position), way, maxf(4.5, float(cfg.beam_long_m) - line.length()), float(cfg.beam_high_m))
			for arch: Arch in arches:
				arch.end = maxf(arch.end, age + float(cfg.stand_s))
		"imbue":
			pass
		"raise":
			_rises = {"at": a, "until": age + float(cfg.arm_s) + float(cfg.scan_s) * 2.0}
		"rune":
			span(_past(way, a), way, float(cfg.rune_long_m), float(cfg.rune_high_m))
		_:
			span(_past(way, a), way, float(cfg.long_m), float(cfg.high_m))
	_hang(a, b, _radius * (0.68 if kind == "beam" else 1.0), kind)


func _hang(a: Vector3, b: Vector3, r: float, kind: String) -> void:
	if kind == "beam" and not mist.is_empty():
		var last: Dictionary = mist[-1]
		if (last.b as Vector3).distance_to(b) <= float(cfg.beam_gap_m):
			last.end = age + _span
			return
	if mist.size() >= 11:
		mist.pop_front()
	mist.append({"a":a,"b":b,"r":r,"kind":kind,"born":age,"end":age + _span})
	if not told.has("rainbow"):
		note("rainbow", a)


func _nearest(q: Dictionary, p: Vector3) -> Vector3:
	return q.a if q.a == q.b else Geometry3D.get_closest_point_to_segment(p, q.a, q.b)


func _read(a: Vector3, r: float) -> void:
	# Light the projection only when the actual image is inside the
	# bank. The lab's wider generic reveal radius must not leak out.
	var magic := court.get_node_or_null("PartyMagic")
	if is_instance_valid(magic) and is_instance_valid(magic.lab):
		var lab: Node = magic.lab
		var mirror: Dictionary = lab.mirrors.get(0, {})
		if mirror.get("id") == "illusion" and a.distance_to(mirror.pos) <= r and sees(a, mirror.pos):
			lab.clear_mirrors()
		if is_instance_valid(lab.perception) and lab.perception.kind == "illusion":
			for p: Vector3 in lab.perception.echoes:
				if a.distance_to(p) <= r and sees(a, p):
					lab.perception.dispel()
					break
	for c: Node in home._alive():
		if c != self and not c.retired and "illusion" in [c.spec.subject, c.spec.payload]:
			c.felt("light", a, r, 0.0, ev.tip)


func scan() -> void:
	mist = mist.filter(func(e): return age < e.end)
	if coat > 0.0:
		var at := source.torso.global_position
		_read(at, float(cfg.coat_m))
		for q: Array in near(at, float(cfg.coat_m)):
			keep(q[0], float(cfg.scan_s) * 2.1)
	for q: Dictionary in mist:
		_read(q.a, q.r)
		if q.a != q.b:
			_read(q.b, q.r)
			_read((q.a + q.b) * 0.5, q.r)
	for f: Fighter in others() + [source]:
		if not is_instance_valid(f) or not home.can_hit(f) or blocked.has(f.get_instance_id()):
			continue
		var p := f.torso.global_position
		for q: Dictionary in mist:
			var a := _nearest(q, p)
			if a.distance_to(p) > float(q.r) or not sees(a, p):
				continue
			if f != source:
				on_body(f, f.torso, p)
			keep(f, float(cfg.scan_s) * 2.1)
			break


func work(dt: float) -> void:
	super(dt)
	fans = fans.filter(func(q): return age - float(q.born) < 0.5)
	for arch: Arch in arches.duplicate():
		if arch.gone and not arch.alive():
			arches.erase(arch)
			arch.queue_free()
			continue
		arch.step(dt)
	if not retired and not _rises.is_empty() and age >= float(_rises.until):
		# (Whoever stood in the spring is struck by it first, and is then on the near foot of the arch.)
		var at: Vector3 = _rises.at
		_rises = {}
		span(_past(flat_aim(), at), flat_aim(), float(cfg.steep_m), float(cfg.steep_high_m))
	if retired or coat <= 0.0:
		return
	# While he wears it, each dash lays a small arch where the dash will let him go.
	var dash := DuelDodge.of_fighter(source)
	var now := dash != null and dash.dashing()
	if now and not _dashed and not (dash.dash_dir as Vector3).is_zero_approx():
		var way := (dash.dash_dir as Vector3).slide(UP).normalized()
		if arches.size() >= 2:
			(arches[0] as Arch).drop(true)
		span(source.torso.global_position + way * float(cfg.dash_m), way, float(cfg.small_m), float(cfg.small_high_m))
	_dashed = now


# ------------------------------------------------------------------------------------------------ what undoes it

func felt(school: String, at: Vector3, r: float, energy: float, from: Vector3) -> void:
	super(school, at, r, energy, from)
	for arch: Arch in arches:
		if arch.gone or arch.near(at, 0.4).is_empty():
			continue
		if arch.bands_out and school in ["light", "ice", "water"]:
			fans.append({"at": at, "way": (at - from).normalized() if from.is_finite() and from.distance_to(at) > 0.05 else flat_aim(), "born": age})
			note("split", school)
			cue("prism_split", at)
		elif school not in ["air", "shadow"]:
			arch.struck(at, r, blow_J(energy, float(cfg.blow_mps)))


func shade(at: Vector3, r: float) -> void:
	super(at, r)
	for arch: Arch in arches:
		if not arch.gone and not arch.near(at, r).is_empty():
			arch.dull = true
			arch.drop(true)
			note("dulled", at)


func gust(at: Vector3, r: float) -> void:
	var count := mist.size()
	mist = mist.filter(func(q): return at.distance_to(_nearest(q, at)) > r + float(q.r))
	var hit := false
	for arch: Arch in arches:
		if not arch.gone and not arch.near(at, r).is_empty():
			arch.blown((arch.point(0.5) - at).slide(UP).normalized() * 3.0)
			hit = true
	if count == mist.size() and not hit:
		return
	screens = screens.filter(func(q): return at.distance_to(_nearest(q, at)) > r + float(q.r))
	for id: int in lit.keys():
		hide_mark(id)
	note("scattered")
	cue("snow_wind", at)


func cold(at: Vector3, r: float) -> void:
	deflect(at, r)


func busy() -> bool:
	return super() or not mist.is_empty() or not arches.is_empty() or not fans.is_empty() or not _rises.is_empty()


func retire() -> void:
	super()
	mist.clear()
	for arch: Arch in arches:
		arch.drop(true)


# ------------------------------------------------------------------------------------------------ the picture

func glows() -> Array:
	for arch: Arch in arches:
		if not arch.gone:
			var k := smoothstep(0.0, 0.3, age - arch.born) * (0.3 if arch.dull else 1.0)
			return [{"at": arch.point(0.22) - UP * 0.9, "c": Color("ffb27a"), "e": 2.6 * k, "r": 5.0}, {"at": arch.point(0.5) + UP * 0.9, "c": Color("fff2cf"), "e": 3.0 * k, "r": 6.5},
				{"at": arch.point(0.78) - UP * 0.9, "c": Color("8fb8ff"), "e": 2.8 * k, "r": 5.0}]
	if not jet.is_empty():
		return [{"at": jet.to, "c": Art.WHITE, "e": 1.6, "r": 3.0}]
	return []


func paint(out: Array) -> void:
	var own := screens
	screens = []                     # (its spring shows itself as the arch, not as falling stars)
	super(out)
	screens = own
	var side := flat_aim().cross(UP)
	var calm := is_instance_valid(court.hud) and court.hud.reduce_motion
	var t := age * (0.32 if calm else 1.0)
	# What will stand is written on the floor first: one thin line of the seven colours.
	for e: Dictionary in screens:
		var k := clampf((age - float(e.born)) / float(cfg.arm_s), 0.0, 1.0)
		if k < 1.0:
			var from: Vector3 = (e.a as Vector3).lerp(e.b, 0.5) - UP * 0.86
			for i in 24:
				var d := side.rotated(UP, TAU * i / 24.0 + t * 1.4)
				out.append(VoxelShape.cube(from + d * (1.3 - 0.75 * k) + UP * 0.05, 0.07 + 0.05 * k, Art.SPECTRUM[i % 7], 0.9))
	# Fine drops hang and fall under each arch and catch its colours.
	for arch: Arch in arches:
		if arch.gone:
			continue
		var k := smoothstep(0.1, 0.4, age - arch.born)
		for i in (20 if arches.size() < 3 else 6):
			var u := rnd(i, 3) * 0.8 + 0.1
			var fall := fposmod(t * (0.42 + 0.2 * rnd(i, 5)) + rnd(i, 6), 1.0)
			var top := arch.point(u) - UP * (float(cfg.thick_m) + 0.08)
			var at := top.lerp(Vector3(top.x, minf(arch.a.y, arch.b.y), top.z), fall) + side * (rnd(i, 7) - 0.5) * arch.wide * 0.8
			out.append(VoxelShape.cube(at, 0.05 * k * (1.0 - fall * 0.4), Art.SPECTRUM[i % 7].lightened(0.35), 0.8, 1.0, 1.0))
	for q: Dictionary in fans:
		var u := (age - float(q.born)) / 0.5
		for i in 7:
			var d := (q.way as Vector3).rotated(UP, deg_to_rad((i - 3) * 11.0))
			for j in 9:
				out.append(VoxelShape.cube(q.at + d * (j * 0.3 + u * 1.2), 0.1 * (1.0 - u), Art.SPECTRUM[i], 1.1))
	for e: Dictionary in lit.values():
		if is_instance_valid(e.f) and is_instance_valid(e.f.torso) and e.f != source:
			var at: Vector3 = e.f.torso.global_position + UP * 0.98
			for i in 7:
				out.append(VoxelShape.cube(at + side * (i - 3) * 0.081 + UP * sin(i * 0.52) * 0.126, 0.094, Art.SPECTRUM[i], 0.98))
