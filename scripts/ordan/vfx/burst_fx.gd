class_name BurstFx
extends RefCounted
## The BURST form (bible 4.2): the short cone in front of the caster, no aim. One per SpellFx of form "burst"; SpellFx
## hands it every 60-fps frame (frame()) and its parts call back every rendered frame (the cone moves smoothly; its
## texture steps at 15 Hz).
##   Gather   N-6..N   the glyph collapses into the tip and 6-10 motes of the school spiral in from 0.25 m
##   Release  N        a white pinpoint; the cone's front reaches its full length in 8 frames (ease-out)
##   Body     N+8..14  holds 6 frames at 70%
##   Tail     N+14..50 per school; every piece shrinks away at its own moment of the tail (C4: no pops), all gone by
##                     N+50; only the decal stays (the school's decal, or its floor fan: ice frost, earth cracks)
## Per school (bible 4.2, 2.2): fire a fan of flame triangles (hot root, white core tongue, tips curling up) with licks
## standing on it, then smoke; water a continuous dark sheet with a white crest that breaks into falling foamed drops at
## 60% of its length and splashes crowns where they land; earth seamed chunks slammed down that skid along the floor in
## 90 deg steps, a dust puff along the floor and a crack fan; air 3 thin dashed rings racing out and streaks (no light,
## refraction only); ice a fan of two-tone faceted diamond shards and a frost fan; telekinesis a lens: a dark heart that
## reads first, a thin violet rim, ripples at 3 m/s, stones lifted with g = 0. The spark floor (variant "spark") is the
## same Burst at 50% size and 50% secondaries, without light.
## Draw calls (bible 6.11, the Wall's row): the gather, the pinpoint and the cone are ONE MultiMesh (`shape`); the floor
## fan is the decal layer's; the rest are the recipe's emitters (data "burst.recipe.<school>") and the struck surface's.
## Whatever stands in the cone is struck on the frame the front reaches it: the SpellFx's own target (to / surface /
## on_impact) and the cast's extra contacts, set by the caller as meta "burst_contacts" before the first frame:
##   [{at: Vector3, surface: "stone" | "wood" | "body", on_hit: Callable(fx, point, normal, J)}]
## The drawing is static and deterministic: the same school, frame, size and seed give the same cubes (tests compare).
## Local frame of the cone: origin the tip at the release, -Z the aim (levelled), +Y world up; `fl` = the floor's y.
## Every number: data/vfx_burst.json ("burst.*"), with the shared ones read from data/vfx.json and data/tuning.json
## (tests/data/test_vfx_burst.gd fails on a float literal here outside 0, 0.5, 1, 2 and the const below).

const FPS := 60.0                   # (the effect clock: frames at 60 fps, bible 4; equal to vfx.fps_ref, the suite checks)
const DATA := "res://data/vfx_burst.json"
const BladeForms := preload("res://scripts/ordan/vfx/blade_forms.gd")
const SCHOOLS := ["fire", "water", "earth", "air", "ice", "telekinesis"]

static var _table: Dictionary = {}

var fx: SpellFx
var school := "fire"
var N := 6                          # the release frame (the SpellFx's fire_f)
var P: Dictionary = {}              # the cone's parameters (see params())
var plan: Dictionary = {}
var tip := Vector3.ZERO
var basis := Basis.IDENTITY
var shape: VoxelShape = null        # the gather, the pinpoint and the cone: one MultiMesh (6.11)
var fan: VoxelShape = null          # the floor fan (ice frost, earth cracks): the decal layer (1.1)
var distort: FxDistort = null
var light := -1
var contacts: Array = []            # {at, surface, d, done, cb, main}
var events: Array = []              # {a, kind, at (local), done}
var hits := 0
var peak_cubes := 0                 # (the budget's measure: the most cubes the cone drew in one frame)
var _decal_done := false
var _released := false
var _cubes: Array = []
var solid := false                  # the cone's matter is solid pieces (SolidPieces in the scene and a matter school)
var pieces: Array = []              # SolidPieces.Piece of this cast (untyped: SolidLink)
var cut_n := 0                      # (the most cubes cut at a body in one frame: probes)
var _lands := 0


# ------------------------------------------------------------------------------------------------ data

static func _load() -> void:
	if not _table.is_empty():
		return
	var fa := FileAccess.open(DATA, FileAccess.READ)
	if fa == null:
		push_error("BurstFx: %s missing" % DATA)
		return
	var parsed: Variant = JSON.parse_string(fa.get_as_text())
	if parsed is Dictionary:
		_table = parsed


static func has(key: String) -> bool:
	_load()
	return _table.has(key)


## The value of `key` in data/vfx_burst.json. A missing key is an error, never a silent default.
static func value(key: String) -> Variant:
	_load()
	if not _table.has(key):
		push_error("BurstFx: no key '%s' in %s" % [key, DATA])
		return null
	return (_table[key] as Dictionary).get("value")


static func f(key: String) -> float:
	return float(value(key))


static func dict(key: String) -> Dictionary:
	var v: Variant = value(key)
	return v if v is Dictionary else {}


static func keys() -> Array:
	_load()
	return _table.keys().filter(func(k: String) -> bool: return not k.begins_with("_"))


static func entry(key: String) -> Dictionary:
	_load()
	return _table.get(key, {})


# ------------------------------------------------------------------------------------------------ the cone's numbers

static func frames() -> Dictionary:
	return VfxData.dict("vfx.form.burst.frames")


static func vox(i: int) -> float:
	var vm: Array = VfxData.arr("vfx.voxel_m")
	return float(vm[clampi(i, 0, vm.size() - 1)])


## The cone of a cast: L (m), half (rad), v (its voxel) and vi (S/M/L index), size (index into the per-size arrays), k (L
## over a medium cone's), spark, fl (the floor's y in the cone's frame), and the beat frames.
static func params(size: int, spark: bool, floor_dy := 0.0) -> Dictionary:
	var base := Tuning.f("spell.radius_m.burst")
	var sr: Array = Tuning.arr("spell.size_radius")
	var sp := dict("burst.spark")
	var L := base * float(sr[size]) * (float(sp.size) if spark else 1.0)
	var steps: Array = value("burst.voxel_steps_m")
	var vi := 0 if L < float(steps[0]) else (1 if L < float(steps[1]) else 2)
	var fr := frames()
	var cone: Array = VfxData.arr("vfx.form.burst.cone")
	return {"L": L, "half": deg_to_rad(float(cone[1]) * 0.5), "v": vox(vi), "vi": vi, "size": size,
		"k": L / (base * float(sr[1])), "spark": spark, "fl": floor_dy,
		"front_f": float(fr.front), "hold_f": float(fr.hold), "diss_f": float(fr.dissipate), "gather_f": float(fr.gather)}


static func end_frame(p: Dictionary) -> float:
	return float(p.front_f) + float(p.hold_f) + float(p.diss_f)


static func ease_out(u: float) -> float:
	var c := clampf(u, 0.0, 1.0)
	return 1.0 - (1.0 - c) * (1.0 - c)


## How far the front has gone `a` frames after the release.
static func front(a: float, p: Dictionary) -> float:
	if a < 0.0:
		return 0.0
	return float(p.L) * ease_out(a / float(p.front_f))


## The frame (after the release) the front reaches `d` m (INF beyond the cone).
static func reach_frame(d: float, p: Dictionary) -> float:
	if d > float(p.L):
		return INF
	var u := clampf(d / float(p.L), 0.0, 1.0)
	return (1.0 - sqrt(1.0 - u)) * float(p.front_f)


## The cone's energy envelope (C1: a fade of energy; monotonic, never more than 35% of the peak per frame): 100% while
## the front runs, stepping to the body's 70% over 2 frames, held, then down to 0 over the dissipation.
static func envelope(a: float, p: Dictionary) -> float:
	if a < 0.0:
		return 0.0
	var ff := float(p.front_f)
	var hf := float(p.hold_f)
	var body := f("burst.body_energy")
	var sf := f("burst.step_frames")
	if a < ff:
		return 1.0
	if a < ff + sf:
		return lerpf(1.0, body, (a - ff) / sf)
	if a < ff + hf:
		return body
	return body * clampf(1.0 - (a - ff - hf) / float(p.diss_f), 0.0, 1.0)


## How far into the tail (0 at N+14, 1 at N+50).
static func tail_u(a: float, p: Dictionary) -> float:
	return clampf((a - float(p.front_f) - float(p.hold_f)) / float(p.diss_f), 0.0, 1.0)


## A piece's size factor in the tail (C4): the piece `h` (0..1, its place in the order) shrinks to nothing over
## burst.dissolve_frames, its moment spread over the tail from `u0` on, so the cone thins out piece by piece and nothing
## is left at N+50.
static func keep(h: float, a: float, p: Dictionary, u0: float) -> float:
	var ou := f("burst.dissolve_frames") / float(p.diss_f)
	var us := u0 + clampf(h, 0.0, 1.0) * maxf(1.0 - u0 - ou, 0.0)
	return clampf(1.0 - (tail_u(a, p) - us) / ou, 0.0, 1.0)


## A direction in the cone: yaw `th` across it, elevation `ph` (radians); -Z is the aim.
static func dir(th: float, ph: float) -> Vector3:
	return Vector3(sin(th) * cos(ph), sin(ph), -cos(th) * cos(ph))


static func _rng(seed_: int, what: String, step := 0) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = VfxSeed.fnv("burst|%d|%s|%d" % [seed_, what, step])
	return r


static func _texture_step(a: float) -> int:
	return int(floorf(maxf(a, 0.0) / (VfxData.f("vfx.fps_ref") / VfxData.f("vfx.texture_step_hz"))))


static func _per_size(arr: Array, p: Dictionary) -> float:
	return float(arr[clampi(int(p.size), 0, arr.size() - 1)])


static func _hash01(text: String) -> float:
	return float(VfxSeed.fnv(text) & 0xffff) / float(0x10000)


static func _spread(i: int, n: int) -> float:
	# (-1..1 across a fan of n, the middles of n equal slots)
	return ((float(i) + 0.5) / float(n)) * 2.0 - 1.0


static func _rr(r: RandomNumberGenerator, pair: Array) -> float:
	return r.randf_range(float(pair[0]), float(pair[1]))


static func _dim(c: Color, k: float) -> Color:
	return Color(c.r * k, c.g * k, c.b * k, c.a)


# ------------------------------------------------------------------------------------------------ the plan (fixed at the release)

