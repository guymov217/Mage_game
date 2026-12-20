class_name DecalPool
extends Node3D
## Impact decals on voxel surfaces (bible 1.1 "Decal", 2.1): what happened, after the effect is gone. Kinds: scorch (soot
## ring, glowing ember specks for 3 s, char), wet (darkening with drip streaks running DOWN the surface; dries), frost (rime
## of branching stepped crystals; melts), cracks (stepped radial cracks round a shallow crater, the seams flashing once),
## warp (a telekinetic dent: concentric crush rings), swept (air: a cleaner disc with dust heaped at its rim).
## Textures are painted on a cell grid (stepped edges, the world's voxel look), seeded, 4 variants per kind, made once.
## At most 32 live (16 at low graphics); a new decal makes the oldest fade over 0.5 s; each fades over its last 2 s.

const VARIANTS := 4

static var _tex := {}             # "kind:variant:albedo|emission" -> ImageTexture

var budget := 32
var live: Array = []              # {node: Decal, kind, t, life, glow_s, evict: float (-1 or the time eviction began)}
var _scars: Array[RuneSigil] = []  # handed over by RuneFx, separate from the Decal budget
var _fade := 2.0
var _evict := 0.5
var _kinds := {}


func _init(low_graphics := false) -> void:
	name = "DecalPool"
	budget = VfxData.i("vfx.budget.decals_low") if low_graphics else VfxData.i("vfx.budget.decals")
	_fade = VfxData.f("vfx.decal.fade_s")
	_evict = VfxData.f("vfx.budget.decal_evict_s")
	_kinds = VfxData.dict("vfx.decal.kinds")


## A decal of `kind` at `pos` on a surface facing `normal`, `size_mult` x its size, variant from `seed_`.
func place(kind: String, pos: Vector3, normal: Vector3, size_mult := 1.0, seed_ := 0) -> Decal:
	if not _kinds.has(kind):
		return null
	var info: Dictionary = _kinds[kind]
	# The budget: the oldest that is not already going starts to go.
	var going := live.filter(func(d: Dictionary) -> bool: return float(d.evict) < 0.0).size()
	if going >= budget:
		for d: Dictionary in live:
			if float(d.evict) < 0.0:
				d.evict = float(d.t)
				break
	var variant := seed_ % VARIANTS
	var dc := Decal.new()
	dc.name = "Decal_" + kind
	var sz := float(info.size_m) * size_mult
	dc.size = Vector3(sz, VfxData.f("vfx.decal.depth_m") * 2.0, sz)
	dc.texture_albedo = texture(kind, variant, false)
	if float(info.glow_s) > 0.0:
		dc.texture_emission = texture(kind, variant, true)
		dc.emission_energy = 2.0
	dc.albedo_mix = 1.0
	dc.upper_fade = 0.3
	dc.lower_fade = 0.3
	dc.cull_mask = 1
	var n := normal.normalized() if normal.length() > 0.001 else Vector3.UP
	# +Z of the decal is "down the surface" (drips run down a wall); on a floor a seeded yaw.
	var down := Vector3.DOWN - n * Vector3.DOWN.dot(n)
	if down.length() < 0.2:
		var a := float(seed_ % 360) * PI / 180.0
		down = Vector3(cos(a), 0, sin(a))
	down = down.normalized()
	var x := n.cross(down).normalized()
	dc.transform = Transform3D(Basis(x, n, down), pos)
	add_child(dc)
	live.append({"node": dc, "kind": kind, "t": 0.0, "life": float(info.life_s), "glow_s": float(info.glow_s), "evict": -1.0})
	return dc


## A spent rune stays on the floor after the effect ends. Use the director's clock even outside the SceneTree.
func keep_sigil(sigil: RuneSigil) -> void:
	_scars.append(sigil)


func tick_scars(dt: float, eye: Vector3) -> void:
	for i in range(_scars.size() - 1, -1, -1):
		var sigil := _scars[i]
		if not is_instance_valid(sigil):
			_scars.remove_at(i)
			continue
		sigil.tick(dt, eye)
		if sigil.phase == "done":
			_drop(sigil)
			_scars.remove_at(i)


