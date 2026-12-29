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

## Seed salts (named, so two decals or two drops of one wall never share a variant).
const SALT_DECAL := 10
const SALT_WET := 7
const SALT_DROP := 11
## Wall-local axes of the wave and the blow (-Z the face the foe sees, bible 4.4 frame above).
const FWD_L := Vector3(0, 0, -1)

static var _table: Dictionary = {}
static var _fill_mats := {}         # (earth) the stone's voxel material with its fill lift, per source tag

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
var hp := 0.0                       # (set from wall.hp in _init)
var hp_max := 0.0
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
var stopped: Array = []             # missiles stopped on this wall's face whose impact shape it dresses: {fx, part, b0}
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
var _rubble: Array = []             # (earth, ice) the Breakable pieces the blows knocked off this wall
var _glow: Array = []               # (earth) seam cubes riding the broken chunks: {piece, local}
var _break_x := 0.0                 # (water) where along the wall the collapse starts (the last blow, or the middle)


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


## One number of wall.draw (the drawing's voxel-native offsets and steps).
static func f_draw(key: String) -> float:
	return float(dict("wall.draw")[key])


## One school's part of wall.draw.
static func _draw_d(sc: String) -> Dictionary:
	return dict("wall.draw")[sc]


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
			# (the seams flash once, 2 frames, then the stone comes apart into its chunks; the seams ride the chunks they
			# split, still glowing, and cool in steps as they fall)
			var E := dict("wall.earth")
			var seams := earth_seam_points(P, {"seed": _seed, "segs": _seg_bases()})
			var fresh := _collapse_segments(float(E.break_J) if _by_hit else float(E.expire_J), _bdir if _by_hit else Vector3.DOWN)
			_attach_glow(seams, fresh)
		if school == "water" and a == int(P.collapse_f) / 2:
			# (the wave lands: the wet floor it leaves, along its front, wash_m forward; the decal outlives the effect)
			var Wp: Dictionary = dict("wall.water").puddle
			var wz := float(dict("wall.water").wash_m)
			for q in int(Wp.decals):
				var xk := (float(q) + 0.5) / float(Wp.decals) - 0.5
				fx.director.decals.place("wet", origin + basis * Vector3(xk * float(P.L), 0.0, -wz * 0.5), Vector3.UP, float(Wp.decal_k), fx.id + SALT_WET * (q + 1))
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
		fx._part(comet_rb, "fade", float(dict("wall.comet").fade_s), {})
		comet_rb.set_meta("wall_own", true)
		comet_rb = null
	fx._cue("wall_rise", origin)
	for nm: String in ["body", "over", "skirt"]:
		var s := VoxelShape.new()
		s.name = "Wall_" + nm
		s.transform = Transform3D(basis, origin)
		fx.add_child(s)
		set(nm, s)
	if (school == "earth" or school == "ice") and not fx.draw_only:
		_make_segments()   # (draw-only in play: the executor's own Breakable panels are that wall)
	_emit(school + ".skirt", "skirt", Vector3(0, f("wall.skirt_y_m"), 0), fwd, 1.0, "")
	var dc := dict("wall.decal")
	var ak: Array = dc.at_k
	for q in ak.size():
		fx.director.decals.place(String(dc[school]), origin + basis.x * float(ak[q]) * float(P.L), Vector3.UP, float(dc.size_k), fx.id + SALT_DECAL * (q + 1))
	var li: Dictionary = VfxData.school(school, "light")
	if light > 0:
		fx.director.lights.release(light)
	light_e = float(li.energy) * fx.light_k * f("wall.light_k")
	if school == "blades":
		light = -1
		return
	light = fx.director.lights.request("travel", fx.pal.color(school, "light"), light_e, float(li.range),
		_light_rest(), {"flicker_hz": float(li.flicker_hz), "flicker_amp": float(li.flicker_amp)})
	if school == "air":
		var A := dict("wall.air")
		for sx: float in [-1.0, 1.0]:
			var dz := FxDistort.make("heat", float(A.distort_r_m), 0.0, Color(0, 0, 0, 0), fx.director.low_graphics)
			dz.position = origin + basis.x * sx * float(A.distort_x_m) + Vector3.UP * float(P.H) * 0.5
			fx.add_child(dz)
			distort.append(dz)
	elif school == "telekinesis":
		var dz := FxDistort.make("lens", float(dict("wall.telekinesis").lens_r0_m), 0.0, fx._lens_rim(school), fx.director.low_graphics)
		fx.add_child(dz)
		distort.append(dz)


func _risen() -> void:
	fx._beat("risen")
	fx.phase = "hold"
	fx.director.governor.set_kind(fx.id, "tail")
	_emit(school + ".idle", "idle", Vector3.ZERO, fwd, 1.0, "wall_idle")


## Where the wall's one light rests (bible 6.11): behind its middle, or (earth) on the foe's side, lighting the stone he sees.
func _light_rest() -> Vector3:
	var lt := dict("wall.light")
	var fr: Dictionary = lt.front
	var mid := origin + Vector3.UP * float(P.H) * 0.5
	return mid + fwd * float(fr[school]) if fr.has(school) else mid - fwd * float(lt.back_m)


## What this wall does to the secondaries of a blow it takes (or a missile it burns or drops): spx.dress (bible 4.1 / 4.4).
func dresser() -> Callable:
	return dress_spec.bind(school)


## A blow's spec dressed in the wall's matter. Stone Lance's travel dust stays warm before contact. At the wall
## the dust takes its tint from the school. Heavy chips still use lit matter and the original ballistic motion.
static func dress_spec(sp: Dictionary, key: String, sc: String) -> Dictionary:
	if not bool(sp.get("matter", false)):
		return sp
	var D := dict("wall.dress")
	var w: Dictionary = D.get(sc, {})
	var out := sp.duplicate()
	var defaults := VoxelEmitter.defaults()
	var g: Vector3 = sp.get("gravity", defaults.gravity)
	var dust := g.y > float(D.heavy_g)
	if key == "earth.travel":
		w = D.earth
	var cols: Array = w.get("dust" if dust else "chunk", [])
	if not cols.is_empty():
		out["colors"] = cols.map(func(c: String) -> Color: return Color.html(c))
		out["weights"] = Vector3(1, 1, 0)
	out["hero"] = 1.0
	out["life_var"] = float(D.life_var)
	if float(w.get("sheen", 0.0)) > 0.0:
		out["sheen"] = float(w.sheen)
	if dust:
		# Matter's RGB is attenuated before lighting and turns near-black in the courtyard. Use the emissive pass
		# for motes, shrink before the energy falls, and count emission time in the total tail.
		out["matter"] = false
		out["energy"] = float(D.dust_energy)
		out["fade_start"] = float(D.fade_start)
		var mix: Array = D.dust_mix
		out["mix"] = Vector3(float(mix[0]), float(mix[1]), float(mix[2]))
		out["life"] = minf(float(sp.get("life", defaults.life)), float(D.dust_life_s))
		out["gravity"] = Vector3(g.x, minf(g.y, float(D.dust_gravity_y)), g.z)
		out["damping"] = maxf(float(sp.get("damping", 0.0)), float(D.dust_damping))
		out["shrink"] = float(D.shrink)
		out["grow_s"] = minf(float(sp.get("grow_s", defaults.grow_s)), float(out.life) * (1.0 - float(D.shrink)))
		out["spin"] = Vector2.ZERO
	else:
		out["life"] = minf(float(sp.get("life", defaults.life)), float(D.chunk_life_s))
		out["fade_start"] = float(D.fade_start)
		if w.has("chunk_mix"):
			var cm: Array = w.chunk_mix
			out["mix"] = Vector3(float(cm[0]), float(cm[1]), float(cm[2]))
		out["shrink"] = maxf(float(sp.get("shrink", defaults.shrink)), float(D.shrink) * float(D.chunk_shrink_k))
	if out.has("emit_s"):
		out["emit_s"] = minf(float(out.emit_s), float(D.emit_s))
	return out


static func dress_light_k(sc: String) -> float:
	return float((dict("wall.dress").get(sc, {}) as Dictionary).get("light_k", 1.0))


## Expired (6 s) or broken (its durability gone): the school's own end, 30 frames (bible 4.4).
func start_break(by_hit: bool, dir: Vector3) -> void:
	if break_f >= 0 or rows <= 0:
		return
	break_f = fx.f
	_by_hit = by_hit
	_bdir = dir
	_break_x = float((hits.back() as Dictionary).x) if by_hit and not hits.is_empty() else 0.0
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


## The crack web has run over the whole face: the slab shatters into crisp shards (the wall's own cubes, _ice_shards), the
## Breakable slab goes with it (a shattered ice wall is no cover: it melts), and the melt leaves the wet floor.
func _shatter() -> void:
	_shattered = true
	fx._beat("shatter")
	var I := dict("wall.ice")
	_emit("ice.collapse", "collapse", Vector3.ZERO, _bdir if _bdir.length() > 0.01 else fwd, 1.0, "")
	for sg: Variant in segs:
		if is_instance_valid(sg) and not sg.broken:
			sg.broken = true
			sg._gone()
	_release_segments()
	# (the chips the blows knocked off shatter with it: the burst of shards covers the frame they go)
	var B: Variant = load(BREAKABLE) if not _rubble.is_empty() else null
	for pc: Variant in _rubble:
		if is_instance_valid(pc):
			(B.pieces as Array).erase(pc)
			(pc as Node).queue_free()
	_rubble = []
	var mt: Dictionary = I.melt
	for q in int(mt.decals):
		var xk := (float(q) + 0.5) / float(mt.decals) - 0.5
		fx.director.decals.place("wet", origin + basis.x * xk * float(P.L), Vector3.UP, float(mt.decal_k), fx.id + SALT_WET * (q + 1))
	if fx.director.cues.cues.has("impact_ice"):
		fx._cue("impact_ice", origin + Vector3.UP)


