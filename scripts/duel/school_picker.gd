extends CanvasLayer
## Offline school lab. A choice narrows the recognizer's vocabulary.
## The stroke, its order and its ending still have to come from the player.

const SIZE := Vector2(1600, 900)
const NIGHT := Color("0b1322")
const SLATE := Color("18293c")
const EDGE := Color("394d62")
const PAPER := Color("f8ebd1")
const GOLD := Color("e1b875")
const MINT := Color("93e5d5")
const MUTE_INK := Color("556678")
const Tutor := preload("res://scripts/duel/enemy_mirage.gd")
const Pairs := preload("res://scripts/duel/pairs/unique_pairs.gd")

var _match: DuelMatch
var _choices: Array = ["wave"]
var _required := ""
var _available := {}
var _slot := 0
var _owns_pause := false
var _mouse_mode: Input.MouseMode
var _shade: ColorRect
var _page: Control
var _tiles: Dictionary = {}
var _slots: Array[Button] = []
var _swap: Button
var _single: Button
var _paths: Dictionary = {}
var _beat := 0.0
var _outward := false
var _lassos: Array[Stroke] = []
var _preview: SubViewport
var _offer: Button
var _lesson := false
var _borrowed := false
var _previous: Array = []


# The two crossing bars of Light can match the mirrored template just as
# closely. A clear bottom stem distinguishes the original from a reversal.
class LabReader extends Recognizer:
	func recognize(stroke: Stroke, opts: Dictionary = {}) -> RecognitionResult:
		var result := super.recognize(stroke, opts)
		for i in result.glyphs.size():
			var g: RecognitionResult.Glyph = result.glyphs[i]
			if g.symbol != "plus" or g.bbox.size.y <= 0.0 or opts.get("habit_winding", {}).has("plus"):
				continue
			var path: PackedVector2Array = last_parts.glyphs[i]
			if path.size() < 2:
				continue
			var start := (path[0].y - g.bbox.position.y) / g.bbox.size.y
			var end := (path[-1].y - g.bbox.position.y) / g.bbox.size.y
			if absf(start - 0.5) <= 0.2 and end > 0.8:
				g.polarity = RecognitionResult.Polarity.NORMAL
			elif absf(end - 0.5) <= 0.2 and start > 0.8:
				g.polarity = RecognitionResult.Polarity.REVERSED
		return result


static func attach(m: DuelMatch) -> Node:
	if m.opts.get("school_lab") != true or m.networked or m.opts.get("ranked", false) or m.opts.get("coop", false):
		return null
	var picker := new()
	picker.name = "SchoolPicker"
	picker._match = m
	picker._choices = m.opts.get("school_symbols", ["wave"]).duplicate()
	if m.opts.has("scroll_trial"):
		var trial: Node = preload("res://scripts/ordan/book/scroll_duel.gd").start(m)
		if trial == null:
			picker.free()
			return null
		picker._required = Grammar.school(trial.school).symbol
		picker._choices = [picker._required]
		for symbol: String in GlyphBank.mvp_symbols():
			picker._available[symbol] = true
		for id: String in preload("res://scripts/ordan/book/ink_scrolls.gd").record():
			picker._available[Grammar.school(id).symbol] = true
	var caster := m.casters[0] as Caster
	caster.recognizer = LabReader.new()
	caster.charged.connect(picker._aim_guide)
	m.court.add_child(picker)
	preload("res://scripts/duel/school_marks.gd").attach(m.court)
	preload("res://scripts/duel/school_tether.gd").attach(m.court)
	preload("res://scripts/duel/school_orbit.gd").attach(m.court)
	Pairs.attach(m.court)
	picker._apply()
	if not m.headless():
		picker.open()
	return picker


func _ready() -> void:
	layer = 118
	process_mode = Node.PROCESS_MODE_ALWAYS
	hide()
	set_process(false)


