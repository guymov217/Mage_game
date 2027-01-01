extends Control
## Academy only. These are pen exercises, never battle casts or spell unlocks.
const Course := preload("res://scripts/ordan/hub/academy_course.gd")
const SAVE := "academy_ink_v2_scrolls"
const League := preload("res://scripts/duel/league/league_store.gd")
const STUDY := "academy_rival_glyphs_v1"
const RETURNS := "academy_tower_returns_v1"
const PROMOTIONS := "academy_rank_scrolls_v1"
const PAGES := [
	["animation", "levitation", "sound"], ["nature", "life", "alchemy"],
	["lightning", "gravity", "space"], ["beasts", "size", "metal"],
	["blood", "necromancy", "shadow"], ["light", "illusion"],
	["psychic", "time"], ["arcane", "chaos"]
]
const CLUES := {
	"animation": "Wake the rubble", "levitation": "Lift a falling rival", "sound": "A rising shock wave",
	"nature": "Stop a sprint", "life": "Heal the caster", "alchemy": "Turn water to frost",
	"lightning": "Charge wet limbs", "gravity": "Pin feet down", "space": "Turn motion sideways",
	"beasts": "A sideways pounce", "size": "Lift small limbs", "metal": "Pull loose metal",
	"blood": "Pull harder when hurt", "necromancy": "Raise scattered bones", "shadow": "Vanish from sight",
	"light": "Dispel a decoy", "illusion": "Leave a false target", "psychic": "Read a rival’s aim",
	"time": "Undo momentum", "arcane": "A forward shove", "chaos": "Six possible effects"
}
const Look := preload("res://scripts/ordan/book/book_look.gd")
const INK := Color("ffedcb")
const RUST := Color("ffb545")
const BRASS := Color("b5843f")
const TEAL := Color("ffdc8c")
const PAPER := Color("0b1026")
signal finished(ok: bool)
var scope := ""
var pen := MOUSE_BUTTON_LEFT
var line := PackedVector2Array()
var stencil := PackedVector2Array()
var color := TEAL
var clock := 0.0
var active := false
var decoded := false
var failed := false


## A copied glyph is available for study. It neither signs a scroll
## nor counts as a new hit, a completed chapter or a mastery upgrade.
static func copied(id: String) -> bool:
	var log: Variant = Save.get_value(STUDY, {})
	return log is Dictionary and is_same(log.get(id), true) and not Grammar.school(id).is_empty()


static func returned(id: String) -> bool:
	var pages: Variant = Save.get_value(RETURNS,{})
	return pages is Dictionary and is_same(pages.get(id),true) and copied(id)


static func learn(id: String) -> bool:
	if Grammar.school(id).is_empty() or copied(id):
		return false
	var log := {}
	for glyph: String in GlyphShapes.all_symbols():
		var school := GlyphBank.school_of(glyph)
		if not school.is_empty() and copied(school):
			log[school] = true
	log[id] = true
	Save.set_value(STUDY, log, true)
	return true


static func earned(chapter: int) -> bool:
	return chapter >= 0 and chapter < PAGES.size() and Course.bookmark(chapter) == Course.pages(chapter)


## Each promotion gives one hint and tracing exercise, shared by both
## ladders. The scroll can be deciphered early, but never clears its chapter.
## Only a real rise between the pre-match and settled standings counts.
static func prizes() -> Dictionary:
	var saved: Variant = Save.get_value(PROMOTIONS, {})
	var clean := {}
	if saved is Dictionary:
		for tier in range(1, League.RANKS.size()):
			var rank: String = League.RANKS[tier]
			var id: Variant = saved.get(rank)
			if id is String and CLUES.has(id) and not clean.values().has(id):
				clean[rank] = id
	return clean


static func promote(before: Dictionary, after: Dictionary, pairs: bool) -> Array:
	if before.get("season", "") == "" or before.get("season") != after.get("season") \
			or not is_same(before.get("eligible"), true) or not is_same(after.get("eligible"), true) \
			or before.get("evaluate_maps", false) or after.get("evaluate_maps", false):
		return []
	var prev: Dictionary = before.get("doubles", {}) if pairs else before
	var curr: Dictionary = after.get("doubles", {}) if pairs else after
	for row: Dictionary in [prev, curr]:
		if not row.get("rating") is float or not is_finite(row.rating) or not row.get("placements") is int \
				or row.placements < 0 or row.placements > League.PLACEMENTS \
				or row.get("rank") != League.rank_for(row.rating, row.placements):
			return []
	var low := League.RANKS.find(prev.rank)
	var high := League.RANKS.find(curr.rank)
	if curr.placements != League.PLACEMENTS or prev.placements < League.PLACEMENTS - 1 or high <= low:
		return []
	var rewards := prizes()
	var issued := []
	for tier in range(low + 1, high + 1):
		var rank: String = League.RANKS[tier]
		if rewards.has(rank):
			continue
		# Prefer a different branch of study at each rank. If already
		# accessible, move on to a scroll still locked by the story.
		var first: int = {"Student":2, "Scholar":4, "Magister":5, "Archmage":6}.get(rank, 0)
		for offset in PAGES.size():
			var chapter := (first + offset) % PAGES.size()
			if earned(chapter):
				continue
			for id: String in PAGES[chapter]:
				if not rewards.values().has(id) and not copied(id):
					rewards[rank] = id
					issued.append(id)
					break
			if rewards.has(rank):
				break
	if not issued.is_empty():
		Save.set_value(PROMOTIONS, rewards)
	return issued


