extends Node
## Elemental and directional inscriptions. Only the free practice court
## and the offline School Lab opt in. A sigil is an inert swept dart. The
## normal contact solver handles every damaging shot, including its Ward.
const Draft := preload("res://scripts/duel/air_draft.gd")
const SCHOOLS := ["fire", "water", "air", "telekinesis", "ice"]
const LIMBS := ["upperArmR", "upperArmL", "forearmR", "forearmL", "thighR", "thighL", "shinR", "shinL"]
const NAME := "SchoolMarks"
const RECENT_LIMIT := 32
var court: Courtyard
var duel: DuelMatch
var stamps: Array[Stamp] = []
var _shots := {}
var planted := 0
var cleared := 0
var detonated := 0
var last := {}
var seat := 0
var home: Node      # a friends' room (friends_magic.gd): one of these for each seat, its caster's own reader and mana


class Stamp:
	var dart := SolidPieces.Piece.new()
	var fx: SpellFx
	var target: Node
	var host: Node3D
	var local := Vector3.ZERO
	var normal := Vector3.ZERO
	var clothed := false
	var stuck := false
	var radius := 0.0
	var remaining := 0.0
	var hold := 0.0
	var pressed := 0.0
	var strength := 0.0
	var power := 0.0
	var control_cost := 0.0
	var added_wet := 0.0
	var prior_wet := 0.0
	var heated := false
	var id := 0
	var size := 0

	func point() -> Vector3:
		return host.global_transform * local

	func outward() -> Vector3:
		return (host.global_basis * normal).normalized()


static func attach(c: Courtyard) -> Node:
	if not is_instance_valid(c) or not c.is_inside_tree() or not is_instance_valid(c.casting) \
			or not is_instance_valid(c.solid) or not c.has_node("DuelSpells"):
		return null
	var m := c.get_parent() as DuelMatch
	if m != null:
		if m.networked or not m.opts.get("school_lab", false) or m.opts.get("ranked", false) \
				or m.opts.players != 2 or m.opts.get("coop", false) or m.opts.get("cup", false):
			return null
	elif c.get_parent().name != "SpellLab" and not c.training:
		return null
	if c.has_node(NAME):
		return c.get_node(NAME)
	var marks := new()
	marks.court = c
	marks.duel = m
	marks.name = NAME
	c.add_child(marks)
	c.casting.set_meta(&"mark_gate", marks.allowed)
	(c.get_node("DuelSpells") as DuelSpells).released.connect(marks._released)
	c.matter.surface.reaction.connect(marks._on_prop_reaction)
	c.hits.landed.connect(marks._on_blow)
	return marks


static func attach_to(friends: Node, slot: int) -> Node:
	var marks := new()
	marks.court = friends.duel.court
	marks.duel = friends.duel
	marks.home = friends
	marks.seat = slot
	marks.name = "Marks%d" % slot
	friends.add_child(marks)
	(marks.court.get_node("DuelSpells") as DuelSpells).released.connect(marks._released)
	marks.court.matter.surface.reaction.connect(marks._on_prop_reaction)
	marks.court.hits.landed.connect(marks._on_blow)
	return marks


func _cs() -> Caster:
	return duel.casters[seat] if home != null else court.casting


func _ready() -> void:
	process_physics_priority = court.solid.process_physics_priority - 1
	set_physics_process(false)


func _compatible() -> bool:
	if not is_instance_valid(court) or not court.is_inside_tree() or court.is_queued_for_deletion():
		return false
	if home != null:
		return is_instance_valid(duel) and duel.court == court
	if duel != null:
		return is_instance_valid(duel) and not duel.networked and duel.opts.get("school_lab", false) \
			and not duel.opts.get("ranked", false) and duel.court == court
	return court.training or (court.get_parent().name == "SpellLab" and not court.get_parent().get("lesson"))


func _live() -> bool:
	return _compatible() and not court.rules.over and (duel == null or (not duel.decided and duel.phase in ["fight", "final_test"]))


func allowed(r: RecognitionResult) -> bool:
	if not _compatible() or r == null or r.echo or r.ending != "mark" or r.glyphs.size() != 1:
		return false
	var g := r.subject()
	return g != null and Grammar.school_of(g) in SCHOOLS and g.polarity == RecognitionResult.Polarity.NORMAL \
		and Grammar.judge_quality(r, court.casting.ctx) == RecognitionResult.Quality.CLEAN


