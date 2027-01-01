extends Node3D
## How the copper boiler looks (boiler.gd has the rules): the pot in voxels with the outline pressed into it, its dials, the
## coals, the roof over the hall's vent and the hole in it, steam, planks, cracked stone, the lid. Everything it shows is a
## function of the thing's age and row, so a guest who comes in the middle sees the same; only what goes on for ever (coals,
## the chimney's idle puffs, the lid on a head) runs on this machine's own clock. Drawn only: nobody meets any of it.
const Cells := preload("res://scripts/ordan/maps/thing_cells.gd")
const METAL := preload("res://scripts/ordan/maps/things/boiler_metal.gdshader")
const THIN := preload("res://scripts/ordan/maps/things/boiler_lid.gdshader")
const CLOUD := preload("res://scripts/ordan/maps/things/boiler_cloud.gdshader")
const RAY := preload("res://scripts/ordan/maps/things/boiler_ray.gdshader")
const COPPER := Color("c8764a")
const BRIGHT := Color("ffc894")
const DEEP := Color("7a3f28")
const PRESSED := Color("874629")
const DARK := Color("33170f")
const BRASS := Color("d9a441")
const IRON := Color("34363f")
const OAK := Color("5b3d31")
const STONE := Color("5d5664")
const V := 0.05
const RIVET_S := [1.0, 1.35, 1.65, 1.9, 2.1, 2.28, 2.44, 2.58, 2.72, 2.86, 3.0]
const MOON := 16.0
const SHADE_S := 2.1               # so long before it lands its shadow is there
const LID_AT := Vector3(0, 2.10, 0)
const HOLE_R := 1.32
const PUFFS := 620
const COLUMN := 330
const COLUMN_S := 1.35             # the longest any of them lives
const SECTORS := 12
static var _plain := []            # [outer cells, inner cells], made once
static var _sectors := []          # of each of them: which cells look which way round it
static var _mats := {}

var thing: Node3D
var pot: Node3D
var outer: MultiMeshInstance3D
var inner: MultiMeshInstance3D
var lid: Node3D
var _lid_mat: ShaderMaterial
var _needles: Array = []
var _dials: Array = []
var _steam: MultiMesh
var _wisps: MultiMesh              # what goes on for ever: the chimney, a ruin that still smokes
var _bits: Array = []
var _bit_mesh: MultiMesh
var _bit_view: MultiMeshInstance3D
var _plug: Node3D
var _ray: MeshInstance3D
var _sky: MeshInstance3D
var _glint: MeshInstance3D
var _shade: MeshInstance3D
var _spot: SpotLight3D
var _fire: OmniLight3D
var _coals: Node3D
var _scorch: MeshInstance3D
var _ground: Node3D
var _cracks: Array = []
var _slabs: Array = []
var _crack_mesh: MultiMesh
var _slab_mesh: MultiMesh
var _cues: Array = []
var _age := 0.0
var _idle := 0.0
var _n := 0
var _pressed := false
var _puffs: Array = []
var _to_press: Array = []          # [cells, which of them, how many are done]
var _iron: MultiMeshInstance3D
var _iron_rows: Array = []
var _doused := false
var _loose_lid := {}               # the lid has fallen off a head: {t, at, v}
var _broken_t := -1.0


func setup(t: Node3D) -> void:
	thing = t
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	pot = Node3D.new()
	add_child(pot)
	outer = Cells.new()
	inner = Cells.new()
	for c: MultiMeshInstance3D in [outer, inner]:
		c.material_override = _mat("copper")
		pot.add_child(c)
	inner.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_fresh()
	_make_iron()
	_make_dials()
	_make_lid()
	_make_coals()
	_make_roof()
	_make_ground()
	var steam := _cloud(PUFFS)
	_steam = steam.multimesh
	_wisps = _cloud(40).multimesh
	draw(0.0)


static func _mat(kind: String) -> ShaderMaterial:
	if not _mats.has(kind):
		var m := ShaderMaterial.new()
		m.shader = METAL
		m.set_shader_parameter("metal", {"copper": 0.42, "plain": 0.0}[kind])
		m.set_shader_parameter("rough", {"copper": 0.62, "plain": 0.9}[kind])
		m.set_shader_parameter("rim", {"copper": 0.16, "plain": 0.10}[kind])
		_mats[kind] = m
	return _mats[kind]


## Boxes: [transform, colour, glow, metal].
static func _blocks(rows: Array, spare := 0) -> MultiMeshInstance3D:
	var box := BoxMesh.new()
	box.material = _mat("plain")
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = box
	mm.instance_count = rows.size() + spare
	for i in rows.size():
		mm.set_instance_transform(i, rows[i][0])
		mm.set_instance_color(i, (rows[i][1] as Color).srgb_to_linear())
		mm.set_instance_custom_data(i, Color(rows[i][2] if rows[i].size() > 2 else 0.0, rows[i][3] if rows[i].size() > 3 else 0.0, 0, 0))
	var v := MultiMeshInstance3D.new()
	v.multimesh = mm
	v.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	return v


static func _at(p: Vector3, size: Vector3, basis_ := Basis.IDENTITY) -> Transform3D:
	return Transform3D(basis_ * Basis.from_scale(size), p)


## A bar from `a` to `b`.
static func _bar(a: Vector3, b: Vector3, w: float) -> Transform3D:
	var y := (b - a).normalized()
	var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	return _at((a + b) * 0.5, Vector3(w, a.distance_to(b), w), Basis(x, y, x.cross(y)))


func _cloud(n: int) -> MultiMeshInstance3D:
	var quad := QuadMesh.new()
	var mat := ShaderMaterial.new()
	mat.shader = CLOUD
	quad.material = mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = quad
	mm.instance_count = n
	mm.visible_instance_count = 0
	var v := MultiMeshInstance3D.new()
	v.multimesh = mm
	v.custom_aabb = AABB(Vector3(-12, -1, -12), Vector3(24, 30, 24))
	v.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	v.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(v)
	return v


func _flat(kind: int, size: float, at: Vector3) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * size
	m.mesh = plane
	m.material_override = _ray_mat(kind)
	m.position = at
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)
	return m


static func _ray_mat(kind: int) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = RAY
	mat.set_shader_parameter("kind", kind)
	return mat


# --------------------------------------------------------------------------------------------------------- the copper

