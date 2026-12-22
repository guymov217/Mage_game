class_name RuneFx
extends RefCounted
## The RUNE form (bible 4.5): a trap carved into the floor at the crosshair; it waits (spell.duration_s.rune) for a foot.
## One per SpellFx of form "rune"; SpellFx hands it every 60-fps frame (frame()) and every rendered frame (update()).
##   Aim       charge        a ground circle (radius = the trigger radius) with the school glyph faint inside, caster only
##   Release   N..N+8        the orb dives from the wand to the point and strikes the floor (a flat pinpoint, the floor's chips)
##   Carve     N+8..N+20     the school's sigil (RuneSigil, docs/style/rune_sigils.md) is cut into the floor by a white-hot
##                           cutter: focal glyph first, then the school's geometry, then the outer band and its script;
##                           the cut is stepped voxel relief (2-3 cells deep) with an emissive inlay; chips fly
##   Wait      up to 15 s    the carved sigil breathing on 8 levels (period 2 s), its school's idle motion and raised matter
##                           (the sigil's budget: rune.sigil.budget, no light); full within 8 m, faint beyond, never hidden
##   Trigger   T..T+6        a foot inside the radius: the sigil lights from its centre outward, gathering toward the foot
##   Burst     T+6           the seal breaks (the script ring lifts and turns, the raised matter flies), and the school's
##                           burst rises UPWARD: fire a pillar of tongues; water a geyser that falls back; earth spikes of
##                           stone; air an open gust that launches; ice a frost bloom that grips the feet; telekinesis a lens
##   Aftermath               the sigil stays as the school's scar (burned, wet, cracked, swept, frosted, crushed) for 10 s,
##                           beside the school's own impact decal
## The sigil's textures and relief are built once per school, size and variant (RuneSigil.model, cached); the old decal
## painter (texture/paint) stays for the lab's before/after. The burst is two VoxelShapes: SOLID (matter, and energy at full
## strength) and GLOW (always additive: everything that fades, so a fading cube goes to nothing, never to a dark cube, C1/C4).
## Deterministic: every random pick is a hash of (seed, index, step). Local frame: origin the floor under the rune, Y up,
## -Z the caster's flat aim (the glyph's top points away from him, so he reads it upright).
## Every number: data/vfx_rune.json ("rune.*"), the shared ones from data/vfx.json and data/tuning.json.

const FPS := 60.0
const DATA := "res://data/vfx_rune.json"
const SCHOOLS := ["fire", "water", "earth", "air", "ice", "telekinesis"]
const MAGISTER_CAM := "res://scripts/ordan/magister_cam.gd"
const BladeForms := preload("res://scripts/ordan/vfx/blade_forms.gd")

static var _table: Dictionary = {}
static var _tex := {}              # "school|size|kind" -> [albedo, emission] ImageTexture (painted once)
static var _glyphs := {}           # "school|size" -> cells
static var _templates := {}        # symbol -> template points (unit box, y down)

var fx: SpellFx
var school := "fire"
var carving := ""
var payload := ""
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
var chips: VoxelShape = null       # the carve's and the strike's chips (rune.chips), drawn by the rune
var _chips: Array = []             # [{f: spawn frame, p: Vector3 local, v: Vector3 local m/s, c: Color}]
var solid: VoxelShape = null
var glow: VoxelShape = null
var sigil: RuneSigil = null        # the carved floor sigil (docs/style/rune_sigils.md): relief, inlay, matter, scar
var lens: FxDistort = null
var light := -1
var light_e := 0.0
var grips: Array = []              # ice: indices into the feet the burst caught
var feet_fn: Callable              # -> Array[Vector3]: the feet that can trip it (P3-2 wires the wizards'; the lab its dummy's)
var stage := ""                    # the sigil's beat: carve:<frame>, wait, trig:<frame>, after, groove
var handed := false                # the sigil lives out its scar (or groove) on its own now
var peak := {}                     # phase -> {cubes, voxels, draws, lights, decals, emissive_m2}
var _dive_from := Vector3.ZERO
var _seed := 0
var _key := ""
var _shatter_spawned := false
var _drop_spawned := false
var _trip_at: Variant = null       # the foot that tripped it (world), the warning gathers toward it


func _init(owner: SpellFx) -> void:
	fx = owner
	school = fx.school
	carving = String(fx.get_meta("spell_school", school))
	payload = String(fx.get_meta("ground_payload", ""))
	if not RuneSigil.Ground.valid(carving, payload):
		carving = school
		payload = ""
	_seed = VfxSeed.of(fx.id, "rune")
	P = params(fx.size)
	# The burst art is authored at medium scale. TK's ground rings and
	# every aiming guide instead measure the actual school's trigger.
	P["trigger_R"] = RuneSigil.radius(carving, fx.size)
	var trial_radius := float(fx.get_meta("ground_radius", -1.0))
	if trial_radius > 0.0 and (not carving in RuneSigil.SCHOOLS or not payload.is_empty()):
		P.trigger_R = trial_radius
	if school == "telekinesis":
		P.R = P.trigger_R
	var fr: Dictionary = VfxData.dict("vfx.form.rune.frames")
	strike_f = fx.fire_f + int(fr.dive)
	carved_f = strike_f + int(fr.carve)
	var wait_s := float(fx.get_meta("rune_wait_s", Tuning.f("spell.duration_s.rune")))
	expire_f = carved_f + int(round(wait_s * FPS))
	var flat := Vector3(fx.aim.x, 0.0, fx.aim.z)
	flat = flat.normalized() if flat.length() > 0.001 else Vector3.FORWARD
	basis = SpellFx._basis_fwd(flat)
	C = Vector3(fx.to.x, fx.director.floor_y, fx.to.z)
	cells = glyph(carving, fx.size)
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


## A palette role of school `sc` (bible 2.3: every colour from the palette, never a literal): [layer, value_k, alpha].
## The floor's own stone (rune.earth floor: [base, shades...] per surface), what earth's spikes are torn from; [] for none.
static func floor_cols(surface: String) -> Array:
	var F: Dictionary = (dict("rune.earth").get("floor", {}) as Dictionary)
	var out := []
	for h in (F.get(surface, []) as Array):
		out.append(Color.html(String(h)))
	return out


static func pcol(sc: String, ref: Array, pal: VfxPalette = null) -> Color:
	if pal == null:
		pal = VfxPalette.get_default()
	var c := pal.color(sc, String(ref[0]))
	var k := float(ref[1]) if ref.size() > 1 else 1.0
	return Color(minf(c.r * k, 1.0), minf(c.g * k, 1.0), minf(c.b * k, 1.0), float(ref[2]) if ref.size() > 2 else 1.0)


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
	alb.fill(Color.TRANSPARENT)
	var emi := Image.create(N, N, false, Image.FORMAT_RGBA8)
	emi.fill(Color.BLACK)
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
	var ad: Dictionary = (dict("rune.after") as Dictionary).get(sc, {})
	if what == "after" and ad.has("cut"):
		# (the cut becomes what the school left in it: a palette role, rune.after.<school>.cut)
		groove = pcol(sc, ad.cut, pal)
	var rim_a := float(gr.rim_a) * (float(ad.get("rim_a_k", 1.0)) if what == "after" else 1.0)
	for ci: Vector2i in rim:
		put.call(alb, ci, Color(groove.r, groove.g, groove.b, rim_a))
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
				var tg := dict("rune.trigger")
				var front := float(step + 1) / float(p.trigger) * (1.0 + float(tg.ring_k))
				if float(c.d) <= front:
					col = col.lerp(core, float(tg.core_mix))
				else:
					v = VfxData.f("vfx.form.rune.wait_energy") * float(em.line) / float(em.trigger)
			"groove":
				v = 0.0
			"after":
				v = 0.0
		if v > 0.0:
			put.call(emi, c.i, Color(col.r * v, col.g * v, col.b * v), maxi(1, px / 8))
	if what == "trig":
		_paint_trigger_rim(cs, step, emi, put, p, core)
	if what == "after":
		_paint_after(sc, cs, lit, alb, emi, put, p, pal)
	return [alb, emi]


## The trigger's front (bible 4.5, critic fix): a 1-cell ring of the school's core running out from the glyph's centre
## with the lit front, past the glyph's reach to rim_out of it, over the floor round the cut too.
static func _paint_trigger_rim(cs: Array, step: int, emi: Image, put: Callable, p: Dictionary, core: Color) -> void:
	var tg := dict("rune.trigger")
	var reach := 0.001
	for c: Dictionary in cs:
		reach = maxf(reach, (c.p as Vector2).length())
	var cell := float(p.cell)
	var u := float(step + 1) / float(p.trigger)
	var r := u * reach * float(tg.rim_out) / cell
	var w := float(tg.rim_cells) * 0.5
	var half := int(p.half)
	for i in range(-half, half + 1):
		for j in range(-half, half + 1):
			if absf(Vector2(i, j).length() - r) <= w:
				put.call(emi, Vector2i(i, j), core)


