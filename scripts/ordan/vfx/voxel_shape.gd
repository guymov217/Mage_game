class_name VoxelShape
extends MultiMeshInstance3D
## A spell body rasterised on the effect-voxel grid (bible 1.2 "crisp shapes": tongues, slugs, blocks, spirals, shards and
## lenses are stair-stepped cubes, never anti-aliased blobs). Per cube its colour, its emission (0 = shaded matter: earth,
## the water body, ice facets; > 0 = energy: cores, crests, seams, rims) and whether it takes the world's bevel.
## Two meshes (bible 1.3, 1.4): MATTER (shaded or bevelled cubes) in this node, ENERGY (emissive, unbevelled cubes) in a
## child. At full strength both are drawn solid (fx_shape_voxel). While the shape FADES (C1, C4), its matter shrinks out
## in quarter steps and its energy switches to an additive two-pass material (fx_shape_voxel_depth + fx_shape_voxel_add),
## energy x f^2: a fading pinpoint, ring, petal or seam goes to nothing, never to a dark cube.
## The rasterisers are static and deterministic: the same school, size, step and seed give the same cubes (tests compare).
## Local frame: -Z is the way the spell travels (the nose), +Y is up.
##   var cubes := VoxelShape.body("fire", 0.45, "travel", rng)
##   shape.set_cubes(cubes)

const SHADER := "res://art/shaders/vfx/fx_shape_voxel.gdshader"
const SHADER_DEPTH := "res://art/shaders/vfx/fx_shape_voxel_depth.gdshader"
const SHADER_ADD := "res://art/shaders/vfx/fx_shape_voxel_add.gdshader"
const FULL := 0.999                 # at or above this fade a shape is drawn solid

static var _mat: ShaderMaterial = null
static var _mat_fading: ShaderMaterial = null
static var _mesh: BoxMesh = null

var count := 0
var matter_count := 0
var light_count := 0
var fading := false                 # the energy is on the additive material (tests read it)
var light: MultiMeshInstance3D = null   # the energy cubes


static func shared_material() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = load(SHADER)
		var sh: Dictionary = VfxData.dict("vfx.shape.matter_shrink")
		_mat.set_shader_parameter("shrink_from", float(sh.from))
		_mat.set_shader_parameter("shrink_steps", float(sh.steps))
		_mesh = BoxMesh.new()
		_mesh.size = Vector3.ONE
		# the fading energy: a depth pass, then the additive pass drawn after every ordinary transparent (priority)
		_mat_fading = ShaderMaterial.new()
		_mat_fading.shader = load(SHADER_DEPTH)
		var add := ShaderMaterial.new()
		add.shader = load(SHADER_ADD)
		add.render_priority = 1
		_mat_fading.next_pass = add
	return _mat


static func fading_material() -> ShaderMaterial:
	shared_material()
	return _mat_fading


static func _new_mm() -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = _mesh
	return mm


func _init() -> void:
	shared_material()
	multimesh = _new_mm()
	material_override = _mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	light = MultiMeshInstance3D.new()
	light.name = "Energy"
	light.multimesh = _new_mm()
	light.material_override = _mat
	light.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(light)


## Energy cubes (emissive, no bevel) go to the light mesh; everything else is matter.
static func is_energy(c: Array) -> bool:
	return float(c[3]) > 0.0 and float(c[4]) <= 0.0


## cubes: [[pos: Vector3, size: float, colour: Color, emit: float, bevel: float, (sheen: float, (inner light of matter: float))], ...]
func set_cubes(cubes: Array) -> void:
	count = cubes.size()
	var lit := []
	var mat := []
	for c: Array in cubes:
		if is_energy(c):
			lit.append(c)
		else:
			mat.append(c)
	matter_count = mat.size()
	light_count = lit.size()
	_fill(multimesh, mat)
	_fill(light.multimesh, lit)


static func _fill(mm: MultiMesh, cubes: Array) -> void:
	mm.instance_count = cubes.size()
	for k in cubes.size():
		var c: Array = cubes[k]
		var sz := float(c[1])
		mm.set_instance_transform(k, Transform3D(Basis.from_scale(Vector3(sz, sz, sz)), c[0]))
		mm.set_instance_color(k, c[2])
		mm.set_instance_custom_data(k, Color(float(c[3]), float(c[4]), float(c[5]) if c.size() > 5 else 0.0, float(c[6]) if c.size() > 6 else 0.0))


