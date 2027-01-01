extends Node3D
## How the old cactus looks (cactus.gd has the rules): the ribbed stem and its two arms in voxels, filled with wet flesh to the
## core, bent in one curve by its shader; some eight hundred needles; the cracked clay tub, its earth, its prize ribbon and its two
## pups; the rounds it breaks into, juice, soil; the needles in people and the flower on a head. Everything is a function of the
## thing's age and row, so a guest who comes in the middle sees the same; only the flower on a head and the needles in a robe go
## on by themselves. Drawn only: nobody meets any of it.
const Cells := preload("res://scripts/ordan/maps/thing_cells.gd")
const FLESH := preload("res://scripts/ordan/maps/things/cactus_flesh.gdshader")
const Rules := preload("res://scripts/ordan/maps/things/cactus.gd")
const GREEN := Color("4f9a48")
const GREEN_D := Color("2b6a3a")
const GREEN_L := Color("8cc763")
const CORK := Color("8a7448")
const UNDER := Color("8fbb5c")          # fresh, from under the rind to the core: wet green, never white
const PULP := Color("a9c76c")
const RING := Color("7ea448")
const CORE := Color("88a850")
const SPINE := Color("efdfae")
const WOOL := Color("d9c48c")
const CLAY := Color("b5613d")
const CLAY_L := Color("cb7d54")
const SOIL := Color("45301f")
const RED := Color("d8202c")
const RED_L := Color("ff4a44")
const GOLD := Color("ffc648")
const V := 0.05
const SHADE := """shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled;
uniform float deep = 0.0;
void fragment() {
	vec2 p = abs(UV * 2.0 - 1.0);
	float d = length(max(p - vec2(0.45, 0.5), 0.0) / vec2(0.5, 0.55));
	ALBEDO = vec3(0.035, 0.03, 0.045);
	ALPHA = deep * (1.0 - smoothstep(0.15, 1.0, d));
}"""
const STUMP := 0                         # the pieces: the stump, the five rounds, the two arms
const ARM := 6
static var _stock := {}                  # the voxels of each piece, made once
static var _box: BoxMesh

var thing: Node3D
var parts: Array = []                    # {node, mat, skin, flesh, needles, roots}
var tub: Node3D
var shard: Node3D
var flower: Node3D
var _tub_mat: ShaderMaterial
var _plain: ShaderMaterial
var _bloom: ShaderMaterial
var _bits: Array = []
var _bit_mesh: MultiMesh
var _wet: Array = []                     # what lies on the floor: [when, transform, colour]
var _wet_mesh: MultiMesh
var _cues: Array = []
var _age := 0.0
var _bare := false
var _ashes := -1.0
var _worn := {}                          # seat -> {id, nodes}
var _fallen := {}                        # the flower has dropped off a head: {t, at}
var _light: OmniLight3D
var _shade: MeshInstance3D               # its own shadow on the floor: darker and sharper the lower it hangs


func setup(t: Node3D) -> void:
	thing = t
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	if _box == null:
		_box = BoxMesh.new()
	if _stock.is_empty():
		_grow()
	_plain = _mat()
	for i in 8:
		var node := _node(self)
		var mat := _mat()
		var skin := Cells.new()
		var flesh := Cells.new()
		for c: MultiMeshInstance3D in [skin, flesh]:
			c.material_override = mat
			c.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
			c.custom_aabb = AABB(Vector3(-4, -1, -4), Vector3(8, 6, 8))
			node.add_child(c)
		skin.set_cells(_stock.skin[i])
		flesh.set_cells(_stock.flesh[i])
		flesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		flesh.visible = false
		var needles := _blocks(_stock.needles[i], mat)
		needles.custom_aabb = skin.custom_aabb
		node.add_child(needles)
		parts.append({"node": node, "mat": mat, "skin": skin, "flesh": flesh, "needles": needles, "rows": _stock.needles[i]})
	_make_tub()
	flower = _node(self)
	_bloom = _mat()
	flower.add_child(_blocks(bloom_rows(), _bloom))
	_light = OmniLight3D.new()
	_light.light_color = Color("ff9440")
	_light.omni_range = 4.5
	_light.visible = false
	add_child(_light)
	_shade = MeshInstance3D.new()
	_shade.mesh = PlaneMesh.new()
	var dark := ShaderMaterial.new()
	dark.shader = Shader.new()
	dark.shader.code = SHADE
	_shade.material_override = dark
	_shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shade.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_shade.visible = false
	add_child(_shade)
	draw(0.0)


static func _node(to: Node3D) -> Node3D:
	var n := Node3D.new()
	n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	to.add_child(n)
	return n


static func _mat() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = FLESH
	return m


## Boxes: [transform, colour (alpha: wet), its own light].
static func _blocks(rows: Array, mat: Material) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = _box
	mm.instance_count = rows.size()
	for i in rows.size():
		mm.set_instance_transform(i, rows[i][0])
		mm.set_instance_color(i, _lin(rows[i][1]))
		mm.set_instance_custom_data(i, Color(rows[i][2] if rows[i].size() > 2 else 0.0, 0, 0, 0))
	var v := MultiMeshInstance3D.new()
	v.multimesh = mm
	v.material_override = mat
	v.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	return v


static func _lin(c: Color) -> Color:
	var out := c.srgb_to_linear()
	out.a = c.a
	return out


static func _wetted(c: Color, wet: float) -> Color:
	return Color(c, wet)


static func _bar(a: Vector3, b: Vector3, w: float) -> Transform3D:
	var y := (b - a).normalized()
	var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	return Transform3D(Basis(x, y, x.cross(y)) * Basis.from_scale(Vector3(w, a.distance_to(b), w)), (a + b) * 0.5)


static func _r(i: int, k: int) -> float:
	return float(hash(Vector2i(i * 7919 + 13, k * 104729 + 7)) % 10007) / 10007.0


# -------------------------------------------------------------------------------------------------- how it grew

