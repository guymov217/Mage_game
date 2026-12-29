class_name VfxPalette
extends Resource
## The CVD-safe palette and value ladder of the six MVP schools (docs/style/spell_vfx_bible.md 2.1-2.3), as a Resource
## the effects read their colours from, never a literal in a script. Hue is the third signal: every school owns a step on
## the value ladder (its rendered median L*) and a pattern; the gate (bible 2.3) checks that body swatches stay apart by
## CIEDE2000 under normal vision and the three Machado (2009, severity 1.0) colour-vision deficiencies.
##   VfxPalette.get_default().color("fire", "core")
## The colour science (sRGB <-> linear, CIELAB D65, CIEDE2000, Machado matrices) is the same as tools/vfx_concept_boards.py,
## so the lab's measurement of engine renders and the boards' measurement of paintings agree.

## School contact and ground glyph colours, independent of the live duel scene.
const IMPACT := {
	"fire": ["ff531b", "ffd665"], "water": ["1777ea", "96ecff"], "earth": ["a76635", "ffc779"],
	"air": ["80d9ba", "f3fff3"], "ice": ["2dc9eb", "defaff"], "lightning": ["ffb413", "ffffac"],
	"telekinesis": ["9536eb", "ffc0ff"], "levitation": ["bc83f9", "fff0ff"], "metal": ["7293bb", "ebf5ff"],
	"psychic": ["f13e9d", "ffb5e8"], "shadow": ["37205d", "ad78ff"], "necromancy": ["36c789", "efffd3"],
	"life": ["74d538", "fff191"], "blood": ["ca143b", "ff6971"], "arcane": ["557dff", "bffbff"],
	"time": ["ed9c23", "fff5b4"], "blades": ["a1b5dd", "ffffff"], "gravity": ["6138c2", "bd9aff"],
	"space": ["0dadaa", "9ffff4"], "alchemy": ["65c137", "f6ff6a"], "size": ["ed8023", "ffeab0"],
	"illusion": ["7558ef", "ffd0ff"], "sound": ["10bab8", "d6ffef"], "nature": ["288f4d", "c4fb79"],
	"light": ["ffcf33", "fffbd3"], "animation": ["b36f40", "ffc98d"], "beasts": ["c35018", "ffce70"],
	"chaos": ["e12f9b", "ffef3c"]
}

const LAYERS := ["core", "body", "edge", "accent", "matter", "light"]
const MODES := ["normal", "deutan", "protan", "tritan"]
const MACHADO := {
	"protan": [[0.152286, 1.052583, -0.204868], [0.114503, 0.786281, 0.099216], [-0.003882, -0.048116, 1.051998]],
	"deutan": [[0.367322, 0.860646, -0.227968], [0.280085, 0.672501, 0.047413], [-0.011820, 0.042940, 0.968881]],
	"tritan": [[1.255528, -0.076749, -0.178779], [-0.078411, 0.930809, 0.147602], [0.004733, 0.691367, 0.303900]],
}

## school id -> {layer -> Color}
@export var colors: Dictionary = {}
## school id -> target rendered median L*
@export var ladder: Dictionary = {}
## school id -> the pattern that carries the school in greyscale (bible 2.3)
@export var patterns: Dictionary = {}
## the MVP schools in ladder order (brightest first)
@export var order: Array = []

static var _default: VfxPalette = null


static func get_default() -> VfxPalette:
	if _default == null:
		_default = from_data()
	return _default


## The palette read from data/vfx.json.
static func from_data() -> VfxPalette:
	var p := VfxPalette.new()
	p.order = VfxData.arr("vfx.mvp_schools").duplicate()
	# A Bolt may already have a dedicated look while other forms still use a stand-in.
	# Keep the measured six-school ladder separate from the colours the director can draw.
	for sid: String in VfxData.arr("vfx.bolt_schools"):
		var pal: Dictionary = VfxData.school(sid, "palette")
		var cs := {}
		for layer: String in LAYERS:
			cs[layer] = Color.html(String(pal.get(layer, "#ff00ff")))
		p.colors[sid] = cs
		p.ladder[sid] = float(VfxData.school(sid, "ladder_L"))
		p.patterns[sid] = String(VfxData.school(sid, "pattern"))
	return p


func has_school(sid: String) -> bool:
	return colors.has(sid)


## A school's colour for a layer; an unknown school falls back to the neutral chalk (never a crash, never magenta).
func color(sid: String, layer: String) -> Color:
	if not colors.has(sid):
		return VfxData.col("vfx.ref_chalk")
	return (colors[sid] as Dictionary).get(layer, Color.WHITE)


# ------------------------------------------------------------------------------------------------ colour science

static func lin(c: float) -> float:
	return c / 12.92 if c <= 0.04045 else pow((c + 0.055) / 1.055, 2.4)


static func unlin(c: float) -> float:
	c = clampf(c, 0.0, 1.0)
	return 12.92 * c if c <= 0.0031308 else 1.055 * pow(c, 1.0 / 2.4) - 0.055


## A colour as seen under `mode` ("normal", "deutan", "protan", "tritan", "grey"), in sRGB.
static func simulate(c: Color, mode: String) -> Color:
	if mode == "normal":
		return c
	var r := lin(c.r)
	var g := lin(c.g)
	var b := lin(c.b)
	if mode == "grey":
		var y := unlin(0.2126 * r + 0.7152 * g + 0.0722 * b)
		return Color(y, y, y)
	var m: Array = MACHADO[mode]
	var o := []
	for row: Array in m:
		o.append(unlin(float(row[0]) * r + float(row[1]) * g + float(row[2]) * b))
	return Color(float(o[0]), float(o[1]), float(o[2]))