func _apply() -> void:
	if _required != "" and (_choices.size() not in [1,2] or _required not in _choices \
			or not _choices.all(func(symbol): return _available.has(symbol))):
		_choices = [_required]
	var caster: Caster = _match.casters[0]
	# Closing a reopened sheet without editing must not turn the
	# tutor's temporary pair into the next round's vocabulary.
	if not _borrowed and not _lesson:
		_match.opts.school_symbols = _choices.duplicate()
	# Repeating a school is a real two-glyph recipe. List its template only once.
	caster.symbols = [_choices[0]]
	if _choices.size() == 2 and _choices[1] != _choices[0]:
		caster.symbols.append(_choices[1])
	caster.forms_allowed = _forms()
	caster.earth_spring = _choices == ["square"]
	# Build the chosen templates before the first real-time stroke.
	GlyphBank.recognizer(caster.symbols)


func _forms() -> Array:
	for symbol: String in _choices:
		if not GlyphBank.school_entry(symbol).get("mvp", false):
			# Only the solo lab owns these additional floor casts.
			# The same pair can be drawn in either order. A pair with its
			# own mechanic also opens the other endings it was designed for.
			var open_: Array = ["bolt", "rune", "raise"]
			for form: String in Pairs.forms_of(_choices):
				if form not in open_ and form != "tether":   # (SchoolTether.allowed is the lasso's own gate)
					open_.append(form)
			return open_
	var plain: Array = Tuning.arr("duel.forms").duplicate()
	for form: String in Pairs.forms_of(_choices):      # (two of the seven that own their spell: its campaign forms too)
		if form not in plain:
			plain.append(form)
	return plain


func open() -> void:
	var ci: CasterInput = _match.inputs[0]
	if get_tree().paused or ci.drawing or ci.charged() or ci.ward_held() or ci.fire_held:
		return
	# A launch click must not skip the first display. Later, never swallow
	# the release of a button the duel input has already seen.
	if _shade != null and (Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)):
		return
	_mouse_mode = Input.mouse_mode
	_owns_pause = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if _shade == null:
		_build()
	_edit(0)
	show()
	set_process(true)


func close() -> void:
	if not _owns_pause:
		return
	_apply()
	if _lesson:
		_borrowed = Tutor.begin(_match)
		if _borrowed:
			# The single lesson borrows this vocabulary for one round.
			_match.opts.school_symbols = _previous.duplicate()
		_lesson = false
	if is_instance_valid(_match.court.hud):
		_match.court.hud.dismiss_guide()
	hide()
	set_process(false)
	_resume(true)
	# A movement key may have been released while the court was paused.
	var ci: CasterInput = _match.inputs[0]
	var held := ci.held_directions()
	for key in CasterInput.DIRECTION_KEYS:
		ci.keys[CasterInput.DIRECTION_KEYS[key]] = bool(held.get(key, 0))


func _resume(play := false) -> void:
	if _owns_pause:
		_owns_pause = false
		# During startup a window can still report the pre-duel cursor mode.
		# Give the wand its capture before resuming movement or the bow.
		if play:
			var ci: CasterInput = _match.inputs[0]
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if ci.human and ci.capture_mouse else _mouse_mode
		else:
			Input.mouse_mode = _mouse_mode
		get_tree().paused = false


func _exit_tree() -> void:
	_resume()


func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.keycode == KEY_F2 or (visible and event.keycode == KEY_ESCAPE):
		if visible:
			close()
		elif _match.phase in ["bow", "fight", "final_test"]:
			open()
		get_viewport().set_input_as_handled()


func _edit(index: int) -> void:
	# In a scroll duel the chosen sigil stays on the desk. Tapping any
	# known school edits its partner, including another copy of the sigil.
	_slot = 1 - _choices.find(_required) if _required != "" else index
	if _preview != null:
		_preview.choose(["plus"] if _lesson else _choices)
	_beat = 0.0
	_outward = false
	if _choices == ["square"] and _lassos.is_empty():
		const Slate := preload("res://scripts/ordan/book/lab_slate.gd")
		_lassos.append(Slate.example(1))
		_lassos.append(Slate.example(Slate.STRUT))
	_swap.disabled = _lesson or _choices.size() == 1 or _choices[0] == _choices[1]
	_single.disabled = _lesson or (_choices.size() == 1 and (_required != "" or index == 0))
	for symbol: String in _tiles:
		_tiles[symbol].disabled = _lesson or (_required != "" and not _available.has(symbol))
	if is_instance_valid(_offer):
		_offer.visible = Tutor.offered(_match)
		if _preview != null:
			_preview.compact_header(_offer.visible)
		_offer.queue_redraw()
	_page.queue_redraw()
	for button: Button in _tiles.values():
		button.queue_redraw()