func active_stamp() -> Stamp:
	for stamp in stamps:
		if stamp.stuck and is_instance_valid(stamp.host):
			return stamp
	return null


func armed() -> bool:
	return active_stamp() != null


static func _plain(s: SpellSpec) -> bool:
	return s != null and s.payload.is_empty() and s.quality == RecognitionResult.Quality.CLEAN \
		and s.polarity == RecognitionResult.Polarity.NORMAL and not s.backfire and not s.homing \
		and not Grammar.extras(s).get("echo", false)


# Same amount of matter and nominal speed as the corresponding Bolt.
# A Mark has zero direct momentum, so it cannot pay this channel on landing.
static func _capacity(s: SpellSpec) -> float:
	var mass := Tuning.f("spell.missile_mass_kg") * (Tuning.f("spell.mass_floor") + float(Grammar.element(s.subject).mass))
	mass *= float(Tuning.arr("spell.size_mass")[s.size_class]) * s.power
	return mass * s.speed_mps / Tuning.f("mark.speed")


static func bonus(base: float, stored: float, channels: float) -> float:
	if base <= 0.0 or stored <= 0.0 or not is_finite(base + stored + channels):
		return 0.0
	var ceiling := Tuning.f("casting.channel_power_cap") / maxf(1.0, channels)
	var room := maxf(0.0, minf(ceiling, Tuning.f("mark.detonate_mult")) - 1.0)
	return minf(stored, base * room)


func launch(ev: CastEvent, copies: Array) -> SpellFx:
	var s := ev.spec
	if not _live() or ev.slot != seat or ev.caster != court.wizards[seat] or not ev.caster.f.alive \
			or not _plain(s) or s.form != "mark" or s.subject not in SCHOOLS or ev.aim_dir.is_zero_approx():
		return null
	var data: Dictionary = Grammar.extras(s).get("mark", {})
	if data.is_empty() or not data.has("control") or data.control != (s.subject == "ice") or s.speed_mps <= 0.0:
		return null
	if s.subject == "ice":
		if ev != _cs().last_event or ev.has_meta(&"ice_stamp") or ev.result == null or ev.result.echo \
				or ev.mana_before - ev.mana_after + ev.blood_debt <= 0.0 or not data.has("control_cost") \
				or not is_finite(float(data.control_cost)) or float(data.control_cost) <= 0.0 \
				or ev.result.ending != "mark" or ev.result.glyphs.size() != 1 or Grammar.school_of(ev.result.subject()) != "ice":
			return null
		ev.set_meta(&"ice_stamp", true)
	# Only the last paid release persists, even when every dart then misses.
	_retire_all()
	var count := mini(int(data.darts), int(data.max_per_caster))
	for i in count:
		var a := deg_to_rad(s.spread_deg * (i - (count - 1) * 0.5))
		var aim := ev.aim_dir.rotated(Vector3.UP, a).normalized()
		var stamp := Stamp.new()
		stamp.power = float(data.dart_power)
		stamp.control_cost = float(data.get("control_cost", 0.0))
		stamp.strength = _capacity(s)
		stamp.radius = float(data.radius_m)
		stamp.remaining = s.duration_s
		var p := stamp.dart
		p.caster = ev.caster.f
		p.form = "mark"
		p.school = s.subject
		p.g = 0.0
		p.mass_kg = 0.0
		p.radius = NfData.by_size("nf.mark.dart_m", s.size_class) * 0.5
		p.pos = ev.tip
		p.vel = aim * s.speed_mps
		p.basis = SolidPieces.basis_fwd(aim)
		var target := p.pos + aim * Tuning.f("aim.max_range_m")
		var opts := SpellPresenter.opts_of(s, p.pos, target, {"form":"mark", "draw_only":true})
		var fx := SpellPresenter.director(court).play(opts)
		fx.set_meta(&"mark_position", p.pos)
		fx.impact_f = 1 << 30 # only the sweep may trigger the stamp
		fx.at_release()
		fx.advance(1.0 / MarkFx.FPS, false, p.pos)
		stamp.fx = fx
		copies.append(fx)
		stamps.append(stamp)
		stamp.size = s.size_class
		if home != null:
			stamp.id = home.next_id()
			home.told.emit(["mark", seat, stamp.id, p.school, p.pos, p.vel, stamp.size])
	set_physics_process(not stamps.is_empty())
	return copies[0] if not copies.is_empty() else null


