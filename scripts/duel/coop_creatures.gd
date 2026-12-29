extends "res://scripts/duel/open_creatures.gd"
## The wave referee chooses the roster. Only its host opens gates, resolves
## physical damage and drives attacks. No enemy expires on a timer.
const Bell := preload("res://scripts/duel/coop_bell.gd")
const Lantern := preload("res://scripts/duel/coop_lantern.gd")
const Lecture := preload("res://scripts/duel/coop_lecture.gd")
const Storm := preload("res://scripts/duel/coop_storm.gd")
const Tome := preload("res://scripts/duel/coop_tome.gd")
const BOSSES := ["forgotten_lecturer", "moth_mother", Storm.ID, Tome.ID]
const CAST_RADIUS := {"mirror_double": 1.9, "forgotten_lecturer": 2.8, "moth_mother": 3.4, "devouring_cloud": Storm.RADIUS, "open_tome": Tome.RADIUS}
const CAST_TINT := {"mirror_double": Color("7deafa"), "forgotten_lecturer": Color("ffb35a"), "moth_mother": Color("ff82dd")}
const FLIGHT_S := 0.42
const MAX_SERIAL := 100
const GATE_S := 1.4
const BOSS_GATE_S := 2.2
# Reference blows to fracture a single-player body. Lost material can end
# the fight earlier and repeated small blows always make progress.
const ENDURANCE := {"glyph_moth": 1.4, "alchemy_toad": 3.0, "living_bell": 4.0, "mirror_double": 4.0,
	"forgotten_lecturer": 10.0, "moth_mother": 14.0, "devouring_cloud": 14.0, "open_tome": Tome.ENDURANCE}
const RESIST := [0.78, 1.0, 1.24]
const TEMPO := [0.84, 1.0, 1.16]
# A stationary beam can draw the next boss attack. Times are measured
# between damaging contacts on the host, independent of render rate.
const BEAM_HOLD := [INF, 0.55, 0.38]
const BEAM_STEP_M := 0.65
const BEAM_GAP_S := 0.24
const REPLY_GAP_S := 5.5
const REPLY_REST_S := 1.5
const MOTH_LINE_S := 0.62
var _tier := 1
var _limits := {}
var _bell_shots := {}
var _shots: VoxelShape
var _sky_stem: PhysicsShapeQueryParameters3D


func setup(duel: DuelMatch) -> void:
	_setup_common(duel)
	_tier = int(m.opts.difficulty) - 1
	var catalog: Array = JSON.parse_string(FileAccess.get_file_as_string(Creature.CATALOG))
	for item: Dictionary in catalog:
		if item.id in ENDURANCE:
			var d: Array = item.dimensions
			_limits[item.id] = Vector3i(int(d[0]), int(d[1]), int(d[2]))
	if not m.opts.get("replica", false):
		m.court.hits.landed.connect(_landed)
		(m.court.get_node("DuelSpells") as DuelSpells).released.connect(_boss_release)
		m.court.solid.contacted.connect(_boss_contact)
	if not m.headless():
		_shots = VoxelShape.new()
		_shots.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(_shots)
		set_process(true)


func _clear_of_players(at: Vector3, gap: float) -> bool:
	for i in m.score.size():
		if not m.is_out(i):
			var delta := at - m.wizard(i).f.torso.global_position
			if Vector2(delta.x, delta.z).length() < gap:
				return false
	return true


func _radius(cid: String) -> float:
	return float(CAST_RADIUS[cid]) if cid in CAST_RADIUS else super._radius(cid)


func _gate_radius(cid: String) -> float:
	# Enclose the whole rotated rig, including the Mother's outstretched wings.
	var size: Vector3 = CreatureDirector._art[cid]
	var radius := maxf(super._gate_radius(cid), 0.5 * Vector2(size.x, size.z).length())
	if cid == Tome.ID:
		return radius * Tome.SCALE
	return radius * Storm.SCALE if cid == Storm.ID else radius


func _high_mother(cid: String) -> bool:
	return cid == "moth_mother" and m.opts.arena == "courtyard" and _lift > Tuning.f("open.bell_loft_m")


func _compact_tome(cid: String) -> bool:
	if cid != Tome.ID or _gate == null or not _gate.shape is CylinderShape3D:
		return false
	var art: Vector3 = CreatureDirector._art[Tome.ID]
	return is_equal_approx((_gate.shape as CylinderShape3D).height, art.y * Tome.SCALE)