static func girth(y: float) -> float:
	# (An old one: it was thirsty in some summers and has a waist for each.)
	var waist := 0.055 * exp(-pow((fposmod(y - 0.30, 0.74) - 0.37) / 0.05, 2.0))
	return 0.40 * sqrt(clampf((Rules.H - y) / 0.42, 0.0, 1.0)) * (0.91 + 0.09 * sin(clampf((y - 0.5) / 2.4, 0.0, 1.0) * PI) - waist)


static func _grow() -> void:
	var skin := []
	var flesh := []
	var needles := []
	for i in 8:
		skin.append([])
		flesh.append([])
		needles.append([])
	var noise := FastNoiseLite.new()
	noise.seed = 6
	noise.frequency = 1.7
	var turn: Basis = Rules.turned()
	var back := turn.inverse()
	var n := 10
	for iy in range(int(0.44 / V), int(Rules.H / V) + 1):
		var y := (iy + 0.5) * V
		for ix in range(-n, n):
			for iz in range(-n, n):
				var p := Vector3((ix + 0.5) * V, y, (iz + 0.5) * V)
				var q := Vector2(p.x, p.z).length()
				var ribs := absf(sin(atan2(p.z, p.x) * 6.0))
				var rim := girth(y) * (0.86 + 0.14 * ribs)
				if q >= rim:
					continue
				var deep := minf(rim - q, (Rules.H - y) * 0.7 if y > Rules.H - 0.3 else 9.0)
				var piece := 0
				var jag := 0.07 * noise.get_noise_2d(p.x * 9.0, p.z * 9.0) + 0.05 * (float(hash(Vector2i(ix, iz)) % 100) / 100.0 - 0.5)
				for i in Rules.ROUNDS.size():
					if y + jag > Rules.ROUNDS[i][0]:
						piece = i + 1
				# (Where an arm grew out of it there is no rind: seen when that is gone.)
				var l := back * p
				var bare := false
				for arm: Array in Rules.ARMS:
					bare = bare or (signf(arm[0]) == signf(l.x) and absf(l.x) > 0.1 and Vector2(l.y - arm[1] - 0.02, l.z).length() < 0.145)
				var tint := _meat(q, atan2(p.z, p.x), ix * 31 + iy * 7 + iz)
				var wet := 0.9
				if deep < V and not bare:
					tint = GREEN
					if ribs < 0.42:
						tint = GREEN_D
					elif ribs > 0.90:
						tint = GREEN_L
					wet = 0.55
					tint = tint.lightened(0.10 * clampf((y - 2.6) / 0.9, 0.0, 1.0)).darkened(0.09 * float(hash(Vector3i(ix, iy, iz)) % 100) / 100.0)
					var old := noise.get_noise_3d(p.x * 2.4, p.y * 2.0, p.z * 2.4)
					if old > 0.10 + 0.55 * clampf((y - 0.6) / 1.1, 0.0, 1.0):
						tint = tint.lerp(CORK, 0.8).darkened(0.16 * float(hash(Vector3i(iz, iy, ix)) % 100) / 100.0)
						wet = 0.05
				elif deep < 2.0 * V:
					tint = UNDER.darkened(0.08 * float(hash(Vector3i(ix, iy, iz)) % 100) / 100.0)
				(skin if deep < 2.0 * V else flesh)[piece].append([p, Vector3.ONE * V * 1.02, _lin(_wetted(tint, wet))])
	for a in 2:
		_grow_arm(a, turn, skin, flesh)
	# The needles: a tuft of them out of each cushion of wool, all along the ribs.
	var rng := RandomNumberGenerator.new()
	rng.seed = 6
	var tufts := []                                    # [root, way out, piece]
	var y := 0.70
	var row := 0
	while y < Rules.H - 0.06:
		var piece := 0
		for i in Rules.ROUNDS.size():
			if y > Rules.ROUNDS[i][0] + 0.02:
				piece = i + 1
		for i in 12:
			var a := (i + 0.5) / 12.0 * TAU
			var out := Vector3(cos(a), 0, sin(a))
			tufts.append([out * (girth(y) - 0.005) + Vector3.UP * y, out + Vector3.UP * (0.25 + 1.2 * clampf((y - Rules.H + 0.3) / 0.3, 0.0, 1.0)), piece])
		y += 0.15 if y < Rules.H - 0.35 else 0.09
		row += 1
	for a in 2:
		var arm: Array = Rules.ARMS[a]
		y = arm[1] - 0.02
		while y < arm[2] - 0.02:
			for i in 8:
				var turn_ := (i + 0.5) / 8.0 * TAU
				var out := Vector3(cos(turn_), 0, sin(turn_))
				if y < arm[1] + 0.1 and out.x * signf(arm[0]) < -0.2:
					continue
				tufts.append([turn * (Vector3(arm[0], y, 0) + out * _arm_girth(y, arm)), turn * (out + Vector3.UP * (0.2 + 1.2 * clampf((y - arm[2] + 0.2) / 0.2, 0.0, 1.0))), ARM + a])
			y += 0.14
	for t: Array in tufts:
		var root: Vector3 = t[0]
		skin[t[2]].append([root, Vector3.ONE * 0.036, _lin(_wetted(WOOL, 0.0))])
		for k in 3:
			var d := ((t[1] as Vector3).normalized() + Vector3(rng.randfn(), rng.randfn(), rng.randfn()) * 0.33).normalized()
			needles[t[2]].append([_bar(root, root + d * rng.randf_range(0.10, 0.18), 0.0125), _wetted(SPINE.darkened(rng.randf_range(0.0, 0.18)), 0.2), 0.0])
	_stock = {"skin": skin, "flesh": flesh, "needles": needles}


static func _arm_girth(y: float, arm: Array) -> float:
	return 0.19 * sqrt(clampf((arm[2] - y) / 0.2, 0.0, 1.0))


