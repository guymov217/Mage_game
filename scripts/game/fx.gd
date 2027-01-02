class_name Fx
extends Node3D
## What the fight looks like besides the bodies: GPU particle bursts (a spray of blood, sparks
## off a clang, dust, smoke, flames, confetti) and marks left on the sand (blood that pools and
## dries, scorch and acid stains). Drawing only: the host and every guest make their own.

const MAX_MARKS := 180
const FLASH_FADE := 0.35   # s a flash of light takes to fade out
## Prints in the sand (footprints, a peg's round marks, the furrow a body leaves dragged): their
## own pool, never pushing the blood out, fading as the sand settles.
const MAX_PRINTS := 160
const PRINT_LIFE := 45.0

static var current: Fx = null
static var _process_mats := {}
static var _draw_meshes := {}
static var _textures := {}
## (ORDAN: Courtyard.build) dust is shaded, never glowing (spell_vfx_bible 2.1): a "dust" burst is drawn as "dust_lit", lit
## by the scene, its tint darkened by fx.dust_lit_dark, settling within its short life, its grains the floor's stone
## (fx.dust_lit_grain_rgb), not warm sand.
static var lit_dust := false
## (Ordan) The marks on the ground (blood, scorch, prints) are projected onto the ground only: a map that sets
## ground_only draws its floor on GROUND_LAYER too, and the marks project onto that layer alone. Projected onto
## everything in their box, a pool painted a wizard lying in it with big see-through red squares (the gore showcase:
## his chest at the stump and the halves' cut faces under a red glass).
const GROUND_LAYER := 1 << 9
static var ground_only := false

var headless := false
## Told of every one-shot effect as it is made (a burst, a flash): the kill cam keeps them on
## tape and makes them again in its replay (a pot's blast went unseen in it: user).
var tape: Callable = Callable()
var marks: Array = []
var prints: Array = []      # {"d": Decal, "t": seconds, "a": alpha when new}
var quality := "high"

func _init(headless_ := false) -> void:
	headless = headless_
	name = "Fx"
	if not headless and Save:
		quality = str(Save.get_value("settings", {}).get("quality", "high"))
	# (A trailer filmed at its own quality, not the player's: tools/make_trailer75.py.)
	if OS.get_environment("FORCE_QUALITY") != "":
		quality = OS.get_environment("FORCE_QUALITY")
	if not headless:
		warm()

## Everything a fight's effects are made of, made before the first fight of a session (user: the
## frame rate drops in a fight). Made when first wanted, the first burst of each kind (blood,
## sparks, dust), the first wound that dripped and the first mark on the sand made their
## material, mesh and texture as the blow landed, and the engine compiled the material's shader
## there and then: 30 ms and more each. (Kept from then on, as they were: _process_mats,
## _draw_meshes, _textures.)
static var _warm := false
## (Ordan) The blood a cut throws, as a wizard's game draws it (Wizard.stage sets these before the first is drawn; 1, 0,
## none: Wrecksmith's): its drops this many times their size (no bigger than his fine voxels: drops the size of his
## coarse voxels streamed out as strings of beads), lifted by this much of their own colour as light, and this red when
## they leave him (dull brown-orange under the torches, they read as dirt from 12 m).
const BLOOD_KINDS := ["blood", "spurt", "stream", "drip"]
static var blood_drop_k := 1.0
static var blood_glow := 0.0
static var blood_red := Color(0, 0, 0, 0)
## (Ordan) Set the blood's look (blood_drop_k, blood_glow, blood_red) and let go of what was made of it before (warm() makes
## every kind's mesh and material once, with the values of the time: set after it, they were never drawn). Made again now
## if the rest is warm already.
static func set_blood(drop_k: float, glow: float, red: Color) -> void:
	if is_equal_approx(drop_k, blood_drop_k) and is_equal_approx(glow, blood_glow) and red.is_equal_approx(blood_red):
		return
	blood_drop_k = drop_k
	blood_glow = glow
	blood_red = red
	for kind in BLOOD_KINDS:
		_draw_meshes.erase(kind)
		_process_mats.erase(kind)
		if _warm:
			_process_mat(kind).get_rid()
			var mesh := _draw_mesh(kind)
			if mesh is PrimitiveMesh and (mesh as PrimitiveMesh).material != null:
				(mesh as PrimitiveMesh).material.get_rid()

static func warm() -> void:
	if _warm:
		return
	_warm = true
	for kind in KINDS:
		_process_mat(kind).get_rid()   # (asked for, its shader is made now)
		_sphere_mat(kind).get_rid()
		var mesh := _draw_mesh(kind)
		if mesh is PrimitiveMesh and (mesh as PrimitiveMesh).material != null:
			(mesh as PrimitiveMesh).material.get_rid()
	for t in ["soft", "splat", "ring", "spark", "flame"]:
		texture(t)
	for t in ["body", "drag"]:
		print_texture(t)
		print_texture(t + "_n")

func _enter_tree() -> void:
	current = self

func _exit_tree() -> void:
	if current == self:
		current = null

# ---------- Textures, made once ----------

