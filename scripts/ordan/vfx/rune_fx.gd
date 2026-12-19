class_name RuneFx
extends RefCounted
## The RUNE form (bible 4.5): a trap carved into the floor at the crosshair; it waits (spell.duration_s.rune) for a foot.
## One per SpellFx of form "rune"; SpellFx hands it every 60-fps frame (frame()) and every rendered frame (update()).
##   Aim       charge        a ground circle (radius = the trigger radius) with the school glyph faint inside, caster only
##   Release   N..N+8        the orb dives from the wand to the point and strikes the floor (a flat pinpoint, the floor's chips)
##   Carve     N+8..N+20     the school's glyph, as it is drawn (data/glyphs.json templates[0]), carved one voxel cell at a
##                           time by a white-hot cutter: the floor darkens round the cut, a glowing line runs in it, chips fly
##   Wait      up to 15 s    the carved glyph at 15% energy, breathing on 8 levels (period 2 s); the school's few motes over
##                           it (40 voxels, 1 draw, no light: bible 6.11); readable within 8 m, faint beyond
##   Trigger   T..T+6        a foot inside the radius: the glyph lights from its centre outward (the 0.1 s warning beat)
##   Burst     T+6           the school's burst UPWARD: fire a pillar of tongues; water a geyser that falls back; earth
##                           spikes of stone; air an open gust that launches; ice a frost bloom that grips the feet;
##                           telekinesis a lens that lifts
##   Aftermath               the carved glyph stays as the school's decal (burned, wet, cracked, swept, frosted, crushed)
##                           for 10 s, beside the school's own impact decal
## The glyph is a projected decal painted on the cell grid (stepped edges; its textures are cached per school, size and
## stage, never made per spawn); the burst is two VoxelShapes: SOLID (matter, and energy at full strength) and GLOW
## (always additive: everything that fades, so a fading cube goes to nothing, never to a dark cube, C1/C4).
## Deterministic: every random pick is a hash of (seed, index, step). Local frame: origin the floor under the rune, Y up,
## -Z the caster's flat aim (the glyph's top points away from him, so he reads it upright).
## Every number: data/vfx_rune.json ("rune.*"), the shared ones from data/vfx.json and data/tuning.json.

const FPS := 60.0
const DATA := "res://data/vfx_rune.json"
const SCHOOLS := ["fire", "water", "earth", "air", "ice", "telekinesis"]
const MAGISTER_CAM := "res://scripts/ordan/magister_cam.gd"
# TODO(blades): the Blades school is not in the toolkit on this base (no school data, palette, glyph or bolt yet), so it
# has no rune. When it lands: its glyph from data/glyphs.json, a "blades" line colour, and a burst of edge-lit blades
# that scythe up out of the cut in a ring (thin S-voxel slats, no light) and fall flat; a draw branch, rune.blades, its
# recipes and a row in the lab.

static var _table: Dictionary = {}
static var _tex := {}              # "school|size|kind" -> [albedo, emission] ImageTexture (painted once)
static var _glyphs := {}           # "school|size" -> cells
static var _templates := {}        # symbol -> template points (unit box, y down)

var fx: SpellFx
var school := "fire"
var P: Dictionary = {}
var C := Vector3.ZERO
var basis := Basis.IDENTITY
var cells: Array = []              # [{i: Vector2i, p: Vector2 (local x, z), t: 0..1 along the stroke, d: 0..1 from the centre}]
var strike_f := 0
var carved_f := 0
var expire_f := 0
var trig_f := -1
var burst_f := -1
var after_f := -1
var expired := false
var life_f := 0                    # the burst's own length (frames)
var preview: VoxelShape = null
var dive: VoxelShape = null
var dive_rb: FxRibbon = null
var head: VoxelShape = null
var solid: VoxelShape = null
var glow: VoxelShape = null
var decal: Decal = null
var lens: FxDistort = null
var light := -1
var light_e := 0.0
var grips: Array = []              # ice: indices into the feet the burst caught
var feet_fn: Callable              # -> Array[Vector3]: the feet that can trip it (P3-2 wires the wizards'; the lab its dummy's)
var stage := ""                    # the decal's texture stage
var handed := false                # the decal belongs to the pool now
var peak := {}                     # phase -> {cubes, voxels, draws, lights, decals, emissive_m2}
var _dive_from := Vector3.ZERO
var _seed := 0
var _key := ""
var _shatter_spawned := false
var _drop_spawned := false


func _init(owner: SpellFx) -> void:
	fx = owner
	school = fx.school
	_seed = VfxSeed.of(fx.id, "rune")
	P = params(fx.size)
	var fr: Dictionary = VfxData.dict("vfx.form.rune.frames")
	strike_f = fx.fire_f + int(fr.dive)
	carved_f = strike_f + int(fr.carve)
	var wait_s := float(fx.get_meta("rune_wait_s", Tuning.f("spell.duration_s.rune")))
	expire_f = carved_f + int(round(wait_s * FPS))
	var flat := Vector3(fx.aim.x, 0.0, fx.aim.z)
	flat = flat.normalized() if flat.length() > 0.001 else Vector3.FORWARD
	basis = SpellFx._basis_fwd(flat)
	C = Vector3(fx.to.x, fx.director.floor_y, fx.to.z)
	cells = glyph(school, fx.size)
	if fx.has_meta("rune_feet"):
		feet_fn = fx.get_meta("rune_feet")
	for ph: String in ["preview", "carve", "wait", "burst", "after"]:
		peak[ph] = {"cubes": 0, "voxels": 0, "draws": 0, "lights": 0, "decals": 0, "emissive_m2": 0.0}


# ------------------------------------------------------------------------------------------------ data

static func _load() -> void:
	if not _table.is_empty():
		return
	var fa := FileAccess.open(DATA, FileAccess.READ)
	if fa == null:
		push_error("RuneFx: %s missing" % DATA)
		return
	var parsed: Variant = JSON.parse_string(fa.get_as_text())
	if parsed is Dictionary:
		_table = parsed


static func has(key: String) -> bool:
	_load()
	return _table.has(key)


## The value of `key` in data/vfx_rune.json. A missing key is an error, never a silent default.
static func value(key: String) -> Variant:
	_load()
	if not _table.has(key):
		push_error("RuneFx: no key '%s' in %s" % [key, DATA])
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


## The rune's sizes for a size class (bible 4.5: the circle is the trigger radius 1.0 m x size, the glyph 0.8 m; the burst
## rises up to 2 m). Medium is the base (spell.size_radius).
static func params(size: int) -> Dictionary:
	var sr: Array = Tuning.arr("spell.size_radius")
	var k := float(sr[clampi(size, 0, 2)]) / float(sr[1])
	var vm: Array = VfxData.arr("vfx.voxel_m")
	var cell := float(vm[int(f("rune.cell"))])
	var g := VfxData.f("vfx.form.rune.glyph_m") * k
	var half := int(ceil(g * 0.5 / cell)) + int(f("rune.margin_cells"))
	var fr: Dictionary = VfxData.dict("vfx.form.rune.frames")
	return {"k": k, "R": Tuning.f("spell.radius_m.rune") * k, "glyph_m": g, "cell": cell, "half": half, "n": 2 * half + 1,
		"decal_m": float(2 * half + 1) * cell, "px": int(f("rune.cell_px")), "H": VfxData.f("vfx.form.rune.burst_h_m"),
		"S": float(vm[0]), "M": float(vm[1]), "L": float(vm[2]), "size": size, "carve": int(fr.carve), "trigger": int(fr.trigger),
		"dive": int(fr.dive), "burst": int(fr.burst)}


## The ice and telekinesis burst timings for this rune: the data's (rune.ice / rune.telekinesis), with what the rune's own
## mechanic set in `p` (RuneTrap.attach_fx: p.mech = {ice_hold_f, tk_rise_f, tk_hold_f, tk_lift_m}) so the crown shatters
## and the lens lets go on the frame the trap releases him, and the lens rises as high as the hand lifts him.
static func _ice_t(p: Dictionary) -> Dictionary:
	var I := dict("rune.ice")
	var m: Dictionary = p.get("mech", {})
	if not m.has("ice_hold_f"):
		return I
	I = I.duplicate()
	I["mech_hold_f"] = int(m.ice_hold_f)
	return I


static func _tk_t(p: Dictionary) -> Dictionary:
	var T := dict("rune.telekinesis")
	var m: Dictionary = p.get("mech", {})
	if not m.has("tk_hold_f"):
		return T
	T = T.duplicate()
	T["rise"] = int(m.tk_rise_f)
	T["hold"] = int(m.tk_hold_f)
	T["lift_m"] = float(m.tk_lift_m)
	return T


## A cheap deterministic hash of three ints in 0..1 (per cube: no strings in the inner loops).
static func _h(a: int, b: int, c: int) -> float:
	var x := (a * 73856093) ^ (b * 19349663) ^ (c * 83492791)
	x = (x ^ (x >> 13)) * 1274126177
	return float((x ^ (x >> 16)) & 0xffff) / 65535.0


static func _cube(p: Vector3, sz: float, c: Color, e: float, bevel := 1.0, sheen := 0.0) -> Array:
	return VoxelShape.cube(p, sz, c, e, bevel, sheen)


static func _ease_out(u: float) -> float:
	u = clampf(u, 0.0, 1.0)
	return 1.0 - (1.0 - u) * (1.0 - u)


## Quarter steps (bible 1.4: matter shrinks out about its centre in quarter steps).
static func _q4(u: float) -> float:
	return floorf(clampf(u, 0.0, 1.0) * 4.0 + 0.999) / 4.0


static func line_color(sc: String, pal: VfxPalette = null) -> Color:
	if pal == null:
		pal = VfxPalette.get_default()
	return pal.color(sc, String(dict("rune.line").get(sc, "body")))


