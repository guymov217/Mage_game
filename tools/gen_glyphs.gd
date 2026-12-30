extends SceneTree
## Builds data/glyphs.json (the recognizer's templates) from the parametric shapes in GlyphShapes.
##   godot --headless --path . --script res://tools/gen_glyphs.gd [-- --per 12 --seed 7]
## Deterministic: a seeded RandomNumberGenerator picks each template's proportions. Template 0 of every symbol is the
## canonical drawing (zero variation) in the canonical drawing order; the others vary proportions, corner rounding,
## aspect, shear and rotation (VAR_RANGE .. SHEAR below), always one stroke and always in the canonical order (the order is what
## polarity is measured against; $Q itself ignores it).
##
## Per symbol it records:
##   closed            the stroke ends where it began (start-point shifts are free; order is compared cyclically)
##   mirror            "symmetric": the mirror image is the same shape (a mirrored drawing just has the opposite winding)
##                     "polarity":  the mirror image is the same symbol with Polarity.MIRRORED (asymmetric glyphs)
##                     "alternate": the mirror image is the same symbol, NORMAL (only the one-stroke connector moved:
##                                  X (an anchor), two_bars (stairs: they go up as well as down), Y, plus, T); mirrored copies are added as ordinary templates
##   winding           the canonical winding: +1 / -1, measured by winding_by:
##                     "turn" total signed turning (+ = clockwise on screen), "area" signed area closed by the chord
##                     (+ = clockwise), "lr" left to right = +1, "tb" top to bottom = +1, "first" first move rightward = +1

const OUT := "res://data/glyphs.json"
const PATH_POINTS := 64
const POLARITY := ["wave", "spiral", "Z", "C", "crescent", "barb", "S", "less_than", "question", "three_arcs", "three_loops"]
const ALTERNATE := ["X", "two_bars", "Y", "plus", "T"]
## How far the templates spread around the canonical shape (template shapes, not gameplay numbers). Players draw
## wider than the parametric ranges: an M with upright or splayed legs, a spiral of 1.7 to 3 turns, rotated by
## +-12 deg, stretched and sheared. An independent hand model (tests/casting/verify_recognizer_suite.gd) showed the
## narrower first set (+-0.9 of the ranges, +-8 deg, aspect 0.84..1.16, no shear, 12 random templates) missed 10-25% of
## honest M / square / spiral / C drawings. The templates are chosen from a pool of POOL random variations by
## farthest-point selection, so they cover the range evenly.
const PER_DEFAULT := 20
const VAR_RANGE := 1.3        ## shape parameters drawn from [-VAR_RANGE, VAR_RANGE] (1 = the parametric range)
const ROT_DEG := 12.0
const ASPECT_LOG := 0.25      ## aspect = exp(uniform(-ASPECT_LOG, ASPECT_LOG))
const SHEAR := 0.12
const ROUND_MAX := 0.6
const POOL := 120             ## variations generated per symbol; PER_DEFAULT of them are kept (farthest-point)


