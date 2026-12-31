class_name GlyphBank
extends RefCounted
## The symbols the recognizer knows: data/glyphs.json (templates, closed, mirror, winding) joined with data/schools.json
## (school, colour, MVP, academy). One shared QPointRecognizer holds the templates; a symbol's LUTs are built the first
## time a recognition asks for it (~3 ms per template, once per run), so tools that only use the 7 MVP symbols never pay
## for the other 21. Calibration drawings ("כיול": the player draws each symbol three times) belong to one player: they
## go into that player's Recognizer (Recognizer.add_player_template, a fork of the shared bank), never into the shared
## bank, and live only in memory (the caller persists them).

static var _glyphs: Dictionary = {}
static var _schools: Array = []
static var _school_by_symbol: Dictionary = {}
static var _q: QPointRecognizer = null
static var _built: Dictionary = {}


static func _load() -> void:
	if not _glyphs.is_empty():
		return
	var f := FileAccess.open("res://data/glyphs.json", FileAccess.READ)
	if f == null:
		push_error("GlyphBank: data/glyphs.json missing (run tools/gen_glyphs.gd)")
		return
	var d: Variant = JSON.parse_string(f.get_as_text())
	if d is Dictionary:
		_glyphs = (d as Dictionary).get("symbols", {})
	var fs := FileAccess.open("res://data/schools.json", FileAccess.READ)
	if fs != null:
		var ds: Variant = JSON.parse_string(fs.get_as_text())
		if ds is Dictionary:
			_schools = (ds as Dictionary).get("schools", [])
	for s: Dictionary in _schools:
		_school_by_symbol[String(s["symbol"])] = s


static func info(symbol: String) -> Dictionary:
	_load()
	return _glyphs.get(symbol, {})


static func has(symbol: String) -> bool:
	_load()
	return _glyphs.has(symbol)


static func school_of(symbol: String) -> String:
	_load()
	return String((_school_by_symbol.get(symbol, {}) as Dictionary).get("id", ""))


static func color_of(symbol: String) -> Color:
	_load()
	return Color.html(String((_school_by_symbol.get(symbol, {}) as Dictionary).get("color", "#ffffff")))


static func school_entry(symbol: String) -> Dictionary:
	_load()
	return _school_by_symbol.get(symbol, {})


## The 17 launch symbols (with the blades) in data/schools.json order.
static func launch_symbols() -> Array:
	_load()
	var out: Array = []
	for s: Dictionary in _schools:
		if not s.get("academy", false) and _glyphs.has(s["symbol"]):
			out.append(s["symbol"])
	return out


static func academy_symbols() -> Array:
	_load()
	var out: Array = []
	for s: Dictionary in _schools:
		if s.get("academy", false) and _glyphs.has(s["symbol"]):
			out.append(s["symbol"])
	return out


static func mvp_symbols() -> Array:
	_load()
	var out: Array = []
	for s: Dictionary in _schools:
		if s.get("mvp", false):
			out.append(s["symbol"])
	return out


static func canonical_winding(symbol: String) -> int:
	return int(info(symbol).get("winding", 1))


static func is_closed(symbol: String) -> bool:
	return bool(info(symbol).get("closed", false))


static func mirror_mode(symbol: String) -> String:
	return String(info(symbol).get("mirror", "symmetric"))


## The canonical drawing (template 0) as points in a unit box.
static func canonical_path(symbol: String) -> PackedVector2Array:
	var t: Array = info(symbol).get("templates", [])
	return _unpack(t[0]) if t.size() > 0 else PackedVector2Array()


## The other way to draw it (GlyphShapes.TWO_WAYS): accepted as well, but never shown to a new student.
static func legacy_path(symbol: String) -> PackedVector2Array:
	var paths: Array = info(symbol).get("legacy_templates", [])
	return _unpack(paths[0]) if not paths.is_empty() else PackedVector2Array()


static func _unpack(flat: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	var k := 0
	while k + 1 < flat.size():
		out.append(Vector2(float(flat[k]), float(flat[k + 1])))
		k += 2
	return out


## The shared $Q recognizer with the templates of `symbols` (default: the 17 launch symbols) built.
static func recognizer(symbols: Array = []) -> QPointRecognizer:
	_load()
	if _q == null:
		_q = QPointRecognizer.new(Tuning.f("casting.qscore_zero_rms"))
		_q.mirror_penalty = Tuning.f("casting.mirror_margin")
		_q.corner_weight = Tuning.f("casting.corner_check_weight")
		_q.runner_starts = Tuning.i("casting.runner_starts")
		_q.corner_tol_deg = Tuning.f("casting.corner_check_tol_deg")
	var want: Array = symbols if not symbols.is_empty() else launch_symbols()
	for sym: String in want:
		if _built.has(sym) or not _glyphs.has(sym):
			continue
		_built[sym] = true
		var e: Dictionary = _glyphs[sym]
		var closed: bool = e.get("closed", false)
		var mode: String = e.get("mirror", "symmetric")
		var same := sym in GlyphShapes.SAME_OUTLINE
		if same:
			_q.set_other_way(sym, legacy_path(sym))
		for flat: Array in e.get("templates", []) + ([] if same else e.get("legacy_templates", [])):
			var pts := _unpack(flat)
			_q.add_template(sym, pts, closed)
			if mode == "alternate":
				var m := PackedVector2Array()
				for p in pts:
					m.append(Vector2(1.0 - p.x, p.y))
				_q.add_template(sym, m, closed)
		_q.set_mirror_allowed(sym, mode == "polarity")
	return _q


## A calibration drawing as an extra template (doc "כיול") for ONE player: it goes into that player's Recognizer
## (Recognizer.add_player_template), never into the shared bank, so one player's calibration cannot change how the server
## reads another player. points: the glyph part of a stroke, screen px. Without a recognizer nothing is added.
static func add_player_template(symbol: String, points: PackedVector2Array, into: Recognizer = null) -> void:
	if into == null:
		push_warning("GlyphBank.add_player_template: calibration is per player; pass that player's Recognizer (nothing added)")
		return
	into.add_player_template(symbol, points)
