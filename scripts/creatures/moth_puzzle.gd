extends Node3D
## Two lessons in the night reading hall. Follow a single living guide
## between three lamps, then carry a genuine mantle to the silk loom.
const Instruments := preload("res://scripts/creatures/moth_instruments.gd")
const EYE := Vector3(0.96, 2.71, 0.0)
const LAMP_L := Vector3(-0.12, 1.34, -2.15)
const LAMP_M := Vector3(-0.62, 1.17, 0.0)
const LAMP_R := Vector3(-0.12, 1.34, 2.15)
const FIRE_L := Vector3(-2.18, 1.12, -1.72)
const FIRE_R := Vector3(-2.18, 1.12, 1.72)
const CATCH_S := 0.20
const BOWL_RADIUS := 0.68
const PAYOFF := 2.68

var d: CreatureDirector
var library := false
var eyes := false
var phase := 0
var opened := -1.0
var completed := -1.0
var targets: Array[Vector3] = []
var progress: Array[int] = []
var stamps: Array[float] = []
var charge: Array[float] = [0.0, 0.0]
var selected := 0
var departed := 0
var changed := -1.0
var _art: Instruments
var _hint_due := 0.0
var _touch: Array[float] = [-1.0, -1.0]
var _mantle := Vector3.INF
var _last_mantle := -1.0


func start(owner_trial: CreatureDirector) -> void:
	d = owner_trial
	eyes = d.activity == "eyes"
	targets.assign([EYE, LAMP_L, LAMP_M, LAMP_R] if eyes else [FIRE_L, FIRE_R])
	for i in targets.size():
		stamps.append(-1.0)
		progress.append(0)
		if eyes:
			_lantern(i)
		if not eyes or i != 0:
			_base(targets[i], 0.49, 0.84 if not eyes else targets[i].y - 0.44)
	if not eyes:
		for side in [-1,1]:
			_base(Instruments.LOOM + Vector3.BACK * side * 1.84, 0.28, 3.45)
	if not d.yard.headless:
		_art = Instruments.new()
		add_child(_art)
		_art.build(eyes, targets)


func _lantern(slot: int) -> void:
	var area := Area3D.new()
	area.set_meta("lesson_target", slot)
	area.collision_layer = SpellLayers.LAYER_SPELL
	area.collision_mask = 0
	var collider := CollisionShape3D.new()
	var volume := BoxShape3D.new()
	volume.size = Vector3(0.52, 1.32, 2.56) if slot == 0 else Vector3(1.04, 1.16, 1.09)
	collider.shape = volume
	area.add_child(collider)
	area.position = targets[slot]
	add_child(area)


func _base(point: Vector3, radius: float, height: float) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = VoxelPart.LAYER_WORLD
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var cylinder := CylinderShape3D.new()
	cylinder.radius = radius
	cylinder.height = height
	shape.shape = cylinder
	body.add_child(shape)
	body.position = Vector3(point.x, 0.5 * height, point.z)
	add_child(body)


func focus() -> Vector3:
	return targets[selected]


func lesson() -> Dictionary:
	if completed >= 0.0:
		return {}
	if eyes:
		if phase == 0:
			return {"school":"psychic", "bolt":true, "goal":Loc.t("Open the eye with a Psychic Bolt.")}
		return {"school":"shadow", "bolt":true, "goal":Loc.t("Hit the lantern under the moth with a Shadow Bolt.")}
	return {"school":"fire", "bolt":false, "imbue":true, "goal":Loc.t("Light both braziers with Fire Imbue.")
			if phase == 0 else Loc.t("Carry the flame to the other brazier.")}


func wall(_field: Dictionary) -> void:
	pass


func _valid(spec: SpellSpec) -> bool:
	return spec != null and not spec.backfire and spec.quality != RecognitionResult.Quality.CRUMBLE


func _hint() -> void:
	if d.clock >= _hint_due:
		d.flash(focus(), Color("ffdb77"), 0.19)
		_hint_due = d.clock + 0.55


func _advance(slot: int) -> void:
	changed = d.clock
	departed = slot
	progress[slot] = 1
	stamps[slot] = changed
	d.flash(targets[slot], Color("cffb73") if eyes else Color("ffb74c"), 0.30)
	if phase == 0:
		opened = changed
	phase += 1
	if phase == (3 if eyes else 2):
		completed = changed
	elif eyes:
		# Which lantern calls the moth depends on when the pupil wakes
		# the brass eye. Once revealed it waits indefinitely for a stroke.
		var step := floori(opened * 1.43)
		selected = 1 + step % 3 if phase == 1 else 1 + (slot + step % 2) % 3
	else:
		selected = 1 - slot


func hit(slot: int, spec: SpellSpec) -> void:
	if not eyes or completed >= 0.0 or not _valid(spec):
		return
	var school := "psychic" if phase == 0 else "shadow"
	if slot != selected or spec.subject != school or spec.form != "bolt":
		_hint()
		return
	_advance(slot)


func imbue(field: Dictionary, dt: float) -> void:
	if eyes or completed >= 0.0 or field.enemy or field.life <= 0.0:
		return
	var spec: SpellSpec = field.spec
	if not _valid(spec) or spec.form != "imbue" or spec.subject != "fire":
		return
	var fx = field.fx
	if not is_instance_valid(fx) or fx.done or fx.f < fx.fire_f or fx.wizard != d.wizard or not fx.attached():
		return
	# The actual rim follows the moving wearer. A second cast replaces it,
	# so neither the original aim nor a stale field can ignite a basket.
	var point: Vector3 = fx.contact_origin()
	var reach := BOWL_RADIUS + minf(spec.radius_m, 0.76)
	_last_mantle = d.clock
	_mantle = point
	for i in targets.size():
		if progress[i] != 0 or _touch[i] == d.clock or point.distance_to(targets[i]) > reach:
			continue
		if not d.projectiles._ray(point, targets[i]).is_empty():
			continue
		_touch[i] = d.clock
		charge[i] = minf(1.0, charge[i] + dt / CATCH_S)
		if charge[i] >= 1.0:
			fx.graze(targets[i], targets[i].direction_to(point))
			_advance(i)
		return


func tick(dt: float) -> bool:
	if not eyes:
		if d.clock - _last_mantle > 0.05:
			_mantle = Vector3.INF
		for i in 2:
			if progress[i] == 0 and d.clock - _touch[i] > 0.07:
				charge[i] = move_toward(charge[i], 0.0, dt * 1.6)
	if _art:
		_art.pose(d.clock, selected, departed, stamps, charge, _mantle, changed, completed)
	return completed >= 0.0 and d.clock >= completed + PAYOFF