func _init() -> void:
	var per := PER_DEFAULT
	var pool_n := POOL
	var seed_v := 7
	var args := OS.get_cmdline_user_args()
	for k in args.size():
		if args[k] == "--per" and k + 1 < args.size():
			per = int(args[k + 1])
		if args[k] == "--pool" and k + 1 < args.size():
			pool_n = int(args[k + 1])
		if args[k] == "--seed" and k + 1 < args.size():
			seed_v = int(args[k + 1])
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var school_of := _schools()
	var symbols: Dictionary = {}
	var lines: Array[String] = []
	for sym: String in GlyphShapes.generation_order():   # earlier symbols first, so an added one leaves their templates as they were
		# a pool of POOL variations (pool[0] = the canonical drawing), then farthest-point selection: each next template is
		# the pool member the templates chosen so far match worst ($Q distance), so the set covers the pool evenly
		# instead of leaving the holes a plain random draw leaves
		var pool: Array = []
		var legacy_pool: Array = []
		for t in maxi(per, pool_n):
			var v := [0.0, 0.0, 0.0, 0.0]
			var style := {"round": 0.0, "overshoot": 0.0}
			var rot := 0.0
			var aspect := 1.0
			var shear := 0.0
			if t > 0:
				v = [rng.randf_range(-VAR_RANGE, VAR_RANGE), rng.randf_range(-VAR_RANGE, VAR_RANGE),
					rng.randf_range(-VAR_RANGE, VAR_RANGE), rng.randf_range(-VAR_RANGE, VAR_RANGE)]
				style = {"round": rng.randf_range(0.0, ROUND_MAX), "overshoot": 0.0}
				rot = rng.randf_range(-ROT_DEG, ROT_DEG)
				aspect = exp(rng.randf_range(-ASPECT_LOG, ASPECT_LOG))
				shear = rng.randf_range(-SHEAR, SHEAR)
			var pts := GlyphShapes.build(sym, v, style)
			pts = _affine(pts, rot, aspect, shear)
			pool.append(_unit(QPointRecognizer.resample(pts, PATH_POINTS)))
			# Reuse the same variations without consuming RNG from any other glyph.
			if sym in GlyphShapes.SINGLE_PASS:
				var old := _affine(GlyphShapes.build(sym, v, style, true), rot, aspect, shear)
				legacy_pool.append(_unit(QPointRecognizer.resample(old, PATH_POINTS)))
		var tmpls: Array = []
		for idx: int in _farthest_points(pool, per):
			tmpls.append(_pack(pool[idx]))
		var canon := GlyphShapes.build(sym)
		var unit := _unit(canon)
		var closed := unit[0].distance_to(unit[unit.size() - 1]) < 0.12
		var wnd := _winding(unit)
		var mirror := "symmetric"
		if POLARITY.has(sym):
			mirror = "polarity"
		elif ALTERNATE.has(sym):
			mirror = "alternate"
		symbols[sym] = {"school": school_of.get(sym, ""), "launch": GlyphShapes.LAUNCH.has(sym), "closed": closed,
			"mirror": mirror, "winding": wnd[0], "winding_by": wnd[1], "templates": tmpls}
		if not legacy_pool.is_empty():
			var old_templates: Array = []
			for idx: int in _farthest_points(legacy_pool, per):
				old_templates.append(_pack(legacy_pool[idx]))
			symbols[sym]["legacy_templates"] = old_templates
		lines.append("%-12s school=%-12s closed=%-5s mirror=%-9s winding=%+d by %s" % [sym, school_of.get(sym, "?"), str(closed),
			mirror, wnd[0], wnd[1]])
	var doc := {
		"_about": "Recognizer templates ($Q point clouds), one entry per symbol of data/schools.json. GENERATED by tools/gen_glyphs.gd from the parametric shapes in scripts/casting/recognizer/glyph_shapes.gd: edit those and re-run, do not hand-edit. templates: flat [x0,y0,x1,y1,...] in a unit box, y down, %d points along the stroke in the canonical drawing order; templates[0] is the canonical drawing. closed / mirror / winding / winding_by: see the header of tools/gen_glyphs.gd. Doc: 'איך מזהים סמל: החלטה טכנית' (5 to 10 templates per symbol), 'פרמטרי התנועה' (כיוון הסמל)." % PATH_POINTS,
		"points_per_template": PATH_POINTS,
		"templates_per_symbol": per,
		"seed": seed_v,
		"symbols": symbols,
	}
	var f := FileAccess.open(OUT, FileAccess.WRITE)
	f.store_string(_format(doc))
	f.close()
	for l in lines:
		print(l)
	print("wrote %s: %d symbols x %d templates" % [OUT, symbols.size(), per])
	quit()


## Farthest-point selection with the $Q distance: start from the canonical drawing (index 0), then repeatedly add the
## pool member whose best match among the chosen templates is the worst. Returns `count` pool indices.
func _farthest_points(pool: Array, count: int) -> Array:
	var q := QPointRecognizer.new()
	var clouds: Array = []
	for pts: PackedVector2Array in pool:
		clouds.append(QPointRecognizer.make_cloud(pts, true))
	var chosen: Array = [0]
	var near := PackedFloat32Array()
	near.resize(pool.size())
	for i in pool.size():
		near[i] = INF
	while chosen.size() < mini(count, pool.size()):
		var last: QPointRecognizer.Cloud = clouds[chosen[chosen.size() - 1]]
		var bi := -1
		var bd := -1.0
		for i in pool.size():
			if near[i] > 0.0:
				# both ways: a template covers a drawing when either matches the other closely
				var c: QPointRecognizer.Cloud = clouds[i]
				var d := minf(q.cloud_match(c, last, near[i]), q.cloud_match(last, c, near[i]))
				near[i] = minf(near[i], d)
			if near[i] > bd and not chosen.has(i):
				bd = near[i]
				bi = i
		near[bi] = 0.0
		chosen.append(bi)
	return chosen