static func _body() -> Array:
	if not _plain.is_empty():
		return _plain
	var noise := FastNoiseLite.new()
	noise.seed = 11
	noise.frequency = 1.6
	var skin := []
	var flesh := []
	for iy in range(4, 44):
		var y := (iy + 0.5) * V
		var g: float = thing_girth(y)
		if g < 0.05:
			continue
		var n := ceili(g / V)
		for ix in range(-n, n):
			for iz in range(-n, n):
				var x := (ix + 0.5) * V
				var z := (iz + 0.5) * V
				var deep := _depth(sqrt(x * x + z * z), y)
				if deep < 0.0 or deep >= 0.2:
					continue
				var layer := int(deep / V)
				var tint := DARK
				if layer == 0:
					# Hammered: broad soft patches, no two voxels quite alike; green where water stood, soot over the fire.
					var beat := noise.get_noise_3d(floorf(x / 0.15) * 0.9, floorf(y / 0.15) * 0.9, floorf(z / 0.15) * 0.9)
					tint = COPPER.lightened(clampf(beat * 0.35 + 0.05, 0.0, 0.3)).darkened(clampf(-beat * 0.35, 0.0, 0.3))
					tint = tint.darkened(0.07 * float(hash(Vector3i(ix, iy, iz)) % 100) / 100.0)
					if y > 1.5 and noise.get_noise_3d(x * 2.0 + 40.0, y * 2.0, z * 2.0) > 0.42:
						tint = tint.lerp(Color("4c8a78"), 0.75)
					tint = tint.lerp(Color("4a2a22"), clampf((0.62 - y) / 0.45, 0.0, 0.8))
				elif layer == 1:
					tint = DEEP
				(skin if layer < 2 else flesh).append([Vector3(x, y, z), Vector3.ONE * V, tint.srgb_to_linear(), layer])
	# The hoops, and their rivets.
	for y: float in [0.62, 1.22, 1.80, 2.08]:
		var r: float = thing_girth(y) + 0.02
		var n := roundi(TAU * r / 0.05)
		for k in n:
			var a := TAU * k / n
			var out := Vector3(sin(a), 0, cos(a))
			for h: float in [-0.025, 0.025]:
				skin.append([out * r + Vector3.UP * (y + h), Vector3.ONE * 0.052, (BRASS if y > 2.0 else DEEP).darkened(0.1 * (k % 2)).srgb_to_linear(), 0])
	for ix in range(-9, 9):
		for iy in range(2, 22):
			for iz in range(-9, 9):
				var p := Vector3(ix + 0.5, iy + 0.5, iz + 0.5) * 0.1
				var deep := _depth(Vector2(p.x, p.z).length(), p.y)
				if deep >= 0.2 and deep < 0.45:
					flesh.append([p, Vector3.ONE * 0.1, DARK.darkened(0.25).srgb_to_linear(), 9])
	_plain = [skin, flesh]
	_sectors.clear()
	for list: Array in _plain:
		var by := []
		for k in SECTORS:
			by.append(PackedInt32Array())
		for i in list.size():
			var p: Vector3 = list[i][0]
			by[int(fposmod(atan2(p.x, p.z) / TAU, 1.0) * SECTORS) % SECTORS].append(i)
		_sectors.append(by)
	return _plain


static func thing_girth(y: float) -> float:
	return 0.93 * pow(maxf(0.0, 1.0 - pow((y - 1.22) / 1.02, 2.0)), 0.375)


## How far inside the copper a point is: across, or up and down where that is nearer.
static func _depth(q: float, y: float) -> float:
	if q > 0.93:
		return -1.0
	return minf(thing_girth(y) - q, 1.02 * sqrt(maxf(0.0, 1.0 - pow(q / 0.93, 2.0 / 0.75))) - absf(y - 1.22))


func _fresh() -> void:
	var all := _body()
	outer.set_cells(all[0])
	inner.set_cells(all[1])
	inner.visible = false
	outer.visible = true
	_pressed = false
	_to_press.clear()
	if _iron != null:
		for i: int in _iron.get_meta(&"rivets"):
			_iron.multimesh.set_instance_transform(i, _iron_rows[i][0])


## A wizard's outline from the front as a child would cut it out of dough: a round head under a wide hat, a broad trunk, short thick
## arms thrown up, legs apart, all of it on the belly. u across, w up, his belly at 0; how far outside of it, m (under 0: inside).
static func _him(u: float, w: float) -> float:
	w /= 0.93
	var p := Vector2(absf(u) / 0.93, w)
	var d := p.distance_to(Vector2(0, 0.47)) - 0.185                                          # head
	d = minf(d, _rod(p, Vector2(0, 0.645), Vector2(0.31, 0.625), 0.05))                       # brim
	var k := clampf((w - 0.66) / 0.36, 0.0, 1.0)                                              # crown
	d = minf(d, maxf(maxf(p.x - lerpf(0.20, 0.035, k), 0.62 - w), w - 1.02))
	d = minf(d, _rod(p, Vector2(0.06, 0.16), Vector2(0.10, -0.24), 0.20))                     # trunk
	d = minf(d, _rod(p, Vector2(0.20, 0.20), Vector2(0.55, 0.36), 0.095))                     # arm
	d = minf(d, p.distance_to(Vector2(0.58, 0.38)) - 0.12)                                    # hand
	d = minf(d, _rod(p, Vector2(0.15, -0.28), Vector2(0.31, -0.62), 0.115))                   # leg
	return minf(d, _rod(p, Vector2(0.32, -0.66), Vector2(0.43, -0.67), 0.10)) * 0.93          # boot


static func _rod(p: Vector2, a: Vector2, b: Vector2, r: float) -> float:
	return p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b)) - r


## Pressed into the copper: the outline goes in by a hand's breadth and stays copper (in the shade under its upper edge, bright on
## its lower one), its lip shines. A slice of the cells in each frame: he covers it, and the blow has enough to do.
func _press() -> void:
	if _pressed:
		return
	_pressed = true
	inner.visible = true
	_to_press.clear()
	for k in 2:
		var view: MultiMeshInstance3D = [outer, inner][k]
		view.cells = (view.cells as Array).duplicate()
		var out: Vector3 = thing.side()
		if not is_nan(thing.roll()):
			for i: int in view.gone.keys():        # (the crater of the blow itself, told a moment before: the dent is that)
				if (view.cells[i][0] as Vector3).dot(out) > 0.2:
					view.gone.erase(i)
					view.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(view.cells[i][1]), view.cells[i][0]))
		var mine: Array = _sectors[k]
		for q in SECTORS:
			var a := TAU * (q + 0.5) / SECTORS
			if Vector3(sin(a), 0, cos(a)).dot(out) > -0.15:
				_to_press.append([view, mine[q], 0])
	for i: int in _iron.get_meta(&"rivets"):
		var row: Array = _iron_rows[i]
		if (row[0] as Transform3D).origin.dot(thing.side()) > 0.2 and _dent((row[0] as Transform3D).origin) < 0.05:
			_iron.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))


## How far outside the dent a point of the copper is.
func _dent(p: Vector3) -> float:
	var across: Vector3 = Vector3.UP.cross(thing.side())
	var x := p.dot(across)
	var y: float = p.y - thing.BELLY
	var deg: float = thing.roll()
	if is_nan(deg):
		return Vector2(x, y).length() - 0.46 - 0.05 * sin(5.0 * atan2(y, x))
	var turn := deg_to_rad(deg)
	return _him(x * cos(turn) - y * sin(turn), x * sin(turn) + y * cos(turn))


func _press_on(most: int) -> void:
	var left := most
	while left > 0 and not _to_press.is_empty():
		var job: Array = _to_press[-1]
		var list: PackedInt32Array = job[1]
		var to := mini(list.size(), int(job[2]) + left)
		left -= to - int(job[2])
		_press_cells(job[0], list, job[2], to)
		job[2] = to
		if to >= list.size():
			_to_press.pop_back()


func _press_cells(view: MultiMeshInstance3D, list: PackedInt32Array, from: int, to: int) -> void:
	var out: Vector3 = thing.side()
	var across := Vector3.UP.cross(out)
	var deg: float = thing.roll()
	var man := not is_nan(deg)
	var turn := deg_to_rad(deg) if man else 0.0
	var c := cos(turn)
	var s := sin(turn)
	var mm := view.multimesh
	for n in range(from, to):
		var i := list[n]
		var row: Array = view.cells[i]
		var p: Vector3 = row[0]
		if p.dot(out) < 0.2 or view.gone.has(i):
			continue
		var x := p.dot(across)
		var y: float = p.y - thing.BELLY
		var d := _him(x * c - y * s, x * s + y * c) if man else Vector2(x, y).length() - 0.46 - 0.05 * sin(5.0 * atan2(y, x))
		if d > 0.042:
			continue
		var way := Vector3(p.x, 0, p.z).normalized()
		if d < 0.0:
			if row[3] < 2 and p.y < 2.09:           # (both of its layers: no slit where it goes down steeply)
				# (What is a hand's breadth higher tells where the light does not come: under an upper edge.)
				var above := _him(x * c - (y + 0.09) * s, x * s + (y + 0.09) * c) if man else Vector2(x, y + 0.09).length() - 0.46
				var below := _him(x * c - (y - 0.07) * s, x * s + (y - 0.07) * c) if man else Vector2(x, y - 0.07).length() - 0.46
				var deep := (0.15 if man else 0.19) * smoothstep(-0.02, 0.07, -d)
				var tint := PRESSED.darkened(0.10 * float(hash(p) % 100) / 100.0)
				tint = tint.darkened(0.45 * smoothstep(-0.07, 0.05, above))
				tint = tint.lerp(COPPER.lightened(0.25), 0.55 * smoothstep(-0.05, 0.04, below))
				view.cells[i] = [p - way * deep, row[1] * 1.04, tint.srgb_to_linear(), row[3]]
				mm.set_instance_color(i, view.cells[i][2])
				mm.set_instance_transform(i, Transform3D(Basis.from_scale(view.cells[i][1]), view.cells[i][0]))
			elif row[3] != 9:
				view._off(i)
		elif row[3] == 0:
			view.cells[i] = [p + way * 0.016, row[1] * 1.08, BRIGHT.srgb_to_linear(), 0]
			mm.set_instance_color(i, view.cells[i][2])
			mm.set_instance_transform(i, Transform3D(Basis.from_scale(view.cells[i][1]), view.cells[i][0]))