# ------------------------------------------------------------------------------------------------ the glyph

## The school's symbol drawn as the player draws it (data/glyphs.json templates[0], the canonical drawing order), laid on
## the floor and rasterised on the effect-voxel grid: one entry per cell, in the order the stroke reaches it.
static func glyph(sc: String, size: int) -> Array:
	var key := "%s|%d" % [sc, size]
	if _glyphs.has(key):
		return _glyphs[key]
	var p := params(size)
	var pts := template(sc)
	var out := []
	if pts.size() < 2:
		_glyphs[key] = out
		return out
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for q: Vector2 in pts:
		lo = Vector2(minf(lo.x, q.x), minf(lo.y, q.y))
		hi = Vector2(maxf(hi.x, q.x), maxf(hi.y, q.y))
	var ext := maxf(hi.x - lo.x, hi.y - lo.y)
	var s := float(p.glyph_m) / maxf(ext, 0.001)
	var mid := (lo + hi) * 0.5
	var cell := float(p.cell)
	var total := 0.0
	for k in range(1, pts.size()):
		total += (pts[k] as Vector2).distance_to(pts[k - 1]) * s
	var seen := {}
	var acc := 0.0
	for k in range(1, pts.size()):
		var a: Vector2 = (pts[k - 1] - mid) * s
		var b: Vector2 = (pts[k] - mid) * s
		var seg := a.distance_to(b)
		var n := maxi(1, int(ceil(seg / (cell * 0.4))))
		for j in n + 1:
			var q := a.lerp(b, float(j) / float(n))
			var ci := Vector2i(int(round(q.x / cell)), int(round(q.y / cell)))
			if seen.has(ci):
				continue
			seen[ci] = true
			out.append({"i": ci, "p": Vector2(ci) * cell, "t": (acc + seg * float(j) / float(n)) / maxf(total, 0.001), "d": 0.0})
		acc += seg
	var dmax := 0.001
	for c: Dictionary in out:
		dmax = maxf(dmax, (c.p as Vector2).length())
	for c: Dictionary in out:
		c.d = (c.p as Vector2).length() / dmax
	_glyphs[key] = out
	return out


## The canonical drawing of a school's symbol (schools.json -> glyphs.json templates[0]): unit box, y down the page.
static func template(sc: String) -> Array:
	if _templates.is_empty():
		var sym_of := {}
		var fs := FileAccess.open("res://data/schools.json", FileAccess.READ)
		var sj: Variant = JSON.parse_string(fs.get_as_text()) if fs != null else null
		if sj is Dictionary:
			for e: Dictionary in (sj as Dictionary).get("schools", []):
				sym_of[String(e.id)] = String(e.symbol)
		var fg := FileAccess.open("res://data/glyphs.json", FileAccess.READ)
		var gj: Variant = JSON.parse_string(fg.get_as_text()) if fg != null else null
		if gj is Dictionary:
			var syms: Dictionary = (gj as Dictionary).get("symbols", {})
			for sid: String in sym_of:
				var g: Dictionary = syms.get(sym_of[sid], {})
				var tp: Array = g.get("templates", [[]])
				var flat: Array = tp[0] if not tp.is_empty() else []
				var pts := []
				for k in range(0, flat.size() - 1, 2):
					pts.append(Vector2(float(flat[k]), float(flat[k + 1])))
				_templates[sid] = pts
	return _templates.get(sc, [])


# ------------------------------------------------------------------------------------------------ the decal's textures

## [albedo, emission] of the glyph decal at `kind`: "carve:<frame>", "wait", "trig:<frame>", "after", "groove".
static func texture(sc: String, size: int, kind: String) -> Array:
	var key := "%s|%d|%s" % [sc, size, kind]
	if not _tex.has(key):
		var imgs := paint(sc, size, kind)
		_tex[key] = [ImageTexture.create_from_image(imgs[0]), ImageTexture.create_from_image(imgs[1])]
	return _tex[key]


## Paints the decal for `kind` on the cell grid (fill_rect per cell: stepped edges, deterministic). The emission's value
## is relative to the decal's emission energy at that beat (rune.emission): the line at line/fresh while carving, full
## while waiting, the unlit cells at wait/trigger while the trigger's front runs out.
static func paint(sc: String, size: int, kind: String) -> Array:
	var p := params(size)
	var cs := glyph(sc, size)
	var px := int(p.px)
	var N := int(p.n) * px
	var alb := Image.create(N, N, false, Image.FORMAT_RGBA8)
	alb.fill(Color(0, 0, 0, 0))
	var emi := Image.create(N, N, false, Image.FORMAT_RGB8)
	emi.fill(Color(0, 0, 0))
	var pal := VfxPalette.get_default()
	var gr: Dictionary = dict("rune.groove")
	var gc := Color.html(String(gr.color))
	var em: Dictionary = dict("rune.emission")
	var lc := line_color(sc, pal)
	var la: Array = (dict("rune.line_accent") as Dictionary).get(sc, ["core", 0])
	var acc_c := pal.color(sc, String(la[0]))
	var acc_n := int(la[1])
	var core := pal.color(sc, "core")
	var half := int(p.half)
	var parts := kind.split(":")
	var what := parts[0]
	var step := int(parts[1]) if parts.size() > 1 else 0
	var n := cs.size()
	var carve := int(p.carve)
	var hot := f("rune.hot_frames")
	var upto := n
	if what == "carve":
		upto = mini(n, int(ceil(float(step + 1) / float(carve) * float(n))))
	var lit := {}
	for k in upto:
		lit[(cs[k] as Dictionary).i] = k
	var rim := {}
	for ci: Vector2i in lit:
		for dx in range(-1, 2):
			for dz in range(-1, 2):
				var q := ci + Vector2i(dx, dz)
				if not lit.has(q):
					rim[q] = true
	var put := func(img: Image, ci: Vector2i, c: Color, inset := 0) -> void:
		var x := (ci.x + half) * px + inset
		var y := (ci.y + half) * px + inset
		if x < 0 or y < 0 or x + px - 2 * inset > N or y + px - 2 * inset > N:
			return
		img.fill_rect(Rect2i(x, y, px - 2 * inset, px - 2 * inset), c)
	# the groove: the cut cells dark, their neighbours darkened (the floor voxels darken, bible 4.5)
	var groove := gc
	var after_c := Color(0, 0, 0, 0)
	if what == "after":
		match sc:
			"fire":
				after_c = Color.html("#140f0d")
			"water":
				after_c = Color.html("#0a1530")
			"air":
				after_c = Color.html("#9a958a")
			"ice":
				after_c = Color.html("#d6f6ff")
			_:
				after_c = gc
		groove = after_c
	for ci: Vector2i in rim:
		put.call(alb, ci, Color(groove.r, groove.g, groove.b, float(gr.rim_a) * (0.6 if what == "after" and sc == "air" else 1.0)))
	for ci: Vector2i in lit:
		put.call(alb, ci, Color(groove.r, groove.g, groove.b, float(gr.line_a)))
	# the line in the cut
	var line_rel := 1.0
	if what == "carve":
		line_rel = float(em.line) / float(em.fresh)
	elif what == "trig":
		line_rel = 1.0
	for k in upto:
		var c: Dictionary = cs[k]
		var col := acc_c if acc_n > 0 and k % acc_n == 0 else lc
		var v := line_rel
		match what:
			"carve":
				var made := floorf(float(k) / float(n) * float(carve))
				var age := float(step) - made
				if age < hot:
					var hk := 1.0 - maxf(age, 0.0) / hot
					col = col.lerp(core, hk)
					v = lerpf(line_rel, 1.0, hk)
			"trig":
				var front := float(step + 1) / float(p.trigger) * (1.0 + float(dict("rune.trigger").ring_k))
				if float(c.d) <= front:
					col = col.lerp(core, 0.35)
				else:
					v = VfxData.f("vfx.form.rune.wait_energy") * float(em.line) / float(em.trigger)
			"groove":
				v = 0.0
			"after":
				v = 0.0
		if v > 0.0:
			put.call(emi, c.i, Color(col.r * v, col.g * v, col.b * v), maxi(1, px / 8))
	if what == "after":
		_paint_after(sc, cs, lit, alb, emi, put, p, pal)
	return [alb, emi]