func _flight(s: Stamp, dt: float) -> bool:
	var p := s.dart
	var space := court.get_world_3d().direct_space_state
	var motion := p.vel * dt
	var hit := court.solid.overlap(space, p)
	if hit.is_empty():
		hit = court.solid.sweep(space, p, motion)
	p.age += dt
	if not hit.is_empty():
		return _land(s, hit)
	p.pos += motion
	if is_instance_valid(s.fx):
		s.fx.set_meta(&"mark_position", p.pos)
	return p.age * p.vel.length() < Tuning.f("aim.max_range_m")


func _land(s: Stamp, hit: Dictionary) -> bool:
	var part := hit.collider as VoxelPart
	var b := SolidPieces.breakable_of(hit.collider)
	var at: Vector3 = hit.point
	var dir := s.dart.vel.normalized()
	var n: Vector3 = hit.normal
	if n.is_zero_approx():
		n = -dir
	var host: Node3D
	var target: Node
	if part != null:
		var f := part.fighter as Fighter
		if not is_instance_valid(f) or not f.alive or f == s.dart.caster or f.untouchable \
				or part.severed or part.missing or DuelDodge.passing(f) or (home != null and SpellHits.teammate(seat, f)):
			return false
		if DuelWard.covers(f, dir):
			DuelWard.take(f, Tuning.f("mark.ward_block_cost"), at, s.dart.school)
			return false
		host = part
		target = f
	elif is_instance_valid(b) and not b.broken and (b in court.screens or b in court.columns or b in court.low_walls):
		host = b
		target = b
	else:
		return false # floor, water and scenery stop the dart without arming
	for other in stamps:
		if other != s and other.target == target:
			return false
	s.host = host
	s.target = target
	s.local = host.to_local(at)
	s.normal = host.global_basis.inverse() * n
	if part != null:
		s.clothed = ClothLayer.whole_at(part, {"point":at, "dir":-n})
	if _wet(s) or _hot(s):
		s.host = null
		s.target = null
		return false
	if s.dart.school == "water":
		_wet_surface(s, at)
	s.stuck = true
	planted += 1
	if home != null:
		home.told.emit(row(s))
		home.boosting(true)
	else:
		court.solid.mark_boost = _boost
	var fx := s.fx
	if is_instance_valid(fx) and not fx.done:
		fx.to = at
		fx.normal = n
		fx.set_meta("nf_host", host)
		var mark := fx.nf as MarkFx
		if mark != null:
			mark._land()
		fx.physical_contact.emit(SpellPresenter.surface_of(host))
	return true


## A stamp for the other machines: whose, which, what, on which body or prop, where on it, and for how long.
func row(s: Stamp) -> Array:
	var part := s.host as VoxelPart
	return ["stamp", seat, s.id, s.dart.school, s.size, part.fighter.slot if part != null else -1, part.part_name if part != null else "",
		home.prop_index(s.host) if part == null else -1, s.local, s.normal, maxf(0.0, s.remaining)]


# Water is matter immediately, never a synthetic HitEvent. The mark can
# top up a wet surface, but cannot own the water already on that surface.
func _wet_surface(s: Stamp, at: Vector3) -> void:
	var matter := court.matter
	var part := s.host as VoxelPart
	var prop := s.host as Breakable
	var state := matter.read(part) if part != null else matter.prop_state(prop)
	s.prior_wet = float(state.wet)
	s.heated = float(state.heat) > 0.0 or bool(state.get("burning", false))
	var amount := clampf(s.power, 0.0, 1.0)
	s.added_wet = maxf(0.0, amount - s.prior_wet)
	if part != null:
		matter.wet_part(part, s.added_wet)
		ClothLayer.soak(s.target as Fighter, part, at, amount)
	elif prop.kind in matter.surface.FUEL:
		matter.surface.contact(matter, prop, at, 0.0, s.added_wet)
	else:
		# A stone column can carry water without becoming combustible.
		state.wet = s.prior_wet + s.added_wet


