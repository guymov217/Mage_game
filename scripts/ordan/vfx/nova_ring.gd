class_name NovaRing
extends RefCounted
## The Nova's wave (bible 4.6): "a ring of the school's burst expanding along the floor from the caster at 8 m/s to its
## radius". Static and deterministic: plan() draws every seeded choice once (the ring's segments, the particles, the
## marks); draw() turns a plan into the cubes of one 60-fps frame `a` after the release N. The ring, its marks and its
## secondaries are ONE VoxelShape (one draw call): the secondaries are analytic (ballistic with damping, per bible 2.2's
## motion laws), so they cost no emitter and replay exactly in a kill cam.
## Local frame: the caster's feet at the origin, +Y up, the floor at y = 0.
## Per school (data/vfx.json "vfx.nova.<school>"; bible 2.2 + 4.2, the Burst's cone shapes turned into a ring):
##   fire         a wall of tongues leaning out and curling up, a lower row behind, embers rising, smoke, specks -> char
##   water        a heavy dark wave with a white crest curling outward; it breaks into drops from 60% of its radius
##   earth        the floor heaves: stone blocks jut up at the front and settle behind it, the seam glowing under them
##   air          three stacked thin pressure rings, radial blow-out streaks, the floor's dust blown out to the rim
##   ice          a crown of two-tone shards bursts from the floor; inner shards shatter, the last crown stands, frost creeps
##   telekinesis  a lens wave: a bright rim, the floor darkened inside it, ripples at 3 m/s, stones lifted and hung
## Fades are by size (cubes shrink away; C4) and by energy for the emissive (C1: energy x f^2): nothing pops.

const FPS := 60.0
const BladeForms := preload("res://scripts/ordan/vfx/blade_forms.gd")


static func cfg(school: String) -> Dictionary:
	return VfxData.dict("vfx.nova." + school)


static func speed() -> float:
	return VfxData.f("vfx.form.nova.speed_mps")


## The wave's full radius for a size class and a charge (the spell's own numbers: spell.radius_m.nova x size x charge).
static func radius_of(size: int, charge := 1.0) -> float:
	return Tuning.f("spell.radius_m.nova") * float(Tuning.arr("spell.size_radius")[clampi(size, 0, 2)]) * pow(maxf(charge, 1.0), Tuning.f("spell.charge_radius_exp"))


## The front's radius `a` frames after the release: constant speed, to the full radius.
static func radius_at(a: float, r_max: float) -> float:
	return clampf(speed() * a / FPS, 0.0, r_max)


## The frame (after N) the front reaches its radius.
static func end_frame(r_max: float) -> float:
	return r_max / speed() * FPS


## The frame (after N) the wave is over: the front has died and the aftermath has shrunk away.
static func last_frame(r_max: float) -> float:
	var fr := VfxData.dict("vfx.form.nova.frames")
	return end_frame(r_max) + float(fr.front_fade) + float(fr.after)


static func _ease(u: float) -> float:
	var c := clampf(u, 0.0, 1.0)
	return 1.0 - (1.0 - c) * (1.0 - c)


static func _h(text: String) -> int:
	return VfxSeed.fnv(text)


static func _rng(seed_: int, what: String, step := 0) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = _h("nova|%d|%s|%d" % [seed_, what, step])
	return r


static func _col(c: String, school: String, pal: VfxPalette) -> Color:
	return Color.html(c) if c.begins_with("#") else pal.color(school, c)


# ------------------------------------------------------------------------------------------------ the plan