func carve(at: Vector3, r: float) -> void:
	_press_on(1 << 20)
	inner.visible = outer.visible
	outer.carve(at, r)
	inner.carve(at, r * 0.8)


func mend() -> void:
	_fresh()


# ------------------------------------------------------------------------------------------- iron, dials, lid, coals

func _make_iron() -> void:
	var rows := []
	for k in 3:
		var b := Basis(Vector3.UP, TAU * k / 3.0 + 0.5)
		rows.append([_bar(b * Vector3(0, 0.50, 0.55), b * Vector3(0, 0.0, 0.80), 0.11), IRON, 0.0, 0.3])
		rows.append([_at(b * Vector3(0, 0.03, 0.82), Vector3(0.17, 0.06, 0.2), b), IRON, 0.0, 0.3])
	for y: float in [0.62, 1.22, 1.80]:
		var r: float = thing_girth(y) + 0.055
		for k in 18:
			var a := TAU * (k + 0.5) / 18.0
			rows.append([_at(Vector3(sin(a) * r, y, cos(a) * r), Vector3.ONE * 0.062, Basis(Vector3.UP, a)), COPPER.lightened(0.35), 0.0, 0.5])
	_iron = _blocks(rows)
	_iron_rows = rows
	_iron.set_meta(&"rivets", range(6, rows.size()))
	pot.add_child(_iron)


## Three round dials on the shoulders, one of them to the middle of the hall: from every seat one is seen.
func _make_dials() -> void:
	var first := atan2(-thing.position.x, -thing.position.z) if thing.position.length() > 0.1 else 0.0
	for k in 3:
		var dial := Node3D.new()
		pot.add_child(dial)
		dial.transform = Transform3D(Basis(Vector3.UP, first + TAU * k / 3.0), Vector3.ZERO) * Transform3D(Basis(Vector3.RIGHT, -0.32), Vector3(0, 2.24, 0.56))
		_dials.append([dial, dial.transform])
		var rows := [[_bar(Vector3(0, -0.36, -0.10), Vector3(0, -0.1, -0.05), 0.09), BRASS.darkened(0.2), 0.0, 0.5]]
		for x in range(-6, 7):
			for y in range(-6, 7):
				var p := Vector2(x, y) * 0.04
				if p.length() < 0.235:
					rows.append([_at(Vector3(p.x, p.y, 0), Vector3(0.041, 0.041, 0.05)), Color("f3ead2"), 0.35])
		for i in 30:
			var a := TAU * i / 30.0
			rows.append([_at(Vector3(cos(a) * 0.26, sin(a) * 0.26, 0.01), Vector3(0.055, 0.055, 0.1), Basis(Vector3.BACK, a)), BRASS, 0.05, 0.5])
		for i in 17:
			var a := deg_to_rad(210.0 - i * 15.0)
			rows.append([_at(Vector3(cos(a) * 0.185, sin(a) * 0.185, 0.03), Vector3(0.05, 0.055, 0.02), Basis(Vector3.BACK, a)),
				Color("3f9a55") if i < 8 else (Color("e8b030") if i < 12 else Color("e02a22")), 0.55 if i < 12 else 0.9])
		dial.add_child(_blocks(rows))
		var hand := Node3D.new()
		dial.add_child(hand)
		hand.add_child(_blocks([[_at(Vector3(0.075, 0, 0.055), Vector3(0.21, 0.034, 0.02)), Color("15151c")], [_at(Vector3(0, 0, 0.06), Vector3(0.07, 0.07, 0.03)), BRASS, 0.0, 0.5]]))
		_needles.append(hand)


## Its lid with the chimney on it: a brim, a crown. (Whoever looks at it long enough sees a hat.)
func _make_lid() -> void:
	lid = Node3D.new()
	lid.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(lid)
	var rows := []
	var s := 0.05
	for iy in 15:
		var y := (iy + 0.5) * s
		for ix in range(-9, 9):
			for iz in range(-9, 9):
				var q := Vector2(ix + 0.5, iz + 0.5).length() * s
				var a := atan2(ix + 0.5, iz + 0.5)
				var tint := COPPER
				var here := false
				if iy == 0:
					here = q < 0.41 and q > 0.1
					tint = BRASS if q > 0.355 else COPPER.darkened(0.15)
				elif iy == 1:
					here = q < 0.29 and q > 0.1
					tint = COPPER
				else:
					var r := 0.215 if iy in [2, 3, 13, 14] else 0.185
					here = q < r and q > 0.105
					tint = BRASS if iy in [3, 13] else (Color("2a1712") if iy == 14 else COPPER.lightened(0.10 + 0.08 * sin(a * 2.0)).darkened(0.05 * (iy % 2)))
				if here:
					rows.append([_at(Vector3((ix + 0.5) * s, y, (iz + 0.5) * s), Vector3.ONE * s), tint, 0.0, 0.42])
	var hat := _blocks(rows)
	_lid_mat = _mat("plain").duplicate()
	_lid_mat.shader = THIN
	hat.material_override = _lid_mat
	lid.add_child(hat)


func _make_coals() -> void:
	_coals = Node3D.new()
	add_child(_coals)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var rows := []
	for i in 95:
		var a := rng.randf() * TAU
		var r := 0.52 * sqrt(rng.randf())
		var hot := i % 5 < 2
		rows.append([_at(Vector3(cos(a) * r, 0.03 + 0.11 * (1.0 - r / 0.52) * rng.randf() + 0.03, sin(a) * r), Vector3.ONE * rng.randf_range(0.05, 0.12), Basis(Vector3(1, 1, 0).normalized(), rng.randf() * 3.0)),
			Color("ff7a2e") if hot else Color("241c1e"), 2.6 if hot else 0.0])
	_coals.add_child(_blocks(rows))
	_fire = OmniLight3D.new()
	_fire.light_color = Color("ff8a3c")
	_fire.omni_range = 3.4
	_fire.position = Vector3(0, 0.3, 0)
	add_child(_fire)
	_scorch = _flat(1, 1.7, Vector3(0, 0.012, 0))
	(_scorch.material_override as ShaderMaterial).set_shader_parameter("power", 0.6)


# ------------------------------------------------------------------------------------------- the roof, and what falls

