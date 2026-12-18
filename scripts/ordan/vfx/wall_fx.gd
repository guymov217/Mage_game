class_name WallFx
extends RefCounted
## The WALL form (bible 4.4): a barrier square to the view at the crosshair, 2.4 m long (x size), 1.9 m tall, 0.3 m
## thick, 6 s (x2 with two loops). One per SpellFx of form "wall"; SpellFx hands it every 60-fps frame (frame()) and
## every rendered frame (update(): the comet moves smoothly; the wall's texture steps at 15 Hz).
##   Aim       charge      the floor line preview: the wall's footprint as a 1-voxel line of the school at 40%, corner ticks
##   Release   N           the orb leaves the wand and arcs to the target point in 8 frames as a small comet
##   Rise      N+8..N+26   the wall rises one voxel row (0.1 m) a frame from the floor, the school's skirt at its base
##   Hold      6 s         the school's idle; hit reactions; damage states at 66% and 33% of its durability
##   Break     30 frames   per school (expired or broken), never a fade-out pop; then what it leaves (smoke, puddle, rubble)
## Per school (bible 4.4, 2.2): fire a see-through curtain of tongues that collapses into the floor as smoke; water a
## falling sheet with a white foam lip that washes 1 m forward into a puddle; earth the sp_wall_stone art (Breakable
## cover) with glowing seams that cracks at 66/33% and breaks into its chunks; air a curtain of open vertical streaks
## with refraction that disperses as 3 gust spirals; ice the sp_wall_ice art (Breakable cover) with glints that cracks
## with white lines and shatters into crisp shards; telekinesis a pane of warped space in a violet frame that closes
## like an iris.
## Missiles (watch()): fire lets them through and they catch fire; air deflects them upward; telekinesis slows and bends
## them; water, earth and ice stop them on their face (the bolt's own impact plays there and calls hit()).
## The drawing is static and deterministic (draw()): the same school, rows, step, state, hits and frame give the same
## cubes (tests compare). Local frame of the wall: origin the floor under its middle, X along it, Y up, -Z the caster's
## aim (the face the foe sees), +Z toward the caster.
## Every number: data/vfx_wall.json ("wall.*"), the shared ones read from data/vfx.json and data/tuning.json.

const FPS := 60.0
const DATA := "res://data/vfx_wall.json"
const SCHOOLS := ["fire", "water", "earth", "air", "ice", "telekinesis"]
## (Breakable is the game's, with its autoloads (sound, data): loaded where the game runs, so the pure-logic suites,
## which run without them, still compile this file; there the earth and ice walls have no rubble, only their drawing.)
const BREAKABLE := "res://scripts/game/breakable.gd"
## (the game's old soft-sprite dust, which a Breakable throws when struck: the wall's own voxel dust replaces it, bible 1.2)
const GAME_FX := "res://scripts/game/fx.gd"
# TODO(blades): the Blades school is not in the toolkit on this base (no school data, palette or bolt yet), so it has
# no wall. When it lands: a fence of standing edge-lit blades (thin S-voxel slats, no light) that cuts what crosses it
# and breaks into falling blades; a "blades" branch in draw(), its data block wall.blades and a row in the lab.

static var _table: Dictionary = {}

var fx: SpellFx
var school := "fire"
var P: Dictionary = {}
var basis := Basis.IDENTITY
var origin := Vector3.ZERO
var fwd := Vector3.FORWARD
var rise0 := 0
var rise_end := 0
var expire_f := 0
var break_f := -1
var hp := 100.0
var hp_max := 100.0
var state := 0
var state_f := 0
var hits: Array = []                # {f, x, y, z (the struck face's side), J, school}
var segs: Array = []                # Breakable (earth, ice)
var body: VoxelShape = null
var over: VoxelShape = null
var skirt: VoxelShape = null
var preview: VoxelShape = null
var comet: VoxelShape = null
var comet_rb: FxRibbon = null
var distort: Array = []             # FxDistort
var light := -1
var light_e := 0.0                  # the wall's light at rest (it flares on a hit and dies with the collapse)
var missiles: Array = []            # {fx, done}
var carried: Array = []             # {fx, shape}
var diverted: Array = []            # {mode, school, shape, rb, pos, vel, age, body_m, J, stage}
var rows := 0
var peak := {"cubes": 0, "voxels": 0, "draws": 0, "hit_draws": 0, "emissive_m2": 0.0}
var now := {"cubes": 0, "voxels": 0, "draws": 0, "hit_draws": 0}   # (the last frame measured)
var _key := ""
var _fire_at := Vector3.ZERO
var _bdir := Vector3.ZERO
var _by_hit := false
var _shattered := false
var _pinched := false
var _seed := 0
var _dt := 0.0


func _init(owner: SpellFx) -> void:
	fx = owner
	school = fx.school
	_seed = VfxSeed.of(fx.id, "wall")
	P = params(fx.size)
	var fr: Dictionary = VfxData.dict("vfx.form.wall.frames")
	rise0 = fx.fire_f + int(fr.arc)
	rise_end = rise0 + int(fr.rise)
	var hold_s := float(fx.get_meta("wall_hold_s", Tuning.f("spell.duration_s.wall")))
	expire_f = rise_end + int(round(hold_s * FPS))
	hp_max = f("wall.hp") * (f("wall.hp_two_loops") if bool(fx.get_meta("wall_two_loops", false)) else 1.0)
	hp = hp_max
	fwd = Vector3(fx.aim.x, 0.0, fx.aim.z)
	fwd = fwd.normalized() if fwd.length() > 0.001 else Vector3.FORWARD
	basis = SpellFx._basis_fwd(fwd)
	origin = Vector3(fx.to.x, fx.director.floor_y, fx.to.z)


# ------------------------------------------------------------------------------------------------ data

static func _load() -> void:
	if not _table.is_empty():
		return
	var fa := FileAccess.open(DATA, FileAccess.READ)
	if fa == null:
		push_error("WallFx: %s missing" % DATA)
		return
	var parsed: Variant = JSON.parse_string(fa.get_as_text())
	if parsed is Dictionary:
		_table = parsed


static func has(key: String) -> bool:
	_load()
	return _table.has(key)


## The value of `key` in data/vfx_wall.json. A missing key is an error, never a silent default.
static func value(key: String) -> Variant:
	_load()
	if not _table.has(key):
		push_error("WallFx: no key '%s' in %s" % [key, DATA])
		return null
	return (_table[key] as Dictionary).get("value")


static func f(key: String) -> float:
	return float(value(key))


static func dict(key: String) -> Dictionary:
	var v: Variant = value(key)
	return v if v is Dictionary else {}


static func arr(key: String) -> Array:
	var v: Variant = value(key)
	return v if v is Array else []


static func keys() -> Array:
	_load()
	return _table.keys().filter(func(k: String) -> bool: return not k.begins_with("_"))


static func entry(key: String) -> Dictionary:
	_load()
	return _table.get(key, {})


## The wall of a cast: L (m, x size), H, T, v (the rise row), vm (the drawing voxel), rows (to rise), cols.
static func params(size: int) -> Dictionary:
	var sz: Array = VfxData.arr("vfx.form.wall.size_m")
	var sr: Array = Tuning.arr("spell.size_radius")
	var L := float(sz[0]) * float(sr[clampi(size, 0, 2)]) / float(sr[1])
	var v := f("wall.rows_m")
	var vm := float(VfxData.arr("vfx.voxel_m")[int(f("wall.fine"))])
	var fr: Dictionary = VfxData.dict("vfx.form.wall.frames")
	return {"L": L, "H": float(sz[1]), "T": float(sz[2]), "v": v, "vm": vm, "rows": int(round(float(sz[1]) / v)),
		"cols": int(round(L / v)), "size": size, "rise_f": float(fr.rise), "collapse_f": f("wall.collapse_frames"), "tail_f": f("wall.tail_frames")}


static func _rng(seed_: int, what: String, step := 0) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = VfxSeed.fnv("wall|%d|%s|%d" % [seed_, what, step])
	return r


## A cheap deterministic hash of three ints in 0..1 (per cube: no strings in the inner loops).
static func _h(a: int, b: int, c: int) -> float:
	var x := (a * 73856093) ^ (b * 19349663) ^ (c * 83492791)
	x = (x ^ (x >> 13)) * 1274126177
	return float((x ^ (x >> 16)) & 0xffff) / 65535.0


static func _cube(p: Vector3, sz: float, c: Color, e: float, bevel := 1.0, sheen := 0.0) -> Array:
	return VoxelShape.cube(p, sz, c, e, bevel, sheen)


## The 8-level breathing (bible 3.2): low..high over the period.
static func breathe(t: float) -> float:
	var b := dict("wall.breathe")
	var lv := float(b.levels)
	var w := 0.5 + 0.5 * sin(TAU * t / float(b.period_s))
	return lerpf(float(b.low), float(b.high), floorf(w * (lv - 1.0) + 0.5) / (lv - 1.0))


# ------------------------------------------------------------------------------------------------ the beats (60 fps)

func frame(k: int) -> void:
	if k == 1 and bool(fx.get_meta("wall_preview", true)):
		preview = VoxelShape.new()
		preview.name = "WallPreview"
		fx.add_child(preview)
		preview.set_cubes(preview_cubes(school, P, fx.pal))
	if k == fx.fire_f:
		_fire()
	if k == rise0:
		_land()
	if k == rise_end:
		_risen()
	if k == expire_f and break_f < 0:
		start_break(false, Vector3.ZERO)
	if break_f >= 0:
		var a := k - break_f
		if school == "ice" and a == int(dict("wall.ice").race_frames):
			_shatter()
		if school == "earth" and a == int(dict("wall.earth").seam_flash_frames):
			# (the seams flash once, 2 frames, then the stone comes apart into its chunks)
			var E := dict("wall.earth")
			_collapse_segments(float(E.break_J) if _by_hit else float(E.expire_J), _bdir if _by_hit else Vector3.DOWN)
		if school == "telekinesis" and a == int(P.collapse_f):
			_pinch()
		if a == int(P.collapse_f):
			_collapsed()