func set_fade(f: float, energy := 1.0) -> void:
	var ff := clampf(f, 0.0, 1.0)
	set_instance_shader_parameter("fade", ff)
	set_instance_shader_parameter("energy_mult", energy)
	light.set_instance_shader_parameter("fade", ff)
	light.set_instance_shader_parameter("energy_mult", energy)
	var want := ff < FULL
	if want != fading:
		fading = want
		light.material_override = _mat_fading if fading else _mat


# ------------------------------------------------------------------------------------------------ rasterisers

## A cube: [pos, size, colour, emit, bevel, sheen] (sheen: wet or icy gloss on shaded matter, 0..1).
static func cube(p: Vector3, sz: float, c: Color, emit: float, bevel := 1.0, sheen := 0.0) -> Array:
	return [p, sz, c, emit, bevel, sheen]


## The cells of an ellipsoid shell (radii `r`) on a grid of `vox`: only cells with an outside neighbour (a hollow shell is
## all the eye sees; the voxel budget stays small).
static func shell_cells(r: Vector3, vox: float) -> Array:
	var out := []
	var n := Vector3i(ceili(r.x / vox), ceili(r.y / vox), ceili(r.z / vox))
	for i in range(-n.x, n.x + 1):
		for j in range(-n.y, n.y + 1):
			for k in range(-n.z, n.z + 1):
				var p := Vector3(i, j, k) * vox
				if not _inside(p, r):
					continue
				var edge := false
				for d: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN, Vector3.FORWARD, Vector3.BACK]:
					if not _inside(p + d * vox, r):
						edge = true
						break
				if edge:
					out.append(p)
	return out


static func _inside(p: Vector3, r: Vector3) -> bool:
	return (p.x * p.x) / (r.x * r.x) + (p.y * p.y) / (r.y * r.y) + (p.z * p.z) / (r.z * r.z) <= 1.0


## A ring of `n` cubes of size `sz`, radius `r`, in the plane facing `axis` (local), starting at 12 o'clock and going
## clockwise as seen from +axis.
static func ring(r: float, n: int, sz: float, c: Color, emit: float, axis := Vector3.BACK, centre := Vector3.ZERO) -> Array:
	var out := []
	var up := Vector3.UP if absf(axis.normalized().y) < 0.95 else Vector3.FORWARD
	var x := up.cross(axis).normalized()
	var y := axis.normalized().cross(x).normalized()
	for k in n:
		var a := TAU * float(k) / float(n)
		out.append(cube(centre + (y * cos(a) + x * sin(a)) * r, sz, c, emit, 0.0))
	return out


## The school's body. `size_m`: its visible diameter (bible 3.3); `mode`: "orb" (charged at the wand) or "travel";
## `rng`: seeded per step (shapes that re-roll at 15 Hz pass a new step's rng).
static func body(school: String, size_m: float, mode: String, rng: RandomNumberGenerator, pal: VfxPalette = null) -> Array:
	if pal == null:
		pal = VfxPalette.get_default()
	match school:
		"fire":
			return _fire(size_m, mode, rng, pal)
		"water":
			return _water(size_m, mode, rng, pal)
		"earth":
			return _earth(size_m, mode, rng, pal)
		"air":
			return _air(size_m, mode, rng, pal)
		"ice":
			return _ice(size_m, mode, rng, pal)
		"telekinesis":
			return _tk(size_m, mode, rng, pal)
		"blades":
			return _blades(size_m, mode, pal)
	return _neutral(size_m, pal)


static func _vox(size_m: float, across: float) -> float:
	# The voxel a body is drawn in: its diameter cut into `across` cells, snapped to the effect sizes S/M/L.
	var vm: Array = VfxData.arr("vfx.voxel_m")
	var want := size_m / across
	var best := float(vm[0])
	for v in vm:
		if absf(float(v) - want) < absf(best - want):
			best = float(v)
	return best