## The vent in the hall's roof is boarded over. He goes through it once; the hole is his own size and stays.
func _make_roof() -> void:
	var hall: Rect2 = thing.board.court.bounds
	var half: float = 0.28 * (hall.size.x * 0.5 + 2.0) + 0.6
	var mid: Vector3 = thing.hole()
	var up := mid.y
	var from: Vector3 = -thing.position
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	var whole := []
	var plug := []
	var wide := 0.36
	var n := ceili(half * 2.0 / wide)
	for k in n:
		var z := from.z - half + (k + 0.5) * wide
		var cut := HOLE_R * HOLE_R - pow(z - mid.z, 2.0)
		var tint := OAK.darkened(rng.randf_range(0.0, 0.35))
		var spans := []
		if cut > 0.01:
			var l := mid.x - sqrt(cut) + rng.randf_range(-0.22, 0.10)
			var r := mid.x + sqrt(cut) + rng.randf_range(-0.10, 0.22)
			spans = [[from.x - half, l, 0], [r, from.x + half, 0], [l, r, 1]]
		else:
			spans = [[from.x - half, from.x + half, 0]]
		for sp: Array in spans:
			var a: float = sp[0]
			while a < float(sp[1]) - 0.02:
				var b := minf(float(sp[1]), a + rng.randf_range(1.6, 3.4))
				if float(sp[1]) - b < 0.4:
					b = sp[1]
				(plug if sp[2] == 1 else whole).append([_at(Vector3((a + b) * 0.5, up + rng.randf_range(0.0, 0.05), z), Vector3(b - a - 0.025, 0.09, wide - 0.03)), tint.lightened(rng.randf_range(0.0, 0.08)), 0.0])
				a = b
			if cut > 0.01 and sp[2] == 0:
				# Where it broke the wood is fresh.
				var end: float = sp[1] if is_equal_approx(sp[0], from.x - half) else sp[0]
				whole.append([_at(Vector3(end, up, z), Vector3(0.12, 0.10, wide - 0.05), Basis(Vector3.UP, 0.4 * (k % 3 - 1))), Color("c08a5a"), 0.12])
	for k in range(-2, 3):
		var x := from.x + k * half * 0.45
		for sp: Vector2 in ([Vector2(from.z - half, mid.z - 1.5), Vector2(mid.z + 1.5, from.z + half)] if absf(x - mid.x) < 1.45 else [Vector2(from.z - half, from.z + half)]):
			whole.append([_at(Vector3(x, up - 0.12, (sp.x + sp.y) * 0.5), Vector3(0.16, 0.16, sp.y - sp.x)), IRON, 0.0, 0.2])
	var roof := _blocks(whole)
	roof.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(roof)
	_plug = _blocks(plug)
	(_plug as MultiMeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_plug)
	_sky = _flat(3, HOLE_R * 2.0 + 1.0, mid + Vector3.UP * 0.35)
	_ray = MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = HOLE_R * 0.86
	cone.bottom_radius = HOLE_R * 1.25
	cone.height = up
	cone.cap_top = false
	cone.cap_bottom = false
	cone.radial_segments = 40
	_ray.mesh = cone
	_ray.material_override = _ray_mat(0)
	_ray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ray)
	_spot = SpotLight3D.new()
	_spot.light_color = Color("cfdcff")
	_spot.light_energy = MOON
	_spot.spot_range = up + 3.0
	_spot.spot_angle = rad_to_deg(atan(HOLE_R * 1.5 / up))
	_spot.spot_attenuation = 0.4
	_spot.position = mid
	add_child(_spot)
	_glint = MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 1.7
	_glint.mesh = quad
	var shine := _ray_mat(2)
	_glint.material_override = shine
	_glint.position = mid + Vector3.DOWN * 0.25
	_glint.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_glint)
	_shade = _flat(4, 2.0, Vector3(0, 0.02, 0))


func _make_ground() -> void:
	_ground = Node3D.new()
	add_child(_ground)
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var rows := []
	for i in 13:
		var a := TAU * (i + rng.randf_range(-0.3, 0.3)) / 13.0
		var p := Vector3(cos(a), 0, sin(a)) * 0.85
		var far := rng.randf_range(1.7, 3.3)
		while p.length() < far:
			a += rng.randf_range(-0.45, 0.45)
			var q := p + Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.25, 0.5)
			var w := lerpf(0.10, 0.025, clampf((p.length() - 0.8) / (far - 0.8), 0.0, 1.0))
			rows.append([p, q, w])
			if rng.randf() < 0.35:
				var b := a + rng.randf_range(0.5, 1.0) * (1.0 if rng.randf() < 0.5 else -1.0)
				rows.append([q, q + Vector3(cos(b), 0, sin(b)) * rng.randf_range(0.2, 0.5), w * 0.7])
			p = q
	_cracks = rows
	var bars := []
	for r: Array in rows:
		bars.append([Transform3D.IDENTITY, Color("120f14")])
	var v := _blocks(bars)
	v.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_crack_mesh = v.multimesh
	_ground.add_child(v)
	bars = []
	for i in 58:
		var ring := 0 if i < 24 else 1
		var a := TAU * (i % 24) / 24.0 + rng.randf_range(-0.1, 0.1) + (0.13 if ring == 1 else 0.0)
		if ring == 1:
			a = rng.randf() * TAU
		_slabs.append({"a": a, "r": rng.randf_range(0.98, 1.22) if ring == 0 else rng.randf_range(1.2, 1.75), "lean": rng.randf_range(0.35, 0.85) if ring == 0 else rng.randf_range(0.05, 0.4),
			"size": Vector3(rng.randf_range(0.24, 0.42), 0.14, rng.randf_range(0.24, 0.40)) if ring == 0 else Vector3.ONE * rng.randf_range(0.07, 0.17), "yaw": rng.randf_range(-0.4, 0.4)})
		bars.append([Transform3D.IDENTITY, STONE.lightened(rng.randf_range(0.0, 0.18)).darkened(rng.randf_range(0.0, 0.15))])
	v = _blocks(bars)
	_slab_mesh = v.multimesh
	_ground.add_child(v)


## Everything that flies, laid out from the row at the moment it goes off (the same on every screen).
func _lay_bits() -> void:
	_bits.clear()
	_puffs.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = 4000 + int(thing.extra) % 512
	var out: Vector3 = thing.side()
	var num: Callable = thing.num
	for i in RIVET_S.size():
		var y: float = [1.22, 1.80, 0.62][i % 3]
		var a: float = atan2(out.x, out.z) + ([0.75, -0.8, 1.15, -1.2, 0.5, -0.45, 1.6, -1.7, 2.3, -2.4, 3.1] as Array)[i]
		var way := Vector3(sin(a), 0, cos(a))
		_bits.append({"t": RIVET_S[i], "p": way * (thing_girth(y) + 0.05) + Vector3.UP * y, "v": way * rng.randf_range(3.2, 5.5) + Vector3.UP * rng.randf_range(1.5, 3.8), "s": Vector3.ONE * 0.075,
			"c": COPPER.lightened(0.4), "w": 22.0, "pot": true, "glow": 0.25, "way": way, "y": y})
	if not thing.cold():
		var launch: float = num.call("launch_s")
		for i in 46:
			var a := rng.randf() * TAU
			_bits.append({"t": launch + rng.randf_range(0.0, 0.12), "p": Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.1, 0.5) + Vector3.UP * 0.08, "v": Vector3(cos(a), 0, sin(a)) * rng.randf_range(1.5, 6.0) + Vector3.UP * rng.randf_range(0.5, 4.5),
				"s": Vector3.ONE * rng.randf_range(0.04, 0.09), "c": Color("ff7a2e") if i % 3 else Color("241c1e"), "w": 12.0, "glow": 2.6 if i % 3 else 0.0, "cool": true})
		var through := through_s()
		var mid: Vector3 = thing.hole()
		for i in 40:
			var a := rng.randf() * TAU
			var r := HOLE_R * sqrt(rng.randf())
			var late := i >= 32                    # (a few more when it comes back)
			var fast := i % 5 < 3
			_bits.append({"t": num.call("land_s") - 0.62 if late else through, "p": mid + Vector3(cos(a) * r, rng.randf_range(-0.2, 0.1), sin(a) * r),
				"v": Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.3, 1.7) + Vector3.UP * (rng.randf_range(-7.5, -3.0) if fast else rng.randf_range(0.0, 5.0)),
				"s": Vector3(rng.randf_range(0.35, 1.0), 0.06, rng.randf_range(0.10, 0.30)), "c": OAK.lightened(rng.randf_range(0.0, 0.25)) if i % 4 else Color("c08a5a"), "w": rng.randf_range(2.0, 7.0), "glow": 0.0})
		var down: Vector3 = thing.landing()
		for i in 70:
			var a := rng.randf() * TAU
			var k := rng.randf()
			_bits.append({"t": num.call("land_s"), "p": down + Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.8, 1.2) + Vector3.UP * 0.05, "v": Vector3(cos(a), 0, sin(a)) * lerpf(1.0, 4.4, k) + Vector3.UP * lerpf(5.5, 1.8, k) * rng.randf_range(0.6, 1.0),
				"s": Vector3.ONE * rng.randf_range(0.05, 0.17), "c": STONE.lightened(rng.randf_range(0.0, 0.2)), "w": 9.0, "glow": 0.0})
	for b: Dictionary in _bits:
		b.axis = Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized()
	if _bit_view != null:
		_bit_view.queue_free()
	_bit_view = _blocks(_bits.map(func(b: Dictionary) -> Array: return [Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO), b.c, b.glow]))
	_bit_view.custom_aabb = AABB(Vector3(-12, -1, -12), Vector3(24, 30, 24))
	_bit_mesh = _bit_view.multimesh
	add_child(_bit_view)


