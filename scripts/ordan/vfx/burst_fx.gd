class_name BurstFx
extends RefCounted
## The BURST form (bible 4.2): the short cone in front of the caster, no aim. One per SpellFx of form "burst"; SpellFx
## hands it every 60-fps frame (frame()) and its parts call back every rendered frame (the cone moves smoothly; its
## texture steps at 15 Hz).
##   Gather   N-6..N   the glyph collapses into the tip and 6-10 motes of the school spiral in from 0.25 m
##   Release  N        a white pinpoint; the cone's front reaches its full length in 8 frames (ease-out)
##   Body     N+8..14  holds 6 frames at 70%
##   Tail     N+14..50 per school (the matter of earth, water and ice lives on: chunks rest, drops splat, frost melts)
## Per school (bible 4.2, 2.2): fire a fan of tongues that curl up at the tips and licks that rise; water a thick dark
## sheet with a white crest that breaks into falling drops at 60% of its length; earth grit and 3-6 seamed chunks that
## tumble in 90 deg steps and skid along the floor; air 3 stacked expanding rings and streaks; ice a fan of 5-9 two-tone
## shards and a frost fan creeping over the floor; telekinesis a lens wave (dark heart, bright rim) with ripples that
## pushes and lifts. The spark floor (variant "spark") is the same Burst at 50% size and 50% secondaries, without light.
## Whatever stands in the cone is struck on the frame the front reaches it: the SpellFx's own target (to / surface /
## on_impact) and the cast's extra contacts, set by the caller as meta "burst_contacts" before the first frame:
##   [{at: Vector3, surface: "stone" | "wood" | "body", on_hit: Callable(fx, point, normal, J)}]
## The drawing is static and deterministic: the same school, frame, size and seed give the same cubes (tests compare).
## Local frame of the cone: origin the tip at the release, -Z the aim (levelled), +Y world up; `fl` = the floor's y.
## Every number: data/vfx_burst.json ("burst.*"), with the shared ones read from data/vfx.json and data/tuning.json.

const FPS := 60.0
const DATA := "res://data/vfx_burst.json"

static var _table: Dictionary = {}

var fx: SpellFx
var school := "fire"
var N := 6                          # the release frame (the SpellFx's fire_f)
var P: Dictionary = {}              # the cone's parameters (see params())
var plan: Dictionary = {}
var tip := Vector3.ZERO
var basis := Basis.IDENTITY
var cone: VoxelShape = null
var gather: VoxelShape = null
var frost: VoxelShape = null
var distort: FxDistort = null
var light := -1
var contacts: Array = []            # {at, surface, d, done, cb, main}
var events: Array = []              # {a, kind, at (world), done}
var hits := 0
var peak_cubes := 0                 # (the budget's measure: the most cubes the cone drew in one frame)
var _decal_done := false
var _step := -1
var _cubes: Array = []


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


## The cone of a cast: L (m), half (rad), v (its voxel), size (index into the per-size arrays), k (L over a medium
## cone's), spark, fl (the floor's y in the cone's frame), and the beat frames.
static func params(size: int, spark: bool, floor_dy := -1.3) -> Dictionary:
	var base := Tuning.f("spell.radius_m.burst")
	var sr: Array = Tuning.arr("spell.size_radius")
	var sp := dict("burst.spark")
	var L := base * float(sr[size]) * (float(sp.size) if spark else 1.0)
	var steps: Array = value("burst.voxel_steps_m")
	var vm: Array = VfxData.arr("vfx.voxel_m")
	var vi := 0 if L < float(steps[0]) else (1 if L < float(steps[1]) else 2)
	var fr := frames()
	return {"L": L, "half": deg_to_rad(float((VfxData.arr("vfx.form.burst.cone"))[1]) * 0.5), "v": float(vm[vi]), "size": size,
		"k": L / (base * float(sr[1])), "spark": spark, "fl": floor_dy,
		"front_f": float(fr.front), "hold_f": float(fr.hold), "diss_f": float(fr.dissipate), "gather_f": float(fr.gather)}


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
	var u := clampf(d / float(p.L), 0.0, 1.0)
	if d > float(p.L) + 0.0001:
		return INF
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
	return float(VfxSeed.fnv(text) % 10000) / 10000.0


# ------------------------------------------------------------------------------------------------ the plan (fixed at the release)