## The aftermath (bible 4.5, 2.1 decal left behind): burned, wet, cracked, swept, frosted, crushed. Every colour is a
## palette role of the school's own and every share a number in rune.after.<school> (critic fix: no literal here).
static func _paint_after(sc: String, cs: Array, lit: Dictionary, alb: Image, emi: Image, put: Callable, p: Dictionary, pal: VfxPalette) -> void:
	var half := int(p.half)
	var px := int(p.px)
	var A: Dictionary = (dict("rune.after") as Dictionary).get(sc, {})
	match sc:
		"fire":
			# soot round the char, and ember specks in the cut that glow 3 s (the decal's glow_s)
			var soot := pcol(sc, A.soot, pal)
			for ci: Vector2i in lit:
				for d: Vector2i in [Vector2i(2, 0), Vector2i(-2, 0), Vector2i(0, 2), Vector2i(0, -2), Vector2i(1, 1), Vector2i(-1, -1)]:
					var q: Vector2i = ci + d
					if not lit.has(q) and _h(q.x, q.y, 3) < float(A.soot_p):
						put.call(alb, q, soot)
				if _h(ci.x, ci.y, 7) < float(A.ember_p):
					var c := pal.color("fire", "accent" if _h(ci.x, ci.y, 9) < float(A.ember_accent_p) else "body")
					put.call(emi, ci, c, maxi(1, px / int(A.ember_inset)))
		"water":
			# the spill: wet floor darkened round the cut, spill_cells further, ragged
			var wet := pcol(sc, A.spill, pal)
			var n := int(A.spill_cells)
			for ci: Vector2i in lit:
				for dx in range(-n, n + 1):
					for dz in range(-n, n + 1):
						var q := ci + Vector2i(dx, dz)
						if not lit.has(q) and _h(q.x, q.y, 5) < float(A.spill_p):
							put.call(alb, q, wet)
		"earth":
			# stepped radial cracks out of the cut (axis steps, away from the centre), their seams glowing a moment
			var crack := pcol(sc, A.crack, pal)
			var seam := pcol(sc, A.seam, pal)
			var rubble := pcol(sc, A.rubble, pal)
			var cl: Array = A.crack_len
			var k := 0
			for c: Dictionary in cs:
				k += 1
				if _h(k, 11, 2) > float(A.crack_p):
					continue
				var q: Vector2i = c.i
				var out := Vector2(q).normalized() if Vector2(q).length() > 0.1 else Vector2(1, 0)
				for s in int(cl[0]) + int(_h(k, 12, 2) * float(int(cl[1]) - int(cl[0]))):
					var step := Vector2i(int(signf(out.x)), 0) if (s + k) % 2 == 0 else Vector2i(0, int(signf(out.y)))
					q += step
					if absi(q.x) > half or absi(q.y) > half:
						break
					put.call(alb, q, crack)
					put.call(emi, q, seam, maxi(1, px / int(A.seam_inset)))
			for ci: Vector2i in lit:
				if _h(ci.x, ci.y, 13) < float(A.rubble_p):
					put.call(alb, ci + Vector2i(1, 1), rubble)
		"air":
			# swept clean: the cut pale, the dust heaped at the rim of the box
			var dust := pcol(sc, A.dust, pal)
			for i in range(-half, half + 1):
				for j in range(-half, half + 1):
					var r := maxi(absi(i), absi(j))
					if r >= half - 1 and _h(i, j, 17) < float(A.dust_p):
						put.call(alb, Vector2i(i, j), dust)
		"ice":
			# rime: branching stepped crystals off the cut at +-45 deg, glints in it
			var rime := pcol(sc, A.rime, pal)
			var rl: Array = A.rime_len
			var k := 0
			for c: Dictionary in cs:
				k += 1
				var q: Vector2i = c.i
				if _h(k, 21, 4) < float(A.rime_p):
					var dg := Vector2i(1 if _h(k, 22, 4) < 0.5 else -1, 1 if _h(k, 23, 4) < 0.5 else -1)
					for s in int(rl[0]) + int(_h(k, 24, 4) * float(int(rl[1]) - int(rl[0]))):
						q += dg
						if absi(q.x) > half or absi(q.y) > half:
							break
						put.call(alb, q, rime)
				if _h(k, 25, 4) < float(A.glint_p):
					put.call(emi, c.i, pal.color("ice", "core"), maxi(1, px / int(A.glint_inset)))
		"telekinesis":
			# a round dent: concentric crush rings, dashed; the inner one glows violet a moment
			var ring := pcol(sc, A.ring, pal)
			var glow := pcol(sc, A.glow, pal)
			var dash := int(A.dash)
			for rr: float in A.rings:
				var rad := rr * float(half - 1)
				var m := int(TAU * rad)
				for s in m:
					if s % dash == dash - 1:
						continue
					var a := TAU * float(s) / float(maxi(m, 1))
					var q := Vector2i(int(round(cos(a) * rad)), int(round(sin(a) * rad)))
					put.call(alb, q, ring)
					if rr < float(A.glow_below):
						put.call(emi, q, glow, maxi(1, px / int(A.glow_inset)))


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


## The spell preview holds the school glyph upright, with a broken edge
## at the trigger radius and short rising teeth on the caster's own layer.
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
	var R := float(p.get("trigger_R", RuneSigil.radius(sc, int(p.size))))
	var n := int(TAU * R / cell)
	for k in n:
		var u := float(k) / float(n)
		var keep := true
		match sc:
			"air":
				var arcs := int(pv.air_arcs)
				keep = fmod(u * float(arcs), 1.0) < float(pv.air_arc_frac) * float(arcs)
			_:
				keep = fmod(u * float(pv.dashes), 1.0) < float(pv.fill)
		if keep:
			var tooth := k % maxi(1, n / 12) == 0
			var offset := Vector3(cos(TAU * u), 0, sin(TAU * u))
			out.append(_cube(offset * R + Vector3.UP * cell * 0.12, cell, c, float(pv.energy), 0.0))
			if tooth:
				out.append(_cube(offset * (R - cell) + Vector3.UP * cell, cell, c, float(pv.energy), 0.0))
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
	_emit("rune.recipe.strike", "rune_strike", Vector3.ZERO, 1.0, "")
	# (the floor's own chips, thrown out of the point and out of the cut, gone within a second: never a heap on the glyph)
	_make_chips(float(st.chips_k) * fx.mult)
	fx._cue("rune_carve", C)
	var li: Dictionary = VfxData.school(school, "light")
	var lu := dict("rune.light_up")
	fx.director.lights.request("impact", fx.pal.color(school, "light"), float(li.energy) * fx.light_k * float(st.light_k), float(li.range), C + Vector3.UP * float(lu.strike_m))
	if light > 0:
		fx.director.lights.set_energy(light, float(li.energy) * fx.light_k * float(dict("rune.head").light_k))
	fx.director.feel.impact_near(int(st.trauma_class), fx.director.eye_pos().distance_to(C))
	# (the sigil lives under the decal pool's node, as the glyph decal did: it outlasts the effect by its scar)
	sigil = RuneSigil.new()
	sigil.setup(carving, fx.size, _seed, float(P.trigger_R), fx.variant == "perfect", fx.charge, fx.director.low_graphics, payload)
	sigil.wait_life = float(expire_f - carved_f) / FPS
	sigil.transform = Transform3D(basis, C)
	fx.director.decals.add_child(sigil)
	sigil.start_carve()
	_set_stage("carve:0")
	head = VoxelShape.new()
	head.name = "RuneCutter"
	fx.add_child(head)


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
	# (the waiting motes are the sigil's own school matter now: rune_sigils.md 3.2; the recipe stays for the lab)
	_set_stage("wait")