func _schools() -> Dictionary:
	var f := FileAccess.open("res://data/schools.json", FileAccess.READ)
	var d: Dictionary = JSON.parse_string(f.get_as_text())
	var out := {}
	for s: Dictionary in d["schools"]:
		out[s["symbol"]] = s["id"]
	return out


func _affine(pts: PackedVector2Array, rot_deg: float, aspect: float, shear: float = 0.0) -> PackedVector2Array:
	var c := Vector2.ZERO
	for p in pts:
		c += p
	c /= float(maxi(1, pts.size()))
	var out := PackedVector2Array()
	for p in pts:
		var q := (p - c)
		q = Vector2(q.x * aspect + shear * q.y, q.y / aspect).rotated(deg_to_rad(rot_deg))
		out.append(q + c)
	return out


## Fit into the unit box by the larger side (aspect kept), top-left at 0.
func _unit(pts: PackedVector2Array) -> PackedVector2Array:
	var mn := Vector2(INF, INF)
	var mx := Vector2(-INF, -INF)
	for p in pts:
		mn = Vector2(minf(mn.x, p.x), minf(mn.y, p.y))
		mx = Vector2(maxf(mx.x, p.x), maxf(mx.y, p.y))
	var side := maxf(mx.x - mn.x, mx.y - mn.y)
	var out := PackedVector2Array()
	for p in pts:
		out.append((p - mn) / side)
	return out


func _pack(pts: PackedVector2Array) -> Array:
	var a: Array = []
	for p in pts:
		a.append(snappedf(p.x, 0.001))
		a.append(snappedf(p.y, 0.001))
	return a


func _winding(unit: PackedVector2Array) -> Array:
	var turn := GlyphShapes.turning_deg(unit, 0.01)
	if absf(turn) >= 150.0:
		return [1 if turn > 0.0 else -1, "turn"]
	var area := GlyphShapes.signed_area(unit)
	if absf(area) >= 0.1:
		return [1 if area > 0.0 else -1, "area"]
	var d := unit[unit.size() - 1] - unit[0]
	if absf(d.x) >= 0.3:
		return [1 if d.x > 0.0 else -1, "lr"]
	if absf(d.y) >= 0.3:
		return [1 if d.y > 0.0 else -1, "tb"]
	var k := mini(unit.size() - 1, maxi(1, unit.size() / 8))
	return [1 if unit[k].x >= unit[0].x else -1, "first"]


func _format(doc: Dictionary) -> String:
	var s := "{\n"
	for key in ["_about", "points_per_template", "templates_per_symbol", "seed"]:
		s += "  %s: %s,\n" % [JSON.stringify(key), JSON.stringify(doc[key])]
	s += "  \"symbols\": {\n"
	var syms: Dictionary = doc["symbols"]
	var keys := syms.keys()
	for i in keys.size():
		var e: Dictionary = syms[keys[i]]
		s += "    %s: {\"school\": %s, \"launch\": %s, \"closed\": %s, \"mirror\": %s, \"winding\": %d, \"winding_by\": %s, \"templates\": [\n" % [
			JSON.stringify(keys[i]), JSON.stringify(e["school"]), JSON.stringify(e["launch"]), JSON.stringify(e["closed"]),
			JSON.stringify(e["mirror"]), e["winding"], JSON.stringify(e["winding_by"])]
		var t: Array = e["templates"]
		for j in t.size():
			s += "      " + JSON.stringify(t[j]) + ("," if j < t.size() - 1 else "") + "\n"
		if e.has("legacy_templates"):
			s += "    ], \"legacy_templates\": [\n"
			var previous: Array = e.legacy_templates
			for j in previous.size():
				s += "      " + JSON.stringify(previous[j]) + ("," if j+1 < previous.size() else "") + "\n"
		s += "    ]}" + ("," if i < keys.size() - 1 else "") + "\n"
	s += "  }\n}\n"
	return s