## A soft round spot (puffs, flames), or an irregular splat (blood, stains), as a texture.
static func texture(kind: String) -> Texture2D:
	if _textures.has(kind):
		return _textures[kind]
	var n := 64
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.seed = hash(kind)
	noise.frequency = 0.09
	# Stains are drawn in blocks (16 across), the way the voxel sand is.
	var blocky := kind == "splat" or kind == "ring"
	for yy in n:
		for xx in n:
			var x := (xx / 4) * 4 + 2 if blocky else xx
			var y := (yy / 4) * 4 + 2 if blocky else yy
			var dx := (x - n / 2.0 + 0.5) / (n / 2.0)
			var dy := (y - n / 2.0 + 0.5) / (n / 2.0)
			var r := sqrt(dx * dx + dy * dy)
			var a := 0.0
			match kind:
				"soft":
					a = clampf(1.0 - r, 0.0, 1.0)
					a = a * a
				"splat":
					var edge := 0.62 + 0.3 * noise.get_noise_2d(x * 1.0, y * 1.0)
					a = clampf((edge - r) * 6.0, 0.0, 1.0)
					# A few droplets thrown out round the pool.
					if a <= 0.0 and noise.get_noise_2d(x * 3.1 + 40.0, y * 3.1) > 0.45 and r < 0.95:
						a = 0.9
				"ring":
					a = clampf(1.0 - r, 0.0, 1.0) * (0.6 + 0.4 * noise.get_noise_2d(x * 2.0, y * 2.0))
				"spark":
					a = clampf(1.0 - r * 1.6, 0.0, 1.0)
				"flame":
					# A tongue of flame: narrow and ragged at the top, full at the root.
					var ny := (dy + 1.0) * 0.5
					var w := 0.18 + 0.62 * pow(ny, 0.7) + 0.12 * noise.get_noise_2d(x * 1.5, y * 0.8)
					a = clampf(1.0 - absf(dx) / maxf(0.05, w), 0.0, 1.0) * clampf(ny * 1.4, 0.0, 1.0) * clampf((1.0 - ny) * 5.0, 0.0, 1.0)
					a = sqrt(a)
			if kind == "splat":
				a = 0.92 if a > 0.35 else 0.0
			img.set_pixel(xx, yy, Color(1, 1, 1, a))
	var t := ImageTexture.create_from_image(img)
	_textures[kind] = t
	return t

# ---------- Particles ----------