## N: the orb leaves the wand as a small comet (bible 4.4); the preview goes.
func _fire() -> void:
	fx._release(false)
	fx.phase = "travel"
	if preview != null:
		SpellFx._free(preview)
		preview = null
	_fire_at = fx.orb_pos()
	var cm := dict("wall.comet")
	comet = VoxelShape.new()
	comet.name = "WallComet"
	fx.add_child(comet)
	comet_rb = FxRibbon.make(school, float(cm.trail_m), fx.id)
	fx.add_child(comet_rb)
	if fx._light > 0:
		fx.director.lights.release(fx._light)
		fx._light = -1
	var li: Dictionary = VfxData.school(school, "light")
	light = fx.director.lights.request("travel", fx.pal.color(school, "light"), float(li.energy) * fx.light_k, float(li.range), _fire_at,
		{"flicker_hz": float(li.flicker_hz), "flicker_amp": float(li.flicker_amp)})


## N+8: the comet strikes the floor; the wall begins to rise with its skirt.
func _land() -> void:
	# (what the cast left in the air, the release at the wand, is the cast's: bible 6.11 counts it on the orb's budget)
	for p: Dictionary in fx.parts:
		if is_instance_valid(p.node):
			(p.node as Node).set_meta("wall_cast", true)
	fx._beat("impact")
	fx.phase = "impact"
	fx.director.governor.set_kind(fx.id, "impact")
	if comet != null:
		SpellFx._free(comet)
		comet = null
	if comet_rb != null:
		fx._part(comet_rb, "fade", 0.2, {})
		comet_rb.set_meta("wall_own", true)
		comet_rb = null
	fx._cue("wall_rise", origin)
	for nm: String in ["body", "over", "skirt"]:
		var s := VoxelShape.new()
		s.name = "Wall_" + nm
		s.transform = Transform3D(basis, origin)
		fx.add_child(s)
		set(nm, s)
	if school == "earth" or school == "ice":
		_make_segments()
	_emit(school + ".skirt", "skirt", Vector3(0, 0.03, 0), fwd, 1.0, "")
	var dc := dict("wall.decal")
	for x: float in dc.at_x:
		fx.director.decals.place(String(dc[school]), origin + basis.x * x * float(P.L) / 2.4, Vector3.UP, float(dc.size_k), fx.id + int(x * 10.0))
	var li: Dictionary = VfxData.school(school, "light")
	if light > 0:
		fx.director.lights.release(light)
	light_e = float(li.energy) * fx.light_k * f("wall.light_k")
	light = fx.director.lights.request("travel", fx.pal.color(school, "light"), light_e, float(li.range),
		origin + Vector3.UP * float(P.H) * 0.5 - fwd * 0.5, {"flicker_hz": float(li.flicker_hz), "flicker_amp": float(li.flicker_amp)})
	if school == "air":
		var A := dict("wall.air")
		for sx: float in [-1.0, 1.0]:
			var dz := FxDistort.make("heat", float(A.distort_r_m), 0.0, Color(0, 0, 0, 0), fx.director.low_graphics)
			dz.position = origin + basis.x * sx * float(A.distort_x_m) + Vector3.UP * float(P.H) * 0.5
			fx.add_child(dz)
			distort.append(dz)
	elif school == "telekinesis":
		var dz := FxDistort.make("lens", 0.1, 0.0, fx._lens_rim(school), fx.director.low_graphics)
		fx.add_child(dz)
		distort.append(dz)


func _risen() -> void:
	fx._beat("risen")
	fx.phase = "hold"
	fx.director.governor.set_kind(fx.id, "tail")
	_emit(school + ".idle", "idle", Vector3.ZERO, fwd, 1.0, "wall_idle")


## Expired (6 s) or broken (its durability gone): the school's own end, 30 frames (bible 4.4).
func start_break(by_hit: bool, dir: Vector3) -> void:
	if break_f >= 0 or rows <= 0:
		return
	break_f = fx.f
	_by_hit = by_hit
	_bdir = dir
	fx._beat("break")
	fx.phase = "tail"
	fx._stop_follow("wall_idle")
	var c := origin + Vector3.UP * float(P.H) * 0.5
	for cue: String in ["wall_break_" + school, "impact_" + {"earth": "earth", "ice": "ice"}.get(school, "")]:
		if fx.director.cues.cues.has(cue):
			fx._cue(cue, c)
	var away := dir if dir.length() > 0.01 else fwd
	match school:
		"fire", "water", "air":
			_emit(school + ".collapse", "collapse", Vector3.ZERO, fwd if school == "water" else away, 1.0, "")
		"earth":
			_emit("earth.collapse", "collapse", Vector3.ZERO, fwd, 1.0, "")
	# (air's three gust spirals are drawn with the wall's own cubes, _air_spirals: one mesh, inside its draw calls)


func _shatter() -> void:
	_shattered = true
	fx._beat("shatter")
	var I := dict("wall.ice")
	_emit("ice.collapse", "collapse", Vector3.ZERO, _bdir if _bdir.length() > 0.01 else fwd, 1.0, "")
	_collapse_segments(float(I.shatter_J), _bdir if _bdir.length() > 0.01 else fwd)
	for x: float in dict("wall.decal").at_x:
		fx.director.decals.place("wet", origin + basis.x * x * float(P.L) / 2.4, Vector3.UP, 1.0, fx.id + 7 + int(x * 10.0))
	if fx.director.cues.cues.has("impact_ice"):
		fx._cue("impact_ice", origin + Vector3.UP)


## The iris's last frame: the pinch (a bright point, a ripple, a spit of sparks; the pebbles drop).
func _pinch() -> void:
	_pinched = true
	var c := origin + Vector3.UP * float(P.H) * 0.5
	_emit("telekinesis.collapse", "pinch", Vector3.ZERO, fwd, 1.0, "")
	for r in 2:
		var rs := VoxelShape.new()
		rs.set_cubes(VoxelShape.release_ring("telekinesis", 1.0, fx.pal))
		fx.add_child(rs)
		rs.set_meta("wall_own", true)
		fx._part(rs, "ring", (18.0 + 6.0 * float(r)) / FPS, {"r0": 0.1, "r1": VfxData.f("vfx.distort.ripple_speed_mps") * (18.0 + 6.0 * float(r)) / FPS,
			"at": c, "axis": -fwd, "delay": float(r) * 6.0 / FPS})


func _collapsed() -> void:
	for dz: FxDistort in distort:
		SpellFx._free(dz)
	distort = []
	if light > 0:
		fx.director.lights.release(light)
		light = -1
	fx.end_f = fx.f + int(P.tail_f)


# ------------------------------------------------------------------------------------------------ hits and missiles

## A blow on the wall at `at` (world), of `J` N s, by a missile of `src` going `dir`: the wall's reaction (bible 4.4), its
## durability, its damage state; broken when its durability is gone.
func hit(at: Vector3, J: float, src: String, dir: Vector3) -> void:
	if break_f >= 0 or rows <= 0:
		return
	var inv := basis.inverse()
	var lp := inv * (at - origin)
	var ld := inv * dir
	var face := -1.0 if ld.z > 0.0 else 1.0
	hits.append({"f": fx.f, "x": clampf(lp.x, -float(P.L) * 0.5, float(P.L) * 0.5), "y": clampf(lp.y, 0.0, float(P.H)), "z": face, "J": J, "school": src})
	fx._beat("hit%d" % hits.size())
	hp -= J * f("wall.damage_per_J")
	var st: Array = arr("wall.states")
	var ns := 2 if hp <= hp_max * float(st[1]) else (1 if hp <= hp_max * float(st[0]) else 0)
	if ns != state:
		state = ns
		state_f = fx.f
		fx._beat("damaged%d" % state)
	_emit(school + ".hit", "hit%d" % hits.size(), lp + Vector3(0, 0, face * float(P.T) * 0.5), -dir, 1.0, "", true)
	if light > 0:
		fx.director.lights.move(light, at - dir.normalized() * 0.3)
	match school:
		"earth", "ice":
			var D := dict("wall." + school)
			var best: Variant = null
			var bd := INF
			for s: Variant in segs:
				if is_instance_valid(s) and not s.broken:
					var d: float = s.position.distance_to(Vector3(at.x, s.position.y, at.z))
					if d < bd:
						bd = d
						best = s
			if best != null:
				var seg: Variant = best
				_voxel_dust_only(func() -> void: seg.struck(at, float(D.chip_J), dir))
		"air":
			var sp := VfxData.dict("vfx.air.spiral")
			var rs := VoxelShape.new()
			rs.set_cubes(VoxelShape.spiral(1.0, int(sp.arms), float(sp.turns), float(sp.r_in), float(VfxData.arr("vfx.voxel_m")[0]), fx.pal.color("air", "body"), float(VfxData.dict("vfx.body.air").impact_spiral), Vector3.BACK, fx.pal.color("air", "core")))
			fx.add_child(rs)
			fx._part(rs, "ring", 14.0 / FPS, {"r0": 0.1, "r1": 0.6, "at": at - dir.normalized() * 0.05, "axis": -dir.normalized(), "spin": TAU * float(sp.spin_turns)})
		"telekinesis":
			for r in 2:
				var rs := VoxelShape.new()
				rs.set_cubes(VoxelShape.release_ring("telekinesis", 1.0, fx.pal))
				fx.add_child(rs)
				fx._part(rs, "ring", (16.0 + 6.0 * float(r)) / FPS, {"r0": 0.1, "r1": VfxData.f("vfx.distort.ripple_speed_mps") * (16.0 + 6.0 * float(r)) / FPS,
					"at": at - dir.normalized() * 0.04, "axis": -dir.normalized(), "delay": float(r) * 6.0 / FPS})
	# (the hit's sprays and rings are the blow's impact: they count on the impact's budget, bible 6.11, not the wall's)
	if hp <= 0.0:
		start_break(true, dir.normalized())