## What the cone is made of, drawn once from the seed: tongues, drops, chunks, shards, frost branches, streaks.
static func make_plan(sc: String, p: Dictionary, seed_: int) -> Dictionary:
	var r := _rng(seed_, "plan")
	var half := float(p.half)
	var L := float(p.L)
	var out := {"end": float(p.front_f + p.hold_f + p.diss_f)}
	match sc:
		"fire":
			var F := dict("burst.fire")
			var n := int(_per_size(F.tongues, p))
			var tg := []
			for i in n:
				var th := half * (((float(i) + 0.5) / float(n)) * 2.0 - 1.0) + r.randf_range(-0.3, 0.3) * 2.0 * half / float(n)
				tg.append({"th": th, "ph": deg_to_rad(r.randf_range(float(F.elev_deg[0]), float(F.elev_deg[1]))),
					"len": r.randf_range(float(F.len[0]), float(F.len[1])), "w": int(_per_size(F.width_vox, p)),
					"roll": deg_to_rad(r.randf_range(-float(F.roll_deg), float(F.roll_deg)))})
			var lk := []
			for i in int(_per_size(F.licks, p)):
				lk.append({"t": r.randi_range(0, n - 1), "at": r.randf_range(float(F.lick_at[0]), float(F.lick_at[1])),
					"h": r.randi_range(int(F.lick_vox[0]), int(F.lick_vox[1])), "w": 2 if r.randf() < 0.6 else 3})
			out["tongues"] = tg
			out["licks"] = lk
		"water":
			var W := dict("burst.water")
			var ds := []
			var brk := float(W.break_at) * L
			for i in int(_per_size(W.drops, p)):
				var dd := L * r.randf_range(float(W.reach[0]), float(W.reach[1]))
				ds.append({"th": half * float(W.spread_k) * r.randf_range(-1.0, 1.0), "dy": r.randf_range(-0.12, 0.08) * L,
					"D": maxf(dd, brk + float(p.v)), "vox": r.randi_range(int(W.drop_vox[0]), int(W.drop_vox[1])),
					"crest": i % int(W.crest_every) == 0, "delay": r.randf_range(0.0, 4.0)})
			out["drops"] = ds
			var last := 0.0
			for dp: Dictionary in ds:
				last = maxf(last, _drop_land(dp, p) + float(W.splat_frames))
			out["end"] = maxf(float(out.end), last)
		"earth":
			var E := dict("burst.earth")
			var n := int(_per_size(E.chunks, p))
			var cells: Array = E.cells[clampi(int(p.size), 0, 2)]
			var g := -float(E.gravity)
			var ch := []
			for i in n:
				var th := half * float(E.spread_k) * (((float(i) + 0.5) / float(n)) * 2.0 - 1.0 + r.randf_range(-0.25, 0.25))
				var ph := deg_to_rad(r.randf_range(float(E.elev_deg[0]), float(E.elev_deg[1])))
				var D := L * r.randf_range(float(E.land[0]), float(E.land[1]))
				var hs := float(cells[1]) * float(p.v) * 0.5
				var yt := float(p.fl) + hs
				# (the launch speed that lands it D away: a ballistic lob under the school's heavy gravity)
				var s := sqrt(0.5 * g * D * D / (cos(ph) * cos(ph) * maxf(D * tan(ph) - yt, 0.05)))
				var tl := D / (s * cos(ph))
				var sh := s * cos(ph)
				var mu := float(E.friction) * g
				var ts := sh / mu
				var removed := []
				for q in 2:
					removed.append(Vector3i(r.randi_range(0, 1) * (int(cells[0]) - 1), r.randi_range(0, 1) * (int(cells[1]) - 1), r.randi_range(0, 1) * (int(cells[2]) - 1)))
				ch.append({"th": th, "ph": ph, "D": D, "s": s, "tl": tl * FPS, "sh": sh, "mu": mu, "ts": ts * FPS, "cells": cells, "removed": removed,
					"seed": r.randi(), "spin": 1 if r.randf() < 0.5 else -1})
			out["chunks"] = ch
			out["end"] = maxf(float(out.end), float(E.rest_frames) + float(E.sink_frames))
		"air":
			var A := dict("burst.air")
			var st := []
			for i in int(_per_size(A.streaks, p)):
				st.append({"th": half * r.randf_range(-0.95, 0.95), "ph": half * r.randf_range(-0.6, 0.6),
					"len": r.randf_range(float(A.streak_m[0]), float(A.streak_m[1])) * float(p.k),
					"spd": r.randf_range(float(A.streak_speed[0]), float(A.streak_speed[1])), "delay": r.randf_range(0.0, 5.0)})
			out["streaks"] = st
		"ice":
			var I := dict("burst.ice")
			var n := int(_per_size(I.shards, p))
			var sh := []
			var last := 0.0
			for i in n:
				var th := half * (((float(i) + 0.5) / float(n)) * 2.0 - 1.0) + r.randf_range(-0.2, 0.2) * 2.0 * half / float(n)
				var ph := deg_to_rad(r.randf_range(float(I.elev_deg[0]), float(I.elev_deg[1])))
				var D := L * r.randf_range(float(I.reach[0]), float(I.reach[1]))
				var stuck := false
				if ph < 0.0:
					var df := (float(p.fl) + float(p.v)) / sin(ph)
					if df > 0.0 and df < D:
						D = df
						stuck = true
				var hang := r.randf_range(float(I.hang_frames[0]), float(I.hang_frames[1]))
				var s := {"th": th, "ph": ph, "D": D, "stuck": stuck, "hang": hang,
					"len": _per_size(I.shard_m, p) * r.randf_range(0.8, 1.15), "hv": int(_per_size(I.half_vox, p))}
				s["drop"] = float(p.front_f) + hang
				var y0 := dir(th, ph).y * D
				s["land"] = INF if stuck else float(s.drop) + FPS * sqrt(2.0 * maxf(y0 - float(p.fl), 0.0) / -float(I.gravity))
				last = maxf(last, (float(I.stuck_frames) if stuck else float(s.land)) + float(I.melt_frames))
				sh.append(s)
			out["shards"] = sh
			var fr: Dictionary = I.frost
			var br := []
			var nb := int(_per_size(fr.branches, p))
			for i in nb:
				var th := half * (((float(i) + 0.5) / float(nb)) * 2.0 - 1.0) + r.randf_range(-0.15, 0.15) * half
				var reach := L * r.randf_range(float(fr.reach[0]), float(fr.reach[1]))
				var nseg := maxi(1, int((reach - float(fr.r0_m) * float(p.k)) / (float(fr.seg_m) * float(p.k))))
				var turns := []
				for s in nseg:
					turns.append(deg_to_rad(r.randf_range(-float(fr.turn_deg), float(fr.turn_deg))))
				br.append({"th": th, "turns": turns, "side": 1 if r.randf() < 0.5 else -1})
			out["frost"] = br
			out["end"] = maxf(float(out.end), last)
		"telekinesis":
			var T := dict("burst.telekinesis")
			out["end"] = maxf(float(out.end), float(T.ripples) * float(T.ripple_gap_frames) + float(T.ripple_frames))
	return out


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
				var d := dir(float(c.th), 0.0)
				out.append({"a": float(c.tl), "kind": "earth_land", "at": d * float(c.D) + Vector3.UP * float(p.fl)})
		"ice":
			for s: Dictionary in pl.get("shards", []):
				if bool(s.stuck) or float(s.land) == INF:
					continue
				var d := dir(float(s.th), float(s.ph))
				var at := d * float(s.D)
				out.append({"a": float(s.land), "kind": "ice_shatter", "at": Vector3(at.x, float(p.fl), at.z)})
	# (only the first few landings get an emitter of their own: the draw-call budget)
	out.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return float(x.a) < float(y.a))
	var most := int(dict("burst.earth").land_dust_max) if sc == "earth" else int(dict("burst.ice").shatter_max)
	return out.slice(0, most)


# ------------------------------------------------------------------------------------------------ drawing

