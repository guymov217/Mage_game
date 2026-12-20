class_name HeroFx
extends RefCounted
## The hero layers of a Bolt's beats (bible 4.1, 2.2): crisp voxel shapes that say WHICH school at the release and at the
## impact, drawn again every 60-fps frame of their short lives (their texture re-rolls at 15 Hz; their extent moves every
## frame). They replace the flat round flash: the core flattens on the surface for a frame and the school's own shape
## takes over (fire petals that climb, water's crown of sheets, earth's glowing crack star, air's blow-out streaks, ice's
## hexagonal star and stepped frost creep, telekinesis's pressing ring). Particles (FxRecipes) add the secondaries.
## Static and deterministic: the same school, frame, size, seed and frame give the same cubes (tests compare).
## Frames: `a` = 60-fps frames since the beat (a float: slow motion draws between frames). `k`: the size scale (the
## bolt's body diameter over the medium bolt's). Every number: data/vfx.json "vfx.hero.<school>".
## Local frames:
##   release(): -Z the aim, +Y as near world up as it can be (the orb's frame)
##   impact():   +Y the surface normal; `up_l` is world up in this frame (fire climbs it, water's sheets fall away from it)

const STEP_HZ_KEY := "vfx.texture_step_hz"


static func _h(school: String) -> Dictionary:
	return VfxData.dict("vfx.hero." + school)


## How long (60-fps frames) a hero layer lives: after this it is gone (its fade has reached 0 on the way).
static func life(school: String, beat: String) -> float:
	var h := _h(school)
	var l: Dictionary = h.get("life", {})
	return float(l.get(beat, 12))


## The fade of a hero layer at frame `a` (C1: the caller squares it for energy): full until `hold`, then falling to 0 at
## its life, never faster than the cap per frame (vfx.fade_max_drop of its peak).
static func fade(school: String, beat: String, a: float) -> float:
	var h := _h(school)
	var holds: Dictionary = h.get("hold", {})
	var hold := float(holds.get(beat, 4))
	var end := life(school, beat)
	if a <= hold:
		return 1.0
	var span := maxf(end - hold, 1.0 / VfxData.f("vfx.fade_max_drop"))
	return clampf(1.0 - (a - hold) / span, 0.0, 1.0)