## The face a missile flying from `a` to `b` meets, if it does: {at, n (toward the missile), inside}.
func crossing(a: Vector3, b: Vector3) -> Dictionary:
	var inv := basis.inverse()
	var la := inv * (a - origin)
	var lb := inv * (b - origin)
	if signf(la.z) == signf(lb.z) or is_equal_approx(la.z, lb.z):
		return {}
	var face := signf(la.z) * face_half()
	var u := clampf((la.z - face) / (la.z - lb.z), 0.0, 1.0)
	var lp := la.lerp(lb, u)
	var pad := float(dict("wall.missile").plane_pad_m)
	return {"at": origin + basis * lp, "n": basis.z * signf(la.z), "inside": absf(lp.x) <= float(P.L) * 0.5 + pad and lp.y >= -pad and lp.y <= float(P.H) + pad, "local": lp}


## How far the struck face stands from the wall's middle plane (earth and ice: their art's half thickness at the foot).
func face_half() -> float:
	if school == "earth" or school == "ice":
		var hm: Array = dict("wall." + school).half_m
		return float(hm[0]) + maxf(float(hm[1]), 0.0)
	if school == "water":
		return float(P.v) * 0.5
	return float(P.T) * 0.5


## A missile in flight that may meet this wall. Water, earth and ice stop it on their face (its own impact plays there:
## the caller's on_impact then calls hit()); fire, air and telekinesis act on it as it crosses.
func watch(m: SpellFx) -> void:
	var c := crossing(m.from, m.to)
	if c.is_empty() or not bool(c.inside):
		return
	if school in ["water", "earth", "ice"]:
		m.stop_at(c.at, c.n, "stone" if school == "earth" else "none")
		return
	missiles.append({"fx": m, "done": false, "c": c})


func _watch_missiles() -> void:
	var M := dict("wall.missile")
	for e: Dictionary in missiles:
		if bool(e.done):
			continue
		var m: SpellFx = e.fx
		if not is_instance_valid(m) or m.done:
			e.done = true
			continue
		if m._body == null or not is_instance_valid(m._body):
			continue
		var p := m._body.position
		var at: Vector3 = e.c.at
		# (it meets the face before the next frame is drawn: the hand-over starts exactly on the face, never past it)
		var ahead := (at - p).dot(m.aim)
		if ahead > m.speed * maxf(_dt, 1.0 / FPS) * 1.05:
			continue
		e.done = true
		if break_f >= 0 or rows <= 0 or (e.c.local as Vector3).y > float(rows) * float(P.v):
			continue
		hit(at, m.J, m.school, m.aim)
		match school:
			"fire":
				var s := VoxelShape.new()
				s.name = "CaughtFire"
				fx.add_child(s)
				carried.append({"fx": m, "shape": s, "k": float(M.fire_catch_k) * m.body_m})
				fx._spawn("fire.travel", "caught", p, m.aim, fx.mult * 0.6, "caught", true)
			"air", "telekinesis":
				var d := m.hand_over()
				var s := VoxelShape.new()
				s.name = "Diverted"
				fx.add_child(s)
				var rb := FxRibbon.make(String(d.school), -1.0, int(d.id) + 3)
				fx.add_child(rb)
				var v: Vector3 = (d.aim as Vector3) * float(d.speed)
				if school == "air":
					var lv := Vector3(v.x, 0, v.z).normalized()
					var up := deg_to_rad(float(M.air_up_deg))
					v = (lv * cos(up) + Vector3.UP * sin(up)) * float(d.speed) * float(M.air_speed_k)
				else:
					v *= float(M.tk_slow_k)
				diverted.append({"mode": school, "school": d.school, "shape": s, "rb": rb, "pos": at, "vel": v, "age": 0.0, "body_m": d.body_m,
					"J": d.J, "stage": 0, "speed": float(d.speed), "id": int(d.id)})


func _move_missiles(dt: float, eye: Vector3) -> void:
	var M := dict("wall.missile")
	var step := int(floorf(fx.t * f("wall.texture_step_hz")))
	for c: Dictionary in carried.duplicate():
		var m: SpellFx = c.fx
		var s: VoxelShape = c.shape
		if not is_instance_valid(m) or m._body == null or not is_instance_valid(m._body):
			# (the missile struck: its impact covers the flames' end; the embers left in the air run out)
			fx._stop_follow("caught")
			SpellFx._free(s)
			carried.erase(c)
			continue
		var p := m._body.position
		s.set_cubes(VoxelShape.body("fire", float(c.k), "travel", VfxSeed.rng(fx.id, "caught", step), fx.pal))
		s.transform = Transform3D(SpellFx._basis_fwd(m.aim), p + Vector3.UP * m.body_m * 0.2)
		s.set_fade(1.0, fx.dim)
		fx._follow("caught", p)
	for d: Dictionary in diverted.duplicate():
		d.age = float(d.age) + dt
		var s: VoxelShape = d.shape
		var rb: FxRibbon = d.rb
		var v: Vector3 = d.vel
		var gone := false
		if String(d.mode) == "air":
			if float(d.age) > float(M.air_life_s):
				var u := (float(d.age) - float(M.air_life_s)) * FPS / float(M.fade_frames)
				s.set_fade(1.0 - clampf(u, 0.0, 1.0), fx.dim)
				gone = u >= 1.0
		else:
			var inside := float(M.tk_inside_s)
			if float(d.age) < inside:
				# (held in the pane: it crawls and its course turns)
				var w := deg_to_rad(float(M.tk_bend_deg)) / inside
				v = v.rotated(Vector3.UP, w * dt)
			elif int(d.stage) == 0:
				d.stage = 1
				v = v.normalized() * float(d.speed) * float(M.tk_exit_k)
			else:
				v += Vector3.DOWN * float(M.tk_gravity) * dt
			if (d.pos as Vector3).y + v.y * dt <= fx.director.floor_y + 0.02:
				var at := Vector3((d.pos as Vector3).x, fx.director.floor_y + 0.02, (d.pos as Vector3).z)
				var sc := String(d.school)
				fx._spawn(sc + ".impact", "tk_drop", at, Vector3.UP, fx.mult * float(M.tk_impact_k), "", false, 1.0, sc)
				fx.director.decals.place(String(VfxData.school(sc, "decal")), at, Vector3.UP, 0.6, fx.id + 11)
				if fx.director.cues.cues.has("impact_floor"):
					fx._cue("impact_floor", at)
				gone = true
		d.vel = v
		d.pos = (d.pos as Vector3) + v * dt
		if gone:
			SpellFx._free(s)
			fx._part(rb, "fade", 0.2, {})
			diverted.erase(d)
			continue
		var bc := VoxelShape.body(String(d.school), float(d.body_m), "travel", VfxSeed.rng(int(d.id), "body", step), fx.pal)
		if String(d.mode) == "telekinesis" and int(d.stage) == 0:
			# (gripped: a violet rim round it while the pane holds it)
			bc.append_array(VoxelShape.ring(float(d.body_m) * 0.75, 16, float(VfxData.arr("vfx.voxel_m")[0]), fx.pal.color("telekinesis", "body"), float(dict("wall.telekinesis").e_rim), Vector3.BACK))
		s.set_cubes(bc)
		s.transform = Transform3D(SpellFx._basis_fwd(v), d.pos)
		if String(d.mode) != "air" or float(d.age) <= float(M.air_life_s):
			s.set_fade(1.0, fx.dim)
		rb.push(d.pos, fx.t)
		rb.rebuild(eye)
		rb.set_fade(fx.dim)


# ------------------------------------------------------------------------------------------------ earth and ice: real cover

func _make_segments() -> void:
	var D := dict("wall." + school)
	var n := maxi(1, int(round(P.L / float(D.seg_m))))
	# (the scene the director sits in: rubble is the world's, not the effect's; a bare director in a test holds them itself)
	var holder: Node3D = fx.director.get_parent() as Node3D if fx.director.get_parent() is Node3D else fx.director
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or not tree.root.has_node("Sfx"):
		return
	var B: Variant = load(BREAKABLE)
	var box: Array = D.box
	var yaw := atan2(-basis.x.z, basis.x.x)
	for k in n:
		var x := (float(k) + 0.5) * float(D.seg_m) - float(n) * float(D.seg_m) * 0.5
		var shape := BoxShape3D.new()
		shape.size = Vector3(float(box[0]), float(box[1]), float(box[2]))
		var b: Node3D = B.make(holder, String(D.model), String(D.kind), origin + basis.x * x + Vector3.DOWN * float(D.art_h_m), yaw,
			shape, Vector3(0, float(box[1]) * 0.5, 0), [], {}, not bool(B.quiet) and holder.is_inside_tree(), float(D.hp_mul))
		b.set_meta("wall_x", x)
		segs.append(b)


## A segment's base (local y) for `r` risen rows: it heaves up out of the floor, each segment lagging its own rows.
func seg_base(k: int, r: int) -> float:
	var D := dict("wall." + school)
	var lag: Array = D.lag_rows
	var rk := clampi(r - int(lag[k % lag.size()]), 0, int(P.rows))
	return float(rk) * float(P.v) - float(D.art_h_m)