## CIELAB (D65) of an sRGB colour: Vector3(L*, a*, b*).
static func lab(c: Color) -> Vector3:
	var r := lin(c.r)
	var g := lin(c.g)
	var b := lin(c.b)
	var x := (0.4124 * r + 0.3576 * g + 0.1805 * b) / 0.95047
	var y := 0.2126 * r + 0.7152 * g + 0.0722 * b
	var z := (0.0193 * r + 0.1192 * g + 0.9505 * b) / 1.08883
	var fx := _labf(x)
	var fy := _labf(y)
	var fz := _labf(z)
	return Vector3(116.0 * fy - 16.0, 500.0 * (fx - fy), 200.0 * (fy - fz))


static func _labf(t: float) -> float:
	return pow(t, 1.0 / 3.0) if t > 216.0 / 24389.0 else (24389.0 / 27.0 * t + 16.0) / 116.0


static func lstar(c: Color) -> float:
	return lab(c).x


## CIEDE2000 between two CIELAB colours.
static func de2000(a: Vector3, b: Vector3) -> float:
	var c1 := Vector2(a.y, a.z).length()
	var c2 := Vector2(b.y, b.z).length()
	var cb := (c1 + c2) * 0.5
	var g := 0.5 * (1.0 - sqrt(pow(cb, 7.0) / (pow(cb, 7.0) + pow(25.0, 7.0))))
	var a1p := (1.0 + g) * a.y
	var a2p := (1.0 + g) * b.y
	var c1p := Vector2(a1p, a.z).length()
	var c2p := Vector2(a2p, b.z).length()
	var h1p := fposmod(rad_to_deg(atan2(a.z, a1p)), 360.0)
	var h2p := fposmod(rad_to_deg(atan2(b.z, a2p)), 360.0)
	var dlp := b.x - a.x
	var dcp := c2p - c1p
	var dh := h2p - h1p
	if c1p * c2p == 0.0:
		dh = 0.0
	elif dh > 180.0:
		dh -= 360.0
	elif dh < -180.0:
		dh += 360.0
	var dhp := 2.0 * sqrt(c1p * c2p) * sin(deg_to_rad(dh * 0.5))
	var lbp := (a.x + b.x) * 0.5
	var cbp := (c1p + c2p) * 0.5
	var hbp: float
	if c1p * c2p == 0.0:
		hbp = h1p + h2p
	elif absf(h1p - h2p) <= 180.0:
		hbp = (h1p + h2p) * 0.5
	elif h1p + h2p < 360.0:
		hbp = (h1p + h2p + 360.0) * 0.5
	else:
		hbp = (h1p + h2p - 360.0) * 0.5
	var t := 1.0 - 0.17 * cos(deg_to_rad(hbp - 30.0)) + 0.24 * cos(deg_to_rad(2.0 * hbp)) + 0.32 * cos(deg_to_rad(3.0 * hbp + 6.0)) - 0.20 * cos(deg_to_rad(4.0 * hbp - 63.0))
	var dth := 30.0 * exp(-pow((hbp - 275.0) / 25.0, 2.0))
	var rc := 2.0 * sqrt(pow(cbp, 7.0) / (pow(cbp, 7.0) + pow(25.0, 7.0)))
	var sl := 1.0 + 0.015 * pow(lbp - 50.0, 2.0) / sqrt(20.0 + pow(lbp - 50.0, 2.0))
	var sc := 1.0 + 0.045 * cbp
	var sh := 1.0 + 0.015 * cbp * t
	var rt := -sin(deg_to_rad(2.0 * dth)) * rc
	return sqrt(pow(dlp / sl, 2.0) + pow(dcp / sc, 2.0) + pow(dhp / sh, 2.0) + rt * (dcp / sc) * (dhp / sh))


## The closest pair of `cols` (name -> Color) under `mode`: [dE, name_a, name_b].
static func closest_pair(cols: Dictionary, mode: String) -> Array:
	var names := cols.keys()
	var best := [INF, "", ""]
	for ia in names.size():
		for ib in range(ia + 1, names.size()):
			var la := lab(simulate(cols[names[ia]], mode))
			var lb := lab(simulate(cols[names[ib]], mode))
			var d := de2000(la, lb)
			if d < float(best[0]):
				best = [d, names[ia], names[ib]]
	return best


## The swatch gate (bible 2.3): per mode, the closest pair of body swatches. {mode: [dE, a, b]}
func swatch_gate(layer := "body") -> Dictionary:
	var cols := {}
	for sid: String in order:
		cols[sid] = color(sid, layer)
	var out := {}
	for mode: String in MODES:
		out[mode] = closest_pair(cols, mode)
	return out


## The ladder's own check: targets ordered, adjacent steps at least `step` L* apart. Returns the smallest step.
func ladder_min_step() -> float:
	var vals := []
	for sid: String in order:
		vals.append(float(ladder[sid]))
	var m := INF
	for k in range(1, vals.size()):
		m = minf(m, float(vals[k - 1]) - float(vals[k]))
	return m
