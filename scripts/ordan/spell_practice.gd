extends Node
## Unrestricted single-player court. Training equipment is local to the room.
const TARGETS := ["body", "wand", "item"]
var court: Courtyard
var index := 0
var label: Label
var club: Weapon
var restore_left := false


static func attach(c: Courtyard) -> Node:
	var kit: Variant = load("res://scripts/ordan/spell_practice.gd").new()
	kit.court = c
	c.add_child(kit)
	return kit


func _ready() -> void:
	var w: Wizard = court.wizards[0]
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
	if label != null:
		label.text = "SPELL PRACTICE    ·    R   Reset courtyard    ·    V   Imbue %s\nDraw M for fire or ~ for water, then flick to centre and release.\n↑   Raise      ↩   Imbue" % TARGETS[index].capitalize()


func _unhandled_key_input(ev: InputEvent) -> void:
	if not ev is InputEventKey or not ev.pressed or ev.echo or court.caster.drawing:
		return
	if ev.keycode == KEY_V or ev.physical_keycode == KEY_V:
		if court.caster.swap_t >= 0.0 or court.caster.state() not in ["idle", "grace"]:
			return
		_set_target((index + 1) % TARGETS.size())
		get_viewport().set_input_as_handled()
