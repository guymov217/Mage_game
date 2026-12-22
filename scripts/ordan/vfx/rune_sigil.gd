class_name RuneSigil
extends Node3D
## A waiting rune's floor mark (docs/style/rune_sigils.md; Guy, 20 Dec: "the runes' floor mark is too simple"): a carved,
## layered seal per school, never a thin ring with a small glyph. Four layers (2): the OUTER BAND (two bounding cuts with the
## school's own micro-script between them; its outer cut is the trigger radius), the SCHOOL GEOMETRY (one figure per school),
## the FOCAL GLYPH (the drawn symbol, deepest cut, the only line allowed to reach `core`), and MATTER (the element acting on
## the seal: embers, water, stone teeth, dust, frost, lifted chips, steel slats), with real stepped relief: the cut is a
## height map on the sigil grid (vfx.voxel_m S, 2.5 cm) drawn with stepped parallax and a moon-lit wall (2.1), and every
## school has raised parts and an above-floor tell (2.4.1) as voxels.
##   carve    inside out: the focal glyph, the geometry outward, the band racing round from the aim; white-hot, cooling;
##            the matter arrives over the 30-frame settle (3.1)
##   wait     the inlay breathes on 8 levels; one chase runs round (or along) each sigil; the school's own idle (3.2)
##   warn     the layers light centre-out (focal, geometry, band) and the matter flinches; it gathers toward the foot (3.3)
##   burst    the seal breaks: the band's script lifts as a ring (one ribbon draw + at most 90 letter-voxels), the inlay drains (3.4)
##   scar     the dead relief stays rune.aftermath_s with the school's residue, then fades (3.5)
## Cost (2.5): 0 lights; the plate (1 draw: one ShaderMaterial over cached cell textures, nothing painted per spawn or per
## frame) and one VoxelShape (matter + energy: 2 draws) whose MultiMesh buffers are allocated once and rewritten in place
## at rune.sigil.grid.fps_step; telekinesis +1 (its floating ring), the crescendo +1 (the ribbon). The cell model and its
## textures are cached per (school, size, variant). Far LOD (4.1): a pre-filtered far texture with widened lines blends in
## from near_m, the matter drops past matter_cut_m except the above-floor tell, drawn at L.
## Local frame (as RuneFx's): origin the floor at the centre, Y up, -Z the caster's flat aim, +X the side ends (4.0).
## Deterministic: every pick is a hash of (seed, index, step). Every number: data/vfx_rune.json "rune.sigil.*".

const SHADER := "res://art/shaders/vfx/rune_sigil.gdshader"
const SHADER_ADD := "res://art/shaders/vfx/rune_sigil_add.gdshader"
const Ground := preload("res://scripts/ordan/vfx/ground_signature.gd")
# The seven individually illustrated plates keep their existing material.
const SCHOOLS := ["fire", "water", "earth", "air", "ice", "telekinesis", "blades"]
const RUNES := "res://data/runes.json"
const BAND := 1
const SCRIPT := 2
const GEOM := 3
const FOCAL := 4
const SPINE := 5
const CHANNEL := 6
const CODE_K := 32.0                # a layer code / depth step is stored x 32 in a byte
const NO_U := 1.0                   # the chase coordinate of a cell no chase runs over
const PHASES := {"idle": 0, "carve": 1, "wait": 2, "warn": 3, "burst": 4, "scar": 5, "expire": 6, "done": 7}

static var _runes := {}
static var _models := {}            # "school|size|variant" -> model
static var _sh: Shader = null
static var _sh_add: Shader = null

var school := "fire"
var size := 1
var R := 1.0
var seed := 0
var perfect := false
var charge := 1.0
var low := false
var dim := 1.0                      # overlap dimming (bible 6.10): the motes and chase only; band and focal never dim
var M: Dictionary = {}
var root: Node3D = null             # the sigil's own pivot (the warning beat gathers it toward the foot)
var plate: MeshInstance3D = null
var mat: ShaderMaterial = null
var ribbon: MeshInstance3D = null
var rmat: ShaderMaterial = null
var ring: MeshInstance3D = null     # telekinesis: the floating ring
var vox: VoxelShape = null
var phase := "idle"                 # idle | carve | wait | warn | burst | scar | expire | done
var clock := 0.0                    # seconds in the current phase
var carve_f := 0.0                  # 60-fps frames since the strike
var wait_t := 0.0
var warn_u := -1.0
var burst_f := 0.0
var scar_t := 0.0
var life_s := 10.0
var glow_s := 0.0
var energy_now := 0.0               # the inlay's emission this frame (tests read it)
var far := false
var eye_dist := 0.0
var foot := Vector3.ZERO            # the trip foot (local), the warning gathers toward it
var self_free := false              # once the owner has let go it lives out its scar and frees itself
var holes: Array = []
var wait_life := -1.0               # the rune's own wait (s); the breath quickens over its last rune.look.last_s
var _step := -1
var _cap := 0
var relief: Ground
var _nm := 0
var _ne := 0
var _drain := 0.0
var _peak_vox := {"carve": 0, "wait": 0, "burst": 0, "scar": 0}


# ------------------------------------------------------------------------------------------------ data

static func d(key: String) -> Dictionary:
	return RuneFx.dict("rune.sigil." + key)


static func pal_col(sc: String, role: String, pal: VfxPalette = null) -> Color:
	if pal == null:
		pal = VfxPalette.get_default()
	# The carved steel keeps its own values even when another form
	# registers a brighter projectile palette for the same school.
	if sc == "blades":
		var steel := d("blades_palette")
		if steel.has(role):
			return Color.html(String(steel[role]))
	if sc not in SCHOOLS and sc in Ground.COLORS:
		return Color(Ground.COLORS[sc][1 if role == "core" else 0])
	return pal.color(sc, role)


static func scol(key: String) -> Color:
	return Color.html(String(d("colors")[key]))


static func _h(a: int, b: int, c: int) -> float:
	return RuneFx._h(a, b, c)


static func _k(c: Color, k: float) -> Color:
	return Color(c.r * k, c.g * k, c.b * k, c.a)


## The trigger radius the sigil's outer cut follows: the rune's own (RuneTrap.radius_of: spell.radius_m.rune x size x the
## school's radius_scale, DESIGN rule 6). Read from the same data here, so the look never pulls in the game's mechanics
## (the pure suites have no autoloads); test_ordan_runes checks the two agree.
static func radius(sc: String, sz: int) -> float:
	if _runes.is_empty():
		var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(RUNES))
		_runes = v if v is Dictionary else {"runes": {}}
	var row: Dictionary = (_runes.get("runes", {}) as Dictionary).get(sc, {})
	return Tuning.f("spell.radius_m.rune") * float(Tuning.arr("spell.size_radius")[clampi(sz, 0, 2)]) * float(row.get("radius_scale", 1.0))


## The rune's look numbers (tuning rune.look: the tell's shrink, the last seconds' quickening; look()).
static func look() -> Dictionary:
	return Tuning.value("rune.look")


# ------------------------------------------------------------------------------------------------ the cell model (cached)

## The sigil's cells for a school and size: the textures (alb, emi, dat, far, scar albedo and glow), the raised relief, the
## script's cells (the crescendo samples them), the cells by layer (tests), the grid. Built once per (school, size, variant).
static func model(sc: String, sz: int, variant := 0) -> Dictionary:
	# One cached plate per academy school and size, shared by every payload.
	if sc not in SCHOOLS:
		variant = 0
	var key := "%s|%d|%d" % [sc, sz, variant]
	if _models.has(key):
		return _models[key]
	var cv := Canvas.new()
	cv.setup(sc, sz, variant)
	match sc:
		"fire":
			_fire(cv)
		"water":
			_water(cv)
		"earth":
			_earth(cv)
		"air":
			_air(cv)
		"ice":
			_ice(cv)
		"telekinesis":
			_tk(cv)
		"blades":
			_blades(cv)
		_:
			_academy(cv)
	if sc in ["fire", "water", "air", "ice"]:
		_focal(cv)
	var m := cv.finish()
	_models[key] = m
	return m


## The school symbol is the same stroke the player learnt. The engraved
## nibs point inward for traps that drag, out for expulsive strikes.
static func _academy(cv: Canvas) -> void:
	var body := pal_col(cv.sc, "body")
	var edge := pal_col(cv.sc, "core")
	_band(cv, _k(body.lerp(edge, 0.45), cv.rank("band")), _k(edge, cv.rank("script")))
	var inward := cv.sc in ["lightning", "metal", "shadow", "gravity", "nature", "space", "blood"]
	var n := 4 + 2 * cv.size
	var outer := cv.bi - 0.75
	var inner := lerpf(cv.fr, outer, 0.37)
	for i in n:
		var a := float(i) * 360.0 / float(n)
		var r0 := outer if inward else inner
		var r1 := inner if inward else outer
		var tip := PackedVector2Array([_pt(a-10.0, r0), _pt(a, r1), _pt(a+10.0, r0)])
		cv.stroke(tip, float(cv.cut), float(cv.inl), GEOM, cv.dep, _k(body, cv.rank("geometry")),
			_k(edge, cv.rank("geometry")), 0.33, 0.67, -1.0, -1.0, true)
	_focal(cv)


## The focal glyph (layer 3): the school's symbol as drawn (data/glyphs.json templates[0]), the deepest cut, a `core` spine
## inside its focal colour.
static func _focal(cv: Canvas, scale_k := 1.0, rank := 1.0) -> void:
	var pts := RuneFx.template(cv.sc)
	if pts.size() < 2:
		return
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for q: Vector2 in pts:
		lo = Vector2(minf(lo.x, q.x), minf(lo.y, q.y))
		hi = Vector2(maxf(hi.x, q.x), maxf(hi.y, q.y))
	var s := 2.0 * cv.fr * scale_k / maxf(maxf(hi.x - lo.x, hi.y - lo.y), 0.001)
	var mid := (lo + hi) * 0.5
	var path := PackedVector2Array()
	for q: Vector2 in pts:
		path.append((q - mid) * s)
	var body := pal_col(cv.sc, cv.focal_role(), null)
	var core := pal_col(cv.sc, "core", null)
	var cr := cv.rank("focal") * rank
	var cut := float(cv.cut + 1)
	var inl := float(cv.inl + 1)
	if cv.air:
		# (air: a thin pale cut, no glow: CLAUDE.md)
		cv.stroke(path, float(cv.cut), 0.0, FOCAL, cv.fdep, Color(), Color(), 0.0, 0.33, -1.0, -1.0, false, false, body)
		return
	cv.stroke(path, cut, inl, FOCAL, cv.fdep, _k(body, cr), _k(body, cr), 0.0, 0.33, -1.0, -1.0, true)
	cv.stroke(path, 1.0, 1.0, SPINE, cv.fdep, _k(core, cv.rank("spine") * rank), _k(core, cv.rank("spine") * rank), 0.0, 0.33, -1.0, -1.0, true)


## The common outer band (layer 1): the outer bounding cut on the trigger radius, the inner one, and the script between.
## shape: "circle" | "hex" (ice) ; arcs: [[centre deg, half width deg], ...] (air: open) or [] ; script_bottom_only: earth.
static func _band(cv: Canvas, col: Color, script_col: Color, shape := "circle", arcs: Array = [], fill_cut := false, r_top := -1.0) -> void:
	var Rc := cv.Rc if r_top < 0.0 else r_top
	var cut := float(cv.cut)
	var inl := float(cv.inl)
	var B := d("band")
	var rows := int((B.rows as Array)[cv.size])
	var lw := int((B.letter as Array)[0])
	var lh := int((B.letter as Array)[1])
	var pitch0 := float(lw + int(B.gap))
	var s_out := Rc - cut - float(B.margin)
	var CA := d("carve")
	var ba: Array = CA.band
	var bursts := float(CA.bursts)
	var ext := int(ceil(Rc)) + 1
	for j in range(-ext, ext + 1):
		for i in range(-ext, ext + 1):
			var r := cv.metric(float(i), float(j), shape)
			if r > Rc or r < cv.bi:
				continue
			var psi := atan2(float(i), -float(j))
			var arc_u := -1.0
			if not arcs.is_empty():
				arc_u = _arc_at(psi, arcs)
				if arc_u < 0.0:
					continue
			var t := float(ba[0]) + (float(ba[1]) - float(ba[0])) * (absf(psi) / PI if arc_u < 0.0 else arc_u)
			var u := fposmod(psi / TAU, 1.0)
			var outer := r >= Rc - cut
			var inner := r <= cv.bi + cut
			if outer or inner:
				# Open short staggered seams in the bevels. Leave the letters
				# intact and the outermost cut at the true trigger radius.
				if arcs.is_empty() and fposmod(u * 12.0 + (0.0 if outer else 0.5), 1.0) > 0.74:
					# The mind-hand prison is closed even between the lights.
					# Its dark, unlit cut sets it apart from the open air rune.
					if cv.sc == "telekinesis":
						cv.mark(i, j, BAND, cv.dep, t, u, false, Color())
					continue
				var c0 := (Rc - cut * 0.5) if outer else (cv.bi + cut * 0.5)
				var lit := absf(r - c0) <= inl * 0.5 + 0.01
				cv.mark(i, j, BAND, cv.dep, t, u, lit, col)
				continue
			if fill_cut:
				cv.mark(i, j, BAND, cv.dep + 1, t, u, false, Color())
			# the script rows: letters standing on the circle (polar cells, upright to the band)
			var rr := s_out - r
			if rr < 0.0:
				continue
			var row := int(floor(rr / float(lh + int(B.row_gap))))
			var in_row := rr - float(row) * float(lh + int(B.row_gap))
			if row >= rows or in_row >= float(lh):
				continue
			var r_mid := s_out - float(row) * float(lh + int(B.row_gap)) - float(lh) * 0.5
			var count := maxi(6, int(floor(TAU * r_mid / pitch0)))
			var pitch := TAU * r_mid / float(count)
			var s := fposmod(psi, TAU) * r_mid
			var k := int(floor(s / pitch))
			var col_i := int(floor(s - float(k) * pitch))
			if col_i >= lw:
				continue
			var letter: int = cv.order[(k + row * 5) % cv.order.size()]
			var bits: int = cv.alphabet[letter]
			var bit := int(in_row) * lw + col_i
			if (bits >> bit) & 1 == 0:
				continue
			var ts := float(ba[0]) + (float(ba[1]) - float(ba[0])) * ceilf((absf(psi) / PI if arc_u < 0.0 else arc_u) * bursts) / bursts
			cv.mark(i, j, SCRIPT, cv.dep + (1 if fill_cut else 0), ts, u, true, script_col)
			cv.script_cells.append(Vector2i(i, j))


## Where psi falls on one of `arcs` ([centre deg, half deg]): its fraction along the arc (0 at its start), or -1.
static func _arc_at(psi: float, arcs: Array) -> float:
	for a: Array in arcs:
		var c := deg_to_rad(float(a[0]))
		var hw := deg_to_rad(float(a[1]))
		var dd := wrapf(psi - c, -PI, PI)
		if absf(dd) <= hw:
			return (dd + hw) / (2.0 * hw)
	return -1.0


static func _pt(psi_deg: float, r: float) -> Vector2:
	var p := deg_to_rad(psi_deg)
	return Vector2(sin(p) * r, -cos(p) * r)


