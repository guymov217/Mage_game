class_name AuraWrap
extends RefCounted
## The Nova's aura (bible 4.6: "an aura is the school's idle wrapped around the robe (no light beyond 0.5 m)"). Static and
## deterministic. gather() picks anchor cells on the wizard's robe surface once (by the robe's colour, on parts' outer
## faces), kept in each part's own frame so the aura rides the body as it moves, bends and falls. draw() gives the cubes of
## one 60-fps frame in WORLD space (the shape is top-level). Per school (data/vfx.json "vfx.aura.<school>"; bible 2.2 idle):
##   fire         short tongues licking up off a third of the robe cells, re-rolled at 15 Hz; embers rising
##   water        a dark glossy film running DOWN the robe in streaks with a white leading crest; drips off the hem
##   earth        stone plates with glowing seams on shoulders, chest and sleeves; blocks orbiting the waist in 90 deg steps
##   air          a twin helix of thin dashed ribbons winding hem to shoulders at 3 turns/s; dust stirred at the feet
##   ice          stepped rime crystals growing out of the robe, star glints, cold vapour sinking off the hem
##   telekinesis  thin violet ripple rings rising round the body at constant speed; three pebbles orbiting the chest
## `g`: the wrap (0..1: it climbs from the hem as it comes on, and every cube shrinks as it comes off; never a pop).

const FPS := 60.0


static func cfg(school: String) -> Dictionary:
	return VfxData.dict("vfx.aura." + school)


## Anchor cells on the robe: [[part, local position, local outward normal, height at gather (m), slot 0..1], ...].
static func gather(parts: Array, robe: Color, floor_y: float, n: int, seed_: int) -> Array:
	var au := VfxData.dict("vfx.form.nova.aura")
	var tol := float(au.robe_tol)
	var cand := []
	var centre := Vector3.ZERO
	var cn := 0
	for pv: Variant in parts:
		var p := pv as Node3D
		if p == null or not is_instance_valid(p) or not p.is_inside_tree():
			continue
		centre += p.global_position
		cn += 1
	if cn == 0:
		return []
	centre /= float(cn)
	for pv: Variant in parts:
		var p := pv as Node3D
		if p == null or not is_instance_valid(p) or not p.is_inside_tree():
			continue
		# (the part is a VoxelPart, read untyped: the pure effect suites load this with no autoloads)
		var cm: PackedInt32Array = p.call("cell_map")
		var g: Vector3i = p.get("grid")
		var pfx: PackedInt32Array = p.get("fx")
		var pfy: PackedInt32Array = p.get("fy")
		var pfz: PackedInt32Array = p.get("fz")
		var palive: PackedByteArray = p.get("alive")
		var pcolors: PackedColorArray = p.get("colors")
		var gt := p.global_transform
		var inv := gt.affine_inverse()
		for i in pfx.size():
			if palive[i] == 0 or i >= pcolors.size():
				continue
			var c: Color = pcolors[i]
			if absf(c.r - robe.r) + absf(c.g - robe.g) + absf(c.b - robe.b) > tol * 3.0:
				continue
			var lp: Vector3 = p.call("local_of", i)
			var wp := gt * lp
			var out := Vector3(wp.x - centre.x, 0.0, wp.z - centre.z)
			if out.length() < 0.01:
				continue
			out = out.normalized()
			# (on the surface: the next cell outward, in the part's own grid, is empty)
			var ol := (inv.basis * out)
			var ax := Vector3i.ZERO
			var an := ol.abs()
			if an.x >= an.y and an.x >= an.z:
				ax.x = signi(int(signf(ol.x)))
			elif an.y >= an.z:
				ax.y = signi(int(signf(ol.y)))
			else:
				ax.z = signi(int(signf(ol.z)))
			var x := pfx[i] + ax.x
			var y := pfy[i] + ax.y
			var z := pfz[i] + ax.z
			var open := x < 0 or y < 0 or z < 0 or x >= g.x or y >= g.y or z >= g.z
			if not open:
				var j := cm[(x * g.y + y) * g.z + z] - 1
				open = j < 0 or palive[j] == 0
			if open:
				cand.append([p, lp, (inv.basis * out).normalized(), wp.y - floor_y])
	if cand.is_empty():
		return []
	# An even, seeded pick over the candidates (sorted by height, so the pick covers hem to shoulders).
	cand.sort_custom(func(a: Array, b: Array) -> bool: return float(a[3]) < float(b[3]))
	var r := RandomNumberGenerator.new()
	r.seed = VfxSeed.fnv("aura|%d" % seed_)
	var out_a := []
	var stride := float(cand.size()) / float(mini(n, cand.size()))
	for k in mini(n, cand.size()):
		var idx := clampi(int(floorf((float(k) + r.randf()) * stride)), 0, cand.size() - 1)
		var c: Array = cand[idx]
		out_a.append([c[0], c[1], c[2], c[3], r.randf()])
	return out_a