## Nobody stepped on it: its line fades out (an energy fade over 1 s) and the empty groove is left on the floor.
func _expire() -> void:
	expired = true
	if sigil != null and not handed:
		sigil.expire()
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
	if sigil != null and not handed:
		var at: Vector3 = _trip_at if _trip_at != null else C
		# RuneTrap anchors the burst at the victim before this warning.
		# The waiting seal still lives at the original carve point.
		sigil.trip(basis.inverse() * (at - sigil.position))
	_set_stage("trig:0")
	var li: Dictionary = VfxData.school(school, "light")
	light_e = float(li.energy) * fx.light_k * float(dict("rune.burst_light").k)
	light = fx.director.lights.request("travel", fx.pal.color(school, "light"), light_e * float(dict("rune.trigger").light_k), float(li.range),
		C + Vector3.UP * float(dict("rune.light_up").trigger_m), {"flicker_hz": float(li.flicker_hz), "flicker_amp": float(li.flicker_amp)})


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
	# (the trigger's motes have been drawn in to the centre: the burst takes their place, bible 3.1)
	var drawn_in := []
	for p: Dictionary in fx.parts:
		if is_instance_valid(p.node) and String((p.node as Node).get_meta("rune_beat", "")) == "rune_trigger":
			drawn_in.append(p.node)
	for n: Node in drawn_in:
		SpellFx._free(n)
	_emit("rune.recipe.%s.burst" % school, "rune_burst", Vector3.ZERO, fx.mult, "")
	fx._cue("impact", C)
	fx._cue("impact_floor", C)
	if school == "air":
		var A := dict("rune.air")
		var lu := dict("rune.light_up")
		var tint := pcol("air", lu.air_tint, fx.pal)
		tint.a = float(VfxData.dict("vfx.air.spiral").distort_tint_a)
		var dz := FxDistort.make(String(VfxData.school("air", "distort")), float(P.R) * float(A.distort_k), float(A.distort_s),
			tint, fx.director.low_graphics)
		dz.position = C + Vector3.UP * float(lu.air_distort_m)
		dz.grow = VfxData.f("vfx.distort.ring_speed_mps") * float(lu.air_grow_k)
		fx.add_child(dz)
		fx._part(dz, "distort", float(A.distort_s), {})
	elif school == "telekinesis":
		lens = FxDistort.make("lens", float(dict("rune.telekinesis").lens_r0_m), 0.0, fx._lens_rim(school), fx.director.low_graphics)
		fx.add_child(lens)
	if school == "ice" and feet_fn.is_valid():
		var feet: Array = feet_fn.call()
		for i in feet.size():
			var q: Vector3 = feet[i]
			if Vector2(q.x - C.x, q.z - C.z).length() <= float(P.R):
				grips.append(i)
		life_f = burst_life(school, P, not grips.is_empty())
	# the sigil: its seal breaks (the crescendo), then it is what the school left in it, its 10 s (bible 4.5)
	if sigil != null and not handed:
		sigil.burst(f("rune.aftermath_s"), float((dict("rune.aftermath_glow_s") as Dictionary).get(school, 0.0)))
	_set_stage("after")
	_hand_sigil()
	var dk: Dictionary = VfxData.dict("vfx.decal.kinds")
	var kind := String(VfxData.school(school, "decal"))
	fx.director.decals.place(kind, C, Vector3.UP, float(P.R) * 2.0 / float((dk.get(kind, {"size_m": 1.0}) as Dictionary).size_m), fx.id)
	var hit := dict("rune.hit")
	var J := float(hit.J) * float(hit.get(school, 1.0)) * float(P.k)
	var flags := {"charge": fx.charge, "great": fx.size == 2 and fx.charge >= VfxData.f("vfx.charge.hitstop_class_at")}
	# (the burst lands (bible 6.1): offline at least a solid hit's stop; the feel's J only, the HitEvent keeps its own)
	var klass := maxi(FeelService.klass_of(J, flags), int(hit.min_klass))
	var bounds: Array = VfxData.arr("vfx.hitstop.class_J_mult")
	var J_feel := maxf(J, float(bounds[clampi(klass - 1, 0, bounds.size() - 1)]) * Tuning.f("cover.strong_hit_J")) if klass > 0 else J
	fx.director.feel.hit(J_feel, flags)
	if fx.view == "victim":
		# (his own camera: kicked away from the blow, from below, and shaken: bible 6.2)
		var vd: Array = hit.victim_dir
		fx.director.feel.victim_kick(klass, Vector3(float(vd[0]), float(vd[1]), float(vd[2])))
	else:
		fx.director.feel.impact_near(klass, fx.director.eye_pos().distance_to(C))
	if fx.on_impact.is_valid():
		fx.on_impact.call(fx, C - Vector3.UP * float(hit.below_m), Vector3.UP, J)
	elif not fx.draw_only and SolidLink.has_physics():
		# A bound RuneTrap owns its push through the callback above. Free-standing runes use the blast front.
		fx.blast_front = SolidLink.physics.blast({"school": school, "cast_heat": fx.cast_heat, "form": "rune", "cast": fx.id,
			"caster": fx._caster(), "centre": C, "size": fx.size, "charge": fx.charge, "J": fx.J, "can_sever": false})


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
	if sigil != null and not handed and is_instance_valid(sigil):
		if expired or burst_f >= 0:
			_hand_sigil()   # (its scar or its cold groove outlives the effect)
		else:
			SpellFx._free(sigil)
		sigil = null


## The pool takes over the scar or groove. Only standalone RuneTrap sigils use RuneSigil.release().
func _hand_sigil() -> void:
	if sigil == null or handed:
		return
	handed = true
	fx.director.decals.keep_sigil(sigil)


func _set_stage(kind: String) -> void:
	stage = kind


## How long a school's burst plays (frames) before only the decal and the tails are left.
static func burst_life(sc: String, p: Dictionary, gripped := false) -> int:
	match sc:
		"fire":
			var F := dict("rune.fire")
			return (int((F.body as Dictionary).rise) if bool(p.get("on_body", false)) else int(F.rise)) + int(F.hold) + int(F.sink)
		"water":
			var W := dict("rune.water")
			return int(W.rise) + int(W.hold) + int(ceil(_fall_s(p) * FPS)) + int(ceil(float(W.tail_s) * FPS))
		"earth":
			var E := dict("rune.earth")
			var top := int(ceil(float((E.rows as Array)[1]) * (1.0 + float(E.h_var))))
			return top + int(E.spikes) + int(E.hold) + top * int(E.sink_every)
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
			return int(T.open) + int(T.rise) + int(T.hold) + int(T.drop) + int(T.end_frames)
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
		preview.transform = Transform3D(basis, C)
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
	if chips != null:
		var cc := chip_cubes(_chips, ff, P)
		chips.set_cubes(cc)
		chips.set_fade(1.0, fx.dim)
		if cc.is_empty() and ff > float(carved_f):
			SpellFx._free(chips)
			chips = null
	if sigil != null and not handed:
		_update_glyph(ff, eye, dt)
	if trig_f < 0 and not expired and fx.f >= carved_f and feet_fn.is_valid():
		for q: Vector3 in feet_fn.call():
			if Vector2(q.x - C.x, q.z - C.z).length() <= float(P.R):
				_trip_at = q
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
	var st := dict("rune.head_star")
	var se: Array = st.e
	for d: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK, Vector3.UP]:
		var dd := Basis(Vector3.UP, rot) * d
		for s in int(hd.star_arm):
			cubes.append(_cube(dd * S * float(s + 1) * float(st.step_k), S * (1.0 - float(st.shrink) * float(s)), core.lerp(line_color(school, fx.pal), float(st.mix) * float(s)), float(hd.energy) * (float(se[0]) - float(se[1]) * float(s)), 0.0))
	head.set_cubes(cubes)
	head.transform = Transform3D(Basis.IDENTITY, at)
	head.set_fade(1.0, fx.dim)
	fx._follow("rune_head", at)
	if light > 0:
		fx.director.lights.move(light, at + Vector3.UP * float(dict("rune.light_up").carve_m))
	var s_k := clampi(int(floorf(ff - float(strike_f))), 0, int(P.carve) - 1)
	_set_stage("carve:%d" % s_k)