static func _poly(n: int, r: float, rot_deg: float, closed := true) -> PackedVector2Array:
	var out := PackedVector2Array()
	for k in n + (1 if closed else 0):
		out.append(_pt(rot_deg + 360.0 * float(k % n) / float(n), r))
	return out


# ------------------------------------------------------------------------------------------------ the seven sigils (6.1-6.7)

## 6.1 Fire, the crown of tongues: the up-pointing triangle (apex on the aim), six forked flame licks, embers in the cuts,
## a fan of soot licking straight out from the band.
static func _fire(cv: Canvas) -> void:
	var I: Dictionary = d("idle").fire
	var pal := VfxPalette.get_default()
	var edge := pal.color("fire", "edge")
	var body := pal.color("fire", "body")
	var acc := pal.color("fire", "accent")
	_band(cv, _k(edge, cv.rank("band") * 1.4), _k(body, cv.rank("script")))
	var gr := cv.bi - 2.0
	var tri := _poly(3, gr, 0.0)
	cv.stroke(tri, float(cv.cut), float(cv.inl), GEOM, cv.dep, _k(body, cv.rank("geometry")), _k(body, cv.rank("geometry")), 0.33, 0.67, -1.0, -1.0, true, true)
	var n := int(I.tongues)
	for k in n:
		var a0 := 30.0 + 360.0 * float(k) / float(n)
		var path := PackedVector2Array()
		var r0 := cv.fr * 0.75
		var r1 := gr - 2.0
		var m := 10
		for s in m + 1:
			var u := float(s) / float(m)
			var rr := lerpf(r0, r1, u)
			var off := 1.6 * sin(TAU * u * 1.25) * (1.0 - u * 0.4)
			var base := _pt(a0, rr)
			var tang := _pt(a0 + 90.0, 1.0)
			path.append(base + tang * off)
		cv.stroke(path, float(cv.cut) + 2.0, float(cv.cut) - 0.5, GEOM, cv.dep, Color(), Color(), 0.33, 0.6, float(k) / float(n), float(k + 1) / float(n), false)
		cv.stroke(path, float(cv.inl) + 1.0, float(cv.inl), GEOM, cv.dep, _k(body, cv.rank("geometry")), _k(acc, cv.rank("geometry")), 0.33, 0.6, float(k) / float(n), float(k + 1) / float(n), true)
		# (forked at the tip: two prongs, never a single sickle; critic fix 9)
		var tip := path[path.size() - 1]
		for sg: float in [-1.0, 1.0]:
			var prong := PackedVector2Array([tip, tip + _pt(a0 + sg * 28.0, 4.0)])
			cv.stroke(prong, float(cv.cut), float(cv.inl), GEOM, cv.dep, _k(acc, cv.rank("geometry")), _k(acc, cv.rank("geometry")), 0.6, 0.67, float(k + 1) / float(n) - 0.01, float(k + 1) / float(n) - 0.01, true)
	if cv.size >= 1:
		cv.ring_line(gr * 0.5, float(cv.cut) - 1.0, float(cv.inl), GEOM, cv.dep, _k(edge, cv.rank("geometry")), 0.4)
	if cv.size >= 2:
		for k in n:
			var a := 360.0 * float(k) / float(n)
			cv.stroke(PackedVector2Array([_pt(a, cv.Rc + 2.0), _pt(a, cv.Rc + 6.0)]), float(cv.cut), float(cv.inl), GEOM, cv.dep, _k(acc, cv.rank("geometry")), _k(acc, cv.rank("geometry")), 0.9, 1.0, -1.0, -1.0, true)
	# the soot: 9 radial, forked, flame-shaped scorches straight out of the band (no pinwheel)
	var soot := scol("soot")
	var ns := int(I.soot)
	for k in ns:
		var a := 20.0 + 360.0 * float(k) / float(ns)
		var len_c := cv.Rc * 0.22 * (0.8 + 0.4 * _h(k, 7, 11))
		for s in int(len_c):
			var u := float(s) / len_c
			var w := (1.0 - u) * 3.0 + 0.6
			var fork := u > 0.65
			for sg: float in ([-1.0, 1.0] if fork else [0.0]):
				var c := _pt(a + sg * 6.0 * (u - 0.65) * 3.0, cv.Rc + 1.0 + float(s))
				cv.blob(c, w * (0.6 if fork else 1.0), Color(soot.r, soot.g, soot.b, 0.55 * (1.0 - u * 0.6)))
	# embers lodged in the cut (the matter's anchors)
	cv.pick_anchors("ember", [GEOM], 14 * (cv.size + 1), 3)


## 6.2 Water, the drowned wave: wavy concentric channels (2/3/4) full of dark water, four conduits on the diagonals, small
## crest flecks where each wave peaks, a wet halo round the band.
static func _water(cv: Canvas) -> void:
	var I: Dictionary = d("idle").water
	var pal := VfxPalette.get_default()
	var acc := pal.color("water", "accent")
	var core := pal.color("water", "core")
	var wbody := pal.color("water", "body")
	_band(cv, _k(acc, cv.rank("band") * 0.8), _k(acc, cv.rank("script") * 0.8))
	var nch := int((I.channels as Array)[cv.size])
	var waves := float(I.waves)
	var amp := float(I.amp_cells) * (1.0 + 0.3 * float(cv.size))
	var r_in := cv.fr + 3.0 + amp
	var r_out := cv.bi - 3.0 - amp
	var ext := int(ceil(cv.bi))
	for j in range(-ext, ext + 1):
		for i in range(-ext, ext + 1):
			var r := Vector2(i, j).length()
			if r > cv.bi - 1.0 or r < cv.fr:
				continue
			var psi := atan2(float(i), -float(j))
			for c in nch:
				var rb := lerpf(r_out, r_in, float(c) / maxf(float(nch - 1), 1.0))
				var ph := float(c) * 0.7
				var wv := sin(waves * psi + ph)
				var rc := rb + amp * wv
				var dd := r - rc
				if absf(dd) > float(cv.cut) * 0.5 + 0.3:
					continue
				var t := 0.33 + 0.34 * (1.0 - r / cv.bi)
				cv.mark(i, j, CHANNEL, cv.dep, t, NO_U, false, Color(), wbody)
				# the crest: a 1 x 2-cell fleck on the wave's outer side at its peak, only the chase's channel at full
				if wv > 0.93 and dd > 0.2:
					cv.mark(i, j, GEOM, cv.dep, t, float(c) / float(nch) + 0.001, true, _k(core, cv.rank("geometry")), wbody)
	for k in 4:
		var a := 45.0 + 90.0 * float(k)
		cv.stroke(PackedVector2Array([_pt(a, cv.fr + 1.0), _pt(a, cv.bi)]), float(cv.cut) - 1.0, 0.0, CHANNEL, cv.dep, Color(), Color(), 0.33, 0.67, -1.0, -1.0, false, false, wbody)
		cv.raise(_pt(a, cv.bi + 0.5), 1, "M", pal.color("earth", "edge").lerp(scol("floor_lip"), 0.4), 0.0, 0.0, "lip")
	var wet := scol("wet")
	cv.ring_overlay(cv.Rc + 0.5, cv.Rc + 4.0, Color(wet.r, wet.g, wet.b, 0.4))
	if cv.size >= 2:
		cv.ring_overlay(cv.Rc + 6.0, cv.Rc + 8.0, Color(wet.r, wet.g, wet.b, 0.3))
	cv.pick_anchors("drop", [CHANNEL], 10 * (cv.size + 1), 5)


## 6.3 Stone, the toothed seal: a square and a diamond crossed into an eight-point star of dark grooves, gold seams showing
## in broken segments, seven raised stepped teeth on a heavy dark band, cracks out from the star's points, the square glyph
## as a raised stone block bound by the one whole seam.
static func _earth(cv: Canvas) -> void:
	var I: Dictionary = d("idle").earth
	var pal := VfxPalette.get_default()
	var seam := pal.color("earth", "core")
	var stone := pal.color("earth", "edge")
	var stone2 := pal.color("earth", "body")
	_band(cv, Color(), _k(seam, cv.rank("band")), "circle", [], true)
	cv.band_calb = stone.darkened(0.25)
	var gr := cv.bi - 2.0
	var seam_on := float(I.seam_on)
	var figs: Array = [_poly(4, gr, 45.0), _poly(4, gr, 0.0)]
	if cv.size >= 1:
		figs.append(_poly(4, gr * 0.62, 0.0))
	var fi := 0
	for fig: PackedVector2Array in figs:
		cv.stroke(fig, float(cv.cut), 0.0, GEOM, cv.dep + 1, Color(), Color(), 0.33, 0.67, -1.0, -1.0, false, true, stone.darkened(0.35))
		# broken seams: about 40% of each line's length (a seam showing through cracked stone; critic fix 11)
		for k in range(fig.size() - 1):
			var a: Vector2 = fig[k]
			var b: Vector2 = fig[k + 1]
			var segs := int(ceil(a.distance_to(b) / 5.0))
			for s in segs:
				if _h(fi * 31 + k, s, 41) > seam_on:
					continue
				var p0 := a.lerp(b, float(s) / float(segs))
				var p1 := a.lerp(b, float(s + 1) / float(segs) - 0.5 / float(segs))
				cv.stroke(PackedVector2Array([p0, p1]), float(cv.inl), float(cv.inl), GEOM, cv.dep + 1, _k(seam, cv.rank("geometry")), _k(seam, cv.rank("geometry")), 0.33, 0.67, -1.0, -1.0, true, false, stone.darkened(0.35))
		fi += 1
	# cracks out from the eight points, stepped zig-zags through the band and beyond (lit low inside it, dead beyond)
	for k in 8:
		var a := 45.0 * float(k)
		var q := _pt(a, gr)
		var dir := _pt(a, 1.0)
		var reach := cv.Rc + cv.Rc * (0.12 if cv.size < 2 else 0.22)
		var len_c := int(reach - gr)
		var p := Vector2i(int(round(q.x)), int(round(q.y)))
		for s in len_c:
			var step := Vector2i(int(signf(dir.x)), 0) if (s + k + int(_h(k, s, 5) * 2.0)) % 2 == 0 else Vector2i(0, int(signf(dir.y)))
			if absf(dir.x) < 0.2:
				step = Vector2i(0, int(signf(dir.y))) if s % 3 != 0 else Vector2i(1 if _h(k, s, 9) < 0.5 else -1, 0)
			elif absf(dir.y) < 0.2:
				step = Vector2i(int(signf(dir.x)), 0) if s % 3 != 0 else Vector2i(0, 1 if _h(k, s, 9) < 0.5 else -1)
			p += step
			var r := Vector2(p).length()
			var inside := r < cv.Rc
			var uu := float(s) / float(len_c)
			cv.mark(p.x, p.y, GEOM, 1, 0.5 + 0.17 * uu, uu * 0.999 if inside else NO_U, inside, _k(seam, cv.rank("band") * 0.6), stone.darkened(0.45))
	# the focal: the square glyph as a raised stone block, bound by a whole gold seam
	var side := cv.fr * 0.62
	var ring_path := PackedVector2Array([Vector2(-side, -side), Vector2(side, -side), Vector2(side, side), Vector2(-side, side), Vector2(-side, -side)])
	cv.stroke(ring_path, float(cv.inl) + 1.0, float(cv.inl) + 1.0, FOCAL, cv.fdep, _k(seam, cv.rank("focal")), _k(seam, cv.rank("focal")), 0.0, 0.33, -1.0, -1.0, true)
	var bn := 4
	var bs := 2.0 * side * cv.cell / float(bn)
	for bx in bn:
		for bz in bn:
			var cx := (-side + (float(bx) + 0.5) * 2.0 * side / float(bn))
			var cz := (-side + (float(bz) + 0.5) * 2.0 * side / float(bn))
			var c := pal.color("earth", "matter").lerp(stone2, 0.35 * _h(bx, bz, 17)).lightened(0.12 + 0.08 * _h(bx, bz, 19))
			cv.raise_m(Vector3(cx * cv.cell, 3.0 * cv.cell - bs * 0.5, cz * cv.cell), bs * 0.98, c, 0.0, 0.0, "block%d" % bx)
	# seven raised stepped teeth on the band (6, 4, 2 cells wide, rising 2-3 steps): the roots of the burst's seven spikes
	var nt := int((I.teeth as Array)[cv.size])
	var tr := (cv.bi + cv.Rc) * 0.5
	for k in nt:
		var a := 360.0 * (float(k) + 0.5) / float(nt) + (360.0 / float(nt) * 0.5 if k >= 7 else 0.0)
		var p := _pt(a, tr)
		var hgt := 2.0 + floorf(_h(k, 3, 21) * 1.99)
		var sh := pal.color("earth", "matter").lerp(stone2, 0.4 + 0.3 * _h(k, 4, 21)).lightened(0.1)
		var widths := [6.0, 4.0, 2.0]
		for w_i in 3:
			var w: float = widths[w_i]
			var top := (float(w_i + 1) / 3.0) * hgt
			var cs := w * cv.cell
			cv.raise_m(Vector3(p.x * cv.cell, top * cv.cell - cs * 0.5, p.y * cv.cell), cs, sh.lightened(0.05 * float(w_i)), 0.0, 0.0, "tooth%d" % k)
		cv.ring_dot(p, 4.0, _k(seam, cv.rank("band") * 0.8))
		cv.raise_m(Vector3((p.x + 2.5) * cv.cell, cv.cell * 0.5, (p.y + 1.5) * cv.cell), cv.cell, scol("dust"), 0.0, 0.0, "grit%d" % k)
	cv.anchor_list("tooth", [])
	for k in nt:
		cv.anchors["tooth"].append(_pt(360.0 * (float(k) + 0.5) / float(nt) + (360.0 / float(nt) * 0.5 if k >= 7 else 0.0), tr))