## Only a flying storm can emerge above water. All airborne gates
## require an empty column from the visible portal to the actual rig.
func _portal_clear(cid: String, point: Vector3) -> bool:
	if cid != Storm.ID:
		if not m.court.safe_return(point):
			return false
		if not _high_mother(cid) and not _compact_tome(cid):
			return true
	if _sky_stem == null:
		_sky_stem = PhysicsShapeQueryParameters3D.new()
		_sky_stem.collision_mask = VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE | VoxelPart.LAYER_BODY
		_sky_stem.shape = CylinderShape3D.new()
	var shape := _sky_stem.shape as CylinderShape3D
	var base := Tuning.f("env.lane_y0_m")
	shape.radius = Tuning.f("open.return_margin_m")
	shape.height = _lift - base
	_sky_stem.transform = Transform3D(Basis.IDENTITY, point + Vector3.UP * (base + shape.height * 0.5))
	return get_world_3d().direct_space_state.intersect_shape(_sky_stem, 1).is_empty()


## One bounded grid pass per height. The storm starts at its native lift.
## The Courtyard Mother and Library Tome have exhausted the normal pads.
func _sky_gate(cid := Storm.ID) -> Vector3:
	var size: Vector3 = CreatureDirector._art[cid]
	if cid == Storm.ID:
		size *= Storm.SCALE
	elif cid == Tome.ID:
		# Tome.prepare applies the same scale to every occupied collider,
		# local anchor and visual. _gate_radius already scales the width.
		size *= Tome.SCALE
	var volume := CylinderShape3D.new()
	volume.height = size.y
	volume.radius = _gate_radius(cid)
	_gate = PhysicsShapeQueryParameters3D.new()
	_gate.shape = volume
	_gate.collision_mask = VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE | VoxelPart.LAYER_BODY
	var region := m.court._return_bounds().grow(-volume.radius)
	var gap := Tuning.f("open.creature_gap_m")
	var stats: Dictionary = CreatureDirector._profiles[cid]
	var best := Vector3.INF
	var cost := INF
	var above := Tuning.f("open.bell_loft_m") + size.y * 0.5
	var highest := m.court.ward.lid - size.y * 0.5 - 0.12
	var heights := [float(stats.lift), minf(above, highest)]
	if cid == "moth_mother":
		# Keep even the lowest wing above the 4.5 m columns. Never
		# squeeze the rig, reduce its gap or reach above the ward.
		if highest < above:
			return Vector3.INF
		heights = [above]
	elif cid == Tome.ID:
		# Keep the ordinary loft. At 4.9 m the compact binding clears
		# upright cases, but a leaning case or new wall can block the stem.
		var loft := Tuning.f("open.bell_loft_m")
		if highest < loft:
			return Vector3.INF
		heights = [loft]
	for h: float in heights:
		_lift = h
		for z in range(ceili(region.position.y), floori(region.end.y) + 1):
			for x in range(ceili(region.position.x), floori(region.end.x) + 1):
				var point := Vector3(x, 0.0, z)
				if not _clear_of_players(point, gap) or not clear_of_creatures(point):
					continue
				var centre := point + Vector3.UP * _lift
				var slot := nearest(centre)
				var value := point.length()
				if slot >= 0:
					var target := m.wizard(slot).f.torso.global_position
					value = absf(point.distance_to(target) - float(stats.distance))
					if value >= cost:
						continue
					if not _visible(centre, target):
						value += float(stats.distance)
				if value >= cost or not _portal_clear(cid, point) or not _fits(centre):
					continue
				cost = value
				best = point
		if best.is_finite():
			break
	return best


func _place(cid: String, serial: int) -> Vector3:
	if cid == Storm.ID:
		return _sky_gate()
	var pad := _entry(cid, serial)
	if pad.is_finite():
		return pad
	# A flying gate can clear the Library's shelves. Ground units fall
	# onto the same checked floor pad instead of clipping into furniture.
	pad = _entry(cid, serial, true)
	if pad.is_finite():
		return pad
	# Closely spaced cover can block every coarse return point. Search
	# between the pads too, without leaving the playable floor.
	var region := m.court._return_bounds().grow(-_gate_radius(cid))
	var gap := Tuning.f("open.creature_gap_m")
	for z in range(ceili(region.position.y), floori(region.end.y) + 1):
		for x in range(ceili(region.position.x), floori(region.end.x) + 1):
			var at := Vector3(x, 0.0, z)
			if not clear_of_creatures(at) or not m.court.safe_return(at):
				continue
			if _clear_of_players(at, gap) and _fits(at + Vector3.UP * _lift):
				return at
	# Four stationary allies can occupy every remaining approach to the
	# fountain. Preserve all ordinary placements and the same gate timer.
	if cid == "moth_mother" and m.opts.arena == "courtyard" and m.opts.coop:
		return _sky_gate(cid)
	if cid == Tome.ID and m.opts.arena == "library" and m.opts.coop:
		return _sky_gate(cid)
	return Vector3.INF