static func _neutral(size_m: float, pal: VfxPalette) -> Array:
	var out := []
	var v := _vox(size_m, 8.0)
	for p: Vector3 in shell_cells(Vector3.ONE * size_m * 0.5, v):
		out.append(cube(p, v, VfxData.col("vfx.ref_chalk"), 1.0, 0.0))
	return out


## Fire: a hot core inside an orange body, and tall voxel tongues licking UP whatever the travel (fire rises), leaning back
## from the way it goes; a short dark smoke wisp above the orb.
static func _fire(size_m: float, mode: String, rng: RandomNumberGenerator, pal: VfxPalette) -> Array:
	var out := []
	var r := size_m * 0.5
	var v := _vox(size_m, 9.0)
	var core := pal.color("fire", "core")
	var bodyc := pal.color("fire", "body")
	var edge := pal.color("fire", "edge")
	var accent := pal.color("fire", "accent")
	var look := VfxData.dict("vfx.body.fire")
	var te: Array = look.tongue_energy
	for p: Vector3 in shell_cells(Vector3(r, r * 0.9, r * (1.25 if mode == "travel" else 1.0)), v):
		# (bright bottom, darker top: fire's pattern; the body stays orange, only the core goes white. Each cell's shade
		# is jittered (re-rolled at 15 Hz with the shape) so the surface flickers instead of reading as a smooth egg)
		var hgt := clampf(0.5 + 0.5 * p.y / r + rng.randf_range(-1.0, 1.0) * float(look.flicker), 0.0, 1.0)
		var c := bodyc.lerp(edge, hgt)
		if hgt < float(look.accent_below):
			c = accent
		out.append(cube(p, v, c, lerpf(float(look.shell_lo), float(look.shell_hi), hgt), 0.0))
	for p: Vector3 in shell_cells(Vector3.ONE * r * float(look.core_k), v):
		out.append(cube(p + Vector3(0, -v * 0.5, 0), v, core, float(look.core), 0.0))
	var tg: Array = look.tongues
	var tongues := rng.randi_range(int(tg[0]), int(tg[1]))
	var lean := 0.35 if mode == "travel" else 0.08
	for t in tongues:
		var a := TAU * (float(t) + rng.randf() * 0.6) / float(tongues)
		var base := Vector3(cos(a) * r * 0.55, r * 0.55, sin(a) * r * 0.55)
		var h := rng.randi_range(3, 8) * (1.0 if mode == "orb" else 0.8)
		var w := rng.randi_range(2, 4)
		var hk := int(h)
		for k in hk:
			var wk := maxi(1, int(round(float(w) * (1.0 - float(k) / float(hk)))))
			var c := accent if k < hk / 3 else (bodyc if k < 2 * hk / 3 else edge)
			var e := float(te[0]) if k < hk / 3 else (float(te[1]) if k < 2 * hk / 3 else float(te[2]))
			var centre := base + Vector3(rng.randf_range(-0.5, 0.5) * v * 0.6, float(k) * v, float(k) * v * lean)
			for i in wk:
				for j in wk:
					var off := Vector3((float(i) - float(wk - 1) * 0.5) * v, 0, (float(j) - float(wk - 1) * 0.5) * v)
					out.append(cube((centre + off).snapped(Vector3.ONE * v * 0.5), v, c, e, 0.0))
	if mode == "orb":
		for k in 4:
			out.append(cube(Vector3(rng.randf_range(-1, 1) * v, r + (6.0 + float(k) * 1.5) * v, 0), v * (1.0 + float(k) * 0.4), pal.color("fire", "matter"), 0.0))
	return out


