class_name NfData
extends RefCounted
## The numbers of the three new forms' effects (Mark, Tether, Orbit; bible 4.7-4.9): data/vfx_new_forms.json, the same
## shape as data/vfx.json ({value, doc} or {value, impl: true}). A missing key is an error, never a silent default.

const DATA := "res://data/vfx_new_forms.json"

static var _table: Dictionary = {}


static func _load() -> void:
	if not _table.is_empty():
		return
	var fa := FileAccess.open(DATA, FileAccess.READ)
	if fa == null:
		push_error("NfData: %s missing" % DATA)
		return
	var parsed: Variant = JSON.parse_string(fa.get_as_text())
	if parsed is Dictionary:
		_table = parsed


static func has(key: String) -> bool:
	_load()
	return _table.has(key)


static func entry(key: String) -> Dictionary:
	_load()
	return _table.get(key, {})


static func value(key: String) -> Variant:
	_load()
	if not _table.has(key):
		push_error("NfData: no key '%s' in %s" % [key, DATA])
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


## The entry of `key` picked by the size class (an array of three).
static func by_size(key: String, size: int) -> float:
	var a := arr(key)
	return float(a[clampi(size, 0, a.size() - 1)]) if not a.is_empty() else 0.0


## `key`'s per-school dictionary entry for `school` (an empty dictionary when the school has none).
static func school(key: String, sc: String) -> Variant:
	return dict(key).get(sc, {})


static func keys() -> Array:
	_load()
	return _table.keys().filter(func(k: String) -> bool: return not k.begins_with("_"))