func _choose(symbol: String) -> void:
	if _lesson or (_required != "" and not _available.has(symbol)):
		return
	if _slot == _choices.size() or _choices[_slot] != symbol:
		_borrowed = false
	if _slot == _choices.size():
		_choices.append(symbol)
	else:
		_choices[_slot] = symbol
	_edit(_slot)


func _reverse() -> void:
	if _lesson:
		return
	_borrowed = false
	_choices.reverse()
	_edit(_slot)


func _solo() -> void:
	if _lesson:
		return
	_borrowed = false
	_choices.resize(1)
	if _required != "":
		_choices[0] = _required
	_edit(0)


func _toggle_lesson() -> void:
	if not Tutor.offered(_match):
		return
	_lesson = not _lesson
	if _lesson:
		_previous = _choices.duplicate()
		_choices = ["plus","M"]
	else:
		_choices = _previous.duplicate()
	_edit(0)


func _build() -> void:
	Loc.apply()
	_shade = ColorRect.new()
	_shade.color = Color(NIGHT, 0.95)
	add_child(_shade)
	_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_page = Control.new()
	_page.size = SIZE
	_shade.add_child(_page)
	_page.draw.connect(_draw_page)
	if DisplayServer.get_name() != "headless":
		_preview = preload("res://scripts/duel/school_preview.gd").new()
		_preview.install(_page)
	_shade.resized.connect(_fit)
	_fit()
	for i in 2:
		var slot := _button(Rect2(106 + 588 * i, 108, 456, 112), _edit.bind(i))
		slot.draw.connect(_draw_slot.bind(slot, i))
		_slots.append(slot)
	_swap = _button(Rect2(577, 136, 102, 56), _reverse, Loc.t("Swap"))
	_single = _button(Rect2(1165, 136, 329, 56), _solo, Loc.t("One glyph"))
	if Tutor.offered(_match):
		_offer = _button(Rect2(1110, 31, 384, 56), _toggle_lesson)
		_offer.draw.connect(func():
			var text := Loc.t("Free practice") if _lesson else Loc.t("Dispel a decoy")
			_text(_offer,text,Vector2(0,36),384,25,MINT if _lesson else GOLD))
	# The first three choices compare the three kinds of motion in the lab.
	var symbols: Array = ["wave", "triangle", "square"]
	for symbol: String in GlyphShapes.all_symbols():
		if not symbols.has(symbol):
			symbols.append(symbol)
	for i in symbols.size():
		var symbol: String = symbols[i]
		_paths[symbol] = _path(symbol)
		var tile := _button(Rect2(106 + 200 * (i % 7), 248 + 113 * floori(i / 7.0), 188, 101), _choose.bind(symbol))
		tile.disabled = _required != "" and not _available.has(symbol)
		tile.draw.connect(_draw_tile.bind(tile, symbol))
		_tiles[symbol] = tile
	_button(Rect2(1165, 750, 329, 80), close, Loc.t("Continue") + "     F2", true)


func _fit() -> void:
	var k := minf(_shade.size.x / SIZE.x, _shade.size.y / SIZE.y)
	_page.scale = Vector2.ONE * k
	_page.position = (_shade.size - SIZE * k) * 0.5


func _box(fill: Color, line: Color, width := 1) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = line
	style.set_corner_radius_all(7)
	style.set_border_width_all(width)
	return style