## The gather: motes spiralling into the tip (u = 0..1 over the gather), in the tip's frame (-Z the aim).
static func gather_cubes(sc: String, u: float, p: Dictionary, seed_: int, pal: VfxPalette = null) -> Array:
	if pal == null:
		pal = VfxPalette.get_default()
	var G := dict("burst.gather")
	var layers: Array = (G.layers as Dictionary).get(sc, [["core", 1.5]])
	var n := int(_per_size(G.motes, p))
	var r := _rng(seed_, "gather")
	var vm: Array = VfxData.arr("vfx.voxel_m")
	var out := []
	var ui := clampf(u, 0.0, 1.0)
	var grow := clampf(ui * float(p.gather_f) / VfxData.f("vfx.pop_frames"), 0.0, 1.0)   # (C4: in over 3 frames)
	for i in n:
		var a0 := TAU * float(i) / float(n) + r.randf() * 0.4
		var r0 := float(G.r_m) * r.randf_range(0.8, 1.15) * sqrt(float(p.k))
		var lay: Array = layers[i % layers.size()]
		var rad := r0 * (1.0 - ui) * (1.0 - ui)
		var ang := a0 + TAU * float(G.turns) * ui
		var z := float(G.depth_m) * (1.0 - ui) * (1.0 if i % 2 == 0 else -1.0)
		var sz := float(vm[1]) if i % 3 == 0 else float(vm[0])
		var e := float(lay[1])
		out.append(VoxelShape.cube(Vector3(cos(ang) * rad, sin(ang) * rad, z), sz * grow * (1.0 - 0.4 * ui), pal.color(sc, String(lay[0])), e, 0.0 if e > 0.0 else 1.0))
	return out


## The cone `a` frames after the release (a float: slow motion draws between frames), in the cone's frame.
static func cone_cubes(sc: String, a: float, p: Dictionary, pl: Dictionary, seed_: int, pal: VfxPalette = null) -> Array:
	if pal == null:
		pal = VfxPalette.get_default()
	if a < 0.0:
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
		# TODO(blades): the Blades school is not in the toolkit on this base (no school data, palette or bolt yet), so it
		# has no Burst. When it lands: a fan of thin edge-lit slashes from the wand tip (a "blades" plan + data block
		# burst.blades, its own _blades() here), cutting what stands in the cone, no light, and a row in the lab's matrix.
	return []


static func _fire(a: float, p: Dictionary, pl: Dictionary, seed_: int, pal: VfxPalette) -> Array:
	var F := dict("burst.fire")
	var out := []
	var v := float(p.v)
	var fr := front(a, p)
	var tail_at := float(p.front_f + p.hold_f)
	var tail_u := clampf((a - tail_at) / float(p.diss_f), 0.0, 1.0)
	var rise := float(F.rise_mps) * maxf(0.0, a - float(p.front_f)) / FPS
	var rs := _rng(seed_, "fire", _texture_step(a))
	var core := pal.color("fire", "core")
	var accent := pal.color("fire", "accent")
	var body := pal.color("fire", "body")
	var edge := pal.color("fire", "edge")
	var jit := float(F.jitter_vox) * v
	var tg: Array = pl.tongues
	# The root: a tight bright wedge at the wand from which the tongues fan out (it goes first in the tail).
	var root := fr * float(F.root_k)
	if tail_u < 1.0 and root > v:
		var rows := int(root / v)
		for j in rows:
			var rr := float(j + 1) * v
			var nc := maxi(1, int(ceil(2.0 * float(p.half) * rr * (1.0 - tail_u) / v)))
			for c in nc:
				var th := float(p.half) * (((float(c) + 0.5) / float(nc)) * 2.0 - 1.0) * (1.0 - tail_u)
				var q := dir(th, 0.0) * rr + Vector3.UP * rise * 0.5
				var t01 := float(j) / float(maxi(rows, 1))
				out.append(VoxelShape.cube(q.snapped(Vector3.ONE * v * 0.5), v, core if t01 < 0.5 else accent, float(F.e_core) if t01 < 0.5 else float(F.e_base), 0.0))
	# The tongues: each from the root out to its reach, its tip curling up (fire rises), re-rolled at 15 Hz.
	for t: Dictionary in tg:
		var reach := fr * float(t.len) * rs.randf_range(0.92, 1.06)
		if reach < v * 3.0:
			continue
		var d := dir(float(t.th), float(t.ph))
		var across := Vector3(-d.z, 0.0, d.x).normalized().rotated(d, float(t.roll))
		var b0f := float(F.root_k) + tail_u * float(F.shrink_k)
		var lift := Vector3.UP * rise
		var b0 := d * reach * b0f + lift * 0.4
		var mid := d * reach * lerpf(b0f, 1.0, 0.55) + Vector3.UP * float(F.curl_k) * reach * 0.12 + lift * 0.7
		var tp := d * reach + Vector3.UP * (float(F.curl_k) * reach) + lift + Vector3(rs.randf_range(-1, 1), rs.randf_range(-1, 1), rs.randf_range(-1, 1)) * jit
		var w := int(t.w)
		var wm := maxi(1, int(ceil(float(w) * 0.6 * (1.0 - tail_u * 0.5))))
		HeroFx._strip(out, b0, mid, v, maxi(1, int(round(float(w) * (1.0 - tail_u * 0.5)))), wm, across,
			[[0.35, accent, float(F.e_base)], [1.0, body, float(F.e_mid)]])
		HeroFx._strip(out, mid, tp, v, wm, 1, across, [[0.55, body, float(F.e_mid)], [1.0, edge, float(F.e_tip)]])
	# The licks: short tongues standing up on the fan (3-8 voxels), leaning up and out; they climb away in the tail.
	for lk: Dictionary in pl.licks:
		var t: Dictionary = tg[int(lk.t)]
		var reach := fr * float(t.len)
		var at := float(lk.at)
		if reach * at < v * 4.0:
			continue
		var d := dir(float(t.th), float(t.ph))
		var base := d * reach * at + Vector3.UP * (float(F.curl_k) * reach * at * at + rise * (1.0 + at) + v)
		var h := (float(lk.h) + float(rs.randi_range(-1, 1))) * v * clampf(fr / float(p.L) * 1.4, 0.0, 1.0) * (1.0 - tail_u * 0.6)
		if h < v:
			continue
		var tp := base + Vector3.UP * h + d * h * 0.25
		HeroFx._strip(out, base, tp, v, int(lk.w), 1, Vector3(-d.z, 0.0, d.x).normalized(),
			[[0.3, accent, float(F.e_base)], [0.7, body, float(F.e_mid)], [1.0, edge, float(F.e_tip)]])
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
	var crest := pal.color("water", "core")
	var spray := pal.color("water", "accent")
	var body := pal.color("water", "body")
	var deep := pal.color("water", "edge")
	var sheen := float(W.sheen)
	var tail_at := float(p.front_f + p.hold_f)
	var tear_u := clampf((a - tail_at) / float(W.tear_frames), 0.0, 1.0)
	var fl := float(p.fl)
	# The sheet: rows from its back edge to its leading edge (never past the break line), each row an arc across the
	# cone; it sags under gravity (the further out, the longer it has fallen), its leading rows a white crest.
	var r_front := minf(fr, brk)
	var r_back := maxf(v, fr - float(W.sheet_k) * L)
	if r_front > r_back:
		var rows := int((r_front - r_back) / v)
		for j in rows + 1:
			var rr := r_front - float(j) * v
			var lead := j < int(W.rows)
			if not lead and j % int(W.row_step) != 0:
				continue
			var nc := maxi(1, int(ceil(2.0 * float(p.half) * float(W.spread_k) * rr / v)))
			for c in nc:
				var th := float(p.half) * float(W.spread_k) * (((float(c) + 0.5) / float(nc)) * 2.0 - 1.0)
				var q := dir(th, 0.0) * rr
				var y := rr * tanel - fall * (rr / maxf(fr, 0.01))
				if tear_u > 0.0:
					var h := _hash01("w|%d|%d|%d" % [seed_, j, c])
					if h < tear_u:
						# (a torn piece peels away and falls faster than the sheet)
						var since := (a - tail_at - h * float(W.tear_frames)) / FPS
						y -= 0.5 * g * since * since * 2.0
				if y < fl - v:
					continue
				var flat := y < fl
				y = maxf(y, fl)
				var p3 := Vector3(q.x, y, q.z).snapped(Vector3.ONE * v * 0.5)
				var sz := v * (0.6 if flat else 1.0)
				if lead and fr <= brk + v:
					out.append(VoxelShape.cube(p3, sz, crest, float(W.e_crest), 0.0))
				else:
					out.append(VoxelShape.cube(p3, sz, body if (j / 2) % 2 == 0 else deep, 0.0, 1.0, sheen))
	# The drops: beyond the break line the sheet is drops on arcs that come down; on the floor they splat flat.
	if fr > brk:
		var birth := reach_frame(brk, p)
		for dp: Dictionary in pl.drops:
			var ab := birth + float(dp.delay)
			if a < ab:
				continue
			var dd := float(dp.D)
			var u := ease_out((a - ab) / (float(p.front_f) * 0.9))
			var rr := lerpf(brk, dd, u)
			var q := dir(float(dp.th), 0.0) * rr
			var land := _drop_land(dp, p)
			var sz := v * float(dp.vox)
			if a < land:
				var y := rr * tanel + float(dp.dy) * u - fall
				var p3 := Vector3(q.x, maxf(y, fl + sz * 0.5), q.z)
				out.append(VoxelShape.cube(p3, sz, body if int(dp.vox) > 1 else deep, 0.0, 1.0, sheen))
				if bool(dp.crest):
					out.append(VoxelShape.cube(p3 + Vector3.UP * (sz * 0.5 + v * 0.25), v * 0.5, spray, float(W.e_spray), 0.0))
			else:
				var s := 1.0 - (a - land) / float(W.splat_frames)
				if s <= 0.0:
					continue
				var pf := Vector3(q.x, fl + v * 0.15, q.z)
				for o: Vector3 in [Vector3.ZERO, Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]:
					out.append(VoxelShape.cube(pf + o * sz * (1.0 + (1.0 - s)), sz * 0.7 * s, body, 0.0, 1.0, sheen))
	return out