## The iris's last frame: the pinch (a bright point, a ripple, a spit of sparks; the pebbles drop).
func _pinch() -> void:
	_pinched = true
	var c := origin + Vector3.UP * float(P.H) * 0.5
	_emit("telekinesis.collapse", "pinch", Vector3.ZERO, fwd, 1.0, "")
	_tk_rings(c, -fwd, float((dict("wall.telekinesis").ring as Dictionary).base_f), true)


## Ripple rings (bible 4.4 telekinesis): n of them, each base_f + step_f x its index frames long, growing at the ripple
## speed, the next delay_f later. `own`: the wall's (the pinch), else the blow's (counted on the impact).
func _tk_rings(at: Vector3, axis: Vector3, base_f: float, own: bool) -> void:
	var rg: Dictionary = dict("wall.telekinesis").ring
	for r in int(rg.n):
		var rs := VoxelShape.new()
		rs.set_cubes(VoxelShape.release_ring("telekinesis", 1.0, fx.pal))
		fx.add_child(rs)
		if own:
			rs.set_meta("wall_own", true)
		var fr := base_f + float(rg.step_f) * float(r)
		fx._part(rs, "ring", fr / FPS, {"r0": float(rg.r0_m), "r1": VfxData.f("vfx.distort.ripple_speed_mps") * fr / FPS,
			"at": at, "axis": axis, "delay": float(r) * float(rg.delay_f) / FPS})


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
		fx.director.lights.move(light, at - dir.normalized() * float(dict("wall.light").hit_offset_m))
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
				var B: Variant = load(BREAKABLE)
				var before: int = (B.pieces as Array).size()
				_voxel_dust_only(func() -> void: seg.struck(at, float(D.chip_J), dir))
				# (what a blow knocks off is the wall's: ice takes it with it when it shatters)
				_rubble.append_array((B.pieces as Array).slice(before))
		"air":
			var sp := VfxData.dict("vfx.air.spiral")
			var hr: Dictionary = dict("wall.air").hit_ring
			var rs := VoxelShape.new()
			rs.set_cubes(VoxelShape.spiral(1.0, int(sp.arms), float(sp.turns), float(sp.r_in), float(VfxData.arr("vfx.voxel_m")[0]), fx.pal.color("air", "body"), float(VfxData.dict("vfx.body.air").impact_spiral), Vector3.BACK, fx.pal.color("air", "core")))
			fx.add_child(rs)
			fx._part(rs, "ring", float(hr.frames) / FPS, {"r0": float(hr.r0_m), "r1": float(hr.r1_m), "at": at - dir.normalized() * float(hr.at_m), "axis": -dir.normalized(), "spin": TAU * float(sp.spin_turns)})
		"telekinesis":
			var rg: Dictionary = dict("wall.telekinesis").ring
			_tk_rings(at - dir.normalized() * float(rg.hit_at_m), -dir.normalized(), float(rg.hit_base_f), false)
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


## A blade curtain is not cover. Use the visible height, even during the rise.
## For moving bodies test their swept plane crossing. Callers tracking overlap
## directly may use blade_contact with a body radius and their own contact latch.
func blade_crossing(a: Vector3, b: Vector3, kind: String) -> Dictionary:
	if school != "blades" or break_f >= 0 or rows <= 0:
		return {}
	var c := crossing(a, b)
	if c.is_empty() or not bool(c.inside):
		return {}
	return _blade_response(c, kind, 0.0)


func blade_contact(at: Vector3, kind: String, pad := 0.0) -> Dictionary:
	if school != "blades" or break_f >= 0 or rows <= 0:
		return {}
	var lp := basis.inverse() * (at - origin)
	if absf(lp.z) > face_half() + pad:
		return {}
	var normal := basis.z if lp.z >= 0.0 else -basis.z
	return _blade_response({"at": at, "n": normal, "inside": true, "local": lp}, kind, pad)


func _blade_response(c: Dictionary, kind: String, pad: float) -> Dictionary:
	var lp: Vector3 = c.local
	if absf(lp.x) > float(P.L) * 0.5 + pad or lp.y < -pad or lp.y > float(rows) * float(P.v) + pad:
		return {}
	var stop := kind in ["ice", "summon", "wood", "corpse"]
	if not stop and kind != "body" and kind != "water":
		return {}
	c["cut"] = kind != "water"
	c["stop"] = stop
	c["impulse_k"] = float(dict("wall.blades").water_k) if kind == "water" else (0.0 if stop else 1.0)
	return c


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
	if school == "blades":
		if m.school in ["water", "ice"]:
			missiles.append({"fx": m, "done": false, "c": c})
		return
	if school in ["water", "earth", "ice"]:
		m.stop_at(c.at, c.n, "stone" if school == "earth" else "none", dresser(), dress_light_k(school))
		if (dict("wall.dress").get(school, {}) as Dictionary).has("hero_shrink_f"):
			stopped.append({"fx": m, "part": {}, "b0": Basis.IDENTITY})
		return
	if school == "fire" or m.school == "earth":
		# Air and TK hand over the missile at the face, but its travel dust was already spawned on approach.
		m.dress = dresser()
	missiles.append({"fx": m, "done": false, "c": c})


## (water, ice: fix round 3) A missile stopped on this face draws its own school's impact shape there (a stone lance's
## crack star and its ring of heavy blocks), which on a water sheet or pale ice dies to near-black cracks for 20 frames.
## The wall keeps its flash (hold) and then shrinks it into the struck point over wall.dress.<school>.hero_shrink_f
## frames, before its seams go dark: the wall's own cracks, holes and dressed chips carry the blow from there.
## (The shape's basis is scaled each frame; a shape shrinking to nothing never pops.)
func _dress_heroes() -> void:
	if stopped.is_empty():
		return
	var hs: Array = (dict("wall.dress").get(school, {}) as Dictionary).get("hero_shrink_f", [])
	var left := []
	for e: Dictionary in stopped:
		var m: SpellFx = e.fx
		if not is_instance_valid(m):
			continue
		if (e.part as Dictionary).is_empty():
			for p: Dictionary in m.parts:
				if String(p.kind) == "hero" and String((p.data as Dictionary).get("beat", "")) == "impact":
					e.part = p
					e.b0 = (p.data as Dictionary).basis
					break
			if (e.part as Dictionary).is_empty():
				if not m.done:
					left.append(e)
				continue
		var p: Dictionary = e.part
		var a := (m.t - float(p.t0)) * FPS
		var k := clampf(1.0 - (a - float(hs[0])) / float(hs[1]), 0.0, 1.0)
		var node: Node3D = p.node
		if k <= 0.0:
			if is_instance_valid(node):
				node.visible = false
			continue
		(p.data as Dictionary).basis = (e.b0 as Basis).scaled(Vector3.ONE * k)
		left.append(e)
	stopped = left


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
		if ahead > m.speed * maxf(_dt, 1.0 / FPS) * f_draw("hand_over_k"):
			continue
		e.done = true
		if break_f >= 0 or rows <= 0 or (e.c.local as Vector3).y > float(rows) * float(P.v):
			continue
		if school == "blades":
			var cut := blade_crossing(m.from, m.to, m.school)
			if cut.is_empty():
				continue
			hit(at, m.J, m.school, m.aim)
			if bool(cut.stop):
				m.hand_over()
			else:
				m.J *= float(cut.impulse_k)
				fx._spawn("water.impact", "spray", at, m.aim, fx.mult * 0.5, "")
			continue
		hit(at, m.J, m.school, m.aim)
		match school:
			"fire":
				var s := VoxelShape.new()
				s.name = "CaughtFire"
				fx.add_child(s)
				carried.append({"fx": m, "shape": s, "k": float(M.fire_catch_k) * m.body_m})
				fx._spawn("fire.travel", "caught", p, m.aim, fx.mult * float(M.fire_trail_k), "caught", true)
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
		s.transform = Transform3D(SpellFx._basis_fwd(m.aim), p + Vector3.UP * m.body_m * float(M.fire_lift_k))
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
			if (d.pos as Vector3).y + v.y * dt <= fx.director.floor_y + float(M.floor_m):
				var at := Vector3((d.pos as Vector3).x, fx.director.floor_y + float(M.floor_m), (d.pos as Vector3).z)
				var sc := String(d.school)
				var keep := fx.dress
				fx.dress = dresser()
				fx._spawn(sc + ".impact", "tk_drop", at, Vector3.UP, fx.mult * float(M.tk_impact_k), "", false, 1.0, sc)
				fx.dress = keep
				fx.director.decals.place(String(VfxData.school(sc, "decal")), at, Vector3.UP, float(M.drop_decal_k), fx.id + SALT_DROP)
				if fx.director.cues.cues.has("impact_floor"):
					fx._cue("impact_floor", at)
				gone = true
		d.vel = v
		d.pos = (d.pos as Vector3) + v * dt
		if gone:
			SpellFx._free(s)
			fx._part(rb, "fade", float(M.fade_frames) / FPS, {})
			diverted.erase(d)
			continue
		var bc := VoxelShape.body(String(d.school), float(d.body_m), "travel", VfxSeed.rng(int(d.id), "body", step), fx.pal)
		if String(d.mode) == "telekinesis" and int(d.stage) == 0:
			# (gripped: a violet rim round it while the pane holds it)
			bc.append_array(VoxelShape.ring(float(d.body_m) * float(M.tk_rim_k), int(M.tk_rim_n), float(VfxData.arr("vfx.voxel_m")[0]), fx.pal.color("telekinesis", "body"), float(dict("wall.telekinesis").e_rim), Vector3.BACK))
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
		if school == "earth":
			_fill_lift(b, float(D.fill_emission))
		segs.append(b)


