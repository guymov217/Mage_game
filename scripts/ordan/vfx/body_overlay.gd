class_name BodyOverlay
extends Node3D
## What a spell does to the SURFACE of the wizard it hits, drawn over his own voxels (bible 6.3 hit flash, 6.4 the wound's
## surface look). It rides the part it lies on (that part's transform, every frame) and never adds, removes or recolours a
## voxel: the wound itself is the real damage path's (SpellHits -> Fighter.apply_hit opens the robe onto flesh and bone;
## Fire.tick chars it; VoxelPart.frozen_until locks the joint; Matter wets it). A cube over a voxel the damage path has
## taken away is not drawn: the overlay never hides an opened wound.
## Modes (data/vfx.json "vfx.wound.<mode>"):
##   flash   the struck region lifts toward white for 2 frames, then the school's tint for 6, then it is gone
##   embers  fire: an ember edge (orange cubes, flickering) round the char ring while the real fire eats in, small flames
##   rime    ice: white stepped crystals grow over the robe from the contact (0.4 s), glints, then thaw
##   shard   ice stab: the shard stays in the body (shaded facets), then melts away
##   wet     water: the robe goes dark and glossy round the contact; dries
##   bruise  earth / telekinesis crush: the robe darkens in a dent and a bruise ring spreads (0.2 s); earth adds dust grey,
##           telekinesis a violet edge for its first frames
##   cut     air blade: a thin clean line opens across the robe onto red over 3 frames

const FPS := 60.0
const NBR := [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, -1, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]

var part: Node3D = null              # (a VoxelPart, read untyped: the pure effect suites load this with no autoloads)
var mode := "flash"
var school := "fire"
var t := 0.0
var life := 0.5
var radius := 0.3
var tint := Color.WHITE
var cfg: Dictionary = {}
var cells: Array = []              # [{i, lp: Vector3 (part-local, lifted), d: float (from the contact), c: Color, h: int}]
var nl := Vector3.UP               # the surface normal, part-local
var cl := Vector3.ZERO             # the contact, part-local
var shape: VoxelShape
var vs := 0.03                      # the part's voxel size
var seed_ := 0
var _flames: VoxelEmitter = null
var _local := Transform3D()         # shard: its transform in the part's frame
var _last_step := -1


## An overlay of `mode_` on `part_` from a hit at `at` (world) on a surface facing `n` (world), `k` the spell's size scale.
static func make(part_: Node3D, at: Vector3, n: Vector3, mode_: String, school_: String, k: float, seed__: int, aim := Vector3.FORWARD) -> BodyOverlay:
	var o := BodyOverlay.new()
	o.part = part_
	o.mode = mode_
	o.school = school_
	o.seed_ = seed__
	o.cfg = VfxData.dict("vfx.wound." + mode_)
	o.life = float(o.cfg.get("life_s", 0.5))
	o.radius = float(o.cfg.get("radius_m", 0.3)) * k
	o.name = "BodyOverlay_" + mode_
	o.top_level = true
	o.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	o.shape = VoxelShape.new()
	o.add_child(o.shape)
	var inv := part_.global_transform.affine_inverse()
	o.cl = inv * at
	o.nl = (inv.basis * n).normalized()
	o.vs = float(part_.get("vf")) * float(part_.get("part_scale"))
	var pal := VfxPalette.get_default()
	o.tint = pal.color(school_, String(o.cfg.get("tint_layer", "core")))
	if mode_ == "shard":
		var b := SpellFx._basis_fwd(inv.basis * aim)
		o._local = Transform3D(b, o.cl - (inv.basis * aim).normalized() * float(o.cfg.get("depth_m", 0.06)))
		var keep := float(SolidMatter.rule("draw.cool_keep"))   # (lit by the room like every broken piece of ice: SolidDraw)
		o.shape.set_cubes(VoxelShape.body("ice", float(o.cfg.get("size_m", 0.3)) * k, "travel", VfxSeed.rng(seed__, "shard"), pal).map(
			func(c: Array) -> Array: return SolidDraw.cooled(c, true, 1.0, keep)))
	else:
		o._gather()
	if mode_ == "embers":
		var sp := FxRecipes.specs("fire.wound", k, pal, "fire")
		if not sp.is_empty():
			o._flames = VoxelEmitter.make(FxRecipes.emitter_spec(sp[0]), VfxSeed.of(seed__, "wound"))
			o._flames.top_level = true
			o.add_child(o._flames)
			o._flames.fire()
	o._follow()
	return o