## What the cone is made of, drawn once from the seed: tongues, drops, chunks, shards, fan branches, streaks.
static func make_plan(sc: String, p: Dictionary, seed_: int) -> Dictionary:
	var r := _rng(seed_, "plan")
	var half := float(p.half)
	var L := float(p.L)
	var v := float(p.v)
	var out := {"end": end_frame(p)}
	match sc:
		"blades":
			p.L = minf(L, Tuning.f("blades.burst_reach_m"))
			out["count"] = int(Tuning.f("blades.burst_blades"))
		"fire":
			var F := dict("burst.fire")
			var n := int(_per_size(F.tongues, p))
			var tg := []
			for i in n:
				var th := half * _spread(i, n) + r.randf_range(-float(F.jitter_th), float(F.jitter_th)) * 2.0 * half / float(n)
				tg.append({"th": th, "ph": deg_to_rad(_rr(r, F.elev_deg)), "len": _rr(r, F.len),
					"roll": deg_to_rad(r.randf_range(-float(F.roll_deg), float(F.roll_deg)))})
			var lk := []
			for i in int(_per_size(F.licks, p)):
				lk.append({"t": r.randi_range(0, n - 1), "at": _rr(r, F.lick_at), "h": r.randi_range(int(F.lick_vox[0]), int(F.lick_vox[1])),
					"w": r.randi_range(int(F.lick_w_vox[0]), int(F.lick_w_vox[1]))})
			out["tongues"] = tg
			out["licks"] = lk
		"water":
			var W := dict("burst.water")
			var ds := []
			var brk := float(W.break_at) * L
			for i in int(_per_size(W.drops, p)):
				var dd := L * _rr(r, W.reach)
				ds.append({"th": half * float(W.spread_k) * r.randf_range(-1.0, 1.0), "dy": _rr(r, W.dy_k) * L,
					"D": maxf(dd, brk + v), "vox": r.randi_range(int(W.drop_vox[0]), int(W.drop_vox[1])),
					"foam": i % 2 == 0, "delay": _rr(r, W.delay_frames), "spin": r.randf() * TAU})
			out["drops"] = ds
		"earth":
			var E := dict("burst.earth")
			var n := int(_per_size(E.chunks, p))
			var cells: Array = E.cells[clampi(int(p.size), 0, (E.cells as Array).size() - 1)]
			var cv := vox(int(_per_size(E.chunk_vox, p)))
			var g := -float(E.gravity)
			var ch := []
			for i in n:
				var th := half * float(E.spread_k) * (_spread(i, n) + r.randf_range(-float(E.jitter_th), float(E.jitter_th)))
				var D := L * _rr(r, E.land)
				var Dr := maxf(L * _rr(r, E.rest), D + cv)
				var tl := _rr(r, E.land_frames)
				var hs := float(cells[1]) * cv * 0.5
				var yt := float(p.fl) + hs
				# (slammed down and forward: it lands D away tl frames after the release, then skids on to rest Dr away)
				var t := tl / FPS
				var vx := D / t
				var vy := (yt + 0.5 * g * t * t) / t
				var ts := _rr(r, E.skid_frames) / FPS
				var sh := 2.0 * (Dr - D) / ts
				var mu := sh / ts
				var removed := []
				for q in int(E.removed):
					removed.append(Vector3i(r.randi_range(0, int(cells[0]) - 1), int(cells[1]) - 1, r.randi_range(0, int(cells[2]) - 1)))
				ch.append({"th": th, "D": D, "Dr": Dr, "vx": vx, "vy": vy, "tl": tl, "sh": sh, "mu": mu, "ts": sh / mu * FPS,
					"cells": cells, "removed": removed, "seed": r.randi(), "spin": 1 if r.randf() < 0.5 else -1})
			out["chunks"] = ch
			out["fan"] = _fan_plan(dict("burst.earth").fan, p, r)
		"air":
			var A := dict("burst.air")
			var st := []
			for i in int(_per_size(A.streaks, p)):
				st.append({"th": half * r.randf_range(-float(A.streak_th_k), float(A.streak_th_k)), "ph": half * r.randf_range(-float(A.streak_ph_k), float(A.streak_ph_k)),
					"len": _rr(r, A.streak_m) * float(p.k), "spd": _rr(r, A.streak_speed), "delay": _rr(r, A.streak_delay)})
			out["streaks"] = st
		"ice":
			var I := dict("burst.ice")
			var n := int(_per_size(I.shards, p))
			var sh := []
			for i in n:
				var th := half * _spread(i, n) + r.randf_range(-float(I.jitter_th), float(I.jitter_th)) * 2.0 * half / float(n)
				var ph := deg_to_rad(_rr(r, I.elev_deg))
				var D := L * _rr(r, I.reach)
				var stuck := false
				if ph < 0.0:
					var df := (float(p.fl) + v) / sin(ph)
					if df > 0.0 and df < D:
						D = df
						stuck = true
				var s := {"th": th, "ph": ph, "D": D, "stuck": stuck, "len_k": _rr(r, I.len_jit)}
				s["drop"] = float(p.front_f) + _rr(r, I.hang_frames)
				var y0 := dir(th, ph).y * D
				s["land"] = INF if stuck else float(s.drop) + FPS * sqrt(2.0 * maxf(y0 - float(p.fl), 0.0) / -float(I.gravity))
				sh.append(s)
			out["shards"] = sh
			out["fan"] = _fan_plan(dict("burst.ice").fan, p, r)
	return out


## The branches of a floor fan (ice frost, earth cracks): each a stepped line of segments turning a little each step.
static func _fan_plan(fr: Dictionary, p: Dictionary, r: RandomNumberGenerator) -> Array:
	var half := float(p.half)
	var br := []
	var nb := int(_per_size(fr.branches, p))
	for i in nb:
		var th := half * _spread(i, nb) + r.randf_range(-float(fr.turn_deg), float(fr.turn_deg)) / float(fr.turn_deg) * half / float(nb)
		var reach := float(p.L) * _rr(r, fr.reach)
		var nseg := maxi(1, int((reach - float(fr.r0_m) * float(p.k)) / (float(fr.seg_m) * float(p.k))))
		var turns := []
		for s in nseg:
			turns.append(deg_to_rad(r.randf_range(-float(fr.turn_deg), float(fr.turn_deg))))
		br.append({"th": th, "turns": turns, "side": 1 if r.randf() < 0.5 else -1})
	return br


## The frame a water drop reaches the floor.
static func _drop_land(dp: Dictionary, p: Dictionary) -> float:
	var W := dict("burst.water")
	var y0 := float(dp.D) * tan(deg_to_rad(float(W.elev_deg))) + float(dp.dy)
	return FPS * sqrt(2.0 * maxf(y0 - float(p.fl), 0.0) / -float(W.gravity))


## The moments something lands, in cone-local positions: {a, kind ("earth_land" | "ice_shatter"), at}.
static func events_of(sc: String, p: Dictionary, pl: Dictionary) -> Array:
	var out := []
	match sc:
		"earth":
			for c: Dictionary in pl.get("chunks", []):
				out.append({"a": float(c.tl), "kind": "earth_land", "at": dir(float(c.th), 0.0) * float(c.D) + Vector3.UP * float(p.fl)})
		"ice":
			for s: Dictionary in pl.get("shards", []):
				if bool(s.stuck) or float(s.land) == INF:
					continue
				var at := dir(float(s.th), float(s.ph)) * float(s.D)
				out.append({"a": float(s.land), "kind": "ice_shatter", "at": Vector3(at.x, float(p.fl), at.z)})
	# (only the first landings get an emitter of their own: the draw-call budget)
	out.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return float(x.a) < float(y.a))
	var most := int(dict("burst.earth").land_dust_max) if sc == "earth" else int(dict("burst.ice").shatter_max)
	return out.slice(0, most)


# ------------------------------------------------------------------------------------------------ drawing

## The gather: motes spiralling into the tip in a tight cone (u = 0..1 over the gather), in the tip's frame (-Z the aim).
static func gather_cubes(sc: String, u: float, p: Dictionary, seed_: int, pal: VfxPalette = null) -> Array:
	if pal == null:
		pal = VfxPalette.get_default()
	var G := dict("burst.gather")
	var layers: Array = (G.layers as Dictionary).get(sc, [["core", 2.0]])
	var n := int(_per_size(G.motes, p))
	var r := _rng(seed_, "gather")
	var out := []
	var ui := clampf(u, 0.0, 1.0)
	var grow := clampf(ui * float(p.gather_f) / VfxData.f("vfx.pop_frames"), 0.0, 1.0)   # (C4: in over 3 frames)
	var mv := vox(int(G.vox))
	for i in n:
		var a0 := TAU * float(i) / float(n) + r.randf() * float(G.angle_jit)
		var r0 := float(G.r_m) * _rr(r, G.r_var) * sqrt(float(p.k))
		var lay: Array = layers[i % layers.size()]
		var e := float(lay[1])
		var col := pal.color(sc, String(lay[0]))
		for tr in int(G.trail) + 1:
			var uu := ui - float(tr) * float(G.trail_du)
			if uu < 0.0:
				continue
			var rad := r0 * (1.0 - uu) * (1.0 - uu)
			var ang := a0 + TAU * float(G.turns) * uu
			var z := float(G.back_m) * (1.0 - uu)
			var sz := mv * grow * (1.0 - float(G.shrink) * uu) * (1.0 - float(tr) * float(G.trail_shrink))
			out.append(VoxelShape.cube(Vector3(cos(ang) * rad, sin(ang) * rad, z), sz, col, e, 0.0 if e > 0.0 else 1.0))
	return out


## The release pinpoint at the tip (bible 4.1 / 4.2): white, full on N, half by N+2, shrinking away over its last frames.
static func pin_cubes(sc: String, a: float, size: int, spark: bool, pal: VfxPalette = null) -> Array:
	if pal == null:
		pal = VfxPalette.get_default()
	var fl: Dictionary = VfxData.dict("vfx.flash.release")
	if a < 0.0 or a >= float(fl.frames):
		return []
	var vs := vox(0)
	var k := clampf((float(fl.frames) - a) / VfxData.f("vfx.pop_frames"), 0.0, 1.0)
	var e := float(fl.energy) * pow(0.5, a / f("burst.pin_half_frames"))
	var rad := float(fl.radius_m) * (1.0 + float(fl.size_k) * float(size)) * (float(dict("burst.spark").size) if spark else 1.0)
	var out := []
	for q: Vector3 in VoxelShape.shell_cells(Vector3.ONE * rad, vs):
		out.append(VoxelShape.cube(q, vs * k, pal.color(sc, "core"), e, 0.0))
	return out


## The cone `a` frames after the release (a float: slow motion draws between frames), in the cone's frame.
static func cone_cubes(sc: String, a: float, p: Dictionary, pl: Dictionary, seed_: int, pal: VfxPalette = null) -> Array:
	if pal == null:
		pal = VfxPalette.get_default()
	if a < 0.0 or a > end_frame(p):
		return []
	match sc:
		"fire":
			return _fire(a, p, pl, seed_, pal)
		"water":
			return _water(a, p, pl, seed_, pal)
		"earth":
			return _earth(a, p, pl, seed_, pal)
		"air":
			return _air(a, p, pl, seed_, pal)
		"ice":
			return _ice(a, p, pl, seed_, pal)
		"telekinesis":
			return _tk(a, p, pl, seed_, pal)
		"blades":
			var B := dict("burst.blades")
			var n := int(pl.count)
			var L := front(a, p)
			var out := []
			for i in n:
				var th := float(p.half) * _spread(i, n)
				var axis := dir(th, 0.0)
				var bank := float(B.bank) * (-1.0 if i % 2 else 1.0)
				var across := axis.cross(Vector3.UP).rotated(axis, bank)
				var glint := fposmod(a * float(B.sweep) + float(i), float(B.cycle)) - 1.0
				var w := 2.0 * L * sin(float(p.half) / float(n)) * float(B.span)
				BladeForms.crescent(out, axis * L, across, axis, w, glint, envelope(a, p), pal)
			return out
	return []