## The aftermath (bible 4.5, 2.1 decal left behind): burned, wet, cracked, swept, frosted, crushed.
static func _paint_after(sc: String, cs: Array, lit: Dictionary, alb: Image, emi: Image, put: Callable, p: Dictionary, pal: VfxPalette) -> void:
	var half := int(p.half)
	match sc:
		"fire":
			# soot round the char, and ember specks in the cut that glow 3 s (the decal's glow_s)
			for ci: Vector2i in lit:
				for d: Vector2i in [Vector2i(2, 0), Vector2i(-2, 0), Vector2i(0, 2), Vector2i(0, -2), Vector2i(1, 1), Vector2i(-1, -1)]:
					var q: Vector2i = ci + d
					if not lit.has(q) and _h(q.x, q.y, 3) < 0.45:
						put.call(alb, q, Color(0.05, 0.04, 0.035, 0.45))
				if _h(ci.x, ci.y, 7) < 0.35:
					var c := pal.color("fire", "accent" if _h(ci.x, ci.y, 9) < 0.4 else "body")
					put.call(emi, ci, c, maxi(1, int(p.px) / 4))
		"water":
			# the spill: wet floor darkened round the cut, two cells further, ragged
			for ci: Vector2i in lit:
				for dx in range(-2, 3):
					for dz in range(-2, 3):
						var q := ci + Vector2i(dx, dz)
						if not lit.has(q) and _h(q.x, q.y, 5) < 0.55:
							put.call(alb, q, Color(0.04, 0.07, 0.16, 0.42))
		"earth":
			# stepped radial cracks out of the cut (axis steps, away from the centre), their seams glowing a moment
			var k := 0
			for c: Dictionary in cs:
				k += 1
				if _h(k, 11, 2) > 0.16:
					continue
				var q: Vector2i = c.i
				var out := Vector2(q).normalized() if Vector2(q).length() > 0.1 else Vector2(1, 0)
				for s in 2 + int(_h(k, 12, 2) * 4.0):
					var step := Vector2i(int(signf(out.x)), 0) if (s + k) % 2 == 0 else Vector2i(0, int(signf(out.y)))
					q += step
					if absi(q.x) > half or absi(q.y) > half:
						break
					put.call(alb, q, Color(0.03, 0.025, 0.02, 0.85))
					put.call(emi, q, pal.color("earth", "core") * 0.5, maxi(1, int(p.px) / 3))
			for ci: Vector2i in lit:
				if _h(ci.x, ci.y, 13) < 0.2:
					put.call(alb, ci + Vector2i(1, 1), Color.html("#6d6658"))
		"air":
			# swept clean: the cut pale, the dust heaped at the rim of the box
			for i in range(-half, half + 1):
				for j in range(-half, half + 1):
					var r := maxi(absi(i), absi(j))
					if r >= half - 1 and _h(i, j, 17) < 0.5:
						put.call(alb, Vector2i(i, j), Color(0.24, 0.22, 0.2, 0.5))
		"ice":
			# rime: branching stepped crystals off the cut at +-45 deg, glints in it
			var k := 0
			for c: Dictionary in cs:
				k += 1
				var q: Vector2i = c.i
				if _h(k, 21, 4) < 0.4:
					var dg := Vector2i(1 if _h(k, 22, 4) < 0.5 else -1, 1 if _h(k, 23, 4) < 0.5 else -1)
					for s in 1 + int(_h(k, 24, 4) * 3.0):
						q += dg
						if absi(q.x) > half or absi(q.y) > half:
							break
						put.call(alb, q, Color(0.84, 0.96, 1.0, 0.7))
				if _h(k, 25, 4) < 0.12:
					put.call(emi, c.i, pal.color("ice", "core"), maxi(1, int(p.px) / 4))
		"telekinesis":
			# a round dent: concentric crush rings, dashed; the inner one glows violet a moment
			for rr: float in [0.45, 0.75, 1.0]:
				var rad := rr * float(half - 1)
				var m := int(TAU * rad)
				for s in m:
					if s % 3 == 2:
						continue
					var a := TAU * float(s) / float(maxi(m, 1))
					var q := Vector2i(int(round(cos(a) * rad)), int(round(sin(a) * rad)))
					put.call(alb, q, Color(0.07, 0.05, 0.09, 0.55))
					if rr < 0.5:
						put.call(emi, q, pal.color("telekinesis", "body") * 0.8, maxi(1, int(p.px) / 4))


# ------------------------------------------------------------------------------------------------ the beats (60 fps)

func frame(k: int) -> void:
	if k == 1 and bool(fx.get_meta("rune_preview", true)):
		_make_preview()
	if k == fx.fire_f:
		_fire()
	if k == strike_f:
		_strike()
	if k == carved_f:
		_carved()
	if trig_f < 0 and not expired and k > carved_f:
		if not feet_fn.is_valid() and bool(fx.get_meta("rune_auto", true)) and k >= carved_f + int(round(VfxData.f("vfx.form.rune.wait_s") * FPS)):
			trig_f = k
		elif k >= expire_f:
			_expire()
	if trig_f > 0 and k == trig_f:
		_trigger()
	if trig_f > 0 and k == trig_f + int(P.trigger):
		_burst()
	if burst_f > 0 and k == burst_f + life_f:
		_after()


## A foot came into the radius (P3-2 calls this from the wizards; the lab from its dummy; or update() through feet_fn).
func trip() -> void:
	if trig_f < 0 and not expired and fx.f >= carved_f:
		trig_f = fx.f + 1


## The aim preview (bible 3.2): a ground circle of the trigger radius, dashed and turning in steps (air: 3 open arcs;
## telekinesis: closed), the glyph faint inside; on the caster's own layer only (MagisterCam.caster_layer).
func _make_preview() -> void:
	preview = VoxelShape.new()
	preview.name = "RunePreview"
	fx.add_child(preview)
	preview.set_cubes(preview_cubes(school, P, fx.pal))
	if fx.has_meta("caster_slot"):
		# (loaded only where the game runs: the magister camera needs the game's autoloads, the pure suites have none)
		var mc: Variant = load(MAGISTER_CAM)
		if mc != null:
			var lay: int = mc.caster_layer(int(fx.get_meta("caster_slot")))
			preview.layers = lay
			preview.light.layers = lay
	_measure("preview")


static func preview_cubes(sc: String, p: Dictionary, pal: VfxPalette = null) -> Array:
	if pal == null:
		pal = VfxPalette.get_default()
	var pv := dict("rune.preview")
	var out := []
	var c := line_color(sc, pal)
	var cell := float(p.cell)
	var R := float(p.R)
	var n := int(TAU * R / cell)
	for k in n:
		var u := float(k) / float(n)
		var keep := true
		match sc:
			"air":
				var arcs := int(pv.air_arcs)
				keep = fmod(u * float(arcs), 1.0) < float(pv.air_arc_frac) * float(arcs)
			"telekinesis":
				keep = true
			_:
				keep = fmod(u * float(pv.dashes), 1.0) < float(pv.fill)
		if keep:
			out.append(_cube(Vector3(cos(TAU * u) * R, cell * 0.12, sin(TAU * u) * R), cell, c, float(pv.energy), 0.0))
	for g: Dictionary in glyph(sc, int(p.size)):
		var q: Vector2 = g.p
		out.append(_cube(Vector3(q.x, cell * 0.12, q.y), cell, c, float(pv.glyph_energy), 0.0))
	return out


## N: the orb leaves the wand (the release, no ring) and dives for the floor.
func _fire() -> void:
	fx._release(false)
	fx.phase = "travel"
	if preview != null:
		# (the preview goes with the cast, an energy fade over the pop frames: never a pop, C4)
		fx._part(preview, "fade", VfxData.f("vfx.pop_frames") / FPS, {})
		preview = null
	_dive_from = fx.orb_pos()
	var dv := dict("rune.dive")
	dive = VoxelShape.new()
	dive.name = "RuneDive"
	fx.add_child(dive)
	dive_rb = FxRibbon.make(school, float(dv.trail_m), fx.id)
	fx.add_child(dive_rb)
	if fx._light > 0:
		fx.director.lights.release(fx._light)
		fx._light = -1
	var li: Dictionary = VfxData.school(school, "light")
	light = fx.director.lights.request("travel", fx.pal.color(school, "light"), float(li.energy) * fx.light_k, float(li.range), _dive_from,
		{"flicker_hz": float(li.flicker_hz), "flicker_amp": float(li.flicker_amp)})


## N+8: the orb strikes the floor: a flat pinpoint, the floor's chips and dust, a short light, the carve begins.
func _strike() -> void:
	fx._beat("strike")
	fx.phase = "impact"
	fx.director.governor.set_kind(fx.id, "impact")
	if dive != null:
		SpellFx._free(dive)
		dive = null
	if dive_rb != null:
		fx._part(dive_rb, "fade", 0.2, {})
		dive_rb = null
	var st := dict("rune.strike")
	var pin := VoxelShape.new()
	var cubes := []
	var core := fx.pal.color(school, "core")
	var fl := VfxData.dict("vfx.flash.release")
	for q: Vector3 in VoxelShape.shell_cells(Vector3(float(st.flash_m), float(P.S), float(st.flash_m)), float(P.S)):
		cubes.append(_cube(q, float(P.S), core, float(fl.energy), 0.0))
	pin.set_cubes(cubes)
	pin.position = C + Vector3.UP * float(P.S)
	fx.add_child(pin)
	fx._part(pin, "flash", float(st.flash_frames) / FPS, {})
	_emit("rune.recipe.strike", "rune_strike", Vector3(0, 0.02, 0), 1.0, "")
	var sub := 0
	for sp: Dictionary in FxRecipes.specs("surface.floor", fx.mult * float(st.chips_k), fx.pal, school):
		var e := fx._spawn_spec(sp, "rune_chips", C + Vector3.UP * 0.02, Vector3.UP, "", sub)
		if e != null:
			e.set_meta("rune_phase", "carve")
		sub += 1
	fx._cue("rune_carve", C)
	var li: Dictionary = VfxData.school(school, "light")
	fx.director.lights.request("impact", fx.pal.color(school, "light"), float(li.energy) * fx.light_k * float(st.light_k), float(li.range), C + Vector3.UP * 0.3)
	if light > 0:
		fx.director.lights.set_energy(light, float(li.energy) * fx.light_k * float(dict("rune.head").light_k))
	fx.director.feel.impact_near(int(st.trauma_class), fx.director.eye_pos().distance_to(C))
	decal = Decal.new()
	decal.name = "RuneGlyph"
	decal.size = Vector3(float(P.decal_m), f("rune.decal_depth_m") * 2.0, float(P.decal_m))
	decal.albedo_mix = 1.0
	decal.upper_fade = 0.2
	decal.lower_fade = 0.2
	decal.normal_fade = 0.5
	decal.cull_mask = 1
	decal.transform = Transform3D(basis, C)
	fx.director.decals.add_child(decal)
	_set_stage("carve:0", float(dict("rune.emission").fresh))
	head = VoxelShape.new()
	head.name = "RuneCutter"
	fx.add_child(head)
	_emit("rune.recipe.carve", "rune_carve", Vector3.ZERO, fx.mult, "rune_head", true)