## The part's surface voxels round the contact (those with open air on the side the hit came from), nearest first.
func _gather() -> void:
	if part == null or not is_instance_valid(part):
		return
	var idx: PackedInt32Array = part.call("voxels_within", cl, radius)
	var cm: PackedInt32Array = part.call("cell_map")
	var g: Vector3i = part.get("grid")
	var pfx: PackedInt32Array = part.get("fx")
	var pfy: PackedInt32Array = part.get("fy")
	var pfz: PackedInt32Array = part.get("fz")
	var palive: PackedByteArray = part.get("alive")
	var pcolors: PackedColorArray = part.get("colors")
	# the axis the surface faces most (a cell with no living neighbour that way is on the surface)
	var ax := Vector3i.ZERO
	var an := nl.abs()
	if an.x >= an.y and an.x >= an.z:
		ax = Vector3i(signi(int(signf(nl.x))), 0, 0)
	elif an.y >= an.z:
		ax = Vector3i(0, signi(int(signf(nl.y))), 0)
	else:
		ax = Vector3i(0, 0, signi(int(signf(nl.z))))
	var r := RandomNumberGenerator.new()
	r.seed = VfxSeed.fnv("overlay|%d|%s" % [seed_, mode])
	# (A head is drawn in fine voxels, smaller than its own box: laid over the box's voxels, a bruise stood before his face as a second,
	# square one with its own eyes and teeth. It lies on the fine ones.)
	var fine: Dictionary = part.get("fine") if part.get("fine") is Dictionary else {}
	var of: Dictionary = fine.get("of", {}) if not fine.has("body") and fine.has("front") else {}
	for i: int in idx:
		if not of.is_empty() and not of.has(i):
			continue
		var x := pfx[i] + ax.x
		var y := pfy[i] + ax.y
		var z := pfz[i] + ax.z
		var open := x < 0 or y < 0 or z < 0 or x >= g.x or y >= g.y or z >= g.z
		if not open:
			var j := cm[(x * g.y + y) * g.z + z] - 1
			open = j < 0 or palive[j] == 0
		if not open and of.is_empty():
			continue
		var lp: Vector3 = part.call("local_of", i)
		var c: Color = pcolors[i] if i < pcolors.size() else Color(0.5, 0.5, 0.5)
		# (the neighbours this cell has now: when one of them is taken by the damage path, the wound has opened beside it)
		var nb := PackedInt32Array()
		for d: Vector3i in NBR:
			var nx := pfx[i] + d.x
			var ny := pfy[i] + d.y
			var nz := pfz[i] + d.z
			if nx < 0 or ny < 0 or nz < 0 or nx >= g.x or ny >= g.y or nz >= g.z:
				continue
			var jn := cm[(nx * g.y + ny) * g.z + nz] - 1
			if jn >= 0 and palive[jn] != 0:
				nb.append(jn)
		for n: int in of.get(i, []):
			var x0: Transform3D = (fine.xf as Array)[n]
			var k: float = (fine.mm as MultiMesh).mesh.get_aabb().size.x * x0.basis.x.length() / vs
			if (x0.origin - (fine.wc as Vector3)).dot(nl) > 0.0:
				cells.append({"i": i, "lp": x0.origin + nl * vs * k * float(cfg.get("lift_vox", 0.35)), "d": x0.origin.distance_to(cl), "s": k, "c": (fine.get("paint", {}) as Dictionary).get(n, (fine.own as PackedColorArray)[n]), "h": r.randi(), "nb": nb})
		if of.is_empty():
			cells.append({"i": i, "lp": lp + nl * vs * float(cfg.get("lift_vox", 0.35)), "d": lp.distance_to(cl), "s": 1.0, "c": c, "h": r.randi(), "nb": nb})
	cells.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.d) < float(b.d) or (float(a.d) == float(b.d) and int(a.i) < int(b.i)))


func _follow() -> void:
	if part == null or not is_instance_valid(part) or not part.is_inside_tree():
		return
	var gt := part.global_transform
	if mode == "shard":
		global_transform = gt * _local
	else:
		global_transform = gt
	if _flames != null:
		_flames.global_transform = Transform3D(Basis.IDENTITY, gt * cl)


## One rendered frame (`dt` s of effect time; 0 while a hitstop holds). False once spent.
func step(dt: float) -> bool:
	if part == null or not is_instance_valid(part) or (part.severed and part.missing):
		return false
	t += dt
	_follow()
	if _flames != null:
		_flames.step(dt)
		if t > float(cfg.get("flames_s", 2.0)) and _flames.emitting:
			_flames.emitting = false
	var a := t * FPS
	var step_n := int(floorf(t * VfxData.f("vfx.texture_step_hz")))
	var fade_s := float(cfg.get("fade_s", 0.3))
	var f := clampf((life - t) / maxf(fade_s, 0.001), 0.0, 1.0)
	match mode:
		"flash":
			_draw_flash(a)
			return a < float(cfg.white_frames) + float(cfg.tint_frames)
		"shard":
			var melt := clampf((t - (life - fade_s)) / fade_s, 0.0, 1.0)
			shape.scale = Vector3.ONE * maxf(0.001, 1.0 - melt)
			shape.set_fade(1.0, 1.0)
			return t < life
	if step_n != _last_step:
		_last_step = step_n
		_draw(a, step_n)
	shape.set_fade(f, 1.0)
	return t < life or (_flames != null and not _flames.finished())


