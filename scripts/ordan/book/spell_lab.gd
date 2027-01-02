extends Node
## Reusable practice court and first lesson. Both use the ordinary CasterInput,
## Ward, dodge and DuelSpells. Only the parent recorder writes the grimoire.
signal court_ready(c: Courtyard)
signal leave
signal book_requested
signal duel_requested
signal lesson_finished

const Slate := preload("res://scripts/ordan/book/lab_slate.gd")
const EndingHelp := preload("res://scripts/ordan/book/ending_help.gd")
const START := Vector3(6.0, 0, -6.0)
const TARGET := Vector3(6.0, 0, 6.0)
const SCREEN := Vector3(8.25, 0, 0.0)
const SYMBOL := {"fire":"M", "water":"wave", "earth":"square", "air":"spiral",
	"ice":"triangle", "telekinesis":"C", "blades":"barb"}
const LESSON := [["fire", "", "burst"], ["water", "", "bolt"], ["earth", "", "wall"],
	["air", "", "burst"], ["ward"], ["dodge"], ["fire", "water"], ["water", "fire"]]
var court: Courtyard
var spells: DuelSpells
var ward: DuelWard
var dodge: DuelDodge
var selected := 0
var screen: Breakable
var stone: Breakable
var lesson := false
var lesson_step := 0
var story_available := false
var _stone_delay := 0.0
var _impact_view := Vector2.ZERO
var comparison: Array = []
var comparing := false
var last: Dictionary = {}
var slate: Slate
var notice := ""
var _notice_s := 0.0
var _history := {}
var _recent := {}
var _clean := {}
var _headless := false
var _rebuilding := false
var _suspended := false
var _resume_mode := Node.PROCESS_MODE_INHERIT
var _previous_mouse := Input.MOUSE_MODE_VISIBLE
var _previous_accumulated := true


static func open(parent: Node, headless: bool, first_lesson := false) -> Node:
	var lab: Variant = load("res://scripts/ordan/book/spell_lab.gd").new()
	lab.name = "SpellLab"
	lab._headless = headless
	lab.lesson = first_lesson
	lab._previous_mouse = Input.mouse_mode
	lab._previous_accumulated = Input.use_accumulated_input
	parent.add_child(lab)
	lab._build()
	return lab


func _build() -> void:
	RuneTrap.reset()
	court = Courtyard.new()
	add_child(court)
	court.build(_headless)
	court.spawns[0].position = START
	court.spawns[1].position = TARGET
	court.spawn_duelists()
	screen = court.add_wood_screen(SCREEN, atan2(START.x - SCREEN.x, START.z - SCREEN.z))
	stone = court.low_walls[1]
	court.play()
	court.caster.frame_clock = _headless
	_select_alphabet()
	court.casting.draw_then_aim = true
	SpellLabel.policy = "world"
	spells = DuelSpells.attach(court)
	preload("res://scripts/duel/school_marks.gd").attach(court)
	preload("res://scripts/duel/school_tether.gd").attach(court)
	preload("res://scripts/duel/school_orbit.gd").attach(court)
	var w: Wizard = court.wizards[0]
	ward = DuelWard.attach(w, court.caster, court.casting.pool)
	dodge = DuelDodge.attach(w, court.caster)
	DuelMatch.Book.attach(w, court.caster)
	DuelMatch.Glance.attach(court, court.caster, court.casting)
	ward.raised.connect(_raised)
	dodge.dodged.connect(_dodged)
	spells.released.connect(_cast)
	court.casting.fizzled.connect(_fizzled)
	court.caster.stroke_started.connect(_show_guide)
	if not _headless:
		var music := OrdanScore.attach(court, "courtyard", court.wizards, [screen, stone])
		music.begin()
		slate = Slate.new()
		slate.lab = self
		court.hud.add_child(slate)
	select_target(selected)
	_rebuilding = false


func _exit_tree() -> void:
	if not is_instance_valid(DuelMatch.current):
		DuelWard.remove_hooks()
	Input.use_accumulated_input = _previous_accumulated
	Input.mouse_mode = _previous_mouse