## The chips (rune.chips; critic fix: their heap buried the waiting glyph): one every `every` cells, thrown as the cutter
## reaches its cell, and strike_n at the strike; each flies OUT from the glyph's centre through its cell, lands outside
## the glyph's box, bounces once, lies, and shrinks out in quarter steps. Deterministic (hashes of the rune's seed).
func _make_chips(k: float) -> void:
	var ch := dict("rune.chips")
	var cols := []
	for c: String in ch.colors:
		cols.append(Color(c))
	var ov: Array = ch.out_mps
	var uv: Array = ch.up_mps
	var n := cells.size()
	var lift := float(ch.lift_m)
	var add := func(f0: int, p: Vector2, i: int) -> void:
		var out := Vector3(p.x, 0.0, p.y)
		if out.length() < 0.01:
			var a := TAU * _h(i, 91, _seed)
			out = Vector3(cos(a), 0.0, sin(a))
		out = out.normalized()
		var v := out * lerpf(float(ov[0]), float(ov[1]), _h(i, 92, _seed)) + Vector3.UP * lerpf(float(uv[0]), float(uv[1]), _h(i, 93, _seed))
		_chips.append({"f": f0, "p": Vector3(p.x, lift, p.y), "v": v, "c": cols[int(_h(i, 94, _seed) * (float(cols.size()) - 0.001))]})
	for i in int(round(float(ch.strike_n) * k)):
		add.call(strike_f, Vector2.ZERO, 1000 + i)
	for j in range(0, n, maxi(1, int(round(float(ch.every) / maxf(k, 0.1))))):
		add.call(strike_f + int(floorf(float(j) / float(n) * float(P.carve))), (cells[j] as Dictionary).p, j)
	chips = VoxelShape.new()
	chips.name = "RuneChips"
	chips.transform = Transform3D(basis, C)
	fx.add_child(chips)


## The chips at effect frame `ff` (local frame, the floor at y 0): ballistic, one bounce, then lying; shrinking out.
static func chip_cubes(list: Array, ff: float, p: Dictionary) -> Array:
	var ch := dict("rune.chips")
	var sz := float((VfxData.arr("vfx.voxel_m"))[int(ch.size)])
	var g := float(ProjectSettings.get_setting("physics/3d/default_gravity"))
	var life := float(ch.life_s)
	var shrink := float(ch.shrink_s)
	var out := []
	for c: Dictionary in list:
		var t := (ff - float(c.f)) / FPS
		if t < 0.0 or t >= life:
			continue
		var v: Vector3 = c.v
		var p0: Vector3 = c.p
		var hc := sz * 0.5
		var t1 := (v.y + sqrt(v.y * v.y + 2.0 * g * maxf(p0.y - hc, 0.0))) / g
		var vb := (g * t1 - v.y) * float(ch.bounce)
		var t2 := t1 + 2.0 * vb / g
		var tt := minf(t, t2)
		var y := p0.y + v.y * t - 0.5 * g * t * t
		if t >= t1:
			var tb := tt - t1
			y = hc + maxf(vb * tb - 0.5 * g * tb * tb, 0.0)
		var q := Vector3(p0.x + v.x * tt, y, p0.z + v.z * tt)
		var k := _q4((life - t) / shrink)
		out.append(_cube(q, sz * k, c.c, 0.0, 1.0))
	return out


## The sigil, every rendered frame (it breathes on 8 levels, reads full within 8 m and faint beyond, never hidden; the
## trigger's front runs out from its centre; an expired rune's inlay goes out over 1 s and its groove is left).
func _update_glyph(ff: float, eye: Vector3, dt: float) -> void:
	sigil.dim = fx.dim
	sigil.tick(dt, eye)
	if trig_f > 0:
		_set_stage("trig:%d" % clampi(int(floorf(ff - float(trig_f))), 0, int(P.trigger) - 1))
		return
	if expired and ff - float(after_f) >= float(dict("rune.expire").fade_frames):
		_set_stage("groove")
		_hand_sigil()


func _update_burst(ff: float, step: int, dt: float) -> void:
	var a := ff - float(burst_f)
	var feet := []
	if not grips.is_empty() and feet_fn.is_valid():
		var all: Array = feet_fn.call()
		var inv := basis.inverse()
		for i: int in grips:
			if i < all.size():
				feet.append(inv * ((all[i] as Vector3) - C))
	# (the eye's side in the burst's frame, in 8 sectors: water's bright strip faces it)
	var el := basis.inverse() * (fx.director.eye_pos() - C)
	var sector := int(posmod(int(round(atan2(el.z, el.x) / (TAU / 8.0))), 8))
	var S := {"a": a, "step": step, "seed": _seed, "feet": feet, "gripped": not grips.is_empty(), "eye_ang": float(sector) * TAU / 8.0}
	var key := "%d|%d|%d|%d" % [int(floorf(a)), step, feet.size(), sector]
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
		fx.director.lights.move(light, C + Vector3.UP * (lift_y(a) + float(dict("rune.light_up").burst_m)))
	if lens != null:
		var T := _tk_t(P)
		var y := lift_y(a)
		var r := float(P.R) * float(T.rim_k) * lerpf(float(T.r0_k), 1.0, _ease_out(a / float(T.open)))
		var drop0 := float(T.open) + float(T.rise) + float(T.hold)
		var gone := clampf((a - drop0) / float(T.drop), 0.0, 1.0)
		lens.radius = maxf(r * float(T.lens_k) * (1.0 - gone), 0.01)
		lens.position = C + Vector3.UP * (y + float(T.lens_up_m))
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
	var shapes := {"preview": [preview], "carve": [head, chips], "wait": [], "burst": [solid, glow], "after": [solid, glow]}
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
	var sg := sigil != null and is_instance_valid(sigil) and not handed
	if sg and ph in ["carve", "wait"]:
		# (the sigil: its plate, its raised matter and its motes; rune_sigils.md 2.5)
		cubes += sigil.voxels()
		voxels += sigil.voxels()
		draws += sigil.draws()
	if ph == "carve":
		em = float(cells.size()) * float(P.cell) * float(P.cell)
	if ph == "wait" and sg:
		# (the waiting sigil's emissive area: its lit cells at their energy, against the old glyph's 15% measure)
		em = sigil.emissive_m2()
	var lights := 1 if light > 0 and fx.director.lights.alive(light) else 0
	var decals := 0
	if ph == "after":
		# (the aftermath: the sigil's scar (no decal) and the school's scorch decal under it in the pool; bible 4.5, 6.10)
		decals = int(after_f > 0)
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
	var ph := {"rune_wait": "wait", "rune_strike": "carve", "rune_trigger": "burst", "rune_burst": "burst",
		"rune_shatter": "burst", "rune_drop": "burst"}.get(beat, "burst")
	for raw: Dictionary in arr(key):
		var sp := FxRecipes.to_spec(raw, m, fx.pal, school, fx.desat)
		if bool(sp.get("at_peak", false)):
			# (thrown from the head only once the jet has peaked: rune.<school>.rise frames after the burst, at its height)
			sp.erase("at_peak")
			sp["delay_s"] = float(dict("rune." + school).rise) / FPS
			sp["offset"] = Vector3.UP * float(P.H)
		if stream and not bool(sp.get("one_shot", true)) and not sp.has("emit_s"):
			sp["emit_s"] = 1000.0   # (until the beat that rides it stops it)
		var e := fx._spawn_spec(sp, beat, C + basis * at_local, Vector3.UP, follow, sub)
		if e != null:
			e.set_meta("rune_own", true)
			e.set_meta("rune_phase", ph)
			e.set_meta("rune_beat", beat)
		sub += 1


# ------------------------------------------------------------------------------------------------ drawing (static)

## The burst's cubes at burst frame S.a (local frame), as two layers: solid (matter, and energy at full strength) and glow
## (always additive: what fades). S: a, step (15 Hz), seed, feet (local positions of the gripped feet), gripped.
static func draw(sc: String, p: Dictionary, S: Dictionary, pal: VfxPalette = null) -> Dictionary:
	if pal == null:
		pal = VfxPalette.get_default()
	match sc:
		"blades":
			# A live trap that caught a foot draws its precise fast close on that shin.
			# Keep the floor cut and sparks, with no second ring over RuneBodyFx.
			if bool(p.get("blade_gripped", false)):
				return {"solid": [], "glow": []}
			var B := dict("rune.blades")
			var a := float(S.a)
			var up := clampf(a / float(B.rise), 0.0, 1.0)
			var close := smoothstep(float(B.rise), float(B.rise) + float(B.close), a)
			var fade := clampf((float(p.burst) - a) / float(B.sink), 0.0, 1.0)
			var radius := lerpf(float(p.get("trigger_R", p.R)), float(B.closed_m), close)
			var center := Vector3.UP * float(B.shin_m) * up * fade
			var cuts := []
			BladeForms.ring(cuts, center, radius, int(B.count), -float(B.turns) * a / float(p.burst), true, minf(up, fade), pal)
			return {"solid": cuts, "glow": []}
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