func _collapse_segments(J: float, dir: Vector3) -> void:
	if segs.is_empty():
		return
	var B: Variant = load(BREAKABLE)
	var before: int = (B.pieces as Array).size()
	for s: Variant in segs:
		if is_instance_valid(s) and not s.broken:
			_voxel_dust_only(func() -> void: s.collapse(s.position + Vector3.UP * float(P.H) * 0.5 + (Vector3.ZERO if dir.y < -0.5 else -dir * 0.2), dir, J))
	# (the part of the wall that stood sunk in the floor stays in the ground: only what stood above it falls)
	var fresh: Array = (B.pieces as Array).slice(before)
	for pc: Variant in fresh:
		if is_instance_valid(pc) and (pc as Node3D).position.y < fx.director.floor_y - float(P.v):
			(B.pieces as Array).erase(pc)
			(pc as Node).queue_free()
	segs = []


## Run a Breakable's blow with the game's soft-sprite dust held back: the chips and chunks are the Breakable's own (real
## cover, real rubble), the dust is the wall's voxel dust (earth.hit / earth.collapse, ice.hit / ice.collapse), never round
## soft blobs (bible 1.2, effects_bar: no muddy blobs).
static func _voxel_dust_only(blow: Callable) -> void:
	var G: Variant = load(GAME_FX) if ResourceLoader.exists(GAME_FX) else null
	var keep: Variant = G.current if G != null else null
	if G != null:
		G.current = null
	blow.call()
	if G != null:
		G.current = keep


## Stop everything this wall owns now (the lab between moments; a match that ends).
func dispose() -> void:
	for s: Variant in segs:
		if is_instance_valid(s):
			(s as Node).queue_free()
	segs = []
	if light > 0 and is_instance_valid(fx.director):
		fx.director.lights.release(light)
		light = -1


# ------------------------------------------------------------------------------------------------ every rendered frame

func update(eye: Vector3, dt: float) -> void:
	_dt = dt
	var ff := fx.t * FPS
	if preview != null:
		var pv := dict("wall.preview")
		var lv := float(pv.levels)
		var w := 0.5 + 0.5 * sin(TAU * float(pv.pulse_hz) * fx.t)
		preview.transform = Transform3D(basis, origin + Vector3.UP * 0.006)
		preview.set_fade(1.0, float(pv.energy) * (0.75 + 0.5 * floorf(w * (lv - 1.0) + 0.5) / (lv - 1.0)))
	if comet != null:
		var cm := dict("wall.comet")
		var u := clampf((ff - float(fx.fire_f)) / (float(rise0 - fx.fire_f)), 0.0, 1.0)
		var p := _fire_at.lerp(origin + Vector3.UP * float(P.v), u) + Vector3.UP * sin(u * PI) * float(cm.arc_up_m)
		var step := int(floorf(fx.t * f("wall.texture_step_hz")))
		comet.set_cubes(VoxelShape.body(school, fx.orb_m * float(cm.size_k), "orb", VfxSeed.rng(fx.id, "comet", step), fx.pal))
		comet.transform = Transform3D(Basis.IDENTITY, p)
		comet.set_fade(1.0, fx.dim)
		comet_rb.push(p, fx.t)
		comet_rb.rebuild(eye)
		comet_rb.set_fade(fx.dim)
		if light > 0:
			fx.director.lights.move(light, p)
	_watch_missiles()
	_move_missiles(dt, eye)
	if body == null:
		return
	rows = clampi(int(ceil((ff - float(rise0)) / float(P.rise_f) * float(P.rows) - 0.001)), 0, int(P.rows))
	var step := int(floorf(fx.t * f("wall.texture_step_hz")))
	var a := int(floorf(ff)) - break_f if break_f >= 0 else -1
	if school == "air" and break_f >= 0 and not distort.is_empty():
		# (the curtain's refraction goes with the curtain: it shrinks to nothing over the break's first frames, so the
		# three gust spirals take its draw calls, bible 6.11; a shrinking haze has no edge, so nothing pops)
		var u := clampf(float(a) / f("wall.air_haze_out_frames"), 0.0, 1.0)
		for dz: FxDistort in distort:
			dz.radius = maxf(float(dict("wall.air").distort_r_m) * (1.0 - u), 0.01)
		if u >= 1.0:
			for dz: FxDistort in distort:
				SpellFx._free(dz)
			distort = []
	var hk := ""
	for h: Dictionary in hits:
		hk += "%d," % mini(int(ff) - int(h.f), 120)
	var key := "%d|%d|%d|%d|%s|%d|%d" % [rows, step, state, a, hk, mini(int(ff) - state_f, 120), int(_tail_u(ff) * 4.0)]
	if key != _key:
		_key = key
		var S := {"rows": rows, "step": step, "t": float(step) / f("wall.texture_step_hz"), "state": state, "state_age": ff - float(state_f),
			"a": float(a), "seed": _seed, "hits": _hits_now(ff), "bdir": basis.inverse() * _bdir, "by_hit": _by_hit, "tail": _tail_u(ff),
			"segs": _seg_bases(), "shattered": _shattered}
		var d := draw(school, P, S, fx.pal)
		body.set_cubes(d.body)
		over.set_cubes(d.over)
		skirt.set_cubes(d.skirt)
		_measure(d)
	# (energy: fire flickers at 8-12 Hz on 8 levels; the seams, rims and glints breathe)
	var e := 1.0
	match school:
		"fire":
			var F := dict("wall.fire")
			var w := 0.5 + 0.5 * sin(TAU * float(F.flicker_hz) * float(step) / f("wall.texture_step_hz"))
			e = 1.0 + float(F.flicker_amp) * (floorf(w * 7.0 + 0.5) / 7.0 - 0.5)
		"earth", "ice", "telekinesis":
			e = breathe(fx.t)
	body.set_fade(1.0, e * fx.dim)
	over.set_fade(1.0, (breathe(fx.t) if break_f < 0 else 1.0) * fx.dim)
	skirt.set_fade(1.0, fx.dim)
	for k in segs.size():
		var s: Variant = segs[k]
		if is_instance_valid(s) and not s.broken:
			s.position = origin + basis.x * float(s.get_meta("wall_x", 0.0)) + Vector3.UP * seg_base(k, rows)
	if school == "telekinesis" and not distort.is_empty():
		var T := dict("wall.telekinesis")
		var dz: FxDistort = distort[0]
		var ht := float(rows) * float(P.v)
		var r := minf(P.L, ht) * 0.5 * float(T.lens_r_k)
		if break_f >= 0:
			r *= iris_open(clampf(float(a) / float(P.collapse_f), 0.0, 1.0))
		dz.radius = maxf(r, 0.01)
		dz.position = origin + Vector3.UP * ht * 0.5
		dz.visible = rows > 2
	for dz: FxDistort in distort:
		dz.step(dt)
	if light > 0 and rows > 0:
		# (one light per wall, bible 6.11: it flares at the struck point for a few frames, then settles back on the wall's
		# middle; through the collapse it dies with the wall, an energy fade, never a pop)
		var fl := 1.0
		var at := origin + Vector3.UP * float(P.H) * 0.5 - fwd * 0.5
		if not hits.is_empty() and ff - float((hits.back() as Dictionary).f) < f("wall.flash_frames"):
			fl = f("wall.hit_light_k")
			at = fx.director.lights.slots[fx.director.lights._find(light)].pos if fx.director.lights._find(light) >= 0 else at
		var bu := clampf(float(a) / float(P.collapse_f), 0.0, 1.0) if break_f >= 0 else 0.0
		fx.director.lights.set_energy(light, light_e * fl * (1.0 - bu) * (1.0 - bu) + (light_e * (f("wall.hit_light_k") - 1.0) if break_f >= 0 and a < int(f("wall.flash_frames")) else 0.0))
		fx.director.lights.move(light, at)


func _hits_now(ff: float) -> Array:
	var out := []
	for h: Dictionary in hits:
		out.append({"x": h.x, "y": h.y, "z": h.z, "age": ff - float(h.f), "i": out.size()})
	return out


func _seg_bases() -> Array:
	var out := []
	for k in segs.size():
		out.append(seg_base(k, rows))
	return out


## How far the dissipation's sinking has gone (0 until the last of the tail, then to 1): what the wall leaves on the floor
## (rubble, the puddle) sinks away in steps before the effect ends, never pops.
func _tail_u(ff: float) -> float:
	if fx.end_f <= 0:
		return 0.0
	var sink := float(dict("wall.water").puddle_sink_frames)
	return clampf((ff - (float(fx.end_f) - sink)) / sink, 0.0, 1.0)


## The cost (bible 6.11): the most cubes the wall drew in one frame, the voxels alive with its emitters, its draw calls,
## and the emissive area (m^2, face-on) that the foe's view at 12 m turns into additive overdraw.
func _measure(d: Dictionary) -> void:
	var n := (d.body as Array).size() + (d.over as Array).size() + (d.skirt as Array).size()
	var em := 0.0
	for k: String in ["body", "over", "skirt"]:
		for c: Array in d[k]:
			if float(c[3]) > 0.0:
				em += float(c[1]) * float(c[1])
	var nv := n
	var dr := 0
	for s: Node in [body, over, skirt]:
		if s != null:
			# (a shape is two draws when it holds both: its matter and its energy are separate meshes)
			dr += int((s as VoxelShape).matter_count > 0) + int((s as VoxelShape).light_count > 0)
	# (bible 6.11: the wall's own draws are its meshes, its skirt, idle and break emitters and rings and its distortion; a
	# blow's sprays and rings, and what the wall does to a missile it lets through, carries or diverts, are that impact's,
	# counted apart on the "Bolt impact" row; the cast's release before the landing is the orb's)
	var hd := carried.size() + diverted.size() * 2
	for p: Dictionary in fx.parts:
		if not is_instance_valid(p.node) or (p.node as Node).has_meta("wall_cast"):
			continue
		if (p.node as Node).has_meta("wall_own"):
			dr += 1
		else:
			hd += 1
		if p.node is VoxelEmitter:
			nv += (p.node as VoxelEmitter).voxels
	dr += distort.size()
	now = {"cubes": n, "voxels": nv, "draws": dr, "hit_draws": hd}
	peak.cubes = maxi(int(peak.cubes), n)
	peak.voxels = maxi(int(peak.voxels), nv)
	peak.draws = maxi(int(peak.draws), dr)
	peak.hit_draws = maxi(int(peak.hit_draws), hd)
	peak.emissive_m2 = maxf(float(peak.emissive_m2), em)