## Water: a heavy dark slug (2.5:1 along the travel), the deep colour underneath, a white crest riding the upper leading
## edge (emissive, >= 8% of the silhouette, bible 2.3), a few spray specks at the nose.
static func _water(size_m: float, mode: String, rng: RandomNumberGenerator, pal: VfxPalette) -> Array:
	var out := []
	var r := size_m * 0.5
	var v := _vox(size_m, 9.0)
	var aspect := 2.5 if mode == "travel" else 1.0
	var wob := 1.0 + rng.randf_range(-0.08, 0.08)
	var rr := Vector3(r * wob * (0.8 if mode == "travel" else 1.0), r / wob * (0.75 if mode == "travel" else 1.0), r * aspect * 0.55 if mode == "travel" else r)
	var bodyc := pal.color("water", "body")
	var deep := pal.color("water", "edge")
	var crest := pal.color("water", "core")
	var wl: Dictionary = VfxData.dict("vfx.body.water")
	for p: Vector3 in shell_cells(rr, v):
		var front := -p.z / rr.z
		var top := p.y / rr.y
		if top > float(wl.crest_top) and (front > -0.15 or mode == "orb"):
			out.append(cube(p, v, crest, float(wl.crest), 0.0))
		elif p.y < -rr.y * 0.4:
			out.append(cube(p, v, deep, 0.0))
		else:
			# (the body is shaded matter, with a faint inner light so it is not a hole in the night)
			out.append(cube(p, v, bodyc, 0.25 if top > 0.0 else 0.12, 1.0))
	if mode == "travel":
		for k in 5:
			out.append(cube(Vector3(rng.randf_range(-rr.x, rr.x), rng.randf_range(-rr.y, rr.y), -rr.z - rng.randf_range(0.5, 3.0) * v), v * 0.5, pal.color("water", "accent"), 1.6, 0.0))
	else:
		out.append(cube(Vector3(0, -rr.y - v, 0), v * 0.8, bodyc, 0.25, 1.0))
	return out


## Earth: chunky blocks (n x n x n, corners missing so it is never a perfect cube) with gaps between them, and a glowing
## seam core inside that shows only through the gaps: the magic is in the cracks. Shaded in three earth tones.
static func _earth(size_m: float, mode: String, rng: RandomNumberGenerator, pal: VfxPalette) -> Array:
	var out := []
	var n := 3 if size_m < 0.36 else (4 if size_m < 0.56 else 5)
	if mode == "orb":
		n = 3
	var v := size_m / float(n)
	var shades := [pal.color("earth", "body"), pal.color("earth", "accent"), pal.color("earth", "edge")]
	var look := VfxData.dict("vfx.body.earth")
	var half := float(n - 1) * 0.5
	var jit := float(look.jitter) * v
	for i in n:
		for j in n:
			for k in n:
				var corner := (i == 0 or i == n - 1) and (j == 0 or j == n - 1) and (k == 0 or k == n - 1)
				if corner:
					continue
				var inner := i > 0 and i < n - 1 and j > 0 and j < n - 1 and k > 0 and k < n - 1
				if inner:
					continue
				# (a rough boulder of shaded stone blocks, each nudged and sized a little differently; the warm seam
				# shows only in the gaps between them)
				if rng.randf() < float(look.chip):
					continue
				var c: Color = (shades[rng.randi_range(0, 2)] as Color).lerp(Color.html(String(look.lift_to)), float(look.lift) * (1.0 if j >= n - 1 else 0.6))
				var off := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * jit
				var sz := v * float(look.block_fill) * rng.randf_range(1.0 - float(look.size_var), 1.0)
				out.append(cube(Vector3(float(i) - half, float(j) - half, float(k) - half) * v + off, sz, c, float(look.block_emit), 1.0))
	out.append(cube(Vector3.ZERO, v * (float(n) - float(look.seam_inset)), pal.color("earth", String(look.seam_layer)), float(look.seam_energy), 0.0))
	if mode == "orb":
		# (the charged orb, seen 15 m off: a dark square framed by a 1-voxel seam line along every edge, earth's pattern
		# code at orb scale; the seam in the gaps alone was ~48 px of gold the foe could not name)
		var ol: Dictionary = VfxData.dict("vfx.orb.earth_outline")
		var sv := float(VfxData.arr("vfx.voxel_m")[0])
		var h := v * float(n) * 0.5 * float(ol.reach)
		var steps := maxi(2, int(round(2.0 * h / sv)))
		var seam := pal.color("earth", String(ol.layer))
		for a in 3:
			for sx: float in [-1.0, 1.0]:
				for sy: float in [-1.0, 1.0]:
					for q in steps + 1:
						var u := -h + 2.0 * h * float(q) / float(steps)
						var p := Vector3.ZERO
						p[a] = u
						p[(a + 1) % 3] = sx * h
						p[(a + 2) % 3] = sy * h
						out.append(cube(p, sv, seam, float(ol.energy), 0.0))
	return out