static func _earth(a: float, p: Dictionary, pl: Dictionary, seed_: int, pal: VfxPalette) -> Array:
	var E := dict("burst.earth")
	var out := []
	var v := float(p.v)
	var fl := float(p.fl)
	var g := -float(E.gravity)
	var cols := [pal.color("earth", "body"), pal.color("earth", "accent"), pal.color("earth", "edge")]
	var seam := pal.color("earth", "core")
	# The release: the seams flash as a cross at the tip for 2 frames (no ring: earth is a dust puff at the release).
	if a < float(E.flash_frames):
		var cl := float(E.cross_m) * sqrt(float(p.k))
		for d: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN]:
			HeroFx._strip(out, Vector3.ZERO, d * cl, float(VfxData.arr("vfx.voxel_m")[0]), 2, 1, Vector3.BACK, [[1.0, seam, float(E.flash_energy)]])
	var rest := float(E.rest_frames)
	var sink := float(E.sink_frames)
	for c: Dictionary in pl.chunks:
		var ff := a
		var d := dir(float(c.th), 0.0)
		var across := Vector3(-d.z, 0.0, d.x).normalized()
		var t := ff / FPS
		var x := 0.0
		var y := 0.0
		var steps := 0
		var cells: Array = c.cells
		var hs := float(cells[1]) * v * 0.5
		var tl := float(c.tl)
		if ff < tl:
			x = float(c.s) * cos(float(c.ph)) * t
			y = float(c.s) * sin(float(c.ph)) * t - 0.5 * g * t * t
			steps = int(floorf(ff / float(E.rot_step_frames)))
		else:
			var tau := minf((ff - tl), float(c.ts)) / FPS
			x = float(c.D) + float(c.sh) * tau - 0.5 * float(c.mu) * tau * tau
			y = fl + hs
			steps = int(floorf(tl / float(E.rot_step_frames))) + int(floorf(minf(ff - tl, float(c.ts)) / float(E.skid_step_frames)))
		var shrink := 1.0
		if ff > rest:
			shrink = clampf(1.0 - (ff - rest) / sink, 0.0, 1.0)
			y -= hs * (1.0 - shrink)
			if shrink <= 0.0:
				continue
		# (the seams: lit while the magic is in it, one flash as it lands, then they die to dark cracks)
		var se := float(E.seam_energy)
		if ff >= tl:
			var since := ff - tl
			se = float(E.flash_energy) if since < float(E.flash_frames) else float(E.seam_energy) * maxf(0.0, 1.0 - (since - float(E.flash_frames)) / float(E.seam_die_frames))
		var rot := Basis(across, -PI * 0.5 * float(steps) * float(c.spin))
		var centre := d * x + Vector3.UP * y
		var nx := int(cells[0])
		var ny := int(cells[1])
		var nz := int(cells[2])
		var mid := nx / 2   # (two seams crossing through the block: bright lines between dark squares)
		for i in nx:
			for j in ny:
				for kk in nz:
					if (c.removed as Array).has(Vector3i(i, j, kk)):
						continue
					var lp := Vector3(float(i) - float(nx - 1) * 0.5, float(j) - float(ny - 1) * 0.5, float(kk) - float(nz - 1) * 0.5) * v
					var wp := centre + rot * lp
					var is_seam := (i == mid and j == ny / 2) or (j == ny / 2 and kk == nz - 1) if nx >= 3 else (i == 0 and j == 0)
					if is_seam and se > 0.05:
						out.append(VoxelShape.cube(wp, v * shrink, seam, se, 0.0))
					else:
						var ci := VfxSeed.fnv("e|%d|%d|%d|%d" % [int(c.seed), i, j, kk]) % 3
						out.append(VoxelShape.cube(wp, v * shrink, cols[ci] if not is_seam else cols[2], 0.0, 1.0))
	return out