## The share of the 900p screen (percent) the wall's emissive cubes cover at the foe's 12 m (bible 6.9, 6.11).
static func overdraw_pct(emissive_m2: float) -> float:
	var lab := dict("wall.lab")
	var px := float(lab.px_per_m)
	var sp: Array = lab.screen_px
	return 100.0 * emissive_m2 * px * px / (float(sp[0]) * float(sp[1]))


func _emit(key: String, beat: String, at_local: Vector3, dir: Vector3, m: float, follow: String, sub_by_hit := false) -> void:
	var k := "wall.recipe." + key
	if not has(k):
		return
	var sub := hits.size() * 10 if sub_by_hit else 0
	for raw: Dictionary in arr(k):
		var sp := FxRecipes.to_spec(raw, m * fx.mult, fx.pal, school, fx.desat)
		if not bool(sp.get("one_shot", true)) and not sp.has("emit_s"):
			sp["emit_s"] = 1000.0   # (until the wall stops it)
		if bool(sp.get("floor", false)):
			sp["floor_y"] = fx.director.floor_y
		# (the box emitters lie along the wall: their frame is the wall's; a hit's sprays face back at the blow)
		var fd := dir if dir.length() > 0.01 else fwd
		var e := fx._spawn_spec(sp, "wall_" + beat, origin + basis * at_local, fd, follow, sub)
		if e != null and not sub_by_hit:
			e.set_meta("wall_own", true)
		sub += 1


# ------------------------------------------------------------------------------------------------ drawing (static)

## The aim preview (bible 3.2): the footprint's outline, a 1-voxel line of the school colour, short ticks up at its corners.
static func preview_cubes(sc: String, p: Dictionary, pal: VfxPalette = null) -> Array:
	if pal == null:
		pal = VfxPalette.get_default()
	var pv := dict("wall.preview")
	var vm := float(p.vm)
	var c := pal.color(sc, "core" if sc in ["water", "earth"] else "body")
	var out := []
	var hx := float(p.L) * 0.5
	var hz := float(p.T) * 0.5
	var nx := int(round(float(p.L) / vm))
	var nz := maxi(1, int(round(float(p.T) / vm)))
	for i in nx + 1:
		var x := -hx + float(i) * vm
		out.append(_cube(Vector3(x, 0, -hz), vm, c, 1.0, 0.0))
		out.append(_cube(Vector3(x, 0, hz), vm, c, 1.0, 0.0))
	for j in range(1, nz):
		var z := -hz + float(j) * vm
		out.append(_cube(Vector3(-hx, 0, z), vm, c, 1.0, 0.0))
		out.append(_cube(Vector3(hx, 0, z), vm, c, 1.0, 0.0))
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			for k in int(pv.tick_rows):
				out.append(_cube(Vector3(sx * hx, float(k + 1) * vm, sz * hz), vm, c, 1.0, 0.0))
	return out


## The wall's cubes for one moment (local frame), as three layers: body (the school's matter or energy), over (seams,
## cracks, glints, edge lines laid on the Breakable art), skirt (what it does to the floor at its base).
## S: rows (risen), step (15 Hz), t (the step's time), state (0..2), state_age, a (frames since the break, -1),
## seed, hits [{x, y, z, age}], bdir (local), tail (0..1: the leftovers sinking), segs (earth/ice segment bases).
static func draw(sc: String, p: Dictionary, S: Dictionary, pal: VfxPalette = null) -> Dictionary:
	if pal == null:
		pal = VfxPalette.get_default()
	match sc:
		"fire":
			return _fire_d(p, S, pal)
		"water":
			return _water_d(p, S, pal)
		"earth":
			return _earth_d(p, S, pal)
		"air":
			return _air_d(p, S, pal)
		"ice":
			return _ice_d(p, S, pal)
		"telekinesis":
			return _tk_d(p, S, pal)
	return {"body": [], "over": [], "skirt": []}


static func _break_u(p: Dictionary, S: Dictionary) -> float:
	return clampf(float(S.a) / float(p.collapse_f), 0.0, 1.0) if float(S.a) >= 0.0 else 0.0


## (rise: the row being laid shines brighter)
static func _front(y: float, p: Dictionary, S: Dictionary) -> float:
	if int(S.rows) >= int(p.rows):
		return 1.0
	var rf := dict("wall.rise_front")
	return float(rf.energy_k) if y > float(S.rows) * float(p.v) - float(p.v) * float(rf.rows) else 1.0


static func _fire_d(p: Dictionary, S: Dictionary, pal: VfxPalette) -> Dictionary:
	var F := dict("wall.fire")
	var body := []
	var L := float(p.L)
	var H := float(p.H)
	var vm := float(p.vm)
	var v := float(p.v)
	var st := int(S.state)
	var y_top := float(S.rows) * v
	var u := _break_u(p, S)
	if u >= 1.0:
		return {"body": [], "over": [], "skirt": []}
	# (it collapses down into the floor in steps of a tenth)
	var hk := float((F.state_h as Array)[st]) * (1.0 - floorf(u * 10.0) / 10.0)
	var r := _rng(int(S.seed), "fire", int(S.step))
	var n := maxi(2, int(round(L * float(F.tongues_per_m))))
	var core := pal.color("fire", "core")
	var accent := pal.color("fire", "accent")
	var bodyc := pal.color("fire", "body")
	var edge := pal.color("fire", "edge")
	var smoke := pal.color("fire", "matter")
	var hits: Array = S.hits
	var risen := int(S.rows) >= int(p.rows)
	for i in n:
		var bx := -L * 0.5 + (float(i) + 0.5) * L / float(n) + r.randf_range(-0.3, 0.3) * L / float(n)
		var h := H * r.randf_range(float(F.h[0]), float(F.h[1])) * hk
		var w := float(r.randi_range(int(F.w_vox[0]), int(F.w_vox[1]))) * vm
		var lean := r.randf_range(-float(F.lean_m), float(F.lean_m))
		var gap := r.randf()
		var z := (float(i % 3) - 1.0) * float(p.T) * float(F.depth_k)
		if gap < float((F.state_gap as Array)[st]):
			continue
		var flare := 1.0
		for hh: Dictionary in hits:
			if absf(float(hh.x) - bx) < float(F.flare_r_m) and float(hh.age) < float(F.hit_flare_frames):
				flare = float(F.flare_k)
		h *= flare
		var nr := int(h / vm)
		for j in nr:
			# (the tongue's broad lower part in L voxels, its tapering upper part and tip in M: crisp stair-stepped tips, half
			# the cubes, and the sizes mixed, bible 1.2)
			var big := (float(j) + 1.0) * vm / h < float(F.s_big)
			if big and j % 2 == 1:
				continue
			var cv := vm * (2.0 if big else 1.0)
			var y := (float(j) + (1.0 if big else 0.5)) * vm
			if y > y_top:
				break
			var s := y / h
			var half := w * 0.5 * pow(1.0 - s, float(F.taper))
			var xc := bx + lean * s * s
			var nc := maxi(1, int(round(2.0 * half / cv)))
			for c in nc:
				var x := snappedf(xc + (float(c) - float(nc - 1) * 0.5) * cv, vm * 0.5)
				if _in_fire_hole(x, y, hits, F):
					continue
				var col := edge
				var e := float(F.e_tip)
				if absf(x - xc) <= half * float(F.core_w) and s < float(F.s_core):
					col = core
					e = float(F.e_core)
				elif s < float(F.s_base):
					col = accent
					e = float(F.e_base)
				elif s < float(F.s_body):
					col = bodyc
					e = float(F.e_body)
				body.append(_cube(Vector3(x, y, z), cv, col, e * _front(y, p, S) * (1.15 if flare > 1.0 else 1.0), 0.0))
		# Smoke above the tip: shaded, dark, rising and recycling (the dark top of fire's pattern).
		if risen and u <= 0.0:
			var ns := int(F.smoke_per_tongue) * int((F.state_smoke as Array)[st])
			for q in ns:
				var cyc := float(F.smoke_cycle_m)
				var y := h + float(F.smoke_above_m) + fposmod(float(S.t) * float(F.smoke_rise_mps) + float(q) * cyc / float(ns) + float(i) * 0.17, cyc)
				# (a puff of M voxels that grows as it climbs and drifts with the tongue's lean)
				var sv: Array = F.smoke_vox
				var gk := fposmod(y - h, cyc) / cyc
				var x := snappedf(bx + lean * (1.0 + gk) + (float(q % 2) - 0.5) * vm, vm * 0.5)
				body.append(_cube(Vector3(x, y, z), vm * lerpf(float(sv[0]), float(sv[1]), gk), smoke, 0.0, 1.0))
	# The bed: a low run of flame along the base (L voxels), the brightest band of the wall.
	var cols := int(p.cols)
	if y_top > 0.0:
		for i in cols:
			if _h(i, int(S.step), 3) < float(F.bed_skip):
				continue
			var x := -L * 0.5 + (float(i) + 0.5) * v
			if _in_fire_hole(x, v * 0.5, hits, F):
				continue
			body.append(_cube(Vector3(x, v * 0.5, 0.0), v, accent if (i + int(S.step)) % 3 == 0 else bodyc, float(F.e_bed) * (1.0 - u), 0.0))
	return {"body": body, "over": [], "skirt": []}