static func _grow_arm(a: int, turn: Basis, skin: Array, flesh: Array) -> void:
	var arm: Array = Rules.ARMS[a]
	var side := signf(arm[0])
	var elbow: float = arm[1] + 0.02
	for ix in range(5, 21):
		for iy in range(int((arm[1] - 0.25) / V), int(arm[2] / V) + 1):
			for iz in range(-5, 5):
				var p := Vector3((ix + 0.5) * V * side, (iy + 0.5) * V, (iz + 0.5) * V)
				var deep := -1.0
				var ribs := 1.0
				# Out of the stem, round the bend, and up.
				var flat := Vector2(p.y - elbow, p.z)
				var wide := 0.15 * (0.92 + 0.08 * absf(sin(atan2(flat.y, flat.x) * 4.0)))
				if absf(p.x) < absf(arm[0]):
					deep = wide - flat.length()
					ribs = absf(sin(atan2(flat.y, flat.x) * 4.0))
				var ball := 0.185 - (p - Vector3(arm[0], elbow, 0)).length()
				if ball > deep:
					deep = ball
					ribs = 0.6
				if p.y > elbow:
					var d := Vector2(p.x - arm[0], p.z)
					var rb := absf(sin(atan2(d.y, d.x) * 4.0))
					var up := _arm_girth(p.y, arm) * (0.88 + 0.12 * rb) - d.length()
					if up > deep:
						deep = up
						ribs = rb
				if deep < 0.0:
					continue
				var w := turn * p
				if Vector2(w.x, w.z).length() < girth(p.y) * (0.86 + 0.14 * absf(sin(atan2(w.z, w.x) * 6.0))):
					continue                            # (the stem is there)
				var tint := _meat(deep, 0.0, ix * 31 + iy * 7 + iz)
				var wet := 0.9
				if deep < V and not (absf(p.x) < 0.40 and deep > 0.02):
					tint = (GREEN_D if ribs < 0.4 else (GREEN_L if ribs > 0.92 else GREEN)).darkened(0.09 * float(hash(Vector3i(ix, iy, iz)) % 100) / 100.0)
					wet = 0.55
				(skin if deep < 2.0 * V else flesh)[ARM + a].append([w, Vector3.ONE * V * 1.02, _lin(_wetted(tint, wet))])


## The inside: pulp, a ring of vessels, a darker heart; drops of juice stand in it.
static func _meat(q: float, a: float, i: int) -> Color:
	var c := PULP
	if absf(q - 0.20) < 0.03:
		c = RING if sin(a * 9.0) > -0.2 else UNDER
	elif q < 0.10:
		c = CORE
	return c.darkened(0.13 * float(hash(i) % 100) / 100.0)


func _make_tub() -> void:
	tub = _node(self)
	shard = _node(self)
	_tub_mat = _mat()
	_tub_mat.set_shader_parameter("rim", 0.09)
	if not _stock.has("tub"):
		_stock.tub = [[], []]
		var noise := FastNoiseLite.new()
		noise.seed = 2
		noise.frequency = 1.3
		for ix in range(-14, 14):
			for iz in range(-14, 14):
				for iy in range(0, 13):
					var p := Vector3((ix + 0.5) * V, (iy + 0.5) * V, (iz + 0.5) * V)
					var q := Vector2(p.x, p.z).length()
					var a := atan2(p.z, p.x)
					var wall := 0.43 + 0.12 * p.y / 0.6
					var lip := p.y > 0.45
					var rim := 0.62 if lip else wall
					if p.y < 0.05:
						rim = 0.60                                     # its saucer
					if q >= rim:
						continue
					var tint := CLAY
					var wet := 0.12
					var crack := absf(angle_difference(a, 1.9 + 0.16 * sin(p.y * 19.0))) < 0.055 and p.y > 0.08
					if q < wall - 0.08 and p.y > 0.05:
						if p.y > 0.55:
							continue
						tint = SOIL.darkened(0.25 * float(hash(Vector3i(ix, iy, iz)) % 100) / 100.0)
						if hash(Vector3i(iz, ix, iy)) % 17 == 0:
							tint = Color("8b8478")                     # a pebble
						wet = 0.0
					else:
						tint = (CLAY_L if lip else CLAY).lightened(0.10 * noise.get_noise_3d(p.x * 5.0, p.y * 5.0, p.z * 5.0)).darkened(0.07 * float(hash(Vector3i(ix, iy, iz)) % 100) / 100.0)
						if noise.get_noise_3d(p.x * 3.0 + 9.0, p.y * 2.0, p.z * 3.0) > 0.38:
							tint = tint.lerp(Color("d9c3a6"), 0.45)            # lime the water left
						elif p.y < 0.22 and noise.get_noise_3d(p.x * 4.0, p.y * 3.0 + 7.0, p.z * 4.0) > 0.22:
							tint = tint.lerp(Color("5f7a3c"), 0.7)             # moss
						if p.y > 0.24 and p.y < 0.36 and not lip and p.y > 0.05:
							tint = CLAY.darkened(0.25) if (ix + iz) % 4 != 0 else CLAY_L   # a pressed band round it
						if crack:
							if q > rim - 0.06:
								continue
							tint = Color("3a2016")
					_stock.tub[1 if absf(angle_difference(a, 2.45)) < 0.42 and p.y > 0.16 and q > wall - 0.10 else 0].append([p, Vector3.ONE * V * 1.02, _lin(_wetted(tint, wet))])
	for k in 2:
		var c := Cells.new()
		c.material_override = _tub_mat
		c.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		c.set_cells(_stock.tub[k])
		[tub, shard][k].add_child(c)
	# Its first prize, every summer: a blue ribbon round the tub, a rosette. And its two pups, each with a flower of its own.
	var rows := []
	for i in 44:
		var a := TAU * i / 44.0
		rows.append([Transform3D(Basis(Vector3.UP, -a) * Basis.from_scale(Vector3(0.022, 0.055, 0.078)), Vector3(cos(a), 0, sin(a)) * 0.632 + Vector3.UP * 0.53), _wetted(Color("2f5fb0").darkened(0.12 * (i % 2)), 0.5)])
	var front := Transform3D(Basis(Vector3.UP, 0.52), Vector3.ZERO)
	for i in 12:
		var a := TAU * i / 12.0
		rows.append([front * Transform3D(Basis(Vector3.BACK, a) * Basis.from_scale(Vector3(0.055, 0.05, 0.03)), Vector3(cos(a) * 0.085, 0.50 + sin(a) * 0.085, 0.665)), _wetted(Color("3f78d0") if i % 2 == 0 else Color("2f5fb0"), 0.5)])
	rows.append([front * Transform3D(Basis.from_scale(Vector3(0.11, 0.11, 0.045)), Vector3(0, 0.50, 0.668)), _wetted(GOLD.darkened(0.1), 0.6), 0.05])
	for s: float in [-1.0, 1.0]:
		rows.append([front * Transform3D(Basis(Vector3.BACK, s * 0.22) * Basis.from_scale(Vector3(0.055, 0.19, 0.02)), Vector3(s * 0.045, 0.34, 0.632)), _wetted(Color("3f78d0"), 0.5)])
	tub.add_child(_blocks(rows, _tub_mat))
	var pups := []
	for pup: Array in [[0.46, -0.9, 0.105], [0.455, 3.45, 0.085]]:
		var mid := Vector3(cos(pup[1]) * pup[0], 0.56 + pup[2] * 0.7, sin(pup[1]) * pup[0])
		var r: float = pup[2]
		for ix in range(-4, 5):
			for iy in range(-4, 5):
				for iz in range(-4, 5):
					var p := Vector3(ix, iy, iz) * 0.03
					var rib := absf(sin(atan2(p.z, p.x) * 4.0))
					if p.length() < r * (0.88 + 0.12 * rib):
						pups.append([Transform3D(Basis.from_scale(Vector3.ONE * 0.031), mid + p), _wetted(GREEN_D if rib < 0.45 else GREEN_L, 0.5)])
		for i in 26:
			var d := Vector3(_r(i, 1) - 0.5, _r(i, 2) * 0.9, _r(i, 3) - 0.5).normalized()
			pups.append([_bar(mid + d * r * 0.95, mid + d * (r + 0.06), 0.008), _wetted(SPINE, 0.2)])
		for i in 6:
			pups.append([Transform3D(Basis(Vector3.UP, TAU * i / 6.0) * Basis(Vector3.RIGHT, 0.8) * Basis.from_scale(Vector3(0.04, 0.06, 0.014)), mid + Vector3(sin(TAU * i / 6.0) * 0.03, r + 0.02, cos(TAU * i / 6.0) * 0.03)), _wetted(Color("f08ab0"), 0.4), 0.12])
	tub.add_child(_blocks(pups, _tub_mat))