static func _fire(a: float, p: Dictionary, pl: Dictionary, seed_: int, pal: VfxPalette) -> Array:
	var F := dict("burst.fire")
	var out := []
	var v := float(p.v)
	var snap := Vector3.ONE * v * 0.5
	var fr := front(a, p)
	var ek := envelope(a, p)
	var u0 := float(F.dissolve_from)
	var rise := float(F.rise_mps) * maxf(0.0, a - float(p.front_f)) / FPS
	var rs := _rng(seed_, "fire", _texture_step(a))
	var core := pal.color("fire", "core")
	var accent := pal.color("fire", "accent")
	var body := pal.color("fire", "body")
	var edge := pal.color("fire", "edge")
	var tg: Array = pl.tongues
	var seen := {}                  # (one cube per cell: where the root, a tongue and a lick overlap, the first drawn wins)
	# The root: a tight bright wedge at the wand from which the tongues fan out (white only in its first half; it goes
	# first in the tail).
	var root := fr * float(F.root_k)
	var rows := int(root / v)
	for j in rows:
		var k := keep(float(j) / float(maxi(rows, 1)) * float(F.root_h), a, p, u0)
		if k <= 0.0:
			continue
		var rr := float(j + 1) * v
		var nc := maxi(1, int(ceil(2.0 * float(p.half) * rr / v)))
		var hot := float(j) < float(rows) * float(F.root_core)
		for c in nc:
			var q := (dir(float(p.half) * _spread(c, nc), 0.0) * rr + Vector3.UP * rise * float(F.root_rise_k)).snapped(snap)
			if seen.has(q):
				continue
			seen[q] = true
			out.append(VoxelShape.cube(q, v * k, core if hot else accent, (float(F.e_core) if hot else float(F.e_accent)) * ek, 0.0))
	# The tongues: flame triangles standing up along the fan (a flat sheet in the vertical plane of the tongue, rolled a
	# little about its line): tall and hot near the root, tapering to a tip that curls up (fire rises), more of it above
	# its line than below, a shorter white core tongue inside, its upper edge and tip red; reach, height and curl
	# re-rolled at 15 Hz. In the tail the rows climb and break away one by one (embers), while the smoke rises off them.
	var s0 := float(F.start_k)
	var pk := float(F.peak_at)
	for ti in tg.size():
		var t: Dictionary = tg[ti]
		var reach := fr * float(t.len) * (1.0 + rs.randf_range(-float(F.reach_jit), float(F.reach_jit)))
		var n_rows := int(reach * (1.0 - s0) / v)
		if n_rows < int(F.min_rows):
			continue
		var d := dir(float(t.th), float(t.ph))
		var up := Vector3.UP.rotated(d, float(t.roll))
		var hpk := float(F.h_k) * reach * (1.0 + rs.randf_range(-float(F.w_jit), float(F.w_jit)))
		var curl := float(F.curl_k) * reach * (1.0 + rs.randf_range(-float(F.curl_jit), float(F.curl_jit)))
		for rw in n_rows:
			var s := s0 + (1.0 - s0) * (float(rw) + 0.5) / float(n_rows)
			var k := keep(_hash01("f|%d|%d|%d" % [seed_, ti, rw]), a, p, u0)
			if k <= 0.0:
				continue
			var prof := lerpf(float(F.base_w_k), 1.0, (s - s0) / (pk - s0)) if s < pk else (1.0 - s) / (1.0 - pk)
			var hu := int(round(hpk * prof / v))
			var hd := int(round(float(hu) * float(F.below_k)))
			var centre := d * reach * s + Vector3.UP * (curl * s * s + rise * (1.0 + s * float(F.tail_lift_k)))
			for x in range(-hd, hu + 1):
				var ax := (float(x) + float(hd)) / float(maxi(hu + hd, 1))      # 0 its foot, 1 its top
				var col := body
				var e := float(F.e_body)
				if s < float(F.core_len) and ax <= float(F.core_w):
					col = core
					e = float(F.e_core)
				elif s > float(F.tip_from) or (x == hu and hu > 1):
					col = edge
					e = float(F.e_tip)
				elif s < float(F.accent_to) or ax <= float(F.core_w):
					col = accent
					e = float(F.e_accent)
				var q := (centre + up * float(x) * v).snapped(snap)
				if seen.has(q):
					continue
				seen[q] = true
				out.append(VoxelShape.cube(q, v * k, col, e * ek, 0.0))
	# The licks: short flame triangles standing up on the fan (3-8 voxels tall, 2-4 wide at the base), leaning up and
	# out, a core at their foot; they grow with the front and climb away in the tail.
	for li in (pl.licks as Array).size():
		var lk: Dictionary = pl.licks[li]
		var t: Dictionary = tg[int(lk.t)]
		var reach := fr * float(t.len)
		var at := float(lk.at)
		var k := keep(_hash01("l|%d|%d" % [seed_, li]), a, p, u0)
		var h := int(round((float(lk.h) + float(rs.randi_range(-1, 1))) * clampf(fr / float(p.L), 0.0, 1.0)))
		if reach * at < v * float(F.min_rows) or h < 1 or k <= 0.0:
			continue
		var d := dir(float(t.th), float(t.ph))
		var curl := float(F.curl_k) * reach
		var base := d * reach * at + Vector3.UP * (curl * at * at + rise * (1.0 + at * float(F.tail_lift_k)) + v)
		var across := Vector3(-d.z, 0.0, d.x).normalized()
		for rw in h:
			var su := float(rw) / float(h)
			var w := int(round(float(lk.w) * (1.0 - su) * 0.5))
			var c := base + Vector3.UP * float(rw) * v + d * float(rw) * v * float(F.lick_lean)
			for x in range(-w, w + 1):
				var col := body
				var e := float(F.e_body)
				if su < float(F.lick_core) and absi(x) < maxi(w, 1):
					col = core
					e = float(F.e_core)
				elif su > float(F.tip_from):
					col = edge
					e = float(F.e_tip)
				var q := (c + across * float(x) * v).snapped(snap)
				if seen.has(q):
					continue
				seen[q] = true
				out.append(VoxelShape.cube(q, v * k, col, e * ek, 0.0))
	return out


static func _water(a: float, p: Dictionary, pl: Dictionary, seed_: int, pal: VfxPalette) -> Array:
	var W := dict("burst.water")
	var out := []
	var v := float(p.v)
	var L := float(p.L)
	var fr := front(a, p)
	var brk := float(W.break_at) * L
	var g := -float(W.gravity)
	var tanel := tan(deg_to_rad(float(W.elev_deg)))
	var fall := 0.5 * g * pow(a / FPS, 2.0)
	var foam := pal.color("water", "core")
	var spray := pal.color("water", "accent")
	var fill := float(dict("burst.exposure").water)
	var body := pal.color("water", "body").lerp(spray, fill)
	var deep := pal.color("water", "edge").lerp(body, fill)
	var sheen := float(W.sheen)
	var ek := envelope(a, p)
	var u0 := float(W.dissolve_from)
	var tail_at := float(p.front_f + p.hold_f)
	var tear_u := clampf((a - tail_at) / float(W.tear_frames), 0.0, 1.0)
	var fl := float(p.fl)
	var flat := float(W.flat_k)
	# The sheet: a continuous mass of rows from its back edge to its leading edge (never past the break line), each row
	# an arc across the cone; it sags under gravity (the further out, the longer it has fallen); its leading row is the
	# white crest for the front and the hold. In the tail it tears: the pieces fall, lie flat and drain away.
	var r_front := minf(minf(fr, brk), float(p.get("sheet_max", INF)))
	if float(p.get("sheet_max", INF)) < brk:
		# (stopped short of a body: it never hangs there in a crest, it tears and falls from the moment it stops)
		tail_at = minf(tail_at, reach_frame(float(p.sheet_max), p))
		tear_u = clampf((a - tail_at) / float(W.tear_frames), 0.0, 1.0)
	var r_back := maxf(v, r_front - float(W.sheet_k) * L)
	if r_front > r_back:
		var rows := int((r_front - r_back) / v)
		for j in rows + 1:
			var rr := r_front - float(j) * v
			var lead := j < int(W.crest_rows)
			var nc := maxi(1, int(ceil(2.0 * float(p.half) * float(W.spread_k) * rr / v)))
			for c in nc:
				var q := dir(float(p.half) * float(W.spread_k) * _spread(c, nc), 0.0) * rr
				var y := rr * tanel - fall * (rr / maxf(fr, v))
				var h := _hash01("w|%d|%d|%d" % [seed_, j, c])
				if h < tear_u:
					var ts := (a - tail_at - h * float(W.tear_frames)) / FPS
					y -= 0.5 * g * ts * ts * float(W.tear_g_k)
				var k := keep(_hash01("wk|%d|%d|%d" % [seed_, j, c]), a, p, u0) * clampf(1.0 - (fl - y) / float(W.drain_m), 0.0, 1.0)
				if k <= 0.0:
					continue
				var down := y < fl
				var p3 := Vector3(q.x, maxf(y, fl), q.z).snapped(Vector3.ONE * v * 0.5)
				var sz := v * k * (flat if down else 1.0)
				if lead or (bool(W.side_foam) and (c == 0 or c == nc - 1)):
					# (the crest along the whole leading edge, and the whitecaps where the sheet's sides curl)
					out.append(VoxelShape.cube(p3, sz, foam, float(W.e_crest) * ek, 0.0))
				else:
					out.append(VoxelShape.cube(p3, sz, body if (j / 2) % 2 == 0 else deep, 0.0, 1.0, sheen))
	if bool(p.get("solid", false)):
		return out   # (solid water: past the sheet its drops are solid blobs that splash where they meet something)
	# The drops: beyond the break line the sheet is drops on arcs that come down, each carrying foam or spray; where a
	# drop lands it splashes a white-tipped crown that drains away.
	if fr > brk:
		var birth := reach_frame(brk, p)
		var C: Dictionary = W.crown
		for di in (pl.drops as Array).size():
			var dp: Dictionary = pl.drops[di]
			var ab := birth + float(dp.delay)
			if a < ab:
				continue
			var k := keep(_hash01("wd|%d|%d" % [seed_, di]), a, p, u0)
			if k <= 0.0:
				continue
			var u := ease_out((a - ab) / (float(p.front_f) * float(W.fly_k)))
			var rr := lerpf(brk, float(dp.D), u)
			var q := dir(float(dp.th), 0.0) * rr
			var land := _drop_land(dp, p)
			var sz := v * float(dp.vox)
			if a < land:
				var y := rr * tanel + float(dp.dy) * u - fall
				var p3 := Vector3(q.x, maxf(y, fl + sz * 0.5), q.z)
				out.append(VoxelShape.cube(p3, sz * k, body if int(dp.vox) > 1 else deep, 0.0, 1.0, sheen))
				var fs := v * float(W.foam_k)
				out.append(VoxelShape.cube(p3 + Vector3.UP * (sz + fs) * 0.5, fs * k, foam if bool(dp.foam) else spray, float(W.e_foam) * ek, 0.0))
			else:
				var cu := (a - land) / float(C.frames)
				if cu >= 1.0:
					continue
				var pf := Vector3(q.x, fl, q.z)
				var n := int(C.n)
				var rad := sz * (1.0 + cu * float(C.r_k))
				var hgt := float(C.h_vox) * v * sin(PI * cu)
				var cs := sz * float(C.size_k) * (1.0 - cu) * k
				out.append(VoxelShape.cube(pf + Vector3.UP * v * flat * 0.5, sz * k * (1.0 - cu), deep, 0.0, 1.0, sheen))
				for i in n:
					var ang := TAU * float(i) / float(n) + float(dp.spin)
					var cp := pf + Vector3(cos(ang) * rad, cs * 0.5 + hgt, sin(ang) * rad)
					out.append(VoxelShape.cube(cp, cs, body, 0.0, 1.0, sheen))
					if i % 2 == 0:
						out.append(VoxelShape.cube(cp + Vector3.UP * cs, cs * 0.5, foam, float(W.e_foam) * ek * (1.0 - cu), 0.0))
	return out