static func _air(a: float, p: Dictionary, pl: Dictionary, seed_: int, pal: VfxPalette) -> Array:
	var A := dict("burst.air")
	var out := []
	var vs := float(VfxData.arr("vfx.voxel_m")[0]) * (2.0 if float(p.v) > 0.075 else 1.0)
	var L := float(p.L)
	var th := tan(float(p.half))
	var body := pal.color("air", "body")
	var core := pal.color("air", "core")
	var edge := pal.color("air", "edge")
	# Three stacked pressure rings (thin ellipses) chase each other down the cone, growing; past their middle they thin
	# out: dashes drop out and the energy falls.
	for i in int(A.rings):
		var ai := a - float(i) * float(A.ring_gap_frames)
		if ai < 0.0:
			continue
		var u := ai / float(A.ring_frames)
		if u >= 1.0:
			continue
		var Li := L * (1.0 - 0.15 * float(i))
		var z := Li * ease_out(ai / float(p.front_f))
		var r := float(A.ring_r0_m) * sqrt(float(p.k)) + th * z * (1.0 + 0.3 * maxf(0.0, u - float(A.thin_after)))
		var thin := maxf(0.0, (u - float(A.thin_after)) / (1.0 - float(A.thin_after)))
		var dash := float(A.dash_m) * sqrt(float(p.k)) * (1.0 + 2.0 * thin)
		var e := float(A.e_ring) * (1.0 - thin)
		var n := maxi(8, int(TAU * r * float(A.ring_aspect) / dash))
		for q in n:
			var ang := TAU * float(q) / float(n)
			out.append(VoxelShape.cube(Vector3(cos(ang) * r * float(A.ring_aspect), sin(ang) * r, -z), vs, body if q % 4 != 0 else edge, e, 0.0))
	# Streaks: thin lines racing ahead inside the cone, a white head and a pale tail; they thin and are gone.
	for s: Dictionary in pl.streaks:
		var as_ := a - float(s.delay)
		if as_ < 0.0:
			continue
		var u := as_ / float(A.streak_frames)
		if u >= 1.0:
			continue
		var d := dir(float(s.th), float(s.ph))
		var head := L * float(s.spd) * ease_out(as_ / (float(p.front_f) * 1.3))
		var ln := float(s.len) * (1.0 - u)
		if ln < vs:
			continue
		HeroFx._strip(out, d * maxf(head - ln, 0.0), d * head, vs, 1, 1, Vector3(-d.z, 0, d.x).normalized(),
			[[0.75, body, float(A.e_streak) * (1.0 - u)], [1.0, core, float(A.e_streak) * 1.3 * (1.0 - u)]])
	return out


## One ice shard in its own frame (-Z its point): a diamond cross-section stepped along its length, the upper facets
## light, the lower mid and dark, the corner ridges dark edge lines; a star glint at its point when `glint`.
static func shard_cubes(len_m: float, hv: int, v: float, glint: bool, pal: VfxPalette) -> Array:
	var I := dict("burst.ice")
	var out := []
	var n := maxi(3, int(round(len_m / v)))
	for c in n + 1:
		var s := float(c) / float(n)
		var w := int(round(float(hv) * clampf(minf(s * 2.6, (1.0 - s) * 2.0), 0.0, 1.0)))
		var z := -len_m * 0.5 + s * len_m
		if w == 0:
			out.append(VoxelShape.cube(Vector3(0, 0, z), v, pal.color("ice", "accent"), float(I.e_facet), 1.0))
			continue
		for x in range(-w, w + 1):
			var ys: Array = [0] if absi(x) == w else [w - absi(x), -(w - absi(x))]
			for yy: int in ys:
				var y := yy
				var ridge := x == 0 or y == 0
				var p3 := Vector3(float(x), float(y), 0.0) * v + Vector3(0, 0, z)
				if ridge:
					out.append(VoxelShape.cube(p3, v, pal.color("ice", "edge"), float(I.e_edge), 0.0))
				elif y > 0:
					out.append(VoxelShape.cube(p3, v, pal.color("ice", "accent"), float(I.e_facet), 1.0))
				else:
					out.append(VoxelShape.cube(p3, v, pal.color("ice", "body") if x < 0 else pal.color("ice", "matter"), float(I.e_low), 1.0))
	if glint:
		var sv := v * 0.5
		var nose := Vector3(0, 0, -len_m * 0.5 - sv)
		for d: Vector3 in [Vector3.ZERO, Vector3.UP, Vector3.DOWN, Vector3.LEFT, Vector3.RIGHT]:
			out.append(VoxelShape.cube(nose + d * sv * 1.5, sv, pal.color("ice", "core"), float(I.e_glint), 0.0))
	return out