## Every seeded choice of one wave. `k`: the size scale (1 = medium); `mult`: the secondaries' count scale.
static func plan(school: String, r_max: float, k: float, mult: float, seed_: int, pal: VfxPalette = null) -> Dictionary:
	if pal == null:
		pal = VfxPalette.get_default()
	var c := cfg(school)
	var pl := {"school": school, "r_max": r_max, "k": k, "seed": seed_, "cfg": c, "pal": pal, "segs": [], "parts": [], "marks": [], "extra": []}
	# The ring's segments: fixed angles for the full radius (they spread as the ring grows; cells that meet are merged).
	var seg_m := float(c.get("seg_m", 0.2))
	var n := maxi(12, int(round(TAU * r_max / seg_m)))
	var rs := _rng(seed_, "segs")
	for i in n:
		var th := TAU * (float(i) + rs.randf_range(-0.3, 0.3)) / float(n)
		var d := Vector3(cos(th), 0.0, sin(th))
		(pl.segs as Array).append([th, d, Vector3(-d.z, 0.0, d.x), rs.randf_range(0.6, 1.2), rs.randf()])
	for pc: Dictionary in c.get("parts", []):
		_plan_parts(pl, pc, mult)
	match school:
		"fire":
			var mk: Dictionary = c.marks
			var r := _rng(seed_, "marks")
			for i in int(round(float(mk.n) * mult)):
				var rho := sqrt(r.randf_range(0.03, 1.0)) * r_max
				var th := r.randf() * TAU
				(pl.marks as Array).append([Vector3(cos(th) * rho, 0.0, sin(th) * rho), rho, r.randi_range(0, 2), r.randf()])
		"water", "air", "telekinesis":
			var mk: Dictionary = c.marks
			var r := _rng(seed_, "marks")
			for i in int(round(float(mk.n) * mult)):
				var rho := sqrt(r.randf_range(0.04, 1.0)) * r_max
				if school != "water":
					rho = r_max + float(mk.get("rim_m", mk.get("ring_m", 0.1))) * k * r.randf_range(-0.6, 1.0)
				var th := r.randf() * TAU
				(pl.marks as Array).append([Vector3(cos(th) * rho, 0.0, sin(th) * rho), rho, r.randi_range(0, 2), r.randf()])
		"earth":
			# Stepped radial cracks from the caster's feet to the rim (one crack = a walk of short straight steps).
			var ck: Dictionary = c.cracks
			var r := _rng(seed_, "cracks")
			var v := float(ck.vox)
			for i in int(ck.n):
				var th := TAU * (float(i) + r.randf_range(-0.35, 0.35)) / float(ck.n)
				var d := Vector3(cos(th), 0.0, sin(th))
				var p := d * 0.25
				while p.length() < r_max * r.randf_range(0.8, 1.02):
					var steps := r.randi_range(int((ck.seg_vox as Array)[0]), int((ck.seg_vox as Array)[1]))
					for s in steps:
						p += d * v
						(pl.marks as Array).append([p, p.length(), i, 0.0])
					d = d.rotated(Vector3.UP, deg_to_rad(float(ck.turn_deg)) * float(r.randi_range(-1, 1)))
					# (a crack never turns back toward the caster)
					var out := Vector3(p.x, 0.0, p.z).normalized()
					if d.dot(out) < 0.5:
						d = (d + out).normalized()
		"ice":
			# Frost creep: patches scattered over the disc, each a short walk of 0.12 m segments outward, forking at 45 deg.
			var fr: Dictionary = c.frost
			var r := _rng(seed_, "frost")
			for b in int(round(float(fr.patches) * mult)):
				var rho := sqrt(r.randf_range(0.02, 0.95)) * r_max
				var th := r.randf() * TAU
				var d := Vector3(cos(th), 0.0, sin(th)).rotated(Vector3.UP, deg_to_rad(r.randf_range(-35.0, 35.0)))
				var p := Vector3(cos(th), 0.0, sin(th)) * rho
				for s in int(fr.segs):
					var q := p + d * float(fr.seg_m)
					(pl.marks as Array).append([p, q, 0, rho, s])
					if s % 2 == 1:
						var fd := d.rotated(Vector3.UP, deg_to_rad(float(fr.fork_deg)) * (1.0 if (s + b) % 4 == 1 else -1.0))
						(pl.marks as Array).append([q, q + fd * float(fr.seg_m) * 0.6, 1, rho, s + 1])
					p = q
					d = d.rotated(Vector3.UP, deg_to_rad(r.randf_range(-18.0, 18.0)))
			# The shard rows: born as the front passes them; the last row (at the radius) is the crown that stands.
			var row_m := float(c.row_m)
			var rows := maxi(1, int(floor(r_max / row_m)))
			for j in rows + 1:
				var rr := r_max if j == rows else float(j + 1) * r_max / float(rows + 1)
				var ns := maxi(6, int(round(TAU * rr / (float(c.seg_m) * (1.0 if j == rows else float(c.inner_seg_k))))))
				for i in ns:
					var th := TAU * (float(i) + r.randf_range(-0.35, 0.35)) / float(ns)
					var d := Vector3(cos(th), 0.0, sin(th))
					var hr: Array = c.h_m
					var crown := j == rows
					var h := r.randf_range(float(hr[0]), float(hr[1])) * (1.0 if crown else 0.65)
					(pl.extra as Array).append([d * (rr + r.randf_range(-0.08, 0.08)), d, Vector3(-d.z, 0.0, d.x), h, crown, r.randf()])
		"telekinesis":
			var lf: Dictionary = c.lift
			var r := _rng(seed_, "lift")
			for i in int(round(float(lf.n) * mult)):
				var rho := lerpf(float((lf.rho as Array)[0]), float((lf.rho as Array)[1]), r.randf()) * r_max
				var th := r.randf() * TAU
				var mix: Array = lf.mix
				var pick := r.randf() * (float(mix[0]) + float(mix[1]) + float(mix[2]))
				var cls := 0 if pick < float(mix[0]) else (1 if pick < float(mix[0]) + float(mix[1]) else 2)
				var cols: Array = lf.colors
				(pl.extra as Array).append([Vector3(cos(th) * rho, 0.0, sin(th) * rho), rho, lerpf(float((lf.h_m as Array)[0]), float((lf.h_m as Array)[1]), r.randf()) * k,
					float(VfxData.arr("vfx.voxel_m")[cls]), Color.html(String(cols[r.randi() % cols.size()])), r.randf_range(-1.0, 1.0), r.randf()])
	return pl