## A segment's base (local y) for `r` risen rows: it heaves up out of the floor, each segment lagging its own rows.
func seg_base(k: int, r: int) -> float:
	var D := dict("wall." + school)
	var lag: Array = D.lag_rows
	var rk := clampi(r - int(lag[k % lag.size()]), 0, int(P.rows))
	return float(rk) * float(P.v) - float(D.art_h_m)


## The segments come apart into their Breakable chunks; -> the chunks that fall (what stood sunk in the floor is freed).
func _collapse_segments(J: float, dir: Vector3) -> Array:
	if segs.is_empty():
		return []
	var B: Variant = load(BREAKABLE)
	var before: int = (B.pieces as Array).size()
	var back := f("wall.break_back_m")
	for s: Variant in segs:
		if is_instance_valid(s) and not s.broken:
			_voxel_dust_only(func() -> void: s.collapse(s.position + Vector3.UP * float(P.H) * 0.5 + (Vector3.ZERO if dir.y < -0.5 else -dir * back), dir, J))
	# (the part of the wall that stood sunk in the floor stays in the ground: only what stood above it falls)
	var fresh: Array = (B.pieces as Array).slice(before)
	var out := []
	for pc: Variant in fresh:
		if is_instance_valid(pc) and (pc as Node3D).position.y < fx.director.floor_y - float(P.v):
			(B.pieces as Array).erase(pc)
			(pc as Node).queue_free()
		elif is_instance_valid(pc):
			if school == "earth":
				_fill_lift(pc, float(dict("wall.earth").rubble_emission))
			out.append(pc)
	_release_segments()
	return out


## (earth) Each glowing seam point is carried by the chunk nearest it (at most glow.per_piece on one), in its own frame.
func _attach_glow(seams: Array, pieces_: Array) -> void:
	_glow = []
	if pieces_.is_empty():
		return
	var G: Dictionary = dict("wall.earth").glow
	var used := {}
	for lp: Vector3 in seams:
		var wp := origin + basis * lp
		var best: Node3D = null
		var bd := INF
		for pc: Node3D in pieces_:
			if not is_instance_valid(pc) or int(used.get(pc.get_instance_id(), 0)) >= int(G.per_piece):
				continue
			var d := pc.global_position.distance_squared_to(wp)
			if d < bd:
				bd = d
				best = pc
		if best == null:
			continue
		used[best.get_instance_id()] = int(used.get(best.get_instance_id(), 0)) + 1
		_glow.append({"piece": best, "local": best.global_transform.affine_inverse() * wp})


## (earth) The seam cubes on the falling chunks, wall-local, for break frame `a`: hot at first, cooling in steps (never
## a fade-out pop: the last step is a dim ember that the next frame leaves).
func _glow_cubes(a: float) -> Array:
	var out := []
	var G: Dictionary = dict("wall.earth").glow
	if _glow.is_empty() or a < 0.0:
		return out
	var k := (a - float(dict("wall.earth").seam_flash_frames)) / float(G.frames)
	if k < 0.0 or k >= 1.0:
		return out
	var st := floorf(k * float(G.steps)) / float(G.steps - 1)
	var ee: Array = G.e
	var e := lerpf(float(ee[0]), float(ee[1]), st)
	var c := fx.pal.color("earth", "core").lerp(Color.html(String(G.cool)), st)
	var inv := basis.inverse()
	for gl: Dictionary in _glow:
		var pc: Variant = gl.piece
		if not is_instance_valid(pc):
			continue
		var wp: Vector3 = (pc as Node3D).global_transform * (gl.local as Vector3)
		out.append(_cube(inv * (wp - origin), float(P.vm) * float(G.size_k), c, e, 0.0))
	return out


## (earth) Lift the conjured stone's key and fill (fix round 1: nearly black in the night, only the seams read): its voxel
## material takes a small emission of its own colour, so the blocks (and the chunks they break into, which keep their
## meshes) read against the floor. One copy of the material per source, shared by every earth wall.
static func _fill_lift(n: Node, k: float) -> void:
	for c: Node in n.get_children():
		_fill_lift(c, k)
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		for i in mi.get_surface_override_material_count():
			var m := mi.get_surface_override_material(i) as ShaderMaterial
			if m == null:
				continue
			var key := "%d|%s" % [m.get_instance_id(), k]
			if not _fill_mats.has(key):
				var m2 := m.duplicate() as ShaderMaterial
				m2.set_shader_parameter("emission", k)
				_fill_mats[key] = m2
			mi.set_surface_override_material(i, _fill_mats[key])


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


# A detached director can play another wall without ever pumping the
# SceneTree deletion queue. Finish only its own retired cover here, after
# collapse callbacks. Detached bodies also never receive _exit_tree.
func _release_segments() -> void:
	for s: Variant in segs:
		if not is_instance_valid(s):
			continue
		if s.is_inside_tree():
			if not s.is_queued_for_deletion():
				s.queue_free()
		else:
			var B: Variant = load(BREAKABLE)
			B.all.erase(s)
			SpellFx._free(s)
	segs = []


## Stop everything this wall owns now (the lab between moments; a match that ends).
func dispose() -> void:
	_release_segments()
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
		preview.transform = Transform3D(basis, origin + Vector3.UP * float(pv.lift_m))
		var pr: Array = pv.pulse_k
		preview.set_fade(1.0, float(pv.energy) * lerpf(float(pr[0]), float(pr[1]), floorf(w * (lv - 1.0) + 0.5) / (lv - 1.0)))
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
	_dress_heroes()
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
	var cap := int(f_draw("key_age_cap_f"))
	for h: Dictionary in hits:
		hk += "%d," % mini(int(ff) - int(h.f), cap)
	var gl := _glow_cubes(float(a)) if break_f >= 0 else []
	var key := "%d|%d|%d|%d|%s|%d|%d|%d" % [rows, step, state, a, hk, mini(int(ff) - state_f, cap), int(_tail_u(ff) * f_draw("sink_levels")), int(ff) if not gl.is_empty() else 0]
	if key != _key:
		_key = key
		var S := {"rows": rows, "step": step, "t": float(step) / f("wall.texture_step_hz"), "state": state, "state_age": ff - float(state_f),
			"a": float(a), "seed": _seed, "hits": _hits_now(ff), "bdir": basis.inverse() * _bdir, "by_hit": _by_hit, "tail": _tail_u(ff),
			"segs": _seg_bases(), "shattered": _shattered, "break_x": _break_x}
		var d := draw(school, P, S, fx.pal)
		(d.over as Array).append_array(gl)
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
			e = 1.0 + float(F.flicker_amp) * (floorf(w * float(F.flicker_levels) + 0.5) / float(F.flicker_levels) - 0.5)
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
		var at := _light_rest()
		# (the hit flare: the school's light x hit_light_k at the struck point; on ice the glassy face throws it back, so
		# its extra is scaled by the dress's light_k and the flare stays local, fix round 1)
		var flare := 1.0 + (f("wall.hit_light_k") - 1.0) * dress_light_k(school)
		if not hits.is_empty() and ff - float((hits.back() as Dictionary).f) < f("wall.flash_frames"):
			fl = flare
			at = fx.director.lights.slots[fx.director.lights._find(light)].pos if fx.director.lights._find(light) >= 0 else at
		var bu := clampf(float(a) / float(P.collapse_f), 0.0, 1.0) if break_f >= 0 else 0.0
		fx.director.lights.set_energy(light, light_e * fl * (1.0 - bu) * (1.0 - bu) + (light_e * (flare - 1.0) if break_f >= 0 and a < int(f("wall.flash_frames")) else 0.0))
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
## (the heaved stones, the frost creep, the pebbles) sinks away in steps before the effect ends, never pops.
func _tail_u(ff: float) -> float:
	if fx.end_f <= 0:
		return 0.0
	var sink := f("wall.tail_sink_frames")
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
		if key == "earth.hit":
			sp = dress_spec(sp, key, school)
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
		"blades":
			return _blade_curtain(p, S, pal)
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