const KINDS := {
	"blood": {"color": Color(0.5, 0.02, 0.02), "life": 0.9, "speed": [1.8, 4.8], "spread": 42.0, "gravity": -9.8, "size": [0.028, 0.07], "tex": "", "drag": 0.3, "shade": true},
	"spurt": {"color": Color(0.5, 0.02, 0.02), "life": 0.75, "speed": [2.4, 4.2], "spread": 7.0, "gravity": -9.8, "size": [0.02, 0.04], "tex": "", "shade": true},
	# A stump pouring (VoxelPart.add_stream): a thick, slow jet that falls.
	"stream": {"color": Color(0.5, 0.02, 0.02), "life": 0.7, "speed": [0.8, 2.0], "spread": 10.0, "gravity": -9.8, "size": [0.022, 0.046], "tex": "", "shade": true},
	"drip": {"color": Color(0.45, 0.01, 0.01), "life": 1.1, "speed": [0.05, 0.35], "spread": 25.0, "gravity": -9.8, "size": [0.022, 0.045], "tex": "", "shade": true},
	"bloodmist": {"color": Color(0.5, 0.03, 0.03, 0.55), "life": 0.5, "speed": [0.5, 1.6], "spread": 60.0, "gravity": -2.0, "size": [0.08, 0.2], "tex": "soft", "drag": 2.0, "grow": 1.6, "shade": true},
	"sparks": {"color": Color(1.0, 0.75, 0.35), "life": 0.35, "speed": [3.0, 8.0], "spread": 70.0, "gravity": -6.0, "size": [0.012, 0.025], "tex": "", "emit": 6.0, "add": true},
	"dust": {"color": Color(0.78, 0.68, 0.5, 0.55), "life": 1.6, "speed": [0.4, 1.8], "spread": 80.0, "gravity": 0.3, "size": [0.25, 0.6], "tex": "soft", "drag": 1.5, "grow": 2.2},
	"dust_lit": {"color": Color(0.42, 0.42, 0.44, 0.5), "life": 0.7, "speed": [0.3, 1.2], "spread": 80.0, "gravity": -1.5, "size": [0.2, 0.45], "tex": "soft", "drag": 2.5, "grow": 1.6, "shade": true},
	"smoke": {"color": Color(0.22, 0.2, 0.19, 0.5), "life": 2.4, "speed": [0.2, 0.8], "spread": 30.0, "gravity": 0.9, "size": [0.2, 0.45], "tex": "soft", "drag": 0.8, "grow": 2.5},
	# The smoke pot's cloud (user: it looked horrible and it was not clear what it did): big soft puffs of pale smoke that roll up out of it, thinning as they rise.
	"smokescreen": {"color": Color(0.84, 0.83, 0.8, 0.62), "life": 4.0, "speed": [0.1, 0.5], "spread": 180.0, "gravity": 0.12, "size": [1.0, 1.8], "tex": "soft", "drag": 0.9, "grow": 1.2},
	"fire": {"color": Color(1.0, 0.55, 0.15), "life": 0.6, "speed": [0.3, 1.2], "spread": 25.0, "gravity": 2.2, "size": [0.045, 0.085], "tex": "", "emit": 3.0, "shrink": true},
	"brazier": {"color": Color(1.0, 0.55, 0.15), "life": 0.9, "speed": [0.6, 1.6], "spread": 18.0, "gravity": 2.5, "size": [0.07, 0.13], "tex": "", "emit": 3.2, "shrink": true},
	"confetti": {"color": Color(1, 1, 1), "life": 2.0, "speed": [2.0, 5.0], "spread": 60.0, "gravity": -3.0, "size": [0.03, 0.05], "tex": "", "drag": 1.2, "confetti": true},
	"pool_fire": {"color": Color(1.0, 0.5, 0.12), "life": 0.7, "speed": [0.3, 0.9], "spread": 12.0, "gravity": 3.0, "size": [0.07, 0.13], "tex": "", "emit": 3.0, "shrink": true},
	"fire_smoke": {"color": Color(0.09, 0.08, 0.075, 0.9), "life": 2.8, "speed": [0.5, 1.1], "spread": 14.0, "gravity": 0.9, "size": [0.3, 0.55], "tex": "soft", "drag": 0.5, "grow": 3.0},
	"pool_smoke": {"color": Color(0.12, 0.1, 0.09, 0.55), "life": 3.0, "speed": [0.6, 1.4], "spread": 20.0, "gravity": 0.6, "size": [0.35, 0.8], "tex": "soft", "drag": 0.4},
	"blade_fire": {"color": Color(1.0, 0.45, 0.08), "life": 0.42, "speed": [0.25, 0.8], "spread": 30.0, "gravity": 2.8, "size": [0.025, 0.045], "tex": "", "emit": 9.0, "add": true, "shrink": true},
	"venom": {"color": Color(0.45, 0.85, 0.2), "life": 0.9, "speed": [0.02, 0.2], "spread": 25.0, "gravity": -7.0, "size": [0.014, 0.03], "tex": "", "emit": 1.6},
	"frost": {"color": Color(0.72, 0.9, 1.0, 0.9), "life": 0.9, "speed": [0.05, 0.35], "spread": 180.0, "gravity": -0.4, "size": [0.01, 0.024], "tex": "", "emit": 2.5, "add": true, "drag": 0.5},
	"acid": {"color": Color(0.56, 0.83, 0.23, 0.8), "life": 0.9, "speed": [1.0, 3.0], "spread": 60.0, "gravity": -9.8, "size": [0.02, 0.04], "tex": "", "emit": 1.5},
	"blastfire": {"color": Color(1.0, 0.62, 0.22), "life": 0.7, "speed": [2.5, 6.5], "spread": 180.0, "gravity": 1.5, "size": [0.14, 0.32], "tex": "", "emit": 2.0, "drag": 3.0, "flare": true},
	"poison": {"color": Color(0.45, 0.9, 0.2), "life": 1.5, "speed": [0.08, 0.45], "spread": 35.0, "gravity": 0.45, "size": [0.03, 0.06], "tex": "", "emit": 1.4, "drag": 0.6, "shrink": true},
	"embers": {"color": Color(1.0, 0.6, 0.25), "life": 4.0, "speed": [0.15, 0.5], "spread": 180.0, "gravity": 0.22, "size": [0.01, 0.02], "tex": "", "emit": 5.0, "add": true, "drag": 0.3},
	"petals": {"color": Color(0.62, 0.05, 0.06), "life": 6.0, "speed": [0.2, 0.6], "spread": 180.0, "gravity": -0.35, "size": [0.025, 0.045], "tex": "", "drag": 1.6},
	"sandgrain": {"color": Color(0.86, 0.74, 0.52), "life": 1.4, "speed": [0.8, 2.6], "spread": 70.0, "gravity": -5.0, "size": [0.022, 0.045], "tex": "", "drag": 0.9, "shrink": true},
	"sandcloud": {"color": Color(0.88, 0.8, 0.64), "life": 2.6, "speed": [0.2, 0.9], "spread": 180.0, "gravity": -0.15, "size": [0.03, 0.07], "tex": "", "drag": 0.4, "swirl": true},
	"bees": {"color": Color(0.95, 0.75, 0.1), "life": 1.0, "speed": [1.2, 2.8], "spread": 180.0, "gravity": 0.0, "size": [0.055, 0.075], "tex": "", "drag": 2.5, "buzz": true},
	"ash": {"color": Color(0.16, 0.15, 0.14), "life": 2.4, "speed": [0.3, 0.9], "spread": 40.0, "gravity": 0.7, "size": [0.015, 0.03], "tex": "", "drag": 0.8, "swirl": true},
	"lowfire": {"color": Color(1.0, 0.55, 0.15), "life": 0.35, "speed": [0.1, 0.45], "spread": 30.0, "gravity": 1.4, "size": [0.025, 0.045], "tex": "", "emit": 3.0, "shrink": true},
	"fumes": {"color": Color(0.45, 0.8, 0.25, 0.35), "life": 1.8, "speed": [0.1, 0.4], "spread": 30.0, "gravity": 0.5, "size": [0.08, 0.2], "tex": "soft", "drag": 0.8, "grow": 2.2, "shade": true},
	"poisondrip": {"color": Color(0.4, 0.85, 0.15), "life": 0.9, "speed": [0.02, 0.15], "spread": 20.0, "gravity": -9.8, "size": [0.02, 0.035], "tex": "", "emit": 0.8},
	"debris": {"color": Color(0.6, 0.5, 0.4), "life": 1.2, "speed": [1.0, 4.0], "spread": 80.0, "gravity": -9.8, "size": [0.025, 0.05], "tex": "", "shade": true},
	# The Hand of Jupiter (JupiterFx): little gold voxels that drift up off a held man, and a spray of them where he comes down.
	"goldmote": {"color": Color(1.0, 0.85, 0.36), "life": 1.2, "speed": [0.15, 0.7], "spread": 180.0, "gravity": 1.1, "size": [0.03, 0.06], "tex": "", "emit": 6.0, "drag": 0.5, "shrink": true},
	"goldspark": {"color": Color(1.0, 0.9, 0.45), "life": 0.8, "speed": [3.0, 9.5], "spread": 75.0, "gravity": -7.0, "size": [0.03, 0.06], "tex": "", "emit": 7.0, "drag": 0.7, "shrink": true},
	# The myth pack. Talos' ichor, molten gold lit in its own colour (a wound of his, and the jet from his heel once the nail is out); the pale glints
	# that hang a moment where the Nemean Lion's hide turned a blade; the sparks of a hot ash heap about to give up the Phoenix.
	"ichor": {"color": Color(1.0, 0.62, 0.16), "life": 0.9, "speed": [1.8, 4.6], "spread": 42.0, "gravity": -9.8, "size": [0.03, 0.07], "tex": "", "emit": 5.0, "drag": 0.3},
	"ichorspurt": {"color": Color(1.0, 0.72, 0.22), "life": 0.75, "speed": [2.4, 4.4], "spread": 7.0, "gravity": -9.8, "size": [0.025, 0.05], "tex": "", "emit": 6.0},
	"hidegleam": {"color": Color(1.0, 0.9, 0.55), "life": 0.55, "speed": [0.1, 0.7], "spread": 180.0, "gravity": 0.3, "size": [0.02, 0.045], "tex": "", "emit": 6.5, "shrink": true},
	"emberstream": {"color": Color(1.0, 0.55, 0.18), "life": 1.5, "speed": [0.2, 0.9], "spread": 60.0, "gravity": 0.9, "size": [0.03, 0.06], "tex": "", "emit": 6.0, "drag": 0.6, "shrink": true},
	"ashspark": {"color": Color(1.0, 0.5, 0.15), "life": 1.4, "speed": [0.8, 2.4], "spread": 35.0, "gravity": 0.9, "size": [0.012, 0.028], "tex": "", "emit": 6.0, "drag": 0.5, "shrink": true},
}