func summon(cid: String, serial: int) -> bool:
	if m.opts.get("replica", false) or m.decided or serial <= _last or not _valid_identity(serial, cid) \
			or not arrival.is_empty() or active.size() >= _max_active() or m.clock < _retry:
		return false
	var pad := _place(cid, serial)
	if not pad.is_finite():
		_retry = m.clock + 0.4
		return false
	_last = serial
	arrival = {"cid": cid, "serial": serial, "at": pad, "due": BOSS_GATE_S if cid in BOSSES else GATE_S}
	# At most one unspawned body. A complete ten-wave reserve would keep
	# hundreds of thousands of destructible voxels and their colliders alive.
	_reserve[serial] = _prepare(serial, cid)
	return true


func _open_gate(dt: float) -> void:
	if arrival.is_empty():
		return
	arrival.due = maxf(0.0, float(arrival.due) - dt)
	if arrival.due > 0.0:
		return
	var gate := arrival
	arrival = {}
	var at: Vector3 = gate.at + Vector3.UP * _lift
	var gap := minf(Tuning.f("open.creature_gap_m"), _gate_radius(gate.cid) + 0.35)
	if not _portal_clear(gate.cid, gate.at) or not _fits(at) or not _clear_of_players(gate.at, gap):
		# Never consume a wave slot if a wizard or a fresh spell wall
		# intercepts a gate. Warn again at the replacement position.
		var pad := _place(gate.cid, gate.serial)
		if pad.is_finite():
			gate.at = pad
		gate.due = BOSS_GATE_S if gate.cid in BOSSES else GATE_S
		arrival = gate
		return
	var slot := nearest(at)
	var face := m.wizard(slot).f.torso.global_position - at if slot >= 0 else -at
	_spawn(gate.serial, gate.cid, at, atan2(face.x, face.z), false)
	m._log("creature", {"serial": gate.serial, "cid": gate.cid, "at": at})


func _spawn(serial: int, cid: String, at: Vector3, yaw: float, replica: bool) -> Creature:
	var a := super._spawn(serial, cid, at, yaw, replica)
	# The Academy's mirror is an ordinary hostile caster here.
	a.boss = cid in BOSSES
	a.cfg.boss = a.boss
	var pace := float(TEMPO[_tier]) * (1.0 + 0.018 * (int(m.coop_rules.wave) - 1))
	a.cfg.interval = float(a.cfg.interval) / pace
	a.cfg.speed = float(a.cfg.speed) * pace
	a.cfg.windup = float(a.cfg.windup) / sqrt(pace)
	a.memory.hp_ratio = 1.0
	a.memory.phase = 1
	if cid == Bell.ID:
		Bell.prepare(a)
	elif cid == Lantern.ID:
		a.memory.lantern = Lantern.CLOSED
	elif cid == Storm.ID:
		a.memory.charge = 2
		a.memory.shape_k = {"stretch": Vector3.ONE * Storm.SCALE}
		a.visual.scale = Vector3.ONE * Storm.SCALE
		a.rig._resize_cloud(a, Storm.SCALE)
	elif cid == Tome.ID:
		Tome.prepare(a)
	a.memory.stress = 0.0
	a.memory.blasts = {}
	var party := 1.0 + 0.56 * (m.score.size() - 1) if a.boss else 1.0
	a.memory.capacity = float(ENDURANCE[cid]) * float(RESIST[_tier]) * party
	return a