## Air: a vortex, never a ring (bible 2.2 air's shape is the spiral): `arms` thin ribbons (S cubes) winding round an
## empty centre and tightening to a point at the nose, so the bolt reads as a drill of wind; most of its box is empty.
static func _air(size_m: float, mode: String, rng: RandomNumberGenerator, pal: VfxPalette) -> Array:
	var out := []
	var sp := VfxData.dict("vfx.air.spiral")
	var r := size_m * 0.5
	var v := float(VfxData.arr("vfx.voxel_m")[0])
	if mode == "orb":
		# (the charged orb: only the gust's 3 arms as lines, facing the aim, its middle empty; no speckle, no ring)
		var ao: Dictionary = VfxData.dict("vfx.orb.air_arms")
		return spiral(r, int(sp.arms), float(ao.turns), float(ao.r_in), v, pal.color("air", "body"), float(ao.energy), Vector3.BACK, pal.color("air", "core"))
	var length := size_m * (1.4 if mode == "travel" else 0.8)
	var turns := float(sp.body_turns) if mode == "travel" else float(sp.body_turns) * 0.75
	var arms := int(sp.body_arms)
	var ph := rng.randf() * TAU
	var steps := int(length / v * 1.6)
	var ae: Dictionary = VfxData.dict("vfx.body.air")
	for s in arms:
		for k in steps:
			var u := float(k) / float(steps)
			var z := (u - 0.5) * length
			var a := ph + float(s) * TAU / float(arms) + TAU * turns * u
			# (wide at the tail, tightening to the nose: -Z is the aim, so u = 0 is the nose)
			var rk := r * lerpf(float(sp.nose_k), 1.0, u)
			var c := pal.color("air", "core") if (s == 0 and k % 3 == 0) else (pal.color("air", "body") if s == 0 else pal.color("air", "edge"))
			out.append(cube(Vector3(cos(a) * rk, sin(a) * rk, z).snapped(Vector3.ONE * v), v, c, float(ae.arm) if s == 0 else float(ae.edge), 0.0))
	# the nose: a bright point where the arms meet
	out.append(cube(Vector3(0, 0, -length * 0.5 - v), v, pal.color("air", "core"), float(ae.nose), 0.0))
	return out


## A flat spiral (log-like, in the plane facing `axis`): `arms` arms of cubes from r_in x `r` out to `r` over `turns`.
## Air's release and impact gusts (the school's own shape, where other schools have rings).
static func spiral(r: float, arms: int, turns: float, r_in: float, sz: float, c: Color, emit: float, axis := Vector3.BACK, c_tip := Color(0, 0, 0, 0)) -> Array:
	var out := []
	var up := Vector3.UP if absf(axis.normalized().y) < 0.95 else Vector3.FORWARD
	var x := up.cross(axis).normalized()
	var y := axis.normalized().cross(x).normalized()
	for s in arms:
		var len_ := TAU * turns * r * 0.6
		var n := maxi(6, int(len_ / (sz * 0.8)))
		for k in n:
			var u := float(k) / float(n - 1)
			var a := TAU * float(s) / float(arms) + TAU * turns * u
			var rr := r * lerpf(r_in, 1.0, u * u * 0.4 + u * 0.6)
			var col := c_tip if (c_tip.a > 0.0 and u > 0.8) else c
			# (thin toward its inner end, a 2-cube head at the outer end: the gust leads with its edge)
			out.append(cube((y * cos(a) + x * sin(a)) * rr, sz * (0.6 if u < 0.3 else 1.0), col, emit * (0.6 + 0.4 * u), 0.0))
	return out