## When its top meets the boards.
func through_s() -> float:
	var roof: float = thing.num("roof_m")
	return thing.num("launch_s") + thing.num("roof_s") * pow((roof - 2.3) / roof, 1.0 / 2.1)


func _lies(b: Dictionary, t: float) -> bool:
	return _bit(b, t).origin.is_equal_approx(_bit(b, t + 0.1).origin) or t > 5.0


## Thrown up, down, one bounce, and it lies.
func _bit(b: Dictionary, t: float) -> Transform3D:
	if t < 0.0:
		return Transform3D(Basis.from_scale(b.s if b.get("pot", false) else Vector3.ZERO), pot.transform * (b.p as Vector3) if b.get("pot", false) else b.p)
	var p: Vector3 = b.p
	var v: Vector3 = b.v
	var g := 9.81
	var low: float = (b.s as Vector3).y * 0.5
	var fall := (v.y + sqrt(maxf(0.0, v.y * v.y + 2.0 * g * maxf(0.0, p.y - low)))) / g
	var spin: float = b.w * minf(t, fall)
	var at := p
	var flat := false
	if t < fall:
		at = p + v * t + Vector3.DOWN * 0.5 * g * t * t
	else:
		at = p + v * fall
		at.y = low
		var hit := absf(v.y - g * fall) * 0.24
		var s := t - fall
		var hop := 2.0 * hit / g
		if s < hop:
			at.y = low + hit * s - 0.5 * g * s * s
			spin += b.w * 0.6 * s
		else:
			flat = true
		at += v.slide(Vector3.UP) * 0.22 * (1.0 - exp(-4.0 * s))
	var turn := Basis(b.axis, spin)
	if flat:
		turn = Basis(Vector3.UP, spin + (b.axis as Vector3).x * 3.0)
	return Transform3D(turn * Basis.from_scale(b.s), at)


# ------------------------------------------------------------------------------------------------------------ its play

func look(state: int, old: int) -> void:
	if state == thing.READY:
		_cues.clear()
		_bits.clear()
		_loose_lid = {}
		_lid_mat.set_shader_parameter("thin", 0.0)
		_broken_t = -1.0
		if _bit_view != null:
			_bit_view.queue_free()
			_bit_view = null
			_bit_mesh = null
		draw(0.0)
		return
	if state == thing.LOOSE:
		draw(0.0)
		_sound("world.boiler_rivet", thing.global_position + Vector3.UP * 1.8, 0.0)
		return
	if state in [thing.ACTIVE, thing.SPENT] and old in [thing.READY, thing.LOOSE]:
		_press()
		_lay_bits()
		_lay_cues()
		_age = thing.board.age_of(thing) - 0.02 if state == thing.ACTIVE else 1.0e6
		_broken_t = -1.0


func _lay_cues() -> void:
	var num: Callable = thing.num
	var at: Vector3 = thing.global_position + Vector3.UP
	_cues = [[0.0, "world.boiler_dent", at, 0.0, 0.35]]
	for i in RIVET_S.size():
		_cues.append([RIVET_S[i], "world.boiler_rivet", at, -5.0 + i * 0.4, 0.0])
	_cues.append([1.25, "world.boiler_pressure", at, 0.0, 0.0])
	var launch: float = num.call("launch_s")
	if thing.cold():
		_cues.append([launch, "world.boiler_burp", at, 0.0, 0.15])
		_cues.append([launch + num.call("hop_s"), "world.boiler_lid", at, 2.0, 0.3])
		return
	var down: Vector3 = thing.to_global(thing.landing()) + Vector3.UP
	_cues.append([launch, "world.boiler_launch", at, 0.0, 0.55])
	_cues.append([through_s(), "world.boiler_roof", at + Vector3.UP * 5.0, 2.0, 0.3])
	_cues.append([glint_s(), "world.boiler_glint", at + Vector3.UP * 4.0, 0.0, 0.0])
	_cues.append([num.call("land_s") - 1.45, "world.boiler_fall", down + Vector3.UP * 3.0, 0.0, 0.0])
	_cues.append([num.call("land_s"), "world.boiler_land", down, 0.0, 1.0])
	_cues.append([num.call("lid_s"), "world.boiler_lid", down + Vector3.UP, 0.0, 0.0])


func glint_s() -> float:
	return lerpf(through_s(), thing.num("land_s"), 0.42)


func _sound(ev: String, at: Vector3, db: float) -> void:
	var s: Variant = thing.board.court.sound
	if is_instance_valid(s):
		s.play(ev, at, "Boiler", db)


func _shake(k: float, at: Vector3) -> void:
	var m: DuelMatch = thing.board._match
	var cam := get_viewport().get_camera_3d()
	if k <= 0.0 or not is_instance_valid(m) or cam == null or thing.board.court.prefers_reduced_motion():
		return
	var feel: Variant = m._feel()
	if feel != null:
		feel.add_trauma(k * clampf(1.4 - cam.global_position.distance_to(at) / 14.0, 0.0, 1.0))


func _pressure(age: float) -> float:
	if thing.state == thing.READY:
		return 0.14 + 0.012 * sin(_idle * 2.3)
	if thing.state == thing.LOOSE:
		return 0.42 + 0.03 * sin(_idle * 17.0)
	var launch: float = thing.num("launch_s")
	if thing.cold():
		return lerpf(0.75, 0.0, smoothstep(launch - 0.5, launch + 0.5, age)) if age > launch - 0.5 else minf(0.14 + 0.35 * minf(age * 9.0, 1.0) + 0.12 * age, 0.75)
	if age < launch:
		# Jumps at the blow, then climbs by jerks into the red and shakes against the pin.
		var k := clampf((age - 0.5) / (launch - 0.95), 0.0, 1.0)
		var jerk := (floorf(k * 7.0) + smoothstep(0.0, 0.35, fposmod(k * 7.0, 1.0))) / 7.0
		return 0.14 + 0.26 * minf(age * 10.0, 1.0) * (1.0 + 0.5 * exp(-4.0 * age) * sin(24.0 * age)) + 0.62 * jerk + 0.025 * k * sin(age * 90.0)
	var after: float = age - thing.num("land_s")
	return 1.06 if after < 0.0 else 1.06 * exp(-1.6 * after) * cos(7.0 * after)