func _button(rect: Rect2, action: Callable, caption := "", primary := false) -> Button:
	var b := Button.new()
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_stylebox_override("normal", _box(GOLD if primary else SLATE, GOLD if primary else EDGE))
	b.add_theme_stylebox_override("hover", _box(PAPER if primary else Color("254359"), PAPER, 2))
	b.add_theme_stylebox_override("pressed", _box(GOLD if primary else NIGHT, GOLD))
	b.add_theme_stylebox_override("disabled", _box(NIGHT, EDGE))
	b.add_theme_stylebox_override("focus", _box(Color.TRANSPARENT, PAPER, 2))
	b.pressed.connect(action)
	_page.add_child(b)
	b.position = rect.position
	b.size = rect.size
	if not caption.is_empty():
		b.draw.connect(func():
			var color := NIGHT if primary else (EDGE.lightened(0.25) if b.disabled else PAPER)
			_text(b, caption, Vector2(0, b.size.y * 0.5 + 8), b.size.x, 27 if primary else 23, color)
		)
	return b


func _text(on: Control, line: String, at: Vector2, width: float, px: int, color: Color) -> void:
	var face := HubFonts.face(true)
	px = HubFonts.size_for(px)
	while px > 14 and face.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > width - 12:
		px -= 1
	on.draw_string(face, at, line, HORIZONTAL_ALIGNMENT_CENTER, width, px, color)


# The desk shows one recipe. The actual order still comes from the stroke.
static func bolt_hint(choices: Array) -> String:
	if choices.size() != 2:
		return ""
	match choices[0] + "+" + choices[1]:
		"Y+Y":
			return Loc.t("Aim beside a runner. Roots pull against their stride.")
		"three_arcs+three_arcs":
			return Loc.t("Hit the floor near a charged wand to delay the shot. A Ward clears it.")
		"horseshoe+spiral":
			return Loc.t("Aim at a foe. The ram sends them sliding along the floor.")
		"spiral+horseshoe":
			return Loc.t("Aim beside a foe. The fan pulls them in after a short delay.")
		"two_bars+claws":
			return Loc.t("A wall behind your target blocks the ambush. Look for open space.")
		"claws+two_bars":
			return Loc.t("Catch an incoming bolt. If none comes, the beast rushes in to bite.")
		"C+X":
			return Loc.t("Hit the floor, then drag the well with your aim. Jump to escape.")
		"X+C":
			return Loc.t("Hit the floor to pin the wand arm. Step away or swap hands with J.")
		"wave+X":
			return Loc.t("Aim at the ground beside a runner to pull them into a whirlpool.")
		"X+wave":
			return Loc.t("Aim ahead of a runner. Water drops from above after a short delay.")
		"spiral+X":
			return Loc.t("Aim at a nearby foe to topple them downwind. A facing Ward blocks the gust.")
		"X+spiral":
			return Loc.t("Mark the floor ahead. The downdraft knocks foes and flying bolts down.")
		"two_bars+infinity":
			return Loc.t("Aim beside a foe. The ring pulls, then blasts. Face it with your Ward.")
		"infinity+two_bars":
			return Loc.t("Aim at a foe to drop a sphere. Step aside or raise a Ward overhead.")
		"three_arcs+hourglass":
			return Loc.t("Hit a foe near a wall. The echo strikes back from behind.")
		"hourglass+three_arcs":
			return Loc.t("Aim at the floor to slow a foe, then catch them with the expanding wave.")
		"Z+three_arcs":
			return Loc.t("Aim beside a runner. A shock wave follows the flash.")
		"three_arcs+Z":
			return Loc.t("Hit a foe. Water discharges the sparks and slows them.")
		"Z+crescent":
			return Loc.t("Shoot across a path. The first crossing trips the wire.")
		"crescent+Z":
			return Loc.t("Hit the floor in the same steam cloud as your foe to slow them.")
		"triangle+crescent":
			return Loc.t("Aim at the floor. Light lifts the fog, leaving slick ice.")
		"crescent+triangle":
			return Loc.t("Hit a foe to lay black ice. Walk slowly or jump. Fire melts it.")
		"triangle+S":
			return Loc.t("Hit cover to turn it into clear glass. Nobody can hide behind it.")
		"square+S":
			return Loc.t("Hit a foe standing on stone. The stone boot sticks to the floor.")
		"S+triangle":
			return Loc.t("Coat the floor with glass. You can slip on it too.")
		"S+square":
			return Loc.t("Lay stone over a slippery patch to regain your footing.")
		"S+omega":
			return Loc.t("Ground") + "    /    " + Loc.t("Levitation")
		"omega+S":
			return Loc.t("Aim between you and a foe. The steel disc throws back whatever hits it.")
	return ""