## A row of counter-rotating upright steel blades. The edge, inlay and spine
## alternate in depth so the slats remain readable from either side.
static func _blade_curtain(p: Dictionary, S: Dictionary, pal: VfxPalette) -> Dictionary:
	var B := dict("wall.blades")
	var out := []
	var result := {"body": out, "over": [], "skirt": []}
	var fall := _break_u(p, S)
	var h := float(S.rows) * float(p.v) * (1.0 - fall * fall)
	if h <= 0.0:
		return result
	var n := maxi(3, roundi(float(p.L) / float(B.pitch_m)))
	var pitch := float(p.L) / float(n)
	var v := float(p.vm)
	var count := ceili(h / v)
	var steel := pal.color("blades", "matter")
	var gold := pal.color("blades", "core")
	var edge := pal.color("blades", "edge")
	for i in n:
		var x := (float(i) + 0.5) * pitch - float(p.L) * 0.5
		var t := float(S.t) * float(B.turns_s) * (1.0 if i % 2 == 0 else -1.0)
		var th := TAU * (t + float(B.phase) * float(i))
		var side := Vector3(cos(th), 0.0, sin(th))
		var glint := roundi(fposmod(2.0 * t + float(i) * float(B.flash_step), 1.0) * float(count))
		for j in count:
			var u := (float(j) + 0.5) / float(count)
			var spine := Vector3(x, h * u, 0.0) + side * (float(B.bow_m) * (4.0 * u * (1.0 - u) - 0.5))
			var tip := spine + side * v
			var flash := j == glint
			var scale := 1.0 - fall
			out.append(VoxelShape.cube(spine, v * float(B.spine_k) * scale, steel, 0.0, float(B.bevel), float(B.sheen)))
			out.append(VoxelShape.cube(tip, v * scale * (float(B.flash_k) if flash else 1.0), edge if flash else gold, float(B.flash_e if flash else B.energy) * scale, float(B.edge_bevel)))
	return result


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
	var cl := float(_draw_d("fire").collapse_levels)
	var hk := float((F.state_h as Array)[st]) * (1.0 - floorf(u * cl) / cl)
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
		var bx := -L * 0.5 + (float(i) + 0.5) * L / float(n) + r.randf_range(-float(F.x_jitter), float(F.x_jitter)) * L / float(n)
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
				var y := h + float(F.smoke_above_m) + fposmod(float(S.t) * float(F.smoke_rise_mps) + float(q) * cyc / float(ns) + float(i) * float(_draw_d("fire").smoke_phase_m), cyc)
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
	if float(S.a) >= 0.0:
		return _water_break(p, S, pal, W)
	var body := []
	var L := float(p.L)
	var v := float(p.v)
	var vm := float(p.vm)
	var st := int(S.state)
	var t := float(S.t)
	var y_top := float(S.rows) * v
	var core := pal.color("water", "core")
	var accent := pal.color("water", "accent")
	var holes := _water_holes(p, S, W)
	var sheet := _water_sheet(p, S, pal, W, holes)
	for i in sheet.size():
		var x := (float(i) + 0.5) * v - L * 0.5
		var colm: Dictionary = sheet[i]
		for j: int in colm:
			var ce: Array = colm[j]
			var e := float(ce[1])
			var y := (float(j) + 0.5) * v
			body.append(_cube(Vector3(x, y, _flow_z(x, y, t, W)), v, ce[0], e, 1.0 if e <= 0.0 else 0.0, 1.0))
	# Drips running down from the lower edge of each torn hole (M voxels in front of the sheet).
	for hl: Array in holes:
		var y0 := float(hl[1]) - float(hl[2])
		for k in int(W.drips):
			var dx := snappedf(float(hl[0]) + (float(k) - float(int(W.drips) - 1) * 0.5) * v * float(W.drip_gap_k), vm)
			var run_m := float(W.drip_rows) * v
			var dy := fposmod(t * float(W.drip_mps) + _h(int(hl[3]), k, 87) * run_m, run_m)
			for q in 2:
				var y := y0 - dy - float(q) * vm
				if y > vm and y < y_top:
					body.append(_cube(Vector3(dx, y, _flow_z(dx, y, t, W) - v * 0.5 - vm * 0.5), vm, core if q == 0 else accent, float(W.foam_e) * (1.0 - float(W.drip_tail_k) * float(q)), 0.0))
	# The foam lip: rows of M voxels riding the top, white and ragged (water's bright accent, bible 2.3).
	var top := y_top
	if top > v:
		var nl := int(round(L / vm))
		for i in nl:
			if _h(i, st, 21) < float((W.lip_break as Array)[st]):
				continue
			var x := (float(i) + 0.5) * vm - L * 0.5
			for q in int(W.lip_rows):
				var jy := (_h(i, int(S.step), q) - 0.5) * 2.0 * float(W.lip_jitter_m)
				var y := top - vm * (float(q) - 0.5) + jy
				body.append(_cube(Vector3(x, y, _flow_z(x, y, t, W)), vm, core, float(W.e_lip) * (1.0 - float(W.lip_fall_k) * float(q)), 0.0))
	# (the splash skirt rides in the sheet's own shape: two draws for all of it, bible 6.11)
	body.append_array(_water_skirt(p, S, pal, W, 1.0))
	return {"body": body, "over": [], "skirt": []}


## A corrugated surface, carried downward with the flow. Adjacent columns share a wave so the folds read at distance.
static func _flow_z(x: float, y: float, t: float, W: Dictionary) -> float:
	var phase := (y + t * float(W.flow_mps)) / float(W.flow_length_m) + x / float(W.flow_width_m)
	return snappedf(sin(TAU * phase) * float(W.flow_depth_m), float(W.flow_step_m))


## (water) The falling sheet's cells, per column a {row: [colour, emission]} (a torn or thinned cell is missing): the hold
## and collapse use the same cells (so the water keeps its streaks, its thinning and
## its torn holes while it falls, never a plain slab). Streaks fall at 1-2 m/s quantised to the row; each is brightest at
## its leading (lowest) cell, where a drop may sparkle, and fades towards its tail (streak_tail_k), so the sheet reads as
## falling water, not tiles.
static func _water_sheet(p: Dictionary, S: Dictionary, pal: VfxPalette, W: Dictionary, holes: Array) -> Array:
	var out := []
	var L := float(p.L)
	var v := float(p.v)
	var st := int(S.state)
	var t := float(S.t)
	var y_top := float(S.rows) * v
	var core := pal.color("water", "core")
	var accent := pal.color("water", "accent")
	var bodyc := pal.color("water", "body")
	var deep := pal.color("water", "edge")
	var hits: Array = S.hits
	var cols := int(p.cols)
	var nr := int(p.rows)
	var thin := float((W.state_thin as Array)[st])
	var sr: Array = W.streak_rows
	var sg: Array = W.streak_gap_rows
	var sm: Array = W.streak_mps
	var broke := float(S.a) >= 0.0
	for i in cols:
		var colm := {}
		out.append(colm)
		var x := (float(i) + 0.5) * v - L * 0.5
		var run := i / int(W.ribbon_w)
		var ribbon := bodyc if run % 2 == 0 else bodyc.lerp(deep, float(W.ribbon_mix))
		# (this column's falling streak: its own speed, length and gap; the rows it has fallen, quantised to the row)
		var slen := int(lerpf(float(sr[0]), float(sr[1]) + 0.99, _h(i, 1, 81)))
		var per := slen + int(lerpf(float(sg[0]), float(sg[1]) + 0.99, _h(i, 2, 81)))
		var off := int(floorf(t * lerpf(float(sm[0]), float(sm[1]), _h(i, 0, 81)) / v)) + int(_h(i, 3, 81) * float(per))
		for j in nr:
			var y := (float(j) + 0.5) * v
			if y > y_top:
				break
			if not broke and (i == 0 or i == cols - 1) and sin(TAU * float(W.wobble_hz) * t + float(j) * float(W.wobble_k) + float(i)) < 0.0:
				continue
			# (damage thins the flow: cells torn out of the falling water, in 2x2 clumps that fall with it)
			if thin > 0.0 and _h(i / 2, (j + off) / 2, 84) < thin:
				continue
			var rim := false
			var cut := false
			for hl: Array in holes:
				var hr := _rag_r(float(hl[2]), x - float(hl[0]), y - float(hl[1]), int(hl[3]), int(S.step), float(W.hole_rag))
				var d := Vector2(x - float(hl[0]), y - float(hl[1])).length()
				if d < hr:
					cut = true
				elif d < hr + v:
					rim = true
			for h: Dictionary in hits:
				var age := float(h.age)
				if age > float(W.hit_frames):
					continue
				var r0 := float(W.hit_hole_r_m)
				var hr := _rag_r(r0, x - float(h.x), y - float(h.y), 90 + int(h.i), int(S.step), float(W.hole_rag))
				var d := Vector2(x - float(h.x), y - float(h.y)).length()
				# (the hole refills from above: its upper edge comes down as the sheet falls into it)
				var ceil_y := float(h.y) + r0 - 2.0 * r0 * age / float(W.hit_frames)
				if d < hr and y < ceil_y:
					cut = true
				elif d < hr + v and y < ceil_y + v:
					rim = true
			if cut:
				continue
			var q := posmod(j + off, per)
			var col := ribbon
			var e := 0.0
			if rim:
				# (a torn edge: broken foam, re-rolled at the texture step, lighter water between; never a clean outline)
				var fr := _h(i, j, int(S.step) / 2 + 300)
				if fr < float(W.rim_foam_p):
					col = core
					e = float(W.foam_e)
				elif fr < float(W.rim_foam_p) + float(W.rim_light_p):
					col = ribbon.lerp(accent, float(W.streak_mix))
					e = float(W.e_streak)
			elif q < slen:
				# (the streak: brightest at its leading cell, fading up its tail)
				var fade := 1.0 - float(W.streak_tail_k) * float(q) / float(maxi(1, slen - 1))
				col = ribbon.lerp(accent, float(W.streak_mix) * fade)
				e = float(W.e_streak) * fade
				if q == 0 and _h(i, (j + off) / per, 83) < float(W.sparkle_p):
					# (a falling drop's sparkle at the streak's leading edge)
					col = core
					e = float(W.e_sparkle)
			elif j < int(W.deep_rows):
				col = deep
			if not broke and _front(y, p, S) > 1.0:
				col = core
				e = float(W.e_lip)
			colm[j] = [col, e]
	return out


## (water) The torn holes of the damage state: [x, y, r, id], placed once per wall (seeded).
static func _water_holes(p: Dictionary, S: Dictionary, W: Dictionary) -> Array:
	var out := []
	var st := int(S.state)
	var hr := _rng(int(S.seed), "holes")
	var yk: Array = W.hole_y_k
	var rj: Array = W.hole_r_jitter
	for q in int((W.state_holes as Array)[st]):
		out.append([hr.randf_range(-float(W.hole_x_k), float(W.hole_x_k)) * float(p.L), hr.randf_range(float(yk[0]), float(yk[1])) * float(p.H),
			float((W.state_hole_r_m as Array)[st]) * hr.randf_range(float(rj[0]), float(rj[1])), q])
	return out