## 6.4 Air, the open gust (never closed): three open 80-degree arcs (gaps on the side end and 30 deg off the other, never on
## the aim axis; 4.0), each curling in at its trailing end; a dashed triskele; a swept, paler disc; dust heaped at the rim.
static func _air(cv: Canvas) -> void:
	var I: Dictionary = d("idle").air
	var pal := VfxPalette.get_default()
	var edge := pal.color("air", "edge")
	var body := pal.color("air", "body")
	var half := float(I.arc_deg) * 0.5
	var arcs := []
	for g: float in I.gaps_deg:
		arcs.append([g + 60.0, half])   # (an arc's centre is half way between two gaps)
	cv.air = true
	cv.band_calb = edge
	_band(cv, Color(), Color(), "circle", arcs)
	# each arc curls inward at its trailing end (the start, against the clockwise chase), a gust arm
	for a: Array in arcs:
		var a0 := float(a[0]) - float(a[1])
		var path := PackedVector2Array()
		for s in 9:
			var u := float(s) / 8.0
			path.append(_pt(a0 - u * 22.0, cv.Rc - float(cv.cut) * 0.5 - u * u * 8.0))
		cv.stroke(path, float(cv.cut), 0.0, BAND, cv.dep, Color(), Color(), 0.67, 0.7, -1.0, -1.0, false, false, edge)
	# the triskele: three open spiral arms, dashed
	var dashes := int(I.dashes)
	var sets := [[0.0, 1.0]]
	if cv.size >= 1:
		sets.append([60.0, 0.7])
	for st: Array in sets:
		for k in 3:
			var a0 := float(st[0]) + 15.0 + 120.0 * float(k)
			var m := 24
			for s in m:
				var u0 := float(s) / float(m)
				var u1 := float(s + 1) / float(m)
				if fmod(u0 * float(dashes), 1.0) > 0.62:
					continue
				var r0 := lerpf(cv.fr * 1.15, (cv.bi - 3.0) * float(st[1]), u0)
				var r1 := lerpf(cv.fr * 1.15, (cv.bi - 3.0) * float(st[1]), u1)
				cv.stroke(PackedVector2Array([_pt(a0 + u0 * 120.0, r0), _pt(a0 + u1 * 120.0, r1)]), float(cv.cut) - 1.0, 0.0, GEOM, cv.dep, Color(), Color(), 0.33 + 0.34 * u0, 0.33 + 0.34 * u1, fposmod((a0 + u0 * 120.0) / 360.0, 1.0), fposmod((a0 + u1 * 120.0) / 360.0, 1.0), false, false, body.lerp(edge, 0.3))
	if cv.size >= 2:
		for k in 3:
			var a0 := 75.0 + 120.0 * float(k)
			var path := PackedVector2Array()
			for s in 7:
				var u := float(s) / 6.0
				path.append(_pt(a0 + u * 35.0, cv.Rc + 2.0 + u * 7.0))
			cv.stroke(path, float(cv.cut) - 1.0, 0.0, GEOM, cv.dep, Color(), Color(), 0.9, 1.0, -1.0, -1.0, false, false, edge)
	# the swept disc: paler, cleaner stone (+12 L* over the floor, critic fix 8), the eye left clean
	var sw := scol("swept")
	cv.disc_overlay(cv.bi, Color(sw.r, sw.g, sw.b, 0.42))
	# the dust heaped at the rim in three arcs (raised grit, shaded, no glow)
	var dust := scol("dust")
	for a: Array in arcs:
		for s in 5 + 2 * cv.size:
			var u := (float(s) + 0.5) / float(5 + 2 * cv.size)
			var ang := float(a[0]) - float(a[1]) + u * 2.0 * float(a[1])
			var p := _pt(ang, cv.Rc + 1.5 + _h(s, 2, 31) * 1.5)
			var big := s % 2 == 0
			cv.raise_m(Vector3(p.x * cv.cell, cv.cell * (1.0 if big else 0.5), p.y * cv.cell), cv.cell * (2.0 if big else 1.0), dust.lightened(0.1 * _h(s, 3, 31)), 0.0, 0.0, "heap")
	cv.pick_anchors("dust", [GEOM], 12, 7)


## 6.5 Ice, the hexagonal frost seal: a hexagon band (vertices on the side ends: 4.0), six spokes with frost feathers at
## +-60 deg, a raised two-tone triangle facet, crystals at the vertices, matte rime patches round it.
static func _ice(cv: Canvas) -> void:
	var I: Dictionary = d("idle").ice
	var pal := VfxPalette.get_default()
	var edge := pal.color("ice", "edge")
	var body := pal.color("ice", "body")
	var acc := pal.color("ice", "accent")
	_band(cv, _k(body.lerp(edge, 0.35), cv.rank("band")), _k(acc, cv.rank("script") * 0.85), "hex")
	var vr := cv.bi
	for k in 6:
		var a := 90.0 + 60.0 * float(k)
		var p0 := _pt(a, cv.fr * 0.8)
		var p1 := _pt(a, vr)
		cv.stroke(PackedVector2Array([p0, p1]), float(cv.cut), float(cv.inl), GEOM, cv.dep, _k(body, cv.rank("geometry")), _k(body, cv.rank("geometry")), 0.33, 0.6, -1.0, -1.0, true)
		for f in 3:
			var s := 0.35 + 0.2 * float(f)
			var q := p0.lerp(p1, s)
			var ln := (3.0 + 3.0 * float(f % 2)) * (1.0 + 0.25 * float(cv.size))
			for sg: float in [-1.0, 1.0]:
				var tip := q + _pt(a + sg * 60.0, ln)
				var segs := 3
				for g in segs:
					var a2 := q.lerp(tip, float(g) / float(segs))
					var b2 := q.lerp(tip, float(g + 1) / float(segs))
					cv.stroke(PackedVector2Array([a2, b2]), float(cv.cut) - 1.0, float(cv.inl), GEOM, cv.dep, _k(acc, cv.rank("geometry")), _k(acc, cv.rank("geometry")), 0.6, 0.67, float(g) / float(segs) * 0.999, float(g + 1) / float(segs) * 0.999, true)
	if cv.size >= 1:
		cv.stroke(_poly(6, vr * 0.62, 0.0), float(cv.cut) - 1.0, float(cv.inl), GEOM, cv.dep, _k(body, cv.rank("geometry") * 0.8), _k(body, cv.rank("geometry") * 0.8), 0.4, 0.55, -1.0, -1.0, true)
	if cv.size >= 2:
		for k in 6:
			var a := 90.0 + 60.0 * float(k)
			cv.stroke(PackedVector2Array([_pt(a, cv.Rc), _pt(a, cv.Rc + 7.0)]), float(cv.cut), float(cv.inl), GEOM, cv.dep, _k(acc, cv.rank("geometry")), _k(acc, cv.rank("geometry")), 0.9, 1.0, -1.0, -1.0, true, true)
	# rime: matte patches of 3-6 cells round the seal, never lit, never single-pixel speckle (critic fix 12)
	var rime := scol("rime")
	for k in 14 + 6 * cv.size:
		var a := 360.0 * _h(k, 1, 51)
		var rr := cv.Rc + 1.0 + _h(k, 2, 51) * cv.Rc * 0.2
		cv.blob(_pt(a, rr), 1.2 + _h(k, 3, 51) * 1.2, Color(rime.r, rime.g, rime.b, 0.5))
	# the focal facet: a raised two-tone ice slab under the triangle (moon side light, the other side blue), crystals at the vertices
	var mtr := pal.color("ice", "matter")
	var fs := cv.fr * 0.55
	var cs := cv.cell * 2.0
	var nn := int(ceil(fs / 2.0))
	for bx in range(-nn, nn + 1):
		for bz in range(-nn, nn + 1):
			var c := Vector2(float(bx) * 2.0, float(bz) * 2.0)
			# (inside the up-pointing triangle: apex on the aim)
			if c.y < -fs or c.y > fs * 0.5 or absf(c.x) > (c.y + fs) * 0.577:
				continue
			var moon_side := c.x < 0.0
			cv.raise_m(Vector3(c.x * cv.cell, 2.0 * cv.cell - cs * 0.5, c.y * cv.cell), cs * 0.96, acc if moon_side else mtr, 0.0, 0.6, "facet")
	for k in 6:
		var a := 90.0 + 60.0 * float(k)
		var p := _pt(a, cv.Rc - float(cv.cut) * 0.5)
		var tall := k == 0 or k == 3   # (the side ends: 3 steps)
		var hn := int(I.tell_steps) if tall else 2
		for h in hn:
			cv.raise_m(Vector3(p.x * cv.cell, (float(h) + 0.5) * cv.cell, p.y * cv.cell), cv.cell * (1.0 if h < hn - 1 else 0.8), acc.lerp(body, 0.25 * float(h)), 0.0, 0.7, "crystal")
	cv.anchor_list("vertex", [])
	for k in 6:
		cv.anchors["vertex"].append(_pt(90.0 + 60.0 * float(k), cv.Rc - float(cv.cut) * 0.5))


## 6.6 Telekinesis, the lens seal: two crossed vesica lenses round a dark warped heart with a bright closed rim, one ring
## floating a hand above it (its own mesh), lifted floor chips orbiting out of their sockets in the band (critic fix 13: not
## a bullseye of rings).
static func _tk(cv: Canvas) -> void:
	var I: Dictionary = d("idle").telekinesis
	var pal := VfxPalette.get_default()
	var body := pal.color("telekinesis", "body")
	var core := pal.color("telekinesis", "core")
	_band(cv, _k(body, cv.rank("band")), _k(body, cv.rank("script")))
	var a := cv.bi - 2.0
	var h := 0.886 * a
	var rho := 1.336 * a
	var ext := int(ceil(a)) + 1
	for j in range(-ext, ext + 1):
		for i in range(-ext, ext + 1):
			var p := Vector2(i, j)
			for rot in 2:
				var q := p if rot == 0 else Vector2(p.y, -p.x)
				if absf(q.y) > a:
					continue
				var c := Vector2(h, 0.0) if q.x <= 0.0 else Vector2(-h, 0.0)
				var dd := absf(q.distance_to(c) - rho)
				if dd > float(cv.cut) * 0.5:
					continue
				var psi := atan2(p.x, -p.y)
				var lit := dd <= float(cv.inl) * 0.5 + 0.01
				var col := _k(core if (i + j * 3) % 3 == 0 else body, cv.rank("geometry"))
				cv.mark(i, j, GEOM, cv.dep, 0.33 + 0.34 * p.length() / a, fposmod(psi / TAU, 1.0), lit, col)
	# the dark heart: the floor pulled in and darkened (45%), a bright closed violet rim, the C cut faintly in its depth
	var hr := cv.fr * 0.62
	var heart := scol("heart")
	cv.disc_overlay(hr, Color(heart.r, heart.g, heart.b, 1.0 - float(I.heart_k)))
	cv.ring_line(hr, float(cv.cut), float(cv.inl), FOCAL, cv.fdep, _k(body, cv.rank("focal")), 0.1, core, 3)
	cv.fr = hr * 0.7
	# (the C in the heart's depth, fainter at small size, where it would otherwise light the whole small heart)
	_focal(cv, 1.0, float((I.faint_rank as Array)[cv.size]))
	cv.fr = hr / 0.62
	# the sockets the chips were lifted from (dark holes in the band)
	var nc := int(I.chips)
	var sock := scol("socket")
	var br := (cv.bi + cv.Rc) * 0.5
	cv.anchor_list("socket", [])
	for k in nc:
		var p := _pt(360.0 * float(k) / float(nc) + 15.0, br)
		cv.blob(p, 1.8, Color(sock.r, sock.g, sock.b, 0.95), true)
		cv.anchors["socket"].append(p)
	# the floating ring's shadow on the stone (offset from the moon)
	var mn: Array = d("relief").moon
	var off := -Vector2(float(mn[0]), float(mn[2])).normalized() * float(I.ring_up_m) / cv.cell * 0.6
	var sh := scol("heart")
	cv.ring_overlay(a * 0.78 - 0.6, a * 0.78 + 0.6, Color(sh.r, sh.g, sh.b, 0.35), off)
	cv.raise(_pt(0.0, a), 1, "S", pal.color("telekinesis", "edge"), 0.0, 0.0, "stud")
	cv.raise(_pt(90.0, a), 1, "S", pal.color("telekinesis", "edge"), 0.0, 0.0, "stud")
	cv.raise(_pt(180.0, a), 1, "S", pal.color("telekinesis", "edge"), 0.0, 0.0, "stud")
	cv.raise(_pt(270.0, a), 1, "S", pal.color("telekinesis", "edge"), 0.0, 0.0, "stud")


## 6.7 Blades, the ring of edges: raised steel slats in tangential slots, leaning clockwise like a circular saw, their slots'
## shadowed bottoms the dark half (critic fix 14), a hairline ring, tangential scratches, the barb glyph as a polished steel
## strip with a standing fin at its point.
static func _blades(cv: Canvas) -> void:
	var I: Dictionary = d("idle").blades
	var edge := pal_col("blades", "edge")
	var steel := pal_col("blades", "body")
	var mid := pal_col("blades", "matter")
	var acc := pal_col("blades", "accent")
	var slot := scol("steel_slot")
	var scratch := scol("scratch")
	var ns := int((I.slats as Array)[cv.size])
	cv.band_calb = mid
	# the band: script cut into the slats' backs (a script row inside the slot ring) and the slot ring outside it
	var ring_w := float(cv.cut) * 2.0 + 4.0 + float(cv.size) * 2.0
	var slot_in := cv.Rc - ring_w
	cv.bi = slot_in - (cv.Rc - cv.bi)
	cv.fr = minf(cv.fr, cv.bi * 0.6)
	cv.blades_slot_in = slot_in
	_band(cv, _k(acc, 0.22), _k(acc, 0.18), "circle", [], false, slot_in)
	var ext := int(ceil(cv.Rc)) + 1
	var tooth := 3.0 + float(cv.size)
	for j in range(-ext, ext + 1):
		for i in range(-ext, ext + 1):
			var r := Vector2(i, j).length()
			if r > cv.Rc or r < slot_in:
				continue
			var psi := atan2(float(i), -float(j))
			var fr_ := fposmod(psi / TAU * float(ns), 1.0)
			# the sawtooth: the outer edge drops `tooth` cells across each slat (it leans clockwise)
			var r_out := cv.Rc - tooth * fr_
			if r > r_out:
				continue
			var u := fposmod(psi / TAU, 1.0)
			var t := 0.67 + 0.33 * absf(psi) / PI
			if fr_ < 0.62:
				cv.mark(i, j, BAND, 2, t, u, r > r_out - 1.2, _k(acc, 0.3), slot)
			else:
				cv.mark(i, j, BAND, 1, t, u, true, _k(steel, 0.16), mid.lerp(steel, 0.3))
	cv.ring_line(slot_in - 2.0, 1.0, 0.0, GEOM, 1, Color(), 0.4, Color(), 0, scratch)
	if cv.size >= 2:
		cv.ring_line(slot_in - 5.0, 1.0, 0.0, GEOM, 1, Color(), 0.45, Color(), 0, scratch)
	# fine tangential scratches between the hairline and the glyph, bright where they catch the moon
	for k in 10 + 6 * cv.size:
		var rr := lerpf(cv.fr * 1.05, cv.bi - 2.0, _h(k, 1, 61))
		var a0 := 360.0 * _h(k, 2, 61)
		var span := 12.0 + 20.0 * _h(k, 3, 61)
		var m := int(span / 4.0) + 1
		for s in m:
			cv.blob(_pt(a0 + span * float(s) / float(m), rr), 0.5, Color(scratch.r, scratch.g, scratch.b, 0.4))
	# the slats themselves: raised steel, 2 steps on their outer edge, leaning clockwise (2 cubes each, rising outward:
	# 3 broke the waiting budget at small and medium, rune_sigils.md 2.5)
	cv.anchor_list("slat", [])
	for k in ns:
		var a0 := 360.0 * float(k) / float(ns)
		for c in 2:
			var u := float(c)
			var ang := a0 + 360.0 / float(ns) * (0.12 + 0.4 * u)
			var rr := lerpf(slot_in + 2.0, cv.Rc - tooth * 0.4 - 1.5, 1.0 - u)
			var p := _pt(ang, rr)
			var hgt := lerpf(2.0, 1.0, u)
			var cs := cv.cell * 2.0
			cv.raise_m(Vector3(p.x * cv.cell, hgt * cv.cell - cs * 0.5, p.y * cv.cell), cs, steel.lerp(mid, 0.5 * u), 0.0, 0.9, "slat%d" % k)
		cv.anchors["slat"].append(_pt(a0 + 360.0 / float(ns) * 0.12, cv.Rc - tooth * 0.4 - 1.5))
	# the barb: a polished steel strip (light moon-side bevel, dark edge), a standing fin at its point
	var pts := RuneFx.template("blades")
	if pts.size() >= 2:
		var lo := Vector2(INF, INF)
		var hi := Vector2(-INF, -INF)
		for q: Vector2 in pts:
			lo = Vector2(minf(lo.x, q.x), minf(lo.y, q.y))
			hi = Vector2(maxf(hi.x, q.x), maxf(hi.y, q.y))
		var s := 2.0 * cv.fr / maxf(maxf(hi.x - lo.x, hi.y - lo.y), 0.001)
		var midp := (lo + hi) * 0.5
		var path := PackedVector2Array()
		for q: Vector2 in pts:
			path.append((q - midp) * s)
		cv.stroke(path, float(cv.cut) + 1.0, 0.0, FOCAL, cv.fdep, Color(), Color(), 0.0, 0.33, -1.0, -1.0, false, false, edge)
		cv.stroke(path, float(cv.inl) + 1.0, float(cv.inl), FOCAL, cv.fdep, _k(steel, cv.rank("focal") * 0.35), _k(steel, cv.rank("focal") * 0.35), 0.0, 0.33, -1.0, -1.0, true, false, steel)
		var tip := path[0]
		for h in 3:
			cv.raise_m(Vector3(tip.x * cv.cell, (float(h) + 0.5) * cv.cell * 1.0, tip.y * cv.cell), cv.cell * (1.2 - 0.2 * float(h)), steel.lerp(edge, 0.15 * float(h)), 0.0, 0.9, "fin")
		cv.anchor_list("tip", [tip])
	# steel slivers shed from the cut outside the band
	for k in 3 + 3 * cv.size:
		var p := _pt(360.0 * _h(k, 5, 71), cv.Rc + 1.5 + _h(k, 6, 71) * 4.0)
		cv.raise_m(Vector3(p.x * cv.cell, cv.cell * 0.25, p.y * cv.cell), cv.cell * 0.5, steel, 0.0, 0.9, "sliver")