func _landed(ev: HitEvent, f: Fighter, _part: VoxelPart, res: Dictionary) -> void:
	if not f is Creature or not active.has(f) or ev.caster_id < 0 or ev.caster_id >= m.score.size() \
			or m.phase != "fight" or m.decided or float(res.get("dmg", 0.0)) <= 0.0:
		return
	var a := f as Creature
	# An area cast can hit several parts on successive physics steps. Count
	# its impulse once. Any additional missing voxels still count below.
	if ev.radius_m > 0.0:
		if ev.get_instance_id() in a.memory.blasts:
			return
		a.memory.blasts[ev.get_instance_id()] = true
	var force := clampf(sqrt(ev.momentum() / Creature.STANDARD_BLOW), 0.2, 1.7)
	a.memory.stress += force
	if a.boss and _tier > 0 and ev.spell_name == "beam" and ev.radius_m <= 0.0 and _live(ev.caster_id):
		_note_beam(a.memory, ev.caster_id, m.wizard(ev.caster_id).f.torso.global_position, m.clock)
	if a.cid == Storm.ID and Storm.contact(a.memory, ev):
		_sound(a, "weakness")
		m._log("storm_charge", {"serial": a.serial, "charge": a.memory.charge})
	elif a.cid == Tome.ID:
		var result := Tome.contact(a.memory, ev, a.age, m.clock, a.cfg.windup, m.score.size())
		if not result.is_empty():
			if result == "interrupted":
				a.telegraph = 0.0
				a.next_attack = m.clock + 0.67 * float(a.cfg.interval)
			_sound(a, "weakness")
			m._log("tome_binding", {"serial": a.serial, "result": result, "slot": ev.caster_id})


## The host has recognised, charged and actually released this spell.
## A chalk answer is timed on release. The lamp and bell need physical contact.
func _boss_release(ev: CastEvent, copies: Array) -> void:
	if m.phase != "fight" or m.decided or m.opts.get("replica", false) \
			or ev == null or ev.slot < 0 or ev.slot >= m.score.size() or not _live(ev.slot) \
			or ev.caster != m.wizard(ev.slot) or m.casters[ev.slot].last_event != ev \
			or ev.fired_at < 0.0 or copies.size() != 1 or not copies[0] is SpellFx:
		return
	if ev.spec != null and ev.spec.subject == Bell.SCHOOL:
		for bell: Creature in active:
			if bell.cid == Bell.ID and bell.alive and not bell.memory.has("grip_age"):
				Bell.track(_bell_shots, ev, copies[0])
				break
	if m.coop_rules.wave not in [5, 10]:
		return
	for a: Creature in active:
		if a.cid == Lantern.ID and a.alive:
			Lantern.track(a.memory, ev, copies[0])
			return
		if a.cid != Lecture.ID or not a.alive or a.memory.launched or Lecture.remaining(a.memory, m.clock) <= 0.0 \
				or not Lecture.matches(ev, Lecture.subject(a.memory), a.pos()) or not _visible(ev.tip, a.pos()):
			continue
		Lecture.steal(a, m.clock, ev, m.casters[ev.slot].pool, copies[0].id)
		_sound(a, "weakness")
		m._log("lesson_stolen", {"serial":a.serial, "slot":ev.slot, "school":ev.spec.subject,
			"refund":ev.mana_before - ev.mana_after})
		return