## A ragged radius: `r` varied by direction (8 sectors, re-rolled at the texture step) by up to +-rag/2: torn water, never
## a clean glyph outline.
static func _rag_r(r: float, dx: float, dy: float, id: int, step: int, rag: float) -> float:
	var ns := int(dict("wall.water").rag_sectors)
	var sector := int(floorf((atan2(dy, dx) + PI) / TAU * float(ns))) % ns
	return r * (1.0 + rag * (_h(id, sector, step / 2) - 0.5))


## (water) The splash-and-drip skirt at the foot: white foam along both faces and spray voxels hopping up and falling back
## (g = -9.8), droplets shaded, foam specks emissive. k: how much of it is left (the collapse takes it).
static func _water_skirt(p: Dictionary, S: Dictionary, pal: VfxPalette, W: Dictionary, k: float) -> Array:
	var out := []
	if int(S.rows) <= 0 or k <= 0.0:
		return out
	var K: Dictionary = W.skirt
	var v := float(p.v)
	var vm := float(p.vm)
	var L := float(p.L)
	var t := float(S.t)
	var core := pal.color("water", "core")
	var accent := pal.color("water", "accent")
	var g := float(W.g)
	var nf := int(round(L / v))
	for side: float in [-1.0, 1.0]:
		for i in nf:
			for r in int(K.foam_rows):
				if _h(i, int(S.step) + r * 13, 91 + int(side)) > k * float(K.foam_keep):
					continue
				var x := (float(i) + _h(i, int(S.step) + r, 94)) * v - L * 0.5
				var z := side * (v * 0.5 + float(K.foam_out_m) * _h(i, r, 92 + int(side)))
				out.append(_cube(Vector3(x, vm * (0.5 + float(r)), z), vm, core, float(K.e_foam), 0.0))
	var su: Array = K.spray_up_mps
	var so: Array = K.spray_out_mps
	var per := float(K.spray_period_s)
	for n in int(round(float(K.spray) * k)):
		var side := -1.0 if n % 2 == 0 else 1.0
		var tau := fposmod(t + _h(n, 0, 93) * per, per)
		var vy := lerpf(float(su[0]), float(su[1]), _h(n, 1, 93))
		var y := vy * tau - 0.5 * g * tau * tau
		if y <= 0.0:
			continue
		var x := (_h(n, 2, 93) - 0.5) * L
		var z := side * (v * 0.5 + lerpf(float(so[0]), float(so[1]), _h(n, 3, 93)) * tau)
		var foam := n % 3 == 0
		out.append(_cube(Vector3(snappedf(x, vm * 0.5), y, z), vm, core if foam else accent, float(K.e_foam) if foam else 0.0, 0.0 if foam else 1.0, 1.0))
	return out


## (water) The collapse (bible 4.4, fix round 1): column by column from where it broke, each column slumps forward while
## its top rows curl over as a breaking foam lip, shedding droplets; the front washes wash_m forward; the columns that
## have landed lay the puddle film and foam, which thin out over the next beat (the wet decal stays: WallFx.frame()).
static func _water_break(p: Dictionary, S: Dictionary, pal: VfxPalette, W: Dictionary) -> Dictionary:
	var body := []
	var L := float(p.L)
	var H := float(p.H)
	var v := float(p.v)
	var vm := float(p.vm)
	var cf := float(p.collapse_f)
	var a := float(S.a)
	var u := a / cf
	var core := pal.color("water", "core")
	var accent := pal.color("water", "accent")
	var bodyc := pal.color("water", "body")
	var cols := int(p.cols)
	var nr := int(p.rows)
	var wash := float(W.wash_m)
	var bx := float(S.get("break_x", 0.0))
	var t := float(S.t)
	var landed := []
	var ct: Array = W.curl_turn
	var du: Array = W.drop_up_mps
	var df: Array = W.drop_fwd_mps
	# (the sheet keeps its streaks, its thinning and its torn holes as it falls: the same cells, slumping)
	var sheet := _water_sheet(p, S, pal, W, _water_holes(p, S, W))
	for i in cols:
		var x := (float(i) + 0.5) * v - L * 0.5
		var colm: Dictionary = sheet[i]
		var d0 := float(W.col_delay) * clampf(absf(x - bx) / L * 2.0, 0.0, 1.0) * (1.0 - float(W.col_jitter) * (1.0 - _h(i, 0, 86)))
		var c := clampf((u - d0) / float(W.col_share), 0.0, 1.0)
		landed.append(c)
		# droplets: every drop_every-th column throws one off its curling crest once the curl has formed (drop_at),
		# forward and up, falling at g; a drop that reaches the floor has joined the wash
		if i % int(W.drop_every) == 0 and c >= float(W.drop_at):
			var tau := (u - d0 - float(W.drop_at) * float(W.col_share)) * cf / FPS
			var tip0 := _water_curl(float(W.drop_at), nr, v, W)
			var vy := lerpf(float(du[0]), float(du[1]), _h(i, 1, 87))
			var vf := lerpf(float(df[0]), float(df[1]), _h(i, 2, 87))
			var y := tip0.y + vy * tau - 0.5 * float(W.g) * tau * tau
			if y > vm * 0.5:
				var foam := _h(i, 3, 87) < float(W.drop_foam_p)
				body.append(_cube(Vector3(snappedf(x, vm * 0.5), y, tip0.x - vf * tau), vm, core if foam else accent, float(W.foam_e) if foam else 0.0, 0.0 if foam else 1.0, 1.0))
		if c >= 1.0:
			continue
		# the surge: the wash running forward along the floor, thinning from the back at the end. Never a slab: a ragged
		# front of foam (each column a cell ahead or behind, surge_rag_vox), a low, wet, low-saturation run of water behind
		# it with lighter streaks (surge_sat toward the puddle's grey, surge_streak_p), and only broken foam cells riding
		# on top near the front (surge_top_p), its back edge ragged too
		var sl := float(W.wash_m) * (1.0 - (1.0 - c) * (1.0 - c))
		var rag := int(W.surge_rag_vox)
		var ns := maxi(0, roundi(sl / v) - (rag if _h(i, 0, 88) < 0.5 else 0))
		var thin0 := int(float(ns) * clampf((c - float(W.surge_thin_from)) / (1.0 - float(W.surge_thin_from)), 0.0, 1.0))
		thin0 = mini(ns, thin0 + (rag if _h(i, 1, 88) < 0.5 else 0))
		var wet := bodyc.lerp(Color.html(String((W.puddle as Dictionary).film_grey)), float(W.surge_sat))
		var wet_hi := wet.lerp(accent, float(W.streak_mix))
		for k in range(thin0, ns + 1):
			var z := -float(k) * v
			for r in int(W.surge_rows):
				var front := k == ns
				if r > 0 and (k <= ns / 2 or (not front and _h(i, k, 89) >= float(W.surge_top_p))):
					continue
				var col := wet_hi if _h(i, k + int(S.step), 90) < float(W.surge_streak_p) else wet
				if r > 0:
					col = accent.lerp(core, float(W.curl_foam_mix))
				body.append(_cube(Vector3(x, (float(r) + 0.5) * v, z), v, core if front else col, float(W.foam_e) if front else 0.0, 0.0 if front else 1.0, 1.0))
		# the standing water falls straight down (it shrinks; it does not tip like a board) ...
		var stand := int(floorf(float(nr) * pow(1.0 - c, float(W.slump_pow))))
		if stand <= 0:
			continue
		var nc := mini(int(W.curl_rows), stand)
		# (the column shortens from the bottom: the rows it keeps are its upper ones, still streaked, still torn)
		var shift := nr - stand
		for j in stand - nc:
			if not colm.has(j + shift):
				continue
			var ce: Array = colm[j + shift]
			var y := (float(j) + 0.5) * v
			var e := float(ce[1])
			var z := _flow_z(x, y, t, W) * (1.0 - c) - float(W.stand_lean_m) * c * float(j) / float(stand)
			body.append(_cube(Vector3(x, y, z), v, ce[0], e, 1.0 if e <= 0.0 else 0.0, 1.0))
		# ... and its top rows curl over forward as a breaking lip, foam at the tip
		var pos := Vector2(-float(W.stand_lean_m) * c, (float(stand - nc) + 0.5) * v)
		var turn := lerpf(float(ct[0]), float(ct[1]), c) * PI
		for k in nc:
			var ph := turn * (float(k) + 1.0) / float(nc)
			pos += Vector2(-sin(ph), cos(ph)) * v
			var tip := k >= nc - int(W.curl_tip_rows)
			var src := stand - nc + k + shift
			if not tip and not colm.has(src):
				continue
			var col: Color = core if tip else (colm[src] as Array)[0]
			var ce := float(W.e_lip) * (1.0 - float(W.lip_cool) * c) if tip else float((colm[src] as Array)[1])
			if not tip and k >= nc / 2:
				col = col.lerp(accent, float(W.curl_foam_mix))
			body.append(_cube(Vector3(x, maxf(pos.y, v * 0.5), pos.x), v if not tip else vm * float(W.curl_tip_k), col, ce, 1.0 if ce <= 0.0 else 0.0, 1.0))
	# (one shape for the whole collapse: the wall keeps inside its six draw calls with the break's emitters, bible 6.11)
	body.append_array(_water_puddle(p, S, pal, W, landed, a - cf))
	body.append_array(_water_skirt(p, S, pal, W, 1.0 - clampf(u * 2.0, 0.0, 1.0)))
	return {"body": body, "over": [], "skirt": []}