# ------------------------------------------------------------------------------------------------ the canvas

## The sigil's cells while it is painted: per cell its layer code, cut depth, carve order, chase coordinate, inlay colour,
## the cut's own albedo, and the floor marks round it; finish() bakes the textures.
class Canvas:
	extends RefCounted
	var sc := ""
	var size := 1
	var variant := 0
	var R := 1.0
	var cell := 0.025
	var Rc := 40.0
	var bi := 27.0
	var fr := 10.0
	var half := 50
	var n := 101
	var cut := 3
	var inl := 1
	var dep := 1
	var fdep := 2
	var air := false
	var band_calb := Color(0, 0, 0, 0)
	var blades_slot_in := 0.0
	var prio: Array = []
	var ranks: Dictionary = {}
	var code := PackedByteArray()
	var depth := PackedByteArray()
	var inlay := PackedByteArray()
	var tt := PackedFloat32Array()
	var uu := PackedFloat32Array()
	var emi := PackedColorArray()
	var calb := PackedColorArray()
	var ovl := PackedColorArray()
	var raised: Array = []           # [{p: Vector3, s, c: Color, e, sheen, tag}]
	var anchors := {}                # name -> [Vector2 cells]
	var script_cells: Array = []
	var alphabet: Array = []
	var order: Array = []

	func setup(sc_: String, size_: int, variant_: int) -> void:
		sc = sc_
		size = size_
		variant = variant_
		var G := RuneSigil.d("grid")
		var L := RuneSigil.d("lines")
		var B := RuneSigil.d("band")
		cell = float((VfxData.arr("vfx.voxel_m"))[int(G.cell)])
		R = RuneSigil.radius(sc, size)
		# Cap the texture build on first cast, including over three metres.
		# Only texel density changes. Rc * cell remains the trigger radius.
		if sc not in RuneSigil.SCHOOLS:
			cell = maxf(cell, R / (35.0 + 10.0 * size))
		Rc = R / cell
		half = int(ceil(Rc * float(G.outer_k)))
		n = 2 * half + 1
		cut = int((L.cut as Array)[size])
		inl = int((L.inlay as Array)[size])
		var dp: Array = (L.depth as Array)[size]
		dep = int(dp[0])
		fdep = int(dp[1])
		var rows := int((B.rows as Array)[size])
		var lh := int((B.letter as Array)[1])
		var band_w := 2.0 * float(cut) + 2.0 * float(B.margin) + float(rows * lh + (rows - 1) * int(B.row_gap))
		bi = Rc - band_w
		fr = minf(float((L.focal_m as Array)[size]) * 0.5 / cell, bi * float(L.focal_fit))
		prio = G.prio
		ranks = RuneSigil.d("ranks")
		var nn := n * n
		code.resize(nn)
		depth.resize(nn)
		inlay.resize(nn)
		tt.resize(nn)
		uu.resize(nn)
		emi.resize(nn)
		calb.resize(nn)
		ovl.resize(nn)
		uu.fill(RuneSigil.NO_U)
		emi.fill(Color(0, 0, 0, 1))
		calb.fill(Color(0, 0, 0, 0))
		ovl.fill(Color(0, 0, 0, 0))
		_alphabet()

	func rank(k: String) -> float:
		return float(ranks.get(k, 1.0))

	func focal_role() -> String:
		return {"water": "body", "earth": "core", "air": "edge", "ice": "accent", "telekinesis": "body", "blades": "body"}.get(sc, "body")

	## The school's micro-script (2.3): 9 letters of 3 x 5 cells built from fragments of its own symbol, fixed per school;
	## their order in the band seeded per variant (siblings, not copies). Never a real alphabet.
	func _alphabet() -> void:
		# fragments as bit lists over the 3 x 5 letter (bit = row * 3 + col, row 0 the band's outside)
		var F := {
			"fire": [[1, 3, 5], [7, 9, 11], [1, 4, 7, 10, 13], [12, 13, 14], [0, 4, 8], [2, 4, 6], [3, 7, 11]],
			"water": [[0, 1, 5, 8], [6, 4, 8, 2], [9, 13, 11], [12, 13, 14], [0, 3, 6], [7, 11, 14]],
			"earth": [[0, 1, 2, 3, 6, 9, 12, 13, 14], [0, 1, 2, 5, 8, 11, 14, 13, 12], [6, 7, 8], [1, 4, 7], [9, 10, 11, 12, 14], [0, 2, 3, 5]],
			"air": [[0, 1], [4, 5], [9, 10], [13, 14], [2, 5, 7], [6, 10, 14], [1, 4, 6]],
			"ice": [[1, 3, 5, 6, 7, 8], [10, 12, 14], [0, 4], [2, 4], [7, 10, 13], [9, 11]],
			"telekinesis": [[1, 2, 3, 6, 9, 13, 14], [0, 1, 5, 8, 11, 12, 13], [4, 7], [1, 13], [3, 4, 5]],
			"blades": [[0, 4, 8], [2, 4, 6], [6, 10, 14], [8, 10, 12], [1, 4, 7, 10], [12, 13]],
		}
		var frs: Array = F.get(sc, F.fire)
		var sd := RuneSigil.SCHOOLS.find(sc) * 97 + 13
		if sc not in RuneSigil.SCHOOLS:
			sd = posmod(sc.hash(), 1024)
		var nl := int(RuneSigil.d("band").letters)
		for k in nl:
			var a := int(RuneSigil._h(sd, k, 1) * float(frs.size())) % frs.size()
			var b := (a + 1 + int(RuneSigil._h(sd, k, 2) * float(frs.size() - 1))) % frs.size()
			var bits := 0
			for bt: int in frs[a]:
				bits |= 1 << bt
			for bt: int in frs[b]:
				bits |= 1 << bt
			alphabet.append(bits)
		for k in 64:
			order.append(int(RuneSigil._h(sd + variant * 7919, k, 3) * float(nl)) % nl)

	func idx(i: int, j: int) -> int:
		if i < -half or i > half or j < -half or j > half:
			return -1
		return (j + half) * n + (i + half)

	func metric(x: float, z: float, shape: String) -> float:
		if shape == "hex":
			# (a hexagon with its vertices on the side ends +-X: the radius at a vertex, R cos 30 on the aim axis)
			return maxf(absf(z), maxf(absf(0.8660254 * x + 0.5 * z), absf(-0.8660254 * x + 0.5 * z))) / 0.8660254
		return sqrt(x * x + z * z)

	## A cut cell: its layer (the higher layer wins a shared cell), depth, carve order, chase coordinate, whether its inlay
	## glows (and in what), and the cut's own albedo (alpha 0: the groove's).
	func mark(i: int, j: int, cd: int, dp: int, t: float, u: float, lit: bool, col: Color, own_alb := Color(0, 0, 0, 0)) -> void:
		var k := idx(i, j)
		if k < 0:
			return
		if air or col.r + col.g + col.b <= 0.0:
			lit = false
		var old := int(code[k])
		if int(prio[cd]) < int(prio[old]):
			depth[k] = maxi(int(depth[k]), dp)
			return
		var up := int(prio[cd]) > int(prio[old])
		code[k] = cd
		depth[k] = maxi(int(depth[k]), dp) if not up else maxi(dp, 1)
		if up or old == 0:
			tt[k] = t
			uu[k] = u if u >= 0.0 else RuneSigil.NO_U
			inlay[k] = 0
			emi[k] = Color(0, 0, 0, 1)
			if own_alb.a > 0.0:
				calb[k] = own_alb
		if own_alb.a > 0.0 and lit:
			calb[k] = own_alb
		if lit:
			inlay[k] = 1
			emi[k] = col
			tt[k] = minf(tt[k], t) if not up else t
			if u >= 0.0:
				uu[k] = u

	## A polyline stroke on the cells: cells within w/2 are cut; within inl_w/2 (lit) take the colour (c0 -> c1 along it).
	## t and u run t0 -> t1, u0 -> u1 along the path (u < 0: no chase).
	func stroke(path: PackedVector2Array, w: float, inl_w: float, cd: int, dp: int, c0: Color, c1: Color, t0: float, t1: float,
			u0: float, u1: float, lit: bool, by_radius := false, own_alb := Color(0, 0, 0, 0)) -> void:
		var total := 0.0
		for k in range(1, path.size()):
			total += path[k].distance_to(path[k - 1])
		var acc := 0.0
		var ww := maxf(w, inl_w if lit else 0.0) * 0.5 + 0.01
		var wl := inl_w * 0.5 + 0.01
		for k in range(1, path.size()):
			var a: Vector2 = path[k - 1]
			var b: Vector2 = path[k]
			var seg := a.distance_to(b)
			var lo := Vector2i(int(floor(minf(a.x, b.x) - ww)) - 1, int(floor(minf(a.y, b.y) - ww)) - 1)
			var hi := Vector2i(int(ceil(maxf(a.x, b.x) + ww)) + 1, int(ceil(maxf(a.y, b.y) + ww)) + 1)
			for j in range(lo.y, hi.y + 1):
				for i in range(lo.x, hi.x + 1):
					var p := Vector2(i, j)
					var ab := b - a
					var h := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
					var dd := p.distance_to(a + ab * h)
					if dd > ww:
						continue
					var f := (acc + seg * h) / maxf(total, 0.001)
					var t := lerpf(t0, t1, f)
					if by_radius:
						t = t0 + (t1 - t0) * clampf(p.length() / maxf(Rc, 1.0), 0.0, 1.0)
					var u := lerpf(u0, u1, f) if u0 >= 0.0 else -1.0
					if u >= 0.0:
						u = minf(u, 0.999)
					mark(i, j, cd, dp, t, u, lit and dd <= wl, c0.lerp(c1, f), own_alb)
			acc += seg

	## A closed circle line of radius r (cells): cut w, inlay inl_w; `every` > 0: each every-th cell takes `alt` (a core voxel).
	func ring_line(r: float, w: float, inl_w: float, cd: int, dp: int, col: Color, t: float, alt := Color(), every := 0, own_alb := Color(0, 0, 0, 0)) -> void:
		var ext := int(ceil(r + w)) + 1
		var kk := 0
		for j in range(-ext, ext + 1):
			for i in range(-ext, ext + 1):
				var dd := absf(Vector2(i, j).length() - r)
				if dd > w * 0.5 + 0.01:
					continue
				var lit := inl_w > 0.0 and dd <= inl_w * 0.5 + 0.01
				var c := col
				if every > 0 and lit:
					kk += 1
					if (i * 7 + j * 3) % every == 0:
						c = RuneSigil._k(alt, float(ranks.get("focal", 1.0)))
				mark(i, j, cd, dp, t, fposmod(atan2(float(i), -float(j)) / TAU, 1.0) if cd == RuneSigil.FOCAL else -1.0, lit, c, own_alb)

	## A soft-edged-free blob of floor colour (stepped: whole cells) at p (cells), radius rad; `cut_only`: on band cells too.
	func blob(p: Vector2, rad: float, col: Color, on_cut := false) -> void:
		var ext := int(ceil(rad)) + 1
		for j in range(-ext, ext + 1):
			for i in range(-ext, ext + 1):
				var q := Vector2i(int(round(p.x)) + i, int(round(p.y)) + j)
				if Vector2(q).distance_to(p) > rad:
					continue
				var k := idx(q.x, q.y)
				if k < 0:
					continue
				if on_cut and int(code[k]) != 0:
					calb[k] = col
					inlay[k] = 0
					emi[k] = Color(0, 0, 0, 1)
					continue
				ovl[k] = _over(ovl[k], col)

	func ring_overlay(r0: float, r1: float, col: Color, off := Vector2.ZERO) -> void:
		var ext := int(ceil(r1 + off.length())) + 1
		for j in range(-ext, ext + 1):
			for i in range(-ext, ext + 1):
				var r := (Vector2(i, j) - off).length()
				if r < r0 or r > r1:
					continue
				var k := idx(i, j)
				if k >= 0:
					ovl[k] = _over(ovl[k], col)

	func disc_overlay(r: float, col: Color) -> void:
		ring_overlay(0.0, r, col)

	## A small lit ring of seam round a raised part's foot (earth's teeth).
	func ring_dot(p: Vector2, rad: float, col: Color) -> void:
		var ext := int(ceil(rad)) + 1
		for j in range(-ext, ext + 1):
			for i in range(-ext, ext + 1):
				var q := Vector2i(int(round(p.x)) + i, int(round(p.y)) + j)
				var dd := absf(Vector2(q).distance_to(p) - rad + 0.5)
				if dd <= 0.5:
					var k := idx(q.x, q.y)
					if k >= 0 and int(code[k]) != 0:
						inlay[k] = 1
						emi[k] = col

	static func _over(a: Color, b: Color) -> Color:
		var oa := b.a + a.a * (1.0 - b.a)
		if oa <= 0.0:
			return Color(0, 0, 0, 0)
		return Color((b.r * b.a + a.r * a.a * (1.0 - b.a)) / oa, (b.g * b.a + a.g * a.a * (1.0 - b.a)) / oa, (b.b * b.a + a.b * a.a * (1.0 - b.a)) / oa, oa)

	## A raised cube at p (cells) `steps` tall, of effect voxel size `sz` ("S", "M", "L").
	func raise(p: Vector2, steps: int, sz: String, col: Color, e: float, sheen: float, tag: String) -> void:
		var vm: Array = VfxData.arr("vfx.voxel_m")
		var s := float(vm[{"S": 0, "M": 1, "L": 2}[sz]])
		raise_m(Vector3(p.x * cell, float(steps) * cell - s * 0.5, p.y * cell), s, col, e, sheen, tag)

	func raise_m(p: Vector3, s: float, col: Color, e: float, sheen: float, tag: String) -> void:
		raised.append({"p": p, "s": s, "c": col, "e": e, "sheen": sheen, "tag": tag})
		# its contact shadow on the stone, away from the moon (toward the bottom right)
		var mn: Array = RuneSigil.d("relief").moon
		var away := -Vector2(float(mn[0]), float(mn[2])).normalized()
		var top := p.y + s * 0.5
		if top <= 0.0:
			return
		var c := Vector2(p.x, p.z) / cell + away * (s * 0.5 / cell + 0.5)
		var sa := float(RuneSigil.d("relief").shadow_a)
		blob(c, maxf(s * 0.5 / cell, 0.6), Color(0, 0, 0, sa))

	func anchor_list(nm: String, pts: Array) -> void:
		anchors[nm] = pts

	## `count` anchor cells of the matter (embers in the cut, drops in the channels...), spread by hash over cells of `codes`.
	func pick_anchors(nm: String, codes: Array, count: int, salt: int) -> void:
		var cand := []
		for j in range(-half, half + 1):
			for i in range(-half, half + 1):
				var k := idx(i, j)
				if int(code[k]) in codes:
					cand.append(Vector2(i, j))
		var out := []
		if not cand.is_empty():
			for c in count:
				out.append(cand[int(RuneSigil._h(c, salt, 77) * float(cand.size() - 1))])
		anchors[nm] = out

	## Bakes the cells into the textures and lists (the model).
	func finish() -> Dictionary:
		var RL := RuneSigil.d("relief")
		var C := RuneSigil.d("colors")
		var groove := Color.html(String(C.groove))
		var lip := Color.html(String(C.floor_lip))
		var mn: Array = RL.moon
		var moon := Vector2(float(mn[0]), float(mn[2])).normalized()
		var ga := float(RL.groove_a)
		var alb := Image.create(n, n, false, Image.FORMAT_RGBA8)
		var em := Image.create(n, n, false, Image.FORMAT_RGBA8)
		var dat := Image.create(n, n, false, Image.FORMAT_RGBA8)
		var salb := Image.create(n, n, false, Image.FORMAT_RGBA8)
		var semi := Image.create(n, n, false, Image.FORMAT_RGBA8)
		var down := int(RuneSigil.d("far").down)
		var nf := int(ceil(float(n) / float(down)))
		var farb := PackedColorArray()
		farb.resize(nf * nf)
		farb.fill(Color(0, 0, 0, 0))
		# (cells within scorch_cells of a cut: the floor darkens round every cut; separable max over the cut mask)
		var sc_n := int(RL.scorch_cells)
		var mask := PackedByteArray()
		mask.resize(n * n)
		for k in n * n:
			mask[k] = 1 if int(code[k]) != 0 else 0
		var hm := PackedByteArray()
		hm.resize(n * n)
		for y in n:
			for x in n:
				var v := 0
				for dx in range(-sc_n, sc_n + 1):
					var xx := x + dx
					if xx >= 0 and xx < n and mask[y * n + xx] != 0:
						v = 1
						break
				hm[y * n + x] = v
		var near := PackedByteArray()
		near.resize(n * n)
		for y in n:
			for x in n:
				var v := 0
				for dy in range(-sc_n, sc_n + 1):
					var yy := y + dy
					if yy >= 0 and yy < n and hm[yy * n + x] != 0:
						v = 1
						break
				near[y * n + x] = v
		var scorch := RuneSigil.scol("soot") if sc == "fire" else (RuneSigil.scol("wet") if sc == "water" else (RuneSigil.scol("rime") if sc == "ice" else groove))
		var scorch_a := float(RL.scorch_a) * (0.0 if air else 1.0)
		var after: Dictionary = (RuneFx.dict("rune.after") as Dictionary).get(sc, {})
		var res_cut := RuneFx.pcol(sc, after.cut) if after.has("cut") else groove
		var glow_k := 0
		var stats := {"cells": 0, "lit": 0, "layers": {}, "lit_by": {}}
		var disc := 0
		for y in n:
			for x in n:
				var k := y * n + x
				var i := x - half
				var j := y - half
				var cd := int(code[k])
				var r := Vector2(i, j).length()
				if r <= Rc:
					disc += 1
				var a_col := ovl[k]
				var s_col := ovl[k]
				if cd != 0:
					var own := calb[k]
					var g := own if own.a > 0.0 else (band_calb if band_calb.a > 0.0 and cd <= RuneSigil.SCRIPT else groove)
					var wall := 0.0
					if inlay[k] == 0:
						# (a wall cell: lit where its floor neighbour lies away from the moon, shaded where toward it)
						for dd: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
							var q := idx(i + dd.x, j + dd.y)
							if q >= 0 and int(code[q]) == 0:
								wall += -signf(Vector2(dd).dot(moon))
					var gc := g
					if wall > 0.0 and own.a <= 0.0:
						gc = g.lerp(lip, 0.22)
					elif wall < 0.0:
						gc = g.darkened(0.3)
					a_col = Color(gc.r, gc.g, gc.b, ga if own.a <= 0.0 else maxf(own.a, ga) * 0.97)
					# the scar: the cut becomes what the school left in it (rune.after.<school>.cut), the inlay dead
					var rc := res_cut if own.a <= 0.0 else own.darkened(0.25)
					s_col = Color(rc.r, rc.g, rc.b, maxf(float(RuneFx.pcol(sc, after.cut).a) if after.has("cut") else 1.0, 0.85))
					stats.cells = int(stats.cells) + 1
					(stats.layers as Dictionary)[cd] = int((stats.layers as Dictionary).get(cd, 0)) + 1
					if inlay[k] == 1:
						stats.lit = int(stats.lit) + 1
						(stats.lit_by as Dictionary)[cd] = int((stats.lit_by as Dictionary).get(cd, 0)) + 1
				else:
					# the lit lip on the floor where a cut lies toward the moon from it; the scorch round every cut
					var lipk := false
					for dd: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
						var q := idx(i + dd.x, j + dd.y)
						if q >= 0 and int(code[q]) != 0 and Vector2(dd).dot(moon) > 0.0:
							lipk = true
					if near[k] != 0:
						a_col = _over(a_col, Color(scorch.r, scorch.g, scorch.b, scorch_a))
					if lipk:
						a_col = _over(a_col, Color(lip.r, lip.g, lip.b, float(RL.lip_a)))
					s_col = a_col
					if near[k] != 0 and sc == "fire":
						s_col = _over(s_col, Color(scorch.r, scorch.g, scorch.b, scorch_a))   # (the soot doubles in the scar)
				alb.set_pixel(x, y, a_col)
				salb.set_pixel(x, y, s_col)
				var ec := emi[k] if inlay[k] == 1 else Color(0, 0, 0)
				em.set_pixel(x, y, Color(ec.r, ec.g, ec.b, float(cd) * RuneSigil.CODE_K / 255.0))
				dat.set_pixel(x, y, Color(clampf(tt[k], 0.0, 1.0), clampf(uu[k], 0.0, 1.0), float(depth[k]) * RuneSigil.CODE_K / 255.0 if cd != 0 else 0.0, clampf(r / Rc, 0.0, 1.0)))
				# what of the scar still glows (its aftermath_glow_s): embers in fire's cut, earth's seams, ice's glints, the
				# telekinetic rim; water and air nothing
				if inlay[k] == 1:
					var keep := false
					match sc:
						"fire":
							keep = RuneSigil._h(i, j, 81) < 0.35
						"earth":
							keep = cd == RuneSigil.GEOM or cd == RuneSigil.FOCAL
						"ice":
							keep = RuneSigil._h(i, j, 83) < 0.12
						"telekinesis":
							keep = cd == RuneSigil.FOCAL
					if keep:
						glow_k += 1
						semi.set_pixel(x, y, RuneSigil._k(ec, 0.6))
					# the far LOD: the inlay pooled into `down`-cell texels (max), the script merged into the band line
					var fk := (y / down) * nf + (x / down)
					var fc := farb[fk]
					var fe := ec
					farb[fk] = Color(maxf(fc.r, fe.r), maxf(fc.g, fe.g), maxf(fc.b, fe.b), 1.0)
				elif sc == "air" and cd != 0:
					var fk2 := (y / down) * nf + (x / down)
					var ac := calb[k] if calb[k].a > 0.0 else band_calb
					var fc2 := farb[fk2]
					farb[fk2] = Color(maxf(fc2.r, ac.r * 0.35), maxf(fc2.g, ac.g * 0.35), maxf(fc2.b, ac.b * 0.35), 1.0)
		var far := Image.create(nf, nf, false, Image.FORMAT_RGBA8)
		var fg := float(RuneSigil.d("ranks").far) * float(RuneSigil.d("ranks").far_gain) * float((RuneSigil.d("far").school_k as Dictionary).get(sc, 1.0))
		for y in nf:
			for x in nf:
				var c := farb[y * nf + x]
				far.set_pixel(x, y, Color(minf(c.r * fg, 1.0), minf(c.g * fg, 1.0), minf(c.b * fg, 1.0), 1.0 if c.a > 0.0 else 0.0))
		alb.generate_mipmaps()
		salb.generate_mipmaps()
		far.generate_mipmaps()
		stats["disc"] = disc
		stats["glow"] = glow_k
		return {"sc": sc, "size": size, "R": R, "cell": cell, "half": half, "n": n, "Rc": Rc, "bi": bi, "fr": fr,
			"extent_m": float(n) * cell, "alb": alb, "emi": em, "dat": dat, "far": far, "salb": salb, "semi": semi,
			"raised": raised, "anchors": anchors, "script": script_cells, "stats": stats, "code": code, "depth": depth,
			"inlay": inlay, "emi_c": emi, "blades_slot_in": blades_slot_in, "tex": {}}


