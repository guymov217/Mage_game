extends Control
## Input only. The sole copy of the recipe lives on the pages at the wrist.
## Experimental. Installed only by the off-hand book trial.
const Volume := preload("res://scripts/ordan/book/held_volume.gd")
const Pages := preload("res://scripts/ordan/book/glance_pages.gd")
const COLOURS := {"fire":"f38541", "water":"64d1f2", "ice":"b0efff", "earth":"d79e60",
	"air":"85e4c3", "blades":"e2e1d4", "light":"fff396","telekinesis":"daa7f6",
	"lightning":"d4b2ff", "necromancy":"77e4ad","blood":"ff7684"}
var showing := false
var pinned := false
var page := 0
var cards: Array = []
var volume: Node3D
var _trial: DuelMatch
var _input_hand: CasterInput
var _preset: Array
var _stowed := false


func bind(m: DuelMatch, recipes: Array = []) -> void:
	name = "QuickBook"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	# No HUD surface, even when a recipe is selected.
	hide()
	set_process(false)
	_trial = m
	_input_hand = m.inputs[0]
	_preset = recipes.slice(0, Pages.LIMIT)
	volume = Volume.new()
	m.court.add_child(volume)
	volume.bind(m.wizard(0))
	_input_hand.stroke_started.connect(_started)
	_input_hand.ward_button.connect(_ward)
	m.casters[0].cast.connect(_fired)
	m.casters[0].hands_lost.connect(func(_w: Wizard): cancel())
	m.phase_changed.connect(func(p: String, _i: int):
		if p != "fight": cancel())
	_refresh()


func _refresh() -> void:
	var old: Dictionary = cards[page] if page < cards.size() else {}
	cards = Pages.pages(_trial.casters[0]) if _preset.is_empty() else _preset
	page = 0
	for i in cards.size():
		if cards[i].a == old.get("a") and cards[i].b == old.get("b") and cards[i].form == old.get("form"):
			page = i
			break


func _ready_for_book() -> bool:
	if not is_instance_valid(_trial) or _trial.phase != "fight" or get_tree().paused or not is_instance_valid(_input_hand):
		return false
	var w := _input_hand.wizard
	return is_instance_valid(w) and is_instance_valid(w.f) and w.f.alive \
			and CastBody.hand_there(w, "L") and CastBody.hand_there(w, "R")


func show_book() -> void:
	if showing or _stowed or not _ready_for_book() or _input_hand.drawing or _input_hand.ward_held() or _input_hand.charged():
		return
	_refresh()
	showing = true
	pinned = false
	set_process(true)
	_set_ink()
	volume.set_reading(true)
	volume.set_open(true)


func _set_ink() -> void:
	if cards.is_empty():
		volume.set_recipe(PackedVector2Array(), PackedVector2Array(), Color.WHITE, Color.WHITE, "", "")
		return
	var card: Dictionary = cards[page]
	var a := GlyphBank.canonical_path(card.a)
	var b := GlyphBank.canonical_path(card.b) if card.b != "" else PackedVector2Array()
	volume.set_recipe(a, b, Color(COLOURS.get(card.school_a, "efa365")),
			Color(COLOURS.get(card.school_b, "b3d5fa")), card.form, card.name)


func step_page(direction: int) -> void:
	if not showing or cards.size() < 2:
		return
	page = posmod(page + direction, cards.size())
	_set_ink()
	volume.turn_page()


func release_book() -> void:
	if not showing:
		return
	if cards.is_empty():
		cancel()
		return
	showing = false
	pinned = true
	volume.set_reading(false)


func _started(_hand: int, _point: Vector3) -> void:
	release_book()


func _ward(down: bool) -> void:
	if down:
		release_book()
		if pinned:
			_stowed = true
			volume.set_open(false)
	elif _stowed:
		_stowed = false
		if pinned and _ready_for_book():
			volume.set_open(true)
		else:
			cancel()


func cancel() -> void:
	pinned = false
	showing = false
	_stowed = false
	set_process(false)
	if is_instance_valid(volume):
		volume.set_reading(false)
		volume.set_open(false)


func _exit_tree() -> void:
	if is_instance_valid(volume) and not volume.is_queued_for_deletion():
		volume.queue_free()


func cast_result(success: bool) -> void:
	if success:
		cancel()


func _fired(ev: CastEvent) -> void:
	if pinned and ev.spec != null:
		var card: Dictionary = cards[page]
		cast_result(ev.spec.subject == card.school_a and ev.spec.payload == card.school_b and ev.spec.form == card.form)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		cancel()


func _input(e: InputEvent) -> void:
	if not _ready_for_book() or e.is_echo():
		return
	if e is InputEventKey and (e.physical_keycode == KEY_F or e.keycode == KEY_F):
		if e.pressed:
			show_book()
		else:
			release_book()
	elif e is InputEventJoypadButton and e.button_index == JOY_BUTTON_LEFT_SHOULDER:
		if e.pressed:
			show_book()
		else:
			release_book()
	elif (showing or pinned) and e is InputEventKey and e.keycode == KEY_ESCAPE and e.pressed:
		cancel()
	elif showing and e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_UP]:
		step_page(1 if e.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1)
	elif showing and e is InputEventJoypadButton and e.pressed and e.button_index in [JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_LEFT]:
		step_page(1 if e.button_index == JOY_BUTTON_DPAD_RIGHT else -1)
	else:
		return
	get_viewport().set_input_as_handled()


func _process(_dt: float) -> void:
	if not _ready_for_book() or not is_instance_valid(volume) or (not _stowed and not volume.visible):
		cancel()