## Fire: a pillar of tongues (critic fix: never upside down). Each tongue is one cell wide at its foot, two cells wide and
## brightest at about 30% of its height, one cell again above, pointed in M at the tip; its bands go body -> accent ->
## body -> edge up it (bible 2.2: stepped tongues, red tips); a white core only over the bottom few rows, never brighter
## than 1.5x the body (the base keeps its cube edges). Up in 5 frames, re-rolled at 15 Hz, then each tongue shortens from
## the top; smoke puffs leave the outer tongues' tips, rising as the tongue did, and shrink out in quarter steps.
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
	var sink := pow(clampf((a - rise - float(F.hold)) / float(F.sink), 0.0, 1.0), float(F.sink_ease))
	var n := int(B.tongues) if on_body else int(F.tongues)
	var ni := int(F.inner)
	var e: Array = F.e
	var bands: Array = F.bands
	var wide: Array = F.wide
	var cols := []
	for l: String in F.band_layers:
		cols.append(pal.color("fire", l))
	if on_body:
		# (fix round 8, the critic: a flat single-tone slab before him. Wrapped round him: a hot white-yellow core low, orange
		# up the robe, red edges, dark red tips (body.band_layers; "tip" is the edge darkened by body.tip_dark_k), and on the
		# eye's side (S.eye_ang, body.front_deg wide) the tongues only lick the hem (body.front_k): his body stays in sight)
		bands = B.bands
		e = B.e
		cols = []
		for l: String in B.band_layers:
			cols.append(pal.color("fire", "edge").darkened(float(B.tip_dark_k)) if l == "tip" else pal.color("fire", l))
	var rk: Array = F.ring_k
	var iv: Array = F.inner_r_var
	var ov: Array = F.outer_r_var
	var smoke_c := pal.color("fire", "matter")
	for i in n:
		var inner := i < ni
		var cnt := ni if inner else n - ni
		var idx := i if inner else i - ni
		var ang := TAU * (float(idx) + 0.5 * _h(i, 1, sd)) / float(cnt) + (float(F.inner_turn) if inner else 0.0)
		var rad := R * (float(rk[0]) * lerpf(float(iv[0]), float(iv[1]), _h(i, 2, sd)) if inner else float(rk[1]) * lerpf(float(ov[0]), float(ov[1]), _h(i, 3, sd)))
		if on_body:
			ang = TAU * (float(idx) + float(B.jitter) * _h(i, 1, sd)) / float(cnt) + (float(F.inner_turn) if inner else 0.0)
			rad = float(B.hem_r_m) * (float(B.inner_k) if inner else 1.0)
		var hk: Array = F.inner_h_k if inner else F.h_k
		var hgt := H * lerpf(float(hk[0]), float(hk[1]), _h(i, step, sd + 5)) * up
		if on_body and not inner and absf(wrapf(ang - float(S.get("eye_ang", 0.0)), -PI, PI)) < deg_to_rad(float(B.front_deg)) * 0.5:
			hgt *= float(B.front_k)
		var rows := int(hgt / L)
		var now := int(floorf(float(rows) * (1.0 - sink)))
		var base := Vector3(cos(ang) * rad, 0.0, sin(ang) * rad)
		var side := Vector3(-sin(ang), 0.0, cos(ang))
		var radial := Vector3(cos(ang), 0.0, sin(ang))
		for j in now:
			var hf := float(j) / maxf(float(rows), 1.0)
			var sz := L if hf < float(F.tip_k) else M
			var y := (float(j) + 0.5) * L
			var lean := 1.0 - (float(B.lean_in) if on_body else float(F.lean_in)) * hf
			var wob := sin(float(step) * float(F.wob_step) + float(i) * float(F.wob_tongue)) * float(F.wobble) * L * hf
			var cpos := Vector3(base.x * lean, y, base.z * lean) + side * wob
			var band := bands.size()
			for b in bands.size():
				if hf < float(bands[b]):
					band = b
					break
			var w := 2 if hf >= float(wide[0]) and hf < float(wide[1]) else 1
			for bx in w:
				# (two wide across the tongue's face and one deep: a flat tongue, never a 2x2 blob)
				var off := side * (float(bx) - float(w - 1) * 0.5) * sz
				solid.append(_cube((cpos + off).snapped(Vector3.ONE * M * float(F.snap_k)), sz, cols[band], float(e[band]), 0.0))
		# smoke from the tip of every outer tongue (it rises as the tongue did, damped, growing; quarter-step shrink at its end)
		if not inner and a > rise:
			var every := int(F.smoke_every)
			var life := float(F.smoke_life)
			var first := int(ceil((a - life) / float(every)))
			for q in range(maxi(first, int(ceil(rise / float(every)))), int(floorf(a / float(every))) + 1):
				var age := (a - float(q * every)) / FPS
				if age < 0.0:
					continue
				var tq := float(q * every)
				var hq := H * lerpf(float(hk[0]), float(hk[1]), _h(i, int(floorf(tq / FPS * f("rune.fps_step"))), sd + 5))
				var sq := pow(clampf((tq - rise - float(F.hold)) / float(F.sink), 0.0, 1.0), float(F.sink_ease))
				var top := hq * (1.0 - sq)
				var damp := float(F.smoke_damp)
				var srise := float(F.smoke_v0_mps) * (1.0 - exp(-damp * age)) / damp
				var lean_t := 1.0 - (float(B.lean_in) if on_body else float(F.lean_in))
				var sp := Vector3(base.x * lean_t, top + srise, base.z * lean_t) + radial * srise * float(F.smoke_from)
				var g := _q4(1.0 - age * FPS / life)
				var ssz := L * (1.0 + float(F.smoke_grow) * age * FPS / life) * g
				if ssz > 0.001:
					solid.append(_cube(sp.snapped(Vector3.ONE * M * float(F.snap_k)), ssz, smoke_c, 0.0, 1.0))
	# the white core, at the base only (bible 2.2: only the core goes white), 1.5x the body at most
	var crow := int(floorf(H * float(F.core_h_k) * up * (1.0 - sink) / M))
	var cw := int(F.core_w)
	for j in crow:
		for bx in cw:
			for bz in cw:
				solid.append(_cube(Vector3((float(bx) - float(cw - 1) * 0.5) * M, (float(j) + 0.5) * M, (float(bz) - float(cw - 1) * 0.5) * M), M, pal.color("fire", "core"), float(F.core_e), 0.0))
	return {"solid": solid, "glow": []}


## Water's jet height at burst frame `a` (it rises eased, holds, then falls back under g).
static func _water_top(a: float, H: float) -> float:
	var W := dict("rune.water")
	var g := absf(float((VfxData.school("water", "motion") as Dictionary).gravity))
	var rise := float(W.rise)
	var hold := float(W.hold)
	if a < rise:
		return H * _ease_out(a / rise)
	if a < rise + hold:
		return H
	var ft := (a - rise - hold) / FPS
	return maxf(0.0, H - 0.5 * g * ft * ft)