## (water) Where a column's curl tip is at progress c: (z, y) wall-local (the droplets leave from it).
static func _water_curl(c: float, nr: int, v: float, W: Dictionary) -> Vector2:
	var stand := int(floorf(float(nr) * pow(1.0 - c, float(W.slump_pow))))
	var nc := mini(int(W.curl_rows), stand)
	var ct: Array = W.curl_turn
	var pos := Vector2(-float(W.stand_lean_m) * c, (float(stand - nc) + 0.5) * v)
	var turn := lerpf(float(ct[0]), float(ct[1]), c) * PI
	for k in nc:
		var ph := turn * (float(k) + 1.0) / float(nc)
		pos += Vector2(-sin(ph), cos(ph)) * v
	return pos


## (water) What the wave leaves: a shaded low-saturation film (flush with the floor, ragged, where the columns landed) and
## foam specks over it, both thinning out over their 30 frames after the collapse. `pa`: frames after the collapse (<0
## during it). `landed`: each column's progress.
static func _water_puddle(p: Dictionary, S: Dictionary, pal: VfxPalette, W: Dictionary, landed: Array, pa: float) -> Array:
	var out := []
	var Pd: Dictionary = W.puddle
	var v := float(p.v)
	var vm := float(p.vm)
	var L := float(p.L)
	var fk := clampf(pa / float(Pd.film_frames), 0.0, 1.0)
	var ok := clampf(pa / float(Pd.foam_frames), 0.0, 1.0)
	if fk >= 1.0 and ok >= 1.0:
		return out
	var film := pal.color("water", "body").lerp(Color.html(String(Pd.film_grey)), float(Pd.film_sat))
	var fm: Array = Pd.film_m
	var cz := -float(W.wash_m) * float(Pd.centre_k)
	var cols := landed.size()
	for i in cols:
		if float(landed[i]) < float(Pd.film_from):
			continue
		var x := (float(i) + 0.5) * v - L * 0.5
		var nz := int(ceil(float(fm[1]) / v))
		for k in range(-nz, nz + 1):
			var z := cz + float(k) * v
			var q := Vector2(x / float(fm[0]), (z - cz) / float(fm[1])).length_squared()
			if q > 1.0 - float(Pd.film_rag) * _h(i, k, 95):
				continue
			if _h(i, k, 96) < fk:
				continue
			out.append(_cube(Vector3(x, -v * 0.5 + float(Pd.film_top_m), z), v, film, 0.0, 1.0, 1.0))
	for n in int(Pd.foam):
		var i := int(_h(n, 0, 97) * float(cols - 1))
		if float(landed[i]) < float(Pd.foam_from) or _h(n, 1, 97) < ok:
			continue
		var x := (float(i) + 0.5) * v - L * 0.5 + (_h(n, 2, 97) - 0.5) * v
		var z := cz + (_h(n, 3, 97) - 0.5) * 2.0 * float(fm[1])
		out.append(_cube(Vector3(snappedf(x, vm * 0.5), vm * float(Pd.foam_y_k), snappedf(z, vm * 0.5)), vm, pal.color("water", "core"), float(Pd.foam_e) * (1.0 - ok), 0.0))
	return out


## Earth: the Breakable segments carry the stone; this draws their glowing seams (a jagged vertical seam and branches on
## the foe's face per segment, the joints on the caster's), the glowing cracks the hits open, and the heaved floor round
## the base. (Once it breaks, the seams ride the chunks: WallFx._glow_cubes.)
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
	if not bases.is_empty():
		for lp: Vector3 in earth_seam_points(p, {"seed": S.seed, "segs": bases}):
			over.append(_cube(lp, vm * f_draw("seam_k"), seam, e_seam, 0.0))
		# the caster's face: the joints between the segments
		var seg_m := float(E.seg_m)
		var n := bases.size()
		var half: Array = E.half_m
		for k in n - 1:
			var yb := float(bases[k])
			var xc := (float(k) + 0.5) * seg_m - float(n) * seg_m * 0.5
			for j in int(float(E.art_h_m) / v):
				var y := yb + (float(j) + 0.5) * v
				if y < 0.0:
					continue
				var hz := float(half[0]) + float(half[1]) * (1.0 - (y - yb) / float(E.art_h_m))
				over.append(_cube(Vector3(xc + seg_m * 0.5, y, hz + vm * f_draw("joint_out_vox")), vm * f_draw("joint_k"), seam, e_seam, 0.0))
		over.append_array(_cracks(S, E, pal.color("earth", "core"), vm, false, false, p))
	# The heaved floor: shaded lumps of stone along both faces, the floor broken where the wall came up; they sink away
	# with the rest at the end.
	if int(S.rows) > 0:
		var cols := int(p.cols) + 2
		var sink := floorf(float(S.get("tail", 0.0)) * f_draw("sink_levels")) / f_draw("sink_levels") * v
		var hv: Dictionary = E.heave
		var stones := [pal.color("earth", "body"), pal.color("earth", "accent")]
		for c: String in hv.greys:
			stones.append(Color.html(c))
		for side: float in [-1.0, 1.0]:
			for i in cols:
				if _h(i, int(side), 41) < float(hv.skip):
					continue
				var x := (float(i) + 0.5) * v - (L + 2.0 * v) * 0.5
				var z := side * (float(p.T) * 0.5 + v * lerpf(float(hv.out_k[0]), float(hv.out_k[1]), _h(i, int(side), 42)))
				var c: Color = stones[int(_h(i, int(side), 43) * (float(stones.size()) - 0.01))]
				skirt.append(_cube(Vector3(x, v * float(hv.y_k) - sink, z), v, c, 0.0, 1.0))
				if _h(i, int(side), 44) < float(hv.second_p):
					skirt.append(_cube(Vector3(x + v * 0.25, v * (float(hv.y_k) + 0.5) - sink, z - side * v * 0.2), v * float(hv.second_k), c.darkened(float(hv.second_dark)), 0.0, 1.0))
	return {"body": [], "over": over, "skirt": skirt}


## (earth) The glowing seams on the foe's face, wall-local: one jagged seam up each segment (it steps a voxel sideways
## at seam_turn_p of its rows) and its branches. S: seed, segs (segment bases).
static func earth_seam_points(p: Dictionary, S: Dictionary) -> Array:
	var E := dict("wall.earth")
	var out := []
	var vm := float(p.vm)
	var bases: Array = S.segs
	var seg_m := float(E.seg_m)
	var n := bases.size()
	var half: Array = E.half_m
	var sx := float(E.seam_x_m)
	for k in n:
		var yb := float(bases[k])
		var xc := (float(k) + 0.5) * seg_m - float(n) * seg_m * 0.5
		var r := _rng(int(S.seed), "seam", k)
		var x := xc + r.randf_range(-sx, sx)
		var ny := int(float(E.art_h_m) / vm)
		var path := []
		for j in ny:
			var yr := (float(j) + 0.5) * vm
			if _h(k, j, 31) < float(E.seam_turn_p):
				x = clampf(x + (vm if _h(k, j, 32) < 0.5 else -vm), xc - seg_m * f_draw("seam_wander_k"), xc + seg_m * f_draw("seam_wander_k"))
			path.append(Vector2(x, yr))
		var bv: Array = E.branch_vox
		for q in int(E.branches):
			var j0 := r.randi_range(int(E.branch_from_vox), ny - int(E.branch_to_top_vox))
			var sgn := 1.0 if r.randf() < 0.5 else -1.0
			var bp: Vector2 = path[j0]
			for st in r.randi_range(int(bv[0]), int(bv[1])):
				bp += Vector2(sgn * vm, vm if _h(k, st + q * 7, 33) < float(E.seam_turn_p) else 0.0)
				path.append(bp)
		for pt: Vector2 in path:
			var y := yb + pt.y
			if y < 0.0 or y > float(p.H) + float(E.seam_above_m):
				continue
			var hz := float(half[0]) + float(half[1]) * (1.0 - pt.y / float(E.art_h_m))
			out.append(Vector3(pt.x, y, -hz - vm * f_draw("joint_out_vox")))
	return out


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
	var C := dict("wall.cracks")
	for h: Dictionary in S.hits:
		if st == 0 and not race:
			break
		starts.append([float(h.x), float(h.y), float(h.z), float(h.age), int(h.i)])
	if race:
		starts.append([0.0, float(C.race_y_m), -1.0, float(S.a), 99])
		starts.append([0.0, float(C.race_y_m), 1.0, float(S.a), 98])
	if st >= 2 and D.has("web"):
		var wr := _rng(int(S.seed), "web")
		for q in int(D.web):
			var wx: Array = C.web_x_m
			var wy: Array = C.web_y_m
			starts.append([wr.randf_range(float(wx[0]), float(wx[1])), wr.randf_range(float(wy[0]), float(wy[1])), -1.0 if q % 2 == 0 else 1.0, float(S.state_age), 50 + q])
	for sp: Array in starts:
		var r := _rng(int(S.seed), "crack", int(sp[4]))
		var nb := r.randi_range(int(bn[0]), int(bn[1]))
		var age := float(sp[3])
		var shown := mini(target, mini(int(age / cfs) + 1, prev + int(float(S.state_age) / cfs) + 1))
		if race and int(sp[4]) >= 98:
			shown = int(age / cfs) + 1
		for b in nb:
			var ang := TAU * float(b) / float(nb) + r.randf_range(-float(C.spread_rad), float(C.spread_rad))
			var pos := Vector2(float(sp[0]), float(sp[1]))
			for s in shown:
				if not straight and r.randf() < float(C.turn_p):
					ang += deg_to_rad(float(C.turn_deg)) * (1.0 if r.randf() < 0.5 else -1.0)
				elif straight and r.randf() < float(C.straight_turn_p):
					ang += deg_to_rad(float(C.straight_turn_deg)) * (1.0 if r.randf() < 0.5 else -1.0)
				for q in 2:
					pos += Vector2(cos(ang), sin(ang)) * vm
					if pos.y < vm * 0.5 or pos.y > float(p.H) or absf(pos.x) > float(p.L) * 0.5:
						break
					out.append(_cube(Vector3(snappedf(pos.x, vm * 0.5), snappedf(pos.y, vm * 0.5), float(sp[2]) * float(C.face_z_m)), vm * float(C.size_k), col, float(D.crack_e), 0.0))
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
	var shrink := clampf((float(p.collapse_f) - float(S.a)) / float(A.spiral_shrink_frames), 0.0, 1.0)
	var bodyc := pal.color("air", "body")
	var edge := pal.color("air", "edge")
	var core := pal.color("air", "core")
	var hits: Array = S.hits
	var t := float(S.t)
	# (damage: gaps that ride up the flow and ripple, the streaks bending round them; most of the curtain stays)
	var gaps := []
	var gr: Array = A.gap_r_m
	for q in int((A.state_gaps as Array)[st]):
		var gy := fposmod(_h(q, 0, 55) * H + t * float(A.gap_rise_mps), H)
		var gx := (_h(q, 1, 55) - 0.5) * L * float(A.gap_x_k) + sin(t * TAU * float(A.sway_hz) + float(q)) * float(A.gap_wobble_m)
		var gj: Array = A.gap_r_jitter
		gaps.append(Vector3(gx, gy, float(gr[mini(st - 1, gr.size() - 1)]) * lerpf(float(gj[0]), float(gj[1]), _h(q, 2, 55))))
	for c in nc:
		if _h(c, st, 51) > float((A.state_keep as Array)[st]):
			continue
		var x0 := -L * 0.5 + (float(c) + 0.5) * cm
		var spd := lerpf(float(A.rise_mps[0]), float(A.rise_mps[1]), _h(c, 0, 52))
		var ph := _h(c, 0, 53) * period
		var dash := lerpf(float(A.dash[0]), float(A.dash[1]), _h(c, 0, 54)) * dk
		var z := (float(c % 2) * 2.0 - 1.0) * float(p.T) * float(A.layer_z_k)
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
			var gone := false
			for gp: Vector3 in gaps:
				var dd := Vector2(x - gp.x, y - gp.y).length()
				if dd < gp.z:
					gone = true
					break
				if dd < gp.z + float(A.gap_bend_m) * 2.0:
					x += signf(x - gp.x + 0.001) * float(A.gap_bend_m) * (1.0 - (dd - gp.z) / (float(A.gap_bend_m) * 2.0))
			if gone:
				continue
			var yy := y
			if u > 0.0:
				x *= 1.0 + u * float(A.burst_k)
				yy += u * float(A.burst_up_m) * (y / H)
			var head := s > dash - vm * float(A.head_k)
			body.append(_cube(Vector3(snappedf(x, vm * 0.5), yy, z), vm * shrink, core if head else (bodyc if j % 3 != 0 else edge),
				(float(A.e_head) if head else float(A.e_line)) * _front(y, p, S), 0.0))
	return {"body": body, "over": over, "skirt": []}