static func _earth(a: float, p: Dictionary, pl: Dictionary, seed_: int, pal: VfxPalette) -> Array:
	var E := dict("burst.earth")
	var out := []
	var v := vox(int(_per_size(E.chunk_vox, p)))
	var fl := float(p.fl)
	var g := -float(E.gravity)
	var cols := [pal.color("earth", "body"), pal.color("earth", "accent"), pal.color("earth", "edge")]
	var seam := pal.color("earth", "core")
	var u0 := float(E.dissolve_from)
	# The release: the seams flash as a cross at the tip, shrinking away over its few frames (earth has no ring: its
	# release is the dust puff, the recipe's).
	if a < float(E.cross_frames):
		var ck := 1.0 - a / float(E.cross_frames)
		var cl := float(E.cross_m) * sqrt(float(p.k)) * ck
		for d: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN]:
			HeroFx._strip(out, Vector3.ZERO, d * cl, vox(0), 2, 1, Vector3.BACK, [[1.0, seam, float(E.flash_energy) * ck]])
	if bool(p.get("solid", false)):
		return out   # (the chunks and grit are solid pieces: SolidPieces sweeps them, SolidDraw draws them)
	for c: Dictionary in pl.chunks:
		var d := dir(float(c.th), 0.0)
		var across := Vector3(-d.z, 0.0, d.x).normalized()
		var cells: Array = c.cells
		var nx := int(cells[0])
		var ny := int(cells[1])
		var nz := int(cells[2])
		var hs := float(ny) * v * 0.5
		var tl := float(c.tl)
		var x := 0.0
		var y := fl + hs
		var steps := 0
		var se := float(E.seam_energy)
		if a < tl:
			var t := a / FPS
			x = float(c.vx) * t
			y = float(c.vy) * t - 0.5 * g * t * t
			steps = int(floorf(a / float(E.rot_step_frames)))
		else:
			var sk := minf(a - tl, float(c.ts))
			var tau := sk / FPS
			x = float(c.D) + float(c.sh) * tau - 0.5 * float(c.mu) * tau * tau
			steps = int(floorf(tl / float(E.rot_step_frames))) + int(floorf(sk / float(E.skid_step_frames)))
			# (the seams: one flash as it lands, dimmer while it skids, then they die at rest)
			var since := a - tl
			if since < float(E.flash_frames):
				se = lerpf(float(E.flash_energy), float(E.seam_skid_energy), since / float(E.flash_frames))
			elif a - tl < float(c.ts):
				se = float(E.seam_skid_energy)
			else:
				se = float(E.seam_skid_energy) * maxf(0.0, 1.0 - (a - tl - float(c.ts)) / float(E.seam_die_frames))
		var rot := Basis(across, -PI * 0.5 * float(steps) * float(c.spin))
		var centre := d * x + Vector3.UP * y
		var r := RandomNumberGenerator.new()
		r.seed = int(c.seed)
		var fill := float(E.block_fill)
		var jit := float(E.block_jit) * v
		# (a shell of shaded blocks with gaps between them; the glowing seam core shows in the gaps: dark squares, bright
		# lines between. It crumbles top row first.)
		for i in nx:
			for j in ny:
				for kk in nz:
					var corner := (i == 0 or i == nx - 1) and (j == 0 or j == ny - 1) and (kk == 0 or kk == nz - 1)
					var inner := i > 0 and i < nx - 1 and j > 0 and j < ny - 1 and kk > 0 and kk < nz - 1
					var off := Vector3(r.randf_range(-1, 1), r.randf_range(-1, 1), r.randf_range(-1, 1)) * jit
					var ci := r.randi_range(0, 2)
					if corner or inner or (c.removed as Array).has(Vector3i(i, j, kk)):
						continue
					var hrow := (float(ny - 1 - j) + r.randf() * float(E.row_jit)) / float(ny)
					var k := keep(hrow, a, p, u0)
					if k <= 0.0:
						continue
					var lp := Vector3(float(i) - float(nx - 1) * 0.5, float(j) - float(ny - 1) * 0.5, float(kk) - float(nz - 1) * 0.5) * v
					# (the seams: a line of glowing cells across the block between the dark squares, and the seam core in the gaps)
					if i == nx / 2 and (j == ny / 2 or kk == 0 or kk == nz - 1) and se > 0.0:
						out.append(VoxelShape.cube(centre + rot * lp, v * k, seam, se, 0.0))
					else:
						out.append(VoxelShape.cube(centre + rot * (lp + off), v * fill * k, cols[ci], 0.0, 1.0))
		var core_k := keep(1.0, a, p, u0)
		if core_k > 0.0:
			var cs := v * (float(mini(nx, mini(ny, nz))) - float(E.seam_inset)) * core_k
			out.append(VoxelShape.cube(centre, cs, seam, se, 0.0))
	return out


static func _air(a: float, p: Dictionary, pl: Dictionary, seed_: int, pal: VfxPalette) -> Array:
	var A := dict("burst.air")
	var out := []
	var vs := vox(int(_per_size(A.ring_vox, p)))
	var L := float(p.L)
	var th := tan(float(p.half))
	var body := pal.color("air", "body")
	var core := pal.color("air", "core")
	var edge := pal.color("air", "edge")
	var asp := float(A.ring_aspect)
	var u0 := float(A.dissolve_from)
	# Three stacked pressure rings: thin dashed ellipses (1 S voxel) racing out along the cone at a constant speed,
	# widening with it; past their middle they thin: the gaps grow, dashes drop out one by one, the energy falls.
	for i in int(A.rings):
		var ai := a - float(i) * float(A.ring_gap_frames)
		if ai < 0.0:
			continue
		var u := ai / float(A.ring_frames)
		if u >= 1.0:
			continue
		var z := L * float(A.travel_k) * u
		var r := float(A.r0_m) * sqrt(float(p.k)) + th * z
		var thin := maxf(0.0, (u - float(A.thin_after)) / (1.0 - float(A.thin_after)))
		var e := float(A.e_ring) * (1.0 - thin) * (1.0 - thin)
		var per := TAU * r * (1.0 + asp) * 0.5
		var dash := float(A.dash_vox) * vs
		var gap := float(A.gap_vox) * vs * (1.0 + float(A.gap_grow) * thin)
		var nd := maxi(int(A.min_dashes), int(per / (dash + gap)))
		for q in nd:
			if _hash01("a|%d|%d|%d" % [seed_, i, q]) < thin:
				continue
			var k := keep(_hash01("ak|%d|%d|%d" % [seed_, i, q]), a, p, u0)
			if k <= 0.0:
				continue
			var col := body if q % int(A.body_every) == 0 else edge
			for c in int(A.dash_vox):
				var ang := TAU * float(q) / float(nd) + float(c) * vs / maxf(r, vs)
				out.append(VoxelShape.cube(Vector3(cos(ang) * r * asp, sin(ang) * r, -z), vs * k, col, e, 0.0))
	# Streaks: thin lines racing ahead inside the cone, a white head and a pale body; they shorten and dim away.
	for si in (pl.streaks as Array).size():
		var s: Dictionary = pl.streaks[si]
		var as_ := a - float(s.delay)
		if as_ < 0.0:
			continue
		var u := as_ / float(A.streak_frames)
		if u >= 1.0:
			continue
		var d := dir(float(s.th), float(s.ph))
		var head := L * float(s.spd) * ease_out(u)
		var ln := float(s.len) * (1.0 - u)
		var e := (1.0 - u) * (1.0 - u)
		var n := int(ln / vs)
		for c in n:
			var q := d * (head - float(c) * vs)
			if -q.z <= 0.0:
				break
			out.append(VoxelShape.cube(q, vs, core if c == 0 else body, (float(A.e_head) if c == 0 else float(A.e_streak)) * e, 0.0))
	return out


## One ice shard in its own frame (-Z its point): two flat diamonds crossed along its length (a horizontal fin and an
## upright one), so from any side its outline is a pointed diamond, widest `peak_at` from its tail and tapering to a
## sharp point (length = aspect x its width; never round). Each fin is two-tone (the upright fin light above, dark below;
## the flat fin light on one side, mid on the other) and outlined by hard dark edge lines; star glints on its point and
## corners while `glint` > 0.
static func shard_cubes(hv: int, v: float, len_k: float, glint: float, pal: VfxPalette) -> Array:
	var I := dict("burst.ice")
	var out := []
	var length := 2.0 * float(hv) * v * float(I.aspect) * len_k
	var n := maxi(int(I.min_slices), int(round(length / v)))
	var pk := float(I.peak_at)
	var light := pal.color("ice", "accent")
	var mid := pal.color("ice", "body")
	var dark := pal.color("ice", "matter")
	# On narrow shards two rim cells can cover almost the whole
	# silhouette. Keep a dark point and a pale, legible long edge.
	var edge := pal.color("ice", "edge")
	var bevel := edge.lerp(mid, float(I.rim_mix))
	var widest := 0.0
	var ws := []
	for c in n + 1:
		var s := float(c) / float(n)
		ws.append(int(round(float(hv) * (s / pk if s < pk else (1.0 - s) / (1.0 - pk)))))
	for c in n + 1:
		var w: int = ws[c]
		var z := length * 0.5 - float(c) / float(n) * length
		if w == hv and widest == 0.0:
			widest = z
		var wp: int = ws[c - 1] if c > 0 else 0
		var wn: int = ws[c + 1] if c < n else 0
		for x in range(-w, w + 1):
			# (the outline: the fin's border cells, and its point)
			var rim := absi(x) == w or (absi(x) > mini(wp, wn) and (c == 0 or c == n))
			for fin in 2:
				if fin == 1 and x == 0:
					continue
				var p3 := Vector3(float(x), 0.0, 0.0) * v if fin == 0 else Vector3(0.0, float(x), 0.0) * v
				p3.z = z
				if rim:
					out.append(VoxelShape.cube(p3, v, bevel if w > 0 else edge, float(I.e_edge), 0.0))
				elif fin == 1:
					out.append(VoxelShape.cube(p3, v, light if x > 0 else dark, float(I.e_facet) if x > 0 else float(I.e_low), 0.0))
				else:
					out.append(VoxelShape.cube(p3, v, light if x < 0 else mid, float(I.e_facet) if x < 0 else float(I.e_mid), 0.0))
	if glint > 0.0:
		var sv := vox(0)
		for at: Vector3 in [Vector3(0, 0, -length * 0.5 - sv), Vector3(float(hv) * v + sv, 0, widest), Vector3(0, float(hv) * v + sv, widest)]:
			for d: Vector3 in [Vector3.ZERO, Vector3.UP, Vector3.DOWN, Vector3.LEFT, Vector3.RIGHT]:
				out.append(VoxelShape.cube(at + d * sv, sv, pal.color("ice", "core"), float(I.e_glint) * glint, 0.0))
	return out


## One earth chunk of the plan in its own frame (centre 0, the cone's axes): the shell of shaded blocks with the glowing
## seam line and core, as _earth draws it in flight (its first look; SolidDraw draws it as a solid piece).
static func chunk_cubes(c: Dictionary, v: float, pal: VfxPalette, fill := 0.0) -> Array:
	var E := dict("burst.earth")
	var SE: Dictionary = (dict("burst.solid").earth as Dictionary)
	var cols := [pal.color("earth", "body"), pal.color("earth", "accent"), pal.color("earth", "edge")]
	if fill > 0.0:
		var sun := pal.color("earth", "core")
		for i in cols.size():
			cols[i] = (cols[i] as Color).lerp(sun, fill)
	# (a thrown stone is shaded stone from its release (bible: matter shaded, energy glows): its seams a thin line of the
	# school's light colour at a low glow, no glowing core in it to shine through the gaps)
	var seam := pal.color("earth", String(SE.get("seam_layer", "core")))
	var seam_e := float(SE.get("seam_energy", E.seam_skid_energy))
	if fill > 0.0:
		seam = pal.color("earth", "core")
		seam_e = float(E.flight_seam_energy)
	var cells: Array = c.cells
	var nx := int(cells[0])
	var ny := int(cells[1])
	var nz := int(cells[2])
	var r := RandomNumberGenerator.new()
	r.seed = int(c.seed)
	var out := []
	var jit := float(E.block_jit) * v
	for i in nx:
		for j in ny:
			for kk in nz:
				var corner := (i == 0 or i == nx - 1) and (j == 0 or j == ny - 1) and (kk == 0 or kk == nz - 1)
				var inner := i > 0 and i < nx - 1 and j > 0 and j < ny - 1 and kk > 0 and kk < nz - 1
				var off := Vector3(r.randf_range(-1, 1), r.randf_range(-1, 1), r.randf_range(-1, 1)) * jit
				var ci := r.randi_range(0, 2)
				if corner or inner or (c.removed as Array).has(Vector3i(i, j, kk)):
					continue
				r.randf()   # (the crumble order _earth draws here: the same stream)
				var lp := Vector3(float(i) - float(nx - 1) * 0.5, float(j) - float(ny - 1) * 0.5, float(kk) - float(nz - 1) * 0.5) * v
				if i == nx / 2 and (j == ny / 2 or kk == 0 or kk == nz - 1):
					out.append(VoxelShape.cube(lp, v * float(SE.get("seam_k", 1.0)), seam, seam_e, 0.0))
				else:
					out.append(VoxelShape.cube(lp + off, v * float(SE.get("block_fill", E.block_fill)), cols[ci], 0.0, 1.0))
	if bool(SE.get("core", true)):
		out.append(VoxelShape.cube(Vector3.ZERO, v * (float(mini(nx, mini(ny, nz))) - float(E.seam_inset)), seam, seam_e, 0.0))
	else:
		# (the inside is stone too: a dark block fills it, so the gaps show stone, not air)
		out.append(VoxelShape.cube(Vector3.ZERO, v * (float(mini(nx, mini(ny, nz))) - 0.5), cols[2], 0.0, 1.0))
	return out