## Immutable particle scales. Match Godot 4.7 CurveTexture's i / width sampling and
## the scale shader's RGB axes. Upload RGBA floats directly for GPUs without RGBF.
static func particle_scale_curve(curve: Curve) -> ImageTexture:
	return ImageTexture.create_from_image(particle_scale_profile(curve))


static func particle_scale_profile(curve: Curve) -> Image:
	const WIDTH := 256
	var image := Image.create(WIDTH, 1, false, Image.FORMAT_RGBAF)
	for i in WIDTH:
		var value := curve.sample_baked(float(i) / WIDTH)
		image.set_pixel(i, 0, Color(value, value, value, 1.0))
	return image


static func _process_mat(kind: String) -> ParticleProcessMaterial:
	if _process_mats.has(kind):
		return _process_mats[kind]
	var k: Dictionary = KINDS[kind]
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3.UP
	pm.spread = k.spread
	pm.initial_velocity_min = k.speed[0]
	pm.initial_velocity_max = k.speed[1]
	pm.gravity = Vector3(0, k.gravity, 0)
	pm.damping_min = k.get("drag", 0.0)
	pm.damping_max = k.get("drag", 0.0) * 1.5
	pm.scale_min = 1.0
	pm.scale_max = k.size[1] / k.size[0]
	pm.collision_mode = ParticleProcessMaterial.COLLISION_HIDE_ON_CONTACT if kind in ["blood", "acid", "drip", "poisondrip", "stream"] else ParticleProcessMaterial.COLLISION_RIGID
	pm.collision_bounce = 0.2
	if k.get("swirl", false):
		pm.turbulence_enabled = true
		pm.turbulence_noise_strength = 2.0
		pm.turbulence_noise_scale = 1.6
		pm.turbulence_influence_min = 0.12
		pm.turbulence_influence_max = 0.3
		var cs := Curve.new()
		cs.add_point(Vector2(0, 0.0))
		cs.add_point(Vector2(0.15, 1.0))
		cs.add_point(Vector2(0.8, 1.0))
		cs.add_point(Vector2(1, 0.0))
		pm.scale_curve = particle_scale_curve(cs)
	if k.get("buzz", false):
		pm.turbulence_enabled = true
		pm.turbulence_noise_strength = 6.0
		pm.turbulence_noise_scale = 0.8
		pm.turbulence_noise_speed_random = 1.0
		pm.turbulence_influence_min = 0.4
		pm.turbulence_influence_max = 0.8
	if k.get("flare", false):
		var cf := Curve.new()
		cf.add_point(Vector2(0, 0.5))
		cf.add_point(Vector2(0.3, 1.2))
		cf.add_point(Vector2(1, 0.0))
		cf.max_value = 1.2
		pm.scale_curve = particle_scale_curve(cf)
	elif k.get("grow", 0.0) > 0.0:
		var c := Curve.new()
		c.add_point(Vector2(0, 0.5))
		c.add_point(Vector2(1, k.grow))
		c.max_value = k.grow
		pm.scale_curve = particle_scale_curve(c)
	if k.get("shrink", false):
		var c2 := Curve.new()
		c2.add_point(Vector2(0, 1))
		c2.add_point(Vector2(1, 0))
		pm.scale_curve = particle_scale_curve(c2)
	var g := Gradient.new()
	var col: Color = k.color
	if kind in BLOOD_KINDS and blood_red.a > 0.0:
		col = Color(blood_red.r, blood_red.g, blood_red.b, col.a)
	g.set_color(0, col)
	g.set_color(1, Color(col.r, col.g, col.b, 0.0) if kind != "blood" else Color(col.r * 0.6, 0, 0, 0.8))
	if kind == "blastfire":
		g.set_color(0, Color(1.0, 0.97, 0.75))
		g.add_point(0.18, Color(1.0, 0.62, 0.15, 1.0))
		g.add_point(0.5, Color(0.55, 0.16, 0.05, 0.85))
		g.set_color(g.get_point_count() - 1, Color(0.12, 0.09, 0.08, 0.0))
	if kind == "pool_fire":
		g.set_color(0, Color(1.0, 0.95, 0.65, 1.0))
		g.add_point(0.3, Color(1.0, 0.55, 0.12, 0.95))
		g.add_point(0.7, Color(0.75, 0.18, 0.04, 0.7))
		g.set_color(g.get_point_count() - 1, Color(0.2, 0.06, 0.03, 0.0))
	if kind == "lowfire":
		g.set_color(0, Color(0.55, 0.75, 1.0))
		g.add_point(0.3, Color(1.0, 0.6, 0.2))
		g.set_color(g.get_point_count() - 1, Color(0.4, 0.1, 0.04, 0.0))
	if kind == "ash":
		g.set_color(0, Color(0.9, 0.4, 0.12))
		g.add_point(0.15, Color(0.2, 0.18, 0.16))
		g.set_color(g.get_point_count() - 1, Color(0.4, 0.38, 0.35, 0.0))
	if kind == "bees":
		g.set_color(0, Color(0.95, 0.75, 0.1))
		g.set_color(1, Color(0.95, 0.75, 0.1))
		var stripes := Gradient.new()
		stripes.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
		stripes.set_color(0, Color(0.95, 0.75, 0.1))
		stripes.add_point(0.6, Color(0.08, 0.06, 0.04))
		var bt := GradientTexture1D.new()
		bt.gradient = stripes
		pm.color_initial_ramp = bt
	if kind == "sandgrain" or kind == "sandcloud":
		g.set_color(0, Color(0.9, 0.79, 0.57))
		g.set_color(1, Color(0.7, 0.58, 0.4, 0.0))
		# (Only the light and the dark of each grain here, the sand's own colour above: the two sand colours multiplied came out an orange no sand is, flung over the floor it lies on.)
		var shades := Gradient.new()
		shades.set_color(0, Color(0.8, 0.8, 0.8))
		shades.set_color(1, Color(1.0, 1.0, 1.0))
		var st := GradientTexture1D.new()
		st.gradient = shades
		pm.color_initial_ramp = st
	if kind == "poison":
		g.set_color(0, Color(0.6, 0.95, 0.25))
		g.add_point(0.5, Color(0.3, 0.7, 0.12, 0.9))
		g.set_color(g.get_point_count() - 1, Color(0.1, 0.3, 0.05, 0.0))
	if kind == "fire" or kind == "brazier":
		g.set_color(0, Color(1.0, 0.78, 0.32))
		g.add_point(0.4, Color(1.0, 0.45, 0.1, 0.9))
		g.set_color(g.get_point_count() - 1, Color(0.3, 0.1, 0.05, 0.0))
	var gt := GradientTexture1D.new()
	gt.gradient = g
	pm.color_ramp = gt
	if k.get("confetti", false):
		pm.angular_velocity_min = -720.0
		pm.angular_velocity_max = 720.0
		var hues := Gradient.new()
		hues.set_color(0, Color(1, 0.25, 0.38))
		hues.add_point(0.33, Color(0.25, 0.75, 1))
		hues.add_point(0.66, Color(1, 0.82, 0.25))
		hues.set_color(hues.get_point_count() - 1, Color(0.38, 1, 0.5))
		var ht := GradientTexture1D.new()
		ht.gradient = hues
		pm.color_initial_ramp = ht
		pm.color_ramp = null
	_process_mats[kind] = pm
	return pm