## Water: a geyser that falls back (critic fix: never a bucket with a lid, never a piston). A tapering ragged jet: every
## row wobbles and shifts, its blocks sit in and out; a mid-blue shaded body with a brighter strip on the eye's side and
## foam streaks riding up; its crest the pale cyan core broken into tongues. The crown rides the head and is thrown at the
## peak; falling, the top drops row by row and each released row breaks into droplets that arc out and down to the floor;
## the splash where the column lands runs in broken arcs.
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
	var top := _water_top(a, H)
	var rc := R * float(W.col_r_k)
	var rows := int(top / L)
	var peak_rows := int(H / L)
	var tp: Array = W.taper
	var body := pal.color("water", "body").lerp(pal.color("water", "accent"), float(W.body_lift))
	var strip := pal.color("water", "body").lerp(pal.color("water", "accent"), float(W.strip_lift))
	var core := pal.color("water", "core")
	var eye_ang := float(S.get("eye_ang", PI * 0.5))
	var strip_w := deg_to_rad(float(W.strip_deg))
	var nt := int(W.tongues)
	var trows := int(W.tongue_rows)
	var t_now := a / FPS
	# (each row's own wobble and shift: the jet's silhouette is ragged and alive)
	var row_c := func(j: int) -> Vector3:
		var ph := TAU * float(W.wobble_hz) * t_now + float(j) * float(W.row_phase)
		return Vector3(sin(ph + _h(j, 3, sd) * TAU), 0.0, cos(ph * 0.8 + _h(j, 4, sd) * TAU)) * L * float(W.row_off_k)
	var row_r := func(j: int, of: int) -> float:
		var wob := 1.0 + float(W.wobble) * sin(TAU * float(W.wobble_hz) * t_now + float(j) * float(W.row_phase))
		return rc * wob * lerpf(float(tp[0]), float(tp[1]), float(j) / maxf(float(of), 1.0))
	for j in rows + trows:
		var r: float = row_r.call(j, peak_rows)
		var cnt := maxi(6, int(TAU * r / L))
		var ctr: Vector3 = row_c.call(j)
		for k in cnt:
			var ang := TAU * (float(k) + 0.5 * float(j % 2)) / float(cnt)
			# (the crest in tongues: some angular columns stand proud by up to tongue_rows, the rest end lower)
			var tg := 0.5 + 0.5 * cos(float(nt) * ang + _h(nt, 7, sd) * TAU)
			var col_top := rows - 1 + int(round(float(trows) * tg)) - trows / 2
			if j > col_top:
				continue
			var rr := r * (1.0 + float(W.rag) * (_h(k, j, sd + 7) - 0.5))
			var q := (ctr + Vector3(cos(ang) * rr, (float(j) + 0.5) * L, sin(ang) * rr)).snapped(Vector3.ONE * M * 0.5)
			var crest := j > col_top - int(W.crest_rows)
			var foam := _h(k, j - step * int(W.band_speed), sd + 9) < float(W.foam)
			var facing := absf(wrapf(ang - eye_ang, -PI, PI)) < strip_w
			if crest:
				solid.append(_cube(q, L, core, float(W.e_crest), 0.0))
			elif foam:
				solid.append(_cube(q, L, pal.color("water", "accent"), float(W.e_band), 0.0))
			elif _h(k, j, sd + 11) < float(W.skin_gap):
				continue   # (a broken jet: the man inside shows through, never a solid blue box)
			elif facing:
				solid.append(_cube(q, L, strip, float(W.e_strip), 1.0, 0.5))
			else:
				solid.append(_cube(q, L, body, float(W.e_body), 1.0, 0.5))
	# the crown: thrown off the head at the peak (never before it), ragged rings of sheet arcing out and down
	var cov: Array = W.crown_out_var
	var cuv: Array = W.crown_up_var
	for c in int(W.crown_rings):
		var a0 := rise + float(c) * float(W.crown_gap)
		var tc := (a - a0) / FPS
		if tc < 0.0:
			continue
		var n := int(W.crown_n)
		for k in n:
			if _h(k, c, sd + 41) < float(W.crown_skip):
				continue
			var ang := TAU * (float(k) + _h(k, c, sd + 42)) / float(n)
			var dir := Vector3(cos(ang), 0.0, sin(ang))
			var vo := float(W.crown_out_mps) * lerpf(float(cov[0]), float(cov[1]), _h(k, c, sd + 43))
			var vu := float(W.crown_up_mps) * lerpf(float(cuv[0]), float(cuv[1]), _h(k, c, sd + 44))
			var q := dir * (rc * float(tp[1]) + vo * tc) + Vector3.UP * (H + vu * tc - 0.5 * g * tc * tc)
			if q.y <= M * 0.5:
				continue
			var lead := _h(k, c, sd + 45) < float(W.crown_lead_p)
			solid.append(_cube(q.snapped(Vector3.ONE * M * 0.5), M, core if lead else body, float(W.e_crest) if lead else float(W.e_body), 0.0 if lead else 1.0, 0.5))
	# falling: every row the top has left breaks into droplets that arc out and down under g, and go out as they land
	if a > rise + hold:
		var dov: Array = W.drop_out_mps
		var duv: Array = W.drop_up_mps
		var every := int(W.drop_every)
		var land_f := float(W.drop_land_frames)
		for j in range(rows, peak_rows):
			var y0 := (float(j) + 0.5) * L
			var t0 := sqrt(2.0 * maxf(H - y0, 0.0) / g)
			var tj := (a - rise - hold) / FPS - t0
			if tj < 0.0:
				continue
			var r: float = row_r.call(j, peak_rows)
			var cnt := maxi(6, int(TAU * r / L))
			var ctr: Vector3 = row_c.call(j)
			for k in range(j % every, cnt, every):
				var ang := TAU * (float(k) + 0.5 * float(j % 2)) / float(cnt)
				var dir := Vector3(cos(ang), 0.0, sin(ang))
				var vo := lerpf(float(dov[0]), float(dov[1]), _h(k, j, sd + 61))
				var vy := lerpf(float(duv[0]), float(duv[1]), _h(k, j, sd + 62)) - g * t0
				var land := (vy + sqrt(vy * vy + 2.0 * g * maxf(y0 - M * 0.5, 0.0))) / g
				var tt := minf(tj, land)
				var q := ctr + dir * (r + vo * tt) + Vector3.UP * maxf(y0 + vy * tt - 0.5 * g * tt * tt, M * 0.5)
				var over := (tj - land) * FPS
				if over < 0.0:
					solid.append(_cube(q.snapped(Vector3.ONE * M * 0.5), M, body if k % 2 == 0 else pal.color("water", "accent"), float(W.e_body) if k % 2 == 0 else float(W.e_band), 1.0 if k % 2 == 0 else 0.0, 0.5))
				elif over < land_f:
					var fk := 1.0 - over / land_f
					glow.append(_cube(q.snapped(Vector3.ONE * M * 0.5), M, pal.color("water", "accent"), float(W.e_band) * fk * fk, 0.0))
	# the splash where the column lands: broken arcs along the floor, never a clean white rim
	var land := rise + hold + sqrt(2.0 * H / g) * FPS
	var ts := (a - land) / FPS
	var sps := float(W.splash_s)
	if ts >= 0.0 and ts < sps:
		var r := rc * float(tp[0]) + float(W.splash_mps) * ts
		var arcs := int(W.splash_arcs)
		var cnt := int(TAU * r / M)
		var fade := 1.0 - ts / sps
		var sv: Array = W.splash_var
		for k in cnt:
			var u := float(k) / float(cnt)
			var arc := int(floorf(u * float(arcs)))
			var within := fmod(u * float(arcs), 1.0)
			if within > float(W.splash_arc_frac) * float(arcs) * lerpf(float(sv[0]), float(sv[1]), _h(arc, 51, sd)):
				continue
			glow.append(_cube(Vector3(cos(TAU * u) * r, M * 0.5 + M * float(k % 2), sin(TAU * u) * r), M, pal.color("water", "accent"), float(W.e_splash) * fade * fade, 0.0))
	return {"solid": solid, "glow": glow}


## Earth: spikes of stone (critic fix: matter, never candles). Shaded blocks in the school's warm grey-brown (palette
## matter and accent), each column's top block lighter (the key light's top face), a darker ring of one row at the foot;
## 3 cells wide low, 2, then 1, heights varied +-30% (seeded): a heaving mass. Each rises one row a frame leaning out; its
## seams flash once (2 frames) as it stands, then it is stone only; it sinks back row by row.
static func _earth_d(p: Dictionary, S: Dictionary, pal: VfxPalette) -> Dictionary:
	var E := dict("rune.earth")
	var solid := []
	var a := float(S.a)
	var sd := int(S.seed)
	var R := float(p.R)
	var L := float(p.L)
	var rows_r: Array = E.rows
	var n := int(E.spikes)
	var shades := []
	for ref: Array in E.albedo:
		shades.append(pcol("earth", ref, pal))
	var base_c := pcol("earth", E.base, pal)
	var fl := floor_cols(String(p.get("floor", "")))
	if not fl.is_empty():
		# (fix round 8, the critic: sandy blocks on a slate floor read as wooden toys: the spikes are the floor's own stone torn up)
		base_c = fl[0]
		shades = fl.slice(1)
	var on_body := bool(p.get("on_body", false))
	var goff: Vector2 = p.get("glyph_off", Vector2.ZERO)   # (the glyph's centre from the burst's, in its frame: RuneTrap._trip)
	var seam := pal.color("earth", "core")
	var hv := float(E.h_var)
	var top_max := int(ceil(float(rows_r[1]) * (1.0 + hv)))
	var sink0 := float(top_max + n) + float(E.hold)
	var wa: Array = E.wide_at
	var sk: Array = E.seam_k
	for s in n:
		var centre := s == 0
		var ang := TAU * (float(s) + 0.5 * _h(s, 1, sd)) / float(maxi(n - 1, 1))
		var rk: Array = E.ring_k
		var rad := R * (float(rk[0]) * float(E.centre_r_k) if centre else lerpf(float(rk[0]), float(rk[1]), _h(s, 2, sd)))
		if on_body:
			# (round his feet, in metres, inside the glyph: never further out than its rim plus out_m; fix round 8)
			var bm: Array = E.body_ring_m
			rad = float(bm[0]) * float(E.centre_r_k) if centre else lerpf(float(bm[0]), float(bm[1]), _h(s, 2, sd))
			if Vector2(cos(ang) * rad - goff.x, sin(ang) * rad - goff.y).length() > R + float(E.out_m):
				continue
		var rows0 := float(rows_r[1]) if centre else lerpf(float(rows_r[0]), float(rows_r[1]), _h(s, 3, sd))
		var rows := maxi(2, int(round(rows0 * (1.0 + hv * (2.0 * _h(s, 9, sd) - 1.0)))))
		var ld: Array = E.lean_deg
		var lean := deg_to_rad(lerpf(float(ld[0]), float(ld[1]), _h(s, 4, sd)) * (float(E.centre_lean_k) if centre else 1.0))
		var out := Vector3(cos(ang), 0.0, sin(ang))
		var base := out * rad
		var now := mini(rows, int(floorf(a * float(E.rise_per_frame))) - s)
		if a >= sink0:
			now = mini(now, rows - int(floorf((a - sink0) / float(E.sink_every))))
		var full_at := float(rows + s)
		var flash := a >= full_at and a < full_at + float(E.flash_frames)
		for j in maxi(now, 0):
			var hf := float(j) / float(rows)
			var w := 3 if hf < float(wa[0]) else (2 if hf < float(wa[1]) else 1)
			var y := (float(j) + 0.5) * L
			var c0 := base + out * tan(lean) * y + Vector3.UP * y
			var top_row := j == now - 1
			for bx in w:
				for bz in w:
					var off := Vector3((float(bx) - float(w - 1) * 0.5) * L, 0.0, (float(bz) - float(w - 1) * 0.5) * L)
					var hh := _h(s * 64 + j, bx * 4 + bz, sd)
					var sz := L * float(E.block_fill) * (1.0 - float(E.jitter) * hh)
					if w == 1:
						sz *= lerpf(1.0, float(E.tip_k), clampf((hf - float(wa[1])) / maxf(1.0 - float(wa[1]), 0.001), 0.0, 1.0))   # (a point, not a flat tower)
					var c: Color = base_c if j == 0 else shades[int(hh * (float(shades.size()) - 0.001))]
					if top_row and j > 0:
						c = Color(minf(c.r * float(E.top_k), 1.0), minf(c.g * float(E.top_k), 1.0), minf(c.b * float(E.top_k), 1.0))
					solid.append(_cube(c0 + off, sz, c, 0.0, 1.0))
			if flash and w > 1 and j % int(E.seam_every) == int(E.seam_every) - 1:
				# (the eruption frame's hot flash: a glowing core seen through the gaps between the row's blocks, 2 frames only)
				solid.append(_cube(c0, L * float(sk[0] if w == 3 else sk[1]), seam, float(E.flash_e), 0.0))
	return {"solid": solid, "glow": []}


