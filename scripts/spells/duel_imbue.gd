extends Node
## Imbue never launches its own missile or repeatedly pulses the player.
## Combat resolves the actual swing first. Only that contact can discharge a
## coating. The trials' actor sweeps are handled separately in CreatureSpells.
var wizard: Wizard
var fx: Variant
var spec: SpellSpec
var left := 0.0
var contacts := 0
var _seen := {}


static func attach(w: Wizard, effect: SpellFx, spell: SpellSpec) -> void:
	if spell.form != "imbue" or spell.backfire or spell.quality == RecognitionResult.Quality.CRUMBLE:
		return
	var layer: Variant = load("res://scripts/spells/duel_imbue.gd").new()
	layer.wizard = w
	layer.fx = effect
	layer.spec = spell
	layer.left = effect.get("hold_s")
	w.add_child(layer)
	effect.set_meta("coating", layer)
	if is_instance_valid(Combat.current):
		Combat.current.hit.connect(layer._on_hit)


func active() -> bool:
	return left > 0.0 and is_instance_valid(fx) and fx.attached() and wizard.get_meta(&"ordan_imbue", null) == fx


func _physics_process(dt: float) -> void:
	left -= dt
	if not active():
		if is_instance_valid(fx) and not fx.done:
			fx.finish_now()
		queue_free()
		return
	if spec.subject != "blades" or fx.carrier != "body" or not is_instance_valid(Combat.current):
		return
	# A forearm laid on a razor sleeve also meets the edge without a full punch.
	var combat := Combat.current
	for other: Fighter in SolidPieces.fighters():
		if other == wizard.f or not other.alive:
			continue
		for side: String in ["L", "R"]:
			var arm: VoxelPart = other.by_name.get("forearm" + side)
			if not is_instance_valid(arm) or arm.severed or arm.missing:
				continue
			var touched := combat.touch_by(arm, wizard.f, dt * 2.0)
			if is_instance_valid(touched):
				var toward := touched.global_position.direction_to(arm.global_position)
				_discharge(other, arm, arm.global_position, toward, Tuning.f("spell.blast_min_J"))
				break


func _on_hit(info: Dictionary) -> void:
	if not active() or info.get("attacker") != wizard.f or bool(info.get("thrown", false)):
		return
	var weapon: Variant = info.get("weapon")
	if weapon != null:
		if not is_instance_valid(fx.item) or weapon != fx.item:
			return
	elif fx.carrier != "body" or not is_instance_valid(info.get("att_part")):
		return
	var foe := info.get("char") as Fighter
	var part := info.get("part") as VoxelPart
	if not is_instance_valid(foe) or foe == wizard.f or not is_instance_valid(part) or part.fighter != foe:
		return
	_discharge(foe, part, info.p, info.dir, float(info.J))


func _discharge(other: Fighter, part: VoxelPart, point: Vector3, way: Vector3, impulse: float) -> void:
	if is_instance_valid(wizard) and is_instance_valid(wizard.f) and wizard.f.has_meta(&"ord_brace_gap") and spec.subject in ["earth","life"]:
		return
	if impulse <= 0.0 or part.severed or part.missing or not other.alive or way.is_zero_approx():
		return
	var key := other.get_instance_id()
	if float(_seen.get(key, -1.0)) > Combat.current.time:
		return
	_seen[key] = Combat.current.time + float(Tuning.value("combo.duel").contact_grace_s)
	contacts += 1
	var dir := way.normalized()
	var ev := HitEvent.new()
	ev.caster_id = wizard.slot
	ev.school = spec.subject
	ev.spell_name = "imbue"
	ev.point = point
	ev.part = String(part.part_name)
	ev.normal = -dir
	ev.kind = spec.damage_kind
	ev.heat = spec.heat
	ev.wet = spec.wet
	ev.charge_e = spec.charge_e
	ev.can_sever = false
	# Combat already dealt the original wound. Element transfer does not
	# charge mana, produce a second blunt injury or hit a different part.
	SpellHits.element_side(ev, other, part, point)
	var J := impulse * minf(1.0, spec.power)
	match spec.subject:
		"air", "earth", "telekinesis":
			Knockback.push_only(other, J, -dir if spec.push < 0.0 else dir, point, spec.subject)
		"blades":
			if is_instance_valid(HitQueue.current):
				ev.kind = "cut"
				ev.mass_kg = 1.0
				ev.velocity = dir * J
				HitQueue.current.push(ev, other, part, J, point, fx.id, dir)
		"ice":
			_shard(point, dir, J)
	fx.graze(point, -dir)


func _shard(at: Vector3, dir: Vector3, J: float) -> void:
	var pieces := SolidPieces.current
	if not is_instance_valid(pieces):
		return
	var c: Dictionary = Tuning.value("combo.duel")
	var speed := float(c.shard_speed_mps)
	var sz := float(c.shard_size_m)
	var side := dir.cross(Vector3.UP).normalized()
	if side.is_zero_approx():
		side = Vector3.RIGHT
	var p := VfxPalette.get_default()
	var cells := [VoxelShape.cube(Vector3.ZERO, sz, p.color("ice", "body"), 0.0),
		VoxelShape.cube(Vector3.FORWARD * sz, sz * 0.5, p.color("ice", "edge"), 0.3)]
	SpellPhysics.cap_bodies(pieces)
	pieces.spawn({"school": "ice", "form": "imbue", "mat": "ice_shard", "cast": fx.id,
		"pos": at - dir * float(c.collider_bias_m), "vel": side * speed, "caster": wizard.f,
		"can_sever": false, "leading": "point", "mass_kg": J * float(c.aftershock_k) / speed,
		"size_m": sz, "thick_m": sz * 0.5, "basis": SolidPieces.basis_fwd(side), "cubes": cells})
