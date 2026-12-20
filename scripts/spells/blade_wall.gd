extends Node
## A blade curtain is permeable. Resolve one cut on entry into the animated plane, even at high speed.
var fx: SpellFx
var ev: CastEvent
var previous := {}
var inside := {}
var ledger := {}


func _physics_process(_dt: float) -> void:
	if not is_instance_valid(fx) or fx.done:
		queue_free()
		return
	if fx.wall == null or fx.wall.break_f >= 0 or not is_instance_valid(HitQueue.current):
		return
	var caster: Fighter = ev.caster.f if is_instance_valid(ev.caster) else null
	for f: Fighter in SolidPieces.fighters():
		if not is_instance_valid(f) or not f.alive or not is_instance_valid(f.torso):
			continue
		var id := f.get_instance_id()
		var at := f.torso.global_position
		var last: Vector3 = previous.get(id, at)
		previous[id] = at
		var cut := fx.wall.blade_contact(at, "body", VfxData.f("vfx.play.body_radius_m"))
		var entered := not inside.has(id)
		if cut.is_empty():
			inside.erase(id)
			cut = fx.wall.blade_crossing(last, at, "body")
		else:
			inside[id] = true
		if not entered or cut.is_empty() or f == caster:
			continue
		if Knockback.dodge_check.is_valid() and bool(Knockback.dodge_check.call(f)):
			continue
		var dir: Vector3 = cut.n
		var origin := at - dir
		if DuelWard.area_take(f, origin, 1.0, ev.spec.charge, "blades"):
			continue
		var h := HitEvent.new()
		h.caster_id = ev.slot
		h.school = "blades"
		h.spell_name = "wall"
		h.kind = "cut"
		h.can_sever = false
		h.point = at
		h.part = String(f.torso.part_name)
		var J := fx.J
		if is_instance_valid(caster) and f.team == caster.team:
			J *= Tuning.f("rune.ally_k")
		var mc: Variant = fx.get_meta("mixed_cast") if fx.has_meta("mixed_cast") else null
		if is_instance_valid(mc):
			dir = mc.prepare(h, f, f.torso, at, dir, J)
		var speed := float(Tuning.arr("spell.bolt_speed_mps")[1])
		h.velocity = dir * speed
		h.normal = -dir
		h.mass_kg = J / speed
		SpellHits.set_cast(h, ledger)
		HitQueue.current.push(h, f, f.torso, J, at, fx.id, dir)