## The one red flower, its foot at the origin: two rings of petals round a gold heart.
static func bloom_rows(k := 1.15) -> Array:
	var rows := []
	for ring: Array in [[11, 1.02, 0.15, 0.25, 0.09, RED.darkened(0.16)], [11, 0.66, 0.16, 0.25, 0.085, RED], [8, 0.34, 0.14, 0.20, 0.07, RED_L]]:
		for i in int(ring[0]):
			var b := Basis(Vector3.UP, TAU * (i + 0.5 * ring[1]) / float(ring[0])) * Basis(Vector3.RIGHT, ring[1])
			rows.append([Transform3D(b * Basis.from_scale(Vector3(ring[4], ring[3], 0.026) * k), b * Vector3(0, ring[2] * k, 0) + Vector3.UP * 0.03), _wetted(ring[5], 0.45), 0.16])
			rows.append([Transform3D(b * Basis.from_scale(Vector3(ring[4] * 0.55, 0.05, 0.027) * k), b * Vector3(0, (ring[2] + ring[3] * 0.56) * k, 0) + Vector3.UP * 0.03), _wetted(RED_L, 0.45), 0.2])
	for i in 9:
		var d := Vector3(_r(i, 5) - 0.5, 1.6, _r(i, 6) - 0.5).normalized()
		rows.append([_bar(Vector3.UP * 0.04, d * 0.17 * k, 0.014), _wetted(Color("ffe08a"), 0.2), 0.2])
		rows.append([Transform3D(Basis.from_scale(Vector3.ONE * 0.03), d * 0.18 * k), _wetted(GOLD, 0.2), 0.45])
	rows.append([Transform3D(Basis.from_scale(Vector3(0.11, 0.07, 0.11)), Vector3.UP * 0.02), _wetted(GREEN_L, 0.5)])
	return rows


# ------------------------------------------------------------------------------------------------------------ its play

func look(state: int, old: int) -> void:
	if state == thing.READY:
		_cues.clear()
		_bits.clear()
		_wet.clear()
		_fallen = {}
		_ashes = -1.0
		for w: Dictionary in _worn.values():
			_pluck(w)
		_worn.clear()
		_bloom.set_shader_parameter("thin", 0.0)
		for m: String in ["BitView", "WetView"]:
			if has_node(m):
				get_node(m).free()
		_age = 0.0
		draw(0.0)
	elif state == thing.LOOSE:
		draw(0.0)
		_sound("world.cactus_creak", thing.global_position + Vector3.UP * 1.5, -4.0)
	elif old in [thing.READY, thing.LOOSE]:
		_lay_out()
		_lay_cues()
		_age = thing.board.age_of(thing) - 0.02 if state == thing.ACTIVE else 1.0e6


func mend() -> void:
	for p: Dictionary in parts:
		p.skin.mend()
		p.flesh.mend()
		p.flesh.visible = false
		p.mat.set_shader_parameter("singe", 0.0)
		for i in (p.rows as Array).size():
			p.needles.multimesh.set_instance_transform(i, p.rows[i][0])
			p.needles.multimesh.set_instance_custom_data(i, Color(0, 0, 0, 0))
	for c: Node in tub.get_children() + shard.get_children():
		if c is Cells:
			c.mend()
	_bare = false


func _lay_cues() -> void:
	var num: Callable = thing.num
	var at: Vector3 = thing.global_position + Vector3.UP
	if thing.burnt():
		_cues = [[0.02, "world.cactus_burn", at, 0.0, 0.0], [0.95, "world.cactus_creak", at, -2.0, 0.0]]
		return
	var down: Vector3 = at + thing.way() * 1.6
	_cues = [[0.0, "world.cactus_stick", at, 0.0, 0.25], [0.06, "world.cactus_creak", at, 0.0, 0.0], [num.call("still_s"), "world.cactus_spring", at, 0.0, 0.2],
		[num.call("snap_s"), "world.cactus_snap", at + Vector3.UP, 0.0, 0.35], [num.call("land_s"), "world.cactus_land", down, 0.0, 0.7],
		[num.call("plop_s") + 0.6, "world.cactus_plop", at, 0.0, 0.2]]