## One set of analytic secondaries: [t_born (s), p0, v0, g, damping, life (s), size, colour, energy, sheen, grow, floor].
static func _plan_parts(pl: Dictionary, pc: Dictionary, mult: float) -> void:
	var r := _rng(int(pl.seed), "parts|" + String(pc.name))
	var r_max := float(pl.r_max)
	var k := float(pl.k)
	var vm: Array = VfxData.arr("vfx.voxel_m")
	var lv := VfxData.f("vfx.life_var")
	var hero := VfxData.f("vfx.hero_life_mult")
	var mix: Array = pc.mix
	var msum := float(mix[0]) + float(mix[1]) + float(mix[2])
	var cols: Array = pc.colors
	var a_end := end_frame(r_max) / FPS
	var late := float(pc.get("late", 0.0))
	for i in int(round(float(pc.n) * mult)):
		var rho := lerpf(maxf(float((pc.rho as Array)[0]), late), float((pc.rho as Array)[1]), sqrt(r.randf())) * r_max
		var th := r.randf() * TAU
		var d := Vector3(cos(th), 0.0, sin(th))
		var tg := Vector3(-d.z, 0.0, d.x)
		var tb := minf(rho, r_max) / speed() if String(pc.born) == "front" else a_end
		tb += float(pc.get("delay_f", 0)) / FPS
		var pick := r.randf() * msum
		var cls := 0 if pick < float(mix[0]) else (1 if pick < float(mix[0]) + float(mix[1]) else 2)
		var life := float(pc.life_s) * r.randf_range(1.0 - lv, 1.0 + lv) * (hero if cls == 2 else 1.0)
		var p0 := d * rho + Vector3.UP * lerpf(float((pc.h0 as Array)[0]), float((pc.h0 as Array)[1]), r.randf()) * k
		var v0 := Vector3.UP * lerpf(float((pc.up as Array)[0]), float((pc.up as Array)[1]), r.randf()) \
			+ d * lerpf(float((pc.out as Array)[0]), float((pc.out as Array)[1]), r.randf()) \
			+ tg * lerpf(float((pc.tan as Array)[0]), float((pc.tan as Array)[1]), r.randf())
		var col := _col(String(cols[r.randi() % cols.size()]), String(pl.school), pl.pal)
		(pl.parts as Array).append([tb, p0, v0 * sqrt(k), float(pc.g), float(pc.damp), life, float(vm[cls]), col,
			float(pc.get("e", 0.0)) * r.randf_range(0.8, 1.1), float(pc.get("sheen", 0.0)), float(pc.get("grow", 1.0)), bool(pc.get("floor", false)),
			float(pc.get("flicker", 0.0)), r.randf() * TAU])


# ------------------------------------------------------------------------------------------------ one frame

## The cubes of the wave `a` frames after the release: [[pos, size, colour, emit, bevel, sheen], ...] (VoxelShape.cube).
static func draw(pl: Dictionary, a: float) -> Array:
	var out := []
	var seen := {}
	var r_max := float(pl.r_max)
	var R := radius_at(a, r_max)
	var fr := VfxData.dict("vfx.form.nova.frames")
	var a_end := end_frame(r_max)
	var u := clampf((a - a_end) / float(fr.front_fade), 0.0, 1.0)
	var tail := clampf((last_frame(r_max) - a) / VfxData.f("vfx.form.nova.fade_tail_frames"), 0.0, 1.0)
	var step := int(floorf(a / (FPS / VfxData.f("vfx.texture_step_hz"))))
	var rs := _rng(int(pl.seed), "step", step)
	# (cells only meet while the ring is small: past that radius no merging is needed, and none is paid for)
	if R * TAU / float(maxi((pl.segs as Array).size(), 1)) > float((pl.cfg as Dictionary).get("vox", 0.05)) * 1.5 and String(pl.school) != "ice":
		seen[&"off"] = true
	_slam(out, pl, a)
	if u < 1.0:
		match String(pl.school):
			"blades":
				var B: Dictionary = pl.cfg
				var n := (pl.segs as Array).size()
				BladeForms.ring(out, Vector3.UP * float(B.waist_m), R, n, a * float(B.turns_s) / FPS, false, 1.0 - u, pl.pal)
			"fire":
				_fire(out, seen, pl, R, a, u, rs)
			"water":
				_water(out, seen, pl, R, a, u, rs, step)
			"earth":
				_earth(out, seen, pl, R, a, u)
			"air":
				_air(out, seen, pl, R, a, u)
			"telekinesis":
				_tk_front(out, seen, pl, R, a, u)
	match String(pl.school):
		"ice":
			_ice(out, seen, pl, R, a, u, tail)
		"telekinesis":
			_tk_after(out, pl, R, a, tail)
	_marks(out, pl, R, a, tail)
	_parts(out, pl, a, tail)
	return out


## Frame N's punctuation (C4: allowed to cut in): a flat disc of the school's core slammed on the floor at the feet,
## spreading over its frames and halving its energy every 2 frames.
static func _slam(out: Array, pl: Dictionary, a: float) -> void:
	var sl := VfxData.dict("vfx.form.nova.slam")
	var n := float(VfxData.dict("vfx.form.nova.frames").slam)
	if a >= n:
		return
	var v := float(VfxData.arr("vfx.voxel_m")[1])
	var rr := lerpf(float(sl.r0_m), float(sl.r1_m), _ease(a / n)) * float(pl.k)
	var e := float(sl.energy) * pow(0.5, a / 2.0)
	var c: Color = (pl.pal as VfxPalette).color(String(pl.school), "core")
	var m := int(ceil(rr / v))
	for i in range(-m, m + 1):
		for j in range(-m, m + 1):
			var dd := Vector2(i, j).length() * v
			if dd > rr or dd < rr - v * 2.5:
				continue
			out.append(VoxelShape.cube(Vector3(float(i) * v, v * 0.3, float(j) * v), v, c, e * (1.0 if dd > rr - v * 1.2 else 0.6), 0.0))