## A kind's material for a steady emitter (out of a sphere), kept as the kind's own is. The engine
## keeps a material's shader only while a material made so lives: made for each emitter and freed
## with it, the shader was compiled again for the next wound that dripped.
static var _sphere_mats := {}
static func _sphere_mat(kind: String) -> ParticleProcessMaterial:
	if not _sphere_mats.has(kind):
		var pm: ParticleProcessMaterial = _process_mat(kind).duplicate()
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		_sphere_mats[kind] = pm
	return _sphere_mats[kind]

static func _draw_mesh(kind: String) -> Mesh:
	if _draw_meshes.has(kind):
		return _draw_meshes[kind]
	var k: Dictionary = KINDS[kind]
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	var mesh: PrimitiveMesh
	if k.tex == "":
		# Little voxels: blood, sparks, embers, fire, poison, chips and confetti fly as cubes,
		# the glowing ones lit in their own colour as it changes.
		mesh = BoxMesh.new()
		(mesh as BoxMesh).size = Vector3.ONE * k.size[0] * (blood_drop_k if kind in BLOOD_KINDS else 1.0)
		var vm := ShaderMaterial.new()
		vm.shader = load("res://shaders/voxel_particle.gdshader")
		vm.set_shader_parameter("emit", float(k.get("emit", blood_glow if kind in BLOOD_KINDS else 0.0)))
		vm.set_shader_parameter("roughness", 0.3 if kind in ["blood", "drip", "acid", "poison", "poisondrip"] else 0.6)
		mesh.material = vm
		_draw_meshes[kind] = mesh
		return mesh
	else:
		mesh = QuadMesh.new()
		(mesh as QuadMesh).size = Vector2.ONE * k.size[0] * 2.0
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		mat.albedo_texture = texture(k.tex)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL if k.get("shade", false) else BaseMaterial3D.SHADING_MODE_UNSHADED
		if k.get("shade", false):     # (soft where it meets the floor: a puff the stones cut off was a pale triangle standing there)
			mat.proximity_fade_enabled = true
			mat.proximity_fade_distance = k.size[0]
		if k.get("add", false):
			mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		if k.has("emit"):
			mat.emission_enabled = true
			mat.emission = k.color
			mat.emission_energy_multiplier = k.emit
	mesh.material = mat
	_draw_meshes[kind] = mesh
	return mesh