## A stone pebble or flake (earth's grit, data burst.solid.earth) in its own frame, -Z its point: a flake is a short line of
## the finest voxels, a pebble a knot of one to three; shaded stone in the school's stone grey, a step lighter
## (burst.solid.earth.grit_light: a pebble in a dark robe must read) and a dark edge.
static func grit_cubes(size_m: float, flake: bool, seed_: int, pal: VfxPalette) -> Array:
	var r := RandomNumberGenerator.new()
	r.seed = seed_
	var sv := vox(0)
	var stone := pal.color("earth", "matter")
	var cols := [stone, stone.lightened(float((dict("burst.solid").earth as Dictionary).grit_light)), pal.color("earth", "edge")]
	var out := []
	var n := maxi(1, int(round(size_m / sv)))
	if flake:
		for i in n:
			var z := (float(i) - float(n - 1) * 0.5) * sv
			out.append(VoxelShape.cube(Vector3(0.0, 0.0, z), sv, cols[2] if i == 0 else cols[i % 2], 0.0, 1.0))
			if i > 0 and i < n - 1:
				out.append(VoxelShape.cube(Vector3(sv, 0.0, z), sv, cols[(i + 1) % 2], 0.0, 1.0))
	else:
		var k := clampi(n, int((dict("burst.solid").earth as Dictionary).get("pebble_min_cubes", 1)), 3)
		for i in k:
			var o := Vector3(float(i % 2), float(i / 2), 0.0) * sv - Vector3.ONE * sv * (0.5 if k > 1 else 0.0)
			out.append(VoxelShape.cube(o, sv, cols[r.randi_range(0, 1)] if i > 0 else cols[1], 0.0, 1.0))
	return out


## A water blob (the sheet's solid share, data burst.solid.water) in its own frame: a knot of glossy water voxels, a white
## fleck of foam on its front.
static func blob_cubes(size_m: float, pal: VfxPalette) -> Array:
	var sv := vox(1)
	var n := maxi(1, int(round(size_m / sv)))
	var out := []
	for i in n:
		for j in n:
			var o := Vector3(float(i) - float(n - 1) * 0.5, float(j) - float(n - 1) * 0.5, 0.0) * sv
			out.append(VoxelShape.cube(o, sv, pal.color("water", "body") if (i + j) % 2 == 0 else pal.color("water", "edge"), 0.0, 1.0, float(dict("burst.water").sheen)))
	out.append(VoxelShape.cube(Vector3(0.0, 0.0, -sv * 0.5), sv * 0.5, pal.color("water", "core"), float(dict("burst.water").e_foam), 0.0))
	return out


static func _ice(a: float, p: Dictionary, pl: Dictionary, seed_: int, pal: VfxPalette) -> Array:
	var I := dict("burst.ice")
	var out := []
	var fl := float(p.fl)
	var g := -float(I.gravity)
	var sv := vox(int(_per_size(I.shard_vox, p)))
	var hv := int(_per_size(I.half_vox, p))
	var u0 := float(I.dissolve_from)
	if bool(p.get("solid", false)):
		return out   # (the shards are solid pieces: SolidPieces sweeps them, SolidDraw draws them)
	for si in (pl.shards as Array).size():
		var s: Dictionary = pl.shards[si]
		var d := dir(float(s.th), float(s.ph))
		var pos := d * float(s.D) * ease_out(a / float(p.front_f))
		var shrink := keep(_hash01("i|%d|%d" % [seed_, si]), a, p, u0)
		var b := SpellFx._basis_fwd(d)
		if bool(s.stuck):
			if a > float(I.stuck_frames):
				shrink = minf(shrink, clampf(1.0 - (a - float(I.stuck_frames)) / float(I.melt_frames), 0.0, 1.0))
		else:
			if a > float(s.drop):
				var t := (a - float(s.drop)) / FPS
				pos.y -= 0.5 * g * t * t
				# (it tips nose-down as it falls, in crisp 45 deg steps: ice never wobbles)
				var tilt := floorf(clampf(t * float(I.tilt_per_s), 0.0, 1.0) * float(I.tilt_steps)) * deg_to_rad(float(I.tilt_step_deg))
				b = SpellFx._basis_fwd((d + Vector3.DOWN * tan(tilt)).normalized())
			if a > float(s.land):
				shrink = minf(shrink, clampf(1.0 - (a - float(s.land)) / float(I.melt_frames), 0.0, 1.0))
				pos.y = maxf(pos.y, fl + sv * float(hv))
		if shrink <= 0.0:
			continue
		var gl := 0.0
		if a >= float(p.front_f) and a < float(p.front_f) + float(I.glint_frames):
			gl = 1.0 - (a - float(p.front_f)) / float(I.glint_frames)
		for c: Array in shard_cubes(hv, sv, float(s.len_k), gl, pal):
			c[0] = pos + b * ((c[0] as Vector3) * shrink)
			c[1] = float(c[1]) * shrink
			out.append(c)
	return out


## The floor fan (the decal layer): ice's frost creep, earth's cracks. Branches creep out from the caster's feet in stepped
## segments with twigs at +-45 deg, a glint on each growing tip; earth's lines are seam-hot and cool to black cracks
## (an emissive cube at 0 energy is black); it melts (the cubes shrink, the tips first) over its last seconds. `a` frames
## after the release; local to the cone's frame (floor at fl).
static func fan_cubes(sc: String, a: float, p: Dictionary, pl: Dictionary, pal: VfxPalette = null) -> Array:
	if pal == null:
		pal = VfxPalette.get_default()
	var out := []
	if a < 0.0 or not pl.has("fan"):
		return out
	var fr: Dictionary = dict("burst." + sc).fan
	var v := vox(maxi(int(p.vi), int(fr.min_vox)))
	var y := float(p.fl) + v * float(fr.lift_k)
	var life_f := float(fr.life_s) * FPS
	var melt_f := float(fr.melt_s) * FPS
	if a >= life_f:
		return out
	var cool_f := float(fr.cool_s) * FPS
	var cool := clampf(a / cool_f + float(p.get("fan_cool0", 0.0)), 0.0, 1.0) if cool_f > 0.0 else 0.0
	var e := float(fr.e) * (1.0 - cool) * float(p.get("fan_e_k", 1.0))
	var segs := 1 + int(floorf(a / float(fr.seg_frames)))
	var seg := float(fr.seg_m) * float(p.k)
	var twig := float(fr.twig_m) * float(p.k)
	# (a line that cools goes from its hot colour to the school's darkest shade: shaded, a dark crack in the floor)
	var line_c := pal.color(sc, String(fr.layer)).lerp(pal.color(sc, "edge"), cool)
	var twig_c := pal.color(sc, String(fr.twig_layer)).lerp(pal.color(sc, "edge"), cool)
	var tw := deg_to_rad(float(fr.twig_deg))
	for b: Dictionary in pl.fan:
		var turns: Array = b.turns
		var d := dir(float(b.th), 0.0)
		var q := d * float(fr.r0_m) * float(p.k)
		q.y = y
		var n := mini(segs, turns.size())
		for s in n:
			d = d.rotated(Vector3.UP, float(turns[s]))
			var q2 := q + d * seg
			var melt := 1.0
			if a > life_f - melt_f:
				var out_k := float(s) / float(maxi(turns.size(), 1))
				melt = clampf((life_f - a) / melt_f * float(fr.melt_k) - out_k * float(fr.melt_out_k), 0.0, 1.0)
			if melt <= 0.0:
				q = q2
				continue
			# (built on the full grid, then each cube shrinks: the steps never change while it melts)
			var seg_cubes := []
			HeroFx._strip(seg_cubes, q, q2, v, 1, 1, Vector3(-d.z, 0, d.x), [[1.0, line_c, e]], 1.0)
			if s % int(fr.twig_every) == 0:
				var sd := d.rotated(Vector3.UP, tw * float(b.side) * (1.0 if (s / int(fr.twig_every)) % 2 == 0 else -1.0))
				HeroFx._strip(seg_cubes, q2, q2 + sd * twig, v, 1, 1, Vector3(-sd.z, 0, sd.x), [[1.0, twig_c, e]], 1.0)
			for c: Array in seg_cubes:
				c[1] = float(c[1]) * melt
				out.append(c)
			q = q2
		# (the growing tip's glint: a cross of S voxels for its first frames, fading)
		if segs <= turns.size():
			var since := a - float(segs - 1) * float(fr.seg_frames)
			if since < float(fr.glint_frames):
				var sv := vox(0)
				var gk := 1.0 - since / float(fr.glint_frames)
				for o: Vector3 in [Vector3.ZERO, Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK, Vector3.UP]:
					out.append(VoxelShape.cube(q + Vector3.UP * sv + o * sv, sv, pal.color(sc, "core"), float(fr.e_tip) * gk * float(p.get("fan_e_k", 1.0)), 0.0))
	return out


## (kept for the ice frost's callers: the frost is ice's floor fan)
static func frost_cubes(a: float, p: Dictionary, pl: Dictionary, pal: VfxPalette = null) -> Array:
	return fan_cubes("ice", a, p, pl, pal)


static func _tk(a: float, p: Dictionary, pl: Dictionary, seed_: int, pal: VfxPalette) -> Array:
	var T := dict("burst.telekinesis")
	var out := []
	var v := float(p.v)
	var L := float(p.L)
	var half := float(p.half)
	var rim_c := pal.color("telekinesis", "body")
	var hi := pal.color("telekinesis", "core")
	var edge := pal.color("telekinesis", "edge")
	var heart := _dim(edge, float(T.heart_value))
	var spd := VfxData.f("vfx.distort.ripple_speed_mps")
	var out_f := f("burst.dissolve_frames")
	# The lens: the cone's cap pressing forward. Its dark heart (shaded cells at 45%) reads first; a thin bright violet
	# rim round it, a faint dashed halo outside. It rides the front, then drifts on slowly at the ripple speed while it
	# fades (energy x f^2) and its cells shrink away over its last frames.
	var wf := float(T.wave_frames)
	if a < wf:
		var drift := spd * maxf(0.0, a - float(p.front_f)) / FPS
		var z := front(a, p) * cos(half) + drift
		var r := minf(z, L * cos(half)) * tan(half)
		var fade := clampf(1.0 - maxf(0.0, a - float(p.front_f)) / (wf - float(p.front_f)), 0.0, 1.0)
		var ek := fade * fade
		var lo := float(T.lens_out_frames)
		# (each cell shrinks away over the dissolve frames at its own moment of the lens's last frames: C4)
		var cell_k := func(h: float) -> float: return clampf((wf - a - h * (lo - out_f)) / out_f, 0.0, 1.0)
		if r > v:
			var n := maxi(int(T.min_rim), int(TAU * r / v))
			for q in n:
				var ang := TAU * float(q) / float(n)
				var lit := q % int(T.rim_hi_every) == 0
				out.append(VoxelShape.cube(Vector3(cos(ang) * r, sin(ang) * r, -z).snapped(Vector3.ONE * v * 0.5), v * float(cell_k.call(_hash01("tr|%d|%d" % [seed_, q]))), hi if lit else rim_c,
					(float(T.e_rim_hi) if lit else float(T.e_rim)) * ek, 0.0))
			var nh := maxi(int(T.min_rim), int(TAU * r * float(T.halo_k) / v))
			for q in nh:
				if q % 2 == 1:
					continue
				var ang := TAU * float(q) / float(nh)
				out.append(VoxelShape.cube(Vector3(cos(ang), sin(ang), 0.0) * r * float(T.halo_k) + Vector3(0, 0, -z + v), v * float(cell_k.call(_hash01("th|%d|%d" % [seed_, q]))), edge, float(T.e_halo) * ek, 0.0))
			# (the heart: a disc of dark shaded cells a step behind the rim: the lens is concave)
			var hv := vox(int(_per_size(T.heart_vox, p)))
			var hr := r * float(T.heart_k)
			var hn := int(hr / hv)
			for i in range(-hn, hn + 1):
				for j in range(-hn, hn + 1):
					if Vector2(i, j).length() * hv > hr:
						continue
					out.append(VoxelShape.cube(Vector3(float(i) * hv, float(j) * hv, -z + hv), hv * float(cell_k.call(_hash01("tc|%d|%d|%d" % [seed_, i, j]))), heart, 0.0, 1.0))
	# Ripples: thin dashed rims following the lens at a constant 3 m/s, fading and shrinking as they go.
	var zmax := L * float(T.ripple_reach)
	var ou := out_f * spd / FPS / zmax
	for kk in int(T.ripples):
		var ak := a - float(kk + 1) * float(T.ripple_gap_frames)
		if ak < 0.0:
			continue
		var z := spd * ak / FPS
		var u := z / zmax
		if u >= 1.0:
			continue
		var r := maxf(z * tan(half), v * 2.0)
		var sk := clampf((1.0 - u) / ou, 0.0, 1.0)
		var n := maxi(int(T.min_rim), int(TAU * r / v))
		for q in n:
			if q % int(T.ripple_dash) != 0:
				continue
			var ang := TAU * float(q) / float(n)
			out.append(VoxelShape.cube(Vector3(cos(ang) * r, sin(ang) * r, -z), v * sk, rim_c, float(T.e_body) * (1.0 - u) * (1.0 - u), 0.0))
	return out