func _sound(ev: String, at: Vector3, db: float) -> void:
	var s: Variant = thing.board.court.sound
	if is_instance_valid(s):
		s.play(ev, at, "Cactus", db)


func _shake(k: float, at: Vector3) -> void:
	var m: DuelMatch = thing.board._match
	var cam := get_viewport().get_camera_3d()
	if k <= 0.0 or not is_instance_valid(m) or cam == null or thing.board.court.prefers_reduced_motion():
		return
	var feel: Variant = m._feel()
	if feel != null:
		feel.add_trauma(k * clampf(1.4 - cam.global_position.distance_to(at) / 14.0, 0.0, 1.0))


## A bit: when it leaves, where, how fast, how large, its colour (alpha: wet), its own light.
func _bit(t: float, p: Vector3, v: Vector3, size: Vector3, c: Color, glow := 0.0) -> void:
	var i := _bits.size()
	_bits.append({"t": t, "p": p, "v": v, "s": size, "c": c, "g": glow, "w": 2.0 + 9.0 * _r(i, 1), "axis": Vector3(_r(i, 2) - 0.5, _r(i, 3) - 0.5, _r(i, 4) - 0.5).normalized()})


func _spread(i: int, k: float) -> Vector3:
	return Vector3(_r(i, 11) - 0.5, _r(i, 12) - 0.5, _r(i, 13) - 0.5) * 2.0 * k


## Everything that flies and everything that stays on the floor, from the row, at the moment it goes off.
func _lay_out() -> void:
	_bits.clear()
	_wet.clear()
	var num: Callable = thing.num
	var way: Vector3 = thing.way()
	var across := Vector3.UP.cross(way)
	var meat := [PULP, UNDER, PULP.darkened(0.15), GREEN, RING]
	if thing.burnt():
		for i in 46:
			var a := TAU * _r(i, 21)
			var y := 0.7 + 2.7 * _r(i, 22)
			_bit(0.12 + 0.8 * (y - 0.6) / 2.9, Vector3(cos(a) * 0.45, y, sin(a) * 0.45), Vector3(cos(a), 0.9 + _r(i, 23), sin(a)) * 0.8, Vector3.ONE * (0.012 + 0.02 * _r(i, 24)), Color(1.0, 0.55, 0.2, 0.0), 2.5)
	else:
		if thing.pricked(thing.seat):
			for i in 26:                                 # what breaks off as he comes
				_bit(0.0, -way * 0.5 + Vector3.UP * (1.45 + 0.9 * (_r(i, 21) - 0.5)) + across * 0.6 * (_r(i, 22) - 0.5), -way * 1.6 * _r(i, 23) + Vector3.UP * 1.6 * _r(i, 24) + _spread(i, 1.0),
					Vector3(0.0125, 0.13, 0.0125), _wetted(SPINE, 0.2))
		var slam: float = num.call("still_s") + num.call("spring_s") * 0.75
		for i in 44:                                     # earth: a trickle over the lifted lip, then all at once
			var early := i < 16
			var a := TAU * _r(i, 31)
			var p := (way * 0.55 + across * (_r(i, 32) - 0.5) * 0.7 + Vector3.UP * 0.5) if early else Vector3(cos(a) * 0.5, 0.62, sin(a) * 0.5)
			var v := way * 0.5 * _r(i, 33) if early else Vector3(cos(a) * 1.3 * _r(i, 33), 1.2 + 1.9 * _r(i, 34), sin(a) * 1.3 * _r(i, 33)) + way * 0.4
			_bit(0.16 + 0.4 * _r(i, 35) if early else slam, p, v, Vector3.ONE * (0.02 + 0.045 * _r(i, 36)), SOIL.darkened(0.3 * _r(i, 37)) * Color(1, 1, 1, 0.0))
		var snap: float = num.call("snap_s")
		var cut: Vector3 = thing.at(thing.CUT, snap).origin
		for i in 84:
			_bit(snap, cut + _spread(i, 0.26), way * (0.6 + 2.6 * _r(i, 41)) + Vector3.UP * (2.9 * _r(i, 42) - 0.3) + _spread(i + 300, 1.5), Vector3.ONE * (0.022 + 0.06 * pow(_r(i, 43), 2.0)), _wetted(meat[i % 5], 0.9))
		var land: float = num.call("land_s")
		for i in 110:
			var along := 1.0 + 1.7 * _r(i, 51)
			var side := 1.0 if _r(i, 52) > 0.5 else -1.0
			_bit(land, way * along + Vector3.UP * (0.12 + 0.4 * _r(i, 53)) + across * side * 0.25, across * side * (0.5 + 2.6 * _r(i, 54)) + way * (1.6 * _r(i, 55) - 0.3) + Vector3.UP * (0.6 + 2.9 * _r(i, 56)),
				Vector3.ONE * (0.024 + 0.07 * pow(_r(i, 57), 2.0)), _wetted(meat[i % 5], 0.9))
		for i in 30:                                     # needles shaken out of it
			_bit(land, way * (1.0 + 1.8 * _r(i, 61)) + Vector3.UP * 0.4, _spread(i + 77, 1.6) + Vector3.UP * (1.0 + 1.6 * _r(i, 62)), Vector3(0.0125, 0.13, 0.0125), _wetted(SPINE, 0.2))
		for i in 26:
			_bit(num.call("plop_s") + 0.6, -across * (0.95 + 0.3 * (_r(i, 71) - 0.5)) + Vector3.UP * 0.1, _spread(i + 500, 1.3) + Vector3.UP * 1.5 * _r(i, 72), Vector3.ONE * (0.02 + 0.045 * _r(i, 73)), _wetted(meat[i % 5], 0.9))
		# What stays: juice where it burst, in streaks away from there; earth under the tub's broken side.
		for i in 150:
			var late := i >= 124
			var o := way * (1.0 + 1.7 * _r(i, 81)) + across * 0.3 * (_r(i, 82) - 0.5) if not late else -across * 1.0 + way * -0.3
			var a := TAU * _r(i, 83)
			var far := 0.15 + 0.75 * pow(_r(i, 84), 1.7)
			var out := Vector3(cos(a), 0, sin(a))
			_wet.append([(num.call("plop_s") + 0.6 if late else land) + 0.15 * far, Transform3D(Basis(Vector3.UP, -a) * Basis.from_scale(Vector3(0.05 + 0.10 * _r(i, 85) + 0.12 * far * _r(i, 86), 0.008, 0.045 + 0.05 * _r(i, 87))), o + out * far + Vector3.UP * (0.007 + 0.00006 * i)),
				_wetted(Color("5d7c34").lerp(Color("89a54c"), _r(i, 88)), 1.0)])
		for i in 60:
			var a := 2.45 + 0.9 * (_r(i, 91) - 0.5)
			var out := Vector3(cos(a), 0, sin(a))
			_wet.append([snap + 0.1, Transform3D(Basis(Vector3.UP, a * 3.0) * Basis.from_scale(Vector3(0.05, 0.03 * _r(i, 92) + 0.02, 0.05)), out * (0.52 + 0.55 * _r(i, 93)) + Vector3.UP * 0.02), _wetted(SOIL.darkened(0.25 * _r(i, 94)), 0.0)])
	_bit_mesh = _pool("BitView", _bits.size())
	for i in _bits.size():
		_bit_mesh.set_instance_color(i, _lin(_bits[i].c))
		_bit_mesh.set_instance_custom_data(i, Color(_bits[i].g, 0, 0, 0))
	_wet_mesh = _pool("WetView", _wet.size())
	for i in _wet.size():
		_wet_mesh.set_instance_color(i, _lin(_wet[i][2]))