static func _ice(a: float, p: Dictionary, pl: Dictionary, seed_: int, pal: VfxPalette) -> Array:
	var I := dict("burst.ice")
	var out := []
	var v := float(p.v)
	var fl := float(p.fl)
	var g := -float(I.gravity)
	for s: Dictionary in pl.shards:
		var d := dir(float(s.th), float(s.ph))
		var dist := float(s.D) * ease_out(a / float(p.front_f))
		var pos := d * dist
		var shrink := 1.0
		var b := SpellFx._basis_fwd(d)
		if bool(s.stuck):
			if a > float(I.stuck_frames):
				shrink = clampf(1.0 - (a - float(I.stuck_frames)) / float(I.melt_frames), 0.0, 1.0)
		else:
			if a > float(s.drop):
				var t := (a - float(s.drop)) / FPS
				pos.y -= 0.5 * g * t * t
				# (it tips nose-down as it falls: still in steps of 45 deg, ice is crisp)
				var tilt := floorf(clampf(t * 4.0, 0.0, 1.0) * 2.0) * PI * 0.25
				b = SpellFx._basis_fwd((d + Vector3.DOWN * tan(tilt)).normalized())
			if a > float(s.land):
				shrink = clampf(1.0 - (a - float(s.land)) / float(I.melt_frames), 0.0, 1.0)
				pos.y = maxf(pos.y, fl + v)
		if shrink <= 0.0:
			continue
		var glint := a >= float(p.front_f) and a < float(p.front_f) + float(I.glint_frames)
		for c: Array in shard_cubes(float(s.len) * shrink, int(s.hv), v, glint, pal):
			c[0] = pos + b * (c[0] as Vector3)
			out.append(c)
	return out


## The frost fan on the floor (ice): branches creep out from the caster's feet in stepped segments with twigs at +-45
## deg, a glint on each growing tip; it melts (the cubes shrink, the oldest last) over its last seconds. `a` frames after
## the release; local to the cone's frame (floor at fl).
static func frost_cubes(a: float, p: Dictionary, pl: Dictionary, pal: VfxPalette = null) -> Array:
	if pal == null:
		pal = VfxPalette.get_default()
	var fr: Dictionary = dict("burst.ice").frost
	var out := []
	if a < 0.0:
		return out
	var v := float(VfxData.arr("vfx.voxel_m")[1]) if float(p.v) < 0.075 else float(p.v)
	var y := float(p.fl) + v * 0.3
	var life_f := float(fr.life_s) * FPS
	var melt_f := float(fr.melt_s) * FPS
	if a >= life_f:
		return out
	var segs := 1 + int(floorf(a / float(fr.seg_frames)))
	var seg := float(fr.seg_m) * float(p.k)
	var twig := float(fr.twig_m) * float(p.k)
	for b: Dictionary in pl.get("frost", []):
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
				# (the tips melt first: each cell's share of the melt by how far out it is)
				var out_k := float(s) / float(maxi(turns.size(), 1))
				melt = clampf((life_f - a) / melt_f * 1.6 - out_k * 0.6, 0.0, 1.0)
			if melt <= 0.0:
				q = q2
				continue
			# (built on the full grid, then each cube shrinks: the steps never change while it melts)
			var seg_cubes := []
			HeroFx._strip(seg_cubes, q, q2, v, 1, 1, Vector3(-d.z, 0, d.x), [[1.0, pal.color("ice", "accent"), float(fr.e)]], 1.0)
			if s % 2 == 0:
				var sd := d.rotated(Vector3.UP, PI * 0.25 * float(b.side) * (1.0 if (s / 2) % 2 == 0 else -1.0))
				HeroFx._strip(seg_cubes, q2, q2 + sd * twig, v, 1, 1, Vector3(-sd.z, 0, sd.x), [[1.0, pal.color("ice", "body"), float(fr.e) * 0.8]], 1.0)
			for c: Array in seg_cubes:
				c[1] = float(c[1]) * melt
				out.append(c)
			q = q2
		# (the growing tip's glint: a cross of S voxels for its first frames)
		if segs <= turns.size():
			var since := a - float(segs - 1) * float(fr.seg_frames)
			if since < float(fr.glint_frames):
				var sv := float(VfxData.arr("vfx.voxel_m")[0])
				for o: Vector3 in [Vector3.ZERO, Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK, Vector3.UP]:
					out.append(VoxelShape.cube(q + Vector3.UP * sv + o * sv, sv, pal.color("ice", "core"), float(fr.e_tip), 0.0))
	return out


static func _tk(a: float, p: Dictionary, pl: Dictionary, seed_: int, pal: VfxPalette) -> Array:
	var T := dict("burst.telekinesis")
	var out := []
	var v := float(p.v)
	var L := float(p.L)
	var half := float(p.half)
	var rim_c := pal.color("telekinesis", "core")
	var body := pal.color("telekinesis", "body")
	var edge := pal.color("telekinesis", "edge")
	var heart := edge.darkened(0.55)
	# The lens wave: the cone's cap pressing forward, a bright thin rim round a dark heart, a faint halo outside; it
	# keeps going a little at the ripple speed (smooth, uncanny) while it fades.
	var wf := float(T.wave_frames)
	if a < wf:
		var drift := VfxData.f("vfx.distort.ripple_speed_mps") * maxf(0.0, a - float(p.front_f)) / FPS
		var z := front(a, p) * cos(half) + drift
		var r := z * tan(half)
		var fade := clampf(1.0 - maxf(0.0, a - float(p.front_f)) / (wf - float(p.front_f)), 0.0, 1.0)
		if r > v:
			var n := maxi(12, int(TAU * r / v))
			for q in n:
				var ang := TAU * float(q) / float(n)
				out.append(VoxelShape.cube(Vector3(cos(ang) * r, sin(ang) * r, -z).snapped(Vector3.ONE * v * 0.5), v, rim_c if q % 3 != 0 else body,
					(float(T.e_rim) if q % 3 != 0 else float(T.e_body)) * fade, 0.0))
			var nh := maxi(12, int(TAU * r * float(T.halo_k) / v))
			for q in nh:
				if q % 2 == 1:
					continue
				var ang := TAU * float(q) / float(nh)
				out.append(VoxelShape.cube(Vector3(cos(ang), sin(ang), 0.0) * r * float(T.halo_k) + Vector3(0, 0, -z + v), v, edge, float(T.e_halo) * fade, 0.0))
			# (the heart: dark shaded cells, sparse, a step behind the rim: the lens is concave)
			var hr := r * float(T.heart_k)
			var hn := int(hr / v)
			var every := int(T.heart_every)
			for i in range(-hn, hn + 1):
				for j in range(-hn, hn + 1):
					if (i + j) % every != 0 or Vector2(i, j).length() * v > hr:
						continue
					out.append(VoxelShape.cube(Vector3(float(i) * v, float(j) * v, -z + v * 2.0), v * fade, heart, 0.0, 1.0))
	# Ripples: thinner dashed rims following the wave at a constant speed, fading as they go.
	for k in int(T.ripples):
		var ak := a - float(k + 1) * float(T.ripple_gap_frames)
		if ak < 0.0:
			continue
		var u := ak / float(T.ripple_frames)
		if u >= 1.0:
			continue
		var z := L * u
		var r := maxf(z * tan(half), v * 2.0)
		var n := maxi(10, int(TAU * r / v))
		for q in n:
			if q % 2 == 1:
				continue
			var ang := TAU * float(q) / float(n)
			out.append(VoxelShape.cube(Vector3(cos(ang) * r, sin(ang) * r, -z), v, body, float(T.e_body) * (1.0 - u), 0.0))
	return out