## N+20: the glyph is carved; it waits. Its motes begin (the waiting budget: 40 voxels, 1 draw, no light).
func _carved() -> void:
	fx._beat("carved")
	fx.phase = "tail"
	fx.director.governor.set_kind(fx.id, "tail")
	if head != null:
		fx._part(head, "fade", VfxData.f("vfx.pop_frames") / FPS, {})
		head = null
	fx._stop_follow("rune_head")
	if light > 0:
		fx.director.lights.release(light)
		light = -1
	_emit("rune.recipe.%s.wait" % school, "rune_wait", Vector3(0, 0.01, 0), 1.0, "rune_wait", true)
	_set_stage("wait", float(dict("rune.emission").line))


## Nobody stepped on it: its line fades out (an energy fade over 1 s) and the empty groove is left to the decal pool.
func _expire() -> void:
	expired = true
	fx._beat("expire")
	fx._stop_follow("rune_wait")
	after_f = fx.f
	fx.end_f = fx.f + int(dict("rune.expire").fade_frames)


## T: the warning beat: the glyph lights from its centre outward; the motes are drawn in; the light rises under it.
func _trigger() -> void:
	fx._beat("trigger")
	fx.phase = "impact"
	fx.director.governor.set_kind(fx.id, "impact")
	fx._stop_follow("rune_wait")
	_emit("rune.recipe.trigger", "rune_trigger", Vector3(0, 0.03, 0), 1.0, "")
	fx._cue("rune_trigger", C)
	var li: Dictionary = VfxData.school(school, "light")
	light_e = float(li.energy) * fx.light_k * float(dict("rune.burst_light").k)
	light = fx.director.lights.request("travel", fx.pal.color(school, "light"), light_e * float(dict("rune.trigger").light_k), float(li.range),
		C + Vector3.UP * 0.4, {"flicker_hz": float(li.flicker_hz), "flicker_amp": float(li.flicker_amp)})


## T+6: the school's burst, upward (bible 4.5). The blow goes through the game's own path (on_impact: an area HitEvent).
func _burst() -> void:
	burst_f = fx.f
	life_f = burst_life(school, P, grips_possible())
	fx._beat("burst")
	fx._beat("impact")
	solid = VoxelShape.new()
	solid.name = "RuneBurst"
	solid.transform = Transform3D(basis, C)
	fx.add_child(solid)
	glow = VoxelShape.new()
	glow.name = "RuneGlow"
	glow.transform = Transform3D(basis, C)
	fx.add_child(glow)
	glow.set_fade(0.998, 1.0)
	_emit("rune.recipe.%s.burst" % school, "rune_burst", Vector3.ZERO, fx.mult, "")
	fx._cue("impact", C)
	fx._cue("impact_floor", C)
	if school == "air":
		var A := dict("rune.air")
		var dz := FxDistort.make(String(VfxData.school("air", "distort")), float(P.R) * float(A.distort_k), float(A.distort_s),
			Color(0.88, 0.97, 0.93, float(VfxData.dict("vfx.air.spiral").distort_tint_a)), fx.director.low_graphics)
		dz.position = C + Vector3.UP * 0.35
		dz.grow = VfxData.f("vfx.distort.ring_speed_mps") * 0.25
		fx.add_child(dz)
		fx._part(dz, "distort", float(A.distort_s), {})
	elif school == "telekinesis":
		lens = FxDistort.make("lens", 0.1, 0.0, fx._lens_rim(school), fx.director.low_graphics)
		fx.add_child(lens)
	if school == "ice" and feet_fn.is_valid():
		var feet: Array = feet_fn.call()
		for i in feet.size():
			var q: Vector3 = feet[i]
			if Vector2(q.x - C.x, q.z - C.z).length() <= float(P.R):
				grips.append(i)
		life_f = burst_life(school, P, not grips.is_empty())
	# the decal: the glyph becomes what the school left in it; the pool keeps it its 10 s and fades it (bible 4.5)
	_set_stage("after", 1.0)
	_hand_decal(f("rune.aftermath_s"), float((dict("rune.aftermath_glow_s") as Dictionary).get(school, 0.0)))
	var dk: Dictionary = VfxData.dict("vfx.decal.kinds")
	var kind := String(VfxData.school(school, "decal"))
	fx.director.decals.place(kind, C, Vector3.UP, float(P.R) * 2.0 / float((dk.get(kind, {"size_m": 1.0}) as Dictionary).size_m), fx.id)
	var hit := dict("rune.hit")
	var J := float(hit.J) * float(hit.get(school, 1.0)) * float(P.k)
	var flags := {"charge": fx.charge, "great": fx.size == 2 and fx.charge >= VfxData.f("vfx.charge.hitstop_class_at")}
	fx.director.feel.hit(J, flags)
	fx.director.feel.impact_near(FeelService.klass_of(J, flags), fx.director.eye_pos().distance_to(C))
	if fx.on_impact.is_valid():
		fx.on_impact.call(fx, C - Vector3.UP * float(hit.below_m), Vector3.UP, J)


func grips_possible() -> bool:
	return school == "ice" and not grips.is_empty()


## The burst has played out: what is left is the decal (the pool's now) and the emitters' tails.
func _after() -> void:
	after_f = fx.f
	fx._beat("after")
	fx.phase = "tail"
	if light > 0:
		fx.director.lights.release(light)
		light = -1
	for s: Variant in [solid, glow]:
		if s != null and is_instance_valid(s):
			SpellFx._free(s)
	solid = null
	glow = null
	if lens != null:
		SpellFx._free(lens)
		lens = null
	fx.end_f = fx.f + int(P.burst)


func dispose() -> void:
	if light > 0 and is_instance_valid(fx.director):
		fx.director.lights.release(light)
		light = -1
	if decal != null and not handed and is_instance_valid(decal):
		SpellFx._free(decal)
		decal = null


func _hand_decal(life_s: float, glow_s: float) -> void:
	if decal == null or handed:
		return
	handed = true
	fx.director.decals.live.append({"node": decal, "kind": "rune_" + school, "t": 0.0, "life": life_s, "glow_s": glow_s, "evict": -1.0})
	decal.emission_energy = 2.0 if glow_s > 0.0 else 0.0


func _set_stage(kind: String, energy: float) -> void:
	if decal == null:
		return
	if kind != stage:
		stage = kind
		var tx := texture(school, fx.size, kind)
		decal.texture_albedo = tx[0]
		decal.texture_emission = tx[1]
	decal.emission_energy = energy


## How long a school's burst plays (frames) before only the decal and the tails are left.
static func burst_life(sc: String, p: Dictionary, gripped := false) -> int:
	match sc:
		"fire":
			var F := dict("rune.fire")
			return (int((F.body as Dictionary).rise) if bool(p.get("on_body", false)) else int(F.rise)) + int(F.hold) + int(F.sink)
		"water":
			var W := dict("rune.water")
			return int(W.rise) + int(W.hold) + int(ceil(_fall_s(p) * FPS)) + int(ceil(0.45 * FPS))
		"earth":
			var E := dict("rune.earth")
			var rows: Array = E.rows
			return int(rows[1]) + int(E.spikes) + int(E.hold) + int(rows[1]) * int(E.sink_every)
		"air":
			var A := dict("rune.air")
			return int(A.rise) + int(A.hold) + int(A.out)
		"ice":
			var I := _ice_t(p)
			var hold := int(I.centre_rows[1]) * int(I.grow_every) + int(I.hold)
			if gripped and I.has("mech_hold_f"):
				hold = int(I.mech_hold_f)   # (the trap's root: the crown shatters on the frame it frees him)
			elif gripped:
				hold = maxi(hold, int(round(Tuning.f("matter.chill_s") * FPS)))
			return hold + int(I.shatter)
		"telekinesis":
			var T := _tk_t(p)
			return int(T.open) + int(T.rise) + int(T.hold) + int(T.drop) + int(T.ripple_life)
	return int(p.burst)


static func _fall_s(p: Dictionary) -> float:
	return sqrt(2.0 * float(p.H) / absf(float((VfxData.school("water", "motion") as Dictionary).gravity)))


# ------------------------------------------------------------------------------------------------ every rendered frame

func update(eye: Vector3, dt: float) -> void:
	var ff := fx.t * FPS
	var step := int(floorf(fx.t * f("rune.fps_step")))
	if preview != null:
		var pv := dict("rune.preview")
		var lv := float(pv.levels)
		var w := 0.5 + 0.5 * sin(TAU * float(pv.pulse_hz) * fx.t)
		var turn := TAU * float(pv.turn_hz) * float(step) / f("rune.fps_step")
		preview.transform = Transform3D(basis * Basis(Vector3.UP, turn), C)
		preview.set_fade(1.0, (0.75 + 0.5 * floorf(w * (lv - 1.0) + 0.5) / (lv - 1.0)) * fx.dim)
	if dive != null:
		var dv := dict("rune.dive")
		var u := clampf((ff - float(fx.fire_f)) / float(P.dive), 0.0, 1.0)
		var to := C + Vector3.UP * float(P.M)
		var p := _dive_from.lerp(to, u * u) + Vector3.UP * float(dv.arc_up_m) * sin(PI * u) * (1.0 - u)
		dive.set_cubes(VoxelShape.body(school, fx.orb_m * float(dv.size_k), "orb", VfxSeed.rng(fx.id, "rune_dive", step), fx.pal))
		dive.transform = Transform3D(Basis.IDENTITY, p)
		dive.set_fade(1.0, fx.dim)
		dive_rb.push(p, fx.t)
		dive_rb.rebuild(eye)
		dive_rb.set_fade(fx.dim)
		if light > 0:
			fx.director.lights.move(light, p)
	if head != null:
		_update_carve(ff, step)
	if decal != null and not handed:
		_update_glyph(ff, eye)
	if trig_f < 0 and not expired and fx.f >= carved_f and feet_fn.is_valid():
		for q: Vector3 in feet_fn.call():
			if Vector2(q.x - C.x, q.z - C.z).length() <= float(P.R):
				trip()
				break
	if trig_f > 0 and burst_f < 0 and light > 0:
		var u := clampf((ff - float(trig_f)) / float(P.trigger), 0.0, 1.0)
		fx.director.lights.set_energy(light, light_e * float(dict("rune.trigger").light_k) * u)
	if burst_f > 0 and solid != null:
		_update_burst(ff, step, dt)
	if fx.f >= carved_f and trig_f < 0 and not expired:
		_measure("wait")
	elif fx.f >= strike_f and fx.f < carved_f:
		_measure("carve")
	elif burst_f > 0 and after_f < 0:
		_measure("burst")
	elif after_f > 0:
		_measure("after")