static func _in_fire_hole(x: float, y: float, hits: Array, F: Dictionary) -> bool:
	for hh: Dictionary in hits:
		var age := float(hh.age)
		var a0 := float(F.hit_flare_frames)
		if age < a0 or age > float(F.hit_frames):
			continue
		var rr := float(F.hole_r_m) * (1.0 - (age - a0) / (float(F.hit_frames) - a0))
		if Vector2(x - float(hh.x), y - float(hh.y)).length() < rr:
			return true
	return false


static func _water_d(p: Dictionary, S: Dictionary, pal: VfxPalette) -> Dictionary:
	var W := dict("wall.water")
	var body := []
	var L := float(p.L)
	var H := float(p.H)
	var v := float(p.v)
	var vm := float(p.vm)
	var st := int(S.state)
	var u := _break_u(p, S)
	var y_top := float(S.rows) * v
	var core := pal.color("water", "core")
	var accent := pal.color("water", "accent")
	var bodyc := pal.color("water", "body")
	var deep := pal.color("water", "edge")
	if u >= 1.0:
		# The puddle the wave leaves, 1 m forward: flat dark water (shaded, wet) with a few bright glints; it sinks away.
		var pa := float(S.a) - float(p.collapse_f)
		var sink := clampf((pa - float(W.puddle_frames)) / float(W.puddle_sink_frames), 0.0, 1.0)
		sink = maxf(sink, float(S.get("tail", 0.0)))
		if sink >= 1.0:
			return {"body": [], "over": [], "skirt": []}
		var pm: Array = W.puddle_m
		var cz := -float(W.wash_m)
		var ax := L * 0.5 + float(pm[0]) * 0.3
		var nx := int(ceil(ax / v))
		var nz := int(ceil(float(pm[1]) / v))
		for i in range(-nx, nx + 1):
			for k in range(-nz, nz + 1):
				var x := float(i) * v
				var z := cz + float(k) * v
				var q := (x / ax) * (x / ax) + ((z - cz) / float(pm[1])) * ((z - cz) / float(pm[1]))
				if q > 1.0 - 0.25 * _h(i, k, 5):
					continue
				var y := -v * 0.4 - floorf(sink * 4.0) / 4.0 * v * 0.6
				var glint := _h(i, k, 9) < 0.04
				body.append(_cube(Vector3(x, y, z), v, accent if glint else bodyc, 0.5 if glint else 0.0, 1.0, 1.0))
		return {"body": body, "over": [], "skirt": []}
	var hh := H * pow(1.0 - u, 1.5)
	var wash := float(W.wash_m) * u
	var lean := float(W.lean_m) * u
	var top := minf(y_top, hh)
	var holes := []
	var hr := _rng(int(S.seed), "holes")
	for q in int((W.state_holes as Array)[st]):
		holes.append(Vector3(hr.randf_range(-0.4, 0.4) * L, hr.randf_range(0.3, 0.8) * H, float((W.state_hole_r_m as Array)[st]) * hr.randf_range(0.8, 1.2)))
	var hits: Array = S.hits
	var cols := int(p.cols)
	var strip := int((W.state_strip_every as Array)[st])
	var nr := int(p.rows)
	for j in nr:
		var y := (float(j) + 0.5) * v
		if y > top:
			break
		for i in cols:
			var x := (float(i) + 0.5) * v - L * 0.5
			if (i == 0 or i == cols - 1) and sin(TAU * float(W.wobble_hz) * float(S.t) + float(j) * 0.9 + float(i)) < 0.0:
				continue
			if strip > 0 and i % strip == 1:
				continue
			var rim := false
			var cut := false
			for hl: Vector3 in holes:
				var d := Vector2(x - hl.x, y - hl.y).length()
				if d < hl.z:
					cut = true
				elif d < hl.z + v:
					rim = true
			for h: Dictionary in hits:
				var age := float(h.age)
				if age > float(W.hit_frames):
					continue
				var r0 := float(W.hit_hole_r_m)
				var d := Vector2(x - float(h.x), y - float(h.y)).length()
				# (the hole refills from above: its upper edge comes down as the sheet falls into it)
				var ceil_y := float(h.y) + r0 - 2.0 * r0 * age / float(W.hit_frames)
				if d < r0 and y < ceil_y:
					cut = true
				elif d < r0 + v and y < ceil_y + v:
					rim = true
			if cut:
				continue
			var z := -lean * (y / H) - wash
			# (the bands fall as broken streaks: each run of streak_w columns drifts its own rows and some runs skip a band,
			# so the sheet reads as water falling, never as stripes; the runs alternate darker and paler ribbons)
			var run := i / int(W.streak_w)
			var drift := int(floorf(_h(run, 0, 81) * float(W.band_drift) + 0.5))
			var band := (j + int(S.step) + drift) % int(W.band_every) == 0 and _h(run, (j + int(S.step) + drift) / int(W.band_every), 82) >= float(W.band_skip)
			var col := bodyc if run % 2 == 0 else bodyc.lerp(deep, 0.5)
			var e := 0.0
			if rim:
				col = accent
				e = float(W.rim_e)
			elif band:
				col = accent
				e = float(W.e_band)
			elif j < int(W.deep_rows):
				col = deep
			if _front(y, p, S) > 1.0:
				col = core
				e = float(W.e_lip)
			body.append(_cube(Vector3(x, y, z), v, col, e, 1.0 if e <= 0.0 else 0.0, 1.0))
	# The foam lip: three rows of M voxels riding the top, white and ragged (water's bright accent, bible 2.3).
	if top > v:
		var nl := int(round(L / vm))
		for i in nl:
			if _h(i, st, 21) < float((W.lip_break as Array)[st]):
				continue
			var x := (float(i) + 0.5) * vm - L * 0.5
			for q in 3:
				var jy := (_h(i, int(S.step), q) - 0.5) * 2.0 * float(W.lip_jitter_m)
				var y := top - vm * (float(q) - 0.5) + jy
				body.append(_cube(Vector3(x, y, -lean - wash + vm * 0.5), vm, core, float(W.e_lip) * (1.0 - 0.25 * float(q)), 0.0))
	return {"body": body, "over": [], "skirt": []}


## Earth: the Breakable segments carry the stone; this draws their glowing seams (a jagged vertical seam and branches on
## the foe's face per segment, the joints on the caster's), the glowing cracks the hits open, and the heaved floor round
## the base.
static func _earth_d(p: Dictionary, S: Dictionary, pal: VfxPalette) -> Dictionary:
	var E := dict("wall.earth")
	var over := []
	var skirt := []
	var vm := float(p.vm)
	var v := float(p.v)
	var L := float(p.L)
	var seam := pal.color("earth", "core")
	var a := float(S.a)
	var e_seam := float(E.seam_e)
	var bases: Array = S.segs
	if a >= 0.0:
		if a >= float(E.seam_flash_frames):
			bases = []
		e_seam = float(E.seam_flash_e)
	var seg_m := float(E.seg_m)
	var n := bases.size()
	var half: Array = E.half_m
	for k in n:
		var yb := float(bases[k])
		var xc := (float(k) + 0.5) * seg_m - float(n) * seg_m * 0.5
		var r := _rng(int(S.seed), "seam", k)
		# the foe's face: one jagged seam up the segment and its branches
		var x := xc + r.randf_range(-0.12, 0.12)
		var ny := int(float(E.art_h_m) / vm)
		var path := []
		for j in ny:
			var yr := (float(j) + 0.5) * vm
			if _h(k, j, 31) < 0.3:
				x = clampf(x + (vm if _h(k, j, 32) < 0.5 else -vm), xc - seg_m * 0.4, xc + seg_m * 0.4)
			path.append(Vector2(x, yr))
		for q in int(E.branches):
			var j0 := r.randi_range(4, ny - 6)
			var sgn := 1.0 if r.randf() < 0.5 else -1.0
			var bp: Vector2 = path[j0]
			for s in r.randi_range(int(E.branch_vox[0]), int(E.branch_vox[1])):
				bp += Vector2(sgn * vm, vm if _h(k, s + q * 7, 33) < 0.3 else 0.0)
				path.append(bp)
		for pt: Vector2 in path:
			var y := yb + pt.y
			if y < 0.0 or y > float(p.H) + 0.6:
				continue
			var hz := float(half[0]) + float(half[1]) * (1.0 - pt.y / float(E.art_h_m))
			over.append(_cube(Vector3(pt.x, y, -hz - vm * 0.3), vm * 0.9, seam, e_seam, 0.0))
		# the caster's face: the joint to the next segment
		if k < n - 1:
			for j in int(float(E.art_h_m) / v):
				var y := yb + (float(j) + 0.5) * v
				if y < 0.0:
					continue
				var hz := float(half[0]) + float(half[1]) * (1.0 - (y - yb) / float(E.art_h_m))
				over.append(_cube(Vector3(xc + seg_m * 0.5, y, hz + vm * 0.3), vm * 0.8, seam, e_seam, 0.0))
	if not bases.is_empty():
		over.append_array(_cracks(S, E, pal.color("earth", "core"), vm, false, false, p))
	# The heaved floor: shaded lumps of stone along both faces, the floor broken where the wall came up; they sink away
	# with the rest at the end.
	if int(S.rows) > 0:
		var cols := int(p.cols) + 2
		var sink := floorf(float(S.get("tail", 0.0)) * 4.0) / 4.0 * v
		var stones := [pal.color("earth", "body"), pal.color("earth", "accent"), Color("#5f5b55"), Color("#6f6b64")]
		for side: float in [-1.0, 1.0]:
			for i in cols:
				if _h(i, int(side), 41) < 0.4:
					continue
				var x := (float(i) + 0.5) * v - (L + 2.0 * v) * 0.5
				var z := side * (float(p.T) * 0.5 + v * (0.6 + 0.8 * _h(i, int(side), 42)))
				var c: Color = stones[int(_h(i, int(side), 43) * 3.99)]
				skirt.append(_cube(Vector3(x, v * 0.15 - sink, z), v, c, 0.0, 1.0))
				if _h(i, int(side), 44) < 0.25:
					skirt.append(_cube(Vector3(x + v * 0.25, v * 0.65 - sink, z - side * v * 0.2), v * 0.7, c.darkened(0.1), 0.0, 1.0))
	return {"body": [], "over": over, "skirt": skirt}