## The model's GPU textures (made once per model, on first use: never per spawn).
static func textures(m: Dictionary) -> Dictionary:
	var tx: Dictionary = m.tex
	if tx.is_empty():
		for k: String in ["alb", "emi", "dat", "far", "salb", "semi"]:
			tx[k] = ImageTexture.create_from_image(m[k])
	return tx


# ------------------------------------------------------------------------------------------------ the node

## Makes the sigil's nodes for `sc` at `sz` (its trigger radius `R_` if given, else the rune's own), seeded by `seed_`.
func setup(sc: String, sz: int, seed_ := 0, R_ := -1.0, perfect_ := false, charge_ := 1.0, low_ := false, secondary := "") -> void:
	school = sc
	size = clampi(sz, 0, 2)
	seed = seed_
	perfect = perfect_
	charge = maxf(charge_, 0.0)
	low = low_
	name = "RuneSigil_" + sc
	M = model(sc, size, absi(seed) % 2)
	R = float(M.R)
	if Ground.valid(sc, secondary) and (sc not in SCHOOLS or not secondary.is_empty()):
		relief = Ground.new(sc, secondary)
		if R_ > 0.0:
			R = R_
	var tx := textures(M)
	if _sh == null:
		_sh = load(SHADER)
		_sh_add = load(SHADER_ADD)
	root = Node3D.new()
	root.name = "Pivot"
	add_child(root)
	var G := d("grid")
	var RL := d("relief")
	var F := d("far")
	var E := d("energy")
	mat = ShaderMaterial.new()
	mat.shader = _sh
	_bind(mat, tx)
	plate = MeshInstance3D.new()
	plate.name = "Plate"
	var pm := PlaneMesh.new()
	pm.size = Vector2.ONE * float(M.extent_m) * (R / float(M.R))
	plate.mesh = pm
	plate.material_override = mat
	plate.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	plate.position = Vector3(0.0, float(G.lift_m), 0.0)
	root.add_child(plate)
	vox = VoxelShape.new()
	vox.name = "Matter"
	vox.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	vox.light.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	root.add_child(vox)
	_cap = int(d("matter").cap)
	for mm: MultiMesh in [vox.multimesh, vox.light.multimesh]:
		mm.instance_count = _cap
		mm.visible_instance_count = 0
	if school == "telekinesis" and relief == null:
		ring = MeshInstance3D.new()
		ring.name = "FloatRing"
		ring.mesh = _ring_mesh(M)
		var rm := StandardMaterial3D.new()
		rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		rm.vertex_color_use_as_albedo = true
		rm.vertex_color_is_srgb = true
		rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		ring.material_override = rm
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ring.position.y = float((d("idle").telekinesis as Dictionary).ring_up_m)
		ring.visible = false
		root.add_child(ring)
	var core := pal_col(school, "core")
	mat.set_shader_parameter("core_col", core)
	mat.set_shader_parameter("near_m", float(F.near_m))
	mat.set_shader_parameter("far_m", float(F.far_m))
	mat.set_shader_parameter("far_floor", float(E.far_floor))
	mat.set_shader_parameter("par_near", 0.0 if low else float(RL.par_near_m))
	mat.set_shader_parameter("par_far", 0.001 if low else float(RL.par_far_m))
	mat.set_shader_parameter("wall_lit", float(RL.wall_lit))
	mat.set_shader_parameter("wall_shade", float(RL.wall_shade))
	mat.set_shader_parameter("spill", float(RL.spill))
	var mn: Array = RL.moon
	mat.set_shader_parameter("moon_xz", Vector2(float(mn[0]), float(mn[2])))
	mat.set_shader_parameter("air_fill", float(E.air_fill) if school in ["air", "blades"] else 0.0)
	mat.set_shader_parameter("hot_e", float(E.fresh))
	mat.set_shader_parameter("trig_e", float(E.trigger))
	mat.set_shader_parameter("carve_u", -1.0)
	mat.set_shader_parameter("settle", 0.0)
	mat.set_shader_parameter("holes", PackedVector4Array([Vector4.ZERO, Vector4.ZERO, Vector4.ZERO, Vector4.ZERO]))
	var CA := d("carve")
	var hk := float((CA.hot_k as Dictionary).get(school, 1.0))
	mat.set_shader_parameter("hot_w", float(CA.hot_frames) * hk / float(VfxData.dict("vfx.form.rune.frames").carve))
	_chase_static()


func _bind(m: ShaderMaterial, tx: Dictionary) -> void:
	m.set_shader_parameter("t_alb", tx.alb)
	m.set_shader_parameter("t_emi", tx.emi)
	m.set_shader_parameter("t_dat", tx.dat)
	m.set_shader_parameter("t_far", tx.far)
	m.set_shader_parameter("t_salb", tx.salb)
	m.set_shader_parameter("t_semi", tx.semi)
	m.set_shader_parameter("extent_m", float(M.extent_m) * (R / float(M.R)))
	m.set_shader_parameter("cell_m", float(M.cell) * (R / float(M.R)))


func _chase_static() -> void:
	var I: Dictionary = (d("idle") as Dictionary).get(school, {})
	var w := float(I.get("chase_w", 0.2))
	if school == "water":
		w = 1.0 / float((I.channels as Array)[size])
	mat.set_shader_parameter("chase_w", w)
	mat.set_shader_parameter("chase_gain", float(I.get("chase_gain", 0.5)))
	mat.set_shader_parameter("chase_dim", float(I.get("dim", 1.0)))


