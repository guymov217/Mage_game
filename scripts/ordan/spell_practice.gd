extends Node
## Unrestricted single-player court. Training equipment is local to the room.
const TARGETS := ["body", "wand", "item"]
const Slate := preload("res://scripts/ordan/book/lab_slate.gd")
const EndingHelp := preload("res://scripts/ordan/book/ending_help.gd")
var court: Courtyard
var index := 0
var ward: DuelWard
var _status := ""
var _last_swap := false
var _language := ""
var label: Label
var club: Weapon
var restore_left := false
var _marks: Node


static func attach(c: Courtyard) -> Node:
	var kit: Variant = load("res://scripts/ordan/spell_practice.gd").new()
	kit.court = c
	c.add_child(kit)
	return kit


func _ready() -> void:
	# This practice lane allows extra time to find a target after drawing.
	# It uses the same recognizer, charged reticle and firing click as a duel.
	court.casting.symbols = GlyphShapes.all_symbols()
	court.casting.draw_then_aim = true
	court.casting.charge_max_s = Tuning.f("casting.practice_aim_s")
	var w: Wizard = court.wizards[0]
	ward = DuelWard.attach(w, court.caster, court.casting.pool)
	DuelDodge.attach(w, court.caster)
	DuelMatch.Book.attach(w, court.caster)
	DuelMatch.Glance.attach(court, court.caster, court.casting)
	var screen: Breakable = court.screens[0]
	var delta := screen.global_position - w.f.torso.global_position
	var distance := Vector2(delta.x, delta.z).length()
	var side := Tuning.f("camera.side_m") * (-1.0 if w.wand_side() == "L" else 1.0)
	court.magister.yaw = atan2(delta.x, delta.z) + asin(clampf(side / distance, -1.0, 1.0))
	var eye_height := Tuning.f("camera.pivot_h_m") + Tuning.f("camera.height_m")
	court.magister.pitch = atan2(0.90 - eye_height, distance)
	court.magister.place(0.0)
	if not court.headless:
		label = Label.new()
		court.hud.add_child(label)
		label.set_anchors_preset(Control.PRESET_CENTER_TOP)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.offset_left = -350.0
		label.offset_right = 350.0
		label.offset_top = 32.0
		label.offset_bottom = 125.0
		label.add_theme_font_override("font", OrdanFonts.name_font())
		label.add_theme_font_size_override("font_size", 19)
		label.add_theme_constant_override("outline_size", 5)
		label.add_theme_color_override("font_color", preload("res://scripts/creatures/trial_view.gd").GOLD)
	_set_target(0)
	# The direct practice launcher installs DuelSpells after this kit.
	_enable_forms.call_deferred()
	preload("res://scripts/ordan/practice_warmup.gd").prepare(court)


func _enable_forms() -> void:
	if is_inside_tree() and is_instance_valid(court) and not court.is_queued_for_deletion():
		_marks = preload("res://scripts/duel/school_marks.gd").attach(court)
		preload("res://scripts/duel/school_tether.gd").attach(court)
		preload("res://scripts/duel/school_orbit.gd").attach(court)
		if not court.headless:
			var slate := Slate.new()
			slate.practice = court
			court.hud.add_child(slate)
		_status = ""


static func club_design() -> Dictionary:
	var desc := Wizard.wand_design()
	desc.name = "Practice club"
	var head := int(desc.voxels.size()) - 1
	desc.voxels[head][3] = "iron"
	for i in [-1, 1]:
		desc.voxels.append([i, head, 0, "wood", "blunt"])
		desc.voxels.append([0, head, i, "wood", "blunt"])
	return desc


static func hold_club(w: Wizard, side: String) -> void:
	# A low, tucked mark means "relax" for an empty hand but "stoop" with a
	# weapon. Let the training hand point ahead as long as it carries the club.
	if w._stance.is_empty() or w._stance_side != w.wand_side() + w.f.two_side:
		w._stance_side = w.wand_side() + w.f.two_side
		w._stance = Wizard.stance_input(w.wand_side(), w.f.two_side)
	var hand: Dictionary = w._stance["main" if side == w.f.two_side else "off"]
	hand.y = Tuning.f("wizard.stance_main_y")
	hand.tuck = 0.0


func _physics_process(_dt: float) -> void:
	if TARGETS[index] != "item":
		return
	var w: Wizard = court.wizards[0]
	if not is_instance_valid(club) or w.f.weapons.L != club or w.f.weapons.R != w._wand:
		_set_target(0)