## The cutter runs along the stroke in whole cells (one voxel at a time), its chips and its light with it.
func _update_carve(ff: float, step: int) -> void:
	var u := clampf((ff - float(strike_f)) / float(P.carve), 0.0, 1.0)
	var n := cells.size()
	var k := clampi(int(floorf(u * float(n))), 0, maxi(n - 1, 0))
	var q: Vector2 = (cells[k] as Dictionary).p if n > 0 else Vector2.ZERO
	var hd := dict("rune.head")
	var at := C + basis * Vector3(q.x, float(hd.lift_m), q.y)
	var cubes := []
	var core := fx.pal.color(school, "core")
	var S := float(P.S)
	cubes.append(_cube(Vector3.ZERO, float(hd.core_m), core, float(hd.energy), 0.0))
	var rot := PI * 0.25 * float(step % 2)
	for d: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK, Vector3.UP]:
		var dd := Basis(Vector3.UP, rot) * d
		for s in int(hd.star_arm):
			cubes.append(_cube(dd * S * float(s + 1) * 1.2, S * (1.0 - 0.3 * float(s)), core.lerp(line_color(school, fx.pal), 0.4 * float(s)), float(hd.energy) * (0.7 - 0.25 * float(s)), 0.0))
	head.set_cubes(cubes)
	head.transform = Transform3D(Basis.IDENTITY, at)
	head.set_fade(1.0, fx.dim)
	fx._follow("rune_head", at)
	if light > 0:
		fx.director.lights.move(light, at + Vector3.UP * 0.2)
	var s_k := clampi(int(floorf(ff - float(strike_f))), 0, int(P.carve) - 1)
	_set_stage("carve:%d" % s_k, float(dict("rune.emission").fresh) * float((dict("rune.emission") as Dictionary).get(school, 1.0)) * fx.dim)


## The waiting glyph breathes (8 levels, 2 s) at 15% energy, full within 8 m of the eye and faint beyond; the trigger's
## front runs out from the centre; an expired rune's line fades over 1 s.
func _update_glyph(ff: float, eye: Vector3) -> void:
	var em: Dictionary = dict("rune.emission")
	var sk := float(em.get(school, 1.0))
	if trig_f > 0:
		var s := clampi(int(floorf(ff - float(trig_f))), 0, int(P.trigger) - 1)
		_set_stage("trig:%d" % s, float(em.trigger) * sk * fx.dim)
		return
	if ff < float(carved_f):
		return
	var wt := dict("rune.wait")
	var lv := float(wt.levels)
	var w := 0.5 + 0.5 * sin(TAU * (ff - float(carved_f)) / FPS / VfxData.f("vfx.form.rune.breathe_s"))
	var b := lerpf(float(wt.low), float(wt.high), floorf(w * (lv - 1.0) + 0.5) / (lv - 1.0))
	var dist := eye.distance_to(C)
	var near := clampf((dist - float(wt.near_m)) / maxf(float(wt.far_m) - float(wt.near_m), 0.01), 0.0, 1.0)
	var e := float(em.line) * sk * VfxData.f("vfx.form.rune.wait_energy") * b * lerpf(1.0, float(wt.far_k), near)
	if expired:
		var u := clampf((ff - float(after_f)) / float(dict("rune.expire").fade_frames), 0.0, 1.0)
		e *= (1.0 - u) * (1.0 - u)
		if u >= 1.0:
			_set_stage("groove", 0.0)
			_hand_decal(float(dict("rune.expire").groove_s), 0.0)
			return
	_set_stage("wait", e * fx.dim)


func _update_burst(ff: float, step: int, dt: float) -> void:
	var a := ff - float(burst_f)
	var feet := []
	if not grips.is_empty() and feet_fn.is_valid():
		var all: Array = feet_fn.call()
		var inv := basis.inverse()
		for i: int in grips:
			if i < all.size():
				feet.append(inv * ((all[i] as Vector3) - C))
	var S := {"a": a, "step": step, "seed": _seed, "feet": feet, "gripped": not grips.is_empty()}
	var key := "%d|%d|%d" % [int(floorf(a)), step, feet.size()]
	if not feet.is_empty() or school == "telekinesis" or school == "air":
		key += "|%.3f" % a
	if key != _key:
		_key = key
		var d := draw(school, P, S, fx.pal)
		solid.set_cubes(d.solid)
		glow.set_cubes(d.glow)
		_peak_area(d)
	var e := 1.0
	if school == "fire":
		var F := dict("rune.fire")
		var w := 0.5 + 0.5 * sin(TAU * float(F.flicker_hz) * float(step) / f("rune.fps_step"))
		e = 1.0 + float(F.flicker_amp) * (floorf(w * 7.0 + 0.5) / 7.0 - 0.5)
	solid.set_fade(1.0, e * fx.dim)
	glow.set_fade(0.998, fx.dim)
	# the light: up over `attack` frames, then decays (fire's burns longer); air has none
	if light > 0:
		var bl := dict("rune.burst_light")
		var tau := float(bl.fire_tau_s) if school == "fire" else float(bl.tau_s)
		var c := clampf(a / float(bl.attack), 0.0, 1.0) if a < float(bl.attack) else exp(-(a - float(bl.attack)) / FPS / tau)
		fx.director.lights.set_energy(light, light_e * c)
		fx.director.lights.move(light, C + Vector3.UP * (lift_y(a) + 0.5))
	if lens != null:
		var T := _tk_t(P)
		var y := lift_y(a)
		var r := float(P.R) * float(T.rim_k) * lerpf(float(T.r0_k), 1.0, _ease_out(a / float(T.open)))
		var drop0 := float(T.open) + float(T.rise) + float(T.hold)
		var gone := clampf((a - drop0) / float(T.drop), 0.0, 1.0)
		lens.radius = maxf(r * float(T.lens_k) * (1.0 - gone), 0.01)
		lens.position = C + Vector3.UP * (y + 0.05)
		lens.visible = gone < 1.0
		lens.step(dt)
		if gone > 0.0 and not _drop_spawned:
			_drop_spawned = true
			_emit("rune.recipe.telekinesis.drop", "rune_drop", Vector3(0, 0.02, 0), fx.mult, "")
	if school == "ice" and not _shatter_spawned and a >= float(life_f - int(_ice_t(P).shatter)):
		_shatter_spawned = true
		_emit("rune.recipe.ice.shatter", "rune_shatter", Vector3.ZERO, fx.mult, "")


## Telekinesis: how high the lens (and what it holds) is at burst frame `a` (0 for the other schools).
func lift_y(a: float) -> float:
	if school != "telekinesis":
		return 0.0
	return lens_y(a, P)


static func lens_y(a: float, p: Dictionary = {}) -> float:
	var T := _tk_t(p)
	var lift := float(T.lift_m)
	var r0 := float(T.open)
	var r1 := r0 + float(T.rise)
	var d0 := r1 + float(T.hold)
	if a < r0:
		return 0.0
	if a < r1:
		var u := (a - r0) / float(T.rise)
		return lift * u * u * (3.0 - 2.0 * u)
	if a < d0:
		return lift
	var v := clampf((a - d0) / float(T.drop), 0.0, 1.0)
	return lift * (1.0 - v * v)


## The lab and P3-2 read this: is the lens holding what stands on it (telekinesis), and since when.
func holding() -> bool:
	if school != "telekinesis" or burst_f < 0 or after_f > 0:
		return false
	var T := _tk_t(P)
	var a := fx.t * FPS - float(burst_f)
	return a >= float(T.open) and a < float(T.open) + float(T.rise) + float(T.hold)


# ------------------------------------------------------------------------------------------------ the cost (bible 6.11)

func _peak_area(d: Dictionary) -> void:
	var em := 0.0
	for c: Array in d.solid:
		if float(c[3]) > 0.0 and float(c[4]) <= 0.0:
			em += float(c[1]) * float(c[1])
	for c: Array in d.glow:
		em += float(c[1]) * float(c[1])
	peak.burst.emissive_m2 = maxf(float(peak.burst.emissive_m2), em)