## Telekinesis's floating ring: the voxel circle (S cells, every 3rd near-white: bible), one cached mesh per model.
static func _ring_mesh(m: Dictionary) -> ArrayMesh:
	if m.tex.has("ring_mesh"):
		return m.tex.ring_mesh
	var pal := VfxPalette.get_default()
	var body := pal.color("telekinesis", "body")
	var core := pal.color("telekinesis", "core")
	var cell := float(m.cell)
	var rads := [(float(m.bi) - 2.0) * 0.78]
	if int(m.size) >= 1:
		rads.append((float(m.bi) - 1.0))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cnt := 0
	for r: float in rads:
		var seen := {}
		var steps := int(TAU * r * 2.0)
		for s in steps:
			var a := TAU * float(s) / float(steps)
			var q := Vector2i(int(round(cos(a) * r)), int(round(sin(a) * r)))
			if seen.has(q):
				continue
			seen[q] = true
			cnt += 1
			var c := core if cnt % 3 == 0 else body
			_box(st, Vector3(float(q.x) * cell, 0.0, float(q.y) * cell), cell * 0.5, c)
	var am := st.commit()
	m.tex["ring_mesh"] = am
	return am


static func _box(st: SurfaceTool, p: Vector3, h: float, c: Color) -> void:
	var v := [Vector3(-h, -h, -h), Vector3(h, -h, -h), Vector3(h, h, -h), Vector3(-h, h, -h), Vector3(-h, -h, h), Vector3(h, -h, h), Vector3(h, h, h), Vector3(-h, h, h)]
	var faces := [[0, 1, 2, 3], [5, 4, 7, 6], [4, 0, 3, 7], [1, 5, 6, 2], [3, 2, 6, 7], [4, 5, 1, 0]]
	st.set_color(c)
	for f: Array in faces:
		for tri: Array in [[0, 1, 2], [0, 2, 3]]:
			for q: int in tri:
				st.add_vertex(p + (v[f[q]] as Vector3))


# ------------------------------------------------------------------------------------------------ the beats

## The strike: the carve begins (inside out, 12 frames, then the 30-frame settle).
func start_carve() -> void:
	phase = "carve"
	clock = 0.0
	carve_f = 0.0


## Jumps straight to the waiting sigil (a rune that was already carved: a test, a film cut).
func start_wait() -> void:
	phase = "wait"
	clock = 0.0
	carve_f = 1000.0


## The warning beat: a foot came in at `foot_local` (the sigil's own frame).
func trip(foot_local := Vector3.ZERO) -> void:
	if phase in ["burst", "scar", "done", "expire"]:
		return
	phase = "warn"
	clock = 0.0
	foot = Vector3(foot_local.x, 0.0, foot_local.z)


## The burst's frame: the seal breaks (the crescendo), then the scar for `life` s, glowing `glow` s.
func burst(life := -1.0, glow := -1.0) -> void:
	phase = "burst"
	clock = 0.0
	burst_f = 0.0
	_drain = 0.0
	life_s = life if life > 0.0 else RuneFx.f("rune.aftermath_s")
	glow_s = glow if glow >= 0.0 else float((RuneFx.dict("rune.aftermath_glow_s") as Dictionary).get(school, 0.0))
	root.scale = Vector3.ONE
	root.position = Vector3.ZERO
	if ribbon == null:
		rmat = ShaderMaterial.new()
		rmat.shader = _sh_add
		_bind(rmat, textures(M))
		rmat.set_shader_parameter("mode", 1.0)
		rmat.set_shader_parameter("core_col", pal_col(school, "core"))
		rmat.set_shader_parameter("carve_u", 10.0)
		rmat.set_shader_parameter("holes", PackedVector4Array([Vector4.ZERO, Vector4.ZERO, Vector4.ZERO, Vector4.ZERO]))
		ribbon = MeshInstance3D.new()
		ribbon.name = "ScriptRing"
		ribbon.mesh = plate.mesh
		ribbon.material_override = rmat
		ribbon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(ribbon)


## Nobody stepped: the inlay goes out over rune.expire.fade_frames, the cold groove stays rune.expire.groove_s.
func expire() -> void:
	if phase in ["burst", "scar", "done"]:
		return
	phase = "expire"
	clock = 0.0
	life_s = float(RuneFx.dict("rune.expire").groove_s)


## The floor broke under it (critic fix 3): the cells over the hole are gone, and the raised parts there with them.
func hole(at_local: Vector3, r: float) -> void:
	if holes.size() >= 4:
		holes.pop_front()
	holes.append(Vector4(at_local.x, at_local.z, r, 0.0))
	var hv := PackedVector4Array(holes)
	while hv.size() < 4:
		hv.append(Vector4.ZERO)
	mat.set_shader_parameter("holes", hv)
	_step = -1


## The owner lets go: it lives out its scar (or groove) on its own and frees itself.
func release() -> void:
	self_free = true


func _process(dt: float) -> void:
	if self_free:
		var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
		tick(dt, cam.global_position if cam != null else global_position + Vector3(0, 2, 6))


# ------------------------------------------------------------------------------------------------ every frame

## Advances the sigil by `dt` seconds seen from `eye` (world): its uniforms every frame, its matter at the step rate.
func tick(dt: float, eye: Vector3) -> void:
	clock += dt
	eye_dist = eye.distance_to(global_position if is_inside_tree() else transform.origin)
	var F := d("far")
	far = eye_dist >= float(F.matter_cut_m)
	var E := d("energy")
	var W := RuneFx.dict("rune.wait")
	var fps := RuneFx.FPS
	var fr: Dictionary = VfxData.dict("vfx.form.rune.frames")
	var nearf := clampf((eye_dist - float(W.near_m)) / maxf(float(W.far_m) - float(W.near_m), 0.01), 0.0, 1.0)
	var far_k := maxf(lerpf(1.0, float(W.far_k), nearf), float(E.far_floor))
	var ck := sqrt(maxf(charge, 0.0)) if charge > 0.0 else 1.0
	var sk := float((RuneFx.dict("rune.emission") as Dictionary).get(school, 1.0)) if school != "blades" else 1.0
	match phase:
		"carve":
			carve_f += dt * fps
			var cu := carve_f / float(fr.carve)
			var settle := clampf((carve_f - float(fr.carve)) / float(d("carve").settle_frames), 0.0, 1.0)
			mat.set_shader_parameter("carve_u", cu)
			mat.set_shader_parameter("settle", settle)
			energy_now = float(E.wait) * sk * ck * lerpf(1.0, 1.0, settle)
			mat.set_shader_parameter("energy", energy_now * (1.4 if perfect else 1.0))
			if settle >= 1.0:
				phase = "wait"
				clock = 0.0
		"wait":
			wait_t += dt
			carve_f += dt * fps
			mat.set_shader_parameter("carve_u", carve_f / float(fr.carve))
			mat.set_shader_parameter("settle", 1.0)
			energy_now = float(E.wait) * sk * ck * _breath() * far_k
			mat.set_shader_parameter("energy", energy_now)
			mat.set_shader_parameter("chase_phase", _chase_phase())
		"warn":
			var u := clampf(clock * fps / float(fr.trigger), 0.0, 1.0)
			warn_u = u
			mat.set_shader_parameter("warn_u", u)
			# The filtered far texture has no layer codes for the moving
			# front. Give it the same warning peak via the shared energy.
			energy_now = float(E.trigger)
			mat.set_shader_parameter("energy", lerpf(float(E.wait) * sk * ck, energy_now, nearf * u))
			# (the whole sigil gathers toward the trip foot: the burst visibly rises from there; rune.look.tell_shrink)
			var sh := lerpf(1.0, float(look().tell_shrink), u)
			root.scale = Vector3(sh, 1.0, sh)
			root.position = foot * (1.0 - sh)
		"burst":
			burst_f += dt * fps
			mat.set_shader_parameter("warn_u", 1.0)
			var dn := clampf(burst_f / float(E.drain_frames), 0.0, 1.0)
			# (C1: the drain never more than drain_max of the light a frame)
			_drain = minf(dn, _drain + float(E.drain_max) * dt * fps)
			mat.set_shader_parameter("drain", _drain)
			energy_now = float(E.trigger) * (1.0 - _drain)
			var C := d("crescendo")
			var lu := clampf(burst_f / float(C.frames), 0.0, 1.0)
			var lift := float((C.lift_m as Array)[size]) * (1.0 - (1.0 - lu) * (1.0 - lu))
			if ribbon != null:
				ribbon.position.y = float(d("grid").lift_m) + lift
				ribbon.rotation.y = TAU * float(C.turn) * lu
				rmat.set_shader_parameter("energy", float(E.trigger) * (1.0 - lu) * (1.0 - lu))
				rmat.set_shader_parameter("fade", 1.0 - lu)
				ribbon.visible = lu < 1.0
			if _drain >= 1.0 and burst_f >= float(C.frames) * 2.0:
				phase = "scar"
				clock = 0.0
				scar_t = 0.0
				if ribbon != null:
					if ribbon.is_inside_tree():
						ribbon.queue_free()
					else:
						ribbon.free()
					ribbon = null
				mat.set_shader_parameter("scar", 1.0)
				mat.set_shader_parameter("warn_u", -1.0)
				mat.set_shader_parameter("drain", 0.0)
		"scar":
			scar_t += dt
			var S := d("scar")
			var g := clampf(1.0 - scar_t / maxf(glow_s, 0.001), 0.0, 1.0) if glow_s > 0.0 else 0.0
			mat.set_shader_parameter("scar_glow", float(E.fresh) * g * g)
			var dry_s := float(S.dry_s) if school == "water" else float(S.melt_s)
			mat.set_shader_parameter("dry", clampf(scar_t / dry_s, 0.0, 1.0) if school in ["water", "ice"] else 0.0)
			var fd := clampf((life_s - scar_t) / float(S.fade_s), 0.0, 1.0)
			mat.set_shader_parameter("fade", fd)
			energy_now = 0.0
			if scar_t >= life_s:
				_done()
		"expire":
			var ef := float(RuneFx.dict("rune.expire").fade_frames)
			var u2 := clampf(clock * fps / ef, 0.0, 1.0)
			energy_now = float(E.wait) * sk * (1.0 - u2) * (1.0 - u2)
			mat.set_shader_parameter("energy", energy_now)
			if u2 >= 1.0:
				var fd2 := clampf((life_s + ef / fps - clock) / float(d("scar").fade_s), 0.0, 1.0)
				mat.set_shader_parameter("fade", fd2)
				if clock >= life_s + ef / fps:
					_done()
	var step := int(floorf(clock * float(d("grid").fps_step)))
	var key := step * 8 + int(PHASES.get(phase, 0))
	if phase == "warn" or phase == "burst":
		key = int(clock * 240.0) * 8 + (3 if phase == "warn" else 4)   # (the flinch and the lift run at the render rate)
	if key != _step:
		_step = key
		_fill()
	if ring != null:
		ring.visible = phase in ["carve", "wait", "warn"] and not far
		if phase == "wait":
			ring.rotation.y = TAU * float((d("idle").telekinesis as Dictionary).ring_rps) * wait_t
		var rm := ring.material_override as StandardMaterial3D
		var arrive := clampf((carve_f - float(fr.carve)) / float(d("carve").settle_frames), 0.0, 1.0)
		rm.albedo_color = Color(1, 1, 1, arrive if phase != "warn" else 1.0)
	vox.set_fade(1.0 if phase != "scar" else clampf((life_s - scar_t) / float(d("scar").fade_s), 0.0, 1.0), dim)


func _done() -> void:
	phase = "done"
	visible = false
	if self_free:
		queue_free()


## The breath (3.2): 8 quantised levels on a 2 s period, quickening over the last rune.look.last_s.
func _breath() -> float:
	var W := RuneFx.dict("rune.wait")
	var lv := float(W.levels)
	var L := look()
	var life := wait_life if wait_life > 0.0 else Tuning.f("spell.duration_s.rune")
	var last := clampf((wait_t - (life - float(L.last_s))) / maxf(float(L.last_s), 0.001), 0.0, 1.0)
	var period := VfxData.f("vfx.form.rune.breathe_s") / lerpf(1.0, float(L.last_pulse_k), last)
	var w := 0.5 + 0.5 * sin(TAU * wait_t / period)
	return lerpf(float(W.low), float(W.high), floorf(w * (lv - 1.0) + 0.5) / (lv - 1.0))


## The chase's phase now (3.2): stepped (one letter / segment a step) for every school but telekinesis (smooth, its own
## school), with air's gust stutter.
func _chase_phase() -> float:
	var I: Dictionary = (d("idle") as Dictionary).get(school, {})
	var t := wait_t
	match school:
		"telekinesis":
			return fposmod(-t * float(I.lens_rps), 1.0)
		"air":
			var ge := float(I.gust_every_s)
			var gs := float(I.gust_s)
			var gusts := floorf(t / ge)
			var into := clampf(fposmod(t, ge) / gs, 0.0, 1.0)
			var tt := t + (gusts + into) * gs   # (a gust doubles the speed for gust_s)
			return _q(fposmod(-tt / float(I.chase_s), 1.0), 24.0)
		"blades":
			return _q(fposmod(-t * float(I.spin_rps), 1.0), float((I.slats as Array)[size]))
		"water":
			var nch := float((I.channels as Array)[size])
			return _q(fposmod(t / float(I.chase_s) / nch, 1.0), nch)
		"earth":
			return fposmod(t / float(I.chase_s), 1.0) * 1.6 - 0.3
	return _q(fposmod(t / float(I.get("chase_s", 1.0)), 1.0), 12.0)


static func _q(u: float, steps: float) -> float:
	return floorf(u * steps) / steps


# ------------------------------------------------------------------------------------------------ the matter (voxels)

