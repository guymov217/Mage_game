extends Control
## Shared ten-wave track. All counters, including the break between waves,
## come from the same referee snapshot as the beasts and the roster.
const Bell := preload("res://scripts/duel/coop_bell.gd")
const Lantern := preload("res://scripts/duel/coop_lantern.gd")
const Lecture := preload("res://scripts/duel/coop_lecture.gd")
const Storm := preload("res://scripts/duel/coop_storm.gd")
const Tome := preload("res://scripts/duel/coop_tome.gd")
const Teams := preload("res://scripts/duel/team_insignia.gd")
const GOLD := Color("f0c87b")
const VIOLET := Color("d7b9ff")
const SILVER := Color("b5c5cf")
const SLATE := Color("25354d")
const WIDTH := 422

var duel: DuelMatch
var slot: int
var _font: Font
var _level: String
var _k := 1.0
var _wave := 1
var _cleared := 0
var _boss_hp := -1.0
var _charge := -1
var _cloud_name := ""
var _tome_name := ""
var _hint := ""
var _question := ""
var _countdown := 0
# Three challenges share a bar. Only a library finale has a Tome opening.
var _tome_hint: String:
	get: return _hint if _wave == 10 and not _tome_name.is_empty() else ""
var _flame: int:
	get: return _countdown if _wave == 10 and not _tome_name.is_empty() else 0
var _status := ""
var _out := false
var _ended := false


static func level_name(difficulty: int) -> String:
	match difficulty:
		1: return Loc.t("Easy")
		3: return Loc.t("Hard")
		_: return Loc.t("Normal")


static func boss_name(wave: int) -> String:
	return Loc.t("The Forgotten Lecturer") if wave == 5 else Loc.t("Mother of Moths")


static func attach(m: DuelMatch) -> Control:
	if not m.opts.get("coop", false):
		return null
	var hud := m.court.hud
	if hud.has_node("CoopView"):
		return hud.get_node("CoopView") as Control
	var view := new()
	view.name = "CoopView"
	view.duel = m
	view.slot = int(m.opts.get("local_slot", 0))
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(view)
	return view


func _ready() -> void:
	_font = OrdanFonts.name_font(Loc.code())
	_level = level_name(int(duel.opts.get("difficulty", 2)))
	if duel.coop_rules.wave_boss(10) == Storm.ID:
		_cloud_name = Storm.title()
	elif duel.coop_rules.wave_boss(10) == Tome.ID:
		_tome_name = Tome.title()
	get_viewport().size_changed.connect(_fit)
	_fit()
	hide()


func _fit() -> void:
	var screen := get_viewport_rect().size
	_k = minf(minf(screen.y / 900.0, screen.x / 1300.0), 2.5)
	position = Vector2((screen.x - WIDTH * _k) * 0.5, screen.y * 0.035).round()
	var height := 74
	if _boss_hp >= 0.0:
		height += 48
	if _charge >= 0 or not _hint.is_empty():
		height += 24
	if _out:
		height += 36
	size = Vector2(WIDTH, height) * _k
	queue_redraw()


func _process(_dt: float) -> void:
	if not is_instance_valid(duel) or duel._building or duel.coop_rules == null:
		hide()
		return
	var rules: Variant = duel.coop_rules
	var wave := clampi(int(rules.wave), 1, 10)
	var cleared := int(rules.cleared)
	var ended: bool = duel.phase == "match_over" or rules.stage in ["lost", "won"]
	var out: bool = not ended and duel.phase == "fight" and duel.is_out(slot)
	var status := Loc.t("Survive 10 waves")
	var hp := -1.0
	var charge := -1
	var hint := ""
	var question := ""
	var countdown := 0
	if ended:
		status = Loc.t("Waves cleared") + "   %d / 10" % cleared
	elif rules.stage == "rest" or rules.stage == "entry":
		var delay := maxi(0, ceili(float(rules.due) - duel.clock))
		status = Loc.t("Next wave in %d s") % delay
	elif rules.stage == "battle":
		status = Loc.t("Enemies") + "   %d" % rules.remaining()
		if wave not in [5, 10] and not out:
			# Give time to draw before the tell. Each bell's open hands
			# identify the physical target, even if two share this bar.
			for a: Creature in rules.beasts.active:
				if a.cid == Bell.ID and a.alive and not a.memory.has("grip_age") and a.bodies.has("clapper"):
					question = Bell.SCHOOL
					hint = Loc.t("Fire a Bolt when the hands frame the bell.")
					countdown = maxi(countdown, ceili(100.0 * Bell.window(a.memory, duel.clock)))
		if wave in [5, 10]:
			for a in rules.beasts.active:
				if is_instance_valid(a) and a.alive and a.boss:
					hp = clampf(float(a.memory.get("hp_ratio", 1.0)), 0.0, 1.0)
					if a.cid == Lecture.ID:
						countdown = ceili(100.0 * Lecture.remaining(a.memory, duel.clock))
						if countdown > 0:
							question = Lecture.subject(a.memory)
							hint = Loc.t("Copy the glyph. Fire a Bolt at the teacher.")
					elif a.cid == Lantern.ID:
						var flight: float = rules.beasts.FLIGHT_S
						hint = Lantern.note(a.memory, duel.clock, flight)
						if a.memory.lantern < Lantern.OPEN:
							countdown = ceili(100.0 * Lantern.opening(a.memory, duel.clock, flight))
					elif a.cid == Storm.ID:
						charge = int(a.memory.charge)
					elif a.cid == Tome.ID:
						hint = Tome.note(a.memory, a.age)
						countdown = ceili(Tome.remaining(a.memory, a.age) * 100.0)
					break
	if visible and wave == _wave and cleared == _cleared and ended == _ended \
			and out == _out and hp == _boss_hp and charge == _charge and status == _status \
			and question == _question and hint == _hint and countdown == _countdown:
		return
	_wave = wave
	_cleared = cleared
	_ended = ended
	_out = out
	_boss_hp = hp
	_charge = charge
	_question = question
	_hint = hint
	_countdown = countdown
	_status = status
	_fit()
	show()