## Per phase, the most of: cubes drawn, voxels alive (cubes + the rune's own emitters), draw calls, lights, decals. The
## cast's release at the wand is the orb's (not counted); the wait is measured once the carve's chips have landed.
func _measure(ph: String) -> void:
	var cubes := 0
	var draws := 0
	var em := 0.0
	var shapes := {"preview": [preview], "carve": [head], "wait": [], "burst": [solid, glow], "after": [solid, glow]}
	for s: Variant in shapes[ph]:
		if s != null and is_instance_valid(s):
			var vs := s as VoxelShape
			cubes += vs.count
			draws += int(vs.matter_count > 0) + int(vs.light_count > 0)
	var voxels := cubes
	for p: Dictionary in fx.parts:
		# (each beat is charged with what it made: the carve's chips still landing in the first second of the wait are the
		# carve's, the waiting motes still fading in the burst are the wait's; the cast's release at the wand is the orb's)
		if not is_instance_valid(p.node) or String((p.node as Node).get_meta("rune_phase", "")) != ph:
			continue
		if p.node is VoxelEmitter:
			voxels += (p.node as VoxelEmitter).voxels
			draws += 1
		elif p.node is FxDistort:
			draws += 1
	if lens != null:
		draws += 1
	if ph == "carve":
		em = float(cells.size()) * float(P.cell) * float(P.cell)
	if ph == "wait":
		# (the waiting glyph is the decal: its emissive area is the line's cells, at the wait's 15% energy)
		em = float(cells.size()) * float(P.cell) * float(P.cell) * VfxData.f("vfx.form.rune.wait_energy")
	var lights := 1 if light > 0 and fx.director.lights.alive(light) else 0
	var decals := 1 if decal != null and not handed else 0
	if ph == "after":
		# (the aftermath is two pooled decals: the glyph handed over and the school's scorch under it; bible 4.5, 6.10)
		decals = int(decal != null) + int(after_f > 0)
	var pk: Dictionary = peak[ph]
	pk.cubes = maxi(int(pk.cubes), cubes)
	pk.voxels = maxi(int(pk.voxels), voxels)
	pk.draws = maxi(int(pk.draws), draws)
	pk.lights = maxi(int(pk.lights), lights)
	pk.decals = maxi(int(pk.decals), decals)
	if ph != "burst":
		pk.emissive_m2 = maxf(float(pk.emissive_m2), em)


## The share of the 900p screen (percent) an emissive area covers at the foe's 12 m (bible 6.9, 6.11).
static func overdraw_pct(emissive_m2: float) -> float:
	var lab := dict("rune.lab")
	var px := float(lab.px_per_m)
	var sp: Array = lab.screen_px
	return 100.0 * emissive_m2 * px * px / (float(sp[0]) * float(sp[1]))


func _emit(key: String, beat: String, at_local: Vector3, m: float, follow: String, stream := false) -> void:
	if not has(key):
		return
	var sub := 0
	var ph := {"rune_carve": "carve", "rune_wait": "wait", "rune_strike": "carve", "rune_trigger": "burst", "rune_burst": "burst",
		"rune_shatter": "burst", "rune_drop": "burst"}.get(beat, "burst")
	for raw: Dictionary in arr(key):
		var sp := FxRecipes.to_spec(raw, m, fx.pal, school, fx.desat)
		if stream and not bool(sp.get("one_shot", true)) and not sp.has("emit_s"):
			sp["emit_s"] = 1000.0   # (until the beat that rides it stops it)
		var e := fx._spawn_spec(sp, beat, C + basis * at_local, Vector3.UP, follow, sub)
		if e != null:
			e.set_meta("rune_own", true)
			e.set_meta("rune_phase", ph)
		sub += 1


# ------------------------------------------------------------------------------------------------ drawing (static)

## The burst's cubes at burst frame S.a (local frame), as two layers: solid (matter, and energy at full strength) and glow
## (always additive: what fades). S: a, step (15 Hz), seed, feet (local positions of the gripped feet), gripped.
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
	return {"solid": [], "glow": []}


## Fire: a pillar of tongues. Outer and inner tongues of L cubes (M at the tips), bright bottom, orange body, red tips,
## a white core only at the base; up in 5 frames, re-rolled at 15 Hz, then sinking into the floor row by row; smoke above.
static func _fire_d(p: Dictionary, S: Dictionary, pal: VfxPalette) -> Dictionary:
	var F := dict("rune.fire")
	var solid := []
	var a := float(S.a)
	var step := int(S.step)
	var sd := int(S.seed)
	var R := float(p.R)
	var H := float(p.H)
	var L := float(p.L)
	var M := float(p.M)
	# On a body (RuneTrap: the burst rises under his feet) the pillar is one sheath round his robe that climbs it: the
	# tongues close up on the hem's radius, more of them, and they climb over `body.rise` (bible 4.5, fire: "climbs the robe").
	var on_body := bool(p.get("on_body", false))
	var B: Dictionary = F.body
	var rise := float(B.rise) if on_body else float(F.rise)
	var up := _ease_out(a / rise)
	var sink := clampf((a - rise - float(F.hold)) / float(F.sink), 0.0, 1.0)
	var n := int(B.tongues) if on_body else int(F.tongues)
	var ni := int(F.inner)
	var e: Array = F.e
	var cols := [pal.color("fire", "accent"), pal.color("fire", "body"), pal.color("fire", "edge")]
	for i in n:
		var inner := i < ni
		var cnt := ni if inner else n - ni
		var idx := i if inner else i - ni
		var ang := TAU * (float(idx) + 0.5 * _h(i, 1, sd)) / float(cnt) + (0.4 if inner else 0.0)
		var rk: Array = F.ring_k
		var rad := R * (float(rk[0]) * (0.5 + 0.5 * _h(i, 2, sd)) if inner else float(rk[1]) * (0.8 + 0.2 * _h(i, 3, sd)))
		if on_body:
			ang = TAU * (float(idx) + float(B.jitter) * _h(i, 1, sd)) / float(cnt) + (0.4 if inner else 0.0)
			rad = float(B.hem_r_m) * (float(B.inner_k) if inner else 1.0)
		var hk: Array = F.inner_h_k if inner else F.h_k
		var hgt := H * lerpf(float(hk[0]), float(hk[1]), _h(i, step, sd + 5)) * up
		var rows := int(hgt / L)
		var now := int(floorf(float(rows) * (1.0 - sink)))
		var base := Vector3(cos(ang) * rad, 0.0, sin(ang) * rad)
		var side := Vector3(-sin(ang), 0.0, cos(ang))
		for j in now:
			var hf := float(j) / maxf(float(rows), 1.0)
			var sz := L if hf < float(F.tip_k) else M
			var y := (float(j) + 0.5) * L
			var lean := 1.0 - (float(B.lean_in) if on_body else float(F.lean_in)) * hf
			var wob := sin(float(step) * 1.7 + float(i) * 2.3) * float(F.wobble) * L * hf
			var cpos := Vector3(base.x * lean, y, base.z * lean) + side * wob
			var band := 0 if hf < 0.22 else (1 if hf < 0.62 else 2)
			var w := 2 if j < int(F.base_rows) else 1
			for bx in w:
				for bz in w:
					var off := Vector3((float(bx) - float(w - 1) * 0.5) * sz, 0.0, (float(bz) - float(w - 1) * 0.5) * sz)
					solid.append(_cube((cpos + off).snapped(Vector3.ONE * M * 0.5), sz, cols[band], float(e[band]), 0.0))
	# the white core, at the base only (bible 2.2: only the core goes white)
	var crow := int(floorf(H * float(F.core_h_k) * up * (1.0 - sink) / M))
	var cw := int(F.core_w)
	for j in crow:
		for bx in cw:
			for bz in cw:
				solid.append(_cube(Vector3((float(bx) - 0.5) * M, (float(j) + 0.5) * M, (float(bz) - 0.5) * M), M, pal.color("fire", "core"), float(F.core_e), 0.0))
	# the smoke cap: shaded, dark, rising and growing (it shrinks out in quarter steps as the pillar dies)
	if a > float(F.rise):
		var age := (a - float(F.rise)) / FPS
		var gone := _q4(1.0 - sink)
		for k in int(F.smoke):
			var sp := Vector3((_h(k, 31, sd) - 0.5) * R * 0.7, H * up * (0.8 + 0.2 * _h(k, 32, sd)) + age * float(F.smoke_rise_mps), (_h(k, 33, sd) - 0.5) * R * 0.7)
			var sz := L * (1.0 + 0.6 * _h(k, 34, sd)) * gone
			if sz > 0.001:
				solid.append(_cube(sp.snapped(Vector3.ONE * M * 0.5), sz, pal.color("fire", "matter"), 0.0, 1.0))
	return {"solid": solid, "glow": []}