## Once per frame: ages, fades (the last 2 s, or 0.5 s once evicted), the glow dies over glow_s; frees the spent.
func tick(dt: float) -> void:
	var k := 0
	while k < live.size():
		var d: Dictionary = live[k]
		d.t = float(d.t) + dt
		var t := float(d.t)
		var f := clampf((float(d.life) - t) / _fade, 0.0, 1.0)
		if float(d.evict) >= 0.0:
			f = minf(f, clampf(1.0 - (t - float(d.evict)) / _evict, 0.0, 1.0))
		var dc: Decal = d.node
		if f <= 0.0 or not is_instance_valid(dc):
			if is_instance_valid(dc):
				_drop(dc)
			live.remove_at(k)
			continue
		dc.modulate = Color(1, 1, 1, f)
		if float(d.glow_s) > 0.0:
			var g := clampf(1.0 - t / float(d.glow_s), 0.0, 1.0)
			dc.emission_energy = 2.0 * g * g * f * f
		k += 1


func count() -> int:
	return live.size()


func clear() -> void:
	for d: Dictionary in live:
		if is_instance_valid(d.node):
			_drop(d.node)
	live.clear()
	for sigil in _scars:
		if is_instance_valid(sigil):
			_drop(sigil)
	_scars.clear()


func _drop(n: Node) -> void:
	if n.is_inside_tree():
		n.queue_free()
	else:
		n.free()


# ------------------------------------------------------------------------------------------------ the textures

static func texture(kind: String, variant: int, emission: bool) -> ImageTexture:
	var key := "%s:%d:%s" % [kind, variant, "e" if emission else "a"]
	if _tex.has(key):
		return _tex[key]
	var imgs := paint(kind, variant)
	_tex["%s:%d:a" % [kind, variant]] = ImageTexture.create_from_image(imgs[0])
	_tex["%s:%d:e" % [kind, variant]] = ImageTexture.create_from_image(imgs[1])
	return _tex[key]