# ------------------------------------------------------------------------------------------------ the instance (rides a SpellFx)

func _init(fx_: SpellFx) -> void:
	fx = fx_
	school = fx.school
	N = fx.fire_f


## One 60-fps frame of the effect (SpellFx._burst_frame).
func frame(k: int) -> void:
	if k == 1 and shape == null:
		_begin()
	if k == N:
		_release()
	if k >= N:
		_hits(float(k - N))
		_events(float(k - N))
		if not _decal_done and float(k - N) >= float(P.front_f):
			_decal()


func is_spark() -> bool:
	return fx.variant == "spark"


func _aim_flat() -> Vector3:
	var aim := Vector3(fx.aim.x, 0.0, fx.aim.z)
	return aim.normalized() if aim.length() > 0.0 else Vector3.FORWARD


func _begin() -> void:
	var aim := _aim_flat()
	basis = SpellFx._basis_fwd(aim)
	tip = fx.tip() + aim * VfxData.f("vfx.orb.reach_m")
	P = params(fx.size, is_spark(), fx.director.floor_y - tip.y)
	fx.phase = "charge"
	shape = VoxelShape.new()
	shape.name = "Burst_" + school
	fx.add_child(shape)
	fx._part(shape, "call", end_frame(P) / FPS, {"fn": _draw_shape})
	if fx.glyph_at is Vector3:
		# (the drawn glyph pours into the tip over the gather: 6 frames, faster than a charge)
		fx.form_frames = int(P.gather_f)
		fx._glyph_build()


func _release() -> void:
	fx._beat("release")
	fx.phase = "impact"
	fx.director.governor.set_kind(fx.id, "release")
	var aim := -basis.z
	tip = fx.tip() + aim * VfxData.f("vfx.orb.reach_m")
	P.fl = fx.director.floor_y - tip.y
	plan = make_plan(school, P, fx.id)
	solid = solid_on()
	P["solid"] = solid
	if solid and school == "water":
		P["sheet_max"] = _sheet_max()
	if solid and school == "earth":
		# (solid stone: the floor's cracks are dark from the start, never a hot seam lying on the floor like a slab)
		var SE: Dictionary = dict("burst.solid").earth
		P["fan_cool0"] = float(SE.fan_cool0)
		P["fan_e_k"] = float(SE.fan_e_k)
	fx._cue("release", tip)
	_released = true
	shape.transform = Transform3D(basis, tip)
	var sd := dict("burst." + school)
	if sd.has("fan"):
		fan = VoxelShape.new()
		fan.name = "BurstFan_" + school
		fan.transform = Transform3D(basis, tip)
		fx.add_child(fan)
		fx._part(fan, "call", float((sd.fan as Dictionary).life_s), {"fn": _draw_fan})
	var dd := dict("burst.distort")
	if dd.has(school) and not is_spark():
		var dz: Dictionary = dd[school]
		var low: bool = fx.director.low_graphics
		# (pure refraction: no rim of its own; low graphics: the thin outline ring in the school's edge colour)
		var rim := fx.pal.color(school, "edge") if low else Color(0, 0, 0, 0)
		distort = FxDistort.make(String(VfxData.school(school, "distort")), vox(0), float(dz.life_frames) / FPS, rim, low)
		distort.position = tip
		fx.add_child(distort)
		fx._part(distort, "call", distort.life, {"fn": _draw_distort})
	_secondaries()
	if not is_spark() and school != "blades":
		var li: Dictionary = VfxData.school(school, "light")
		var bl := dict("burst.light")
		var mult := float(((bl.per_school as Dictionary).get(school, bl) as Dictionary).get("mult", bl.mult))
		if solid:
			# (solid matter: the stones and shards are shaded matter; the cone's light is a low seam glow that never paints a
			# fiery flash on the body it reaches)
			mult *= float((dict("burst.solid").get("light_k", {}) as Dictionary).get(school, 1.0))
		if float(li.energy) > 0.0:
			light = fx.director.lights.request("impact", fx.pal.color(school, "light"), float(li.energy) * fx.light_k * mult, float(li.range), tip,
				{"flicker_hz": float(li.flicker_hz), "flicker_amp": float(li.flicker_amp)})
	if fx.view == "caster":
		fx.director.feel.release_kick(fx.size, fx.charge, true)
	events = [] if solid else events_of(school, P, plan)
	for e: Dictionary in events:
		e["done"] = false
	_contacts()
	if solid:
		_spawn_pieces()
	fx.end_f = N + int(ceil(float(plan.end)))


## The cone's secondaries: the school's emitters (data "burst.recipe.<school>"), scaled by the cast's size and charge
## (fx.mult), halved for the spark; their speeds scale with the cone's length. Where each goes is the recipe's own:
## along (this far down the cone), floor_dy (on the floor), beat (starts with the body or the tail), at_front (when the
## front reaches it).
func _secondaries() -> void:
	var m := fx.mult * (float(dict("burst.spark").secondaries) if is_spark() else 1.0)
	var aim := -basis.z
	var limit := _front_max(float(dict("burst.solid").cone_gap_m)) if solid else INF
	var sub := 0
	for raw: Dictionary in value("burst.recipe." + school):
		if solid and bool(raw.get("solid_skip", false)):
			# (matter flung along the cone (earth's grit spray, water's specks and drops): with solid matter those are
			# the swept pieces themselves; drawn particles would fly on through a body, so they are not drawn)
			sub += 1
			continue
		var sp := FxRecipes.to_spec(raw, m, fx.pal, school, fx.desat)
		sp.erase("solid_skip")
		if sp.has("speed") and not bool(raw.get("world_up", false)):
			sp["speed"] = (sp.speed as Vector2) * float(P.k)
		var at := tip
		var along := float(raw.get("along", 0.0))
		at += aim * float(P.L) * along
		if raw.has("floor_dy"):
			at.y = fx.director.floor_y + float(raw.floor_dy)
		elif solid:
			# (a cone's drawn matter in the air (ice's frost mist) never hangs past a wizard in the cone: from the side it
			# reads as ice gone through him. Its middle is pulled back to burst.solid.cone_gap_m short of him)
			var off: Vector3 = sp.get("offset", Vector3.ZERO)
			var b := Basis.IDENTITY if bool(sp.get("world_up", false)) else SpellFx._basis_fwd(aim)
			var past := (at + b * off - tip).dot(aim) - limit
			if past > 0.0:
				at -= aim * past
		var dl := float(sp.get("delay_s", 0.0))
		match String(raw.get("beat", "")):
			"body":
				dl += float(P.front_f) / FPS
			"tail":
				dl += (float(P.front_f) + float(P.hold_f)) / FPS
		if bool(raw.get("at_front", false)):
			dl += reach_frame(float(P.L) * along, P) / FPS
		for key: String in ["along", "floor_dy", "beat", "at_front"]:
			sp.erase(key)
		if dl > 0.0:
			fx._pending.append({"at": fx.t + dl, "spec": sp, "beat": "burst_cone", "sub": sub, "anchor": at, "fwd": aim, "follow": ""})
		else:
			fx._spawn_spec(sp, "burst_cone", at, aim, "", sub)
		sub += 1


## Who is struck: the SpellFx's own target, then the caller's contacts (meta "burst_contacts").
func _contacts() -> void:
	contacts = []
	if solid:
		return   # (solid matter: what stands in the cone is struck by the pieces that reach it, where and when they do)
	var aim := -basis.z
	var H := dict("burst.hit")
	var add := func(at: Vector3, surface: String, cb: Callable, main: bool) -> void:
		var rel := at - tip
		var d := rel.dot(aim)
		var flat := Vector3(rel.x, 0.0, rel.z)
		if school == "blades":
			d = flat.length() if d > 0.0 else d
			if d > float(P.L):
				return
		var ang := rad_to_deg(flat.angle_to(aim)) if flat.length() > 0.0 else 0.0
		if d <= 0.0 or d > float(P.L) + float(H.reach_slack_m) or ang > rad_to_deg(float(P.half)) + float(H.angle_slack_deg):
			return
		contacts.append({"at": at, "surface": surface, "d": minf(d, float(P.L)), "cb": cb, "main": main, "done": false})
	if fx.surface != "none":
		add.call(fx.to, fx.surface, fx.on_impact, true)
	for c: Dictionary in fx.get_meta("burst_contacts", []):
		add.call(c.at as Vector3, String(c.get("surface", "stone")), c.get("on_hit", Callable()), false)
	if SolidLink.has_physics() and not fx.draw_only:
		# EVERY SPELL IS PHYSICAL (spell_physics.md 6, H4): every Breakable in the cone is struck too, by its unblocked share
		# (target rays), once, summed: cover takes the blast it stops.
		for b: Variant in SolidLink.physics.breakables():
			if is_instance_valid(b) and not b.broken and b.is_inside_tree():
				var bat: Vector3 = b.global_position + Vector3.UP * Tuning.f("spell_physics.burst_prop_aim_m")
				# Store the target alone. A callback closing over this BurstFx would keep its own contact list alive.
				var n0 := contacts.size()
				add.call(bat, "wood" if b.kind == "wood" else "stone", Callable(), false)
				if contacts.size() > n0:
					(contacts.back() as Dictionary)["breakable"] = b


func _hits(a: float) -> void:
	var H := dict("burst.hit")
	var fr := front(a, P)
	for c: Dictionary in contacts:
		if bool(c.done) or fr < float(c.d):
			continue
		c.done = true
		# A previous impact can destroy cover between gathering the cone
		# and the wavefront reaching it. Never turn that into a body hit.
		if c.has("breakable") and not _live_prop(c.breakable):
			continue
		var at: Vector3 = c.at
		var n := basis.z
		var J := fx.J * float(H.J_k) * (float(dict("burst.spark").size) if is_spark() else 1.0)
		if SolidLink.has_physics() and not fx.draw_only:
			# (H4: the share of the blast that reaches what stands there: target rays from the cone's root; cover takes the rest)
			var share := _share(c)
			c["share"] = share
			J *= share
			if J <= 0.0:
				continue
		var m := fx.mult * (float(dict("burst.spark").secondaries) if is_spark() else 1.0)
		if hits == 0:
			fx._beat("impact")
			fx.director.governor.set_kind(fx.id, "impact")
			fx.director.feel.hit(J, {"charge": fx.charge})
			var klass := FeelService.klass_of(J, {"charge": fx.charge})
			if fx.view == "victim":
				fx.director.feel.victim_kick(klass, Vector3(-n.x, 0, -n.z))
		hits += 1
		fx._cue("impact", at)
		var sc := "impact_" + String(c.surface)
		if school == "blades" and String(c.surface) == "body":
			sc = "impact_blades_body"
		if fx.director.cues.cues.has(sc):
			fx._cue(sc, at)
		if String(c.surface) == "body":
			fx._spawn(school + ".body", "burst_body", at, n, m * float(H.spawn_k), "")
		else:
			fx._spawn("surface." + String(c.surface), "burst_surface", at, n, m * float(H.spawn_k), "")
		var cb: Callable = c.cb
		if c.has("breakable"):
			if is_instance_valid(c.breakable) and c.breakable.get("family") != "tile":
				fx.physical_contact.emit(String(c.surface))
			_strike_breakable(c.breakable, at, n, J)
		elif cb.is_valid():
			cb.call(fx, at, n, J)