# Steam on a soaked board does not leave positive heat in the prop state.
# Defer removal to give a direct bolt its normal single contact this tick.
func _on_prop_reaction(pid: int, event: Array) -> void:
	if event.is_empty() or event[0] not in ["steam", "light"]:
		return
	for s in stamps:
		if s.stuck and s.dart.school == "water" and is_instance_valid(s.host) and s.host is Breakable and s.host.pid == pid:
			s.heated = true


func _dry_or_hot(s: Stamp) -> bool:
	var part := s.host as VoxelPart
	var state := court.matter.read(part) if part != null else court.matter.prop_state(s.host as Breakable)
	return s.heated or float(state.wet) <= 0.0 or float(state.heat) > 0.0 or bool(state.get("burning", false))


func _spend_water(s: Stamp) -> void:
	# Remove at most the original deposit, never unrelated prior wetness.
	var part := s.host as VoxelPart
	var state := court.matter.read(part) if part != null else court.matter.prop_state(s.host as Breakable)
	var used := minf(s.added_wet, maxf(0.0, float(state.wet) - s.prior_wet))
	if part != null:
		court.matter.add_part(part, "wet", -used)
	else:
		state.wet = float(state.wet) - used
	s.added_wet = 0.0


func _wet(s: Stamp) -> bool:
	if s.dart.school != "fire":
		return false
	if s.host is VoxelPart:
		return float(court.matter.read(s.host).wet) > 0.0
	if s.host is Breakable:
		return float(court.matter.prop_state(s.host).wet) > 0.0
	return false


func _hot(s: Stamp) -> bool:
	if s.dart.school != "ice":
		return false
	if s.host is VoxelPart:
		return float(court.matter.read(s.host).heat) > 0.0 or ClothLayer.on_fire(s.target as Fighter)
	var state := court.matter.prop_state(s.host as Breakable)
	return state.burning or float(state.heat) > 0.0


func _attached(s: Stamp) -> bool:
	if not is_instance_valid(s.host) or not s.host.is_inside_tree() or not is_instance_valid(s.target):
		return false
	if s.host is Breakable:
		return not s.host.broken
	var part := s.host as VoxelPart
	if part == null or part.missing or part.severed or part.fighter != s.target or not part.fighter.alive:
		return false
	return not s.clothed or ClothLayer.whole_at(part, {"point":s.point(), "dir":-s.outward()})


func _defended(s: Stamp, dt: float) -> bool:
	if not s.target is Fighter:
		return false
	var f := s.target as Fighter
	if DuelDodge.passing(f) and not (court.wizards[f.slot] as Wizard).airborne():
		return true
	var ward := DuelWard.of_fighter(f)
	if ward == null or not ward.up or not ward.covers_dir(-s.outward()):
		s.hold = 0.0
		return false
	s.hold += dt
	if s.hold + 0.000001 < Tuning.f("mark.ward_clear_s"):
		return false
	DuelWard.take(f, Tuning.f("mark.ward_clear_cost"), s.point(), s.dart.school)
	return true


# Match the travelling cloud, not the prop that created it. Its normal
# tick retires both the obscurer and its VFX on the next matter step.
func _gust(at: Vector3, power: float) -> void:
	var reach := 1.0 + 1.5 * clampf(power, 0.0, 1.0)
	Draft.clear(court, at, at, reach, true)


func _on_blow(ev: HitEvent, f: Fighter, _part: VoxelPart, _res: Dictionary) -> void:
	# Wait for the paid, merged blow. A queued contact may have been
	# discarded, brought down its target or torn the limb away.
	if ev.has_meta(&"ice_stamp") and (home == null or ev.get_meta(&"ice_stamp").source == court.wizards[seat].f):
		var seal: Dictionary = ev.get_meta(&"ice_stamp")
		ev.remove_meta(&"ice_stamp")
		if not _res.is_empty():
			_rime(f, ev.point, seal)
	if stamps.is_empty() or ev.school not in ["earth", "arcane", "fire"]:
		return
	# Hits elsewhere on the robe also let a teammate clear a mark.
	for i in range(stamps.size() - 1, -1, -1):
		var s := stamps[i]
		if s.target == f and _counters(s, ev.school):
			_remove(s, ev.school)