## [albedo Image, emission Image] of a kind's variant: painted on a grid of cells (2 px each), deterministic.
static func paint(kind: String, variant: int) -> Array:
	var px := VfxData.i("vfx.decal.texture_px")
	var cells := px / 2
	var info: Dictionary = VfxData.dict("vfx.decal.kinds")[kind]
	var base := Color.html(String(info.color))
	var glow := Color.html(String(info.glow))
	var r := RandomNumberGenerator.new()
	r.seed = VfxSeed.fnv("decal|%s|%d" % [kind, variant])
	var a := []        # per cell: [colour, alpha]
	var e := []        # per cell: emission colour
	a.resize(cells * cells)
	e.resize(cells * cells)
	for k in cells * cells:
		a[k] = [base, 0.0]
		e[k] = Color(0, 0, 0, 0)
	var c := float(cells) * 0.5
	match kind:
		"slash":
			# A narrow score, with exposed steel light on one lip for the first two frames.
			var slope := r.randf_range(-0.48, -0.24)
			for x in range(1, cells - 1):
				var u := (float(x) + 0.5 - c) / c
				var y := roundi(c + c * (slope * u + 0.07 * u * u))
				var i := y * cells + x
				a[i] = [base, 0.95 - 0.6 * absf(u)]
				if absf(u) < 0.72:
					a[i - cells] = [base.lightened(0.45), 0.55]
					e[i - cells] = glow
		"scorch":
			for y in cells:
				for x in cells:
					var d := Vector2(x + 0.5 - c, y + 0.5 - c).length() / c
					var n := r.randf() * 0.35
					var al := clampf(1.15 - d * 1.25 + n, 0.0, 1.0)
					a[y * cells + x] = [base.lerp(Color(0.25, 0.2, 0.17), clampf(d - 0.3, 0.0, 1.0)), snappedf(al, 0.25)]
					if d > 0.35 and d < 0.85 and r.randf() < 0.07:
						e[y * cells + x] = glow
		"wet":
			for y in cells:
				for x in cells:
					var d := Vector2(x + 0.5 - c, (y + 0.5 - c) * 1.15).length() / c
					var al := clampf(1.0 - d * 1.1 + r.randf() * 0.2, 0.0, 1.0)
					a[y * cells + x] = [base, snappedf(al * 0.6, 0.15)]
			var drips := r.randi_range(5, 9)
			for k in drips:
				var x := int(c + r.randf_range(-0.55, 0.55) * c)
				var y0 := int(c + r.randf_range(-0.1, 0.3) * c)
				var ln := r.randi_range(int(c * 0.4), int(c * 0.95))
				for y in range(y0, mini(cells, y0 + ln)):
					var fade := 1.0 - float(y - y0) / float(ln)
					a[y * cells + x] = [base, maxf(float(a[y * cells + x][1]), snappedf(0.55 * fade + 0.1, 0.15))]
		"frost":
			var stack := []
			for k in 6:
				var ang := TAU * (float(k) + r.randf() * 0.3) / 6.0
				stack.append([Vector2(c, c), Vector2(cos(ang), sin(ang)), int(c * 0.9), 0])
			while not stack.is_empty():
				var br: Array = stack.pop_back()
				var p: Vector2 = br[0]
				var dir: Vector2 = br[1]
				for s in int(br[2]):
					p += dir
					var ix := int(p.x)
					var iy := int(p.y)
					if ix < 0 or iy < 0 or ix >= cells or iy >= cells:
						break
					a[iy * cells + ix] = [base, 0.9]
					if r.randf() < 0.04:
						e[iy * cells + ix] = glow
					if int(br[3]) < 2 and r.randf() < 0.12:
						stack.append([p, dir.rotated(PI / 4.0 * (1.0 if r.randf() < 0.5 else -1.0)), int((float(br[2]) - float(s)) * 0.5), int(br[3]) + 1])
		"cracks":
			for y in cells:
				for x in cells:
					var d := Vector2(x + 0.5 - c, y + 0.5 - c).length() / c
					if d < 0.32:
						a[y * cells + x] = [base, 0.55 + r.randf() * 0.2]
			var n := r.randi_range(6, 9)
			for k in n:
				var ang := TAU * (float(k) + r.randf() * 0.5) / float(n)
				var p := Vector2(c, c)
				var dir := Vector2(cos(ang), sin(ang))
				var ln := r.randi_range(int(c * 0.6), int(c * 0.98))
				for s in ln:
					p += dir + Vector2(r.randf_range(-0.6, 0.6), r.randf_range(-0.6, 0.6))
					var ix := int(p.x)
					var iy := int(p.y)
					if ix < 0 or iy < 0 or ix >= cells or iy >= cells:
						break
					a[iy * cells + ix] = [base, 0.95]
					e[iy * cells + ix] = glow
		"warp":
			for y in cells:
				for x in cells:
					var d := Vector2(x + 0.5 - c, y + 0.5 - c).length() / c
					for rr: float in [0.3, 0.55, 0.8]:
						if absf(d - rr) < 0.05:
							a[y * cells + x] = [base, 0.7]
							if rr < 0.35:
								e[y * cells + x] = glow
					if d < 0.25:
						a[y * cells + x] = [base, maxf(float(a[y * cells + x][1]), 0.35)]
		"swept":
			for y in cells:
				for x in cells:
					var d := Vector2(x + 0.5 - c, y + 0.5 - c).length() / c
					if d > 0.72 and d < 0.95 and r.randf() < 0.7:
						a[y * cells + x] = [base.darkened(0.35), 0.55]
					elif d <= 0.72:
						a[y * cells + x] = [Color(0.55, 0.6, 0.7), 0.12]
	var ia := Image.create(px, px, false, Image.FORMAT_RGBA8)
	var ie := Image.create(px, px, false, Image.FORMAT_RGBA8)
	for y in px:
		for x in px:
			var k := (y / 2) * cells + (x / 2)
			var col: Color = a[k][0]
			ia.set_pixel(x, y, Color(col.r, col.g, col.b, float(a[k][1])))
			var ec: Color = e[k]
			ie.set_pixel(x, y, Color(ec.r, ec.g, ec.b, 1.0 if ec.a > 0.0 else 0.0))
	return [ia, ie]