## Rewrites the matter's MultiMesh buffers in place (allocated once at `_cap`): the raised relief, the school's matter, the
## motes, the above-floor tell; per phase.
func _fill() -> void:
	_nm = 0
	_ne = 0
	var fr: Dictionary = VfxData.dict("vfx.form.rune.frames")
	var arrive := clampf((carve_f - float(fr.carve)) / float(d("carve").settle_frames), 0.0, 1.0)
	if phase == "idle" or phase == "done":
		arrive = 0.0
	if phase in ["wait", "warn"]:
		arrive = 1.0
	var vm: Array = VfxData.arr("vfx.voxel_m")
	var S := float(vm[0])
	var Lc := float(vm[int(d("far").tell_cube)])
	var mk := float((d("matter").k as Array)[size])
	var cell := float(M.cell)
	var t := wait_t if phase == "wait" else clock
	var warn := warn_u if phase == "warn" else -1.0
	var bursting := phase == "burst"
	var scar := phase == "scar" or phase == "expire"
	var pal := VfxPalette.get_default()
	# The plate retains the caster's glyph. The paired figures take the
	# place of borrowed matter and travel with the warning pivot.
	if relief != null:
		if phase in ["wait", "warn", "carve", "burst"]:
			var flight := clampf(burst_f / float(d("crescendo").frames), 0.0, 1.0) if bursting else 0.0
			var age := wait_t + clock if phase == "warn" or bursting else t
			relief.draw(_relief_block, R, size, age, 1.0 if bursting else arrive, maxf(warn, 0.0),
				flight, dim, false, low or far)
		_commit()
		return
	# the raised relief (with its per-school arrival, flinch, crescendo and scar)
	var raised: Array = M.raised
	var n_r := raised.size()
	var ri := 0
	var keep_n := int(d("budget").scar_voxels) if scar else n_r   # (the scar keeps at most its budget, evenly: 2.5)
	for rv: Dictionary in raised:
		var p: Vector3 = rv.p
		var s := float(rv.s)
		var c: Color = rv.c
		var tag := String(rv.tag)
		var k_i := ri
		ri += 1
		if keep_n < n_r and int(floorf(float(k_i + 1) * keep_n / n_r)) == int(floorf(float(k_i) * keep_n / n_r)):
			continue
		if _in_hole(p):
			continue
		if far and not _is_tell(tag):
			continue
		var u_ar := float(k_i) / float(maxi(n_r, 1))
		match school:
			"earth":
				if tag.begins_with("tooth") or tag.begins_with("block"):
					# (the teeth push up in stepped jolts over the settle, one per 4 frames; they jolt a step at the warning)
					var ti := int(tag.substr(5)) if tag.begins_with("tooth") else 0
					var due := float(ti) / 14.0 if tag.begins_with("tooth") else 0.0
					var up := clampf(floorf((arrive - due) * 6.0) / 3.0, 0.0, 1.0) if phase == "carve" else 1.0
					p.y -= (1.0 - up) * (p.y + s * 0.5)
					if warn >= 0.0:
						p.y += cell
					if bursting:
						continue   # (the spikes burst out of the teeth: the burst draws them)
					if tag.begins_with("tooth") and not scar:
						# Three unequal rock strata. The split seam rises with
						# them, in place of three cubes mostly buried in the floor.
						var layer := clampi(3 - roundi(s / (2.0 * cell)), 0, 2)
						var a := atan2(p.x, -p.z)
						var h := R * (0.046 + 0.064 * _h(ti, seed, 113)) * up * (1.0 + maxf(warn, 0.0))
						if h > 0.001:
							var tilt := 0.16 * (2.0 * _h(ti, 1, 19) - 1.0)
							var axis := Basis(Vector3.UP, -a) * Basis(Vector3.BACK, tilt)
							var at := Vector3(p.x, 0, p.z) + axis.y * h * (layer + 0.45)
							var width := R * (0.20 - 0.045 * layer)
							_block(at, axis, Vector3(width, 1.08 * h, width * 0.85), c, 0.0)
						continue
					if scar and tag.begins_with("block"):
						var bx := int(tag.substr(5))
						p.x += (cell * 2.0) * (-1.0 if bx < 2 else 1.0)   # (the focal block split in two)
						c = c.darkened(0.25)
					elif scar:
						continue
			"blades":
				if tag.begins_with("slat"):
					var si := int(tag.substr(4))
					var ns := float((d("idle").blades.slats as Array)[size])
					if phase == "carve" and arrive < float(si) / ns:
						continue   # (they slide into their slots one after another)
					var I: Dictionary = d("idle").blades
					if phase == "wait":
						# (every ratchet_s the ring ticks a fraction of a cell: a stepped motion)
						var tk := floorf(wait_t / float(I.ratchet_s))
						var ang := (0.25 * cell / maxf(R, 0.1)) * fmod(tk, 4.0)
						p = Vector3(p.x * cos(ang) - p.z * sin(ang), p.y, p.x * sin(ang) + p.z * cos(ang))
					if warn >= 0.0:
						p.y += cell
					if not scar:
						# Thin alternating angled edges. They rise through the
						# existing ratchet and follow the scythe motion on release.
						var outer := p.y >= cell * 0.8 + (cell if warn >= 0.0 else 0.0)
						var height := R * (0.10 + 0.14 * _h(si, seed, 32)) if outer else R * 0.07
						height *= (1.0 + maxf(0.0, warn) * 0.7)
						var angle := atan2(p.x, -p.z)
						var grip := Vector3(p.x, 0, p.z)
						if bursting:
							var u := clampf(burst_f / 18.0, 0.0, 1.0)
							angle += u * 1.2
							grip = grip.rotated(Vector3.UP, -u * 1.2) * (1.0 - u * 0.55)
							grip.y += 0.35 * sin(PI * u)
						var edge := Basis(Vector3.UP, -angle) * Basis(Vector3.BACK, -0.46)
						_block(grip + edge.y * height * 0.5, edge, Vector3(R * 0.078, height, R * 0.034), c.lightened(0.12), 0.0, 0.9)
						continue
					if scar:
						if scar_t > float(d("scar").fallen_s):
							continue
						p.y = s * 0.25   # (fallen flat)
				if tag == "fin" and scar:
					continue
			"ice":
				if tag == "crystal" or tag == "facet":
					var g := clampf(floorf(arrive * 4.0) / 4.0, 0.0, 1.0) if phase == "carve" else 1.0
					s *= g
					if scar:
						s *= clampf(1.0 - scar_t / float(d("scar").melt_s), 0.0, 1.0)
					if bursting and tag == "crystal":
						continue
					if tag == "crystal" and not scar:
						# Taper the stacked facets towards a sharp tip. Roots
						# remain inside the hexagon even at the distant LOD.
						var layer := floori(p.y / cell)
						var a := atan2(p.x, -p.z)
						var height := _ice_step(a) * g * (1.0 + 0.5 * maxf(0.0, warn))
						if height > 0.001:
							var axis := Basis(Vector3.UP, -a) * Basis(Vector3.RIGHT, -0.16)
							var at := Vector3(p.x, 0, p.z) * 0.92 + axis.y * height * (layer + 0.48)
							var width := (0.122 - 0.037 * layer) * R
							_block(at, axis, Vector3(width, height * 1.06, width * 0.87), c.lightened(0.07 * layer), 0.0, 0.8)
						continue
			"air":
				if bursting and tag == "heap":
					p += Vector3(p.x, 0.0, p.z).normalized() * 0.4 * clampf(burst_f / 20.0, 0.0, 1.0)
			"telekinesis", "water":
				if phase == "carve":
					s *= clampf(arrive * 2.0, 0.0, 1.0)
		if s <= 0.001:
			continue
		if far:
			s = maxf(s, Lc)
		_put(p, s, c, float(rv.e), 1.0, float(rv.sheen))
	if phase == "done":
		_commit()
		return
	if not far and not scar:
		_school_matter(t, arrive, warn, mk, S, cell, pal)
	if far and phase in ["wait", "warn", "carve"]:
		_tell_far(t, Lc, pal)
	if phase in ["wait", "warn", "carve"] and arrive > 0.01:
		_rim_matter(wait_t + clock if phase == "warn" else t, arrive, maxf(0.0, warn), pal)
	if bursting:
		_letters()
	_commit()


func _relief_block(p: Vector3, axis: Basis, c: Color, e: float) -> void:
	if not _in_hole(p):
		_write(p, axis, c, e, 1.0, 0.4)


func _ice_step(angle: float) -> float:
	return R * (0.105 + 0.04 * sin(2.0 * angle + 0.5))


## Populate the empty spaces between the school's carved lines with solid
## material. These use the two existing instance buffers, including at 12 m.
func _rim_matter(t: float, arrive: float, warn: float, pal: VfxPalette) -> void:
	var lift := arrive * (1.0 + warn * 0.6)
	match school:
		"fire":
			var coal := pal.color("fire", "matter")
			var ember := pal.color("fire", "edge")
			var flame := pal.color("fire", "body")
			var hot := pal.color("fire", "accent")
			for k in 6:
				var angle := (k + 0.5) * PI / 3
				var base := _pt3(rad_to_deg(angle), R * 0.79)
				var axis := Basis(Vector3.UP, -angle)
				var flick := sin(t * 9.0 + k * 1.7)
				var height := R * lift * (0.16 + 0.13 * _h(k, seed, 101) + 0.045 * flick)
				var size_m := R * arrive
				var slant := sin(t * 6 + k) * 0.22
				if not far:
					_block(base, axis, Vector3(0.16, 0.07, 0.13) * size_m, coal, 0.0)
					# The two side flames rise out of phase across the coal.
					for side: float in [-1.0, 1.0]:
						var tongue := axis * Basis(Vector3.BACK, -side * 0.42 + slant)
						var h := height * (0.48 + 0.17 * flick * side)
						var at := base + axis.x * side * 0.032 * size_m + tongue.y * (h * 0.5)
						_block(at, tongue, Vector3(0.036 * size_m, h, 0.043 * size_m), ember.lerp(flame, 0.38), 0.94 + warn)
				var core := axis * Basis(Vector3.BACK, slant - 0.18)
				var curl := axis * Basis(Vector3.BACK, 0.40 - slant)
				var knee := base + core.y * height * 0.59
				_block(base.lerp(knee, 0.5), core, Vector3(0.075 * size_m, height * 0.62, 0.078 * size_m), flame, 1.04 + warn)
				_block(knee + curl.y * height * 0.19, curl, Vector3(0.033 * size_m, height * 0.41, 0.031 * size_m), hot, 1.14 + warn)
		"water", "air":
			var wet := school == "water"
			var count := 2 if wet else 3
			var steps := 4 if far else 6
			var body := pal.color(school, "body")
			var edge := pal.color(school, "core")
			for k in count:
				# Two breaking waves run against each other. Wind climbs
				# in three separated, narrowing ribbons around the spiral.
				var start := k * TAU / count + (0.36 * sin(t * 2.1 + k * PI) if wet else t * 1.2)
				for j in steps:
					var u := float(j) / (steps - 1)
					var a := start + u * (1.12 if wet else 0.85)
					var axis := Basis(Vector3.UP, -a)
					var radius := R * (0.80 - (0.04 if wet else 0.26) * u)
					var at := -axis.z * radius
					var size_m := R * arrive
					var width := radius * (1.28 if wet else 1.02) / (steps - 1)
					if wet:
						var h := R * lift * (0.045 + 0.21 * sin(PI * u * 0.86) * (0.77 + 0.23 * sin(4.0 * t - 5.0 * u)))
						_block(at + Vector3.UP * h * 0.47, axis, Vector3(width, h, 0.10 * size_m), body, 0.0, 0.9)
						_block(at + Vector3.UP * h + axis.z * 0.022, axis, Vector3(width, 0.042 * size_m, 0.072 * size_m), edge, 0.68 + warn)
					else:
						var gust := axis * Basis(Vector3.BACK, 0.42)
						at.y = R * lift * (0.045 + u * 0.32 + 0.03 * sin(t * 4.0 + k))
						_block(at, gust, Vector3(width, 0.048 * size_m, 0.05 * size_m),
							body.lerp(edge, u), 0.0, 0.5)
		"telekinesis":
			# Tilt floor slabs into the orbit, with the bright cut facing down.
			for k in 4:
				var angle := TAU * k / 4 + t * 0.49
				var axis := Basis(Vector3.UP, -angle) * Basis(Vector3.BACK, 0.56 * sin(angle + t))
				var at := _pt3(rad_to_deg(angle), R * (0.76 - warn * 0.42))
				at.y = R * lift * (0.23 + 0.085 * sin(t * 2.6 + float(k) * 1.7))
				var scale_m := R * arrive * (0.75 + 0.35 * _h(k, seed, 102))
				_block(at, axis, Vector3(0.16, 0.13, 0.11) * scale_m, scol("floor_lip"), 0.0)
				_block(at - axis.y * 0.075 * scale_m, axis, Vector3(0.17, 0.028, 0.12) * scale_m,
					pal.color("telekinesis", "body"), 1.5 + warn)


func _is_tell(tag: String) -> bool:
	match school:
		"earth":
			return tag.begins_with("tooth") or tag.begins_with("block")
		"ice":
			return tag == "crystal" or tag == "facet"
		"blades":
			return tag.begins_with("slat") or tag == "fin"
	return false


func _in_hole(p: Vector3) -> bool:
	for h: Vector4 in holes:
		if Vector2(p.x - h.x, p.z - h.y).length() < h.z:
			return true
	return false


