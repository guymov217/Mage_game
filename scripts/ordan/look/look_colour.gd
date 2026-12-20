class_name LookColour
extends RefCounted
## Colour measurement for the wizard maker's swatches (docs/style/title_and_maker.md 4.6): CIELAB on sRGB D65 and the
## CIEDE2000 difference, the same maths as tools/colour_de.py. Used by the catalogue's tests and by LookData's
## house-pair rule (hue, chroma and lightness of the robe and the trim).


static func hex(h: String) -> Color:
	return Color.html(h)


static func _lin(c: float) -> float:
	return c / 12.92 if c <= 0.04045 else pow((c + 0.055) / 1.055, 2.4)


## [L*, a*, b*] of an sRGB colour.
static func lab(c: Color) -> Vector3:
	var r := _lin(c.r)
	var g := _lin(c.g)
	var b := _lin(c.b)
	var x := (r * 0.4124564 + g * 0.3575761 + b * 0.1804375) / 0.95047
	var y := r * 0.2126729 + g * 0.7151522 + b * 0.0721750
	var z := (r * 0.0193339 + g * 0.1191920 + b * 0.9503041) / 1.08883
	var f := func(t: float) -> float: return pow(t, 1.0 / 3.0) if t > 0.008856 else 7.787 * t + 16.0 / 116.0
	var fx: float = f.call(x)
	var fy: float = f.call(y)
	var fz: float = f.call(z)
	return Vector3(116.0 * fy - 16.0, 500.0 * (fx - fy), 200.0 * (fy - fz))


## [L*, C*, h (degrees 0..360)].
static func lch(c: Color) -> Vector3:
	var l := lab(c)
	return Vector3(l.x, Vector2(l.y, l.z).length(), fposmod(rad_to_deg(atan2(l.z, l.y)), 360.0))


## CIEDE2000 between two colours.
static func de(c1: Color, c2: Color) -> float:
	var l1 := lab(c1)
	var l2 := lab(c2)
	var cb := (Vector2(l1.y, l1.z).length() + Vector2(l2.y, l2.z).length()) * 0.5
	var g := 0.5 * (1.0 - sqrt(pow(cb, 7.0) / (pow(cb, 7.0) + pow(25.0, 7.0))))
	var a1p := (1.0 + g) * l1.y
	var a2p := (1.0 + g) * l2.y
	var c1p := Vector2(a1p, l1.z).length()
	var c2p := Vector2(a2p, l2.z).length()
	var h1p := fposmod(rad_to_deg(atan2(l1.z, a1p)), 360.0)
	var h2p := fposmod(rad_to_deg(atan2(l2.z, a2p)), 360.0)
	var dlp := l2.x - l1.x
	var dcp := c2p - c1p
	var dhp := 0.0
	if c1p * c2p != 0.0:
		dhp = h2p - h1p
		if dhp > 180.0:
			dhp -= 360.0
		elif dhp < -180.0:
			dhp += 360.0
	var d_hp := 2.0 * sqrt(c1p * c2p) * sin(deg_to_rad(dhp * 0.5))
	var lbp := (l1.x + l2.x) * 0.5
	var cbp := (c1p + c2p) * 0.5
	var hbp := h1p + h2p
	if c1p * c2p != 0.0:
		if absf(h1p - h2p) <= 180.0:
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
	return sqrt(pow(dlp / sl, 2.0) + pow(dcp / sc, 2.0) + pow(d_hp / sh, 2.0) + rt * (dcp / sc) * (d_hp / sh))


static func hue_in(h: float, r: Array) -> bool:
	var lo := float(r[0])
	var hi := float(r[1])
	return (h >= lo and h <= hi) if lo <= hi else (h >= lo or h <= hi)