func _take_club(w: Wizard) -> bool:
	# CasterInput and Wizard use R as the casting hand when both are full.
	# Equipping the kit uses Fighter's normal gear swap. The player's own
	# wand and preferred hand are restored when the kit is put away.
	if not is_instance_valid(w._wand) or w.held_wand() != w._wand:
		return false
	if w.f.weapons.L == w._wand:
		if not w.f.swap_hands() or w.f.weapons.R != w._wand:
			return false
		restore_left = true
	if w.f.weapons.L != null:
		return false
	club = Weapon.new()
	court.add_child(club)
	club.setup(club_design())
	if not w.f.pick_up("L", club):
		_put_away(w)
		return false
	hold_club(w, "L")
	return true


func _put_away(w: Wizard) -> void:
	if is_instance_valid(club):
		if w.f.weapons.L == club:
			w.f.release("L")
		if club.holder == null:
			if is_instance_valid(Combat.current):
				Combat.current.loose_weapons.erase(club)
			club.queue_free()
	club = null
	if restore_left and w.f.weapons.R == w._wand and w.f.weapons.L == null:
		w.f.swap_hands()
	restore_left = false
	w._stance = Wizard.stance_input(w.wand_side(), w.f.two_side)


func _set_target(n: int) -> void:
	var w: Wizard = court.wizards[0]
	if n != index:
		if TARGETS[index] == "item":
			_put_away(w)
		elif TARGETS[n] == "item" and not _take_club(w):
			n = 0
	index = n
	w.set_meta("practice_imbue", TARGETS[index])
	_status = ""


func _exit_tree() -> void:
	if not is_instance_valid(DuelMatch.current):
		DuelWard.remove_hooks()


## "Draw" is also the verdict for tied matches. Give the pen its own verb.
static func pen_controls(swapped: bool) -> String:
	var primary := "RMB" if swapped else "LMB"
	var guard := "LMB" if swapped else "RMB"
	return "%s   %s     ·     %s   %s     ·     F   %s     ·     R   %s" % [primary, Loc.t("Draw glyph"), guard, Loc.t("Ward"), Loc.t("Book in hand"), Loc.t("Reset")]


static func glyph_hint() -> String:
	return "M %s    ~ %s     ·     ↖ %s" % [Loc.t("Fire"), Loc.t("Water"), EndingHelp.comparison()]


func _process(_dt: float) -> void:
	if label == null:
		return
	var f: Fighter = court.wizards[0].f
	var ci := court.caster
	var phase := ci.state() if f.alive else "over"
	var mark_slot := -1
	if f.alive and f.state in ["down", "rising"]:
		phase = f.state
	elif is_instance_valid(_marks) and _marks.armed() and phase not in ["charged","over"]:
		var school: String = _marks.active_stamp().dart.school
		mark_slot = Slate.mark_slot(school)
		phase = school + "_marked"
	if phase == _status and _last_swap == ci.swap_buttons and _language == Loc.code():
		return
	_status = phase
	_last_swap = ci.swap_buttons
	_language = Loc.code()
	var controls := pen_controls(ci.swap_buttons)
	var line := glyph_hint()
	if mark_slot >= 0:
		line = Slate.mark_hint(mark_slot, true)
	match phase:
		"down":
			line = Loc.t("Recovering…")
		"rising":
			line = Loc.t("Getting up…")
		"over":
			line = Loc.t("Press R to rebuild")
		"ward":
			line = Loc.t("Ward")
		"charged":
			line = EndingHelp.aim(court.casting.charge.form, Loc.t("right") if ci.swap_buttons else Loc.t("left"))
	var target := Loc.t(["Body", "Wand", "Weapon"][index])
	label.text = controls + "\n" + line + "\n↑   %s      ↩   %s    ·    V   %s" % [Loc.t("Raise"), Loc.t("Imbue"), target]


func _unhandled_key_input(ev: InputEvent) -> void:
	if not ev is InputEventKey or not ev.pressed or ev.echo or court.caster.drawing:
		return
	if ev.keycode == KEY_V or ev.physical_keycode == KEY_V:
		if court.caster.swap_t >= 0.0 or court.caster.state() not in ["idle", "grace"]:
			return
		_set_target((index + 1) % TARGETS.size())
		get_viewport().set_input_as_handled()
