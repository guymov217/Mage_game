class_name FxRecipes
extends RefCounted
## The emitter recipes of the schools (data/vfx.json "vfx.recipe.<school>.<role>"): which secondaries each beat throws,
## in the school's colours (palette layers), motion law and size mix (bible 2.2, 4.x). This turns the data into
## VoxelEmitter specs: arrays to vectors, layer names to colours, the medium count scaled by the size class and charge
## (bible 3.3: secondaries x1 / x1.6 / x2.6, x charge). Extra keys, read by the caller, not the emitter:
##   world_up  the emitter keeps the world's axes (fire rises, drops fall), never the aim's
##   offset    where it sits from its anchor (local to the anchor's frame; world axes when world_up)
##   delay_s   it starts this long after the beat

const VEC3 := ["extents", "direction", "gravity", "sizes", "mix", "weights", "offset"]
const VEC2 := ["speed", "spin"]
const EXTRA := ["world_up", "offset", "delay_s"]


## The specs of `school`'s `role` (orb, release, travel, impact, tail) or of a shared recipe ("surface.stone", "gather"...).
## `mult`: the count multiplier (size, charge, variant, clutter). `pal`: colours. `desat`: crumble's saturation x.
static func specs(key: String, mult := 1.0, pal: VfxPalette = null, school := "", desat := 1.0) -> Array:
	if pal == null:
		pal = VfxPalette.get_default()
	var k := "vfx.recipe." + key
	if not VfxData.has(k):
		return []
	var out := []
	for raw: Dictionary in VfxData.arr(k):
		out.append(to_spec(raw, mult, pal, school, desat))
	return out


static func to_spec(raw: Dictionary, mult: float, pal: VfxPalette, school: String, desat := 1.0) -> Dictionary:
	var sp := {}
	for key: String in raw:
		var v: Variant = raw[key]
		if VEC3.has(key) and v is Array:
			sp[key] = Vector3(float(v[0]), float(v[1]), float(v[2]))
		elif VEC2.has(key) and v is Array:
			sp[key] = Vector2(float(v[0]), float(v[1]))
		elif key == "colors":
			var cs := []
			for c in v:
				cs.append(_desat(_col(String(c), pal, school), desat))
			sp[key] = cs
		elif key == "underglow":
			sp[key] = _col(String(v), pal, school)
		else:
			sp[key] = v
	if sp.has("amount"):
		sp["amount"] = maxi(1, int(round(float(sp.amount) * mult)))
	return sp


static func _col(c: String, pal: VfxPalette, school: String) -> Color:
	if c.begins_with("#"):
		return Color.html(c)
	return pal.color(school, c)


static func _desat(c: Color, k: float) -> Color:
	if k >= 1.0:
		return c
	var g := c.get_luminance()
	return Color(lerpf(g, c.r, k), lerpf(g, c.g, k), lerpf(g, c.b, k), c.a)


## The secondary count multiplier of a cast (bible 3.3).
static func count_mult(size: int, charge: float) -> float:
	return VfxData.at("vfx.size.secondary_mult", size) * maxf(charge, 1.0)


## A spec without the caller's keys (what VoxelEmitter.make takes).
static func emitter_spec(sp: Dictionary) -> Dictionary:
	var e := sp.duplicate()
	for k: String in EXTRA:
		e.erase(k)
	return e