func _pool(name_: String, n: int) -> MultiMesh:
	if has_node(name_):
		get_node(name_).free()
	var rows := []
	for i in n:
		rows.append([Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO), Color.WHITE])
	var v := _blocks(rows, _plain)
	v.name = name_
	v.custom_aabb = AABB(Vector3(-5, -1, -5), Vector3(10, 6, 10))
	v.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if name_ == "WetView" else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(v)
	return v.multimesh


func _bit_at(b: Dictionary, age: float) -> Transform3D:
	var s: float = age - b.t
	if s < 0.0:
		return Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO)
	var size: Vector3 = b.s
	if b.g > 0.0:                                        # (a spark: up, and out)
		return Transform3D(Basis.from_scale(size * clampf(1.0 - s / 0.7, 0.0, 1.0)), b.p + b.v * s)
	var low := minf(size.x, size.y) * 0.5
	var v: Vector3 = b.v
	var fall := (v.y + sqrt(maxf(0.0, v.y * v.y + 19.6 * (b.p.y - low)))) / 9.8
	var t := minf(s, fall)
	var p: Vector3 = b.p + v * t + Vector3.DOWN * 4.9 * t * t
	var after := maxf(0.0, s - fall)
	p += v * Vector3(1, 0, 1) * 0.13 * (1.0 - exp(-5.0 * after))
	p.y += 0.25 * size.x * absf(sin(after * 20.0)) * exp(-7.0 * after)
	var spin := Basis(b.axis, b.w * t)
	if after > 0.0 and size.y > size.x * 2.0:            # (a needle lies down)
		spin = Basis(Vector3.UP, b.w) * Basis(Vector3.RIGHT, PI * 0.5)
	return Transform3D(spin * Basis.from_scale(size), p)


func draw(age: float) -> void:
	var on: bool = thing.state in [thing.ACTIVE, thing.SPENT]
	var burnt: bool = on and thing.burnt()
	var snap: float = thing.num("snap_s")
	var snapped := on and not burnt and age >= snap
	var fresh := on and age >= _age
	while fresh and not _cues.is_empty() and age >= float(_cues[0][0]):
		var c: Array = _cues.pop_front()
		if age - float(c[0]) < 0.4:
			_sound(c[1], c[2], c[3])
			_shake(c[4], c[2])
			if c[1] == "world.cactus_spring" or c[1] == "world.cactus_land":
				for i in 5:
					Knockback._puff((c[2] as Vector3) * Vector3(1, 0, 1) + Vector3(cos(i * 1.26), 0, sin(i * 1.26)) * 0.6 + Vector3.UP * 0.05)
	_age = age
	_shade.visible = on and not burnt and age < float(thing.num("land_s"))
	if _shade.visible:
		_shadow(age, snapped)
	if on and not burnt and thing.pricked(thing.seat) and not _bare:
		_strip()
	var base: Transform3D = thing.base(age)
	tub.transform = base
	shard.transform = base
	if snapped:
		# The tub gives on its cracked side: a big shard leans out and lies down.
		var k := clampf((age - snap - 0.05) / 0.5, 0.0, 1.0)
		var out := Vector3(cos(2.45), 0, sin(2.45))
		shard.transform = Transform3D(Basis(Vector3.UP.cross(out), 1.42 * k * k), out * (0.22 * k) + out * 0.5) * Transform3D(Basis.IDENTITY, -out * 0.5 + Vector3.DOWN * 0.14 * k)
	var curve: PackedVector3Array = thing.spine(age)
	var flying := snapped and age < float(thing.num("land_s"))
	var topped: PackedVector3Array = thing.top_curve(age) if flying else PackedVector3Array()
	for i in parts.size():
		var p: Dictionary = parts[i]
		var late := i in [1, 7]                                 # (the stump's last round and its arm)
		var free := snapped and i != STUMP and (age >= float(thing.num("plop_s")) if late else true)
		if snapped and not p.flesh.visible:
			p.flesh.visible = true
		if not free:
			p.node.transform = base
			_curve(p.mat, curve, Rules.FOOT)
		elif flying:
			p.node.transform = (thing.top(age) as Transform3D) * Transform3D(Basis.IDENTITY, Vector3.DOWN * Rules.CUT)
			_curve(p.mat, topped, Rules.CUT)
		else:
			p.node.transform = thing.piece({1: 0, 2: 1, 3: 2, 4: 3, 5: 4, 6: 5, 7: 6}[i], age)
			p.mat.set_shader_parameter("bent", false)
		p.mat.set_shader_parameter("place", p.node.global_transform)
		p.mat.set_shader_parameter("home", p.node.global_transform.affine_inverse())
	if burnt:
		_burn(age)
	elif _light.visible:
		_light.visible = false
	if not on or not thing.wearer() >= 0:
		flower.transform = thing.flower(age)
	for i in _bits.size():
		if _bit_mesh != null:
			_bit_mesh.set_instance_transform(i, _bit_at(_bits[i], age))
	for i in _wet.size():
		if _wet_mesh != null:
			var row: Array = _wet[i]
			var k := clampf((age - float(row[0])) / 0.12, 0.0, 1.0)
			_wet_mesh.set_instance_transform(i, Transform3D((row[1] as Transform3D).basis * k, (row[1] as Transform3D).origin))