func suspend(value: bool) -> void:
	if _suspended == value or not is_instance_valid(court):
		return
	_suspended = value
	var ci := court.caster
	if value:
		_resume_mode = process_mode
		if ci.drawing:
			ci.cancel("button")
		ci.unpress(Stroke.Hand.LEFT)
		ci.unpress(Stroke.Hand.RIGHT)
		for key in ci.keys:
			ci.keys[key] = false
		ci.wizard.move_world = Vector3.ZERO
		ci.book_key.emit(false)   # (F let go under the academy's book is not heard here)
	process_mode = Node.PROCESS_MODE_DISABLED if value else _resume_mode
	if ci.capture_mouse:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if value else Input.MOUSE_MODE_CAPTURED


func reset_room() -> void:
	if _rebuilding or _suspended:
		return
	_rebuilding = true
	_replace.call_deferred()


func _replace() -> void:
	if not is_inside_tree() or is_queued_for_deletion():
		return
	# Free the old singletons before attaching the next ones. Keep discoveries
	# and the current exercise across attempts, never an old projectile.
	const Travel = preload("res://scripts/ordan/hub/travel_screen.gd")
	var sheet: Travel
	if not _headless and DisplayServer.get_name() != "headless":
		sheet = Travel.new()
		await sheet.enter(self,"lesson" if lesson else "practice")
		if not is_inside_tree() or is_queued_for_deletion():
			return
	_recent.clear()
	_stone_delay = 0.0
	notice = ""
	court.free()
	_build()
	court_ready.emit(court)
	if sheet:
		sheet.leave()


func target_point(index: int) -> Vector3:
	match index:
		0:
			var f: Fighter = court.wizards[1].f
			if f.alive and is_instance_valid(f.torso):
				return f.torso.global_position
		1:
			if is_instance_valid(screen) and not screen.broken:
				return screen.global_position + Vector3.UP * 0.95
		2:
			if is_instance_valid(stone) and not stone.broken:
				return stone.global_position + Vector3.UP * 0.52
	return Vector3.INF


func select_target(index: int) -> bool:
	if not is_instance_valid(court) or court.caster.drawing or _suspended or index not in [0,1,2]:
		return false
	var at := target_point(index)
	if not at.is_finite():
		_hint(Loc.t("Target lost. Press R to rebuild."))
		return false
	_stone_delay = 0.0
	selected = index
	# Leave the camera free afterwards. Its shoulder offset and shortened arm
	# near the courtyard edge both affect the actual centre ray.
	var cam := court.magister
	var delta := at - cam.pivot()
	cam.yaw = atan2(delta.x, delta.z)
	for i in 6:
		cam.place(0.0)
		delta = at - cam.global_position
		cam.yaw = atan2(delta.x, delta.z)
		cam.pitch = atan2(delta.y, Vector2(delta.x, delta.z).length())
	cam.place(0.0)
	return true


func _hint(text: String) -> void:
	notice = text
	_notice_s = 2.5


func _process(dt: float) -> void:
	if _notice_s > 0.0:
		_notice_s -= dt
		if _notice_s <= 0.0:
			notice = ""


## The Water Bolt used to leave the screen on its very first frame.
## Let the hit play out. A manual aim, target key or fresh stroke wins.
func _physics_process(dt: float) -> void:
	if _stone_delay <= 0.0 or _suspended or _rebuilding:
		return
	var cam := court.magister
	if not lesson or lesson_step != 2 or court.caster.drawing or court.caster.charged() \
			or Vector2(cam.yaw, cam.pitch).distance_to(_impact_view) > 0.035:
		_stone_delay = 0.0
		return
	_stone_delay -= dt
	if _stone_delay <= 0.0:
		select_target(2)


func _fizzled(_stroke: Stroke, _at: Vector3, _why: String) -> void:
	_retry()


func _retry() -> void:
	if lesson and lesson_step in [6, 7]:
		_hint(Loc.t("Both symbols must be in one stroke. Wait for the flash between them."))
	elif lesson and lesson_step in [0, 3]:
		_hint(Loc.t("Stop moving the mouse at the end. Then release for a Burst."))
	elif lesson and lesson_step == 1:
		_hint(Loc.t("Try a slant. Move left as far as you move up."))
	else:
		_hint(Loc.t("Try a larger, steadier stroke."))


