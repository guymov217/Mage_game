extends Node
## School Mark's first playable inscription. Only the free practice court
## and the offline School Lab opt in. A sigil is an inert swept dart. The
## normal contact solver handles every damaging shot, including its Ward.
const SCHOOLS := ["fire"]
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
	var strength := 0.0
	var power := 0.0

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
	return marks


func _ready() -> void:
	process_physics_priority = court.solid.process_physics_priority - 1
	set_physics_process(false)


func _compatible() -> bool:
	if not is_instance_valid(court) or not court.is_inside_tree() or court.is_queued_for_deletion():
		return false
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


func armed() -> bool:
	for stamp in stamps:
		if is_instance_valid(stamp.host):
			return true
	return false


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
	if not _live() or ev.slot != 0 or ev.caster != court.wizards[0] or not ev.caster.f.alive \
			or not _plain(s) or s.form != "mark" or s.subject not in SCHOOLS or ev.aim_dir.is_zero_approx():
		return null
	var data: Dictionary = Grammar.extras(s).get("mark", {})
	if data.is_empty() or data.get("control", true) or s.speed_mps <= 0.0:
		return null
	# Only the last paid release persists, even when every dart then misses.
	_retire_all()
	var count := mini(int(data.darts), int(data.max_per_caster))
	for i in count:
		var a := deg_to_rad(s.spread_deg * (i - (count - 1) * 0.5))
		var aim := ev.aim_dir.rotated(Vector3.UP, a).normalized()
		var stamp := Stamp.new()
		stamp.power = float(data.dart_power)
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
				or part.severed or part.missing or DuelDodge.passing(f):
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
	if _wet(s):
		s.host = null
		s.target = null
		return false
	s.stuck = true
	planted += 1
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


func _wet(s: Stamp) -> bool:
	if s.dart.school != "fire":
		return false
	if s.host is VoxelPart:
		return float(court.matter.read(s.host).wet) > 0.0
	if s.host is Breakable:
		return float(court.matter.prop_state(s.host).wet) > 0.0
	return false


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
			elif _wet(s):
				_remove(s, "water")


func _remove(s: Stamp, counter := "") -> void:
	if is_instance_valid(s.fx) and not s.fx.done:
		var mark := s.fx.nf as MarkFx
		if mark != null and mark.state == "idle":
			mark.clear(counter)
		else:
			s.fx.finish_now()
	if s.stuck:
		cleared += 1
	_forget(s)


func _forget(s: Stamp) -> void:
	stamps.erase(s)
	if stamps.is_empty():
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
	if fx == null or not is_instance_valid(ev.caster) or ev.caster != court.wizards[ev.slot]:
		return
	while _shots.size() >= RECENT_LIMIT:
		_shots.erase(_shots.keys()[0])
	_shots[fx.id] = {"fx":fx, "caster":ev.caster.f, "school":s.subject,
		"channels":float(Grammar.extras(s).get("channels", 1.0))}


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
		if not s.stuck or not _attached(s) or s.target != target or s.remaining <= 0.0:
			continue
		if part != s.host and at.distance_to(s.point()) > s.radius:
			continue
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
		if is_instance_valid(s.fx) and not s.fx.done:
			var mark := s.fx.nf as MarkFx
			if mark != null:
				mark.host = null
				mark.at = at
				if steam:
					mark.clear("water")
				else:
					mark.detonate(p.school, way, base + extra)
		detonated += 1
		last = {"at":at, "base":base, "extra":extra, "steam":steam, "cast":p.cast}
		_forget(s)
		return base + extra
	return base