static func _counters(s: Stamp, school: String) -> bool:
	return (s.dart.school == "air" and school == "earth") \
		or (s.dart.school == "ice" and school == "fire") \
		or (s.dart.school == "telekinesis" and school == "arcane")


# Only a live arm or leg joint can carry the shell. Use the actual
# pivot on the body, including when the Bolt struck the robe or hat.
static func nearest_joint(f: Fighter, at: Vector3) -> VoxelPart:
	var best: VoxelPart
	var reach := INF
	for name_: String in LIMBS:
		var limb := f.by_name.get(name_) as VoxelPart
		if not is_instance_valid(limb) or limb.missing or limb.severed or limb.hanging or limb.fractured \
				or limb.stone or limb.freeze or limb.function() <= 0.0:
			continue
		var d := at.distance_squared_to(limb.to_global(limb.ca))
		if d < reach:
			reach = d
			best = limb
	return best


func _rime(f: Fighter, at: Vector3, seal: Dictionary) -> void:
	if not _live() or not is_instance_valid(seal.source) or not seal.source.alive or seal.source != court.wizards[seat].f \
			or (f != court.wizards[1].f if home == null else f not in home.foes(seat)) or not f.alive or f.state != "stand" or f.untouchable or DuelDodge.passing(f) \
			or Knockback.guarded(f) or Knockback.rune_ward_k(f) < 1.0 or court.knock.gripped(f) or f.slow_timer > 0.0:
		return
	var limb := nearest_joint(f, at)
	var now := VoxelPart.clock()
	if limb == null or limb.frozen_until > now or ClothLayer.on_fire(f):
		return
	# DESIGN: only delivered control costs extra. Never take partial
	# payment, create blood debt, interrupt a drawing or steal immunity.
	var pool := _cs().pool
	var cost := float(seal.price)
	if pool.mana < cost:
		seal.record.ice = "no_mana"
		return
	const LOCK_S := 1.0
	if not RuneTrap.claim_control(f, LOCK_S):
		seal.record.ice = "immune"
		return
	pool.drain(cost)
	limb.frozen_until = now + LOCK_S
	var joint := limb.to_global(limb.ca)
	court.matter.add_part(limb, "cold", float(seal.power))
	ClothLayer.frost(f, limb, joint, float(seal.power))
	seal.record.ice = "rime"
	seal.record.limb = limb.part_name
	seal.record.control_paid = cost
	if is_instance_valid(seal.fx) and not seal.fx.done and seal.fx.nf is MarkFx:
		(seal.fx.nf as MarkFx)._shell(limb)
	if home != null:
		home.told.emit(["rime", seat, seal.id, f.slot, limb.part_name])


# Only the inscribed side can be smothered. A nearby wall behind the
# wizard cannot clear a mark on their front. Interruptions break the hold.
func _stone_cover(s: Stamp, dt: float) -> bool:
	if s.dart.school != "air" or not s.target is Fighter:
		return false
	var pos := s.point()
	var ray := PhysicsRayQueryParameters3D.create(pos, pos + s.outward() * 0.09, VoxelPart.LAYER_WORLD)
	var hit := court.get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty():
		s.pressed = 0.0
		return false
	var b := SolidPieces.breakable_of(hit.collider)
	if (b != null and b.kind != "stone") or (b == null and not hit.collider is StaticBody3D):
		s.pressed = 0.0
		return false
	s.pressed += dt
	return s.pressed + 0.000001 >= 0.5


func _physics_process(dt: float) -> void:
	if not _live():
		_retire_all()
		return
	for i in range(stamps.size() - 1, -1, -1):
		var s := stamps[i]
		if not is_instance_valid(s.dart.caster) or not s.dart.caster.alive:
			_remove(s)
		elif not s.stuck:
			if not _flight(s, dt):
				_remove(s)
		else:
			s.remaining -= dt
			if s.remaining <= 0.0 or not _attached(s) or _defended(s, dt):
				_remove(s)
			elif _stone_cover(s, dt):
				_remove(s, "earth")
			elif _wet(s):
				_remove(s, "water")
			elif _hot(s):
				_remove(s, "fire")
			elif s.dart.school == "water" and _dry_or_hot(s):
				_spend_water(s)
				_remove(s, "fire")