func _alive(c: Dictionary) -> bool:
	var i := int(c.i)
	return i < part.alive.size() and part.alive[i] != 0 and not _edge(c)


## The cell borders the opened wound: a neighbour it had when the hit landed is gone. The overlay frames the hole and never
## paints over it (never hollow: the flesh and bone the damage path opened stay in sight).
func _edge(c: Dictionary) -> bool:
	for j: int in (c.nb as PackedInt32Array):
		if j < part.alive.size() and part.alive[j] == 0:
			return true
	return false


func _live(c: Dictionary) -> bool:
	var i := int(c.i)
	return i < part.alive.size() and part.alive[i] != 0


## Rim dropout (bible 6.3/6.4, fix round 1): solid at the contact, breaking into scattered voxels toward the rim, so a mark
## is never a filled disc or a box cut by the part's edges. `d`: the distance over the radius.
func _kept(c: Dictionary, d: float) -> bool:
	return float(int(c.h) % 100) / 100.0 <= lerpf(1.0, float(cfg.get("rim_cover", 0.25)), clampf(d, 0.0, 1.0))


func _draw_flash(a: float) -> void:
	var cubes := []
	var white := a < float(cfg.white_frames)
	if not white and school == "air":
		shape.set_cubes([])
		return
	var u := clampf((a - float(cfg.white_frames)) / float(cfg.tint_frames), 0.0, 1.0)
	var sz := vs * float(cfg.size_k)
	for c: Dictionary in cells:
		if not _alive(c):
			continue
		var d := float(c.d) / maxf(radius, 0.001)
		if not _kept(c, d):
			continue
		if white:
			# (strongest at the contact, falling off to the rim: a hit, not a white sticker)
			var fall := 1.0 - float(cfg.falloff) * d * d
			var col := (c.c as Color).lerp(Color.WHITE, float(cfg.white_lift) * fall)
			cubes.append(VoxelShape.cube(c.lp, sz * float(c.s), col, float(cfg.white_energy) * fall, 0.0))
			continue
		var rim := school == "fire" or school == "telekinesis"
		if rim and d < float(cfg.rim_from):
			continue
		var e := float(cfg.tint_energy) * (1.0 - u)
		match school:
			"water":
				cubes.append(VoxelShape.cube(c.lp, sz * float(c.s), (c.c as Color).darkened(0.45).lerp(tint, 0.25), 0.0, 1.0, 1.0))
			"earth":
				cubes.append(VoxelShape.cube(c.lp, sz * float(c.s), VfxData.col("vfx.wound.flash_dust"), 0.0, 1.0))
			_:
				cubes.append(VoxelShape.cube(c.lp, sz * float(c.s), tint, e, 0.0))
	shape.set_cubes(cubes)
	shape.set_fade(1.0, 1.0)