func draw(age: float) -> void:
	var was := _age
	_age = age
	if not _to_press.is_empty():
		_press_on(1100 if age < 0.4 else 1 << 20)
	var state: int = thing.state
	var on: bool = state in [thing.ACTIVE, thing.SPENT]
	if on and is_finite(was) and was < 1.0e5:
		for c: Array in _cues:
			if was < float(c[0]) and age >= float(c[0]) and age - float(c[0]) < 0.35 or (c[0] == 0.0 and was < 0.0 and age >= 0.0):
				_sound(c[1], c[2], c[3])
				_shake(c[4], c[2])
	var cold: bool = on and thing.cold()
	if cold != _doused:
		_douse(cold, on)
	var launch: float = thing.num("launch_s")
	var land: float = thing.num("land_s")
	var at: Transform3D = thing.pot(age)
	# It ducks before it goes and is long as it goes; it is flat for a moment where it comes down.
	var tall := 1.0
	if on:
		tall -= 0.09 * smoothstep(launch - 0.24, launch - 0.04, age) * (1.0 - smoothstep(launch, launch + 0.06, age))
		tall += 0.16 * smoothstep(launch, launch + 0.1, age) * (1.0 - smoothstep(launch + 0.3, launch + 0.7, age)) * (0.4 if cold else 1.0)
		if not cold and age > land:
			tall -= 0.20 * exp(-9.0 * (age - land)) * cos(26.0 * (age - land))
	pot.transform = at * Transform3D(Basis.from_scale(Vector3(1.0 / sqrt(tall), tall, 1.0 / sqrt(tall))), Vector3.ZERO)
	var apart: bool = thing.apart()
	pot.visible = not apart
	var needle := deg_to_rad(210.0 - 240.0 * _pressure(age))
	for i in 3:
		_needles[i].rotation.z = needle
		var hung := smoothstep(0.0, 0.25, age - land) if on and not cold else 0.0
		_dials[i][0].transform = (_dials[i][1] as Transform3D) * Transform3D(Basis(Vector3.BACK, hung * [0.9, -0.35, 0.5][i]), Vector3(0, -0.10, 0.05) * hung * (1.0 if i == 0 else 0.0))
	var gone := on and not cold and age >= launch
	_coals.visible = not gone
	_scorch.visible = gone
	var open: bool = on and not cold and age >= through_s()
	_plug.visible = not open
	_sky.visible = open
	_ray.visible = open
	_spot.visible = open
	if open:
		var k := smoothstep(0.0, 0.5, age - through_s())
		(_ray.material_override as ShaderMaterial).set_shader_parameter("power", k)
		_spot.light_energy = MOON * k
		# (The moon stands so that it falls where the boiler will: what comes down comes down in its own light.)
		var from: Vector3 = thing.hole()
		var foot: Vector3 = thing.landing()
		var y := (from - foot).normalized()
		var x := y.cross(Vector3.BACK).normalized()
		_ray.transform = Transform3D(Basis(x, y, x.cross(y)), (from + foot) * 0.5)
		_spot.basis = Basis(x, y, x.cross(y)) * Basis(Vector3.RIGHT, -PI * 0.5)
	_glint.visible = open and absf(age - glint_s()) < 0.3
	if _glint.visible:
		var cam := get_viewport().get_camera_3d()
		if cam != null:
			_glint.look_at(cam.global_position, Vector3.UP if absf(_glint.global_position.direction_to(cam.global_position).y) < 0.99 else Vector3.RIGHT)
		var k := 1.0 - absf(age - glint_s()) / 0.3
		_glint.scale = Vector3.ONE * (0.2 + 0.8 * k)
		_glint.rotate_object_local(Vector3.BACK, (age - glint_s()) * 2.0)
		(_glint.material_override as ShaderMaterial).set_shader_parameter("power", minf(1.0, k * 2.0))
	var coming: bool = on and not cold and age < land and age > land - SHADE_S
	_shade.visible = coming
	if coming:
		# A black spot with a clear edge, small as a plate; it runs outward, faster and faster.
		var k := 1.0 - (land - age) / SHADE_S
		_shade.position = thing.landing() + Vector3.UP * 0.02
		_shade.scale = Vector3.ONE * lerpf(0.10, 1.3, pow(k, 1.7))
		(_shade.material_override as ShaderMaterial).set_shader_parameter("power", 0.93 * minf(1.0, k * 8.0))
	_draw_ground(age - land if on and not cold else -1.0)
	_draw_lid(age, on, cold)
	if _bit_mesh != null:
		for i in _bits.size():
			var b: Dictionary = _bits[i]
			var t: float = age - float(b.t)
			if b.get("still", false) or (t < 0.0 and not b.get("pot", false)):
				continue                       # (it lies already, or is still to come: nothing to do)
			_bit_mesh.set_instance_transform(i, _bit(b, t))
			b.still = t > 9.0 or (t > 3.2 and float(b.t) > 0.0 and not b.get("cool", false) and _lies(b, t))
			if b.get("cool", false) and t > 0.6:
				_bit_mesh.set_instance_custom_data(i, Color(maxf(0.0, float(b.glow) * (1.0 - (t - 0.6) / 2.5)), 0, 0, 0))
	_draw_steam(age, on, cold)


## Water on it: the coals go black, and what was to come does not.
func _douse(cold: bool, on: bool) -> void:
	_doused = cold
	if on:
		_lay_bits()
		_lay_cues()
	var coals := (_coals.get_child(0) as MultiMeshInstance3D).multimesh
	for i in coals.instance_count:
		if i % 5 < 2:
			coals.set_instance_color(i, (Color("3a2622") if cold else Color("ff7a2e")).srgb_to_linear())
			coals.set_instance_custom_data(i, Color(0.0 if cold else 2.6, 0, 0, 0))


func _draw_ground(s: float) -> void:
	_ground.visible = s >= 0.0
	if s < 0.0:
		return
	_ground.position = thing.landing()
	if s > 1.0 and _ground.has_meta(&"done"):
		return
	if s > 1.0:
		_ground.set_meta(&"done", true)
	else:
		_ground.remove_meta(&"done")
	var reach := 0.8 + s * 22.0
	for i in _cracks.size():
		var c: Array = _cracks[i]
		var a: Vector3 = c[0]
		var b: Vector3 = c[1]
		var way := (b - a).normalized()
		_crack_mesh.set_instance_transform(i, _at((a + b) * 0.5 + Vector3.UP * 0.008, Vector3(c[2], 0.012, a.distance_to(b) + 0.05) if a.length() < reach else Vector3.ZERO, Basis(Vector3.UP.cross(way), Vector3.UP, way)))
	var up := 1.0 - pow(1.0 - clampf(s / 0.14, 0.0, 1.0), 2.0)
	for i in _slabs.size():
		var q: Dictionary = _slabs[i]
		var turn := Basis(Vector3.UP, q.a + q.yaw)
		_slab_mesh.set_instance_transform(i, _at(turn * Vector3(0, 0, q.r) + Vector3.UP * lerpf(-0.12, 0.045, up), q.size, turn * Basis(Vector3.RIGHT, -float(q.lean) * up)))


# -------------------------------------------------------------------------------------------------------------- the lid