## Water: a geyser that falls back. A dark shaded column with rising bands and a white crest; its top breaks into a ragged
## crown of sheets that come down; the column falls back under gravity and lands in broken splash arcs.
static func _water_d(p: Dictionary, S: Dictionary, pal: VfxPalette) -> Dictionary:
	var W := dict("rune.water")
	var solid := []
	var glow := []
	var a := float(S.a)
	var step := int(S.step)
	var sd := int(S.seed)
	var R := float(p.R)
	var H := float(p.H)
	var L := float(p.L)
	var M := float(p.M)
	var g := absf(float((VfxData.school("water", "motion") as Dictionary).gravity))
	var rise := float(W.rise)
	var hold := float(W.hold)
	var top := 0.0
	var fall_t := maxf(0.0, (a - rise - hold) / FPS)
	if a < rise:
		top = H * _ease_out(a / rise)
	elif a < rise + hold:
		top = H
	else:
		top = maxf(0.0, H - 0.5 * g * fall_t * fall_t)
	var rc := R * float(W.col_r_k)
	var rows := int(top / L)
	var eb: Array = W.e_body
	var flare: Array = W.flare_k
	for j in rows:
		var wob := 1.0 + float(W.wobble) * sin(TAU * float(W.wobble_hz) * a / FPS + float(j) * 0.7)
		# (narrow where it leaves the floor, flaring as it climbs: a jet, not a pole)
		var r := rc * wob * lerpf(float(flare[0]), float(flare[1]), float(j) / maxf(float(rows), 1.0))
		var cnt := maxi(6, int(TAU * r / L))
		var crest := j >= rows - int(W.crest_rows)
		for k in cnt:
			var ang := TAU * (float(k) + 0.5 * float(j % 2)) / float(cnt)
			# (a ragged skin: every block sits in or out a little, so the column never draws a clean cylinder)
			var rr := r * (1.0 + float(W.rag) * (_h(k, j, sd + 7) - 0.5))
			var q := Vector3(cos(ang) * rr, (float(j) + 0.5) * L, sin(ang) * rr).snapped(Vector3.ONE * M * 0.5)
			# (white water: streaks of foam riding up the jet, band_speed rows a step; never whole rings)
			var foam := _h(k, j - step * int(W.band_speed), sd + 9) < float(W.foam)
			if crest:
				solid.append(_cube(q, L, pal.color("water", "core"), float(W.e_crest), 0.0))
			elif foam:
				solid.append(_cube(q, L, pal.color("water", "accent"), float(W.e_band), 0.0))
			elif _h(k, j, sd + 11) < float(W.skin_gap):
				continue   # (a broken jet: the man inside shows through, never a solid blue box)
			else:
				solid.append(_cube(q, L, pal.color("water", "body") if j > rows / 2 else pal.color("water", "edge"), float(eb[0]) if j > rows / 2 else float(eb[1]), 1.0, 0.5))
	# the crown: ragged rings of sheet thrown off the top as it peaks, falling (g) and gone as they land
	for c in int(W.crown_rings):
		var a0 := rise - 1.0 + float(c) * 3.0
		var tc := (a - a0) / FPS
		if tc < 0.0:
			continue
		var n := int(W.crown_n)
		for k in n:
			if _h(k, c, sd + 41) < float(W.crown_gap):
				continue
			var ang := TAU * (float(k) + _h(k, c, sd + 42)) / float(n)
			var dir := Vector3(cos(ang), 0.0, sin(ang))
			var vo := float(W.crown_out_mps) * (0.7 + 0.6 * _h(k, c, sd + 43))
			var vu := float(W.crown_up_mps) * (0.4 + 0.8 * _h(k, c, sd + 44))
			var q := dir * (rc + vo * tc) + Vector3.UP * (H + vu * tc - 0.5 * g * tc * tc)
			if q.y <= M * 0.5:
				continue
			var lead := _h(k, c, sd + 45) < 0.45
			solid.append(_cube(q.snapped(Vector3.ONE * M * 0.5), M, pal.color("water", "core") if lead else pal.color("water", "body"), float(W.e_crest) if lead else float(eb[0]), 0.0 if lead else 1.0, 0.5))
	# the splash where the column lands: broken arcs along the floor, never a clean white rim
	var land := rise + hold + sqrt(2.0 * H / g) * FPS
	var ts := (a - land) / FPS
	if ts >= 0.0 and ts < 0.45:
		var r := rc + float(W.splash_mps) * ts
		var arcs := int(W.splash_arcs)
		var cnt := int(TAU * r / M)
		var fade := 1.0 - ts / 0.45
		for k in cnt:
			var u := float(k) / float(cnt)
			var arc := int(floorf(u * float(arcs)))
			var within := fmod(u * float(arcs), 1.0)
			if within > float(W.splash_arc_frac) * float(arcs) * (0.6 + 0.8 * _h(arc, 51, sd)):
				continue
			glow.append(_cube(Vector3(cos(TAU * u) * r, M * 0.5 + M * float(k % 2), sin(TAU * u) * r), M, pal.color("water", "core"), float(W.e_splash) * fade * fade, 0.0))
	return {"solid": solid, "glow": glow}


## Earth: spikes of stone. Each spike rises one row of L blocks a frame (3-wide, then 2, then 1: tapering), leaning out;
## its seams glow between the blocks and flash once as it stands; then it sinks back row by row.
static func _earth_d(p: Dictionary, S: Dictionary, pal: VfxPalette) -> Dictionary:
	var E := dict("rune.earth")
	var solid := []
	var a := float(S.a)
	var sd := int(S.seed)
	var R := float(p.R)
	var L := float(p.L)
	var rows_r: Array = E.rows
	var n := int(E.spikes)
	# (the palette's dark shades mixed toward the standing spikes' lit stone: dark crates, not stone, otherwise)
	var stone := Color(float(E.stone_rgb[0]), float(E.stone_rgb[1]), float(E.stone_rgb[2]))
	var shades := []
	for nm in ["body", "accent", "edge"]:
		shades.append(pal.color("earth", nm).lerp(stone, float(E.stone_mix)))
	var seam := pal.color("earth", "core")
	var max_rows := int(rows_r[1])
	var sink0 := float(max_rows + n) + float(E.hold)
	for s in n:
		var centre := s == 0
		var ang := TAU * (float(s) + 0.5 * _h(s, 1, sd)) / float(maxi(n - 1, 1))
		var rk: Array = E.ring_k
		var rad := R * (float(rk[0]) * 0.3 if centre else lerpf(float(rk[0]), float(rk[1]), _h(s, 2, sd)))
		var rows := max_rows if centre else int(lerpf(float(rows_r[0]), float(rows_r[1]) - 3.0, _h(s, 3, sd)))
		var ld: Array = E.lean_deg
		var lean := deg_to_rad(lerpf(float(ld[0]), float(ld[1]), _h(s, 4, sd)) * (0.3 if centre else 1.0))
		var out := Vector3(cos(ang), 0.0, sin(ang))
		var base := out * rad
		var now := mini(rows, int(floorf(a * float(E.rise_per_frame))) - s)
		if a >= sink0:
			now = mini(now, rows - int(floorf((a - sink0) / float(E.sink_every))))
		var full_at := float(rows + s)
		var flash := a >= full_at and a < full_at + float(E.flash_frames)
		for j in maxi(now, 0):
			var hf := float(j) / float(rows)
			var w := 3 if hf < 0.34 else (2 if hf < 0.67 else 1)
			var y := (float(j) + 0.5) * L
			var c0 := base + out * tan(lean) * y + Vector3.UP * y
			for bx in w:
				for bz in w:
					if w == 3 and (bx != 1 and bz != 1):
						continue   # (corners off: never a perfect square)
					var off := Vector3((float(bx) - float(w - 1) * 0.5) * L, 0.0, (float(bz) - float(w - 1) * 0.5) * L)
					var hh := _h(s * 64 + j, bx * 4 + bz, sd)
					var sz := L * float(E.block_fill) * (1.0 - float(E.jitter) * hh)
					solid.append(_cube(c0 + off, sz, shades[int(hh * 2.999)], 0.0, 1.0))
			if w > 1 and j % int(E.seam_every) == int(E.seam_every) - 1:
				# (the seam: a glowing core inside the row, seen only through the thin gaps between its blocks: no bigger than
				# the row's middle, or it would show whole through the cut-off corners)
				var sk: Array = E.seam_k
				solid.append(_cube(c0, L * float(sk[0] if w == 3 else sk[1]), seam, float(E.seam_e) * (float(E.flash_k) if flash else 1.0), 0.0))
			elif w == 1 and j == now - 1 and flash:
				solid.append(_cube(c0 + Vector3.UP * L * 0.55, L * 0.5, seam, float(E.seam_e) * float(E.flash_k), 0.0))
	return {"solid": solid, "glow": []}


## Air: an open gust that launches. Three open arms climb in a turning spiral (never a closed ring), widen at the top,
## then open out and thin away; fast rising streaks. All see-through and faint (glow only, no light).
static func _air_d(p: Dictionary, S: Dictionary, pal: VfxPalette) -> Dictionary:
	var A := dict("rune.air")
	var glow := []
	var a := float(S.a)
	var sd := int(S.seed)
	var R := float(p.R)
	var H := float(p.H)
	var M := float(p.M)
	var climb := _ease_out(a / float(A.rise))
	var open := clampf((a - float(A.rise) - float(A.hold)) / float(A.out), 0.0, 1.0)
	var r := R * lerpf(float(A.r0_k), float(A.r1_k), _ease_out(open) * 0.7 + 0.3 * climb)
	var rot := TAU * float(A.spin_rps) * a / FPS
	var arms := int(A.arms)
	var fade := (1.0 - open) * (1.0 - open)
	for s in arms:
		var length := TAU * r * float(A.turns) + H
		var n := maxi(8, int(length / (M * 1.2)))
		for k in n:
			var u := float(k) / float(n - 1)
			if u > climb:
				break
			if (k + int(a / 2.0)) % int(A.dash_every) == 0:
				continue
			if _h(s, k, sd) < open:
				continue
			var ang := rot + TAU * float(s) / float(arms) + TAU * float(A.turns) * u * float(A.arc_turns) / 0.75
			var rr := r * (0.55 + 0.45 * u)
			var q := Vector3(cos(ang) * rr, H * u, sin(ang) * rr)
			var tip := u > climb - 0.12
			var c := pal.color("air", "core") if tip else (pal.color("air", "body") if s == 0 else pal.color("air", "edge"))
			var e := float(A.e_tip) if tip else (float(A.e_arm) if s == 0 else float(A.e_edge))
			glow.append(_cube(q.snapped(Vector3.ONE * M * 0.5), M, c, e * fade, 0.0))
	# rising streaks: short vertical dashes racing up the gust
	if open < 0.5:
		for k in int(A.streaks):
			var ang := TAU * _h(k, 61, sd)
			var rr := R * (0.35 + 0.5 * _h(k, 62, sd))
			var y0 := fmod(a / FPS * float(A.streak_mps) + _h(k, 63, sd) * H, H)
			for q in int(A.streak_len):
				var y := y0 + float(q) * M
				if y > H * climb:
					break
				glow.append(_cube(Vector3(cos(ang) * rr, y, sin(ang) * rr).snapped(Vector3.ONE * M * 0.5), M * 0.5, pal.color("air", "body"), float(A.e_streak) * (1.0 - 2.0 * open), 0.0))
	return {"solid": [], "glow": glow}