## Air: a gust that launches (critic fix: no closed helix of beads). Short broken streaks, one cell wide, each climbing
## its own spiral and drawn back along its own path (stretched along its velocity), the head brightest; faint (the air
## body at value_k: the faintest school), thinning away over the top and as the gust opens out. Glow only, no light.
static func _air_d(p: Dictionary, S: Dictionary, pal: VfxPalette) -> Dictionary:
	var A := dict("rune.air")
	var glow := []
	var a := float(S.a)
	var sd := int(S.seed)
	var R := float(p.R)
	var H := float(p.H)
	var M := float(p.M)
	var open := clampf((a - float(A.rise) - float(A.hold)) / float(A.out), 0.0, 1.0)
	var fade := (1.0 - open) * (1.0 - open)
	if fade <= 0.0:
		return {"solid": [], "glow": []}
	var col := pcol("air", ["body", float(A.value_k)], pal)
	var head_c := pcol("air", ["core", float(A.value_k)], pal)
	var nc: Array = A.streak_cells
	var rk: Array = A.streak_r_k
	var vr: Array = A.streak_rise_mps
	var wr: Array = A.streak_spin_rps
	var st: Array = A.streak_start
	var ftop := float(A.fade_top_m)
	for k in int(A.streaks):
		var t0 := lerpf(float(st[0]), float(st[1]), _h(k, 71, sd))
		var t := (a - t0) / FPS
		if t <= 0.0:
			continue
		var r := R * lerpf(float(rk[0]), float(rk[1]), _h(k, 72, sd))
		var vy := lerpf(float(vr[0]), float(vr[1]), _h(k, 73, sd))
		var w := TAU * lerpf(float(wr[0]), float(wr[1]), _h(k, 74, sd)) * (1.0 if k % 2 == 0 else -1.0)
		var a0 := TAU * _h(k, 75, sd)
		var cells := int(nc[0]) + int(_h(k, 76, sd) * float(int(nc[1]) - int(nc[0]) + 1) - 0.001)
		var speed := sqrt(vy * vy + w * w * r * r)
		var dt := M / maxf(speed, 0.01)
		for c in cells:
			var tc := t - float(c) * dt
			if tc < 0.0:
				break
			var y := vy * tc
			if y > H:
				continue
			var ang := a0 + w * tc
			var q := Vector3(cos(ang) * r, y, sin(ang) * r)
			var top_k := clampf((H - y) / ftop, 0.0, 1.0)
			var along := 1.0 - float(c) / float(maxi(cells, 1))
			var e := lerpf(float(A.e_tail), float(A.e_head), along) * fade * top_k
			if e <= 0.0:
				continue
			glow.append(_cube(q.snapped(Vector3.ONE * M * 0.5), M, head_c if c == 0 else col, e, 0.0))
	return {"solid": [], "glow": glow}