# ------------------------------------------------------------------------------------------------ the instance (rides a SpellFx)

func _init(fx_: SpellFx) -> void:
	fx = fx_
	school = fx.school
	N = fx.fire_f


## One 60-fps frame of the effect (SpellFx._burst_frame).
func frame(k: int) -> void:
	if k == 1:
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


func _begin() -> void:
	var aim := Vector3(fx.aim.x, 0.0, fx.aim.z)
	aim = aim.normalized() if aim.length() > 0.01 else Vector3.FORWARD
	basis = SpellFx._basis_fwd(aim)
	tip = fx.tip() + aim * VfxData.f("vfx.orb.reach_m")
	P = params(fx.size, is_spark(), fx.director.floor_y - tip.y)
	fx.phase = "charge"
	gather = VoxelShape.new()
	gather.name = "BurstGather"
	fx.add_child(gather)
	fx._part(gather, "call", (float(P.gather_f) + 1.0) / FPS, {"fn": _draw_gather})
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
	fx._cue("release", tip)
	# The pinpoint: white, full on N, half by N+2 (bible 4.1 release, 4.2 "pinpoint + the cone front").
	var pin := VoxelShape.new()
	var fl: Dictionary = VfxData.dict("vfx.flash.release")
	var vs := float(VfxData.arr("vfx.voxel_m")[0])
	var cubes := []
	for q: Vector3 in VoxelShape.shell_cells(Vector3.ONE * float(fl.radius_m) * (1.0 + float(fl.size_k) * float(fx.size)) * (float(dict("burst.spark").size) if is_spark() else 1.0), vs):
		cubes.append(VoxelShape.cube(q, vs, fx.pal.color(school, "core"), float(fl.energy), 0.0))
	pin.set_cubes(cubes)
	pin.position = tip
	fx.add_child(pin)
	fx._part(pin, "flash", float(fl.frames) / FPS, {})
	# The cone itself: one shape redrawn every rendered frame.
	cone = VoxelShape.new()
	cone.name = "BurstCone_" + school
	cone.transform = Transform3D(basis, tip)
	fx.add_child(cone)
	fx._part(cone, "call", (float(plan.end) + 2.0) / FPS, {"fn": _draw_cone})
	if school == "ice":
		frost = VoxelShape.new()
		frost.name = "BurstFrost"
		frost.transform = Transform3D(basis, tip)
		fx.add_child(frost)
		fx._part(frost, "call", float(dict("burst.ice").frost.life_s), {"fn": _draw_frost})
	if (school == "air" or school == "telekinesis") and not is_spark():
		distort = FxDistort.make("ring" if school == "air" else "lens", 0.3, (float(P.front_f) + float(P.hold_f) + 6.0) / FPS, fx.pal.color(school, "core"), fx.director.low_graphics)
		distort.position = tip
		fx.add_child(distort)
		fx._part(distort, "call", distort.life, {"fn": _draw_distort})
	_secondaries()
	if not is_spark():
		var li: Dictionary = VfxData.school(school, "light")
		var bl := dict("burst.light")
		if float(li.energy) > 0.0:
			light = fx.director.lights.request("impact", fx.pal.color(school, "light"), float(li.energy) * fx.light_k * float(bl.mult), float(li.range), tip,
				{"flicker_hz": float(li.flicker_hz), "flicker_amp": float(li.flicker_amp)})
	if fx.view == "caster":
		fx.director.feel.release_kick(fx.size, fx.charge, true)
	events = events_of(school, P, plan)
	for e: Dictionary in events:
		e["done"] = false
	_contacts()
	fx.end_f = N + int(ceil(float(plan.end)))


## The cone's secondaries: the school's emitters thrown into the cone (data "burst.recipe.<school>"), scaled by the
## cast's size and charge (fx.mult), halved for the spark; their speeds scale with the cone's length.
func _secondaries() -> void:
	var m := fx.mult * (float(dict("burst.spark").secondaries) if is_spark() else 1.0)
	var aim := -basis.z
	var k := float(P.k)
	var spec_of := func(raw: Dictionary) -> Dictionary:
		var sp := FxRecipes.to_spec(raw, m, fx.pal, school, fx.desat)
		if sp.has("speed") and not bool(raw.get("world_up", false)):
			sp["speed"] = (sp.speed as Vector2) * k
		return sp
	var sub := 0
	match school:
		"air":
			# (the floor's dust blown out along the cone)
			for raw: Dictionary in value("burst.recipe.air"):
				var at := tip + aim * float(P.L) * 0.2
				at.y = fx.director.floor_y + 0.05
				fx._spawn_spec(spec_of.call(raw), "burst_floor", at, aim, "", sub)
				sub += 1
		"telekinesis":
			# (stones pulled out of the floor where the wave passes: they hang, then drop)
			var T := dict("burst.telekinesis")
			for at_k: float in T.lift_at:
				var at := tip + aim * float(P.L) * at_k
				at.y = fx.director.floor_y + 0.04
				for raw: Dictionary in value("burst.recipe.telekinesis"):
					var sp: Dictionary = spec_of.call(raw)
					fx._pending.append({"at": fx.t + reach_frame(float(P.L) * at_k, P) / FPS, "spec": sp, "beat": "burst_lift", "sub": sub, "anchor": at, "fwd": Vector3.UP, "follow": ""})
					sub += 1
		_:
			for raw: Dictionary in value("burst.recipe." + school):
				var sp: Dictionary = spec_of.call(raw)
				var dl := float(sp.get("delay_s", 0.0))
				if dl > 0.0:
					fx._pending.append({"at": fx.t + dl, "spec": sp, "beat": "burst_cone", "sub": sub, "anchor": tip, "fwd": aim, "follow": ""})
				else:
					fx._spawn_spec(sp, "burst_cone", tip, aim, "", sub)
				sub += 1
	if school == "fire":
		# (the school's own tail along the cone: smoke and embers rising off the fan)
		for at_k: float in [0.45, 0.85]:
			fx._spawn(school + ".tail", "burst_tail", tip + aim * float(P.L) * at_k, aim, m * 0.5, "", false, 1.0, "", (float(P.front_f) + float(P.hold_f)) / FPS)