# F2 chooses a vocabulary, not a cast. Use the order the player really
# drew, only for a clean, paid Bolt which can use the advertised handler.
func _aim_guide(ev: CastEvent) -> void:
	const Trial := preload("res://scripts/duel/school_bolt.gd")
	var hud: OrdanHud = _match.court.hud
	if not is_instance_valid(hud) or ev == null or ev.spec == null or ev.result == null \
			or ev.result.glyphs.size() != 2 or not Trial.Wire.paid(_match, ev):
		return
	var s := ev.spec
	var tip := bolt_hint([ev.result.glyphs[0].symbol, ev.result.glyphs[1].symbol])
	var control: bool = s.subject in ["nature","sound"] and s.subject == s.payload and Trial.takes(s) \
		and s.quality == RecognitionResult.Quality.CLEAN and s.polarity == RecognitionResult.Polarity.NORMAL \
		and s.power > 0.0 and s.copies == 1 and not s.homing and s.bounces == 0 \
		and not ev.result.echo and not Grammar.extras(s).get("echo", false)
	if tip.is_empty() or not (control or Trial.Tides.matches(ev) or Trial.GateBeast.matches(ev) \
			or Trial.Resonance.matches(ev) or Trial.Wire.eligible(_match, ev) or Trial.Kiln.accepts(ev) \
			or Trial.Reverse.matches(ev) or Trial.Machine.matches(ev) or Trial.Spring.matches(ev) or Trial.Trawl.matches(ev) \
			or Trial.Palm.matches(ev) or Trial.Storm.matches(ev) or Trial.Pressure.matches(ev) \
			or Trial.Fold.matches(ev) or Trial.Murk.matches(ev)):
		return
	var order := "%s   ›   %s" % [Loc.t(s.subject.capitalize()), Loc.t(s.payload.capitalize())]
	hud.guide_bolt(ev, order, tip)


func _draw_button_name() -> String:
	var ci: CasterInput = _match.inputs[0]
	return Loc.t("right") if ci.swap_buttons else Loc.t("left")


static func time_orbit_advice() -> Array:
	return [Loc.t("Draw an hourglass, then a wide flat loop below it. Release to start Time Orbit."),
		Loc.t("Amber ticks slow shots and nearby foes. Chaos breaks them.")]