## Crack lines from the hits on a Breakable wall (earth: glowing, turning; ice: white, straight): stepped polylines of M
## voxels from each struck point, grown one segment every few frames, longer at the 33% state; `race`: the break's crack
## web runs over the whole face.
static func _cracks(S: Dictionary, D: Dictionary, col: Color, vm: float, straight: bool, race: bool, p: Dictionary) -> Array:
	var out := []
	var st := int(S.state)
	var cfs := float(D.crack_frames_per_seg)
	var segs_n: Array = D.crack_segs
	var bn: Array = D.crack_branches
	var target := int(segs_n[1]) if st >= 2 else int(segs_n[0])
	var prev := int(segs_n[0]) if st >= 2 else 0
	var starts := []
	for h: Dictionary in S.hits:
		if st == 0 and not race:
			break
		starts.append([float(h.x), float(h.y), float(h.z), float(h.age), int(h.i)])
	if race:
		starts.append([0.0, 0.95, -1.0, float(S.a), 99])
		starts.append([0.0, 0.95, 1.0, float(S.a), 98])
	if st >= 2 and D.has("web"):
		var wr := _rng(int(S.seed), "web")
		for q in int(D.web):
			starts.append([wr.randf_range(-0.9, 0.9), wr.randf_range(0.25, 1.6), -1.0 if q % 2 == 0 else 1.0, float(S.state_age), 50 + q])
	for sp: Array in starts:
		var r := _rng(int(S.seed), "crack", int(sp[4]))
		var nb := r.randi_range(int(bn[0]), int(bn[1]))
		var age := float(sp[3])
		var shown := mini(target, mini(int(age / cfs) + 1, prev + int(float(S.state_age) / cfs) + 1))
		if race and int(sp[4]) >= 98:
			shown = int(age / cfs) + 1
		for b in nb:
			var ang := TAU * float(b) / float(nb) + r.randf_range(-0.4, 0.4)
			var pos := Vector2(float(sp[0]), float(sp[1]))
			for s in shown:
				if not straight and r.randf() < 0.5:
					ang += PI * 0.25 * (1.0 if r.randf() < 0.5 else -1.0)
				elif straight and r.randf() < 0.2:
					ang += PI / 6.0 * (1.0 if r.randf() < 0.5 else -1.0)
				for q in 2:
					pos += Vector2(cos(ang), sin(ang)) * vm
					if pos.y < vm * 0.5 or pos.y > float(p.H) or absf(pos.x) > float(p.L) * 0.5:
						break
					out.append(_cube(Vector3(snappedf(pos.x, vm * 0.5), snappedf(pos.y, vm * 0.5), float(sp[2]) * 0.24), vm * 0.75, col, float(D.crack_e), 0.0))
	return out


static func _air_d(p: Dictionary, S: Dictionary, pal: VfxPalette) -> Dictionary:
	var A := dict("wall.air")
	var body := []
	var L := float(p.L)
	var H := float(p.H)
	var vm := float(p.vm)
	var st := int(S.state)
	var u := _break_u(p, S)
	var over := _air_spirals(p, S, pal)
	if u >= 1.0:
		return {"body": [], "over": over, "skirt": []}
	var y_top := float(S.rows) * float(p.v)
	var cm := float(A.col_m)
	var nc := int(round(L / cm))
	var period := float(A.period_m)
	var dk := float((A.state_dash_k as Array)[st]) * (1.0 - u)
	var bodyc := pal.color("air", "body")
	var edge := pal.color("air", "edge")
	var core := pal.color("air", "core")
	var hits: Array = S.hits
	var t := float(S.t)
	for c in nc:
		if _h(c, st, 51) > float((A.state_keep as Array)[st]):
			continue
		var x0 := -L * 0.5 + (float(c) + 0.5) * cm
		var spd := lerpf(float(A.rise_mps[0]), float(A.rise_mps[1]), _h(c, 0, 52))
		var ph := _h(c, 0, 53) * period
		var dash := lerpf(float(A.dash[0]), float(A.dash[1]), _h(c, 0, 54)) * dk
		var z := (float(c % 2) * 2.0 - 1.0) * float(p.T) * 0.25
		var ny := int(H / vm)
		for j in ny:
			var y := (float(j) + 0.5) * vm
			if y > y_top:
				break
			var s := fposmod(y - t * spd + ph, period)
			if s > dash:
				continue
			var x := x0 + sin(y * float(A.sway_k) + t * float(A.sway_hz) * TAU + float(c)) * float(A.sway_m)
			for h: Dictionary in hits:
				var age := float(h.age)
				if age > float(A.hit_frames):
					continue
				var dd := Vector2(x - float(h.x), y - float(h.y)).length()
				if dd < float(A.bend_r_m):
					x += signf(x - float(h.x) + 0.001) * float(A.bend_m) * (1.0 - dd / float(A.bend_r_m)) * (1.0 - age / float(A.hit_frames))
			var yy := y
			if u > 0.0:
				x *= 1.0 + u * float(A.burst_k)
				yy += u * float(A.burst_up_m) * (y / H)
			var head := s > dash - vm * 1.5
			body.append(_cube(Vector3(snappedf(x, vm * 0.5), yy, z), vm, core if head else (bodyc if j % 3 != 0 else edge),
				(float(A.e_head) if head else float(A.e_line)) * _front(y, p, S), 0.0))
	return {"body": body, "over": over, "skirt": []}


## The air wall disperses as 3 gust spirals (bible 4.4 "rings", drawn as air's own open spirals): each opens from the
## wall's middle, turning as it spreads, the next a few frames later and the other way round, and thins out cube by cube
## as it goes (energy leaves by thinning, never a pop). They start once the curtain's refraction has shrunk away
## (wall.air_haze_out_frames), so the wall stays inside its draw calls (bible 6.11). Wall-local, deterministic.
static func _air_spirals(p: Dictionary, S: Dictionary, pal: VfxPalette) -> Array:
	var out := []
	if float(S.a) < 0.0:
		return out
	var A := dict("wall.air")
	var sp := VfxData.dict("vfx.air.spiral")
	var vs := float(VfxData.arr("vfx.voxel_m")[1])
	var r1: Array = A.spiral_r_m
	var unit := VoxelShape.spiral(1.0, int(sp.arms), float(sp.turns), float(sp.r_in), vs, pal.color("air", "body"),
		float(VfxData.dict("vfx.body.air").impact_spiral), Vector3.BACK, pal.color("air", "core"))
	for i in int(A.spirals):
		var a := float(S.a) - f("wall.air_haze_out_frames") - float(i) * float(A.spiral_gap_frames)
		var life := float(p.collapse_f) + float(A.spiral_life_step_frames) * float(i)
		if a < 0.0 or a >= life:
			continue
		var u := a / life
		var ease := 1.0 - (1.0 - u) * (1.0 - u)
		var r := lerpf(float(r1[0]), float(r1[1]) * (1.0 + float(A.spiral_r_step) * float(i)), ease)
		var bs := SpellFx._basis_fwd(Vector3.BACK if i % 2 == 0 else Vector3.FORWARD)
		bs = bs * Basis(Vector3.BACK, float(A.spiral_roll) * float(i) + TAU * float(sp.spin_turns) * (1.0 if i % 2 == 0 else -1.0) * ease)
		var at := Vector3(0.0, float(p.H) * 0.5, float(A.spiral_z_step_m) * (float(i) - 1.0))
		for k in unit.size():
			if _h(i, k, 61) >= 1.0 - u:
				continue
			var c: Array = unit[k]
			out.append(_cube(at + bs * ((c[0] as Vector3) * Vector3(r, r, 1.0)), float(c[1]) * r, c[2], float(c[3]), 0.0))
	return out