func _raised(_w: Wizard) -> void:
	if lesson and lesson_step == 4:
		_advance()


func _dodged(_w: Wizard, _dir: Vector3) -> void:
	if lesson and lesson_step == 5:
		_advance()


func _advance() -> void:
	notice = ""
	lesson_step += 1
	if lesson_step == LESSON.size():
		lesson_finished.emit()
	elif lesson_step == 2:
		# Keep the new wall out of the open lane for the pair exercise.
		_impact_view = Vector2(court.magister.yaw, court.magister.pitch)
		_stone_delay = 0.60
	elif lesson_step in [1, 3, 6]:
		select_target(0)


func _cast(ev: CastEvent, effects: Array) -> void:
	if ev.slot != 0:
		return
	var s := ev.spec
	var k := _key(s.subject, s.payload, s.form)
	# The recorder resolves placements inside this signal and projectiles later.
	# Keep only candidates from this release, including a fan of bolts.
	_recent[k] = {"cost": maxf(0.0, ev.mana_before - ev.mana_after), "tip": ev.tip, "effects": effects}
	if effects.is_empty() or s.backfire or s.quality != RecognitionResult.Quality.CLEAN:
		_retry()
		return
	_clean[s.subject] = int(_clean.get(s.subject, 0)) + 1
	if not lesson or lesson_step >= LESSON.size() or lesson_step in [4, 5]:
		return
	# The last two exercises teach ordering. A clean two-glyph Raise,
	# Burst or other real cast demonstrates it as well as a Bolt.
	var actual := [s.subject, s.payload] if lesson_step in [6, 7] else [s.subject, s.payload, s.form]
	if LESSON[lesson_step] == actual and not ev.result.echo:
		_advance()
	elif lesson_step == 1 and actual == ["water", "", "beam"]:
		_hint(Loc.t("You held too long. Release as soon as the flick ends."))
	else:
		_retry()


static func _key(subject: String, payload: String, form: String) -> String:
	return subject + "|" + payload + "|" + form


## Only actual recorder results become comparisons. Preserve the outcome of
## this attempt separately from a spell's best-ever grimoire entry.
func on_entry(row: Dictionary) -> void:
	if row.is_empty() or not row.has_all(["subject", "payload", "form", "state"]):
		return
	var result := row.duplicate(true)
	result.state = row.get("outcome", row.state)
	if result.state != "known":
		result.effect = ""
		result.surface = ""
	var key := _key(row.subject, row.payload, row.form)
	var sample: Dictionary = _recent.get(key, {})
	if not sample.is_empty():
		result.cost = sample.cost
		for fx in sample.effects:
			if result.state != "known" or not is_instance_valid(fx):
				continue
			var hit: Dictionary = fx.solid_hit
			if hit.has("at") and hit.has("J"):
				result.momentum = float(hit.J)
				result.distance = (hit.at as Vector3).distance_to(sample.tip)
				break
	_recent.erase(key)
	last = result
	_history[key] = result
	comparing = false
	if row.payload != "" and row.subject != row.payload:
		comparison = [result]
		var opposite := _key(row.payload, row.subject, row.form)
		if _history.has(opposite):
			comparison.append(_history[opposite])
			comparing = true


func lesson_glyphs() -> Array:
	if not lesson or lesson_step >= LESSON.size():
		return []
	var symbols := []
	for school: String in LESSON[lesson_step]:
		if SYMBOL.has(school):
			symbols.append(SYMBOL[school])
	return symbols


## Use the same pause as the live recognizer. A partially filled ring
## resets on motion. A completed ring stays lit through the second glyph.
func pause_progress() -> float:
	var ci := court.caster
	if not ci.drawing or ci.stroke == null or ci.stroke.size() < 2:
		return 0.0
	if court.casting.part > 0:
		return 1.0
	var still := ci.stroke_time() - ci.stroke.times[-1]
	return clampf(still / Tuning.f("casting.comma_pause_s"), 0.0, 0.999)