## Ice: a frost bloom that grips the feet. Faceted shards (two-tone, hard dark edge lines) grow out of the glyph a row every
## 2 frames, leaning out; rime creeps out over the floor in 0.12 m segments branching +-45 deg; a crust of ice closes round
## each gripped foot; star glints flash as each shard completes. Critic fix (it popped): at the end each shard breaks into
## 3-6 chunks (by rows) that tip out and fall under g, bounce once, glint on the break, and shrink out in quarter steps.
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
	var sh0 := float(life - int(I.shatter))
	var ts := (a - sh0) / FPS
	var shf := a - sh0
	var keep := _q4(clampf((float(life) - a) / float(I.shrink_frames), 0.0, 1.0)) if shf > 0.0 else 1.0
	if keep <= 0.0:
		return {"solid": [], "glow": []}
	var g := float(ProjectSettings.get_setting("physics/3d/default_gravity"))
	var light_c := pal.color("ice", "accent")
	var mid := pal.color("ice", "body")
	var dark := pal.color("ice", "matter")
	var edge := pal.color("ice", "edge")
	var glint := pal.color("ice", "core")
	var ef: Array = I.e_face
	var gm: Array = I.glint_m
	var rk_: float = float(I.row_k)
	var total := int(I.shards) + int(I.centre)
	var ch: Array = I.chunks
	var cov: Array = I.chunk_out_mps
	var cuv: Array = I.chunk_up_mps
	for s in total:
		var centre := s < int(I.centre)
		var ang := TAU * (float(s) + 0.5 * _h(s, 1, sd)) / float(int(I.centre) if centre else int(I.shards))
		var rk: Array = I.ring_k
		var rad := R * (float(I.centre_r_k) * _h(s, 2, sd) if centre else lerpf(float(rk[0]), float(rk[1]), _h(s, 3, sd)))
		var rr: Array = I.centre_rows if centre else I.rows
		var rows := int(lerpf(float(rr[0]), float(rr[1]), _h(s, 4, sd)))
		var ld: Array = I.lean_deg
		var lean := deg_to_rad(lerpf(float(ld[0]), float(ld[1]), _h(s, 5, sd)) * (float(I.centre_lean_k) if centre else 1.0))
		var out := Vector3(cos(ang), 0.0, sin(ang))
		var side := Vector3(-out.z, 0.0, out.x)
		var now := mini(rows, int(floorf(a / float(I.grow_every))) - s / 3)
		var nch := int(ch[0]) + int(_h(s, 6, sd) * float(int(ch[1]) - int(ch[0]) + 1) - 0.001)
		for j in maxi(now, 0):
			var hf := float(j) / float(rows)
			var w := 2 if hf < float(I.wide_at) else 1
			var y := (float(j) + 0.5) * L * rk_
			var c0 := out * (rad + tan(lean) * y) + Vector3.UP * y
			# (the break: this row's chunk tips out (the higher, the farther) and falls under g, bounces once at the floor)
			var shift := Vector3.ZERO
			if shf > 0.0:
				var cj := int(floorf(float(j) * float(nch) / float(rows)))
				var vo := lerpf(float(cov[0]), float(cov[1]), _h(s * 8 + cj, 31, sd)) * (0.5 + hf)
				var vu := lerpf(float(cuv[0]), float(cuv[1]), _h(s * 8 + cj, 32, sd))
				var dir := (out + side * (_h(s * 8 + cj, 33, sd) - 0.5)).normalized()
				var hc := L * rk_ * 0.5 * keep
				var h0 := maxf(y - hc, 0.0)
				var t_land := (vu + sqrt(vu * vu + 2.0 * g * h0)) / g
				var yy := y + vu * ts - 0.5 * g * ts * ts
				if ts >= t_land:
					var vb := (g * t_land - vu) * float(I.bounce)
					var tb := ts - t_land
					yy = hc + maxf(vb * tb - 0.5 * g * tb * tb, 0.0)
				shift = dir * vo * ts + Vector3.UP * (yy - y)
			for bx in w:
				for bz in w:
					var off := side * (float(bx) - float(w - 1) * 0.5) * L * rk_ + out * (float(bz) - float(w - 1) * 0.5) * L * rk_
					# (a crystal, not a column: narrowing to its point, its upper part the white rim)
					var rim := hf >= float(I.tip_rim_at)
					var ridge := (w == 2 and bx == bz) or rim
					var c := edge if ridge else (light_c if bz == 0 else (mid if bx == 0 else dark))
					var sz := L * rk_ * keep * (1.0 - float(I.shard_taper) * hf if w == 1 else 1.0)
					solid.append(_cube(c0 + off + shift, sz, c, float(I.e_edge) if ridge else (float(ef[0]) if bz == 0 else float(ef[1])), 0.0 if ridge else 1.0, 0.6))
			if shf >= 0.0 and shf < float(I.glint_break) and j % 3 == 1:
				solid.append(_cube(c0 + shift + out * L * rk_ * 0.6, M * float(gm[0]), glint, float(I.e_glint), 0.0))
			if j == rows - 1 and shf <= 0.0:
				var age := a - float(rows + s / 3) * float(I.grow_every)
				if age >= 0.0 and age < float(I.glint_frames) * 4.0:
					var gk := 1.0 - age / (float(I.glint_frames) * 4.0)
					var tipp := c0 + Vector3.UP * L * float(I.tip_up_k)
					glow.append(_cube(tipp, M * float(gm[0]), glint, float(I.e_glint) * gk * gk, 0.0))
					for d: Vector3 in [Vector3.UP, Vector3.DOWN, side, -side]:
						glow.append(_cube(tipp + d * M * float(gm[0]), M * float(gm[1]), glint, float(I.e_glint) * float(I.glint_side_k) * gk * gk, 0.0))
	# frost creep: stepped segments out over the floor, forking +-45 deg (one 0.12 m segment per 4 frames)
	var br := int(I.creep_branches)
	var segs := mini(int(I.creep_segs), int(floorf(a / float(I.creep_every))))
	for b in br:
		var ang := TAU * (float(b) + 0.5 * _h(b, 71, sd)) / float(br)
		var at := Vector3(cos(ang), 0.0, sin(ang)) * R * float(I.creep_r_k)
		var dir := Vector3(cos(ang), 0.0, sin(ang))
		for sg in segs:
			var turn := deg_to_rad(float(I.creep_fork_deg)) * (1.0 if _h(b, sg, sd + 72) < 0.5 else -1.0) * 0.5
			dir = dir.rotated(Vector3.UP, turn)
			var cnt := int(round(float(I.creep_seg_m) / M))
			for q in cnt:
				at += dir * M
				solid.append(_cube(Vector3(at.x, M * 0.25, at.z).snapped(Vector3(M, 1.0, M) * 0.5), M * keep, light_c, float(I.e_creep), 0.0))
			var twig := dir.rotated(Vector3.UP, deg_to_rad(float(I.creep_fork_deg)) * (1.0 if sg % 2 == 0 else -1.0))
			solid.append(_cube(Vector3(at.x, M * 0.25, at.z) + twig * M, M * keep, light_c, float(I.e_creep) * float(I.twig_e_k), 0.0))
	# the grip: a crust of ice closing round each foot in the radius, row by row
	for q: Vector3 in S.feet:
		var gr := int(ceil(float(I.grip_rows) * clampf(a / float(I.grip_grow), 0.0, 1.0)))
		var rg := float(I.grip_r_m)
		var cnt := maxi(8, int(TAU * rg / M))
		for j in gr:
			for k in cnt:
				var an := TAU * (float(k) + 0.5 * float(j % 2)) / float(cnt)
				var tap := 1.0 - float(I.grip_taper) * float(j)
				var pos := Vector3(q.x + cos(an) * rg * tap, M * (float(j) + 0.5), q.z + sin(an) * rg * tap)
				var top := j == gr - 1
				var c := edge if top else (light_c if k % int(I.grip_light_every) == 0 else mid)
				solid.append(_cube(pos, M * keep, c, float(I.e_edge) if top else float(ef[0]), 0.0 if top else 1.0, 0.7))
	return {"solid": solid, "glow": glow}


## Telekinesis: a lens that lifts. A closed violet rim (a near-white voxel every 3rd) round a dark warped heart opens on the
## floor, then rises with the floor's stones orbiting under it (each with a violet underglow), hangs, and lets them drop.
## Critic fix (its rings drew a hit area twice the real one): the floor ripples run out at 3 m/s and stop AT the trigger
## radius; one faint shockwave goes on to 1.25 x R and is gone before the lift ends.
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
	var end_k := _q4(clampf((life - a) / float(T.end_frames), 0.0, 1.0))
	var stone := pcol("telekinesis", T.pebble, pal)
	var stone2 := pcol("telekinesis", T.pebble_alt, pal)
	var ov: Array = T.pebble_orbit_var
	var prv: Array = T.pebble_r
	var phv: Array = T.pebble_h
	var psv: Array = T.pebble_sz
	for k in int(T.pebbles):
		var an := TAU * _h(k, 81, sd) + orbit * lerpf(float(ov[0]), float(ov[1]), _h(k, 82, sd))
		var pr := R * float(T.pebble_r_k) * lerpf(float(prv[0]), float(prv[1]), _h(k, 83, sd))
		var hy := y * lerpf(float(phv[0]), float(phv[1]), _h(k, 84, sd))   # (they drop with the lens: lens_y falls under gravity's ease)
		var sz := M * lerpf(float(psv[0]), float(psv[1]), _h(k, 85, sd)) * end_k
		if sz <= 0.001:
			continue
		var q := Vector3(cos(an) * pr, hy + sz * 0.5, sin(an) * pr)
		solid.append(_cube(q, sz, stone if k % 2 == 0 else stone2, 0.0, 1.0))
		if hy > M:
			glow.append(_cube(q - Vector3.UP * sz * float(T.under_k), sz * float(T.under_k), pal.color("telekinesis", "body"), float(T.e_under) * (1.0 - gone), 0.0))
	# the ripples, out along the floor at a constant 3 m/s (bible 2.2), dashed so they read as rings, not a disc: they stop
	# at the trigger radius (the hit area is the aim circle's, bible 4.5); a single faint shockwave to shock_k x R
	var sp := VfxData.f("vfx.distort.ripple_speed_mps")
	var r0 := R * float(T.rim_k) * float(T.r0_k)
	# The lens follows the victim. The floor boundary stays on the
	# original seal even if a single foot tripped it at the edge.
	var offset: Vector2 = p.get("glyph_off", Vector2.ZERO)
	var centre := Vector3(offset.x, 0.0, offset.y)
	var reach_f := (R - r0) / sp * FPS
	var lift_end := float(T.open) + float(T.rise)
	for r in int(T.ripples) + 1:
		var shock := r == int(T.ripples)
		var a0 := float(T.open) + float(r) * float(T.ripple_gap)
		var age := a - a0
		var end := reach_f
		var rad := r0 + sp * age / FPS
		var ek := 1.0
		if shock:
			# (the shockwave: the last ring goes on past R to shock_k x R at a third of the energy, gone before the lift ends)
			end = (R * float(T.shock_k) - r0) / sp * FPS
			end = minf(end, lift_end - a0)
			ek = float(T.shock_e_k) if rad > R else 1.0
		if age < 0.0 or age > end:
			continue
		rad = minf(rad, R * (float(T.shock_k) if shock else 1.0))
		var n := int(TAU * rad / M)
		var fk := 1.0 - age / maxf(end, 1.0)
		for k in n:
			if k % int(T.ripple_every) != 0:
				continue
			var an := TAU * float(k) / float(n)
			glow.append(_cube(centre + Vector3(cos(an) * rad, M * 0.4, sin(an) * rad), M, pal.color("telekinesis", "body"), float(T.e_ripple) * ek * fk * fk, 0.0))
	return {"solid": solid, "glow": glow}