## A cube, merged with one already drawn in the same cell this frame (a ring of fixed segments is dense near the caster).
static func _put(out: Array, seen: Dictionary, p: Vector3, v: float, c: Color, e: float, bevel := 0.0, sheen := 0.0) -> void:
	if seen.has(&"off"):
		out.append([p, v, c, e, bevel, sheen])
		return
	var h := v * 0.5
	var key := Vector3i(roundi(p.x / h), roundi(p.y / h), roundi(p.z / h))
	if seen.has(key):
		return
	seen[key] = true
	out.append(VoxelShape.cube(Vector3(key) * h, v, c, e, bevel, sheen))


## A stepped line of cubes from a0 to b0, `w0` -> `w1` cells across (along `across`), coloured by the fraction along it:
## ramp = [[until, colour, emit], ...].
static func _strip(out: Array, seen: Dictionary, a0: Vector3, b0: Vector3, v: float, w0: int, w1: int, across: Vector3, ramp: Array, bevel := 0.0, sheen := 0.0) -> void:
	var n := maxi(1, int(ceil(a0.distance_to(b0) / v)))
	var dir := (b0 - a0) / float(n)
	for c in n + 1:
		var s := float(c) / float(n)
		var w := maxi(1, int(round(lerpf(float(w0), float(w1), s))))
		var col: Color = (ramp.back() as Array)[1]
		var e := float((ramp.back() as Array)[2])
		for rp: Array in ramp:
			if s <= float(rp[0]):
				col = rp[1]
				e = float(rp[2])
				break
		var p := a0 + dir * float(c)
		for j in w:
			_put(out, seen, p + across * (float(j) - float(w - 1) * 0.5) * v, v, col, e, bevel, sheen)


# ------------------------------------------------------------------------------------------------ the fronts

static func _fire(out: Array, seen: Dictionary, pl: Dictionary, R: float, a: float, u: float, rs: RandomNumberGenerator) -> void:
	var c: Dictionary = pl.cfg
	var pal: VfxPalette = pl.pal
	var v := float(c.vox)
	var k := float(pl.k)
	var H := float(c.h_m) * k * _ease(a / float(c.grow_frames)) * (1.0 - _ease(u))
	var lean := float(c.lean)
	var ramp := [[0.3, pal.color("fire", "accent"), float(c.e_base)], [0.7, pal.color("fire", "body"), float(c.e_mid)], [1.0, pal.color("fire", "edge"), float(c.e_tip)]]
	var ramp_hot := [[0.14, pal.color("fire", "core"), float(c.e_core)], [0.36, pal.color("fire", "accent"), float(c.e_base)], [0.72, pal.color("fire", "body"), float(c.e_mid)], [1.0, pal.color("fire", "edge"), float(c.e_tip)]]
	var r2: Dictionary = c.row2
	var segs: Array = pl.segs
	for i in segs.size():
		var s: Array = segs[i]
		var d: Vector3 = s[1]
		var tg: Vector3 = s[2]
		var jit := rs.randf_range(0.8, 1.15)
		var h := H * float(s[3]) * jit
		if h < v * 1.5:
			continue
		var hot := float(s[3]) >= float(c.core_from)
		var base := d * R + Vector3.UP * v * 0.5
		var tip := base + Vector3.UP * h + d * h * lean + tg * rs.randf_range(-1.0, 1.0) * v
		_strip(out, seen, base, tip, v, int(c.w_vox) + (1 if hot else 0), 1, tg, ramp_hot if hot else ramp)
		var R2 := R - float(r2.back_m) * k
		if i % int(r2.every) == 0 and R2 > 0.25:
			var h2 := h * float(r2.h)
			if h2 >= v * 1.5:
				var b2 := d * R2 + Vector3.UP * v * 0.5
				_strip(out, seen, b2, b2 + Vector3.UP * h2 + d * h2 * lean * 0.6, v, int(c.w_vox), 1, tg, ramp)