static func _rng(seed_: int, step: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = VfxSeed.fnv("hero|%d|%d" % [seed_, step])
	return r


static func _step(a: float) -> int:
	return int(floorf(a / (VfxData.f("vfx.fps_ref") / VfxData.f(STEP_HZ_KEY))))


static func _ease_out(u: float) -> float:
	var c := clampf(u, 0.0, 1.0)
	return 1.0 - (1.0 - c) * (1.0 - c)


static func _vox(k: float) -> float:
	# (the hero's cell: M at medium and up, S for a small or crumbled cast; never anti-aliased)
	var vm: Array = VfxData.arr("vfx.voxel_m")
	return float(vm[1]) if k >= 0.8 else float(vm[0])


## A thick stepped line of cubes from `a0` to `b0` (local), `w` cells across (in the plane spanned with `across`), colour and
## emission by the fraction along (0 at a0): `ramp` = [[until, colour, emit], ...].
static func _strip(out: Array, a0: Vector3, b0: Vector3, v: float, w0: int, w1: int, across: Vector3, ramp: Array, bevel := 0.0) -> void:
	var len := a0.distance_to(b0)
	var n := maxi(1, int(ceil(len / v)))
	var dir := (b0 - a0) / float(n)
	for c in n + 1:
		var s := float(c) / float(n)
		var w := maxi(1, int(round(lerpf(float(w0), float(w1), s))))
		var col: Color = (ramp.back() as Array)[1]
		var e := float((ramp.back() as Array)[2])
		for r: Array in ramp:
			if s <= float(r[0]):
				col = r[1]
				e = float(r[2])
				break
		var p := a0 + dir * float(c)
		for j in w:
			var q := p + across * (float(j) - float(w - 1) * 0.5) * v
			out.append(VoxelShape.cube(q.snapped(Vector3.ONE * v * 0.5), v, col, e, bevel))


## A flat disc of cells in the local XZ plane (the surface), `r` m, lifted `lift` along +Y.
static func _disc(out: Array, r: float, v: float, col: Color, e: float, lift: float, ring_only := false) -> void:
	var n := int(ceil(r / v))
	for i in range(-n, n + 1):
		for j in range(-n, n + 1):
			var d := Vector2(i, j).length() * v
			if d > r:
				continue
			if ring_only and d < r - v * 1.2:
				continue
			out.append(VoxelShape.cube(Vector3(float(i) * v, lift, float(j) * v), v, col, e, 0.0))


## The tangent in the surface plane that points up the surface (world up projected), or ZERO on a floor or a ceiling.
static func _climb(up_l: Vector3) -> Vector3:
	var t := Vector3(up_l.x, 0.0, up_l.z)
	return t.normalized() if t.length() > 0.3 else Vector3.ZERO


# ------------------------------------------------------------------------------------------------ release (frame N)

## The school's release burst at the wand: `a` frames after N, local -Z = the aim.
static func release(school: String, a: float, k: float, seed_: int, pal: VfxPalette = null) -> Array:
	if pal == null:
		pal = VfxPalette.get_default()
	var out := []
	var h := _h(school)
	var rel: Dictionary = h.get("release", {})
	if rel.is_empty():
		return out
	var v := float(VfxData.arr("vfx.voxel_m")[0]) if k < 1.3 else _vox(k)
	var r0 := _rng(seed_, 0)
	var rs := _rng(seed_, _step(a) + 1)
	match school:
		"blades":
			# The leading edge sweeps out of the wand, opening into the travelling crescent.
			var grow := _ease_out(a / float(rel.grow_frames))
			var r := float(rel.radius_m) * k * lerpf(0.45, 1.0, grow)
			var arc := deg_to_rad(float(rel.sweep_deg))
			var turn := deg_to_rad(float(rel.turn_deg)) * grow + r0.randf_range(-0.3, 0.3)
			var n := maxi(4, ceili(arc * r / v))
			for i in n:
				var u := float(i) / float(n - 1)
				var angle := turn - arc * (1.0 - u)
				var p := Vector3(cos(angle), sin(angle), -0.6 * u) * r
				var c := pal.color("blades", "edge" if i == n - 1 else "core")
				out.append(VoxelShape.cube(p, v, c, float(rel.e) * lerpf(0.38, 1.0, u), 0.0))
		"fire":
			# Tongues burst out round the tip (perpendicular to the aim) and curl UP; a short forward lick along the aim.
			var n := int(rel.tongues)
			var grow := _ease_out(a / float(rel.grow_frames))
			var curl := maxf(0.0, a - float(rel.grow_frames)) * float(rel.curl_m_per_frame)
			for i in n:
				var ang := TAU * (float(i) + r0.randf() * 0.4) / float(n)
				var d := Vector3(cos(ang), sin(ang), 0.0)
				var L := float(rel.len_m) * k * grow * r0.randf_range(0.7, 1.2)
				var tip := d * L + Vector3.UP * (curl + L * 0.35) + Vector3(0, 0, -L * 0.2) + Vector3(rs.randf_range(-1, 1), 0, 0) * v
				_strip(out, d * v, tip, v, 2, 1, Vector3(-d.y, d.x, 0.0),
					[[0.3, pal.color("fire", "accent"), float(rel.e_base)], [0.7, pal.color("fire", "body"), float(rel.e_mid)], [1.0, pal.color("fire", "edge"), float(rel.e_tip)]])
			var fl := float(rel.lick_m) * k * grow
			if fl > v:
				_strip(out, Vector3.ZERO, Vector3(0, 0.02 + curl, -fl), v, 3, 1, Vector3.RIGHT,
					[[0.35, pal.color("fire", "core"), float(rel.e_base) * 1.4], [0.75, pal.color("fire", "body"), float(rel.e_mid)], [1.0, pal.color("fire", "edge"), float(rel.e_tip)]])
		"water":
			# A cup: a crest-white lip opening forward, a dark heavy sheet under it that sags (water is heavy).
			var grow := _ease_out(a / float(rel.grow_frames))
			var rad := (float(rel.lip_r0_m) + float(rel.lip_r1_m) * grow) * k
			var z := -float(rel.push_m) * grow
			var sag := 0.5 * 9.8 * pow(a / 60.0, 2.0)
			var n := int(TAU * rad / v)
			for i in n:
				var ang := TAU * float(i) / float(n)
				var p := Vector3(cos(ang) * rad, sin(ang) * rad - sag * (0.5 - 0.5 * sin(ang)), z)
				out.append(VoxelShape.cube(p.snapped(Vector3.ONE * v * 0.5), v, pal.color("water", "core"), float(rel.e_lip), 0.0))
				if sin(ang) < 0.2 and rs.randf() < 0.8:
					var q := Vector3(cos(ang) * rad * 0.7, sin(ang) * rad * 0.7 - sag, z * 0.6)
					out.append(VoxelShape.cube(q.snapped(Vector3.ONE * v * 0.5), v * 1.2, pal.color("water", "body"), float(rel.e_body), 1.0))
		"earth":
			# No ring: the seams flash as a cross at the tip for 2 frames, grit kicks out (the recipe's dust puff and chunks).
			if a < float(rel.flash_frames):
				var L := float(rel.cross_m) * k
				for d: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN]:
					_strip(out, Vector3.ZERO, d * L, v, 2, 1, Vector3(0, 0, 1), [[1.0, pal.color("earth", "core"), float(rel.e_seam)]])
		"air":
			# Forward streaks round an empty middle, racing ahead of the body.
			var n := int(rel.streaks)
			for i in n:
				var ang := TAU * (float(i) + r0.randf() * 0.5) / float(n)
				var rad := float(rel.radius_m) * k * r0.randf_range(0.7, 1.2)
				var z0 := -float(rel.speed_m_per_frame) * a * r0.randf_range(0.8, 1.2)
				var L := float(rel.len_m) * k
				var base := Vector3(cos(ang) * rad, sin(ang) * rad, z0)
				_strip(out, base, base + Vector3(0, 0, -L), v, 1, 1, Vector3.RIGHT,
					[[0.25, pal.color("air", "core"), float(rel.e_line) * 1.3], [1.0, pal.color("air", "body"), float(rel.e_line)]])
		"ice":
			# Six small facet shards fly out flat round the tip and hang (ice is still); a 4-point star at the centre.
			var n := int(rel.shards)
			var out_m := float(rel.out_m_per_frame) * minf(a, float(rel.grow_frames)) * k
			for i in n:
				var ang := TAU * (float(i) + 0.5) / float(n)
				var d := Vector3(cos(ang), sin(ang), 0.0)
				var c := d * (float(rel.r0_m) * k + out_m)
				var L := float(rel.shard_m) * k
				_strip(out, c, c + d * L, v, 2, 1, Vector3(-d.y, d.x, 0),
					[[0.5, pal.color("ice", "accent"), float(rel.e_facet)], [1.0, pal.color("ice", "core"), float(rel.e_glint)]])
			if a < float(rel.star_frames):
				var L := float(rel.star_m) * k
				for d: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN]:
					_strip(out, Vector3.ZERO, d * L, v, 1, 1, Vector3(0, 0, 1), [[1.0, pal.color("ice", "core"), float(rel.e_glint)]])
		"telekinesis":
			# The lens punches: a dark heart (unlit matter) with a bright rim that shrinks into the body as it leaves.
			var u := clampf(a / float(rel.grow_frames), 0.0, 1.0)
			var rad := lerpf(float(rel.r0_m), float(rel.r1_m), u) * k
			var n := maxi(8, int(TAU * rad / v))
			for i in n:
				var ang := TAU * float(i) / float(n)
				out.append(VoxelShape.cube(Vector3(cos(ang), sin(ang), 0) * rad, v, pal.color("telekinesis", "core"), float(rel.e_rim), 0.0))
				if i % 2 == 0:
					out.append(VoxelShape.cube(Vector3(cos(ang), sin(ang), 0.05) * rad * 0.8, v, pal.color("telekinesis", "edge"), 0.0, 1.0))
	return out