func story_shortcut() -> bool:
	return story_available and lesson and lesson_step == LESSON.size()


func title() -> String:
	if not lesson:
		return Loc.t("Spell laboratory")
	var task := Loc.t(Slate.NAMES[lesson_step])
	if lesson_step < 4:
		var goal: Array = LESSON[lesson_step]
		var name_in_book := SpellNames.render(Grammar.name_parts(goal[0], "", goal[2], false), court.casting.language)
		if task != name_in_book:
			return task + "  ·  " + name_in_book
	return task


func instruction() -> String:
	var ci := court.caster
	var right := ci.wand_hand() == ci.hand_of_button(MOUSE_BUTTON_RIGHT)
	var hand := Loc.t("right") if right else Loc.t("left")
	if ci.charged():
		if lesson and lesson_step in [0, 3] and court.casting.charge.school == LESSON[lesson_step][0]:
			return Loc.t("Click to fire. Try again and stop moving before you release.")
		return EndingHelp.aim(court.casting.charge.form, hand)
	if not lesson:
		return Loc.t("Hold the %s mouse button to draw. Release, then aim a Bolt and click again.") % hand
	match lesson_step:
		0:
			return Loc.t("Hold the %s mouse button. Draw an M from the lower left and release for a close Burst.") % hand
		1:
			return Loc.t("Draw a wave. Flick up and left.") + "\n" + EndingHelp.comparison("\n")
		2:
			return Loc.t("Draw a square. Finish with a long horizontal line. Release, aim and click to place the Wall.")
		3:
			return Loc.t("Trace a spiral. Stop the mouse, then release.")
		4:
			return Loc.t("Hold the %s mouse button to raise your Ward.") % (Loc.t("left") if right else Loc.t("right"))
		5:
			return Loc.t("Lower the Ward. Hold a movement key and press Shift to dash.")
		6, 7:
			var first := "M" if lesson_step == 6 else "~"
			var second := "~" if lesson_step == 6 else "M"
			if pause_progress() >= 1.0:
				return Loc.t("Keep holding. Draw %s from the same point, then release.") % second
			return Loc.t("Hold the %s mouse button. Draw %s. Stop until the ring fills.") % [hand, first]
	var message := Loc.t("C shows or hides the comparison. B opens your book. Enter starts a duel.")
	if story_shortcut():
		message = Loc.t("F5 starts or resumes the story.") + "\n" + message
	return message


func _show_guide(_hand: int, _point: Vector3) -> void:
	_stone_delay = 0.0
	notice = ""
	if _headless or not lesson:
		return
	var symbols := lesson_glyphs()
	if symbols.is_empty() or int(_clean.get(LESSON[lesson_step][0], 0)) >= 10:
		return
	var trace := court.caster.trace
	if is_instance_valid(trace):
		Slate.chalk(trace, symbols)


## Free practice has the entire book. The introductory lesson keeps
## its original alphabet so a partial first glyph has fewer competitors.
func _select_alphabet() -> void:
	court.casting.symbols = Caster.mvp_symbols() if lesson else GlyphShapes.all_symbols()


func toggle_lesson() -> void:
	_stone_delay = 0.0
	lesson = not lesson
	_select_alphabet()
	if lesson and lesson_step >= LESSON.size():
		lesson_step = 0


func _unhandled_key_input(ev: InputEvent) -> void:
	if _suspended or _rebuilding or not ev is InputEventKey or not ev.pressed or ev.echo or court.caster.drawing:
		return
	var code: Key = ev.physical_keycode if ev.physical_keycode != KEY_NONE else ev.keycode
	match code:
		KEY_1, KEY_2, KEY_3:
			select_target(code - KEY_1)
		KEY_R:
			reset_room()
		KEY_L:
			toggle_lesson()
		KEY_C:
			if comparison.is_empty():
				_hint(Loc.t("Cast two different glyphs to compare their order."))
			else:
				comparing = not comparing
		KEY_ENTER, KEY_KP_ENTER:
			get_viewport().set_input_as_handled()
			duel_requested.emit()
			return
		_:
			return
	get_viewport().set_input_as_handled()