static func available(chapter: int) -> Array:
	if chapter < 0 or chapter >= PAGES.size():
		return []
	if earned(chapter):
		return PAGES[chapter]
	var bonus := prizes().values()
	return PAGES[chapter].filter(func(id: String) -> bool: return id in bonus or copied(id))


static func record() -> Dictionary:
	var written: Variant = Save.get_value(SAVE, {})
	var valid := {}
	if written is Dictionary:
		for chapter in PAGES.size():
			for id: String in available(chapter):
				if is_same(written.get(id), true):
					valid[id] = true
	return valid


static func next_page() -> Vector2i:
	var known := record()
	var last := 0
	for chapter in PAGES.size():
		var group := available(chapter)
		if not group.is_empty():
			last = chapter
			for slot in group.size():
				if not known.has(group[slot]):
					return Vector2i(chapter, slot)
	return Vector2i(last, 0)


static func pattern(id: String) -> PackedVector2Array:
	if not CLUES.has(id):
		return PackedVector2Array()
	return GlyphBank.canonical_path(Grammar.school(id).symbol)


## Both strokes are sampled by distance. Only shape, orientation and stroke order
## count, so a large freehand copy works exactly like tracing the ink guide.
static func _unit(points: PackedVector2Array) -> PackedVector2Array:
	var rect := Rect2(points[0], Vector2.ZERO)
	for p in points:
		if not p.is_finite():
			return PackedVector2Array()
		rect = rect.expand(p)
	var span := maxf(rect.size.x, rect.size.y)
	if span < 0.001 or not is_finite(span):
		return PackedVector2Array()
	var norm := PackedVector2Array()
	for p in points:
		norm.append((p - rect.get_center()) / span)
	return QPointRecognizer.resample(norm, 48)


static func matches(id: String, points: PackedVector2Array) -> bool:
	if points.size() < 3 or points.size() > 4096 or not CLUES.has(id):
		return false
	return follows(id, _unit(pattern(id)), _unit(points))


## Give returning pupils the same directional tolerance, even though only
## the single-pass path is taught now. No awards for a mere point-cloud match.
static func follows(id: String, guide: PackedVector2Array, copy: PackedVector2Array) -> bool:
	if _same_path(guide,copy):
		return true
	var symbol := String(Grammar.school(id).symbol)
	if symbol not in GlyphShapes.TWO_WAYS:
		return false
	var previous := GlyphBank.legacy_path(symbol)
	return not previous.is_empty() and _same_path(_unit(previous), copy)


static func _same_path(source: PackedVector2Array, copy: PackedVector2Array) -> bool:
	if source.size() != 48 or copy.size() != 48:
		return false
	var error := 0.0
	for i in source.size():
		var d := source[i].distance_to(copy[i])
		if d > 0.4:
			return false
		error += d
	return error / source.size() <= 0.145


static func decipher(id: String, points: PackedVector2Array) -> bool:
	if not matches(id, points):
		return false
	for chapter in PAGES.size():
		if id in available(chapter):
			var known := record()
			if not known.has(id):
				known[id] = true
				Save.set_value(SAVE, known)
			return true
	return false


func prepare(id: String) -> void:
	scope = id
	decoded = record().has(id)
	var prefs: Variant = Save.get_value("settings", {})
	if prefs is Dictionary and prefs.get("swap_buttons") == true:
		pen = MOUSE_BUTTON_RIGHT
	set_process(not (prefs is Dictionary and prefs.get("camera_motion") in ["reduced", "off"]))
	color = Look.Light.tone_of(id)
	mouse_default_cursor_shape = CURSOR_CROSS
	for p in _unit(pattern(id)):
		stencil.append(size * 0.5 + p * 190.0)


func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.button_index == pen:
		if ev.pressed:
			active = true
			failed = false
			line = PackedVector2Array([ev.position])
		elif active:
			active = false
			_append(ev.position)
			failed = not decipher(scope, line)
			decoded = decoded or not failed
			finished.emit(not failed)
		queue_redraw()
		accept_event()
	elif ev is InputEventMouseMotion and active:
		_append(ev.position)
		queue_redraw()
		accept_event()


func _append(p: Vector2) -> void:
	if not p.is_finite() or line[-1].distance_squared_to(p) < 1.0:
		return
	if line.size() >= 4096:
		line = QPointRecognizer.resample(line, 512)
	line.append(p)


func _process(dt: float) -> void:
	if visible and not active and not decoded:
		clock = fmod(clock + dt, 3.5)
		queue_redraw()


func _draw() -> void:
	if stencil.size() < 2:
		return
	var c := size * 0.5
	if decoded:
		for i in 12:
			var v := Vector2.from_angle(i * TAU / 12)
			draw_line(c + v * 113, c + v * 126, BRASS, 2.0, true)
		draw_circle(c + Vector2(105, 97), 21, RUST)
		draw_polyline([c + Vector2(95, 97), c + Vector2(102, 105), c + Vector2(116, 89)], PAPER, 3.5, true)
	draw_polyline(stencil, color if decoded else Color(INK, 0.25), 7.0, true)
	if not decoded and not active:
		var n := clampi(2 + int(clock / 2.8 * 46), 2, 48) if is_processing() else 11
		draw_polyline(stencil.slice(0, n), color, 6.0, true)
		draw_circle(stencil[n-1], 5, BRASS)
	draw_circle(stencil[0], 10, PAPER)
	draw_circle(stencil[0], 7, RUST)
	if line.size() > 1 and (active or failed):
		draw_polyline(line, Color(RUST, 0.58) if failed else TEAL, 4.0, true)