## The unblocked share of the cone at a contact (SpellPhysics target rays: a wizard's 7, a Breakable's 3).
static func _live_prop(body: Variant) -> bool:
	return SolidLink.is_global(body, &"Breakable") and body.is_inside_tree() \
			and not body.is_queued_for_deletion() and not body.broken


func _share(c: Dictionary) -> float:
	var caster := fx._caster()
	var b: Variant = c.get("breakable")
	if SolidLink.is_global(b, &"Breakable"):
		return SolidLink.physics.blast_share_breakable(tip, b, caster)
	var best: Variant = null
	var bd := Tuning.f("spell_physics.burst_share_near_m")
	for f: Variant in SolidLink.fighters():
		if is_same(f, caster) or f.torso == null or not is_instance_valid(f.torso):
			continue
		var d: float = f.torso.global_position.distance_to(c.at as Vector3)
		if d < bd:
			bd = d
			best = f
	if best == null:
		return 1.0
	var r: Dictionary = SolidLink.physics.blast_share(tip, best, caster)
	c["rays"] = r
	return float(r.share)


## A Breakable in the cone: its share of the blast (spell_physics 4.1: summed, ONE struck per cast).
func _strike_breakable(b: Variant, at: Vector3, _n: Vector3, J: float) -> void:
	if is_instance_valid(b) and not b.broken:
		b.struck(at, J, (-basis.z).normalized())


func _events(a: float) -> void:
	var m := fx.mult * (float(dict("burst.spark").secondaries) if is_spark() else 1.0)
	var sub := (value("burst.recipe." + school) as Array).size()   # (after the cone's own emitters: seeds never shared)
	for e: Dictionary in events:
		sub += 1
		if bool(e.done) or a < float(e.a):
			continue
		e.done = true
		var at: Vector3 = tip + basis * (e.at as Vector3)
		at.y = fx.director.floor_y
		for raw: Dictionary in value("burst.recipe." + String(e.kind)):
			fx._spawn_spec(FxRecipes.to_spec(raw, m, fx.pal, school, fx.desat), "burst_" + String(e.kind), at, Vector3.UP, "", sub)


func _decal() -> void:
	_decal_done = true
	if is_spark() or dict("burst." + school).has("fan"):
		return
	var D := dict("burst.decal")
	var at := tip + (-basis.z) * float(P.L) * float(D.at)
	at.y = fx.director.floor_y
	var kind := String(VfxData.school(school, "decal"))
	var kinds: Dictionary = VfxData.dict("vfx.decal.kinds")
	var size_m := float((kinds.get(kind, {}) as Dictionary).get("size_m", 1.0))
	fx.director.decals.place(kind, at, Vector3.UP, float(P.L) * float(D.size_k) / size_m, fx.id)


# ------------------------------------------------------------------------------------------------ solid matter

## The cone's matter is solid when the scene sweeps pieces (SolidPieces) and the school throws matter (burst.solid.schools:
## earth, ice, water). Without it (the headless effect suites: no physics world) the cone keeps its drawn plan and strikes
## what stands in it when the front gets there.
func solid_on() -> bool:
	return not fx.draw_only and SolidLink.live() != null and school in (dict("burst.solid").schools as Array) and not is_spark()


## The plan's matter as solid pieces (bible 4.2's paths, data burst.solid): earth's chunks (slammed down on the plan's arc,
## skidding on the plan's skid where they land) and its grit (pebbles and flakes); ice's shards (out along the plan's lines,
## easing to the plan's reach, hanging, then falling); water's blobs (the sheet's mass: they splash). The cast's blows
## together are capped at the cone's momentum; the pieces share its mass by size.
func _spawn_pieces() -> void:
	var sp: Variant = SolidLink.current
	var S := dict("burst.solid")
	var cap := fx.J * float(dict("burst.hit").J_k)
	sp.set_cast_cap(fx.id, cap)
	var mass := cap / float(S.v_ref_mps)
	var specs := []
	var T := float(P.front_f) / FPS
	match school:
		"earth":
			var E := dict("burst.earth")
			var G: Dictionary = S.earth
			# (finer stones than the drawn plan's blocks (burst.solid.earth.chunk_vox_step): a thrown chunk reads as a rough
			# stone, never a slab of four big cubes; each flies on its own: its own start along the throw, a turn off the plan's
			# line, its own speed and its own tumble axis, so they never travel as one grid)
			var cv := vox(maxi(0, int(_per_size(E.chunk_vox, P)) - int(G.get("chunk_vox_step", 0))))
			var g := -float(E.gravity)
			var rc := _rng(fx.id, "chunks")
			for c: Dictionary in plan.chunks:
				var d := dir(float(c.th) + deg_to_rad(rc.randf_range(-1.0, 1.0) * float(G.get("chunk_yaw_deg", 0.0))), 0.0)
				var across := Vector3(-d.z, 0.0, d.x).normalized()
				var cells: Array = c.cells
				var size := float(maxi(int(cells[0]), maxi(int(cells[1]), int(cells[2])))) * cv
				var vk := _rr(rc, G.get("chunk_speed_k", [1.0, 1.0]))
				var aj: Array = G.chunk_axis_jitter
				var axis := (across * float(c.spin) + d * rc.randf_range(-float(aj[0]), float(aj[0])) + Vector3.UP * rc.randf_range(-float(aj[1]), float(aj[1]))).normalized()
				specs.append({"mat": "stone_chunk", "size_m": size, "w": pow(size, 2.0) * size, "leading": "flat",
					"pos": tip + basis * (d * rc.randf_range(0.0, float(G.get("chunk_stagger_m", 0.0))) + Vector3.UP * rc.randf_range(-1.0, 1.0) * float(G.get("chunk_dy_m", 0.0))),
					"vel": basis * (d * float(c.vx) * vk + Vector3.UP * float(c.vy) * _rr(rc, G.chunk_vy_k)), "basis": basis * Basis(Vector3.UP, rc.randf_range(-1.0, 1.0) * float(G.chunk_turn_rad)), "g": g,
					"skid_v": float(c.sh), "skid_a": float(c.mu), "spin_axis": basis * axis,
					"spin_every": float(E.rot_step_frames) / FPS * _rr(rc, G.chunk_spin_k), "cubes": chunk_cubes(c, cv, fx.pal, float(dict("burst.exposure").earth))})
			var r := _rng(fx.id, "grit")
			for kind: String in ["pebble", "flake"]:
				for i in int(_per_size(G[kind + "s"], P)):
					var th := float(P.half) * float(G.spread_k) * r.randf_range(-1.0, 1.0)
					var ph := deg_to_rad(_rr(r, G.elev_deg))
					var size := _rr(r, G[kind + "_m"])
					var d := dir(th, ph)
					var mat := "stone_pebble" if kind == "pebble" else "stone_shard"
					# (grit weighs what stone of its size weighs: a flake is a sliver, flake_thin of its length each way)
					var vol := pow(size, 2.0) * size * (pow(float(G.flake_thin), 2.0) if kind == "flake" else 1.0)
					specs.append({"mat": mat, "size_m": size, "thick_m": size * (float(G.flake_thin) if kind == "flake" else 1.0), "kg": vol * float(SolidMatter.material(mat).density),
						"leading": "point", "pos": tip, "vel": basis * d * _rr(r, G.speed), "basis": basis * SpellFx._basis_fwd(d),
						"g": float(G.g), "cubes": grit_cubes(size, kind == "flake", r.randi(), fx.pal)})
		"ice":
			var I := dict("burst.ice")
			var SI: Dictionary = S.get("ice", {})
			# (solid shards are drawn in finer voxels and shorter than the plan's (burst.solid.ice): a spike of 0.15 to 0.3 m,
			# never a half-metre plank across his chest)
			var sv := vox(maxi(0, int(_per_size(I.shard_vox, P)) - int(SI.get("vox_step", 0))))
			var hv := int(_per_size(I.half_vox, P))
			var lk := float(SI.get("len_k", 1.0))
			# (the shards ease out to the plan's reach and hang there; with a wizard in the cone none of them reaches on
			# past him further than burst.solid.ice.reach_past_m: one that misses him stops and drops beside him, never
			# lands behind his back where, seen from the side, it reads as gone through him)
			var cap_d := _reach_cap(float(SI.get("reach_past_m", INF)), float(SI.get("side_rad", 0.0)))
			for sh: Dictionary in plan.shards:
				var d := dir(float(sh.th), float(sh.ph))
				var length := 2.0 * float(hv) * sv * float(I.aspect) * float(sh.len_k) * lk
				var dd := minf(float(sh.D), cap_d)
				var v0 := 2.0 * dd / T
				specs.append({"mat": "ice_shard", "size_m": length, "thick_m": float(hv) * sv, "w": length * pow(2.0 * float(hv) * sv, 2.0), "leading": "point",
					"pos": tip, "vel": basis * d * v0, "basis": basis * SpellFx._basis_fwd(d), "drag": v0 / dd,
					"g_after": minf(float(sh.drop) / FPS, T + float(SI.get("hang_s", INF))), "g": -float(I.gravity), "cubes": shard_cubes(hv, sv, float(sh.len_k) * lk, 0.0, fx.pal)})
		"water":
			var W := dict("burst.water")
			var B: Dictionary = S.water
			var every := maxi(1, int(B.every))
			for di in (plan.drops as Array).size():
				if di % every != 0:
					continue
				var dp: Dictionary = plan.drops[di]
				var d := dir(float(dp.th), deg_to_rad(float(W.elev_deg)))
				var size := float(B.blob_m)
				var v0 := 2.0 * float(dp.D) * float(W.fly_k) / T
				specs.append({"mat": "water", "size_m": size, "w": pow(size, 2.0) * size, "leading": "flat", "pos": tip + Vector3.UP * float(dp.dy),
					"vel": basis * d * v0, "basis": basis, "drag": v0 / float(dp.D), "g_after": T, "g": -float(W.gravity),
					"cubes": blob_cubes(size, fx.pal)})
	# The chunks, shards and blobs share what the cast's mass leaves after its grit, by their size.
	var wsum := 0.0
	var left := mass
	for o: Dictionary in specs:
		if o.has("kg"):
			left -= float(o.kg)
		else:
			wsum += float(o.w)
	left = maxf(left, mass * float(S.min_share))
	var caster: Variant = null
	var cw: Variant = fx.get_meta("caster_fighter") if fx.has_meta("caster_fighter") else null
	if SolidLink.is_fighter(cw):
		caster = cw
	for o: Dictionary in specs:
		if String(o.mat) != "stone_chunk":
			o["vel"] = _true_aim(o.pos, o.vel, caster)
			if o.has("basis") and String(o.mat) == "ice_shard":
				o["basis"] = SpellFx._basis_fwd(o.vel)
		o["mass_kg"] = float(o.kg) if o.has("kg") else left * float(o.w) / maxf(wsum, 1e-6)
		o["school"] = school
		o["form"] = "burst"
		o["cast"] = fx.id
		o["caster"] = caster
		o["owner_id"] = fx.id
		o["on_contact"] = _on_piece
		if is_finite(fx.cast_heat):
			o["heat"] = fx.cast_heat
		var piece: Variant = sp.spawn(o)
		pieces.append(piece)
		# The droplet, shard and gravel paths deliver their own physical blows.
		# All these carriers share the same reaction and control ledger.
		if is_instance_valid(piece) and fx.has_meta("mixed_cast"):
			piece.set_meta("mix", fx.get_meta("mixed_cast"))


