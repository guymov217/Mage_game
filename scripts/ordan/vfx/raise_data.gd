class_name RaiseData
extends RefCounted
## The RAISE form's numbers (data/vfx_raise.json; bible 4.6), in data/vfx.json's shape ({value, doc} or {value, impl}).
## Its own file so the form branches merge cleanly (bible 8.2). A missing key is an error, never a silent default.
##   RaiseData.dict("raise.frames").disc -> 18

const PATH := "res://data/vfx_raise.json"

static var _table: Dictionary = {}


static func _load() -> void:
	if not _table.is_empty():
		return
	var fa := FileAccess.open(PATH, FileAccess.READ)
	if fa == null:
		push_error("RaiseData: %s missing" % PATH)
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
		push_error("RaiseData: no key '%s' in %s" % [key, PATH])
		return null
	return (_table[key] as Dictionary).get("value")


static func f(key: String) -> float:
	return float(value(key))


static func arr(key: String) -> Array:
	var v: Variant = value(key)
	return v if v is Array else []


static func dict(key: String) -> Dictionary:
	var v: Variant = value(key)
	return v if v is Dictionary else {}


## An array entry's element `idx` (clamped): the per-size tables (small, medium, great).
static func at(key: String, idx: int) -> float:
	var a := arr(key)
	if a.is_empty():
		return 0.0
	return float(a[clampi(idx, 0, a.size() - 1)])


## A school's shape entry: RaiseData.school("earth").cracks -> 3.
static func school(id: String) -> Dictionary:
	return (dict("raise.school")).get(id, {})


static func keys() -> Array:
	_load()
	return _table.keys().filter(func(k: String) -> bool: return not k.begins_with("_"))


static func entry(key: String) -> Dictionary:
	_load()
	return _table.get(key, {})
