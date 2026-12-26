extends Control
## A short, local receipt for the wand action, independent of hits, discoveries
## and teaching captions. A charge can still be dropped; only cast confirms it.
signal changed

const EndingHelp := preload("res://scripts/ordan/book/ending_help.gd")
const READY := Color("ffd27d")
const RELEASED := Color("90eed6")
const FAILED := Color("ffac8f")
const INK := Color("fff1d5")
const SHADOW := Color("0c1125f0")
const SHOW_S := 2.8

var stage := ""
var form := ""
var title := ""
var _prefix := ""
var _compact := ""
var _display := ""
var _accent := READY
var _left := 0.0
var _caster: Caster
var _duel := false
var _font: Font
var _px := 0
var _split := 0.0


func _init() -> void:
	name = "CastReadout"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	hide()


func _ready() -> void:
	get_viewport().size_changed.connect(_place)


func bind_caster(cs: Caster, duel: bool) -> void:
	# A replicated court starts as seat zero before bind_duel selects the
	# actual player. Stop listening to the original wand, even for charges.
	if is_instance_valid(_caster):
		_listen(false)
	clear()
	_caster = cs
	_duel = duel
	if is_instance_valid(_caster):
		_listen(true)


func _listen(on: bool) -> void:
	var hooks := {
		_caster.charged: _charged, _caster.charge_ended: _ended,
		_caster.fizzled: _fizzled, _caster.cancelled: _cancelled,
		_caster.refused: _refused
	}
	# Duel releases (including network notices) go through OrdanHud._on_cast.
	if not _duel:
		hooks[_caster.cast] = released
	for event: Signal in hooks:
		if on:
			event.connect(hooks[event])
		else:
			event.disconnect(hooks[event])


func clear() -> void:
	hide()
	stage = ""
	form = ""
	title = ""
	_compact = ""
	_display = ""
	_left = 0.0


func tick(dt: float) -> void:
	if not visible:
		return
	if not is_instance_valid(_caster):
		clear()
		return
	if stage == "ready":
		# On a guest an orb may disappear via a snapshot, without charge_ended.
		# Never guess the result from that. Wait for the owner's cast notice.
		if _caster.charge == null:
			clear()
		return
	if stage == "fired" and form == "beam" and _caster.beam_held():
		return
	_left -= dt
	if _left <= 0.0:
		clear()


func _charged(ev: CastEvent) -> void:
	_set_line("ready", Loc.t("Ready"), READY, ev)


func released(ev: CastEvent) -> void:
	if ev == null or ev.spec == null:
		return
	if ev.spec.backfire or ev.spec.quality == RecognitionResult.Quality.BACKFIRE:
		_set_line("backfire", Loc.t("Backfire"), FAILED, ev)
	elif ev.spec.quality == RecognitionResult.Quality.CRUMBLE:
		_set_line("weak", Loc.t("Weak cast"), FAILED, ev)
	else:
		_set_line("fired", Loc.t("Fired"), RELEASED, ev)


func _ended(_ev: CastEvent, how: String) -> void:
	if how == "dropped":
		clear()
	elif how == "fizzled":
		no_cast()


func _fizzled(_stroke: Stroke, _point: Vector3, _reason: String = "") -> void:
	no_cast()


func _cancelled(_stroke: Stroke, _info: Dictionary) -> void:
	_set_line("cancelled", Loc.t("Cancelled"), FAILED)


func _refused(_ev: CastEvent) -> void:
	no_cast()


func no_cast() -> void:
	_set_line("failed", Loc.t("No cast"), FAILED)


## Some named reactions share a noun in both directions. Keep the real
## name and add the local glyph order only here. Do not infer a grimoire
## result or replace a player's name before the cast has even landed.
static func ordered_title(text: String, subject: String, payload: String) -> String:
	if text.is_empty() or text == "?" or payload.is_empty() or payload == subject:
		return text
	var reaction := Grammar.reaction_name(subject, payload)
	if reaction.is_empty() or reaction != Grammar.reaction_name(payload, subject):
		return text
	var order := Loc.t(subject.capitalize()) + " › " + Loc.t(payload.capitalize())
	return text if text.contains(order) else text + "   ·   " + order


func _set_line(kind: String, status: String, color: Color, ev: CastEvent = null) -> void:
	stage = kind
	_accent = color
	_prefix = status
	_left = SHOW_S
	form = ""
	title = ""
	_compact = ""
	if ev != null and ev.spec != null:
		var s := ev.spec
		form = s.form
		# "Lance" is the generated noun for Bolt. Keep the actual ending
		# explicit even for special names, unnamed casts and translated nouns.
		var ending := EndingHelp.form_name(form)
		if form == "tether" and s.polarity != RecognitionResult.Polarity.NORMAL:
			ending = Loc.t("Strut")
		_prefix += "  ·  " + ending
		if kind != "ready":
			title = ordered_title(ev.name_local, s.subject, s.payload)
			if title != ev.name_local:
				_compact = ev.name_local + "   ·   " + Loc.t(s.subject.capitalize())
		if title.is_empty():
			var schools := PackedStringArray()
			for id: String in [s.subject, s.payload, Grammar.extras(s).get("payload2", "")]:
				if id != "":
					schools.append(Loc.t(id.capitalize()))
			title = " › ".join(schools)
	_font = OrdanFonts.name_font(Loc.code())
	show()
	_place()
	changed.emit()


func _place() -> void:
	if not visible or not is_inside_tree():
		return
	var vs := get_viewport_rect().size
	var k := vs.y / 900.0
	# In duels fit between the guide and the Ward. In the academy leave
	# room for the two-line campaign objective at the bottom of the screen.
	var x := float(Tuning.arr("hud.self_margin_px")[0]) if _duel else Tuning.f("hud.margin_px")
	var bottom := 84.0 * k if _duel else maxf(142.0, 106.0 * k)
	var pad := 10.0 * k
	_px = maxi(14, roundi(19.0 * k))
	var width := 0.0
	_display = "" if _duel else title
	while true:
		_split = pad + _font.get_string_size(_prefix, HORIZONTAL_ALIGNMENT_LEFT, -1, _px).x
		if not _display.is_empty():
			_split += 13.0 * k
		width = _split + _font.get_string_size(_display, HORIZONTAL_ALIGNMENT_LEFT, -1, _px).x + pad
		if width <= vs.x * 0.55:
			break
		if _px > 13:
			_px -= 1
		elif not _compact.is_empty() and _display != _compact:
			# On narrow displays the first school alone resolves the pair.
			_display = _compact
		else:
			break
	size = Vector2(ceilf(width), maxf(32.0 * k, _font.get_height(_px) + 4.0 * k))
	position = Vector2(roundf(x * k), roundf(vs.y - bottom - size.y))
	queue_redraw()


func _draw() -> void:
	if _font == null or stage.is_empty():
		return
	var k := get_viewport_rect().size.y / 900.0
	var y := roundf((size.y - _font.get_height(_px)) * 0.5 + _font.get_ascent(_px))
	draw_rect(Rect2(Vector2.ZERO, size), SHADOW)
	draw_rect(Rect2(0, 0, maxf(2.0, 3.0 * k), size.y), _accent)
	draw_string(_font, Vector2(10.0 * k, y), _prefix, HORIZONTAL_ALIGNMENT_LEFT, -1, _px, _accent)
	draw_string(_font, Vector2(_split, y), _display, HORIZONTAL_ALIGNMENT_LEFT, -1, _px, INK)