## The shadow of its upper half, straight under it. No line on the floor says where it comes down: this does, and its lean.
func _shadow(age: float, snapped: bool) -> void:
	var a: Vector3 = thing.top(age).origin if snapped else thing.at(Rules.CUT, age).origin
	var b: Vector3 = thing.top(age) * Vector3(0, Rules.H - Rules.CUT, 0) if snapped else thing.at(Rules.H, age).origin
	var along := (b - a).slide(Vector3.UP)
	var dir := along.normalized() if along.length() > 0.05 else thing.way() as Vector3
	_shade.transform = Transform3D(Basis(dir, Vector3.UP, dir.cross(Vector3.UP)) * Basis.from_scale(Vector3(along.length() * 0.5 + 0.55, 1.0, 0.62)), (a + b) * 0.5 * Vector3(1, 0, 1) + Vector3.UP * 0.014)
	(_shade.material_override as ShaderMaterial).set_shader_parameter("deep", 0.72 * clampf(1.15 - (a.y + b.y) * 0.5 / 3.2, 0.0, 1.0) * smoothstep(0.0, 0.3, age))


func _curve(mat: ShaderMaterial, curve: PackedVector3Array, from: float) -> void:
	mat.set_shader_parameter("bent", true)
	mat.set_shader_parameter("spine", curve)
	mat.set_shader_parameter("way", thing.way())
	mat.set_shader_parameter("from", from)
	mat.set_shader_parameter("tip", Rules.H)


## Where he stuck to it most of its needles are gone: they are in him.
func _strip() -> void:
	_bare = true
	var side: Vector3 = -thing.way()
	for p: Dictionary in parts:
		for i in (p.rows as Array).size():
			var root: Vector3 = (p.rows[i][0] as Transform3D).origin
			if absf(root.y - Rules.STICK_Y) < 0.72 and root.slide(Vector3.UP).normalized().dot(side) > 0.5 and root.slide(Vector3.UP).length() < 0.62 and i % 5 != 0:
				p.needles.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), root))


## Up they go, from the foot to the tip, like matches.
func _burn(age: float) -> void:
	var front := 0.5 + 3.3 * clampf((age - 0.05) / 0.95, 0.0, 1.0)
	_light.visible = age < 1.5
	_light.position = Vector3(0, minf(front, 3.2), 0)
	_light.light_energy = 3.2 * smoothstep(0.0, 0.15, age) * (1.0 - smoothstep(0.9, 1.5, age)) * (0.85 + 0.15 * sin(age * 47.0))
	if _ashes >= front:
		return
	_ashes = front
	for p: Dictionary in parts:
		p.mat.set_shader_parameter("singe", front - 0.25)
		for i in (p.rows as Array).size():
			var high: float = (p.rows[i][0] as Transform3D).origin.y
			if high < front - 0.28:
				p.needles.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
			elif high < front:
				p.needles.multimesh.set_instance_custom_data(i, Color(3.5, 0, 0, 0))