func _boss_contact(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if m.phase != "fight" or m.decided or m.opts.get("replica", false):
		return
	if _bell_shots.has(p.cast):
		var caught := Bell.contact(_bell_shots, p, hit, m, m.clock)
		if caught != null:
			_sound(caught, "weakness")
			m._log("bell_grip", {"serial":caught.serial, "slot":p.caster.slot})
			return
	if m.coop_rules.wave not in [5, 10]:
		return
	for a: Creature in active:
		if a.cid == Lantern.ID and a.alive and Lantern.contact(a, p, hit, m.clock, FLIGHT_S):
			_sound(a, "weakness")
			m._log("lantern", {"serial":a.serial, "slot":p.caster.slot, "state":a.memory.lantern, "school":p.school})
			return
		if a.cid == Lecture.ID and a.alive and Lecture.contact(a, p, hit):
			m._log("lesson_hit", {"serial":a.serial, "slot":p.caster.slot, "school":p.school})
			return


func _health(a: Creature) -> float:
	if not a.alive or a.torso.alive_count == 0:
		return 0.0
	var fracture := float(a.memory.stress) / float(a.memory.capacity)
	var threshold := 0.76 if a.boss else Tuning.f("open.creature_loss") * float(RESIST[_tier])
	return clampf(1.0 - maxf(fracture, a.lost_fraction() / threshold), 0.0, 1.0)


func _retire(a: Creature, fell := false) -> void:
	# Remains are cosmetic. A server should never solve contacts between
	# dozens of overlapping carcasses when several gates clear together.
	var show_fall := fell and not m.headless()
	super._retire(a, show_fall)
	if show_fall:
		for part: VoxelPart in a.parts:
			part.collision_mask = VoxelPart.LAYER_WORLD
			part.collision_layer = 0


func advance(dt: float) -> void:
	if m.opts.get("replica", false) or m.phase != "fight" or m.decided:
		return
	for a: Creature in active.duplicate():
		a.memory.hp_ratio = _health(a)
		var fell := float(a.memory.hp_ratio) <= 0.0
		if fell or a.pos().y < -Tuning.f("duel.ring_out_below_m"):
			m._log("creature_out", {"serial": a.serial, "fell": fell})
			_retire(a, fell)
			continue
		a.age += dt
		a.stagger = maxf(0.0, a.stagger - dt)
		_drive(a, dt)
		a.visual.animate(a, dt)
	_open_gate(dt)


# At most four host-only records. A sidestep, a break in contact, or
# releasing before the threshold beats the response. Different wizards'
# short bursts never add up to one long hold.
static func _note_beam(s: Dictionary, slot: int, pos: Vector3, now: float) -> void:
	if s.warn_until > 0.0 or now < float(s.get("reply_ready", 0.0)):
		return
	if not s.has("channels"):
		s.channels = {}
	var point := Vector2(pos.x, pos.z)
	var record: Dictionary = s.channels.get(slot, {})
	if record.is_empty() or now - float(record.last) > BEAM_GAP_S or point.distance_to(record.anchor) >= BEAM_STEP_M:
		s.channels[slot] = {"anchor": point, "start": now, "last": now}
	else:
		record.last = now


func _beam_target(a: Creature) -> int:
	var s := a.memory
	if not s.has("channels") or s.warn_until > 0.0 or m.clock < float(s.get("reply_ready", 0.0)) \
			or m.clock - float(s.born) < 0.8 or s.get("rebinding", false):
		return -1
	var chosen := -1
	var oldest := INF
	# Stable slot order resolves a tie, even if hits arrived in reverse order.
	for i in m.score.size():
		var sample: Dictionary = s.channels.get(i, {})
		if sample.is_empty() or m.clock - float(sample.last) > BEAM_GAP_S or float(sample.start) >= oldest \
				or float(sample.last) - float(sample.start) < float(BEAM_HOLD[_tier]) or not _live(i):
			continue
		var f := m.wizard(i).f
		var pos := f.torso.global_position
		var reach := (pos - a.pos()).slide(Vector3.UP).length()
		if f.state != "stand" or Vector2(pos.x, pos.z).distance_to(sample.anchor) >= BEAM_STEP_M \
				or reach < 1.0 or reach > float(a.cfg.reach) or not _visible(a.pos(), pos):
			continue
		if not _already_warned(a, i):
			oldest = float(sample.start)
			chosen = i
	return chosen


func _already_warned(a: Creature, slot: int) -> bool:
	for other in active:
		if other != a and other.memory.target_slot == slot and other.memory.warn_until > m.clock:
			return true
	return false


# Sample only when a normal vortex is due. The host timestamps accepted
# pen motions. Idle button time, a stale tail and earlier glyphs do not
# extend the current line. No spell, cursor coordinates or preview needed.
static func _long_line(ci: CasterInput) -> bool:
	if not ci.drawing or ci.stroke == null or not is_instance_valid(ci.trace) \
			or ci.trace.pts.size() - ci.trace.part_starts[-1] < 2 or ci.ward_held():
		return false
	var times := ci.stroke.times
	var pause := Tuning.f("casting.comma_pause_s")
	if times.size() < 2 or ci.stroke_time() - times[-1] >= pause - 0.000001:
		return false
	for j in range(times.size() - 1, 0, -1):
		# Stroke.times holds float32 seconds. A boundary pause wins.
		if times[j] - times[j-1] >= pause - 0.000001:
			break
		if times[-1] - times[j-1] > MOTH_LINE_S + 0.000001:
			return true
	return false


func _moth_target(a: Creature) -> int:
	if a.cid != "moth_mother" or m.coop_rules.wave != 10 or m.score.size() < 2 \
			or m.clock < a.next_attack or a.memory.warn_until > 0.0 \
			or m.clock < float(a.memory.get("reply_ready", 0.0)):
		return -1
	var fog := 0.0 if m.court.relics == null else float(m.court.relics.fog)
	var chosen := -1
	var best := INF
	for i in m.score.size():
		if not _live(i) or not _long_line(m.inputs[i]) or _already_warned(a, i):
			continue
		var f := m.wizard(i).f
		if f.state != "stand" or DuelDodge.passing(f):
			continue
		var pos := f.torso.global_position
		var delta := pos - a.pos()
		var gap := delta.length_squared()
		if gap >= best or (fog > 0.0 and gap > fog * fog) \
				or delta.slide(Vector3.UP).length() > float(a.cfg.reach) or not _visible(a.pos(), pos):
			continue
		best = gap
		chosen = i
	return chosen


func _target_slot(a: Creature, dt: float) -> int:
	if a.boss and _tier > 0 and not m.opts.get("replica", false):
		var caster := _beam_target(a)
		if caster >= 0:
			# _drive still checks reach and visibility, locks the current
			# location, sounds the cue and runs the entire normal wind-up.
			a.next_attack = m.clock
			if a.cid == Lecture.ID:
				a.memory.reply_at = m.clock
			a.memory.reply_ready = m.clock + REPLY_GAP_S
			m._log("boss_reply", {"serial": a.serial, "slot": caster})
			return caster
		# Only redirect an ordinary attack. _drive retains its grace,
		# fixed aim, full tell and impact checks, even if the pen drops.
		var writer := _moth_target(a)
		if writer >= 0:
			return writer
	# A hidden nearer wizard cannot shield the entire party. If everyone
	# has cover, mobile enemies move around it instead of staring at a wall.
	var at := a.pos()
	var best := INF
	var slot := -1
	for i in m.score.size():
		if not _live(i):
			continue
		var pos := m.wizard(i).f.torso.global_position
		var gap := at.distance_squared_to(pos)
		if gap < best and _visible(at, pos):
			best = gap
			slot = i
	if slot >= 0:
		return slot
	if a.cid == "living_bell":
		a.seek(a.home, 0.0, dt)
		return -1
	var hidden := nearest(at)
	if hidden >= 0:
		var to := m.wizard(hidden).f.torso.global_position - at
		to.y = 0.0
		var side := to.normalized().cross(Vector3.UP)
		if (a.serial + floori(a.age / 4.0)) % 2 == 0:
			side = -side
		if not _visible(at, at + side * 1.5):
			side = -side
		var goal := at + side * 2.0 + to.limit_length(1.0)
		goal.y = float(a.cfg.lift)
		a.face(goal, dt)
		a.seek(goal, a.cfg.speed, dt)
	return -1


func _lock_attack(a: Creature, target: Vector3) -> float:
	if a.cid not in CAST_RADIUS:
		return super._lock_attack(a, target)
	var s := a.memory
	# A phase change can only alter a fresh tell, never a spell already
	# aimed at a wizard. Its centre remains fixed until the impact.
	s.aim = target
	if a.boss and s.phase == 1 and s.hp_ratio <= 0.5:
		s.phase = 2
		a.cfg.interval *= 0.7
		_sound(a, "weakness")
		m._log("boss_phase", {"serial": a.serial, "phase": 2})
	if a.cid == Lecture.ID:
		Lecture.begin(a, m.clock)
	var flight := Storm.FLIGHT if a.cid == Storm.ID else FLIGHT_S
	if a.cid == Tome.ID:
		Tome.turn(s, a.pos())
		flight = Tome.FLIGHT
	if s.has("channels"):
		s.channels.clear()
	if a.boss and _tier > 0:
		# A normal attack also protects its recovery, including when a
		# fresh wall blocks it. Never shorten an existing reply cooldown.
		s.reply_ready = maxf(float(s.get("reply_ready", 0.0)), m.clock + float(a.cfg.windup) + flight + REPLY_REST_S)
	return flight


func _launch(a: Creature) -> void:
	if a.cid not in CAST_RADIUS:
		super._launch(a)


func _impact(a: Creature) -> void:
	if a.cid not in CAST_RADIUS:
		super._impact(a)
		if a.cid == Bell.ID and not a.memory.has("grip_age"):
			a.next_attack -= Bell.HEAD_START
		return
	var s := a.memory
	s.warn_until = 0.0
	a.next_attack = m.clock + float(a.cfg.interval)
	var book := a.cid == Tome.ID
	if book:
		s.rebinding = false
	var cloud := a.cid == Storm.ID
	var mother := a.cid == Lantern.ID
	var strength := Storm.release(s) if cloud else 1.0
	if mother:
		strength = Lantern.release(s)
	# A fresh wall across the trajectory absorbs the whole spell.
	if not _visible(a.pos(), s.aim):
		return
	s.impact_time = m.clock
	s.impact_at = s.aim
	_sound(a, "hit")
	var lecturer := a.cid == "forgotten_lecturer"
	var school := "air" if mother else ("earth" if lecturer else "ice")
	if cloud:
		school = "lightning" if s.phase == 1 else "air"
	if book:
		school = Tome.PAGES[s.page]
	if lecturer and s.phase == 2:
		# A pair of successive strikes, each with its own aim and warning.
		s.repeat = not s.get("repeat", false)
		if s.repeat:
			a.next_attack = m.clock + 0.25
	var victims := []
	for slot in m.score.size():
		if not _live(slot):
			continue
		var f := m.wizard(slot).f
		var pos := f.torso.global_position
		var delta: Vector3 = pos - s.aim
		delta.y = 0.0
		var share := Tome.share(s, pos) if book else 1.0 - delta.length() / float(s.radius)
		if share <= 0.0 or DuelDodge.passing(f) or not _visible(s.aim, pos):
			continue
		if DuelWard.area_take(f, a.pos(), share * strength if mother else share, 1.0, school):
			continue
		var axis := (pos - a.pos()).normalized()
		if delta.length() > 0.15:
			axis = delta.normalized()
		if cloud and s.phase == 2:
			# The downdraft slams down, then blows out across the ice.
			axis.y = 0.0
			if axis.is_zero_approx():
				axis = Vector3.RIGHT
			axis = axis.normalized()
			Pulse._push(f, (axis * 6.25 + Vector3.DOWN * 1.8) * share * strength)
		if mother:
			if strength >= 1.0:
				var pool: ManaPool = m.casters[slot].pool
				pool.mana = maxf(0.0, pool.mana - Tuning.f("open.moth_mana") * share)
			# Before half health the vortex pulls in. It then erupts outward.
			var drift := -5.0 if s.phase == 1 else 8.0
			Pulse._push(f, (axis * drift + Vector3.UP * 2.0) * share * strength)
		var ev := HitEvent.new()
		ev.school = school
		ev.caster_id = a.slot
		ev.spell_name = a.cid
		ev.mass_kg = 1.0
		var lift := 1.1 if lecturer else 0.3
		var impulse := 22.0 if not a.boss else 31.0
		ev.velocity = (axis + Vector3.UP * lift).normalized() * impulse * float(TEMPO[_tier]) * sqrt(share) * strength
		var contact := CreatureMoves.wave_contact(f, s.impact_at, ev.velocity)
		ev.point = contact.point
		ev.part = String(contact.part.part_name)
		ev.normal = -ev.velocity.normalized()
		ev.time = m.clock
		if book:
			Tome.imprint(ev, f, s, share)
		elif school == "ice":
			ev.heat = -share
		m.court.hits.push(ev, f, contact.part)
		victims.append(slot)
	m._log("creature_attack", {"serial": a.serial, "cid": a.cid, "at": s.aim, "victims": victims})


func _process(dt: float) -> void:
	if m.opts.get("replica", false):
		super._process(dt)
	if not is_instance_valid(_shots):
		return
	if m.phase != "fight" or m.decided:
		_shots.hide()
		return
	var cubes := []
	for a in active:
		if a.cid == Bell.ID:
			var eye := get_viewport().get_camera_3d()
			if eye != null:
				Bell.draw(cubes, a, eye.global_position, m.clock)
			continue
		if a.cid == Storm.ID:
			Storm.weather(cubes, a, m.clock)
			continue
		if a.cid == Tome.ID:
			Tome.flight(cubes, a, m.clock)
			continue
		if a.cid == Lantern.ID:
			Lantern.draw(cubes, a, m.clock, FLIGHT_S)
		if a.cid not in CAST_RADIUS or a.memory.warn_until <= m.clock:
			continue
		if a.cid == Lecture.ID and Lecture.remaining(a.memory, m.clock) > 0.0:
			var camera := get_viewport().get_camera_3d()
			if camera != null:
				Lecture.write(cubes, a, camera.global_position, m.clock)
			continue
		var left := float(a.memory.warn_until) - m.clock
		var t := clampf(1.0 - left / FLIGHT_S, 0.0, 1.0)
		var hue: Color = Lantern.WATER if a.cid == Lantern.ID and a.memory.lantern == Lantern.DOUSED else CAST_TINT[a.cid]
		var origin := a.pos() + a.torso.global_basis.z * (0.5 * a.extent.z + 0.1)
		var end: Vector3 = a.memory.aim
		var head := origin.lerp(end, t)
		cubes.append(VoxelShape.cube(head, 0.22, Color("fff2cf"), 2.4))
		for i in 16:
			var p := i / 16.0
			var angle := p * TAU + m.clock * 7.0
			var offset := Vector3(cos(angle), sin(angle), 0.0) * (0.18 + 0.12 * p)
			var trail := origin.lerp(end, maxf(0.0, t - p * 0.22))
			cubes.append(VoxelShape.cube(trail + offset * (1.0 - t), 0.12 - 0.06 * p, hue, 2.0))
	_shots.visible = not cubes.is_empty()
	if _shots.visible:
		_shots.set_cubes(cubes)


func _max_active() -> int:
	return 4


func _valid_identity(serial: int, cid: Variant) -> bool:
	return serial >= 1 and serial <= MAX_SERIAL and cid is String and cid in ENDURANCE and cid == m.coop_rules.expected(serial)


func valid_arrival(v: Variant) -> bool:
	if not v is Dictionary or v.is_empty():
		return v is Dictionary
	return v.get("serial") is int and _valid_identity(v.serial, v.get("cid")) and v.get("at") is Vector3 \
		and v.at.is_finite() and is_zero_approx(v.at.y) and v.get("due") is float and v.due >= 0.0 \
		and v.due <= BOSS_GATE_S + 0.00001


func capture() -> Array:
	var rows := super.capture()
	for i in rows.size():
		rows[i].hp_ratio = active[i].memory.hp_ratio
		rows[i].phase = active[i].memory.phase
		if active[i].cid == Bell.ID and active[i].memory.has("grip_age"):
			rows[i].grip_age = active[i].memory.grip_age
		elif active[i].cid == Lantern.ID and active[i].memory.lantern != Lantern.CLOSED:
			rows[i].lantern = active[i].memory.lantern
		elif active[i].cid == Storm.ID:
			rows[i].charge = active[i].memory.charge
		elif active[i].cid == Tome.ID:
			for key in ["page", "quill", "singe_until", "rebinding"]:
				rows[i][key] = active[i].memory[key]
	return rows


func valid_snapshot(rows: Variant) -> bool:
	if not super.valid_snapshot(rows):
		return false
	for row: Dictionary in rows:
		if not row.get("hp_ratio") is float or not is_finite(row.hp_ratio) or row.hp_ratio < 0.0 or row.hp_ratio > 1.0 \
				or not row.get("phase") is int or row.phase not in [1, 2] or (row.phase == 2 and row.cid not in BOSSES):
			return false
		if row.cid == Storm.ID:
			if not row.get("charge") is int or row.charge < 0 or row.charge > Storm.CAP:
				return false
		elif row.has("charge"):
			return false
		if row.has("lantern") and (row.cid != Lantern.ID or not row.lantern is int
				or row.lantern < Lantern.CRACKED or row.lantern > Lantern.DOUSED):
			return false
		if not Tome.valid(row) or not Bell.valid(row):
			return false
		var grid: Vector3i = _limits[row.cid]
		for key: int in row.scars:
			if key < 0 or (key >> 20) >= grid.x or ((key >> 10) & 1023) >= grid.y or (key & 1023) >= grid.z:
				return false
	return true


func restore(rows: Array) -> void:
	super.restore(rows)
	for row: Dictionary in rows:
		for a in active:
			if a.serial == row.serial:
				a.memory.hp_ratio = row.hp_ratio
				a.memory.phase = row.phase
				if row.cid == Bell.ID:
					Bell.restore(a, row)
				elif row.cid == Lantern.ID:
					a.memory.lantern = row.get("lantern", Lantern.CLOSED)
				elif row.cid == Storm.ID:
					a.memory.charge = row.charge
				elif row.cid == Tome.ID:
					for key in ["page", "quill", "singe_until", "rebinding"]:
						a.memory[key] = row[key]
				break