## A one-shot burst of `n` particles of `kind` at `p`, flung along `dir` (up if none), in
## `tint` instead of the kind's own colour when one is given (alpha above zero).
func burst(kind: String, p: Vector3, n: int, dir := Vector3.UP, speed_mul := 1.0, tint := Color(0, 0, 0, 0)) -> void:
	if headless or n <= 0 or not KINDS.has(kind):
		return
	if tape.is_valid():
		tape.call("burst", [kind, p, n, dir, speed_mul, tint])
	make_burst(kind, p, n, dir, speed_mul, tint)

## The burst itself, made whether or not anyone keeps it on tape: its particle systems (dust has
## two: the grains under the puff), each freed when it is done.
func make_burst(kind: String, p: Vector3, n: int, dir := Vector3.UP, speed_mul := 1.0, tint := Color(0, 0, 0, 0)) -> Array:
	var out := []
	if headless or n <= 0 or not KINDS.has(kind):
		return out
	if kind == "dust" and lit_dust:
		var dk := Tuning.f("fx.dust_lit_dark")
		var gr: Array = Tuning.arr("fx.dust_lit_grain_rgb")
		out.append_array(make_burst("debris", p, maxi(3, n / 3), dir, speed_mul * 0.5, Color(float(gr[0]), float(gr[1]), float(gr[2]), 1.0)))
		kind = "dust_lit"
		if tint.a > 0.0:
			tint = Color(tint.r * dk, tint.g * dk, tint.b * dk, tint.a)
	elif kind == "dust":
		# Sand kicked up comes in grains: voxels flung out under the soft puff.
		out.append_array(make_burst("sandgrain", p, maxi(4, n / 2), dir, speed_mul))
	if quality == "low":
		n = maxi(1, n / 3)
	var ps := GPUParticles3D.new()
	ps.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # (a spray of blood or sparks throws no shadow that is seen; each one that did was drawn again into every shadow map)
	ps.one_shot = true
	ps.explosiveness = 0.9
	ps.amount = mini(n, 400)
	ps.lifetime = KINDS[kind].life
	if kind == "dust_lit":     # (gone as soon as all of Ordan's dust is, however slowly it goes)
		ps.lifetime = minf(ps.lifetime, Tuning.f("fx.dust_gone_s") * (clampf(speed_mul, 0.3, 3.0) if speed_mul != 1.0 else 1.0))
	ps.process_material = _process_mat(kind)
	if tint.a > 0.0:
		var pm: ParticleProcessMaterial = _process_mat(kind).duplicate()
		var g := Gradient.new()
		g.set_color(0, tint)
		g.set_color(1, Color(tint.r, tint.g, tint.b, 0.0))
		var gt := GradientTexture1D.new()
		gt.gradient = g
		pm.color_ramp = gt
		ps.process_material = pm
	ps.draw_pass_1 = _draw_mesh(kind)
	ps.speed_scale = 1.0
	ps.fixed_fps = 0
	ps.interpolate = true
	ps.amount_ratio = 1.0
	ps.visibility_aabb = AABB(Vector3(-4, -4, -4), Vector3(8, 8, 8))
	add_child(ps)
	ps.global_position = p
	if dir.length_squared() > 1e-4 and not dir.normalized().is_equal_approx(Vector3.UP):
		var d := dir.normalized()
		var axis := Vector3.UP.cross(d)
		if axis.length_squared() > 1e-6:
			ps.global_basis = Basis(axis.normalized(), Vector3.UP.angle_to(d))
	if speed_mul != 1.0:
		ps.speed_scale = clampf(speed_mul, 0.3, 3.0)
	ps.emitting = true
	get_tree().create_timer(KINDS[kind].life / ps.speed_scale + 0.5, false).timeout.connect(ps.queue_free)
	out.append(ps)
	return out

## A steady emitter (flames on a burning limb, a brazier, a smoke cloud) parented to `parent`.
func emitter(kind: String, parent: Node3D, amount := 24, radius := 0.06) -> GPUParticles3D:
	if headless:
		return null
	var ps := GPUParticles3D.new()
	ps.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # (nor a wound's drip: sixty of them late in a fight were sixty more things in each of the sun's four shadow maps)
	ps.amount = amount
	ps.lifetime = KINDS[kind].life
	var pm: ParticleProcessMaterial = _sphere_mat(kind).duplicate()
	pm.emission_sphere_radius = radius
	ps.process_material = pm
	ps.draw_pass_1 = _draw_mesh(kind)
	ps.local_coords = false
	ps.visibility_aabb = AABB(Vector3(-3, -3, -3), Vector3(6, 6, 6))
	parent.add_child(ps)
	return ps

## A flash of light (a blast, Greek fire catching) that fades out.
func flash(p: Vector3, color: Color, energy := 8.0, r := 6.0) -> void:
	if headless:
		return
	if tape.is_valid():
		tape.call("flash", [p, color, energy, r])
	var l := make_light(p, color, energy, r)
	var tw := create_tween()
	tw.tween_property(l, "light_energy", 0.0, FLASH_FADE)
	tw.tween_callback(l.queue_free)

## The flash's light at full strength, left to whoever made it to fade (FLASH_FADE) and free.
func make_light(p: Vector3, color: Color, energy := 8.0, r := 6.0) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = color
	l.light_energy = energy
	l.omni_range = r
	l.shadow_enabled = false
	add_child(l)
	l.global_position = p + Vector3(0, 0.4, 0)
	return l

# ---------- Marks on the sand ----------