## A blow of a spell: out of whatever it landed on, wherever that stands now.
func carve(at: Vector3, r: float) -> void:
	var age: float = thing.board.age_of(thing)
	var here := (thing as Node3D).global_transform.affine_inverse() * at
	var snapped: bool = thing.state in [thing.ACTIVE, thing.SPENT] and not thing.burnt() and age >= float(thing.num("snap_s"))
	for i in parts.size():
		var p: Dictionary = parts[i]
		var rest: Vector3 = (p.node as Node3D).transform.affine_inverse() * here
		if not (snapped and i != STUMP):
			rest = _straight(here, age)
		if absf(rest.x) > 1.3 or absf(rest.z) > 1.3:
			continue
		for c: MultiMeshInstance3D in [p.skin, p.flesh]:
			_bite(c, rest, r)
		for k in (p.rows as Array).size():
			if (p.rows[k][0] as Transform3D).origin.distance_to(rest) < r * 1.9 and k % 4 != 0:
				p.needles.multimesh.set_instance_transform(k, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
		p.flesh.visible = true
	if here.y < 0.75:
		_bite(tub.get_child(0), here, r * 0.8)


static func _bite(c: MultiMeshInstance3D, spot: Vector3, r: float) -> void:
	for i in c.cells.size():
		if not c.gone.has(i) and spot.distance_squared_to(c.cells[i][0]) < r * r:
			c._off(i)


## A point of the bent stem, where it stands on the upright one.
func _straight(here: Vector3, age: float) -> Vector3:
	var best := here
	var least := INF
	for k in 36:
		var y := 0.5 + 3.0 * k / 35.0
		var p: Vector3 = (thing.at(y, age) as Transform3D).affine_inverse() * here
		if absf(p.y) < least:
			least = absf(p.y)
			best = Vector3(p.x, y + p.y, p.z)
	return best


# --------------------------------------------------------------------------------------------- what people carry away

func _process(dt: float) -> void:
	if thing == null or not thing.state in [thing.ACTIVE, thing.SPENT]:
		return
	for w: Wizard in thing.board.court.wizards:
		if is_instance_valid(w) and is_instance_valid(w.f) and thing.pricked(w.slot) and not _worn.has(w.slot) and w.f.torso != null:
			_worn[w.slot] = {"id": w.f.get_instance_id(), "nodes": _needle(w.f, w.slot == thing.seat)}
	if thing.wearer() >= 0:
		_wear(dt)


static func _pluck(w: Dictionary) -> void:
	for n: Variant in w.nodes:
		if is_instance_valid(n):
			var part: Node = n.get_parent()
			if part is VoxelPart:
				(part as VoxelPart).draw_with.erase(n)
			n.queue_free()


## They stand in robe and flesh where he met it: his front, or his back; one in the nose of who kissed it.
func _needle(f: Fighter, first: bool) -> Array:
	var out := []
	var face := -1.0 if first and thing.by_back() else 1.0
	var many := {"torso": 16, "upperArmL": 5, "upperArmR": 5, "forearmL": 4, "forearmR": 4, "thighL": 7, "thighR": 7, "shinL": 2, "shinR": 2, "head": 3} if first \
		else {"torso": 12, "upperArmL": 3, "upperArmR": 3, "forearmL": 2, "forearmR": 2, "thighL": 4, "thighR": 4, "head": 1}
	for nm: String in many:
		var q: VoxelPart = f.by_name.get(nm)
		if q == null or not is_instance_valid(q) or q.severed or q.missing:
			continue
		var rows := []
		var h := q.half_ext
		for i in int(many[nm]):
			var k := i * 17 + hash(nm) % 1000 + (0 if first else 5000)
			var x := (_r(k, 1) - 0.5) * 1.6 * h.x
			var y := (_r(k, 2) - 0.5) * 1.7 * h.y
			var z := h.z * sqrt(maxf(0.15, 1.0 - 0.65 * pow(x / h.x, 2.0)))
			var d := Vector3(x / h.x * 0.55 + (_r(k, 3) - 0.5) * 0.5, (_r(k, 4) - 0.5) * 0.7, face).normalized()
			if nm == "head":
				x = [0.0, 0.5, -0.62][i] * h.x
				y = [-0.02, -0.32, 0.20][i] * h.y
				d = Vector3([0.05, 0.5, -0.5][i], [0.12, -0.15, 0.2][i], face).normalized()
				z = h.z * [1.02, 0.86, 0.84][i]
			elif nm.begins_with("forearm"):
				y = h.y * (0.1 + 0.75 * _r(k, 2))                    # (in the sleeve, not in the hand that comes out of it)
			elif nm.begins_with("thigh"):
				z += 0.05                                       # (the robe's skirt hangs off him)
			var root := Vector3(x, y, z * face)
			var long := 0.10 + 0.06 * _r(k, 5) if nm != "head" else 0.085
			rows.append([_bar(root - d * 0.05, root + d * long, 0.0085), _wetted(SPINE.darkened(0.12 * _r(k, 6)), 0.2), 0.05])
			rows.append([Transform3D(Basis.from_scale(Vector3.ONE * 0.017), root + d * 0.005), _wetted(Color("7a1a1a"), 0.8), 0.0])     # (where it went in)
		var hold := Node3D.new()
		hold.top_level = true
		hold.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		q.add_child(hold)
		hold.global_transform = q.global_transform
		hold.add_child(_blocks(rows, _plain))
		q.draw_with.append(hold)
		out.append(hold)
	return out


func _wearer() -> Wizard:
	var n: int = thing.wearer()
	for w: Wizard in thing.board.court.wizards:
		if is_instance_valid(w) and w.slot == n and is_instance_valid(w.f) and w.f.torso != null:
			return w
	return null


## On the wearer's own screen: there it becomes a shimmer, so that whoever he aims at is seen through it.
func _mine() -> bool:
	var w := _wearer()
	var cams: Array = thing.board._match.cams
	return _fallen.is_empty() and w != null and w.slot < cams.size() and is_instance_valid(cams[w.slot]) and get_viewport().get_camera_3d() == cams[w.slot]


## It comes down on a head as a leaf does, sits, and is never noticed.
func _wear(dt: float) -> void:
	var age: float = thing.board.age_of(thing)
	_bloom.set_shader_parameter("thin", 0.86 * smoothstep(0.5, 1.0, age - float(thing.num("flower_s"))) if _mine() else 0.0)
	var own: Transform3D = (thing as Node3D).global_transform * (thing.flower(age) as Transform3D)
	if not _fallen.is_empty():
		_fallen.t += dt
		var at: Transform3D = _fallen.at
		var y := maxf(0.04, at.origin.y - float(thing.num("flower_mps")) * float(_fallen.t))
		flower.global_transform = Transform3D(at.basis.slerp(Basis(Vector3.UP, 1.0), minf(1.0, _fallen.t)), Vector3(at.origin.x + 0.12 * sin(_fallen.t * 3.0) * minf(1.0, y), y, at.origin.z))
		return
	var w := _wearer()
	if w == null or (w.f.by_name.head as VoxelPart).severed:
		flower.global_transform = own
		return
	var head: VoxelPart = w.f.by_name.head
	var hatted := is_instance_valid(w.hat) and not w.hat.flown
	var sit := head.global_transform.orthonormalized() * Transform3D(Basis(Vector3.BACK, 0.16), Vector3(0.0, head.half_ext.y * 0.96, 0.0))
	if hatted:
		sit = Transform3D(head.global_basis.orthonormalized(), w.hat.tip_world() + Vector3.DOWN * 0.03)
	var from: float = thing.num("flower_pick_s")
	var to: float = thing.num("flower_s")
	if age >= to and w.f.state == "down" and w.f.alive:
		_fallen = {"t": 0.0, "at": flower.global_transform}
		return
	var k := smoothstep(from, to, age)
	var s := maxf(0.0, age - to)
	var there := sit * Transform3D(Basis(Vector3.BACK, 0.22 * exp(-3.5 * s) * sin(13.0 * s)), Vector3.ZERO)
	flower.global_transform = Transform3D(Basis(own.basis.get_rotation_quaternion().slerp(there.basis.get_rotation_quaternion(), k)), own.origin.lerp(there.origin, k) + Vector3.UP * 0.5 * sin(k * PI) * (1.0 - k))