func _draw_lid(age: float, on: bool, cold: bool) -> void:
	if not on or cold or age < through_s():
		var rattle := Vector3.ZERO
		if on:
			var k := clampf((age - 0.8) / 1.8, 0.0, 1.0)
			rattle = Vector3(0.05 * k * sin(age * 61.0), 0.05 * k * absf(sin(age * 47.0)), 0)
		lid.transform = pot.transform * Transform3D(Basis(Vector3.BACK, rattle.x), LID_AT + Vector3.UP * rattle.y)
		lid.visible = pot.visible
		return
	var fall: float = thing.num("lid_s")
	var left := fall - age
	if left <= 0.0:
		return                              # (_process: on a head, or where nobody was)
	var h := 6.4 * left + 2.0 * left * left
	var mid: Vector3 = thing.hole()
	lid.visible = h < mid.y + 0.5 and age > through_s() + 0.5
	var goal := _rest()
	var k := smoothstep(1.55, 0.25, left)
	var p := Vector3(mid.x, 0, mid.z).lerp(goal.origin, k) + Vector3.UP * (goal.origin.y * 0.0 + h)
	p.y = goal.origin.y + h * (1.0 - goal.origin.y / mid.y)
	var rock := 0.55 * minf(1.0, left * 1.6)
	lid.transform = Transform3D(Basis(Vector3.UP, left * 9.0) * Basis(Vector3.RIGHT, rock * sin(left * 6.0)) * goal.basis, p)


## Where it comes to rest, in this view's frame: over somebody's hat, or askew on the boiler it came off.
func _rest() -> Transform3D:
	var w := _wearer()
	if w == null:
		return thing.pot(thing.num("land_s") + 3.0) * Transform3D(Basis(Vector3.BACK, 0.35), LID_AT + Vector3(0.12, 0.03, 0))
	var head: VoxelPart = w.f.by_name.head
	var hatted := is_instance_valid(w.hat) and not w.hat.flown
	var on := head.global_transform.orthonormalized() * Transform3D(Basis(Vector3.RIGHT, -0.12).scaled(Vector3.ONE * 0.92), Vector3(0, head.half_ext.y * (0.92 if hatted else 0.5), 0))
	return global_transform.affine_inverse() * on


func _wearer() -> Wizard:
	var slot: int = thing.wearer()
	if slot < 0 or not is_instance_valid(thing.board._match):
		return null
	var w: Wizard = thing.board._match.wizard(slot)
	return w if is_instance_valid(w) and w.f.by_name.get("head") != null and is_instance_valid(w.f.by_name.head) else null


func _process(dt: float) -> void:
	if thing == null:
		return
	_idle += dt
	var state: int = thing.state
	_fire.visible = _coals.visible and not _doused
	_fire.light_energy = (1.7 + 0.35 * sin(_idle * 9.0) * sin(_idle * 5.3)) * (1.0 + 0.8 * _pressure(_age))
	if state in [thing.READY, thing.LOOSE]:
		draw(0.0)                           # (its needle and its rattle live)
	elif not thing.cold() and thing.board.age_of(thing) >= thing.num("lid_s"):
		_worn(dt)
	if thing.apart() and _broken_t < 0.0:
		_fall_apart()
	_idle_steam()


## Whether this screen looks over the shoulder of whoever wears the lid: it stands between her and the one she aims at.
func _mine() -> bool:
	var w := _wearer()
	if w == null or not _loose_lid.is_empty():
		return false
	var cams: Array = thing.board._match.cams
	return w.slot < cams.size() and is_instance_valid(cams[w.slot]) and get_viewport().get_camera_3d() == cams[w.slot]


func _worn(dt: float) -> void:
	lid.visible = true
	var w := _wearer()
	# (She sees it land on her; then it is a shimmer to her alone, and whom she aims at is seen through it.)
	var clear := smoothstep(0.35, 0.8, thing.board.age_of(thing) - thing.num("lid_s")) if _mine() else 0.0
	_lid_mat.set_shader_parameter("thin", 0.86 * clear)
	if not _loose_lid.is_empty():
		var l := _loose_lid
		l.t += dt
		lid.global_transform = _tumble(l)
		return
	if w != null and (w.f.state != "stand" or not w.f.alive or w.f.by_name.head.severed):
		# He falls: it does not.
		_loose_lid = {"t": 0.0, "at": lid.global_transform, "v": w.f.torso.linear_velocity * 0.5 + Vector3.UP * 1.6}
		return
	lid.transform = _rest()
	if w != null:
		var s: float = thing.board.age_of(thing) - thing.num("lid_s")
		# It sits down over his hat, rocks, and is his.
		lid.transform = lid.transform * Transform3D(Basis(Vector3.BACK, 0.20 * exp(-3.0 * s) * sin(15.0 * s)), Vector3.UP * 0.10 * exp(-10.0 * s))
	elif thing.apart():
		_loose_lid = {"t": 0.0, "at": lid.global_transform, "v": Vector3(0.6, 1.0, 0.3)}


static func _tumble(l: Dictionary) -> Transform3D:
	var from: Transform3D = l.at
	var v: Vector3 = l.v
	var h := maxf(0.0, from.origin.y - 0.03)
	var fall := (v.y + sqrt(v.y * v.y + 19.6 * h)) / 9.8
	var t := minf(float(l.t), fall)
	var p := from.origin + v * t + Vector3.DOWN * 4.9 * t * t
	var after := maxf(0.0, float(l.t) - fall)
	var ring := 0.22 * exp(-2.2 * after) * sin(after * 14.0) if after > 0.0 else 0.0     # (round and round on its brim, as a coin does)
	return Transform3D((Basis(Vector3.UP, from.basis.get_euler().y + after * 2.0 * exp(-after)) * Basis(Vector3.RIGHT, ring) * Basis.IDENTITY).scaled(Vector3.ONE * 0.92), Vector3(p.x, maxf(p.y, 0.03 + absf(ring) * 0.3), p.z))


func _fall_apart() -> void:
	_broken_t = _idle
	pot.visible = false
	var rows := []
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	var at: Transform3D = thing.pot(thing.num("land_s") + 3.0)
	for i in 90:
		var a := TAU * i / 90.0 * 7.0
		var y := 0.45 + 1.6 * i / 90.0
		var g: float = thing_girth(y)
		var p := at * Vector3(sin(a) * g * 0.8, y, cos(a) * g * 0.8)
		var out := Vector3(sin(a), 0, cos(a))
		rows.append({"t": _age, "p": p, "v": out * rng.randf_range(0.6, 2.2) + Vector3.UP * rng.randf_range(0.0, 1.6), "s": Vector3(rng.randf_range(0.2, 0.5), 0.06, rng.randf_range(0.15, 0.4)),
			"c": COPPER.darkened(rng.randf_range(0.0, 0.5)), "w": rng.randf_range(2.0, 6.0), "glow": 0.0, "axis": Vector3(rng.randf_range(-1, 1), 0.3, rng.randf_range(-1, 1)).normalized()})
	var heap := _blocks(rows.map(func(b: Dictionary) -> Array: return [Transform3D.IDENTITY, b.c, 0.0, 0.42]))
	heap.name = "Heap"
	add_child(heap)
	_sound("world.boiler_land", thing.to_global(thing.landing()), -6.0)
	var start := _idle
	while is_instance_valid(heap) and is_inside_tree() and thing.apart():
		var t := _idle - start
		for i in rows.size():
			heap.multimesh.set_instance_transform(i, _bit(rows[i], t))
		if t > 4.0:
			break
		await get_tree().process_frame
	while is_instance_valid(heap) and is_inside_tree() and thing.apart():
		await get_tree().process_frame
	if is_instance_valid(heap):
		heap.queue_free()


# ------------------------------------------------------------------------------------------------------------ the steam

func _puff(p: Vector3, size: float, alpha: float, seed_: float, dust := 0.0, fire := 0.0) -> void:
	if _n >= PUFFS or alpha <= 0.004 or size <= 0.004:
		return
	_steam.set_instance_transform(_n, Transform3D(Basis.from_scale(Vector3.ONE * size), p))
	_steam.set_instance_custom_data(_n, Color(seed_, minf(alpha, 1.0), dust, fire))
	_n += 1


static func _r(i: int, k: int) -> float:
	return fposmod(sin(float(i) * 12.9898 + float(k) * 78.233) * 43758.5453, 1.0)