static func _water(out: Array, seen: Dictionary, pl: Dictionary, R: float, a: float, u: float, rs: RandomNumberGenerator, step: int) -> void:
	var c: Dictionary = pl.cfg
	var pal: VfxPalette = pl.pal
	var v := float(c.vox)
	var cv := float(c.crest_vox)
	var k := float(pl.k)
	var r_max := float(pl.r_max)
	var brk := clampf((R / r_max - float(c.break_at)) / (1.0 - float(c.break_at)), 0.0, 1.0)
	var H := float(c.h_m) * k * _ease(a / float(c.grow_frames)) * (1.0 - 0.55 * brk) * (1.0 - _ease(u))
	var cells := int(round(H / v))
	var sh := float(c.sheen)
	var sheet: Dictionary = c.sheet
	var segs: Array = pl.segs
	for i in segs.size():
		var s: Array = segs[i]
		var d: Vector3 = s[1]
		var tg: Vector3 = s[2]
		# (torn: past 60% of its radius the wave breaks; a growing share of its columns are already drops)
		if brk > 0.0 and float(_h("wt|%d|%d|%d" % [int(pl.seed), i, step / 2]) % 1000) < brk * 550.0 + u * 400.0:
			continue
		var hc := mini(cells, maxi(0, int(round(float(cells) * float(s[3])))))
		var p := d * R
		for j in hc:
			_put(out, seen, p + Vector3.UP * (float(j) + 0.5) * v, v, pal.color("water", "edge") if j == 0 else pal.color("water", "body"), 0.0, 1.0, sh)
		if hc > 0 or H > cv:
			# The crest: a white lip on top that curls outward (emissive: the dark school's bright accent, bible 2.3).
			var top := float(hc) * v
			_put(out, seen, p + Vector3.UP * (top + cv * 0.5), cv, pal.color("water", "core"), float(c.e_crest))
			_put(out, seen, p + d * cv + Vector3.UP * (top + cv * 0.25), cv, pal.color("water", "core"), float(c.e_crest) * 0.85)
			if float(s[4]) > 0.5:
				_put(out, seen, p + d * cv * 2.0 + Vector3.UP * (top - cv * 0.25), cv, pal.color("water", "accent"), float(c.e_crest) * 0.5)
		# The sheet left behind: a thin wet skin on the floor that thins out away from the front.
		var back := float(sheet.back_m) * k
		var bu := float(_h("ws|%d|%d" % [int(pl.seed), i]) % 1000) / 1000.0
		if bu < float(sheet.frac) and R > back:
			_put(out, seen, d * (R - back * bu * 2.0) + Vector3.UP * cv * 0.2, cv, pal.color("water", "body"), 0.0, 1.0, sh)


static func _earth(out: Array, seen: Dictionary, pl: Dictionary, R: float, a: float, u: float) -> void:
	var c: Dictionary = pl.cfg
	var pal: VfxPalette = pl.pal
	var v := float(c.vox)
	var k := float(pl.k)
	var g := _ease(a / float(c.grow_frames)) * (1.0 - _ease(u))
	var heave: Array = c.heave
	var shades := [pal.color("earth", "body"), pal.color("earth", "accent"), pal.color("earth", "edge")]
	var seam := pal.color("earth", "core")
	var sv := float(VfxData.arr("vfx.voxel_m")[1])
	var segs: Array = pl.segs
	for i in segs.size():
		var s: Array = segs[i]
		var d: Vector3 = s[1]
		for b in heave.size():
			var rr := R - float(b) * v * 1.1
			if rr < 0.2:
				continue
			var hc := int(round(float(heave[b]) * k * g * float(s[3])))
			if hc <= 0:
				continue
			var col: Color = shades[(i + b) % 3]
			var p := d * rr
			for j in (hc if b == 0 else 1):
				var y := (float(j if b == 0 else hc - 1) + 0.5) * v
				_put(out, seen, p + Vector3.UP * y, v * 0.92, col, 0.0, 1.0)
			# The seam glows out from under the jutting blocks at the front (and dies with the front).
			if b <= 1 and (i + b) % 2 == 0:
				_put(out, seen, d * (rr - v * 0.6) + Vector3.UP * sv * 0.3, sv, seam, float(c.e_seam) * g)


static func _air(out: Array, seen: Dictionary, pl: Dictionary, R: float, a: float, u: float) -> void:
	var c: Dictionary = pl.cfg
	var pal: VfxPalette = pl.pal
	var v := float(c.vox)
	var k := float(pl.k)
	var r_max := float(pl.r_max)
	var g := _ease(a / float(c.grow_frames))
	var thin := (1.0 - 0.45 * R / r_max) * (1.0 - u)
	var dot := float(c.dot_m)
	var rings: Array = c.rings
	for ri in rings.size():
		var rc: Dictionary = rings[ri]
		var rr := R - float(rc.back_m) * k
		if rr < 0.15:
			continue
		var y := float(rc.h_m) * k * g
		var n := int(TAU * rr / dot)
		var col := pal.color("air", "core" if ri == 0 else "body")
		for i in n:
			var th := TAU * float(i) / float(n)
			# (dashes laid along the arc length, so they stretch with the ring instead of flickering)
			var q := int(th * rr / (dot * 3.0))
			var hq := float(_h("ad|%d|%d|%d" % [int(pl.seed), ri, q]) % 1000) / 1000.0
			if hq > float(c.dash) or hq < u * float(c.dash):
				continue
			_put(out, seen, Vector3(cos(th) * rr, y, sin(th) * rr), v, col, float(c.e_ring) * thin)
	var st: Dictionary = c.streaks
	var segs: Array = pl.segs
	var every := maxi(1, int(round(float(segs.size()) / float(st.n))))
	for i in range(0, segs.size(), every):
		var s: Array = segs[i]
		var d: Vector3 = s[1]
		if float(s[4]) < u:
			continue
		var r1 := R - float(st.back_m) * k * (0.6 + float(s[4]))
		var r0 := r1 - float(st.len_m) * k * float(s[3])
		if r0 < 0.15:
			continue
		var m := int((r1 - r0) / (v * 2.0))
		for j in m:
			_put(out, seen, d * (r0 + float(j) * v * 2.0) + Vector3.UP * v * 1.2, v, pal.color("air", "body"), float(st.e) * thin * (float(j + 1) / float(m)))