## Three joined steel slats. The centre leads along -Z. Both wings rake back and down so the
## spinning crescent reads from the side as well as from the aim line. Only the cutting edge emits.
static func _blades(size_m: float, mode: String, pal: VfxPalette) -> Array:
	var cfg := VfxData.dict("vfx.body.blades")
	var v := VfxData.at("vfx.voxel_m", 0)
	var half := maxi(4, roundi(0.5 * size_m * float(cfg.orb_span_k if mode == "orb" else cfg.span_k) / v))
	var joint := maxi(1, roundi(float(half) / 3.0))
	var depth := maxi(2, roundi(size_m * float(cfg.depth_k) / v))
	var edge := pal.color("blades", "edge")
	var steel := pal.color("blades", "matter")
	var bevel := pal.color("blades", "accent")
	var gold := pal.color("blades", "core")
	var out := []
	for x in range(-half, half + 1):
		var wing := clampf(float(absi(x) - joint) / float(half - joint), 0.0, 1.0)
		var y := roundi(size_m * float(cfg.rise_k) * (0.45 - wing) / v)
		var z := roundi(size_m * float(cfg.sweep_k) * (wing - 0.4) / v)
		var p := Vector3(x, y, z) * v
		var rows := roundi(float(depth) * (1.0 - wing))
		out.append(cube(p, v, edge, float(cfg.edge_e), 0.0))
		for j in range(1, rows + 1):
			var c := bevel if j == 1 else steel
			if j == rows or (absi(x) == joint and j >= 2):
				c = gold
			out.append(cube(p + Vector3.DOWN * v * float(j), v, c, 0.0, 1.0, float(cfg.sheen)))
	return out


## Ice: an elongated faceted shard (length 3.5x width) pointed forward, two-tone (light upper facet, mid lower facet),
## hard dark edge lines along its ridges, star glints on its tip and corners.
static func _ice(size_m: float, mode: String, rng: RandomNumberGenerator, pal: VfxPalette) -> Array:
	var out := []
	var v := _vox(size_m, 9.0)
	var w := size_m * 0.25            # (half width; the full length is 3.5 x the full width)
	var h := w * 0.9
	var length := w * 7.0
	if mode == "orb":
		w = size_m * 0.45
		h = size_m * 0.5
		length = size_m * 0.9
	var nx := ceili(w / v)
	var ny := ceili(h / v)
	var nz := ceili(length * 0.5 / v)
	var light := pal.color("ice", "accent")
	var mid := pal.color("ice", "body")
	var dark := pal.color("ice", "matter")
	var edge := pal.color("ice", "edge")
	var glint := pal.color("ice", "core")
	for i in range(-nx, nx + 1):
		for j in range(-ny, ny + 1):
			for k in range(-nz, nz + 1):
				var p := Vector3(i, j, k) * v
				var d := absf(p.x) / w + absf(p.y) / h + absf(p.z) / (length * 0.5)
				if d > 1.0 or d < 1.0 - 1.6 * v / w:
					continue
				var ridge := absf(p.x) < v * 0.6 or absf(p.y) < v * 0.6
				var c := light if p.y > 0.0 else (mid if p.x < 0.0 else dark)
				if ridge:
					out.append(cube(p, v, edge, 0.55, 0.0))
				else:
					out.append(cube(p, v, c, 0.5 if p.y > 0.0 else 0.28, 1.0))
	if true:
		# (the release's 4-point star glint held on the nose, facing the aim: ice's star points at orb scale, and head-on
		# in flight the shard is more than a small cross)
		var hr: Dictionary = (VfxData.dict("vfx.hero.ice") as Dictionary).release
		var sv := float(VfxData.arr("vfx.voxel_m")[0])
		var arm := int(round(float(hr.star_m) / sv))
		var eg := float(hr.e_glint) * float(VfxData.dict("vfx.body.ice").star_hold_k)
		out.append(cube(Vector3(0, 0, -length * 0.5 - sv), sv * 1.4, glint, eg, 0.0))
		for d: Vector3 in [Vector3.UP, Vector3.DOWN, Vector3.LEFT, Vector3.RIGHT]:
			for q in arm:
				var sz := sv * (1.0 if q < arm - 1 else 0.6)
				out.append(cube(Vector3(0, 0, -length * 0.5 - sv) + d * sv * float(q + 1), sz, glint, eg * (1.0 - 0.5 * float(q) / float(arm)), 0.0))
	var tips := [Vector3(0, 0, -length * 0.5), Vector3(w, 0, 0), Vector3(-w, 0, 0), Vector3(0, h, 0)]
	for t: Vector3 in tips:
		if rng.randf() < 0.75 or t.z < 0.0:
			for d: Vector3 in [Vector3.ZERO, Vector3.UP, Vector3.DOWN, Vector3.LEFT, Vector3.RIGHT]:
				out.append(cube(t + d * v * 0.5, v * 0.5, glint, float(VfxData.dict("vfx.body.ice").tip_glint), 0.0))
	return out