## The air wall disperses as 3 gust spirals (bible 4.4 "rings", drawn as air's own open spirals): each opens from the
## wall's middle, turning as it spreads, the next a few frames later and the other way round. Each voxel is drawn as a
## short streak of S cubes along its motion (never larger than an M voxel, however wide the spiral) and shrinks to nothing
## over its own last frames, the ends staggered, so the gust thins away and nothing pops (fix round 1). They start once
## the curtain's refraction has shrunk away (wall.air_haze_out_frames), so the wall stays inside its draw calls (bible
## 6.11). Wall-local, deterministic.
static func _air_spirals(p: Dictionary, S: Dictionary, pal: VfxPalette) -> Array:
	var out := []
	if float(S.a) < 0.0:
		return out
	var A := dict("wall.air")
	var sp := VfxData.dict("vfx.air.spiral")
	var vs := float(VfxData.arr("vfx.voxel_m")[1])
	var unit := VoxelShape.spiral(1.0, int(sp.arms), float(sp.turns), float(sp.r_in), vs, pal.color("air", "body"),
		float(VfxData.dict("vfx.body.air").impact_spiral), Vector3.BACK, pal.color("air", "core"))
	var shrink := float(A.spiral_shrink_frames)
	var vmax := float(A.spiral_vox_m)
	for i in int(A.spirals):
		var a := float(S.a) - f("wall.air_haze_out_frames") - float(i) * float(A.spiral_gap_frames)
		var life := float(p.collapse_f) + float(A.spiral_life_step_frames) * float(i)
		if a < 0.0 or a >= life:
			continue
		var x0 := _air_spiral_xf(p, A, sp, i, a, life)
		var x1 := _air_spiral_xf(p, A, sp, i, maxf(a - 1.0, 0.0), life)
		for k in range(0, unit.size(), int(A.spiral_stride)):
			var end := life * (1.0 - float(A.spiral_end_spread) * _h(i, k, 61))
			var sf := clampf(floorf(end - a) / shrink, 0.0, 1.0)
			if sf <= 0.0:
				continue
			var c: Array = unit[k]
			var lp := c[0] as Vector3
			var pa: Vector3 = x0 * lp
			var mv: Vector3 = pa - x1 * lp
			var sz := minf(float(c[1]) * float(x0.basis.get_scale().x), vmax) * sf
			var dirv := mv.normalized() if mv.length() > 0.0001 else Vector3.ZERO
			for q in int(A.spiral_streak) if (k / int(A.spiral_stride)) % 2 == 0 else 1:
				# (the streak trails behind along the motion, each cube smaller: a voxel line, never a growing block)
				out.append(_cube(pa - dirv * sz * float(q), sz * pow(float(A.spiral_streak_k), float(q)), c[2], float(c[3]), 0.0))
	return out


## (air) One gust spiral's frame at frame `a` of its `life`: its radius (eased open), its turn, its place.
static func _air_spiral_xf(p: Dictionary, A: Dictionary, sp: Dictionary, i: int, a: float, life: float) -> Transform3D:
	var r1: Array = A.spiral_r_m
	var u := a / life
	var ease := 1.0 - (1.0 - u) * (1.0 - u)
	var r := lerpf(float(r1[0]), float(r1[1]) * (1.0 + float(A.spiral_r_step) * float(i)), ease)
	var bs := SpellFx._basis_fwd(Vector3.BACK if i % 2 == 0 else Vector3.FORWARD)
	bs = bs * Basis(Vector3.BACK, float(A.spiral_roll) * float(i) + TAU * float(sp.spin_turns) * (1.0 if i % 2 == 0 else -1.0) * ease)
	var at := Vector3(0.0, float(p.H) * 0.5, float(A.spiral_z_step_m) * (float(i) - 1.0))
	return Transform3D(bs * Basis.from_scale(Vector3(r, r, 1.0)), at)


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
					over.append(_cube(Vector3(xc + seg_m * 0.5, y, side * (hz + vm * f_draw("ice_edge_out_vox"))), vm * f_draw("joint_k"), edge, float(I.edge_e), 0.0))
	if n > 0:
		# glints: star crosses on the faces, each flashing 6 frames, then hanging dim for 0.4 s
		var gr := _rng(int(S.seed), "glints")
		var t := float(S.t)
		var sv := float(VfxData.arr("vfx.voxel_m")[0])
		var Di := _draw_d("ice")
		var gy_m: Array = Di.glint_y_m
		for g in int(I.glints):
			var gx := gr.randf_range(-float(Di.glint_x_k), float(Di.glint_x_k)) * float(p.L)
			var gy := gr.randf_range(float(gy_m[0]), float(gy_m[1]))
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
		var Fr: Dictionary = _draw_d("ice").frost
		var grow := mini(int(S.rows) / int(Fr.rows_per_step) + 1, int(Fr.steps))
		var sink := floorf(float(S.get("tail", 0.0)) * f_draw("sink_levels")) / f_draw("sink_levels") * vm
		var acc := pal.color("ice", "accent")
		var aj := float(Fr.aim_jitter_rad)
		for b in int(Fr.branches):
			var side := -1.0 if b % 2 == 0 else 1.0
			var pos := Vector2(fr.randf_range(-0.5, 0.5) * float(p.L), side * float(p.T) * 0.5)
			var ang := PI * 0.5 * side + fr.randf_range(-aj, aj)
			for s in grow:
				if fr.randf() < float(Fr.turn_p):
					ang += deg_to_rad(float(Fr.turn_deg)) * (1.0 if fr.randf() < 0.5 else -1.0)
				for q in 2:
					pos += Vector2(cos(ang), sin(ang)) * vm
					skirt.append(_cube(Vector3(pos.x, vm * float(Fr.y_vox) - sink, pos.y), vm, acc, float(Fr.e), 0.0))
	if a >= float(I.race_frames):
		# (shattered: the shards, the melt and the frost creep in one shape, inside the wall's six draw calls, bible 6.11)
		var sh := _ice_shards(p, S, pal, I)
		sh.append_array(skirt)
		return {"body": sh, "over": over, "skirt": []}
	return {"body": [], "over": over, "skirt": skirt}