static func _tk_front(out: Array, seen: Dictionary, pl: Dictionary, R: float, a: float, u: float) -> void:
	var c: Dictionary = pl.cfg
	var pal: VfxPalette = pl.pal
	var v := float(c.vox)
	var k := float(pl.k)
	var g := _ease(a / float(c.grow_frames)) * (1.0 - _ease(u))
	if R < 0.15 or g <= 0.0:
		return
	var sv := float(VfxData.arr("vfx.voxel_m")[0])
	# The rim: one bright continuous row (the lens's edge) - the brightest thing of telekinesis.
	var n := int(TAU * R / v)
	var gone := _ease(u)
	for i in n:
		var th := TAU * float(i) / float(n)
		if gone > 0.0 and float(_h("tg|%d|%d" % [int(pl.seed), i / 2]) % 1000) / 1000.0 < gone:
			continue
		_put(out, seen, Vector3(cos(th) * R, v * 0.5, sin(th) * R), v * maxf(g, 0.5), pal.color("telekinesis", "core"), float(c.e_rim) * g * g)
	# The halo ahead of it: a faint dashed ring.
	var rh := R + float(c.halo_m) * k
	var nh := int(TAU * rh / (sv * 2.0))
	for i in nh:
		var th := TAU * float(i) / float(nh)
		var hh := float(_h("th|%d|%d" % [int(pl.seed), int(th * rh / (sv * 6.0))]) % 1000) / 1000.0
		if hh > float(c.halo_dash) or hh < gone * float(c.halo_dash):
			continue
		_put(out, seen, Vector3(cos(th) * rh, sv * 0.5, sin(th) * rh), sv, pal.color("telekinesis", "body"), float(c.e_halo) * g)
	# The dark heart: the floor inside the rim pressed dark (the only school whose heart is darker than its surroundings).
	var dk: Dictionary = c.dark
	var dc := Color.html(String(dk.color))
	for row in 2:
		var rr := R - lerpf(float(dk.from_m), float(dk.to_m), float(row) / 1.0) * k
		if rr < 0.15:
			continue
		var nd := int(TAU * rr / v)
		for i in nd:
			var th := TAU * float(i) / float(nd)
			var hd := float(_h("tk|%d|%d|%d" % [int(pl.seed), row, int(th * rr / v)]) % 1000) / 1000.0
			if hd > float(dk.frac) or hd < gone * float(dk.frac):
				continue
			_put(out, seen, Vector3(cos(th) * rr, v * 0.15, sin(th) * rr), v * maxf(g, 0.5), dc, 0.0, 1.0)


## Telekinesis after the rim: ripples expanding at a constant 3 m/s, and the stones the lens pulled off the floor (they
## rise, hang with a violet underglow at g = 0, drift, then drop and lie).
static func _tk_after(out: Array, pl: Dictionary, R: float, a: float, tail: float) -> void:
	var c: Dictionary = pl.cfg
	var pal: VfxPalette = pl.pal
	var k := float(pl.k)
	var r_max := float(pl.r_max)
	var ts := a / FPS
	var sv := float(VfxData.arr("vfx.voxel_m")[0])
	var rp: Dictionary = c.ripples
	var rspd := VfxData.f("vfx.distort.ripple_speed_mps")
	for i in int(rp.n):
		var rr := rspd * (ts - float(rp.gap_s) * float(i + 1))
		if rr < 0.2 or rr > r_max:
			continue
		var f := 1.0 - rr / r_max
		var n := int(TAU * rr / (sv * 2.0))
		for j in n:
			var th := TAU * float(j) / float(n)
			if float(_h("tr|%d|%d|%d" % [int(pl.seed), i, int(th * rr / (sv * 5.0))]) % 1000) / 1000.0 > float(rp.dash):
				continue
			out.append(VoxelShape.cube(Vector3(cos(th) * rr, sv * 0.5, sin(th) * rr), sv * maxf(f, 0.4), pal.color("telekinesis", "body"), float(rp.e) * f * f, 0.0))
	var lf: Dictionary = c.lift
	for st: Array in pl.extra:
		var tb := float(st[1]) / speed()
		var age := ts - tb
		if age < 0.0:
			continue
		var p0: Vector3 = st[0]
		var h := float(st[2])
		var sz := float(st[3])
		var rise := float(lf.rise_s)
		var hang := float(lf.hang_s)
		var p := p0
		var lifted := true
		if age < rise:
			p = p0 + Vector3.UP * (sz * 0.5 + h * _ease(age / rise))
		elif age < rise + hang:
			var tg := Vector3(-p0.z, 0.0, p0.x).normalized()
			p = p0 + Vector3.UP * (sz * 0.5 + h + 0.03 * sin(TAU * 0.8 * age + float(st[6]) * TAU)) + tg * float(lf.drift) * float(st[5]) * (age - rise)
		else:
			var tg := Vector3(-p0.z, 0.0, p0.x).normalized()
			var fall := age - rise - hang
			var hp := p0 + tg * float(lf.drift) * float(st[5]) * hang
			p = hp + Vector3.UP * maxf(sz * 0.5, sz * 0.5 + h - 4.9 * fall * fall)
			lifted = p.y > sz * 0.5 + 0.001
		var shrink := tail
		out.append(VoxelShape.cube(p, sz * shrink, st[4], 0.0, 1.0))
		if lifted and age > 0.05:
			out.append(VoxelShape.cube(p - Vector3.UP * (sz * 0.5 + sv * 0.6), sv * shrink, pal.color("telekinesis", "body"), float(lf.under_e), 0.0))