## Telekinesis: a lens. A bright thin rim (the core colour on its front, the body round it), a faint outer halo ring,
## and an EMPTY centre: the distortion darkens and bends the world there (the only school whose heart is darker).
static func _tk(size_m: float, mode: String, rng: RandomNumberGenerator, pal: VfxPalette) -> Array:
	var out := []
	var r := size_m * 0.5
	var v := float(VfxData.arr("vfx.voxel_m")[0])
	var te: Dictionary = VfxData.dict("vfx.body.telekinesis")
	var n := int(TAU * r / v)
	for k in n:
		var a := TAU * float(k) / float(n)
		var p := Vector3(cos(a) * r, sin(a) * r, 0).snapped(Vector3.ONE * v)
		# (violet rim with every `core_every`-th voxel near-white: a white rim sat 25 L* over telekinesis's step, fix round 1)
		out.append(cube(p, v, pal.color("telekinesis", "core") if k % int(te.core_every) == 0 else pal.color("telekinesis", "body"), float(te.rim), 0.0))
		out.append(cube(p * 0.88, v, pal.color("telekinesis", "body"), float(te.inner), 0.0))
	if mode == "orb":
		# (the charged orb: the rim alone, no outer halo; with the halo its bright area was 3-5x every other orb's)
		return out
	var n2 := int(TAU * r * 1.4 / v)
	for k in n2:
		if k % 2 == 1:
			continue
		var a := TAU * float(k) / float(n2) + rng.randf() * 0.02
		out.append(cube(Vector3(cos(a), sin(a), 0) * r * 1.4, v, pal.color("telekinesis", "edge"), float(te.halo), 0.0))
	return out


## The release ring of a school (bible 4.1: facing the aim; fire/water/air a thin ring; ice a hexagonal ring of facets and a
## 4-point star; telekinesis 2 ripple rings; earth a dust puff instead, so no ring).
static func release_ring(school: String, r: float, pal: VfxPalette = null) -> Array:
	if pal == null:
		pal = VfxPalette.get_default()
	var v := float(VfxData.arr("vfx.voxel_m")[0])
	var out := []
	match school:
		"earth":
			return out
		"blades":
			# Two scything strokes with an open gap between the tips.
			var cfg := VfxData.dict("vfx.body.blades")
			var arc := deg_to_rad(float(cfg.release_arc_deg))
			var count := maxi(2, ceili(arc * r / v))
			for k in count:
				var u := float(k) / float(count - 1)
				var dir := Vector3(cos(u * arc), sin(u * arc), 0.0)
				var c := pal.color("blades", "core" if u < 0.8 else "edge")
				var sz := v * (0.55 + 0.75 * u)
				out.append(cube(dir * r, sz, c, float(cfg.edge_e), 0.0))
				out.append(cube(-dir * r, sz, c, float(cfg.edge_e), 0.0))
		"ice":
			for k in 6:
				var a := TAU * float(k) / 6.0
				var b := TAU * float(k + 1) / 6.0
				for s in 4:
					var t := float(s) / 4.0
					var p := Vector3(cos(a), sin(a), 0).lerp(Vector3(cos(b), sin(b), 0), t) * r
					out.append(cube(p, v, pal.color("ice", "accent"), 1.4, 0.0))
			for d: Vector3 in [Vector3.UP, Vector3.DOWN, Vector3.LEFT, Vector3.RIGHT]:
				for s in 3:
					out.append(cube(d * v * float(s + 1), v, pal.color("ice", "core"), 2.8, 0.0))
		"air":
			# (air never draws a circle: a gust spiral, its arms' outer ends white)
			var sp := VfxData.dict("vfx.air.spiral")
			out.append_array(spiral(r, int(sp.arms), float(sp.turns), float(sp.r_in), v, pal.color("air", "body"), float(VfxData.dict("vfx.body.air").release_spiral), Vector3.BACK, pal.color("air", "core")))
		"telekinesis":
			out.append_array(ring(r, int(TAU * r / v), v, pal.color("telekinesis", "core"), 1.6))
			out.append_array(ring(r * 0.6, int(TAU * r * 0.6 / v), v, pal.color("telekinesis", "body"), 1.0))
		_:
			var c := pal.color(school, "body")
			out.append_array(ring(r, int(TAU * r / v), v, c, 1.4 if school != "water" else 1.0))
	return out


