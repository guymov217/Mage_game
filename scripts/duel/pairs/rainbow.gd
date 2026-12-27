extends "res://scripts/duel/pairs/optical_field.gd"
## Hanging spray is carried optically. A little damp on the cloth,
## never a conductive puddle, never a second control from re-entry.
var mist := []
var _wet := {}
var _span := 0.0
var _radius := 0.0


func start() -> void:
	arc_mult = Tuning.f("combo.glare.arc_mult")
	_span = Tuning.f("combo.glare.mist_s")
	_radius = 3.0 * Tuning.f("spell.radius_m.bolt")
	super()


func on_body(f: Fighter, part: VoxelPart, at: Vector3) -> void:
	if f is Creature or _wet.has(f.get_instance_id()):
		return
	_wet[f.get_instance_id()] = true
	ClothLayer.soak(f, part, at, float(cfg.wet_cloth))
	note("damp", part)


func leave(a: Vector3, b: Vector3, kind: String) -> void:
	if kind == "nova":
		for i in 9:
			var axis := flat_aim().rotated(UP, TAU * i / 9.0)
			var at := a + axis * float(cfg.nova_m) * 0.68
			if sees(a, at):
				_hang(at, at, _radius, kind)
	elif kind == "wall":
		var push := flat_aim() * 0.72
		_hang(a + push, b + push, _radius + 0.47, kind)
	else:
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


func gust(at: Vector3, r: float) -> void:
	var count := mist.size()
	mist = mist.filter(func(q): return at.distance_to(_nearest(q, at)) > r + float(q.r))
	if count == mist.size():
		return
	screens = screens.filter(func(q): return at.distance_to(_nearest(q, at)) > r + float(q.r))
	for id: int in lit.keys():
		hide_mark(id)
	note("scattered")
	cue("snow_wind", at)


func cold(at: Vector3, r: float) -> void:
	deflect(at, r)


func busy() -> bool:
	return super() or not mist.is_empty()


func retire() -> void:
	super()
	mist.clear()


func paint(out: Array) -> void:
	super(out)
	var side := flat_aim().cross(UP)
	var calm := is_instance_valid(court.hud) and court.hud.reduce_motion
	var t := age * (0.32 if calm else 1.0)
	for q: Dictionary in mist:
		var k := smoothstep(0.0, 0.19, age - float(q.born)) * smoothstep(0.0, 0.53, float(q.end) - age)
		var n := 8 if mist.size() > 3 else 24
		var bands := 4 if mist.size() > 3 else 7
		for i in n:
			var u := (i + 0.5) / n
			var arc := PI * (u - 0.5)
			var centre: Vector3 = q.a.lerp(q.b, u)
			var spread := float(q.r) * (0.34 if q.a != q.b else 0.91)
			var lift := float(cfg.mist_h) * (0.82 + 0.077 * sin(u * 4.0 + t))
			var p := centre + side * spread * sin(arc) + UP * (lift * cos(arc) - 0.29)
			for j in bands:
				var hue := (j * 2 if bands == 4 else j)
				var a := p - (UP * cos(arc) + side * sin(arc)) * (0.061 * hue)
				out.append(VoxelShape.cube(a, k * (0.081 if bands == 7 else 0.124), Art.SPECTRUM[hue], 0.61))
			for j in 2:
				var fall := fposmod(t * 0.68 + i * 0.58 + j * 0.49, 1.0)
				var a := p - UP * fall * 1.47 + flat_aim() * sin(i * 4.6 + fall * 2.73) * 0.39
				out.append(VoxelShape.cube(a, k * (0.086 - fall * 0.049), Art.SKY if j == 0 else Art.WHITE, 0.67))
	for e: Dictionary in lit.values():
		if is_instance_valid(e.f) and is_instance_valid(e.f.torso):
			var at: Vector3 = e.f.torso.global_position + UP * 0.98
			for i in 7:
				out.append(VoxelShape.cube(at + side * (i - 3) * 0.081 + UP * sin(i * 0.52) * 0.126, 0.094, Art.SPECTRUM[i], 0.98))