## Who is struck: the SpellFx's own target, then the caller's contacts (meta "burst_contacts").
func _contacts() -> void:
	contacts = []
	var aim := -basis.z
	var H := dict("burst.hit")
	var add := func(at: Vector3, surface: String, cb: Callable, main: bool) -> void:
		var rel := at - tip
		var d := rel.dot(aim)
		var flat := Vector3(rel.x, 0.0, rel.z)
		var ang := rad_to_deg(flat.angle_to(aim)) if flat.length() > 0.01 else 0.0
		if d <= 0.0 or d > float(P.L) + float(H.reach_slack_m) or ang > rad_to_deg(float(P.half)) + float(H.angle_slack_deg):
			return
		contacts.append({"at": at, "surface": surface, "d": minf(d, float(P.L)), "cb": cb, "main": main, "done": false})
	if fx.surface != "none":
		add.call(fx.to, fx.surface, fx.on_impact, true)
	for c: Dictionary in fx.get_meta("burst_contacts", []):
		add.call(c.at as Vector3, String(c.get("surface", "stone")), c.get("on_hit", Callable()), false)


func _hits(a: float) -> void:
	var H := dict("burst.hit")
	var fr := front(a, P)
	for c: Dictionary in contacts:
		if bool(c.done) or fr < float(c.d):
			continue
		c.done = true
		var at: Vector3 = c.at
		var n := basis.z
		var J := fx.J * float(H.J_k) * (float(dict("burst.spark").size) if is_spark() else 1.0)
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
		if fx.director.cues.cues.has(sc):
			fx._cue(sc, at)
		if String(c.surface) == "body":
			fx._spawn(school + ".body", "burst_body", at, n, m * 0.6, "")
		else:
			fx._spawn("surface." + String(c.surface), "burst_surface", at, n, m * 0.6, "")
		var cb: Callable = c.cb
		if cb.is_valid():
			cb.call(fx, at, n, J)


func _events(a: float) -> void:
	var m := fx.mult * (float(dict("burst.spark").secondaries) if is_spark() else 1.0)
	var sub := 40
	for e: Dictionary in events:
		sub += 1
		if bool(e.done) or a < float(e.a):
			continue
		e.done = true
		var at: Vector3 = tip + basis * (e.at as Vector3)
		at.y = fx.director.floor_y + 0.02
		for raw: Dictionary in value("burst.recipe." + String(e.kind)):
			fx._spawn_spec(FxRecipes.to_spec(raw, m, fx.pal, school, fx.desat), "burst_" + String(e.kind), at, Vector3.UP, "", sub)


func _decal() -> void:
	_decal_done = true
	if is_spark():
		return
	var D := dict("burst.decal")
	var at := tip + (-basis.z) * float(P.L) * float(D.at)
	at.y = fx.director.floor_y
	var kind := String(VfxData.school(school, "decal"))
	var kinds: Dictionary = VfxData.dict("vfx.decal.kinds")
	var size_m := float((kinds.get(kind, {}) as Dictionary).get("size_m", 1.0))
	fx.director.decals.place(kind, at, Vector3.UP, float(P.L) * float(D.size_k) / size_m, fx.id)


# ------------------------------------------------------------------------------------------------ per rendered frame

func _a() -> float:
	return fx.t * FPS - float(N)


func _draw_gather(_age: float) -> bool:
	var ff := fx.t * FPS
	var u := ff / float(P.gather_f)
	if u >= 1.0:
		gather.set_cubes([])
		return false
	gather.set_cubes(gather_cubes(school, u, P, fx.id, fx.pal))
	var aim := Vector3(fx.aim.x, 0.0, fx.aim.z).normalized()
	gather.transform = Transform3D(SpellFx._basis_fwd(aim), fx.tip() + aim * VfxData.f("vfx.orb.reach_m"))
	gather.set_fade(1.0, fx.dim)
	return true


func _draw_cone(_age: float) -> bool:
	var a := _a()
	if a > float(plan.end):
		cone.set_cubes([])
		return false
	_cubes = cone_cubes(school, a, P, plan, fx.id, fx.pal)
	peak_cubes = maxi(peak_cubes, _cubes.size())
	cone.set_cubes(_cubes)
	# (matter keeps its value; energy fades on the envelope: C1)
	cone.set_fade(sqrt(envelope(a, P)) if school != "earth" and school != "water" else 1.0, fx.dim)
	if light > 0:
		fx.director.lights.move(light, tip + (-basis.z) * front(a, P) * float(dict("burst.light").lead))
	return true


func _draw_frost(age: float) -> bool:
	var a := _a()
	var c := frost_cubes(a, P, plan, fx.pal)
	frost.set_cubes(c)
	frost.set_fade(1.0, fx.dim)
	return age < float(dict("burst.ice").frost.life_s)


func _draw_distort(_age: float) -> bool:
	var a := _a()
	var z := front(a, P) * (1.0 if school == "air" else cos(float(P.half)))
	distort.position = tip + (-basis.z) * z
	distort.radius = maxf(0.15, z * tan(float(P.half)))
	return distort.step(fx._dt)
