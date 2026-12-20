class_name VfxData
extends RefCounted
## Every number the spell effects play by, from data/vfx.json (the same shape as data/tuning.json: {value, doc} or
## {value, impl: true}; doc = the section of docs/style/spell_vfx_bible.md or docs/DESIGN.md it comes from).
## VfxData.f("vfx.budget.emitters") -> 24. A missing key is an error, never a silent default.
## Numbers that belong to the spells themselves (spell.size_radius, cover.strong_hit_J...) are read from Tuning, never
## copied here (bible 8.1).

static var _table: Dictionary = {}


static func _load() -> void:
	if not _table.is_empty():
		return
	var fa := FileAccess.open("res://data/vfx.json", FileAccess.READ)
	if fa == null:
		push_error("VfxData: data/vfx.json missing")
		return
	var parsed: Variant = JSON.parse_string(fa.get_as_text())
	if parsed is Dictionary:
		_table = parsed


static func has(key: String) -> bool:
	_load()
	return _table.has(key)


static func value(key: String) -> Variant:
	_load()
	if not _table.has(key):
		push_error("VfxData: no key '%s' in data/vfx.json" % key)
		return null
	return (_table[key] as Dictionary).get("value")


static func f(key: String) -> float:
	return float(value(key))


static func i(key: String) -> int:
	return int(value(key))


static func s(key: String) -> String:
	return str(value(key))


static func arr(key: String) -> Array:
	var v: Variant = value(key)
	return v if v is Array else []


static func dict(key: String) -> Dictionary:
	var v: Variant = value(key)
	return v if v is Dictionary else {}


## A "#rrggbb" entry as a Color.
static func col(key: String) -> Color:
	return Color.html(s(key))


## An array entry's element `idx` (clamped), as a float: the per-size tables (small, medium, great).
static func at(key: String, idx: int) -> float:
	var a := arr(key)
	if a.is_empty():
		return 0.0
	return float(a[clampi(idx, 0, a.size() - 1)])


## A school's entry: VfxData.school("fire", "light") -> {energy, range, ...}.
static func school(id: String, what: String) -> Variant:
	return value("vfx.school.%s.%s" % [id, what])


static func keys() -> Array:
	_load()
	return _table.keys().filter(func(k: String) -> bool: return not k.begins_with("_"))


static func entry(key: String) -> Dictionary:
	_load()
	return _table.get(key, {})