## Ice: a frost bloom that grips the feet. Faceted shards (two-tone, hard dark edge lines) grow out of the glyph a row every
## 2 frames, leaning out; rime creeps out over the floor in 0.12 m segments branching +-45 deg; a crust of ice closes round
## each gripped foot; star glints flash as each shard completes; at the end it all shatters (shrinks out in quarter steps
## while the shatter's crisp pieces fly).
static func _ice_d(p: Dictionary, S: Dictionary, pal: VfxPalette) -> Dictionary:
	var I := _ice_t(p)
	var solid := []
	var glow := []
	var a := float(S.a)
	var sd := int(S.seed)
	var R := float(p.R)
	var L := float(p.L)
	var M := float(p.M)
	var life := burst_life("ice", p, bool(S.gripped))
	var sh := clampf((a - float(life - int(I.shatter))) / float(I.shatter), 0.0, 1.0)
	var keep := _q4(1.0 - sh)
	if keep <= 0.0:
		return {"solid": [], "glow": []}
	var light_c := pal.color("ice", "accent")
	var mid := pal.color("ice", "body")
	var dark := pal.color("ice", "matter")
	var edge := pal.color("ice", "edge")
	var glint := pal.color("ice", "core")
	var ef: Array = I.e_face
	var total := int(I.shards) + int(I.centre)
	for s in total:
		var centre := s < int(I.centre)
		var ang := TAU * (float(s) + 0.5 * _h(s, 1, sd)) / float(int(I.centre) if centre else int(I.shards))
		var rk: Array = I.ring_k
		var rad := R * (0.12 * _h(s, 2, sd) if centre else lerpf(float(rk[0]), float(rk[1]), _h(s, 3, sd)))
		var rr: Array = I.centre_rows if centre else I.rows
		var rows := int(lerpf(float(rr[0]), float(rr[1]), _h(s, 4, sd)))
		var ld: Array = I.lean_deg
		var lean := deg_to_rad(lerpf(float(ld[0]), float(ld[1]), _h(s, 5, sd)) * (0.4 if centre else 1.0))
		var out := Vector3(cos(ang), 0.0, sin(ang))
		var side := Vector3(-out.z, 0.0, out.x)
		var now := mini(rows, int(floorf(a / float(I.grow_every))) - s / 3)
		for j in maxi(now, 0):
			var hf := float(j) / float(rows)
			var w := 2 if hf < 0.55 else 1
			var y := (float(j) + 0.5) * L * 0.8
			var c0 := out * (rad + tan(lean) * y) + Vector3.UP * y
			for bx in w:
				for bz in w:
					var off := side * (float(bx) - float(w - 1) * 0.5) * L * 0.8 + out * (float(bz) - float(w - 1) * 0.5) * L * 0.8
					var ridge := w == 2 and bx == bz
					var c := edge if ridge else (light_c if bz == 0 else (mid if bx == 0 else dark))
					solid.append(_cube(c0 + off, L * 0.8 * keep, c, float(I.e_edge) if ridge else (float(ef[0]) if bz == 0 else float(ef[1])), 0.0 if ridge else 1.0, 0.6))
			if j == rows - 1:
				var age := a - float(rows + s / 3) * float(I.grow_every)
				if age >= 0.0 and age < float(I.glint_frames) * 4.0:
					var gk := 1.0 - age / (float(I.glint_frames) * 4.0)
					var tipp := c0 + Vector3.UP * L * 0.6
					glow.append(_cube(tipp, M * 0.6, glint, float(I.e_glint) * gk * gk, 0.0))
					for d: Vector3 in [Vector3.UP, Vector3.DOWN, side, -side]:
						glow.append(_cube(tipp + d * M * 0.6, M * 0.4, glint, float(I.e_glint) * 0.6 * gk * gk, 0.0))
	# frost creep: stepped segments out over the floor, forking +-45 deg (one 0.12 m segment per 4 frames)
	var br := int(I.creep_branches)
	var segs := mini(int(I.creep_segs), int(floorf(a / float(I.creep_every))))
	for b in br:
		var ang := TAU * (float(b) + 0.5 * _h(b, 71, sd)) / float(br)
		var at := Vector3(cos(ang), 0.0, sin(ang)) * R * 0.35
		var dir := Vector3(cos(ang), 0.0, sin(ang))
		for sg in segs:
			var turn := deg_to_rad(float(I.creep_fork_deg)) * (1.0 if _h(b, sg, sd + 72) < 0.5 else -1.0) * 0.5
			dir = dir.rotated(Vector3.UP, turn)
			var cnt := int(round(float(I.creep_seg_m) / M))
			for q in cnt:
				at += dir * M
				solid.append(_cube(Vector3(at.x, M * 0.25, at.z).snapped(Vector3(M, 1.0, M) * 0.5), M * keep, light_c, float(I.e_creep), 0.0))
			var twig := dir.rotated(Vector3.UP, deg_to_rad(float(I.creep_fork_deg)) * (1.0 if sg % 2 == 0 else -1.0))
			solid.append(_cube(Vector3(at.x, M * 0.25, at.z) + twig * M, M * keep, light_c, float(I.e_creep) * 0.8, 0.0))
	# the grip: a crust of ice closing round each foot in the radius, row by row
	for q: Vector3 in S.feet:
		var gr := int(ceil(float(I.grip_rows) * clampf(a / float(I.grip_grow), 0.0, 1.0)))
		var rg := float(I.grip_r_m)
		var cnt := maxi(8, int(TAU * rg / M))
		for j in gr:
			for k in cnt:
				var an := TAU * (float(k) + 0.5 * float(j % 2)) / float(cnt)
				var pos := Vector3(q.x + cos(an) * rg * (1.0 - 0.08 * float(j)), M * (float(j) + 0.5), q.z + sin(an) * rg * (1.0 - 0.08 * float(j)))
				var top := j == gr - 1
				var c := edge if top else (light_c if k % 3 == 0 else mid)
				solid.append(_cube(pos, M * keep, c, float(I.e_edge) if top else float(ef[0]), 0.0 if top else 1.0, 0.7))
	return {"solid": solid, "glow": glow}


## Telekinesis: a lens that lifts. A closed violet rim (a near-white voxel every 3rd) round a dark warped heart opens on the
## floor, then rises with the floor's stones orbiting under it (each with a violet underglow), hangs, and lets them drop;
## two ripples run out along the floor at a constant speed.
static func _tk_d(p: Dictionary, S: Dictionary, pal: VfxPalette) -> Dictionary:
	var T := _tk_t(p)
	var solid := []
	var glow := []
	var a := float(S.a)
	var sd := int(S.seed)
	var R := float(p.R)
	var M := float(p.M)
	var y := lens_y(a, p)
	var rr := R * float(T.rim_k) * lerpf(float(T.r0_k), 1.0, _ease_out(a / float(T.open)))
	var drop0 := float(T.open) + float(T.rise) + float(T.hold)
	var gone := clampf((a - drop0) / float(T.drop), 0.0, 1.0)
	var cnt := int(TAU * rr / M)
	for k in cnt:
		var an := TAU * float(k) / float(cnt)
		var q := Vector3(cos(an) * rr, y + M * 0.5, sin(an) * rr)
		var c := pal.color("telekinesis", "core") if k % int(T.core_every) == 0 else pal.color("telekinesis", "body")
		if gone <= 0.0:
			solid.append(_cube(q, M, c, float(T.e_rim), 0.0))
			if k % 2 == 0:
				solid.append(_cube(q * Vector3(float(T.inner_k), 1.0, float(T.inner_k)), M, pal.color("telekinesis", "body"), float(T.e_inner), 0.0))
		elif gone < 1.0:
			glow.append(_cube(q, M, c, float(T.e_rim) * (1.0 - gone) * (1.0 - gone), 0.0))
	# the floor's stones, lifted and orbiting under the lens, each with its violet underglow; dropped, they fall and lie
	var orbit := TAU * float(T.orbit_rps) * maxf(a - float(T.open), 0.0) / FPS
	var life := float(burst_life("telekinesis", p))
	var end_k := _q4(clampf((life - a) / 8.0, 0.0, 1.0))
	for k in int(T.pebbles):
		var an := TAU * _h(k, 81, sd) + orbit * (0.6 + 0.4 * _h(k, 82, sd))
		var pr := R * 0.75 * (0.3 + 0.7 * _h(k, 83, sd))
		var hy := y * (0.45 + 0.4 * _h(k, 84, sd))   # (they drop with the lens: lens_y falls under gravity's ease)
		var sz := M * (0.8 + 0.8 * _h(k, 85, sd)) * end_k
		if sz <= 0.001:
			continue
		var q := Vector3(cos(an) * pr, hy + sz * 0.5, sin(an) * pr)
		solid.append(_cube(q, sz, Color.html("#6d6658") if k % 2 == 0 else Color.html("#857c6c"), 0.0, 1.0))
		if hy > 0.04:
			glow.append(_cube(q - Vector3.UP * sz * 0.7, sz * 0.7, pal.color("telekinesis", "body"), float(T.e_under) * (1.0 - gone), 0.0))
	# the ripples, out along the floor at a constant 3 m/s (bible 2.2), dashed so they read as rings, not a disc
	var sp := VfxData.f("vfx.distort.ripple_speed_mps")
	for r in int(T.ripples):
		var a0 := float(T.open) + float(r) * float(T.ripple_gap)
		var age := a - a0
		if age < 0.0 or age > float(T.ripple_life):
			continue
		var rad := rr + sp * age / FPS
		var n := int(TAU * rad / M)
		var fk := 1.0 - age / float(T.ripple_life)
		for k in n:
			if k % int(T.ripple_every) != 0:
				continue
			var an := TAU * float(k) / float(n)
			glow.append(_cube(Vector3(cos(an) * rad, M * 0.4, sin(an) * rad), M, pal.color("telekinesis", "body"), float(T.e_ripple) * fk * fk, 0.0))
	return {"solid": solid, "glow": glow}