## The Perfect-cast ring (bible 5): a thin perfect white circle with 8 voxel beads on it, a shape no school uses.
static func perfect_ring(r: float) -> Array:
	var v := float(VfxData.arr("vfx.voxel_m")[0])
	var out := ring(r, int(TAU * r / (v * 0.6)), v * 0.6, Color(1, 1, 1), 1.6)
	out.append_array(ring(r, 8, v * 1.6, Color(1, 1, 1), 2.4))
	return out


## The fuse (bible 3.2): 24 S cubes round the orb, filled clockwise from 12 o'clock; `frac` of them lit.
static func fuse(r: float, frac: float, c: Color) -> Array:
	var n := VfxData.i("vfx.orb.fuse_voxels")
	var v := float(VfxData.arr("vfx.voxel_m")[0])
	var fz: Dictionary = VfxData.dict("vfx.orb.fuse_look")
	var out := ring(r, n, v, c, float(fz.unlit))
	var lit := int(floorf(frac * float(n) + 0.0001))
	for k in mini(lit, n):
		out[k][3] = float(fz.lit)
	return out


## A school glyph carved on the floor (Rune, bible 4.5), as floor cells (local XZ, centred), each tagged with its order
## along the stroke (0..1) so the carve can grow one row at a time. [[pos, t], ...]
static func glyph_cells(school: String, size_m: float) -> Array:
	var v := float(VfxData.arr("vfx.voxel_m")[1])
	var pts: Array = []
	var h := size_m * 0.5
	match school:
		"fire":   # M
			pts = [Vector2(-h, h), Vector2(-h, -h), Vector2(0, 0.1 * h), Vector2(h, -h), Vector2(h, h)]
		"water":  # wave
			for k in 13:
				var x := -h + 2.0 * h * float(k) / 12.0
				pts.append(Vector2(x, 0.45 * h * sin(float(k) / 12.0 * TAU * 1.5)))
		"earth":  # square
			pts = [Vector2(-h, -h), Vector2(h, -h), Vector2(h, h), Vector2(-h, h), Vector2(-h, -h)]
		"air":    # spiral
			for k in 25:
				var a := float(k) / 24.0 * TAU * 1.75
				var rr := h * (0.15 + 0.85 * float(k) / 24.0)
				pts.append(Vector2(cos(a) * rr, sin(a) * rr))
		"ice":    # triangle
			pts = [Vector2(0, -h), Vector2(h, h * 0.8), Vector2(-h, h * 0.8), Vector2(0, -h)]
		"blades":   # barb: a rising slash, then a short return into the arc
			for k in 13:
				var u := float(k) / 12.0
				pts.append(Vector2(2.0 * u - 1.0, 1.0 - 2.0 * u - 1.5 * u * (1.0 - u)) * h)
			pts.append(Vector2(0.24, 0.18) * h)
		_:        # C
			for k in 15:
				var a := deg_to_rad(40.0 + 280.0 * float(k) / 14.0)
				pts.append(Vector2(cos(a), sin(a)) * h)
	var total := 0.0
	for k in range(1, pts.size()):
		total += (pts[k] as Vector2).distance_to(pts[k - 1])
	var seen := {}
	var out := []
	var acc := 0.0
	for k in range(1, pts.size()):
		var a2: Vector2 = pts[k - 1]
		var b2: Vector2 = pts[k]
		var seg := a2.distance_to(b2)
		var steps := maxi(1, int(ceil(seg / (v * 0.5))))
		for s in steps + 1:
			var p := a2.lerp(b2, float(s) / float(steps))
			var cell := Vector2i(int(round(p.x / v)), int(round(p.y / v)))
			if seen.has(cell):
				continue
			seen[cell] = true
			out.append([Vector3(float(cell.x) * v, 0.0, float(cell.y) * v), (acc + seg * float(s) / float(steps)) / maxf(total, 0.001)])
		acc += seg
	return out