func _text(value: String, x: float, y: float, width: float, px: int, tone: Color) -> void:
	var fs := maxi(10, roundi(px * _k))
	var w := width * _k
	while fs > 9 and _font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > w:
		fs -= 1
	var at := Vector2(x * _k - w * 0.5, y * _k + (_font.get_ascent(fs) - _font.get_descent(fs)) * 0.5)
	draw_string(_font, at.round(), value, HORIZONTAL_ALIGNMENT_CENTER, w, fs, tone)


func _diamond(at: Vector2, radius: float, color: Color) -> void:
	var r := radius * _k
	draw_colored_polygon([at + Vector2.UP * r, at + Vector2.RIGHT * r * 0.82,
		at + Vector2.DOWN * r, at + Vector2.LEFT * r * 0.82], color)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Teams.BASE)
	_text(_level, 63, 23, 106, 18, SILVER)
	_text(Loc.t("Wave %d") % _wave + " / 10", 190, 23, 144, 23, GOLD)
	_text(_status, 340, 23, 148, 18, Teams.ALLY)
	draw_line(Vector2(31, 53) * _k, Vector2(391, 53) * _k, SLATE, 2 * _k)
	for i in range(1, 11):
		var at := Vector2(31 + 40 * (i - 1), 53) * _k
		var active := i == _wave and i > _cleared and not _ended
		var boss := i % 5 == 0
		var tone := Teams.ALLY if i <= _cleared else (GOLD if active else SILVER)
		if boss:
			_diamond(at, 14, VIOLET)
			_diamond(at, 12, Teams.BASE)
		_diamond(at, 9 if active or boss else 6, tone)
		if i > _cleared and not active:
			_diamond(at, 7 if boss else 4, SLATE)
	if _boss_hp >= 0.0:
		var title := _cloud_name if _charge >= 0 else (_tome_name if _wave == 10 and not _tome_name.is_empty() else boss_name(_wave))
		_text(title, 211, 86, 386, 22, VIOLET)
		draw_rect(Rect2(Vector2(18, 105) * _k, Vector2(386, 6) * _k), SLATE)
		draw_rect(Rect2(Vector2(18, 105) * _k, Vector2(386 * _boss_hp, 6) * _k), VIOLET)
	if _charge >= 0:
		for i in Storm.CAP:
			var p := Vector2(24 + i * 17, 128) * _k
			_diamond(p, 7, Storm.TINT)
			_diamond(p, 4.6, Storm.WHITE if i < _charge else Teams.BASE)
		_text(Loc.t("Hold fire. Ice drains a charge."), 241, 128, 331, 16, SILVER)
	elif not _hint.is_empty():
		var row := 127 if _boss_hp >= 0.0 else 79
		if _question.is_empty():
			_text(_hint, 211, row, 390, 17, GOLD if _countdown > 0 else SILVER)
		else:
			var points := PackedVector2Array()
			for q: Vector3 in Lecture.Chalk._points(_question):
				points.append((Vector2(30, row - 1) + Vector2(q.x, -q.y) * 19.0) * _k)
			if points.size() >= 2:
				draw_polyline(points, GOLD, maxf(1.5, 2.5 * _k), true)
			_text(_hint, 225, row, 353, 17, SILVER)
		if _countdown > 0:
			draw_rect(Rect2(Vector2(18, row + 12) * _k, Vector2(3.86 * _countdown, 3) * _k), GOLD)
	if _out:
		_text(Loc.t("Fallen allies return after each wave."), 211, size.y / _k - 19, 404, 19, VIOLET)
	draw_line(Vector2(0, size.y), size, Color(GOLD, 0.68), 1.5 * _k)