## (ice) The shatter (bible 4.4 "crisp shards", fix round 1): the slab bursts into many angular slivers, 0.1-0.3 m (2-6 M
## voxels, one or two wide), two-tone shaded facets with an emissive edge at the tip and a glint now and then; they fly out
## from both faces (more along the blow), tumble in 45-degree steps, bounce once, slide and lie; then, over the tail beat,
## they melt in steps (losing voxels from the end, never a pop) while a cold film of melt water spreads under them and
## dries (the wet decal stays: WallFx._shatter). Wall-local, deterministic (seeded, analytic motion).
static func _ice_shards(p: Dictionary, S: Dictionary, pal: VfxPalette, I: Dictionary) -> Array:
	var out := []
	var a := float(S.a) - float(I.race_frames)
	if float(S.a) < 0.0 or a < 0.0:
		return out
	var Sh: Dictionary = I.shards
	var Mt: Dictionary = I.melt
	var L := float(p.L)
	var H := float(p.H)
	var T := float(p.T)
	var vm := float(p.vm)
	var v := float(p.v)
	var g := float(Sh.g)
	var tau := a / FPS
	var mk := clampf((float(S.a) - float(p.collapse_f)) / float(Mt.frames), 0.0, 1.0)
	var left := 1.0 - floorf(mk * float(Mt.steps)) / float(Mt.steps)
	if left <= 0.0:
		return out
	var facet_a := pal.color("ice", "accent")
	var facet_b := facet_a.lerp(pal.color("ice", "matter"), float(Sh.facet_mid))
	var core := pal.color("ice", "core")
	var bd: Vector3 = S.get("bdir", Vector3.ZERO)
	var Di := _draw_d("ice")
	var yk: Array = Di.shard_y_k
	var ok_: Array = Di.shard_out_k
	var xj := float(Di.shard_x_jitter_k)
	var lean := signf(bd.z) if bool(S.get("by_hit", false)) and absf(bd.z) > float(Di.shard_lean_min) else 0.0
	var r := _rng(int(S.seed), "shards")
	var sp: Array = Sh.speed_mps
	var up: Array = Sh.up_mps
	var lv: Array = Sh.len_vox
	var wv: Array = Sh.w_vox
	var step_r := deg_to_rad(float(Sh.turn_deg))
	for k in int(Sh.n):
		var p0 := Vector3(r.randf_range(-0.5, 0.5) * L, r.randf_range(float(yk[0]), float(yk[1])) * H, r.randf_range(-0.5, 0.5) * T)
		var side := -1.0 if r.randf() < 0.5 + float(Di.shard_lean_bias) * lean else 1.0
		var spd := r.randf_range(float(sp[0]), float(sp[1]))
		var vh := Vector3((p0.x / L) * spd + r.randf_range(-xj, xj) * spd, 0.0, side * spd * r.randf_range(float(ok_[0]), float(ok_[1])))
		var vy := r.randf_range(float(up[0]), float(up[1]))
		var n := r.randi_range(int(lv[0]), int(lv[1]))
		var w := r.randi_range(int(wv[0]), int(wv[1]))
		var yaw := r.randf() * TAU
		var pitch0 := r.randi_range(0, 7)
		# (ballistic, one bounce, a slide, then still)
		var t1 := (vy + sqrt(vy * vy + 2.0 * g * p0.y)) / g
		var pos: Vector3
		var air := true
		if tau <= t1:
			pos = p0 + vh * tau + Vector3(0, vy * tau - 0.5 * g * tau * tau, 0)
		else:
			var vy2 := (g * t1 - vy) * float(Sh.bounce)
			var t2 := 2.0 * vy2 / g
			var dt := minf(tau - t1, t2)
			var land := p0 + vh * t1
			land.y = 0.0
			pos = land + vh * float(Sh.slide) * dt + Vector3(0, vy2 * dt - 0.5 * g * dt * dt, 0)
			air = tau - t1 < t2
		var steps := int(floorf(minf(tau, t1) * FPS / float(Sh.turn_step_frames)))
		var pitch := (float(pitch0) + float(steps)) * step_r if air else 0.0
		var dir := Vector3(cos(pitch) * cos(yaw), sin(pitch), cos(pitch) * sin(yaw))
		var perp := Vector3(-sin(yaw), 0.0, cos(yaw))
		var nn := int(ceil(float(n) * left))
		var glint := _h(k, int(a / float(Sh.glint_frames)), 64) < float(Sh.glint_p)
		for q in nn:
			var c := pos + dir * (float(q) - float(n - 1) * 0.5) * vm
			c.y = maxf(c.y, vm * 0.5)
			var tip := q == nn - 1
			if tip:
				out.append(_cube(c, vm, core, float(Sh.e_glint) if glint else float(Sh.e_edge), 0.0))
			else:
				out.append(_cube(c, vm, facet_a if (q + k) % 2 == 0 else facet_b, 0.0, 1.0, float(Sh.sheen)))
			if w > 1 and q < nn / 2:
				var c2 := c + perp * vm
				c2.y = maxf(c2.y, vm * 0.5)
				out.append(_cube(c2, vm, facet_b if (q + k) % 2 == 0 else facet_a, 0.0, 1.0, float(Sh.sheen)))
	# the melt water: a cold, low-saturation film under the fallen shards, spreading then drying, ragged, in steps
	if mk > 0.0:
		var fg: Array = _draw_d("ice").film_grey
		var film := pal.color("ice", "matter").lerp(Color(float(fg[0]), float(fg[1]), float(fg[2])), float((dict("wall.water").puddle as Dictionary).film_sat))
		var fm: Array = Mt.film_m
		var cover := sin(PI * floorf(mk * float(Mt.steps) + 1.0) / float(Mt.steps + 1))
		var nx := int(ceil(float(fm[0]) / v))
		var nz := int(ceil(float(fm[1]) / v))
		for i in range(-nx, nx + 1):
			for kz in range(-nz, nz + 1):
				var x := float(i) * v
				var z := float(kz) * v
				var q := (x / float(fm[0])) * (x / float(fm[0])) + (z / float(fm[1])) * (z / float(fm[1]))
				if q > 1.0 - float(Mt.film_rag) * _h(i, kz, 65) or _h(i, kz, 66) > cover:
					continue
				out.append(_cube(Vector3(x, -v * 0.5 + float(Mt.film_top_m), z), v, film, 0.0, 1.0, 1.0))
	return out


## The iris's opening at u (1 open, 0 shut).
static func iris_open(u: float) -> float:
	return pow(clampf(1.0 - u, 0.0, 1.0), float(dict("wall.telekinesis").iris_power))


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
				body.append(_cube(Vector3(0, cy, 0) + d * vm, vm, core, float(T.pin_e), 0.0))
		return {"body": body, "over": [], "skirt": _pebbles(p, S, pal, T, cy)}
	# The frame (and the faint halo frame outside it): closed, bright beads, gaps and warping as it is damaged.
	var gap := float((T.state_gap as Array)[st])
	var warp := int((T.state_warp_vox as Array)[st])
	var ctol := float(_draw_d("telekinesis").corner_tol_vox)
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
			var corner := absf(absf(pt.x) - ex * shrink) < vm * ctol and absf(absf(pt.y) - ey * shrink) < vm * ctol
			var bead := ring == 0 and (q % int(T.bead_every) == 0 or corner)
			var c := edge if ring == 1 else (core if bead else rim)
			var e := float(T.e_halo) if ring == 1 else (float(T.e_bead) if bead else float(T.e_rim))
			body.append(_cube(Vector3(pt.x, cy + pt.y, off), vm, c, e * _front(cy + pt.y, p, S), 0.0))
	if u <= 0.0:
		# Ripples: closed rectangles flowing out from the heart at a constant speed, fading as they go (C1: energy).
		var nr := int(T.ripples)
		for q in nr:
			var s := fposmod(t * float(T.ripple_mps) + float(q) / float(nr), 1.0)
			if s < float(_draw_d("telekinesis").ripple_from):
				continue
			var ex := hx * s
			var ey := hy * s
			var sp := float(T.ripple_space) * vm
			var nx := int(2.0 * ex / sp)
			var ny := int(2.0 * ey / sp)
			var e := float(T.e_ripple) * (1.0 - s) * (1.0 - s)
			for i in nx + 1:
				for sy: float in [-1.0, 1.0]:
					over.append(_cube(Vector3(-ex + float(i) * sp, cy + sy * ey, 0.0), vm * f_draw("joint_k"), rim, e, 0.0))
			for j in range(1, ny):
				for sx: float in [-1.0, 1.0]:
					over.append(_cube(Vector3(sx * ex, cy - ey + float(j) * sp, 0.0), vm * f_draw("joint_k"), rim, e, 0.0))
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
	var Dt := _draw_d("telekinesis")
	var greys := []
	for c: String in Dt.pebble_greys:
		greys.append(Color(c))
	var span := float(Dt.pebble_span_k)
	var orb: Array = Dt.pebble_orbit_m
	var lv := f_draw("sink_levels")
	for i in int(T.pebbles):
		var bx := -L * span * 0.5 + (float(i) + 0.5) * L * span / float(T.pebbles) + (_h(i, 0, 71) - 0.5) * float(Dt.pebble_x_jitter_m)
		var y0 := lerpf(float(py[0]), float(py[1]), _h(i, 0, 72))
		var ph := TAU * (float(T.pebble_orbit_hz) * t + _h(i, 0, 73))
		var sz := float(VfxData.arr("vfx.voxel_m")[2]) if _h(i, 0, 74) < float(Dt.pebble_big_p) else vm
		var pos := Vector3(bx + cos(ph) * float(orb[0]), y0 + sin(ph * 2.0) * float(orb[1]), (_h(i, 0, 75) - 0.5) * float(Dt.pebble_depth_m) + sin(ph) * float(orb[0]))
		if a >= 0.0:
			var drop := 0.5 * float(Dt.pebble_g) * pow(a / FPS, 2.0)
			pos.y = maxf(sz * 0.5, pos.y - drop)
		pos.y -= floorf(float(S.get("tail", 0.0)) * lv) / lv * sz
		out.append(_cube(pos, sz, greys[i % greys.size()], 0.0, 1.0))
		if a < 0.0:
			out.append(_cube(pos + Vector3(0, -sz * 0.5 - sv, 0), sv, pal.color("telekinesis", "body"), float(T.underglow_e), 0.0))
	return out