func _draw_steam(age: float, on: bool, cold: bool) -> void:
	_n = 0
	if on:
		var launch: float = thing.num("launch_s")
		var land: float = thing.num("land_s")
		if age < 0.6:
			for i in 12:                     # (what the blow shook out of the seams)
				var a := TAU * i / 12.0
				var out := Vector3(sin(a), 0.2, cos(a))
				_puff(out * (0.9 + age * 1.5) + Vector3.UP * 1.25, 0.18 + age * 0.7, 0.55 * (1.0 - age / 0.6), _r(i, 1))
		if age < launch + 0.5:
			_jets(age, launch)
		if not cold and age > launch:
			_column(age - launch)
		elif cold and age > launch:
			_belch(age - launch)
		if not cold and age > land:
			_landing(age - land)
	_steam.visible_instance_count = _n


## A thin jet out of each hole a rivet left, longer as the needle climbs.
func _jets(age: float, launch: float) -> void:
	for i in RIVET_S.size():
		var from: float = RIVET_S[i]
		if age < from or i >= _bits.size():
			continue
		var way: Vector3 = _bits[i].way
		var root := pot.transform * (way * thing_girth(_bits[i].y) + Vector3.UP * float(_bits[i].y))
		var aim := (way + Vector3.UP * (0.12 + 0.3 * _r(i, 3))).normalized()
		var life := 0.42
		var n := 22
		var far := 1.0 + 0.7 * clampf((age - from) / 1.2, 0.0, 1.0)
		for k in n:
			var ph := fposmod((age - from) / life + float(k) / n, 1.0)
			var born := age - ph * life
			if born < from or born > launch + 0.05:
				continue
			_puff(root + aim * far * (1.0 - pow(1.0 - ph, 1.7)) + Vector3(_r(k, i) - 0.5, _r(k, i + 9) - 0.5, _r(k, i + 5) - 0.5) * 0.22 * ph + Vector3.UP * 0.16 * ph * ph,
				0.07 + 0.42 * ph, 0.85 * pow(1.0 - ph, 1.3), _r(k + i * 31, 2))


## What it stands on as it goes: out of its foot straight down, off the floor and away along it, slow to go.
func _column(s: float) -> void:
	var burn: float = thing.num("roof_s") + 0.12
	if s > burn + COLUMN_S:
		return
	if _puffs.is_empty():
		_lay_column(burn)
	# (Only those that are born and not gone yet: they come one after the other.)
	var first := floori(COLUMN * pow(clampf((s - COLUMN_S) / burn, 0.0, 1.0), 1.25))
	for i in range(first, COLUMN):
		var q: PackedFloat32Array = _puffs[i]
		var t := s - q[0]
		if t < 0.0:
			break
		var fade := 1.0 - smoothstep(0.2 + 0.4 * q[9], 0.75 + 0.6 * q[9], t)       # (gone before it comes back: an empty hall)
		if fade <= 0.0:
			continue
		var slow := 1.0 - exp(-2.6 * t)
		var wide := q[6] * slow + q[7]
		var size := q[8] * (0.55 + slow)
		var low := size * 0.30
		var y := q[2] - q[5] * slow
		if y < low:
			var on := low - y
			wide += minf(on, 5.0) * (0.42 + 0.30 * q[10])
			y = low + 0.35 * q[11] * slow * minf(on, 2.0)
		_puff(Vector3(q[1] + q[3] * wide, y + 0.30 * t * t * q[12], q[13] + q[4] * wide), size, 0.84 * fade, q[14], 0.0, clampf(1.0 - t / 0.10, 0.0, 1.0) * 0.9)


## What each of them will do, once: when it is born, where, which way it goes off, how far, how large.
func _lay_column(burn: float) -> void:
	for i in COLUMN:
		var born := burn * pow(float(i) / COLUMN, 0.8)
		var from: Vector3 = (thing.pot(thing.num("launch_s") + born) as Transform3D).origin + Vector3.UP * 0.25
		var a := TAU * _r(i, 1)
		_puffs.append(PackedFloat32Array([born, from.x, from.y, cos(a), sin(a), (9.0 + 5.0 * _r(i, 2)) / 2.6, 0.18 + 0.5 * _r(i, 3), 0.16 * _r(i, 7),
			0.44 + 0.70 * _r(i, 4), _r(i, 9), _r(i, 5), _r(i, 6), _r(i, 8), from.z, _r(i, 10)]))


## Cooled: one fat belch from under it.
func _belch(s: float) -> void:
	for i in 60:
		var t := s - 0.35 * _r(i, 1)
		if t < 0.0 or t > 1.6:
			continue
		var a := TAU * _r(i, 2)
		_puff(Vector3(cos(a), 0, sin(a)) * (0.3 + 1.5 * _r(i, 3) * (1.0 - exp(-3.0 * t))) + Vector3.UP * (0.15 + 0.5 * t * _r(i, 4)), 0.3 + 0.5 * t, 0.7 * (1.0 - t / 1.6), _r(i, 5))


## Dust in a ring, more straight up, and its last breath out of the open top.
func _landing(s: float) -> void:
	for i in 130:
		var life := 1.1 + 1.2 * _r(i, 1)
		if s > life:
			continue
		var a := TAU * _r(i, 2)
		var ring := i % 3 > 0
		var go := 1.0 - exp(-4.5 * s)
		var r := 0.8 + (0.6 + 2.3 * _r(i, 3)) * go if ring else 0.9 + 0.5 * _r(i, 3) * go
		var up := (0.10 + 0.35 * _r(i, 4)) * go if ring else (0.5 + 2.0 * _r(i, 4)) * go
		_puff(thing.landing() + Vector3(cos(a) * r, up + 0.12 * s, sin(a) * r), (0.34 + 0.6 * _r(i, 5)) * (0.6 + 0.9 * go), 0.50 * pow(1.0 - s / life, 1.4), _r(i, 6), 0.85)


func _idle_steam() -> void:
	var state: int = thing.state
	var from := Vector3.INF
	var n := 9
	var k := 0.16
	if state in [thing.READY, thing.LOOSE]:
		from = lid.transform * Vector3(0, 0.8, 0)
		k = 0.16 if state == thing.READY else 0.34
	elif thing.state == thing.SPENT or _age > thing.num("land_s"):
		if thing.cold():
			from = lid.transform * Vector3(0, 0.8, 0)
		elif not thing.apart():
			from = pot.transform * Vector3(0, 2.1, 0)
			k = 0.24
			n = 14
	var used := 0
	if from.is_finite():
		used = _wisp(0, n, from, k)
	if not thing.cold() and thing.wearer() >= 0 and _loose_lid.is_empty() and state in [thing.ACTIVE, thing.SPENT] and not _mine():
		var s: float = thing.board.age_of(thing) - thing.num("lid_s")
		if s > 0.0 and s < 6.0:
			used = _wisp(used, 9, lid.transform * Vector3(0, 0.76, 0), 0.13 * (1.0 - s / 6.0) + 0.05)
	_wisps.visible_instance_count = used


func _wisp(first: int, n: int, from: Vector3, k: float) -> int:
	for i in n:
		var ph := fposmod(_idle * 0.55 + float(i) / n, 1.0)
		var turn := floorf(_idle * 0.55 + float(i) / n)
		var r := _r(i, int(turn) % 17)
		_wisps.set_instance_transform(first + i, Transform3D(Basis.from_scale(Vector3.ONE * (0.12 + k * 2.2 * ph)), from + Vector3((r - 0.5) * 0.35 * ph + 0.10 * ph, ph * (0.7 + k), (_r(i, 3) - 0.5) * 0.35 * ph)))
		_wisps.set_instance_custom_data(first + i, Color(r, 0.55 * minf(ph * 8.0, 1.0) * pow(1.0 - ph, 1.4), 0, 0))
	return first + n