## How far along the cone a piece may reach: the nearest wizard in the cone (within `side_rad` past its edge; not the
## caster) plus `past` (m); INF with none.
func _reach_cap(past: float, side_rad: float) -> float:
	if past == INF:
		return INF
	var inv := basis.inverse()
	var best := INF
	var cw: Variant = fx.get_meta("caster_fighter") if fx.has_meta("caster_fighter") else null
	for f: Node in SolidLink.fighters():
		var torso: Node3D = f.get("torso")
		if f == cw or torso == null or not is_instance_valid(torso):
			continue
		var q := inv * (torso.global_position - tip)
		var along := -q.z
		if along > 0.0 and absf(atan2(q.x, along)) < float(P.half) + side_rad:
			best = minf(best, along + past)
	return best


## A piece that would pass a wizard by a hair (burst.solid.near_miss: closer to his middle line than near_m, but not
## within hit_m of it) is turned onto him: from where the caster stands a stone that brushes past his silhouette reads as
## going through him, so it either strikes him or clearly misses. The rest keep their line.
func _true_aim(at: Vector3, vel: Vector3, caster: Variant) -> Vector3:
	var NM: Dictionary = dict("burst.solid").get("near_miss", {})
	if NM.is_empty() or vel.length() < float(NM.min_mps):
		return vel
	var d := vel.normalized()
	for f: Node in SolidLink.fighters():
		var torso: Node3D = f.get("torso")
		if f == caster or torso == null or not is_instance_valid(torso):
			continue
		var c := torso.global_position
		var head: Node3D = f.get("head")
		var top: float = head.global_position.y + float(NM.top_m) if head != null and is_instance_valid(head) else c.y + float(NM.mid_top_m)
		# (his middle line, a vertical segment from the floor to the top of his head)
		var a := Vector3(c.x, fx.director.floor_y + float(NM.floor_m), c.z)
		var b := Vector3(c.x, top, c.z)
		var along := (Vector3(c.x, at.y, c.z) - at).dot(d)
		if along <= 0.0:
			continue
		var q := at + d * along
		var y := clampf(q.y, a.y, b.y)
		var axis_pt := Vector3(c.x, y, c.z)
		var miss := Vector3(q.x - axis_pt.x, 0.0, q.z - axis_pt.z).length()
		if q.y < a.y or q.y > b.y + float(NM.near_m):
			continue   # (over his hat by a hair is a near miss too: it strikes the hat or his head)
		if miss > float(NM.hit_m) and miss < float(NM.near_m):
			var side := Vector3(q.x - axis_pt.x, 0.0, q.z - axis_pt.z).normalized()
			var aim := axis_pt + side * float(NM.hit_m) * 0.5
			return (aim - at).normalized() * vel.length()
	return vel


## A piece of this cast met something: the first piece on a body is the cone's impact (its beat, the hitstop by the cone's
## momentum, the victim's kick, the sound, the school's body burst at that point); the first landings of chunks and shards
## on the floor raise the plan's dust and shatter puffs (burst.<school>.land_dust_max / shatter_max).
func _on_piece(p: Variant, info: Dictionary) -> void:
	if p.has_meta("mix") and is_instance_valid(p.get_meta("mix")):
		p.get_meta("mix").burst_contact(p, info)
	if fx == null or not is_instance_valid(fx) or fx.done:
		return
	var at: Vector3 = info.at
	var n: Vector3 = info.normal
	var m := fx.mult
	if String(info.kind) == "splash":
		_splash_fx(p, info)
	if bool(info.body) and bool(info.first):
		var H := dict("burst.hit")
		if hits == 0:
			fx._beat("impact")
			fx.director.governor.set_kind(fx.id, "impact")
			var J := fx.J * float(H.J_k)
			fx.director.feel.hit(J, {"charge": fx.charge})
			var klass := FeelService.klass_of(J, {"charge": fx.charge})
			if fx.view == "victim":
				fx.director.feel.victim_kick(klass, Vector3(-n.x, 0, -n.z))
			fx._cue("impact", at)
			if fx.director.cues.cues.has("impact_body"):
				fx._cue("impact_body", at)
			var n0 := fx.parts.size()
			fx._spawn(school + ".body", "burst_body", at, n, m * float(H.spawn_k), "")
			if info.get("part") is Node3D:   # (a VoxelPart, untyped: SolidLink)
				# (what the matter throws off him rides the part it struck: never left hanging where he stood)
				for qi in range(n0, fx.parts.size()):
					fx.ride((fx.parts[qi] as Dictionary).node, info.part)
		hits += 1
		return
	if bool(info.floor) and bool(info.first):
		var kind := "earth_land" if p.mat == "stone_chunk" else ("ice_shatter" if p.mat == "ice_shard" else "")
		if kind == "":
			return
		var most := int(dict("burst.earth").land_dust_max) if kind == "earth_land" else int(dict("burst.ice").shatter_max)
		if _lands >= most:
			return
		_lands += 1
		var sub := (value("burst.recipe." + school) as Array).size() + _lands
		for raw: Dictionary in value("burst.recipe." + kind):
			fx._spawn_spec(FxRecipes.to_spec(raw, m, fx.pal, school, fx.desat), "burst_" + kind, at, Vector3.UP, "", sub)


## How far down the cone (from the tip, along its aim) the first wizard standing in it is, less `gap`; INF with none.
func _front_max(gap: float) -> float:
	var inv := basis.inverse()
	var best := INF
	var side := float(dict("burst.solid").water.sheet_side_rad)
	var cw: Variant = fx.get_meta("caster_fighter") if fx.has_meta("caster_fighter") else null
	for f: Node in SolidLink.fighters():
		var torso: Node3D = f.get("torso")
		if f == cw or not is_instance_valid(torso):
			continue
		var q := inv * (torso.global_position - tip)
		var along := -q.z
		if along > 0.0 and absf(atan2(q.x, along)) < float(P.half) + side:
			best = minf(best, along - gap)
	return best


## Solid water: the drawn sheet stops burst.solid.water.sheet_gap_m short of the first wizard in the cone (past that
## the water is the solid blobs, which break on him into drops), so no rigid sheet ever floats at his chest.
func _sheet_max() -> float:
	var best := _front_max(float(dict("burst.solid").water.sheet_gap_m))
	return maxf(best, float(P.v) * 2.0) if best < INF else INF


## A water blob broke on what it met: it never passes, it bursts into drops thrown out along the surface it struck
## (burst.solid.water.spray: the school's body recipe, a share of it per blob, its seed the blob's own), and on a body the
## robe goes dark and glossy round the contact (the wound overlay's wet mode, once per part) and drips run off the part
## for a while (water's tail recipe riding the part, burst.solid.water.drip_s).
var _wet_parts := {}


func _splash_fx(p: Variant, info: Dictionary) -> void:
	var B: Dictionary = (dict("burst.solid").water as Dictionary)
	var at: Vector3 = info.at
	var n: Vector3 = info.normal
	var body := bool(info.body)
	var k := float(B.spray_body_k if body else B.spray_floor_k) * fx.mult
	var sub: int = 4000 + int(p.id)
	for sp: Dictionary in FxRecipes.specs("water.body", k, fx.pal, "water", fx.desat):
		var e := fx._spawn_spec(sp, "burst_splash", at + n * float(B.spray_off_m), (n + Vector3.UP * float(B.spray_up_k)).normalized(), "", sub)
		sub += 1
		if e != null and body:
			fx.ride(e, info.part)
	if not body:
		return
	var part: Node3D = info.part   # (a VoxelPart, untyped: SolidLink)
	if part == null or not is_instance_valid(part) or _wet_parts.has(part.get_instance_id()):
		return
	_wet_parts[part.get_instance_id()] = true
	fx.director.body_hit(fx, part, at, n)
	for sp: Dictionary in FxRecipes.specs("water.tail", float(B.drip_k) * fx.mult, fx.pal, "water", fx.desat):
		sp["emit_s"] = float(B.drip_s)
		var e := fx._spawn_spec(sp, "burst_drip", at - n * float(B.drip_off_m), Vector3.DOWN, "", 5000 + p.id)
		if e != null:
			fx.ride(e, part)


## The cone's drawn matter (the water sheet, its drops and crowns) ends at the first body in its way: nothing drawn goes on
## past a wizard (cone-local cubes behind a body's front, within his width and height, are left out). Every frame: he moves.
func cut_at_bodies(cubes: Array) -> Array:
	var S := dict("burst.solid")
	var inv := basis.inverse()
	var blocks := []
	for f: Variant in SolidLink.fighters():
		var torso: Node3D = f.torso
		if torso == null or not is_instance_valid(torso):
			continue
		var head: Node3D = f.head
		var q: Vector3 = inv * (torso.global_position - tip)
		var along := -q.z
		if along <= 0.0:
			continue
		var top: float = (head.global_position.y if head != null and is_instance_valid(head) else torso.global_position.y) + float(S.head_up_m) - tip.y
		blocks.append({"d": along - float(S.body_front_m), "th": atan2(q.x, along), "w": atan(float(S.body_half_m) / along), "top": top})
	if blocks.is_empty():
		return cubes
	var out := []
	for c: Array in cubes:
		var lp: Vector3 = c[0]
		var d := -lp.z
		var keep_it := true
		for b: Dictionary in blocks:
			if d > float(b.d) and lp.y < float(b.top) and absf(atan2(lp.x, maxf(d, 1e-3)) - float(b.th)) < float(b.w):
				keep_it = false
				break
		if keep_it:
			out.append(c)
	cut_n = maxi(cut_n, cubes.size() - out.size())
	return out


# ------------------------------------------------------------------------------------------------ per rendered frame

func _a() -> float:
	return fx.t * FPS - float(N)


## The one MultiMesh: before the release the gather (riding the wand tip), from the release the pinpoint and the cone.
func _draw_shape(_age: float) -> bool:
	var a := _a()
	if a < 0.0 or not _released:
		var aim := _aim_flat()
		shape.transform = Transform3D(SpellFx._basis_fwd(aim), fx.tip() + aim * VfxData.f("vfx.orb.reach_m"))
		shape.set_cubes(gather_cubes(school, fx.t * FPS / float(P.gather_f), P, fx.id, fx.pal))
		shape.set_fade(1.0, fx.dim)
		return true
	shape.transform = Transform3D(basis, tip)
	if a > float(plan.end):
		shape.set_cubes([])
		return false
	_cubes = cone_cubes(school, a, P, plan, fx.id, fx.pal)
	if solid:
		_cubes = cut_at_bodies(_cubes)
	peak_cubes = maxi(peak_cubes, _cubes.size())
	if school == "earth":
		var fill := float(dict("burst.exposure").earth)
		var sun := fx.pal.color("earth", "core")
		for cube: Array in _cubes:
			if float(cube[3]) == 0.0:
				cube[2] = (cube[2] as Color).lerp(sun, fill)
	shape.set_cubes(_cubes + pin_cubes(school, a, fx.size, is_spark(), fx.pal))
	# (every energy is already on its own curve: the envelope, the per-piece dissolve)
	var gain := float(dict("burst.exposure").get(school, 1.0)) if school in ["fire", "air", "ice"] else 1.0
	shape.set_fade(1.0, fx.dim * gain)
	if light > 0:
		var bl := dict("burst.light")
		var lead := float(((bl.per_school as Dictionary).get(school, bl) as Dictionary).get("lead", bl.lead))
		fx.director.lights.move(light, tip + (-basis.z) * front(a, P) * lead)
	return true


func _draw_fan(age: float) -> bool:
	var fc := fan_cubes(school, _a(), P, plan, fx.pal)
	if solid:
		fc = cut_at_bodies(fc)   # (the floor's frost and cracks end at his feet: nothing creeps on out behind him)
	fan.set_cubes(fc)
	fan.set_fade(1.0, fx.dim)
	return age < float((dict("burst." + school).fan as Dictionary).life_s)


func _draw_distort(_age: float) -> bool:
	var a := _a()
	var dz: Dictionary = dict("burst.distort")[school]
	var z := front(a, P) * (1.0 if school == "air" else cos(float(P.half)))
	distort.position = tip + (-basis.z) * z
	distort.radius = maxf(vox(int(P.vi)), z * tan(float(P.half)) * float(dz.radius_k))
	return distort.step(fx._dt)