## A mark projected down onto the sand at `p` (x, z): blood, a scorch, an acid stain. Old marks
## go when there are too many; blood darkens as it dries. `stretch`: that much longer along
## `angle` (a drop that landed flying).
func mark(kind: String, p: Vector3, size: float, angle := -1.0, stretch := 1.0) -> Decal:
	if headless or quality == "low":
		return null
	var d := Decal.new()
	match kind:
		"blood":
			d.texture_albedo = texture("splat")
			d.modulate = Color(0.45, 0.02, 0.02, 0.92)
		"scorch":
			d.texture_albedo = texture("ring")
			d.modulate = Color(0.06, 0.05, 0.04, 0.85)
		"acid":
			d.texture_albedo = texture("splat")
			d.modulate = Color(0.35, 0.55, 0.12, 0.8)
		_:
			d.texture_albedo = texture("soft")
			d.modulate = Color(0.3, 0.25, 0.2, 0.5)
	d.size = Vector3(size, 0.6, size * stretch)
	d.upper_fade = 0.2
	d.lower_fade = 0.2
	d.cull_mask = GROUND_LAYER if ground_only else 1
	add_child(d)
	d.global_position = Vector3(p.x, 0.05, p.z)
	d.rotation.y = angle if angle >= 0.0 else randf() * TAU
	marks.append({"d": d, "kind": kind, "t": 0.0})
	if marks.size() > MAX_MARKS:
		# The oldest small mark goes, not a pool (the first forty looked over).
		var k := 0
		for i in mini(40, marks.size() - 1):
			var dd = marks[i].d
			if not is_instance_valid(dd) or maxf((dd as Decal).size.x, (dd as Decal).size.z) < 0.5:
				k = i
				break
		var old = marks[k]
		marks.remove_at(k)
		if is_instance_valid(old.d):
			old.d.queue_free()
	return d

## Blood come down on the sand at `p` (x, z), a mark `size` across: onto the pool already there,
## which spreads by as much (round, up to `cap` across) and is wet again; else a mark of its own
## (`angle`, `stretch`: a drop that landed flying). What keeps running out of a man in one place
## pools under him (VoxelPart's drips, a stump's stream), and drops that fall together run together.
func blood_at(p: Vector3, size: float, angle := -1.0, stretch := 1.0, cap := 1.5) -> void:
	if headless or quality == "low":
		return
	var best = null
	var bd := INF
	for i in range(marks.size() - 1, maxi(-1, marks.size() - 61), -1):
		var mk = marks[i]
		if mk.kind != "blood" or not is_instance_valid(mk.d):
			continue
		var dc: Decal = mk.d
		var dist := Vector2(dc.global_position.x - p.x, dc.global_position.z - p.z).length()
		# (Within a hand's breadth of a pool it runs into it: drops that each made a mark of their
		# own used up the marks, and the pools went first.)
		if dist < maxf(maxf(dc.size.x, dc.size.z) * 0.42, 0.22) and dist < bd:
			bd = dist
			best = mk
	if best == null:
		mark("blood", p, size, angle, stretch)
		return
	var d: Decal = best.d
	var s0 := maxf(d.size.x, d.size.z)
	var s := minf(maxf(cap, s0), sqrt(s0 * s0 + 0.6 * size * size))
	var k := 0.6 * size * size / maxf(s * s, 1e-4)
	d.size = Vector3(s, d.size.y, s)
	d.global_position = Vector3(lerpf(d.global_position.x, p.x, k), d.global_position.y, lerpf(d.global_position.z, p.z, k))
	best.t = 0.0
	d.modulate = Color(0.45, 0.02, 0.02, 0.92)   # (wet again, red at once: its colour is set from its age only a quarter of a second at a time, _process)

## A print pressed into the sand (drawing only): `kind` "footL", "footR", "peg" (a peg leg's
## round mark) or "drag" (a body dragged: a furrow along `yaw`, `length` long); `scale` the man's
## size. Each darkens the sand a little and sinks it (a normal map: the sun shades its far wall).
func footprint(kind: String, p: Vector3, yaw: float, scale: float, length := 0.0) -> void:
	if headless or quality == "low":
		return
	var d := Decal.new()
	d.texture_albedo = print_texture(kind)
	d.texture_normal = print_texture(kind + "_n")
	d.normal_fade = 0.6
	var a := 0.56 if kind != "drag" else 0.4
	d.modulate = Color(0.5, 0.34, 0.19, a)
	match kind:
		"peg":
			d.size = Vector3(0.075, 0.16, 0.075) * scale
		"drag":
			d.size = Vector3(0.22 * scale, 0.2, maxf(0.2, length))
		"body":
			d.size = Vector3(0.5, 0.3, 0.85) * scale
		_:
			d.size = Vector3(0.11, 0.16, 0.28) * scale
	d.upper_fade = 0.3
	d.lower_fade = 0.3
	d.cull_mask = GROUND_LAYER if ground_only else 1
	add_child(d)
	d.global_position = Vector3(p.x, 0.03, p.z)
	d.rotation.y = yaw
	prints.append({"d": d, "t": 0.0, "a": a})
	if prints.size() > MAX_PRINTS:
		var old = prints.pop_front()
		if is_instance_valid(old.d):
			old.d.queue_free()