func _remove(s: Stamp, counter := "") -> void:
	if is_instance_valid(s.fx) and not s.fx.done:
		var mark := s.fx.nf as MarkFx
		if mark != null and mark.state == "idle":
			mark.clear(counter)
		else:
			s.fx.finish_now()
	if s.stuck:
		cleared += 1
	if home != null:
		home.told.emit(["unmark", seat, s.id, counter, "", Vector3.ZERO])
	_forget(s)


func _forget(s: Stamp) -> void:
	stamps.erase(s)
	if stamps.is_empty():
		if home != null:
			home.boosting(false)
		else:
			court.solid.mark_boost = Callable()
		_shots.clear()
		set_physics_process(false)


func _retire_all() -> void:
	while not stamps.is_empty():
		_remove(stamps.back())


# Released effects identify actual primary bodies. Shards share their cast
# number, so an ID without the corresponding piece is never sufficient.
func _released(ev: CastEvent, effects: Array) -> void:
	if stamps.is_empty() or not _live() or effects.size() != 1:
		return
	var s := ev.spec
	if not _plain(s) or s.form != "bolt" or s.copies != 1 or not Grammar.school(s.subject).get("mvp", false) \
			or (ev.result != null and ev.result.echo):
		return
	var fx := effects[0] as SpellFx
	if fx == null or (home != null and ev.slot != seat) or not is_instance_valid(ev.caster) or ev.caster != court.wizards[ev.slot]:
		return
	while _shots.size() >= RECENT_LIMIT:
		_shots.erase(_shots.keys()[0])
	_shots[fx.id] = {"fx":fx, "caster":ev.caster.f, "school":s.subject,
		"channels":float(Grammar.extras(s).get("channels", 1.0))}


func _touches(s: Stamp, target: Node, part: VoxelPart, at: Vector3) -> bool:
	return s.stuck and s.remaining > 0.0 and _attached(s) and s.target == target \
		and (part == s.host or at.distance_to(s.point()) <= s.radius)


# Advanced Bolts have no ordinary SpellFx, so their launcher authenticates
# the paid primary piece. Transfer one wet mark to that contact only.
# The caller owns the entire reaction. No charge, J, hit or CC is added here.
func consume_water(p: SolidPieces.Piece, hit: Dictionary) -> float:
	if duel == null or not _live() or p == null or p.form != "bolt" or p.school != "lightning" \
			or not p.get_meta(&"water_mark_trigger", false) or p.ward_hit or p.contacts != 1 \
			or not hit.get("first", false) or not hit.get("body", false) or hit.get("curtain", false) \
			or not is_instance_valid(p.caster) or not p.caster.alive or p.caster != court.wizards[0].f:
		return 0.0
	var f := hit.get("fighter") as Fighter
	var part := hit.get("part") as VoxelPart
	var at: Vector3 = hit.get("at", Vector3.INF)
	if not is_instance_valid(f) or not f.alive or f.untouchable or f == p.caster or DuelDodge.passing(f) \
			or not is_instance_valid(part) or part.severed or part.missing or part.fighter != f or not at.is_finite():
		return 0.0
	for s in stamps:
		if s.dart.school != "water" or not _touches(s, f, part, at) or _dry_or_hot(s):
			continue
		var strength := clampf(s.power, 0.0, 1.0)
		if not is_finite(strength) or strength <= 0.0:
			return 0.0
		_spend_water(s)
		p.remove_meta(&"water_mark_trigger")
		_detonate(s, p, at, hit.get("dir", -s.outward()), 0.0, 0.0, false)
		return strength
	return 0.0