## The school's own matter and motes (2.4) and its above-floor tell (2.4.1), near.
func _school_matter(t: float, arrive: float, warn: float, mk: float, S: float, cell: float, pal: VfxPalette) -> void:
	var I: Dictionary = (d("idle") as Dictionary).get(school, {})
	var anchors: Dictionary = M.anchors
	var step := int(floorf(t * float(d("grid").fps_step)))
	var bursting := phase == "burst"
	var mote_e := float(d("energy").mote_e)
	match school:
		"fire":
			var acc := pal.color("fire", "accent")
			var core := pal.color("fire", "core")
			var emb: Array = anchors.get("ember", [])
			var held := step / 4   # (re-rolled at 15 Hz, held 4 frames: bible 1.2)
			for k in int(float(emb.size()) * arrive):
				var q: Vector2 = emb[k]
				var on := _h(k, held, seed) < 0.75
				if not on and warn < 0.0:
					continue
				var fl := 1.0 + float(I.flick_amp) * sin(TAU * float(I.flick_hz) * t + float(k))
				var c := core if (warn >= 0.0 or _h(k, held, 3) < 0.25) else acc
				_put(Vector3(q.x * cell, cell * 0.3, q.y * cell), S, c, 1.6 * fl * (2.0 if warn >= 0.0 else 1.0), 0.0, 0.0)
			if bursting:
				return
			# the tell: 3-4 embers rising in a thin column from the M's spine to 0.4 m, re-spawned at the base
			var tn := int(I.tell_n)
			for k in tn:
				var u := fposmod(t / 1.1 + float(k) / float(tn), 1.0)
				var y := u * float(I.tell_h_m)
				var sz := S * (1.0 - 0.5 * u)
				_put(Vector3(sin(t * 3.0 + float(k)) * 0.02, y + 0.02, 0.0), sz, acc, mote_e * 2.4 * (1.0 - u * 0.7) * arrive, 0.0, 0.0)
			# motes off the triangle's corners (rune.recipe.fire.wait amount, accent at 40%)
			var nm := int(10.0 * mk)
			for k in nm:
				var corner := k % 3
				var cp := _pt3(120.0 * float(corner), (float(M.bi) - 2.0) * cell)
				var u := fposmod(t / 1.1 + _h(k, 1, seed), 1.0)
				_put(cp + Vector3((_h(k, 2, seed) - 0.5) * 0.12, u * 0.45, (_h(k, 3, seed) - 0.5) * 0.12), S * (1.0 - 0.5 * u), acc, mote_e * 2.0 * (1.0 - u) * arrive, 0.0, 0.0)
		"water":
			var wb := pal.color("water", "body")
			var core := pal.color("water", "core")
			var drops: Array = anchors.get("drop", [])
			for k in int(float(drops.size()) * arrive):
				var q: Vector2 = drops[k]
				var per := 0.9 + 0.4 * _h(k, 1, seed)
				var u := fposmod(t / per + _h(k, 2, seed), 1.0)
				var hgt := (0.03 + 0.03 * _h(k, 3, seed)) * (3.0 if warn >= 0.0 else 1.0)
				var y := hgt * 4.0 * u * (1.0 - u)
				if u > 0.85 and warn < 0.0:
					continue
				_put(Vector3(q.x * cell, y + S * 0.5, q.y * cell), S, wb.lerp(core, 0.15), 0.0, 1.0, 0.9)
			if bursting:
				return
			# the tell: a drip climbs from the focal to 0.25 m, hangs 2 frames, falls (g)
			var cyc := 1.2
			var u2 := fposmod(t, cyc) / cyc
			var H := float(I.tell_h_m)
			var y2 := H * clampf(u2 / 0.5, 0.0, 1.0)
			if u2 > 0.55:
				var tf := (u2 - 0.55) * cyc
				y2 = maxf(H - 0.5 * 9.8 * tf * tf, 0.0)
			var M_ := S * 2.0
			_put(Vector3(0.0, y2 + M_ * 0.5, 0.0), M_, wb, 0.0, 1.0, 0.9)
			_put(Vector3(0.0, y2 + M_ + S * 0.3, 0.0), S * 0.6, core, 1.4 * arrive, 0.0, 0.0)
		"earth":
			var dust := scol("dust")
			var teeth: Array = anchors.get("tooth", [])
			if teeth.is_empty() or bursting:
				return
			var gs := float(I.grit_s)
			var k := int(floorf(t / gs)) % teeth.size()
			var u := fposmod(t, gs) / gs
			var q: Vector2 = teeth[k]
			_put(Vector3(q.x * cell + 0.05, 0.08 * (1.0 - u * u), q.y * cell), S, dust, 0.0, 1.0, 0.0)
			# the tell: a grit puff hops 0.15 m off a tooth once per breath
			var br := VfxData.f("vfx.form.rune.breathe_s")
			var hu := fposmod(t, br) / 0.5
			if hu < 1.0 or warn >= 0.0:
				var hh := float(I.tell_h_m) * 4.0 * hu * (1.0 - hu) if warn < 0.0 else 0.08
				var q2: Vector2 = teeth[int(floorf(t / br)) % teeth.size()]
				for g in 3:
					_put(Vector3(q2.x * cell + 0.03 * float(g - 1), 0.08 + hh * (1.0 - 0.2 * float(g)), q2.y * cell + 0.02 * float(g)), S, dust.lightened(0.1), 0.0, 1.0, 0.0)
		"air":
			var dust := scol("dust")
			var spokes: Array = anchors.get("dust", [])
			var nm := int(12.0 * mk * arrive)
			var I_air: Dictionary = I
			for k in nm:
				# dust drawn inward along the arms, spiralling (the warning: sucked into the eye in 4 frames)
				var per := 1.4
				var u := fposmod(t / per + _h(k, 1, seed), 1.0)
				var r0 := float(M.bi) * float(M.cell) * (1.0 - u)
				var a := deg_to_rad(15.0 + 120.0 * float(k % 3)) + u * 2.2
				if warn >= 0.0:
					r0 *= 1.0 - clampf(warn * 1.5, 0.0, 1.0)
				_put(Vector3(sin(a) * r0, S * 0.5 + 0.01 * sin(u * PI), -cos(a) * r0), S, dust.lightened(0.15 * _h(k, 2, seed)), 0.0, 1.0, 0.0)
			if bursting:
				return
			# the tell: a dust whirl, 5-6 grit cubes spiralling up from the eye to 0.35 m and back, stuttering with the gusts
			var wn := int(I_air.whirl_n)
			for k in wn:
				var u := fposmod(t / 1.3 + float(k) / float(wn), 1.0)
				var y := float(I_air.tell_h_m) * sin(PI * u)
				var a := TAU * (u * 2.0 + float(k) / float(wn))
				var rr := 0.05 + 0.08 * u
				_put(Vector3(cos(a) * rr, y + S * 0.5, sin(a) * rr), S, dust.lightened(0.2), 0.0, 1.0, 0.0)
		"ice":
			var core := pal.color("ice", "core")
			var verts: Array = anchors.get("vertex", [])
			var gf := float(I.glint_frames) / RuneFx.FPS
			var gh := float(I.glint_s)
			var per := gf + gh
			var cur := int(floorf(t / per)) % maxi(verts.size(), 1)
			for k in verts.size():
				var on := k == cur and fposmod(t, per) < per
				if warn >= 0.0:
					on = true
				if not on or arrive < 1.0:
					continue
				var q: Vector2 = verts[k]
				var a := atan2(q.x, -q.y)
				var hgt := (3.0 if (k == 0 or k == 3) else 2.0) * _ice_step(a) * (1.0 + maxf(0.0, warn) * 0.5)
				var tip := Vector3(q.x, 0, q.y) * (cell * 0.92) + Basis(Vector3.UP, -a) * Basis(Vector3.RIGHT, -0.16).y * hgt
				if k == cur:
					_star(tip, S * 1.5, core, 2.2)
				else:
					_put(tip, S * 1.8, core, 2.2, 0.0, 0.0)
		"telekinesis":
			var floor_c := scol("floor_lip").darkened(0.35)
			var body := pal.color("telekinesis", "body")
			var socks: Array = anchors.get("socket", [])
			var cps: Array = I.chip_up_m
			var nc := socks.size()
			var orbits := 2 if size >= 2 else 1
			for o in orbits:
				for k in nc:
					var q: Vector2 = socks[k]
					var a0 := atan2(q.x, -q.y)
					var rr := q.length() * float(M.cell) * (1.0 if o == 0 else 1.15)
					var dir_ := 1.0 if o == 0 else -1.0
					var a := a0 + dir_ * TAU * float(I.chips_rps) * t
					var up := lerpf(float(cps[0]), float(cps[1]), _h(k, o, seed)) * arrive + float(I.bob_m) * sin(TAU * t / 2.0 + float(k))
					if warn >= 0.0:
						rr *= 1.0 - clampf(warn * 1.5, 0.0, 1.0)
					if bursting:
						up += 0.6 * clampf(burst_f / 30.0, 0.0, 1.0)
					var cs := lerpf(0.08, 0.1, _h(k, 4, seed))
					var cp := Vector3(sin(a) * rr, up + cs * 0.5, -cos(a) * rr)
					_put(cp, cs, floor_c.lerp(scol("floor_lip"), _h(k, 5, seed) * 0.4), 0.0, 1.0, 0.0)
					_put(cp - Vector3(0.0, cs * 0.5 + S * 0.3, 0.0), S, body, 1.6, 0.0, 0.0)   # (its violet under-rim)
					if o == 0 and not bursting:
						for s in 3:
							var w := (float(s) + 1.0) / 4.0
							_put(cp.lerp(Vector3(0.0, 0.02, 0.0), w), S * 0.5, body, 1.6 * 0.3, 0.0, 0.0)   # (the tether at 30%)
			if bursting:
				return
			# the tell: three chips hover over the heart at 0.3 m, a slow smooth bob
			for k in int(I.hover):
				var a := TAU * float(k) / float(I.hover) + t * 0.4
				var y := float(I.hover_m) * arrive + 0.015 * sin(TAU * t / 2.0 + float(k) * 2.0)
				var cp := Vector3(cos(a) * 0.08, y, sin(a) * 0.08)
				_put(cp, 0.06, floor_c, 0.0, 1.0, 0.0)
				_put(cp - Vector3(0.0, 0.04, 0.0), S, body, 1.8, 0.0, 0.0)
		"blades":
			var I_b: Dictionary = I
			var acc := pal_col("blades", "accent")
			var tips: Array = anchors.get("tip", [])
			if not tips.is_empty() and arrive >= 1.0:
				var q: Vector2 = tips[0]
				_star(Vector3(q.x * cell, 3.0 * cell + S, q.y * cell), S, acc, 1.8)
			# two steady glints on the side ends (accent at 40%), one flash every flash_s; the warning: all glint at once
			var rr := (float(M.Rc) - 2.0) * cell
			for sg: float in [-1.0, 1.0]:
				_put(Vector3(sg * rr, 2.0 * cell + S, 0.0), S * 1.5, acc, float(I_b.side_glint_e) * 4.0 * arrive, 0.0, 0.0)
			var fl := fposmod(t, float(I_b.flash_s)) < 4.0 / RuneFx.FPS
			if fl or warn >= 0.0:
				var a := -TAU * float(I_b.spin_rps) * t
				_star(Vector3(sin(a) * rr, 2.0 * cell + S, -cos(a) * rr), S * 1.5, pal_col("blades", "core"), 3.0)
			if warn >= 0.0:
				var slats: Array = anchors.get("slat", [])
				for k in range(0, slats.size(), 2):
					var q2: Vector2 = slats[k]
					_put(Vector3(q2.x * cell, 2.0 * cell + S, q2.y * cell), S * 1.5, acc, 2.4, 0.0, 0.0)


## Far (4.1, 2.4.1): only the above-floor tell, at L, plus the raised tells the relief already drew.
func _tell_far(t: float, Lc: float, pal: VfxPalette) -> void:
	var cell := float(M.cell)
	match school:
		"fire":
			var u := fposmod(t / 1.1, 1.0)
			_put(Vector3(0.0, 0.05 + u * 0.35, 0.0), Lc * (1.0 - 0.4 * u), pal.color("fire", "accent"), 1.4 * (1.0 - 0.5 * u), 0.0, 0.0)
		"water":
			var u2 := fposmod(t, 1.2) / 1.2
			# Keep the distant droplet above the engraved wave, even
			# between bounces at the shallow angle of a standing eye.
			var lift := float(d("far").water_lift_m)
			_put(Vector3(0.0, lift + 0.2 * sin(PI * clampf(u2 / 0.55, 0.0, 1.0)), 0.0), Lc, pal.color("water", "core"), 1.0, 0.0, 0.0)
		"air":
			for k in 2:
				var a := TAU * (t / 1.3 + 0.5 * float(k))
				_put(Vector3(cos(a) * 0.08, 0.15 + 0.1 * float(k), sin(a) * 0.08), Lc, scol("dust").lightened(0.2), 0.0, 1.0, 0.0)
		"telekinesis":
			for k in 3:
				var a := TAU * float(k) / 3.0 + t * 0.4
				_put(Vector3(cos(a) * 0.1, 0.3, sin(a) * 0.1), Lc, pal.color("telekinesis", "body"), 1.2, 0.0, 0.0)
		"blades":
			var rr := (float(M.Rc) - 2.0) * cell
			for sg: float in [-1.0, 1.0]:
				_put(Vector3(sg * rr, 0.06, 0.0), Lc * 0.6, pal_col("blades", "accent"), 1.4, 0.0, 0.0)
		"earth", "ice":
			pass


## The crescendo's letter-voxels (3.4, critic fix 6): at most rune.sigil.matter.letters sampled evenly from the band's
## script, lifting with the ribbon, a quarter turn, fading by energy (C1); stone falls, grit scatters, spray falls.
func _letters() -> void:
	var cells: Array = M.script
	if cells.is_empty():
		return
	var C := d("crescendo")
	var nmax := mini(int(d("matter").letters), cells.size())
	var stride := float(cells.size()) / float(nmax)
	var lu := clampf(burst_f / float(C.frames), 0.0, 1.0)
	var lift := float((C.lift_m as Array)[size]) * (1.0 - (1.0 - lu) * (1.0 - lu))
	var turn := TAU * float(C.turn) * lu
	var cell := float(M.cell)
	var e := float(d("energy").trigger) * (1.0 - lu) * (1.0 - lu)
	var after := maxf(burst_f - float(C.frames), 0.0) / RuneFx.FPS
	var col := pal_col(school, "core").lerp(pal_col(school, "body"), 0.4)
	var vm: Array = VfxData.arr("vfx.voxel_m")
	var S := float(vm[0])
	for k in nmax:
		var c: Vector2i = cells[int(float(k) * stride)]
		var p := Vector2(c) * cell
		var a := atan2(p.y, p.x) + turn
		var r := p.length()
		var q := Vector3(cos(a) * r, lift, sin(a) * r)
		match school:
			"earth":
				q.y = maxf(lift - 0.5 * float(C.fall_g) * after * after, S * 0.5)
				_put(q, S * 1.4, pal_col("earth", "accent"), 0.0, 1.0, 0.0)
				continue
			"air":
				q += Vector3(cos(a), 0.0, sin(a)) * after * 1.2
				_put(q, S, scol("dust").lightened(0.2), 0.0, 1.0, 0.0)
				continue
			"water":
				q.y = maxf(lift - 0.5 * 9.8 * after * after, 0.0)
			"blades":
				col = pal_col("blades", "body")
		if e > 0.02:
			_put(q, S, col, e, 0.0, 0.0)


func _star(p: Vector3, S: float, c: Color, e: float) -> void:
	_put(p, S, c, e, 0.0, 0.0)
	for dd: Vector3 in [Vector3(S, 0, 0), Vector3(-S, 0, 0), Vector3(0, 0, S), Vector3(0, 0, -S), Vector3(0, S, 0)]:
		_put(p + dd * 0.9, S * 0.5, c, e * 0.6, 0.0, 0.0)


static func _pt3(psi_deg: float, r: float) -> Vector3:
	var q := _pt(psi_deg, r)
	return Vector3(q.x, 0.0, q.y)


## One cube into the matter (e = 0) or energy (e > 0) buffer, in place.
func _put(p: Vector3, s: float, c: Color, e: float, bevel: float, sheen: float) -> void:
	_write(p, Basis.from_scale(Vector3.ONE * s), c, e, bevel, sheen)


func _block(p: Vector3, axis: Basis, dimensions: Vector3, c: Color, e: float, sheen := 0.0) -> void:
	_write(p, axis * Basis.from_scale(dimensions), c, e, 1.0, sheen)


func _write(p: Vector3, axis: Basis, c: Color, e: float, bevel: float, sheen: float) -> void:
	var energy := e > 0.0
	var mm: MultiMesh = vox.light.multimesh if energy else vox.multimesh
	var i := _ne if energy else _nm
	if i >= _cap:
		return
	mm.set_instance_transform(i, Transform3D(axis, p))
	mm.set_instance_color(i, c)
	mm.set_instance_custom_data(i, Color(e, 0.0 if energy else bevel, sheen, 0.0))
	if energy:
		_ne += 1
	else:
		_nm += 1


func _commit() -> void:
	vox.multimesh.visible_instance_count = _nm
	vox.light.multimesh.visible_instance_count = _ne
	vox.count = _nm + _ne
	vox.matter_count = _nm
	vox.light_count = _ne
	var key := "wait" if phase in ["wait", "warn"] else ("carve" if phase == "carve" else ("burst" if phase == "burst" else "scar"))
	_peak_vox[key] = maxi(int(_peak_vox.get(key, 0)), _nm + _ne)


# ------------------------------------------------------------------------------------------------ the cost (2.5)

## Draw calls now: the plate, the matter and energy meshes (when they hold cubes), the floating ring, the ribbon.
func draws() -> int:
	var n := 1 if plate != null and plate.visible and phase != "done" else 0
	n += int(_nm > 0) + int(_ne > 0)
	if ring != null and ring.visible:
		n += 1
	if ribbon != null and ribbon.visible:
		n += 1
	return n


func voxels() -> int:
	return _nm + _ne


func peak_voxels(ph: String) -> int:
	return int(_peak_vox.get(ph, 0))


## The waiting inlay's emissive area (m2) at its energy relative to the old glyph's (bible 6.11's overdraw measure).
func emissive_m2() -> float:
	var st: Dictionary = M.stats
	var c := float(M.cell)
	return float(st.lit) * c * c * energy_now / maxf(float(d("energy").wait), 0.001) * VfxData.f("vfx.form.rune.wait_energy")
