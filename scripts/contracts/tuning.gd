class_name Tuning
extends RefCounted
## Every number Ordan plays by, from data/tuning.json (each one points to its section in docs/DESIGN.md).
## Tuning.f("casting.comma_pause_s") -> 0.4. A missing key is an error, never a silent default.

static var _table: Dictionary = {}


static func _load() -> void:
	if not _table.is_empty():
		return
	var f := FileAccess.open("res://data/tuning.json", FileAccess.READ)
	if f == null:
		push_error("Tuning: data/tuning.json missing")
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if parsed is Dictionary:
		_table = parsed


static func value(key: String) -> Variant:
	_load()
	if not _table.has(key):
		push_error("Tuning: no key '%s' in data/tuning.json" % key)
		return null
	return (_table[key] as Dictionary).get("value")


static func f(key: String) -> float:
	return float(value(key))


static func i(key: String) -> int:
	return int(value(key))


static func arr(key: String) -> Array:
	var v: Variant = value(key)
	return v if v is Array else []


static func keys() -> Array:
	_load()
	return _table.keys().filter(func(k: String) -> bool: return not k.begins_with("_"))


static func entry(key: String) -> Dictionary:
	_load()
	return _table.get(key, {})