## Ice: the Breakable segments carry the slab; this draws the hard edge lines at its joints, the star glints, the white
## crack lines (a web by 33%; over the whole face before it shatters), and the frost creeping over the floor at its foot.
static func _ice_d(p: Dictionary, S: Dictionary, pal: VfxPalette) -> Dictionary:
	var I := dict("wall.ice")
	var over := []
	var skirt := []
	var vm := float(p.vm)
	var v := float(p.v)
	var bases: Array = S.segs
	var seg_m := float(I.seg_m)
	var n := bases.size()
	var half: Array = I.half_m
	var a := float(S.a)
	var race := a >= 0.0 and not bool(S.get("shattered", false))
	if bool(S.get("shattered", false)):
		bases = []
		n = 0
	var edge := pal.color("ice", "edge")
	var core := pal.color("ice", "core")
	for k in n:
		var yb := float(bases[k])
		var xc := (float(k) + 0.5) * seg_m - float(n) * seg_m * 0.5
		if k < n - 1:
			for j in int(float(I.art_h_m) / v):
				var y := yb + (float(j) + 0.5) * v
				if y < 0.0:
					continue
				var hz := float(half[0]) + float(half[1]) * (y - yb) / float(I.art_h_m)
				for side: float in [-1.0, 1.0]:
					over.append(_cube(Vector3(xc + seg_m * 0.5, y, side * (hz + vm * 0.25)), vm * 0.8, edge, float(I.edge_e), 0.0))
	if n > 0:
		# glints: star crosses on the faces, each flashing 6 frames, then hanging dim for 0.4 s
		var gr := _rng(int(S.seed), "glints")
		var t := float(S.t)
		var sv := float(VfxData.arr("vfx.voxel_m")[0])
		for g in int(I.glints):
			var gx := gr.randf_range(-0.45, 0.45) * float(p.L)
			var gy := gr.randf_range(0.3, 1.8)
			var gz := (-1.0 if g % 3 != 2 else 1.0) * (float(half[0]) + vm * 0.5)
			if gy > float(S.rows) * v:
				continue
			var ph := fposmod(t * float(I.glint_rate_hz) + gr.randf(), 1.0) * FPS / float(I.glint_rate_hz)
			var e := 0.0
			if ph < float(I.glint_flash_frames):
				e = float(I.glint_e)
			elif ph < float(I.glint_flash_frames) + float(I.glint_hang_frames):
				e = float(I.glint_hang_e)
			if e <= 0.0:
				continue
			for d: Vector3 in [Vector3.ZERO, Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN]:
				over.append(_cube(Vector3(gx, gy, gz) + d * sv, sv, core, e, 0.0))
		over.append_array(_cracks(S, I, core, vm, true, race, p))
	# frost creeping over the floor at the foot: stepped branches of rime, out from both faces (they sink with the rest)
	if int(S.rows) > 0:
		var fr := _rng(int(S.seed), "frost")
		var grow := mini(int(S.rows) / 3 + 1, 6)
		var sink := floorf(float(S.get("tail", 0.0)) * 4.0) / 4.0 * vm
		var acc := pal.color("ice", "accent")
		for b in 10:
			var side := -1.0 if b % 2 == 0 else 1.0
			var pos := Vector2(fr.randf_range(-0.5, 0.5) * float(p.L), side * float(p.T) * 0.5)
			var ang := PI * 0.5 * side + fr.randf_range(-0.6, 0.6)
			for s in grow:
				if fr.randf() < 0.4:
					ang += PI * 0.25 * (1.0 if fr.randf() < 0.5 else -1.0)
				for q in 2:
					pos += Vector2(cos(ang), sin(ang)) * vm
					skirt.append(_cube(Vector3(pos.x, vm * 0.1 - sink, pos.y), vm, acc, 0.35, 0.0))
	return {"body": [], "over": over, "skirt": skirt}


## The iris's opening at u (1 open, 0 shut).
static func iris_open(u: float) -> float:
	return pow(clampf(1.0 - u, 0.0, 1.0), 1.3)


static func _tk_d(p: Dictionary, S: Dictionary, pal: VfxPalette) -> Dictionary:
	var T := dict("wall.telekinesis")
	var body := []
	var over := []
	var L := float(p.L)
	var vm := float(p.vm)
	var st := int(S.state)
	var y_top := minf(float(S.rows) * float(p.v), float(p.H))
	var u := _break_u(p, S)
	var rim := pal.color("telekinesis", "body")
	var core := pal.color("telekinesis", "core")
	var edge := pal.color("telekinesis", "edge")
	if y_top <= vm:
		return {"body": [], "over": [], "skirt": []}
	var cy := y_top * 0.5
	var hx := L * 0.5 - vm * 0.5
	var hy := y_top * 0.5 - vm * 0.5
	var t := float(S.t)
	var fl := int(floorf(t * float(T.flicker_hz)))
	var shrink := 1.0
	var f0 := float(T.frame_shrink_from)
	if u > f0:
		shrink = 1.0 - (u - f0) / (1.0 - f0)
	if float(S.a) >= float(p.collapse_f):
		# (the pinch: a bright point for a few frames, then nothing: the ring and the sparks carry it out)
		if float(S.a) - float(p.collapse_f) < float(T.pin_frames):
			for d: Vector3 in [Vector3.ZERO, Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN]:
				body.append(_cube(Vector3(0, cy, 0) + d * vm, vm, core, 3.0, 0.0))
		return {"body": body, "over": [], "skirt": _pebbles(p, S, pal, T, cy)}
	# The frame (and the faint halo frame outside it): closed, bright beads, gaps and warping as it is damaged.
	var gap := float((T.state_gap as Array)[st])
	var warp := int((T.state_warp_vox as Array)[st])
	var k := 0
	for ring in 2:
		var ex := hx + (float(T.halo_m) if ring == 1 else 0.0)
		var ey := hy + (float(T.halo_m) if ring == 1 else 0.0)
		var nx := int(round(2.0 * ex / vm))
		var ny := int(round(2.0 * ey / vm))
		var pts := []
		for i in nx + 1:
			pts.append(Vector2(-ex + float(i) * vm, -ey))
			pts.append(Vector2(-ex + float(i) * vm, ey))
		for j in range(1, ny):
			pts.append(Vector2(-ex, -ey + float(j) * vm))
			pts.append(Vector2(ex, -ey + float(j) * vm))
		for q in pts.size():
			k += 1
			if ring == 1 and q % 2 == 1:
				continue
			if ring == 0 and _h(q, fl, 61) < gap:
				continue
			var pt: Vector2 = pts[q] * shrink
			var off := 0.0
			if warp > 0:
				off = float(warp) * vm * (1.0 if _h(q / 4, fl, 62) < 0.5 else -1.0)
			var corner := absf(absf(pt.x) - ex * shrink) < vm * 0.6 and absf(absf(pt.y) - ey * shrink) < vm * 0.6
			var bead := ring == 0 and (q % int(T.bead_every) == 0 or corner)
			var c := edge if ring == 1 else (core if bead else rim)
			var e := float(T.e_halo) if ring == 1 else (float(T.e_bead) if bead else float(T.e_rim))
			body.append(_cube(Vector3(pt.x, cy + pt.y, off), vm, c, e * _front(cy + pt.y, p, S), 0.0))
	if u <= 0.0:
		# Ripples: closed rectangles flowing out from the heart at a constant speed, fading as they go (C1: energy).
		var nr := int(T.ripples)
		for q in nr:
			var s := fposmod(t * float(T.ripple_mps) + float(q) / float(nr), 1.0)
			if s < 0.08:
				continue
			var ex := hx * s
			var ey := hy * s
			var sp := float(T.ripple_space) * vm
			var nx := int(2.0 * ex / sp)
			var ny := int(2.0 * ey / sp)
			var e := float(T.e_ripple) * (1.0 - s) * (1.0 - s)
			for i in nx + 1:
				for sy: float in [-1.0, 1.0]:
					over.append(_cube(Vector3(-ex + float(i) * sp, cy + sy * ey, 0.0), vm * 0.8, rim, e, 0.0))
			for j in range(1, ny):
				for sx: float in [-1.0, 1.0]:
					over.append(_cube(Vector3(sx * ex, cy - ey + float(j) * sp, 0.0), vm * 0.8, rim, e, 0.0))
	else:
		# The iris: an 8-sided opening shrinking and turning, each blade's edge running on from its corner to the frame.
		var nb := int(T.iris_blades)
		var R := minf(hx, hy) * float(T.iris_r_k) * iris_open(u)
		var th0 := deg_to_rad(float(T.iris_turn_deg)) * u
		var verts := []
		for i in nb:
			var a := th0 + TAU * float(i) / float(nb)
			verts.append(Vector2(cos(a), sin(a)) * R)
		for i in nb:
			var va: Vector2 = verts[i]
			var vb: Vector2 = verts[(i + 1) % nb]
			var ln := va.distance_to(vb)
			var ns := maxi(1, int(ln / vm))
			for s in ns:
				var q: Vector2 = va.lerp(vb, float(s) / float(ns))
				body.append(_cube(Vector3(q.x, cy + q.y, 0.0), vm, core, float(T.e_bead), 0.0))
			var dirv := (vb - va).normalized()
			var q2 := vb
			for s in 80:
				q2 += dirv * vm
				if absf(q2.x) > hx * shrink or absf(q2.y) > hy * shrink:
					break
				body.append(_cube(Vector3(q2.x, cy + q2.y, 0.0), vm, rim, float(T.e_rim), 0.0))
	return {"body": body, "over": over, "skirt": _pebbles(p, S, pal, T, cy)}


## Stones hanging under the pane, slowly turning, each with a violet underglow; they drop when it closes.
static func _pebbles(p: Dictionary, S: Dictionary, pal: VfxPalette, T: Dictionary, _cy: float) -> Array:
	var out := []
	if int(S.rows) < int(p.rows):
		return out
	var L := float(p.L)
	var vm := float(p.vm)
	var sv := float(VfxData.arr("vfx.voxel_m")[0])
	var t := float(S.t)
	var a := float(S.a)
	var py: Array = T.pebble_y
	var greys := [Color("#5d5a55"), Color("#77736b"), Color("#6a665f")]
	for i in int(T.pebbles):
		var bx := -L * 0.45 + (float(i) + 0.5) * L * 0.9 / float(T.pebbles) + (_h(i, 0, 71) - 0.5) * 0.15
		var y0 := lerpf(float(py[0]), float(py[1]), _h(i, 0, 72))
		var ph := TAU * (float(T.pebble_orbit_hz) * t + _h(i, 0, 73))
		var sz := float(VfxData.arr("vfx.voxel_m")[2]) if _h(i, 0, 74) < 0.3 else vm
		var pos := Vector3(bx + cos(ph) * 0.05, y0 + sin(ph * 2.0) * 0.025, (_h(i, 0, 75) - 0.5) * 0.3 + sin(ph) * 0.05)
		if a >= 0.0:
			var drop := 0.5 * 9.8 * pow(a / FPS, 2.0)
			pos.y = maxf(sz * 0.5, pos.y - drop)
		pos.y -= floorf(float(S.get("tail", 0.0)) * 4.0) / 4.0 * sz
		out.append(_cube(pos, sz, greys[i % 3], 0.0, 1.0))
		if a < 0.0:
			out.append(_cube(pos + Vector3(0, -sz * 0.5 - sv, 0), sv, pal.color("telekinesis", "body"), float(T.underglow_e), 0.0))
	return out