func _draw_page() -> void:
	if is_instance_valid(_offer) and _offer.visible:
		var tip := Vector2(319, 59)
		_page.draw_line(Vector2(277, 59), tip, GOLD, 2.0)
		for dy in [-7, 7]:
			_page.draw_line(tip, tip + Vector2(-10, dy), GOLD, 2.0)
	else:
		for x in [106, 375, 1110, 1379]:
			_page.draw_line(Vector2(x, 59), Vector2(x + 115, 59), Color(GOLD, 0.55), 1.4)
	var headline := Loc.t("Spell laboratory")
	if _lesson:
		headline = Loc.t("Dispel a decoy")
	if _required != "":
		headline = Loc.t("Cast %s and win") % Loc.t(GlyphBank.school_of(_required).capitalize())
	_text(_page, headline, Vector2(500, 73), 600, 44, PAPER)
	_page.draw_line(Vector2(106, 714), Vector2(1494, 714), Color(GOLD, 0.55), 1.4)
	var hand := _draw_button_name()
	var how := Loc.t("Hold the %s mouse button. Draw, flick up and left, then release. Aim and click.") % hand
	if flick(_choices[-1]).x > 0:
		how = Loc.t("Hold the %s mouse button. Draw, flick up and right, then release. Aim and click.") % hand
	var hint := Loc.t("Start at the red dot")
	if _choices == ["wave"]:
		# This is also the default card. Label the regular Bolt separately.
		hint = Loc.t("For a Water Mark, draw a wave, pause briefly, then go down-right and up-right.")
		how = Loc.t("Bolt") + "    " + how
	elif _choices == ["M"]:
		hint = Loc.t("For a Fire Mark, draw M, pause briefly, then go down-right and up-right.")
		how = Loc.t("Release the %s mouse button. Aim and click. Hit the mark with a Bolt.") % hand
	if _choices.size() == 2:
		hint = Loc.t("Keep holding. When the ring fills, draw the next glyph from the same point.")
	if _lesson:
		hint = Loc.t("Bot") + "   ·   " + Loc.t("Illusion") + "   ?       /       " + Loc.t("Light") + "   +"
	var ending := Loc.t("Bolt")
	var academy := _forms().has("raise")
	if _lesson:
		# The tutor accepts one Bolt only. Give the player its entire
		# gesture here and leave the other endings on the free desk.
		var instruction := Loc.t("Draw Light alone. Aim beside the decoy before it fades.")
		_text(_page, ending + "   ·   " + instruction, Vector2(245, 756), 900, 26, GOLD)
	elif academy:
		if _choices == ["hourglass"]:
			_text(_page, time_orbit_advice()[1], Vector2(245, 741), 900, 21, GOLD)
		var tip := bolt_hint(_choices)
		if not tip.is_empty():
			_text(_page, Loc.t("Bolt") + "   ·   " + tip, Vector2(245, 741), 900, 21, GOLD)
		_text(_page, floor_advice(_choices), Vector2(245, 838), 900, 22, GOLD)
	if _choices == ["square"]:
		ending = Loc.t("Raise")
		hint = Loc.t("Hold the %s mouse button. Draw a square clockwise, flick up and release.") % hand
		how = Loc.t("Aim at your feet and click to jump forward.")
		_text(_page, hint, Vector2(245, 743), 900, 22, MINT)
		_text(_page, how, Vector2(245, 772), 900, 22, PAPER)
		_text(_page, Loc.t("For an Earth Tether, draw a clockwise square, a straight line and a small loop at its tip."),
			Vector2(245, 805), 900, 22, GOLD)
		hint = Loc.t("For a Strut, draw a counterclockwise square, a straight line and a small loop. It pushes the ends apart.")
		how = Loc.t("Release, aim and click. Pin a second point or spend one dash to move yourself.")
	elif _choices == ["triangle"]:
		const Slate := preload("res://scripts/ordan/book/lab_slate.gd")
		_text(_page, Loc.t("Tether") + "   ·   " + Slate.card_hint(Slate.ICE_TETHER), Vector2(245, 741), 900, 21, GOLD)
		hint = Loc.t("Draw a triangle, then a wide flat loop below it. Release to orbit ice shards.")
		how = Loc.t("Bolt") + "    " + how
	elif _choices == ["hourglass"]:
		hint = time_orbit_advice()[0]
		how = Loc.t("Bolt") + "    " + how
	var y := 835 if _choices == ["square"] else (772 if academy else 779)
	if _lesson:
		y = 795
	_text(_page, hint, Vector2(245, y), 900, 23, MINT)
	_text(_page, how, Vector2(245, y + (38 if _lesson or not academy else 32)), 900, 23, PAPER)
	_text(_page, ending, Vector2(96, 828), 150, 22, MINT)
	_arrow(_page, Vector2(171, 771), 40)


# Describe the specific floor hit when the medallion shows a spring.
# Changing the instruction does not change the available endings.
static func floor_advice(choices: Array) -> String:
	if choices == ["S", "omega"]:
		return Loc.t("Aim at the floor. Step on the springboard to jump.")
	if choices == ["omega", "S"]:
		return Loc.t("Aim at the floor. The steel disc throws stones and bodies back.")
	return Loc.t("Flick down for a Rune or up for a Raise. Aim at the floor and click.")


## A left flick retraces the tip of Blades, which can resemble a Tether.
static func flick(last: String) -> Vector2:
	return Vector2(1, -1) if last == "barb" else Vector2(-1, -1)