# ------------------------------------------------------------------------------------------------ impact (frame I)

## The school's impact burst `a` frames after I, local +Y = the surface normal, `up_l` = world up in that frame.
## `surface`: "body" draws the same shapes smaller and lifted (they splash on cloth, not stone).
static func impact(school: String, a: float, k: float, seed_: int, up_l: Vector3, pal: VfxPalette = null, surface := "stone") -> Array:
	if pal == null:
		pal = VfxPalette.get_default()
	var out := []
	var h := _h(school)
	var imp: Dictionary = h.get("impact", {})
	if imp.is_empty():
		return out
	var v := _vox(k)
	var r0 := _rng(seed_, 0)
	var rs := _rng(seed_, _step(a) + 1)
	var climb := _climb(up_l)
	var lift := v * 0.5
	# The core: flattened on the surface for its peak frame I and the next (C4: the punctuation is allowed to cut in).
	var cf: Array = imp.get("core", [0, 0])
	if imp.has("core") and a >= 0.0 and a < float(cf[0]):
		var e := float(cf[1]) * pow(0.5, a)
		_disc(out, float(imp.core_m) * k, v, pal.color(school, "core"), e, lift)
	match school:
		"blades":
			# A single raking cut in the surface plane. The reflection crosses it for two frames,
			# then only the incision remains, including on a surface moving with the victim.
			var angle := r0.randf_range(-0.88, -0.43)
			var along := Vector3(cos(angle), 0.0, sin(angle))
			var across := Vector3(-along.z, 0.0, along.x)
			var centre := Vector3.UP * float(imp.lift_m)
			var reach := float(imp.half_m) * k
			var progress := _ease_out(a / float(imp.grow_frames))
			var tip := centre + along * reach * lerpf(0.15, 1.0, progress)
			var cell := VfxData.at("vfx.voxel_m", 0)
			var e := float(imp.e)
			_strip(out, centre - along * reach, tip, cell, 1, 1, across,
				[[0.74, pal.color("blades", "core"), e], [1.0, pal.color("blades", "edge"), e]])
			if a < float(imp.glint_frames):
				var flash := across * float(imp.glint_m) * k
				_strip(out, tip - flash, tip + flash, cell, 1, 1, along,
					[[1.0, pal.color("blades", "edge"), float(imp.glint_e)]])
		"fire":
			# 7-9 petals splash out along the surface and bend up it (on a floor they rise into a short column), re-rolled at
			# 15 Hz; after their hold they climb away and thin out.
			var n := r0.randi_range(int((imp.petals as Array)[0]), int((imp.petals as Array)[1]))
			var grow := _ease_out(a / float(imp.grow_frames))
			var rise := maxf(0.0, a - float(imp.climb_after)) * float(imp.climb_m_per_frame)
			var cdir := climb if climb != Vector3.ZERO else Vector3.UP
			for i in n:
				var ang := TAU * (float(i) + r0.randf() * 0.5) / float(n)
				var d := Vector3(cos(ang), 0.0, sin(ang))
				var L := float(imp.len_m) * k * grow * r0.randf_range(0.7, 1.25)
				var bend := float(imp.bend) * grow
				var tip := d * L + cdir * (L * bend + rise) + Vector3.UP * (lift + L * float(imp.lift_k))
				tip += Vector3(rs.randf_range(-1, 1), 0, rs.randf_range(-1, 1)) * v
				var base := d * v * 1.5 + cdir * rise * 0.5 + Vector3.UP * lift
				_strip(out, base, tip, v, int(imp.width_vox), 1, Vector3(-d.z, 0, d.x),
					[[0.3, pal.color("fire", "accent"), float(imp.e_base)], [0.7, pal.color("fire", "body"), float(imp.e_mid)], [1.0, pal.color("fire", "edge"), float(imp.e_tip)]])
			# A tongue column at the centre (rising on any surface).
			var ch := float(imp.column_m) * k * grow
			if ch > v:
				_strip(out, Vector3.UP * lift, Vector3.UP * (lift + ch * 0.3) + cdir * (ch + rise), v, 3, 1, Vector3.RIGHT if climb == Vector3.ZERO else Vector3(-cdir.z, 0, cdir.x),
					[[0.25, pal.color("fire", "core"), float(imp.e_base) * 1.3], [0.6, pal.color("fire", "body"), float(imp.e_mid)], [1.0, pal.color("fire", "edge"), float(imp.e_tip)]])
		"water":
			# A crown splash: two heavy sheets fan sideways with white leading edges and sag under gravity, then tear.
			var side := Vector3(-climb.z, 0, climb.x) if climb != Vector3.ZERO else Vector3.RIGHT
			var down := -up_l.normalized()
			var grow := _ease_out(a / float(imp.grow_frames))
			var reach := float(imp.sheet_m) * k * grow
			var sag := 0.5 * 9.8 * pow(a / 60.0, 2.0)
			var tear := clampf((a - float(imp.tear_after)) / maxf(float(imp.tear_frames), 1.0), 0.0, 1.0)
			var cols := int(imp.columns)
			var el := deg_to_rad(float(imp.elevation_deg))
			for s in 2:
				var sd := side * (1.0 if s == 0 else -1.0)
				for c in cols:
					var ang := deg_to_rad(float(imp.fan_deg)) * ((float(c) + 0.5) / float(cols) - 0.5)
					var dir := sd.rotated(Vector3.UP, ang)
					var od := (dir * cos(el) + Vector3.UP * sin(el)).normalized()
					var n := maxi(1, int(reach / v))
					for j in n + 1:
						var rr := float(j) * v
						var u := rr / maxf(reach, 0.001)
						if tear > 0.0 and VfxSeed.fnv("w|%d|%d|%d|%d" % [seed_, s, c, j]) % 1000 < int(tear * 1000.0):
							continue
						var p := od * rr + down * sag * u + Vector3.UP * lift
						var lead := j >= n - 1
						if lead:
							# (the crest breaks into drops: a ragged edge, some drops flung a cell or two past it)
							var hh := VfxSeed.fnv("wl|%d|%d|%d" % [seed_, s, c])
							if hh % 2 == 0:
								out.append(VoxelShape.cube(p.snapped(Vector3.ONE * v * 0.5), v, pal.color("water", "core") if hh % 3 == 0 else pal.color("water", "accent"), float(imp.e_crest), 0.0))
							var fly := float(1 + hh % 3) * v * (0.5 + grow)
							var q := p + od * fly + down * sag * 0.3
							out.append(VoxelShape.cube(q.snapped(Vector3.ONE * v * 0.5), v * float(imp.drop_k), pal.color("water", "accent") if hh % 2 == 0 else pal.color("water", "core"), float(imp.e_crest) * 0.7, 0.0))
						else:
							out.append(VoxelShape.cube(p.snapped(Vector3.ONE * v * 0.5), v, pal.color("water", "body") if u > 0.35 else pal.color("water", "edge"), float(imp.e_body), 1.0))
			# The flat splat: a dark disc with a white rim, spreading for its first frames.
			if a < float(imp.splat_frames):
				var rr := (float(imp.splat_r0_m) + float(imp.splat_grow_m) * a) * k
				_disc(out, rr, v, pal.color("water", "body"), float(imp.e_body), lift * 0.5)
				# (never a clean white ring: a broken lip of drops at uneven radii, re-rolled at 15 Hz)
				var nr := maxi(8, int(TAU * (rr + v) / v))
				for i in nr:
					if rs.randf() < float(imp.rim_gap):
						continue
					var ang := TAU * (float(i) + rs.randf() * 0.5) / float(nr)
					var rad := rr + v * (1.0 + rs.randf() * float(imp.rim_jitter_vox))
					out.append(VoxelShape.cube(Vector3(cos(ang) * rad, lift + rs.randf() * v, sin(ang) * rad).snapped(Vector3.ONE * v * 0.5), v * (0.5 if rs.randf() < 0.5 else 1.0),
						pal.color("water", "core") if rs.randf() < 0.6 else pal.color("water", "accent"), float(imp.e_crest) * 0.7, 0.0))
		"earth":
			# The seams flash once as a stepped crack star along the surface (2 frames bright), then die to dark cracks.
			var n := r0.randi_range(int((imp.cracks as Array)[0]), int((imp.cracks as Array)[1]))
			var bright := float(imp.e_seam) * (1.0 if a < float(imp.flash_frames) else maxf(0.0, 1.0 - (a - float(imp.flash_frames)) / float(imp.die_frames)))
			for i in n:
				var ang := TAU * (float(i) + r0.randf() * 0.6) / float(n)
				var d := Vector3(cos(ang), 0, sin(ang))
				var p := d * v
				var L := float(imp.crack_m) * k * r0.randf_range(0.6, 1.2)
				var walked := 0.0
				while walked < L:
					var seg := float(r0.randi_range(2, 3)) * v
					var turn := deg_to_rad(45.0) * float(r0.randi_range(-1, 1))
					d = d.rotated(Vector3.UP, turn * 0.5)
					var q := p + d * seg
					_strip(out, p + Vector3.UP * lift * 0.4, q + Vector3.UP * lift * 0.4, v * 0.6, 1, 1, Vector3.RIGHT,
						[[1.0, pal.color("earth", "core") if bright > 0.05 else pal.color("earth", "edge"), bright]])
					p = q
					walked += seg
			# The block itself breaks on the surface: a ring of heavy blocks for the first frames (the recipe throws the rest).
			if a < float(imp.blocks_frames):
				var rr := float(imp.blocks_r_m) * k * (1.0 + a * 0.15)
				var nb := 8
				for i in nb:
					var ang := TAU * (float(i) + r0.randf() * 0.5) / float(nb)
					var c: Color = [pal.color("earth", "body"), pal.color("earth", "accent"), pal.color("earth", "edge")][i % 3]
					out.append(VoxelShape.cube(Vector3(cos(ang) * rr, lift + v, sin(ang) * rr), v * 2.0, c, 0.0, 1.0))
		"air":
			# Radial blow-out streaks racing along the surface at the ring speed (air pushes; it does not glow).
			var n := int(imp.streaks)
			var spd := float(imp.speed_m_per_frame) * k
			for i in n:
				var ang := TAU * (float(i) + r0.randf() * 0.6) / float(n)
				var d := Vector3(cos(ang), 0, sin(ang))
				var r := float(imp.r0_m) * k + spd * a * r0.randf_range(0.8, 1.2)
				var L := float(imp.len_m) * k * r0.randf_range(0.7, 1.3)
				# (each streak curls as it goes: the gust turns, so the burst reads as a swirl, never as a reticle's ticks)
				# (in two bends, so a streak reads as a curl and never as a straight stick)
				var dm := d.rotated(Vector3.UP, deg_to_rad(float(imp.swirl_deg)) * 0.5)
				var d2 := d.rotated(Vector3.UP, deg_to_rad(float(imp.swirl_deg)))
				var pm := dm * (r + L * 0.5) + Vector3.UP * lift
				_strip(out, d * r + Vector3.UP * lift, pm, v * 0.5, 1, 1, Vector3(-d.z, 0, d.x),
					[[0.4, pal.color("air", "core"), float(imp.e_line) * 1.3], [1.0, pal.color("air", "body"), float(imp.e_line)]])
				_strip(out, pm, d2 * (r + L) + Vector3.UP * lift, v * 0.5, 1, 1, Vector3(-dm.z, 0, dm.x),
					[[1.0, pal.color("air", "body"), float(imp.e_line) * 0.7]])
		"ice":
			# A hexagonal star flash, then frost creep: 5 branches grow one 0.12 m segment every 4 frames (4 segments),
			# branching at +-45 deg, with glints on their tips that flash for 6 frames.
			if a < float(imp.star_frames):
				var L := float(imp.star_m) * k
				for i in 6:
					var ang := TAU * float(i) / 6.0
					_strip(out, Vector3.UP * lift, Vector3(cos(ang) * L, lift, sin(ang) * L), v * 0.5, 2, 1, Vector3(-sin(ang), 0, cos(ang)),
						[[0.4, pal.color("ice", "core"), float(imp.e_glint)], [1.0, pal.color("ice", "accent"), float(imp.e_facet) * 2.0]])
			var segs := mini(int(imp.segments), 1 + int(floorf(a / float(imp.segment_frames))))
			var sv := v * 0.5
			for b in int(imp.branches):
				var ang := TAU * (float(b) + r0.randf() * 0.4) / float(imp.branches)
				var d := Vector3(cos(ang), 0, sin(ang))
				var p := d * float(imp.r0_m) * k
				for s in segs:
					var q := p + d * float(imp.segment_m) * k
					_strip(out, p + Vector3.UP * sv * 0.5, q + Vector3.UP * sv * 0.5, sv, 2, 1, Vector3(-d.z, 0, d.x),
						[[1.0, pal.color("ice", "accent"), float(imp.e_facet)]], 1.0)
					var sd := d.rotated(Vector3.UP, deg_to_rad(45.0) * (1.0 if (s + b) % 2 == 0 else -1.0))
					_strip(out, q + Vector3.UP * sv * 0.5, q + sd * float(imp.segment_m) * k * 0.5 + Vector3.UP * sv * 0.5, sv, 1, 1, Vector3(-sd.z, 0, sd.x),
						[[1.0, pal.color("ice", "body"), float(imp.e_facet) * 0.7]], 1.0)
					p = q
					d = d.rotated(Vector3.UP, deg_to_rad(r0.randf_range(-20.0, 20.0)))
				var tip_age := a - float(segs - 1) * float(imp.segment_frames)
				if tip_age < float(imp.glint_frames):
					for dd: Vector3 in [Vector3.ZERO, Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK, Vector3.UP]:
						out.append(VoxelShape.cube(p + Vector3.UP * sv + dd * sv, sv, pal.color("ice", "core"), float(imp.e_glint), 0.0))
		"telekinesis":
			# The lens presses: a bright ring closes in on a dark heart (the press), then lets go (the ripples expand).
			var u := clampf(a / float(imp.press_frames), 0.0, 1.0)
			if u < 1.0:
				var rr := lerpf(float(imp.r0_m), float(imp.r1_m), u * u) * k
				var n := maxi(10, int(TAU * rr / (v * 0.5)))
				for i in n:
					var ang := TAU * float(i) / float(n)
					out.append(VoxelShape.cube(Vector3(cos(ang) * rr, lift, sin(ang) * rr), v * 0.5, pal.color("telekinesis", "core"), float(imp.e_rim), 0.0))
				_disc(out, rr * 0.75, v, pal.color("telekinesis", "edge").darkened(0.6), 0.0, lift * 0.5)
	if surface == "body":
		# (on cloth: smaller, and nothing reaches deep into the body's silhouette)
		var sk := float(VfxData.f("vfx.hero.body_scale"))
		for c: Array in out:
			c[0] = (c[0] as Vector3) * Vector3(sk, 1.0, sk)
	return out
