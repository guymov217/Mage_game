extends Node
## A blade curtain is permeable. Resolve one cut on entry into the animated plane, even at high speed.
var fx: SpellFx
var ev: CastEvent
var caster: Fighter
const Surface := preload("res://scripts/spells/spell_surface.gd")
var _volume := BoxShape3D.new()
var previous := {}
var inside := {}
var ledger := {}


## Only live duel walls register. The display-only viewers keep their own watch list.
var _solid: SolidPieces


func _enter_tree() -> void:
	if is_instance_valid(fx) and not fx.draw_only and is_instance_valid(SolidPieces.current):
		_solid = SolidPieces.current
		_solid.blade_walls.append(self)


func _exit_tree() -> void:
	if is_instance_valid(_solid):
		_solid.blade_walls.erase(self)


## Clip the swept leading point to the first real obstacle. The start side must
## oppose the motion. A sample landing exactly on the plane counts on arrival
## only, so water leaving it in the following frame is not attenuated twice.
func crossing(start: Vector3, motion: Vector3, kind: String, reach := 0.0) -> Dictionary:
	if not is_instance_valid(fx) or fx.done or fx.wall == null or fx.wall.break_f >= 0:
		return {}
	var wall := fx.wall
	var n := wall.basis.z
	var along := motion.dot(n)
	if is_zero_approx(along):
		return {}
	var tip := start + n * signf(along) * reach
	var d := (tip - wall.origin).dot(n)
	if d * along >= 0.0 or absf(d) > absf(along):
		return {}
	var cut := wall.blade_crossing(tip, tip + motion, kind)
	if not cut.is_empty():
		cut["curtain"] = self
		cut["fraction"] = -d / along
	return cut


func cross_piece(p: SolidPieces.Piece, motion: Vector3) -> Dictionary:
	if not is_instance_valid(fx) or fx.wall == null:
		return {}
	var kind := p.school
	match p.mat:
		"water": kind = "water"
		"ice_shard", "ice_chip": kind = "ice"
		"wood_stake", "wood", "paper": kind = "wood"
		"corpse", "summon": kind = p.mat
		"stone_chunk", "stone_pebble", "stone_flake": return {}
	if kind not in ["water", "ice", "wood", "summon", "corpse"]:
		return {}
	return crossing(p.pos, motion, kind, SolidPieces.reach(p, fx.wall.basis.z))


## Water keeps the same flight time. Half its mass becomes spray at this contact,
## so the existing impact law delivers half the impulse to whatever it hits next.
func intercept(p: SolidPieces.Piece, cut: Dictionary) -> bool:
	var momentum := p.vel.length() * p.mass_kg
	var dir := p.vel.normalized()
	var at: Vector3 = cut.at
	fx.wall.hit(at, momentum, p.school, dir)
	if not cut.stop:
		var k := float(cut.impulse_k)
		p.mass_kg *= k
		fx._spawn("water.impact", "spray", at, dir, fx.mult * (1.0 - k), "")
		return false
	_solid.cut_at_curtain(p, at, cut.n)
	return true


func _physics_process(_dt: float) -> void:
	if not is_instance_valid(fx) or fx.done:
		queue_free()
		return
	if fx.wall == null or fx.wall.break_f >= 0 or not is_instance_valid(HitQueue.current):
		return
	var wall := fx.wall
	var space := fx.get_world_3d().direct_space_state
	var contact := Surface.wall(space, wall, _volume)
	var next := {}
	for f: Fighter in SolidPieces.fighters():
		if not is_instance_valid(f) or not f.alive or not is_instance_valid(f.torso) or f == caster:
			continue
		var id := f.get_instance_id()
		var hit: Dictionary = contact.get(id, {})
		var dir := wall.basis.z
		if not hit.is_empty() and ((hit.part as VoxelPart).global_position - wall.origin).dot(dir) < 0.0:
			dir = -dir
		# A fast crossing can start and end clear of the entire wall.
		# Track the struck limb, not the centre of the whole wizard.
		for limb: VoxelPart in f.parts:
			if not is_instance_valid(limb) or limb.missing or limb.severed:
				continue
			var key := limb.get_instance_id()
			var now := limb.global_position
			next[key] = now
			if not hit.is_empty() or inside.has(id) or not previous.has(key):
				continue
			var last: Vector3 = previous[key]
			if (last - wall.origin).dot(dir) * (now - wall.origin).dot(dir) > 0.0:
				continue
			var cut := wall.blade_crossing(last, now, "body")
			if cut.is_empty():
				continue
			# Resolve where the sweep met this body's skin in its current pose.
			hit = Surface.first(space, last, now, f)
			if not hit.is_empty():
				dir = cut.n
		if inside.has(id) or hit.is_empty():
			continue
		var part: VoxelPart = hit.part
		var at: Vector3 = hit.at
		if Knockback.dodge_check.is_valid() and bool(Knockback.dodge_check.call(f)):
			continue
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
		h.part = String(part.part_name)
		var J := fx.J
		if not f.has_meta(&"duel_side") and is_instance_valid(caster) and f.team == caster.team:
			J *= Tuning.f("rune.ally_k")
		var mc: Variant = fx.get_meta("mixed_cast") if fx.has_meta("mixed_cast") else null
		if is_instance_valid(mc):
			dir = mc.prepare(h, f, part, at, dir, J)
		var speed := float(Tuning.arr("spell.bolt_speed_mps")[1])
		h.velocity = dir * speed
		h.normal = -dir
		h.mass_kg = J / speed
		SpellHits.set_cast(h, ledger)
		HitQueue.current.push(h, f, part, J, at, fx.id, dir)
	previous = next
	inside = contact