## The prints' textures, made once: a foot's sole (a heel and a ball, five toes), a peg's round,
## a furrow; with "_n" their normal maps (each a hollow in the sand).
static func print_texture(kind: String) -> Texture2D:
	if _textures.has("print_" + kind):
		return _textures["print_" + kind]
	var normal := kind.ends_with("_n")
	var base := kind.trim_suffix("_n")
	var w := 32
	var h := 64 if base != "peg" else 32
	var left := base == "footL"
	var depth := PackedFloat32Array()
	depth.resize(w * h)
	for yy in h:
		for xx in w:
			# (A decal's texture runs along its +z from the top row: the toes are at the bottom, the
			# way the man faces. -1..1 across, its +x his right; the left foot the right's mirror.)
			var x := (xx + 0.5) / w * 2.0 - 1.0
			var y := 1.0 - (yy + 0.5) / h * 2.0     # 1 the heel's end, -1 the toes'
			if left:
				x = -x
			var dv := 0.0
			match base:
				"footL", "footR":
					# The heel, the ball of the foot and the outer edge between, five toes.
					var heel := 1.0 - Vector2(x / 0.62, (y - 0.62) / 0.34).length()
					var ball := 1.0 - Vector2((x + 0.05) / 0.78, (y + 0.22) / 0.36).length()
					var arch := 1.0 - Vector2((x - 0.38) / 0.3, (y - 0.2) / 0.5).length()
					dv = maxf(maxf(heel, ball), arch * 0.8)
					for k in 5:
						var tx := -0.62 + k * 0.29
						var ty := -0.72 + absf(k - 1.2) * 0.05
						var r := 0.13 if k == 0 else 0.1
						dv = maxf(dv, 1.0 - Vector2((x - tx) / r, (y - ty) / (r * 1.3)).length())
					dv = clampf(dv * 2.2, 0.0, 1.0)
				"peg":
					dv = clampf((1.0 - Vector2(x, y).length()) * 3.0, 0.0, 1.0)
				"body":
					# A long shallow hollow, lumpier at its edges (shoulders, hips).
					var r := Vector2(x / 0.92, y / 0.95).length()
					dv = clampf((1.0 - r) * 2.4, 0.0, 1.0) * (0.75 + 0.25 * cos(y * 7.0) * cos(x * 3.0))
				"drag":
					# Two or three furrows along it, softer at both ends.
					var along := 1.0 - absf(y)
					var ridge := 0.5 + 0.5 * cos(x * PI * 2.5)
					dv = clampf((1.0 - absf(x)) * 2.0, 0.0, 1.0) * clampf(along * 3.0, 0.0, 1.0) * (0.72 + 0.28 * ridge)
			depth[yy * w + xx] = dv
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for yy in h:
		for xx in w:
			var dv := depth[yy * w + xx]
			if normal:
				# The slope of the hollow (deeper inside): the normal leans away from the wall.
				var dx := depth[yy * w + mini(xx + 1, w - 1)] - depth[yy * w + maxi(xx - 1, 0)]
				var dy := depth[mini(yy + 1, h - 1) * w + xx] - depth[maxi(yy - 1, 0) * w + xx]
				var n := Vector3(dx * 3.0, dy * 3.0, 1.0).normalized()
				img.set_pixel(xx, yy, Color(n.x * 0.5 + 0.5, n.y * 0.5 + 0.5, n.z * 0.5 + 0.5, 1.0))
			else:
				img.set_pixel(xx, yy, Color(1, 1, 1, clampf(dv, 0.0, 1.0)))
	var t := ImageTexture.create_from_image(img)
	_textures["print_" + kind] = t
	return t

## A pool that spreads under a body (a dying man): the mark grows to `size` over `seconds`.
func pool(p: Vector3, size: float, seconds := 6.0) -> void:
	# (Its turn from where it lies, not from the dice: the fight's own dice are left alone.)
	var wet := mark("soak", p, size * 0.4, fposmod(p.x * 12.9898 + p.z * 78.233, TAU))
	if wet:
		wet.modulate = Color(0.26, 0.17, 0.1, 0.42)
		var tw0 := create_tween()
		tw0.tween_property(wet, "size", Vector3(size * 1.45, 0.6, size * 1.45), seconds * 1.4).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	var d := mark("blood", p, size * 0.3)
	if d == null:
		return
	var tw := create_tween()
	tw.tween_property(d, "size", Vector3(size, 0.6, size), seconds).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)

func _process(dt: float) -> void:
	# Prints fade as the sand settles back (a quarter of a second at a time is enough).
	_print_t += dt
	if _print_t >= 0.25:
		var step := _print_t
		_print_t = 0.0
		var keep := []
		for pr in prints:
			pr.t += step
			if not is_instance_valid(pr.d):
				continue
			if pr.t >= PRINT_LIFE:
				pr.d.queue_free()
				continue
			var fade := 1.0 - smoothstep(PRINT_LIFE * 0.55, PRINT_LIFE, pr.t)
			var dd: Decal = pr.d
			dd.modulate.a = float(pr.a) * fade
			keep.append(pr)
		prints = keep
	# Blood dries: from red to the brown of old blood over a minute and a half. (A quarter of a second at a time, as the prints: a colour that moves a sixtieth of its way in that
	# is not seen to move, and every mark of a fight's hundred and eighty was set its colour every frame, a million instructions a step: `blood_at` makes a pool wet again at once.)
	_dry_t += dt
	if _dry_t >= 0.25:
		var step := _dry_t
		_dry_t = 0.0
		for mk in marks:
			if mk.kind != "blood" or mk.t > 90.0:
				continue
			mk.t += step
			var d: Decal = mk.d
			if is_instance_valid(d):
				var k := clampf(mk.t / 90.0, 0.0, 1.0)
				d.modulate = Color(0.45, 0.02, 0.02, 0.92).lerp(Color(0.24, 0.06, 0.03, 0.85), k)

var _print_t := 0.0
var _dry_t := 0.0

func clear() -> void:
	for mk in marks:
		if is_instance_valid(mk.d):
			mk.d.queue_free()
	marks.clear()
	for pr in prints:
		if is_instance_valid(pr.d):
			pr.d.queue_free()
	prints.clear()