func _boost(p: SolidPieces.Piece, target: Node, part: VoxelPart, at: Vector3, base: float, way: Vector3, ev: HitEvent) -> float:
	if base <= 0.0 or p.form != "bolt" or p.ward_hit or p.contacts != 1 or not _shots.has(p.cast) or not _live():
		return base
	var shot: Dictionary = _shots[p.cast]
	if not is_instance_valid(shot.fx) or shot.fx.piece != p or p.caster != shot.caster or not is_instance_valid(p.caster):
		return base
	if not p.caster.alive or p.school != shot.school:
		return base
	if target is Fighter:
		if not is_instance_valid(part) or part.severed or part.missing or part.fighter != target \
				or not target.alive or target.untouchable or target == p.caster or DuelDodge.passing(target):
			return base
	_shots.erase(p.cast)
	for s in stamps:
		if not _touches(s, target, part, at):
			continue
		if _counters(s, p.school):
			_remove(s, p.school)
			return base
		if _hot(s):
			_remove(s, "fire")
			return base
		if s.dart.school == "water":
			# Fire evaporates a water inscription. The original physical
			# hit still lands, with no amplification and no second burn.
			if p.school == "fire":
				if ev != null:
					ev.heat = 0.0
					ev.set_meta(&"no_auto_ignite", true)
				var key: int = target.pid if target is Breakable else target.get_instance_id()
				court.matter.surface._cloud(court.matter, key, at)
				_spend_water(s)
				_remove(s, "fire")
				return base
			if _dry_or_hot(s):
				return base
			# A Water Bolt has already deposited its own water on fuel.
			# The capped prop state cannot distinguish it from our deposit.
			if not (target is Breakable and target.kind in court.matter.surface.FUEL and p.school == "water"):
				_spend_water(s)
		# A direct water dart at the mark and an unrelated splash differ.
		# Water already transferred on a prop, so resolve this before _wet.
		var extra := bonus(base, s.strength, shot.channels)
		var steam := s.dart.school == "fire" and p.school == "water"
		var power := minf(s.power, extra / base) * Tuning.f("combo.payload_share")
		if steam:
			var cloud_id: int = target.pid if target is Breakable else target.get_instance_id()
			court.matter.surface._cloud(court.matter, cloud_id, at)
		elif s.dart.school == "fire" and power > 0.0:
			if ev != null:
				ev.heat = maxf(ev.heat, power)
			elif target is Breakable and p.school != "fire":
				court.matter.contact_prop(target, at, "fire", null, power)
		elif s.dart.school == "water" and power > 0.0:
			if ev != null:
				ev.wet = maxf(ev.wet, power)
			elif target is Breakable and p.school != "water":
				court.matter.surface.contact(court.matter, target, at, 0.0, power)
		if extra > 0.0 and s.dart.school in ["air", "telekinesis"]:
			# Redirect the one paid blow. Material, damage, the Ward and
			# the original hit position stay with the triggering Bolt.
			if ev != null:
				ev.set_meta(&"mark_motion", s.dart.school)
				ev.set_meta(&"mark_source", s.point())
			if s.dart.school == "air":
				_gust(s.point(), s.power)
		if s.dart.school == "ice":
			if is_instance_valid(s.fx):
				s.fx.set_meta(&"defer_ice_shell", true)
			if ev != null and extra > 0.0:
				# A stone hit breaks the rime into cold chips in this
				# same capped blow. No extra shard, hit or sever.
				p.can_sever = false
				if p.school == "earth":
					ev.set_meta(&"tint", Color("98e2ff"))
		_detonate(s, p, at, way, base, extra, steam)
		if s.dart.school == "ice":
			last["control_paid"] = 0.0
			last["ice"] = "shatter" if p.school == "earth" else "spent"
			if ev != null and extra > 0.0 and p.school != "earth":
				ev.set_meta(&"ice_stamp", {"price":s.control_cost, "source":s.dart.caster, "power":power,
					"fx":s.fx, "record":last, "id":s.id})
		return base + extra
	return base


func _detonate(s: Stamp, p: SolidPieces.Piece, at: Vector3, way: Vector3, base: float, extra: float, steam: bool) -> void:
	if is_instance_valid(s.fx) and not s.fx.done:
		var mark := s.fx.nf as MarkFx
		if mark != null:
			mark.host = null
			mark.at = at
			if steam:
				mark.clear("water")
			else:
				mark.detonate(p.school, way, base + extra)
	if home != null:
		home.told.emit(["unmark", seat, s.id, "water" if steam else "", "" if steam else p.school, way.normalized()])
	detonated += 1
	last = {"at":at, "base":base, "extra":extra, "steam":steam, "cast":p.cast}
	_forget(s)