func _draw(a: float, step_n: int) -> void:
	var cubes := []
	var sz := vs * float(cfg.get("size_k", 1.1))
	var grow := clampf(t / maxf(float(cfg.get("grow_s", 0.2)), 0.001), 0.0, 1.0)
	var reach := radius * grow
	var pal := VfxPalette.get_default()
	match mode:
		"embers":
			# the edge of the burn: orange cubes on the ring round the char, flickering at 15 Hz
			var inner := reach * float(cfg.ring_inner)
			# (on the real hole's edge once the damage path has opened one; on a band round the contact until then)
			var rim := []
			for c: Dictionary in cells:
				if _live(c) and _edge(c):
					rim.append(c)
			for c: Dictionary in (rim if not rim.is_empty() else cells):
				if not _live(c):
					continue
				var d := float(c.d)
				if rim.is_empty() and (d > reach or d < inner or _edge(c)):
					continue
				if not rim.is_empty() and d > radius * 1.5:
					continue
				if (int(c.h) + step_n) % 3 == 0:
					continue
				var col := pal.color("fire", "body") if (int(c.h) + step_n) % 2 == 0 else pal.color("fire", "accent")
				cubes.append(VoxelShape.cube(c.lp, sz * float(c.s) * 0.7, col, float(cfg.energy), 0.0))
		"rime":
			# white crystals from the contact outward, one ring per step; some stand out (stepped spikes); glints blink
			for c: Dictionary in cells:
				if not _alive(c) or float(c.d) > reach:
					continue
				var h := int(c.h)
				# (frost, not a sticker: solid at the contact, thinning to scattered crystals at the rim, and the cloth
				# showing through where it is thin)
				var dd := float(c.d) / maxf(radius, 0.001)
				if float(h % 100) / 100.0 > lerpf(1.0, float(cfg.rim_cover), dd):
					continue
				var col := (c.c as Color).lerp(VfxData.col("vfx.wound.rime_color"), lerpf(1.0, float(cfg.rim_tint), dd))
				var e := 0.0
				if h % int(cfg.glint_every) == 0 and (h / 7 + step_n) % 4 == 0:
					col = pal.color("ice", "core")
					e = float(cfg.glint_energy)
				cubes.append(VoxelShape.cube(c.lp, sz * float(c.s), col, e, 1.0, 0.6))
				if h % int(cfg.spike_every) == 0:
					cubes.append(VoxelShape.cube(c.lp + nl * vs, sz * 0.7, pal.color("ice", "accent"), float(cfg.spike_energy), 1.0, 0.6))
		"wet":
			for c: Dictionary in cells:
				if not _alive(c) or float(c.d) > reach or not _kept(c, float(c.d) / maxf(radius, 0.001)):
					continue
				var col := (c.c as Color).darkened(float(cfg.darken)).lerp(VfxData.col("vfx.wound.wet_tint"), float(cfg.tint_k))
				cubes.append(VoxelShape.cube(c.lp, sz * float(c.s), col, 0.0, 0.0, 1.0))
		"bruise":
			for c: Dictionary in cells:
				if not _alive(c) or float(c.d) > reach:
					continue
				var d := float(c.d) / maxf(radius, 0.001)
				if not _kept(c, d):
					continue
				var col := (c.c as Color).darkened(float(cfg.darken)).lerp(VfxData.col("vfx.wound.bruise_color"), float(cfg.bruise_k) * (1.0 - d))
				var e := 0.0
				if school == "earth" and int(c.h) % int(cfg.dust_every) == 0:
					col = VfxData.col("vfx.wound.flash_dust")
				if school == "telekinesis":
					# (the telekinetic press: concentric crush rings in the dent, its own warp language, not a blot)
					var band := fmod(d * float(cfg.tk_bands), 1.0)
					if band < float(cfg.tk_band_w):
						col = col.darkened(float(cfg.tk_band_dark))
				if school == "telekinesis" and d > float(cfg.rim_from) and t < float(cfg.rim_s):
					col = pal.color("telekinesis", "body")
					e = float(cfg.rim_energy)
				cubes.append(VoxelShape.cube(c.lp, sz * float(c.s), col, e, 1.0))
		"cut":
			# a thin line across the surface through the contact, opening over its first frames onto red
			var along := nl.cross(Vector3.UP)
			if along.length() < 0.2:
				along = nl.cross(Vector3.RIGHT)
			along = along.normalized().rotated(nl, deg_to_rad(float(cfg.tilt_deg)))
			var open := clampf(a / float(cfg.open_frames), 0.0, 1.0)
			for c: Dictionary in cells:
				if not _alive(c):
					continue
				var rel := (c.lp as Vector3) - cl
				var off := absf(rel.dot(along.cross(nl).normalized()))
				var len_ := absf(rel.dot(along))
				if off > vs * float(cfg.width_vox) or len_ > radius * open:
					continue
				var col := VfxData.col("vfx.wound.cut_deep") if off < vs * 0.6 else VfxData.col("vfx.wound.cut_flesh")
				cubes.append(VoxelShape.cube(c.lp, sz * float(c.s), col, 0.0, 1.0, 0.8))
			# the gust's frayed edges: the cloth either side of the cut torn pale, ragged (every other cell)
			for c: Dictionary in cells:
				if not _alive(c):
					continue
				var rel := (c.lp as Vector3) - cl
				var off := absf(rel.dot(along.cross(nl).normalized()))
				var len_ := absf(rel.dot(along))
				if off <= vs * float(cfg.width_vox) or off > vs * (float(cfg.width_vox) + float(cfg.fray_vox)) or len_ > radius * open * 0.9:
					continue
				if int(c.h) % 2 == 0:
					continue
				cubes.append(VoxelShape.cube(c.lp, sz * float(c.s), (c.c as Color).lerp(VfxData.col("vfx.wound.fray"), float(cfg.fray_k)), 0.0, 1.0))
	shape.set_cubes(cubes)