## Ice: the shard rows (born as the front passes; the inner ones shatter, the crown stands then melts in steps) and the
## frost that creeps over the floor behind the front.
static func _ice(out: Array, seen: Dictionary, pl: Dictionary, R: float, a: float, u: float, tail: float) -> void:
	var c: Dictionary = pl.cfg
	var pal: VfxPalette = pl.pal
	var v := float(c.vox)
	var k := float(pl.k)
	var ts := a / FPS
	var light := pal.color("ice", "accent")
	var mid := pal.color("ice", "body")
	var edge := pal.color("ice", "edge")
	var glint := pal.color("ice", "core")
	var crown_end := end_frame(float(pl.r_max)) + float(c.crown_s) * FPS
	for sh: Array in pl.extra:
		var base: Vector3 = sh[0]
		var age := a - base.length() / speed() * FPS
		if age < 0.0:
			continue
		var crown := bool(sh[4])
		var g := _ease(age / float(c.grow_frames))
		if crown:
			# (melts in steps: one row of cells lost every melt_frames / rows)
			var m := clampf((a - crown_end) / float(c.melt_frames), 0.0, 1.0)
			g *= 1.0 - floorf(m * 5.0) / 5.0
		else:
			var sa := age - float(c.shatter_after)
			if sa >= 3.0:
				continue
			if sa > 0.0:
				g *= 1.0 - sa / 3.0
		if g <= 0.0:
			continue
		var d: Vector3 = sh[1]
		var tg: Vector3 = sh[2]
		var h := float(sh[3]) * k * g
		var n := maxi(2, int(round(h / v)))
		var axis := (Vector3.UP + d * float(c.lean)).normalized()
		for j in n:
			var w := maxi(1, int(round(float(c.w_vox) * (1.0 - float(j) / float(n)))))
			var ctr := base + axis * (float(j) + 0.5) * v
			for q in w:
				var off := (float(q) - float(w - 1) * 0.5) * v
				var col := light if j > n / 2 else mid
				var e := 0.0
				if q == w - 1 and w > 1:
					col = edge
					e = float(c.e_edge)
				_put(out, seen, ctr + tg * off, v, col, e, 1.0 if e == 0.0 else 0.0, 0.5)
		# a star glint on the tip for its first frames (and on the crown again as it stands)
		var tip := base + axis * (float(n) + 0.3) * v
		if age < float(c.glint_frames) or (crown and int(a) % 40 < 4 and float(sh[5]) > 0.6):
			var gv := v * 0.5
			for dd: Vector3 in [Vector3.ZERO, Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN]:
				out.append(VoxelShape.cube(tip + (dd.x * tg + dd.y * Vector3.UP) * gv, gv, glint, float(c.e_glint), 0.0))
	# Frost creep: each patch starts when the front passes it and grows one segment per step_frames (stepped), a glint on each new tip.
	var fr: Dictionary = c.frost
	var fv := float(fr.vox)
	var step_f := float(fr.step_frames)
	if tail <= 0.0:
		return
	for m: Array in pl.marks:
		var p: Vector3 = m[0]
		var q: Vector3 = m[1]
		var passed := a - float(m[3]) / speed() * FPS - float(m[4]) * step_f
		if passed < 0.0:
			continue
		var grow := clampf(floorf(passed / step_f + 1.0) / 2.0, 0.0, 1.0)
		var end := p.lerp(q, grow)
		var nn := maxi(1, int(ceil(p.distance_to(end) / fv)))
		for j in nn + 1:
			var x := p.lerp(end, float(j) / float(nn))
			out.append(VoxelShape.cube(x + Vector3.UP * fv * 0.35, fv * 1.4 * tail, light if int(m[2]) == 0 else mid, 0.0, 1.0, 0.7))
		if passed < float(c.glint_frames):
			out.append(VoxelShape.cube(end + Vector3.UP * fv, fv * 1.2, glint, float(c.e_glint) * 0.8, 0.0))


# ------------------------------------------------------------------------------------------------ marks and secondaries

