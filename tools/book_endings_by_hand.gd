extends SceneTree
## The endings that the general search (ways.json) leaves lying on their own sign, drawn here as a hand would go round it: an Orbit whose
## lead goes down outside the sign, an Imbue that steps aside before it goes up and over. The clear ones that are read go to the front.
##   godot --headless --path . -s tools/book_endings_by_hand.gd -- <ways.json>          then pick_book_endings.gd, pick_pair_endings.gd
const T := preload("res://tests/test_spell_line.gd")
const Line := preload("res://scripts/ordan/book/spell_line.gd")
const ORBITS := ["earth", "air", "ice", "shadow", "life", "blood", "psychic", "arcane", "time", "blades", "beasts", "gravity", "necromancy"]
const IMBUES := ["metal", "life", "arcane", "illusion", "nature", "psychic", "light", "animation", "ice", "earth"]
var reader: Recognizer


func _init() -> void:
	set_meta(&"ordan_logic_tests", true)
	_run.call_deferred()


func _run() -> void:
	reader = Recognizer.new(GlyphShapes.all_symbols())
	var file := OS.get_cmdline_user_args()[0]
	var ways: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(file))
	for s: String in ORBITS:
		_keep(ways, s, "orbit", _orbits(Line.sign_of(s)))
	for s: String in IMBUES:
		_keep(ways, s, "imbue", _imbues(Line.sign_of(s)))
	FileAccess.open(file, FileAccess.WRITE).store_string(JSON.stringify(ways))
	quit()


func _keep(ways: Dictionary, school: String, form: String, some: Array) -> void:
	var sign := Line.sign_of(school)
	var pen: float = Line.PEN_OF.get(school, 0.09)
	var good := []
	for row: Array in some:
		var way: PackedVector2Array = row[0]
		var on := 0.0
		var far := 0
		for p in way:
			if p.distance_to(way[0]) < pen * 1.6:
				continue
			far += 1
			var d := INF
			for i in range(1, sign.size()):
				d = minf(d, Geometry2D.get_closest_point_to_segment(p, sign[i - 1], sign[i]).distance_to(p))
			on += clampf((pen * 1.35 - d) / pen, 0.0, 1.0)
		row.append(row[1] + 3.0 * on / maxi(far, 1))
	some.sort_custom(func(x: Array, y: Array) -> bool: return x[2] < y[2])
	for row: Array in some:
		var way: PackedVector2Array = row[0]
		var r := reader.recognize(T.drawn([{"role": "first", "form": "", "school": school, "points": sign}, {"role": "ending", "school": "", "form": form, "points": way}]), {"symbols": GlyphShapes.all_symbols()})
		if r.ending == form and r.glyphs.size() == 1 and r.glyphs[0].symbol == String(Grammar.school(school).symbol):
			good.append({"cost": snappedf(row[2], 0.001), "on": 0, "path": Array(way).map(func(p: Vector2) -> Array: return [snappedf(p.x - sign[-1].x, 0.001), snappedf(p.y - sign[-1].y, 0.001)])})
			if good.size() == 14:
				break
	print("HAND %s %s: %d read of %d, best %s" % [school, form, good.size(), some.size(), good[0].cost if not good.is_empty() else "none"])
	ways[school + " " + form] = good + ways[school + " " + form]


## [way, what it costs]
static func _orbits(sign: PackedVector2Array) -> Array:
	var out := []
	var pen := sign[-1]
	var box := Line.bounds(sign)
	for side: float in [-1.0, 1.0]:
		for clear: float in [0.10, 0.14, 0.20]:
			for flat: float in [0.30, 0.36, 0.42]:
				for gap: float in [0.05, 0.10, 0.16]:
					var half := Vector2(box.size.x * 0.5 + clear, 0)
					half.y = half.x * flat
					var centre := Vector2(box.get_center().x, box.end.y + gap + half.y)
					var x := centre.x + side * half.x
					var bend := minf(0.10, absf(x - pen.x) * 0.9)
					var way := PackedVector2Array([pen])
					var from := Vector2(x - side * bend, pen.y)
					way.append_array(_line(pen, from))
					for k in range(1, 7):          # (round the corner)
						way.append(from + Vector2(side * sin(k * PI / 12.0), 1.0 - cos(k * PI / 12.0)) * bend)
					way.append_array(_line(way[-1], Vector2(x, centre.y)))
					for k in range(1, 61):
						var a := (0.0 if side > 0.0 else PI) + side * TAU * 1.03 * k / 60.0
						way.append(centre + Vector2.from_angle(a) * half)
					out.append([way, absf(clear - 0.14) + absf(flat - 0.36) + absf(gap - 0.10) + absf(x - pen.x) * 0.3])
	return out


static func _imbues(sign: PackedVector2Array) -> Array:
	var out := []
	var pen := sign[-1]
	for side: float in [-1.0, 1.0]:
		for aside: float in [0.0, 0.10, 0.16, 0.24, 0.34, 0.46]:
			for up: float in [0.12, 0.20, 0.30, 0.42]:
				for r: float in [0.08, 0.11, 0.14]:
					for low: float in [-0.05, 0.06, 0.18, 0.3]:
						var foot := pen + Vector2(side * aside, 0)
						var way := PackedVector2Array([pen])
						if aside > 0.0:
							way.append_array(_line(pen, foot))
						way.append_array(_line(foot, foot + Vector2(0, -up)))
						var mid := foot + Vector2(side * r, -up)
						for k in range(1, 13):
							way.append(mid + Vector2(-side * cos(k * PI / 12.0), -sin(k * PI / 12.0)) * r)
						way.append_array(_line(way[-1], Vector2(way[-1].x, pen.y + low)))
						out.append([way, aside * 0.5 + absf(up - 0.25) + absf(r - 0.11) * 2.0 + absf(low - 0.1)])
	return out


static func _line(a: Vector2, b: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	var n := maxi(1, ceili(a.distance_to(b) / 0.02))
	for k in range(1, n + 1):
		out.append(a.lerp(b, float(k) / n))
	return out