func _direction() -> Vector2:
	return Vector2.UP if _choices == ["square"] else flick(_choices[-1])


func _arrow(on: Control, center: Vector2, span: float) -> void:
	var half := _direction() * span * 0.5
	var tip := center + half
	var base := tip - half * 0.4
	var wing := half.orthogonal() * 0.4
	on.draw_line(center - half, tip, GOLD, 2.5, true)
	on.draw_polyline([base - wing, tip, base + wing], GOLD, 2.5, true)
	on.draw_circle(center - half, 3.5, GOLD)


func _process(delta: float) -> void:
	if _preview != null:
		_preview.advance(delta)
	var cycle := _choices.size() * (1.0 + Tuning.f("casting.comma_pause_s")) + 0.4
	if _choices == ["square"] and _beat+delta>=cycle:
		_outward = not _outward
	_beat = fposmod(_beat + delta,cycle)
	for slot in _slots:
		slot.queue_redraw()


func _draw_slot(button: Button, index: int) -> void:
	if index == _slot:
		button.draw_style_box(_box(Color(GOLD, 0.07), GOLD, 2), Rect2(Vector2.ZERO, button.size))
	var role := Loc.t("Flight") if index == 0 else Loc.t("Impact")
	if _lesson:
		role = Loc.t("Lesson") if index==0 else Loc.t("Free practice")
	if _required != "" and index != _slot:
		role = Loc.t("Ink scrolls")
	if index==0 and _choices == ["square"]:
		role = Loc.t("Strut") if _outward else Loc.t("Tether")
	elif index == 0 and (_choices == ["M"] or _choices == ["wave"]):
		role = Loc.t("Mark")
	var prefix := "" if _lesson else "%02d    " % (index + 1)
	_text(button, prefix + role.to_upper(), Vector2(182, 34), 260, 19, GOLD)
	if index == _choices.size():
		_text(button, "+", Vector2(0, 76), 182, 54, MINT)
		_text(button, Loc.t("Select"), Vector2(182, 85), 260, 32, MINT)
		return
	var symbol: String = _choices[index]
	var pause := Tuning.f("casting.comma_pause_s")
	var progress := clampf(_beat - index * (1.0 + pause), 0.0, 1.0)
	if _choices == ["square"]:
		_draw_lasso(button)
		_text(button, Loc.t("Earth"), Vector2(182, 85), 260, 34, PAPER)
		return
	_glyph(button, symbol, Vector2(64, 56), 73, progress)
	if _choices == ["M"] or _choices == ["wave"]:
		# The optional Mark tick continues from the glyph's final point.
		# The separate Bolt arrow remains in the footer.
		var path: PackedVector2Array = _paths[symbol]
		var start := Vector2(64, 56) + path[-1] * 73.0
		var low := start + Vector2(9, 9)
		var high := low + Vector2(19, -20)
		var tick := clampf((_beat - 1.23) / 0.36, 0.0, 1.0)
		var dip := start.lerp(low, minf(1.0, tick * 3.0))
		var rise := low.lerp(high, maxf(0.0, tick * 1.5 - 0.5))
		button.draw_polyline([start, low, high], Color(MINT, 0.42), 3.0, true)
		if tick > 0.0:
			button.draw_line(start, dip, MINT, 3.5, true)
		if tick > 1.0 / 3.0:
			button.draw_line(low, rise, MINT, 3.5, true)
		if progress >= 1.0:
			button.draw_circle(dip if tick <= 1.0 / 3.0 else rise, 4.5, Color.WHITE)
	elif _lesson or index == _choices.size() - 1:
		_arrow(button, Vector2(146, 56), 28)
	else:
		var fill := clampf((_beat - 1.0) / pause, 0.0, 1.0)
		var joint := Vector2(146, 44)
		button.draw_circle(joint, 18, EDGE, false, 3, true)
		if fill > 0.0:
			button.draw_arc(joint, 18, -PI / 2, TAU * fill - PI / 2, 42, MINT, 3, true)
		if fill >= 1.0:
			button.draw_polyline([joint + Vector2(-8,0), joint + Vector2(-3,5), joint + Vector2(8,-6)], MINT, 3, true)
		else:
			for x in [-4, 4]:
				button.draw_line(joint + Vector2(x, -6), joint + Vector2(x, 6), GOLD, 3)
	_text(button, Loc.t(GlyphBank.school_of(symbol).capitalize()), Vector2(182, 85), 260, 34, PAPER)