static func _marks(out: Array, pl: Dictionary, R: float, a: float, tail: float) -> void:
	var c: Dictionary = pl.cfg
	var pal: VfxPalette = pl.pal
	var school := String(pl.school)
	var r_max := float(pl.r_max)
	var ts := a / FPS
	if tail <= 0.0:
		return
	match school:
		"fire":
			# Ember specks where the tongues passed: they glow, cool and stay as char.
			var mk: Dictionary = c.marks
			var v := float(mk.vox)
			var char_c := Color.html(String(mk.char))
			var emb := [pal.color("fire", "accent"), pal.color("fire", "body"), pal.color("fire", "edge")]
			for m: Array in pl.marks:
				var age := ts - float(m[1]) / speed()
				if age < 0.0:
					continue
				var e := float(mk.e) * exp(-age / float(mk.tau_s))
				var p: Vector3 = m[0]
				if e > 0.25:
					out.append(VoxelShape.cube(p + Vector3.UP * v * 0.25, v * (0.5 + 0.5 * float(m[3])) * tail, emb[int(m[2])], e, 0.0))
				else:
					out.append(VoxelShape.cube(p + Vector3.UP * v * 0.2, v * (0.6 + 0.6 * float(m[3])) * tail, char_c, 0.0, 1.0))
		"water":
			var mk: Dictionary = c.marks
			var v := float(mk.vox)
			for m: Array in pl.marks:
				if float(m[1]) > R:
					continue
				var p: Vector3 = m[0]
				out.append(VoxelShape.cube(p + Vector3.UP * v * 0.15, v * (0.8 + 0.8 * float(m[3])) * tail, pal.color("water", "body" if int(m[2]) > 0 else "edge"), 0.0, 1.0, float(mk.sheen)))
		"air", "telekinesis":
			# The rim: air's dust heaped where the swept disc ends; telekinesis's crush ring. Both once the front is there.
			var mk: Dictionary = c.marks
			var v := float(mk.vox)
			var a_end := end_frame(r_max)
			if a < a_end:
				return
			var g := _ease((a - a_end) / 6.0)
			for m: Array in pl.marks:
				var p: Vector3 = m[0]
				var col := Color.html(String(mk.color)) if school == "telekinesis" else ([pal.color("air", "matter"), Color.html("#6d6658"), Color.html("#5c574f")][int(m[2])] as Color)
				out.append(VoxelShape.cube(p + Vector3.UP * v * (0.2 + 0.3 * float(m[3])), v * (0.7 + 0.6 * float(m[3])) * g * tail, col, 0.0, 1.0))
		"earth":
			var ck: Dictionary = c.cracks
			var v := float(ck.vox)
			var dark := pal.color("earth", "edge").darkened(0.55)
			for m: Array in pl.marks:
				var passed := a - float(m[1]) / speed() * FPS
				if passed < 0.0:
					continue
				var p: Vector3 = m[0]
				var hot := passed < float(ck.flash_frames)
				out.append(VoxelShape.cube(p + Vector3.UP * v * 0.2, v * tail, pal.color("earth", "core") if hot else dark, float(c.e_seam) * (1.0 - passed / float(ck.flash_frames)) if hot else 0.0, 0.0 if hot else 1.0))


static func _parts(out: Array, pl: Dictionary, a: float, tail: float) -> void:
	var ts := a / FPS
	for p: Array in pl.parts:
		var age := ts - float(p[0])
		var life := float(p[5])
		if age < 0.0 or age > life:
			continue
		var pos := _ballistic(p[1], p[2], float(p[3]), float(p[4]), age)
		var sz := float(p[6])
		var u := age / life
		var s := sz * lerpf(1.0, float(p[10]), u) * clampf(age * FPS / 2.0, 0.0, 1.0) * clampf((1.0 - u) / 0.25, 0.0, 1.0) * maxf(tail, 0.0)
		if s <= 0.001:
			continue
		if bool(p[11]) and pos.y < s * 0.5:
			pos.y = s * 0.5
		var e := float(p[8])
		if e > 0.0:
			var f := clampf((1.0 - u) / 0.5, 0.0, 1.0)
			e *= f * f
			if float(p[12]) > 0.0:
				var q := floorf(age * VfxData.f("vfx.texture_step_hz"))
				e *= 1.0 + float(p[12]) * sin(q * 2.3 + float(p[13]))
		out.append(VoxelShape.cube(pos, s, p[7], e, 0.0 if e > 0.0 else 1.0, float(p[9])))


## A secondary's position `age` s after its birth: v0 decays at `c` per s while `g` (along +Y) pulls (bible 2.2's laws).
static func _ballistic(p0: Vector3, v0: Vector3, g: float, c: float, age: float) -> Vector3:
	if c <= 0.0001:
		return p0 + v0 * age + Vector3.UP * (0.5 * g * age * age)
	var e := exp(-c * age)
	var kk := (1.0 - e) / c
	return p0 + v0 * kk + Vector3.UP * (g / c * (age - kk))


## The cubes as one MultiMesh buffer (TRANSFORM_3D + colour + custom: 20 floats a cube), set in one call (the ring is
## rebuilt every frame while it moves: one buffer copy instead of three calls per cube).
static func to_buffer(cubes: Array) -> PackedFloat32Array:
	var buf := PackedFloat32Array()
	buf.resize(cubes.size() * 20)
	var o := 0
	for c: Array in cubes:
		var p: Vector3 = c[0]
		var s := float(c[1])
		var col: Color = c[2]
		buf[o] = s
		buf[o + 3] = p.x
		buf[o + 5] = s
		buf[o + 7] = p.y
		buf[o + 10] = s
		buf[o + 11] = p.z
		buf[o + 12] = col.r
		buf[o + 13] = col.g
		buf[o + 14] = col.b
		buf[o + 15] = col.a
		buf[o + 16] = float(c[3])
		buf[o + 17] = float(c[4])
		buf[o + 18] = float(c[5]) if c.size() > 5 else 0.0
		o += 20
	return buf