## The body's axis: [centre on the floor (world), the top of the robe (m above the floor)].
static func axis(anchors: Array, floor_y: float) -> Array:
	var c := Vector3.ZERO
	var n := 0
	var top := 0.0
	for an: Array in anchors:
		var p := an[0] as Node3D
		if p == null or not is_instance_valid(p) or not p.is_inside_tree():
			continue
		var w := p.global_transform * (an[1] as Vector3)
		c += w
		top = maxf(top, w.y - floor_y)
		n += 1
	if n == 0:
		return [Vector3(0, floor_y, 0), 1.4]
	c /= float(n)
	return [Vector3(c.x, floor_y, c.z), top]


static func _rng(seed_: int, what: String, step := 0) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = VfxSeed.fnv("aura|%d|%s|%d" % [seed_, what, step])
	return r


static func _cyc(t: float, cycle: float, phase: float) -> float:
	return fposmod(t + phase * cycle, cycle)


## The aura's cubes (world space) at `a` frames since it came on; `g` the wrap (0..1), `k` the size scale.
static func draw(school: String, anchors: Array, floor_y: float, a: float, g: float, k: float, seed_: int, pal: VfxPalette = null) -> Array:
	if pal == null:
		pal = VfxPalette.get_default()
	var out := []
	if anchors.is_empty() or g <= 0.0:
		return out
	var c := cfg(school)
	var au := VfxData.dict("vfx.form.nova.aura")
	var ax := axis(anchors, floor_y)
	var base: Vector3 = ax[0]
	var top := float(ax[1])
	var ts := a / FPS
	var step := int(floorf(a / (FPS / VfxData.f("vfx.texture_step_hz"))))
	var rs := _rng(seed_, "step", step)
	var v := float(c.vox)
	var lift := float(au.lift_vox) * v
	# The anchors in the world this frame (hidden above the wrap line while it comes on).
	var pts := []
	for an: Array in anchors:
		var p := an[0] as Node3D
		if p == null or not is_instance_valid(p) or not p.is_inside_tree():
			continue
		if float(an[3]) > top * g + 0.05 and g < 1.0:
			continue
		var gt := p.global_transform
		var nw := (gt.basis * (an[2] as Vector3)).normalized()
		pts.append([gt * (an[1] as Vector3) + nw * lift, nw, float(an[4]), float(an[3])])
	var sk := clampf(g * 1.5, 0.0, 1.0)  # (cubes shrink as it comes off)
	match school:
		"fire":
			var tv: Array = c.tongue_vox
			var ramp := [[0.34, pal.color("fire", "accent"), float(c.e_base)], [0.7, pal.color("fire", "body"), float(c.e_mid)], [1.0, pal.color("fire", "edge"), float(c.e_tip)]]
			for i in pts.size():
				if i % int(c.every) != 0:
					continue
				var pt: Array = pts[i]
				var h := float(rs.randi_range(int(tv[0]), int(tv[1]))) * float(pt[2] * 0.6 + 0.5)
				var p0: Vector3 = pt[0]
				var nw: Vector3 = pt[1]
				var tip := p0 + Vector3.UP * h * v + nw * v * 0.8 + Vector3(rs.randf_range(-1, 1), 0, rs.randf_range(-1, 1)) * v * 0.6
				var n := maxi(1, int(round(h)))
				for j in n + 1:
					var s := float(j) / float(n)
					var col: Color = ramp.back()[1]
					var e := float(ramp.back()[2])
					for rp: Array in ramp:
						if s <= float(rp[0]):
							col = rp[1]
							e = float(rp[2])
							break
					out.append(VoxelShape.cube(p0.lerp(tip, s), v * sk * (1.2 - 0.6 * s), col, e, 0.0))
			var em: Dictionary = c.embers
			_rising(out, pts, em, ts, seed_, [pal.color("fire", "body"), pal.color("fire", "accent"), pal.color("fire", "edge")], float(em.e), v * 2.0 * sk, false)
		"water":
			# Streaks of film running down the robe: each anchor carries a short column that scrolls downward and wraps.
			var flow := float(c.flow_mps)
			var sl := int(c.streak_vox)
			var sh := float(c.sheen)
			for i in pts.size():
				if i % int(c.every) != 0:
					continue
				var pt: Array = pts[i]
				var p0: Vector3 = pt[0]
				var span := float(sl) * v * 3.0
				var off := fposmod(ts * flow + float(pt[2]) * span, span)
				for j in sl:
					var y := off - float(j) * v
					if y < 0.0:
						continue
					var q := p0 + Vector3.UP * (span * 0.5 - y)
					var lead := j == 0
					out.append(VoxelShape.cube(q, v * sk * (1.1 if lead else 1.0), pal.color("water", "core") if lead else pal.color("water", "body" if j % 2 == 0 else "edge"),
						float(c.e_crest) if lead else 0.0, 0.0 if lead else 1.0, 0.0 if lead else sh))
			var dr: Dictionary = c.drips
			var lows := pts.filter(func(x: Array) -> bool: return float(x[3]) < top * 0.35)
			if lows.is_empty():
				lows = pts
			for i in int(dr.n):
				var pt: Array = lows[(i * 7) % lows.size()]
				var age := _cyc(ts, float(dr.cycle_s), float(i) / float(dr.n) + float(pt[2]))
				if age > float(dr.life_s):
					continue
				var p0: Vector3 = pt[0]
				var y := p0.y + 0.5 * float(dr.g) * age * age
				if y < floor_y:
					continue
				out.append(VoxelShape.cube(Vector3(p0.x, y, p0.z), v * 1.2 * sk, pal.color("water", "body" if i % 3 else "accent"), 0.0 if i % 3 else 1.0, 1.0, sh))
		"earth":
			var pv: Array = c.plate_vox
			var np := int(c.plates)
			var shades := [pal.color("earth", "body"), pal.color("earth", "accent"), pal.color("earth", "edge")]
			var highs := pts.filter(func(x: Array) -> bool: return float(x[3]) > top * 0.45)
			if highs.is_empty():
				highs = pts
			for i in mini(np, highs.size()):
				var pt: Array = highs[(i * highs.size()) / np]
				var p0: Vector3 = pt[0]
				var nw: Vector3 = pt[1]
				var tg := Vector3(-nw.z, 0.0, nw.x).normalized()
				for x in int(pv[0]):
					for y in int(pv[1]):
						var q := p0 + tg * (float(x) - float(pv[0] - 1) * 0.5) * v + Vector3.UP * (float(y) - float(pv[1] - 1) * 0.5) * v
						out.append(VoxelShape.cube(q, v * 0.9 * sk, shades[(x + y + i) % 3], 0.0, 1.0))
				# the seam: a glowing line between the plate's rows, just proud of it
				var sv := v * 0.5
				for x in int(pv[0]) * 2:
					var q := p0 + nw * v * 0.5 + tg * (float(x) * 0.5 - float(pv[0]) * 0.5 + 0.25) * v
					out.append(VoxelShape.cube(q, sv * sk, pal.color("earth", "core"), float(c.e_seam), 0.0))
			var ob: Dictionary = c.orbit
			var turn := floorf(a / float(ob.step_frames)) * float(ob.step_frames) / FPS / float(ob.turn_s)
			for i in int(ob.n):
				var th := TAU * (turn + float(i) / float(ob.n))
				var q := base + Vector3(cos(th), 0.0, sin(th)) * float(ob.r_m) * k + Vector3.UP * float(ob.h_m) * k
				out.append(VoxelShape.cube(q, v * 2.0 * sk, shades[i % 3], 0.0, 1.0))
				out.append(VoxelShape.cube(q + Vector3.UP * v * 1.05, v * 0.5 * sk, pal.color("earth", "core"), float(c.e_seam) * 0.8, 0.0))
			var gr: Dictionary = c.grit
			for i in int(gr.n):
				var th := TAU * (turn + float(i % int(ob.n)) / float(ob.n))
				var age := _cyc(ts, float(gr.cycle_s), float(i) / float(gr.n))
				if age > float(gr.life_s):
					continue
				var q := base + Vector3(cos(th), 0.0, sin(th)) * float(ob.r_m) * k + Vector3.UP * (float(ob.h_m) * k + 0.5 * float(gr.g) * age * age - v)
				if q.y < floor_y:
					continue
				out.append(VoxelShape.cube(q, v * 0.5 * sk, shades[i % 3], 0.0, 1.0))
		"air":
			var st := int(c.strands)
			var r := float(c.r_m) * k
			var dot := float(c.dot_m)
			var h := top
			var n := int(h / dot * 2.0)
			for s in st:
				for i in n:
					var u := float(i) / float(n)
					if u * h > top * g:
						continue
					var th := TAU * (u * float(c.turns) + ts * float(c.rps) + float(s) / float(st))
					if float(VfxSeed.fnv("ah|%d|%d|%d" % [seed_, s, i / 3]) % 1000) / 1000.0 > float(c.dash):
						continue
					# (the helix hugs the robe: wider at the hem than at the shoulders)
					var rr := r + 0.12 * (1.0 - u) * k
					out.append(VoxelShape.cube(base + Vector3(cos(th) * rr, u * h, sin(th) * rr), v * sk, pal.color("air", "core" if s == 0 else "body"), float(c.e) * (0.6 + 0.4 * u), 0.0))
			var du: Dictionary = c.dust
			for i in int(du.n):
				var th := TAU * float(i) / float(du.n) + ts * float(c.rps) * 0.5
				var rr := float(du.r_m) * k * (0.8 + 0.4 * float(VfxSeed.fnv("ad|%d|%d" % [seed_, i]) % 100) / 100.0)
				out.append(VoxelShape.cube(base + Vector3(cos(th) * rr, v * 2.0 * (1.0 + sin(ts * 7.0 + float(i))), sin(th) * rr), v * 2.0 * sk, pal.color("air", "matter"), 0.0, 1.0))
		"ice":
			var cv: Array = c.crystal_vox
			for i in pts.size():
				if i % int(c.every) != 0:
					continue
				var pt: Array = pts[i]
				var p0: Vector3 = pt[0]
				var nw: Vector3 = pt[1]
				var n := int(cv[0]) + int(float(pt[2]) * float(int(cv[1]) - int(cv[0]) + 1))
				var dirs := [(nw + Vector3.UP * 0.6).normalized(), (nw - Vector3.UP * 0.3).normalized()]
				for di in dirs.size():
					var dd: Vector3 = dirs[di]
					for j in (n if di == 0 else n / 2):
						out.append(VoxelShape.cube(p0 + dd * float(j) * v, v * sk, pal.color("ice", "accent" if j > 0 else "body"), 0.0, 1.0, 0.6))
				out.append(VoxelShape.cube(p0 + nw * v * 0.2, v * sk, pal.color("ice", "edge"), 0.45, 0.0))
				if (i / int(c.every) + step) % int(c.glint_every) == 0:
					var tip := p0 + (dirs[0] as Vector3) * float(n) * v
					for d2: Vector3 in [Vector3.ZERO, Vector3.UP, Vector3.DOWN, nw.cross(Vector3.UP).normalized(), -nw.cross(Vector3.UP).normalized()]:
						out.append(VoxelShape.cube(tip + d2 * v, v * sk, pal.color("ice", "core"), float(c.e_glint), 0.0))
			var vp: Dictionary = c.vapour
			var lows := pts.filter(func(x: Array) -> bool: return float(x[3]) < top * 0.3)
			if lows.is_empty():
				lows = pts
			for i in int(vp.n):
				var pt: Array = lows[(i * 5) % lows.size()]
				var age := _cyc(ts, float(vp.cycle_s), float(i) / float(vp.n))
				if age > float(vp.life_s):
					continue
				var p0: Vector3 = pt[0]
				var q := p0 + (pt[1] as Vector3) * age * 0.12 + Vector3.UP * 0.5 * float(vp.g) * age * age
				if q.y < floor_y:
					q.y = floor_y + v
				out.append(VoxelShape.cube(q, v * 2.0 * sk * (1.0 + age), Color.html("#dff6ff") if i % 2 else pal.color("ice", "accent"), 0.0, 1.0))
		"telekinesis":
			var nr := int(c.rings)
			var cyc := float(c.cycle_s)
			var tm := float(c.top_m) * k
			for ri in nr:
				var u := fposmod(ts / cyc + float(ri) / float(nr), 1.0)
				var y := u * tm
				if y > top * g + 0.05:
					continue
				var f := sin(PI * u)
				var rr := float(c.r_m) * k + 0.1 * (1.0 - u) * k
				var n := int(TAU * rr / (v * 1.6))
				for i in n:
					var th := TAU * float(i) / float(n)
					if float(VfxSeed.fnv("ar|%d|%d|%d" % [seed_, ri, i / 2]) % 1000) / 1000.0 > float(c.dash):
						continue
					out.append(VoxelShape.cube(base + Vector3(cos(th) * rr, y, sin(th) * rr), v * sk * maxf(f, 0.35), pal.color("telekinesis", "core" if i % 4 else "body"), float(c.e_rim) * f * f, 0.0))
			var pb: Dictionary = c.pebbles
			for i in int(pb.n):
				var th := TAU * (ts * float(pb.rps) + float(i) / float(pb.n))
				var q := base + Vector3(cos(th), 0.0, sin(th)) * float(pb.r_m) * k + Vector3.UP * (float(pb.h_m) * k + 0.03 * sin(ts * 5.0 + float(i)))
				var sz := float(VfxData.arr("vfx.voxel_m")[1]) * 1.3
				out.append(VoxelShape.cube(q, sz * sk, Color.html("#857c6c") if i % 2 else Color.html("#5c574f"), 0.0, 1.0))
				out.append(VoxelShape.cube(q - Vector3.UP * (sz * 0.5 + v * 0.7), v * sk, pal.color("telekinesis", "body"), float(pb.under_e), 0.0))
	return out


## Embers that rise off the anchors in a seamless loop (each one born again every cycle, on its own phase).
static func _rising(out: Array, pts: Array, em: Dictionary, ts: float, seed_: int, cols: Array, e0: float, sz: float, matter: bool) -> void:
	if pts.is_empty():
		return
	for i in int(em.n):
		var age := _cyc(ts, float(em.cycle_s), float(i) / float(em.n))
		var life := float(em.life_s)
		if age > life:
			continue
		var pt: Array = pts[(i * 11 + VfxSeed.fnv("ae|%d" % seed_) % 7) % pts.size()]
		var up := lerpf(float((em.up as Array)[0]), float((em.up as Array)[1]), float(pt[2]))
		var p := NovaRing._ballistic(pt[0], (pt[1] as Vector3) * 0.15 + Vector3.UP * up, float(em.g), float(em.damp), age)
		var f := clampf((life - age) / (life * 0.5), 0.0, 1.0)
		out.append(VoxelShape.cube(p, sz * clampf(age * 30.0, 0.0, 1.0) * maxf(f, 0.2), cols[i % cols.size()], 0.0 if matter else e0 * f * f, 1.0 if matter else 0.0))