func _draw_lasso(button: Button) -> void:
	if _lassos.is_empty():
		return
	# Same two physical strokes as the G-key guide in free practice. Reverse
	# the square only. The lasso stays at the end and starts at the pen tip.
	var sample := _lassos[int(_outward)]
	var rect := Rect2(sample.points[0],Vector2.ZERO)
	for pt in sample.points:
		rect = rect.expand(pt)
	var fit := minf(88.0/rect.size.y,130.0/rect.size.x)
	var path := PackedVector2Array()
	var step := 0
	for i in sample.size():
		path.append(Vector2(81,56)+(sample.points[i]-rect.get_center())*fit)
		if sample.times[i]<=sample.released_at*_beat/1.5:
			step = i
	var ink := MINT if _outward else GOLD
	button.draw_polyline(path,Color(ink,0.4),3.0,true)
	if step>0:
		button.draw_polyline(path.slice(0,step+1),ink,3.6,true)
	button.draw_circle(path[step],4,Color.WHITE)
	button.draw_circle(path[0],5,Color("ff7065"))
	for sign_: float in [-1.0,1.0]:
		var center := Vector2(162+sign_*9,56)
		var dx := Vector2.RIGHT*sign_*(3.5 if _outward else -3.5)
		button.draw_polyline([center-dx+Vector2.UP*6,center+dx,center-dx+Vector2.DOWN*6],ink,2.5,true)


func _draw_tile(tile: Button, symbol: String) -> void:
	if tile.disabled and not _lesson:
		# An unopened page has neither a glyph nor its true name yet.
		tile.draw_arc(Vector2(94,40), 17, 1.1*PI, 1.9*PI, 18, MUTE_INK, 3.0, true)
		tile.draw_rect(Rect2(73,37,42,30), MUTE_INK, false, 2.0)
		tile.draw_circle(Vector2(94,51), 4, MUTE_INK)
		return
	if _choices.has(symbol):
		var active: bool = _slot < _choices.size() and _choices[_slot] == symbol
		var accent := GOLD if active else MINT
		tile.draw_style_box(_box(Color(accent, 0.08), accent, 2), Rect2(Vector2.ZERO, tile.size))
		var mark := "1+2" if _choices.count(symbol) == 2 else str(_choices.find(symbol) + 1)
		if not _lesson:
			_text(tile, mark, Vector2(136, 26), 48, 18, accent)
	_glyph(tile, symbol, Vector2(94, 35), 46, 1.0)
	_text(tile, Loc.t(GlyphBank.school_of(symbol).capitalize()), Vector2(0, 88), 188, 23, PAPER)


func _path(symbol: String) -> PackedVector2Array:
	var points := GlyphShapes.build(symbol)
	var bounds := Rect2(points[0], Vector2.ZERO)
	for point in points:
		bounds = bounds.expand(point)
	for i in points.size():
		points[i] = (points[i] - bounds.get_center()) / maxf(bounds.size.x, bounds.size.y)
	return points


func _glyph(on: Control, symbol: String, center: Vector2, span: float, progress: float) -> void:
	var points: PackedVector2Array = Transform2D(0, Vector2.ONE * span, 0, center) * _paths[symbol]
	var tint := GlyphBank.color_of(symbol).lerp(PAPER, 0.30)
	on.draw_polyline(points, Color(tint, 0.45), 3.0, true)
	var end := int(progress * (points.size() - 1))
	if end > 0:
		on.draw_polyline(points.slice(0, end + 1), tint, 3.5, true)
		if progress < 1.0:
			on.draw_circle(points[end], 4.5, Color.WHITE)
	on.draw_circle(points[0], 5, Color("ff7065"))
