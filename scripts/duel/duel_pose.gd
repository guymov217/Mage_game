extends RefCounted
## Host poses at 20 Hz. All courts must have the same round and fighter builds.
## Round transitions and the local look direction belong to the connection.
## The guest displays host results without running a second combat simulation.

const STRIDE := 10 # xyz, quaternion xyzw, body flags (with how a broken bone is bent: _bent), remaining cells, part health
const Growing := preload("res://scripts/ordan/growing_wizard.gd")
const BrokenLeg := preload("res://scripts/fighter/broken_leg.gd")
const WOUNDS := 64 # indices per wizard per packet, swept cyclically to survive loss
const POINTS := 48
var _offset := {} # independent wound pages per (recipient, fighter)
var _local_slot := 1


## Local to one synchronous server send. The same body is visible to all
## players. Neither wound pages nor drawing visibility belong in this batch.
class BodyBatch:
	var bodies: Array[PackedFloat32Array] = []
	var losses: Array[int] = []


func reset_wounds(slot: int) -> void:
	for key: Vector2i in _offset.keys():
		if key.y == slot:
			_offset.erase(key)


func freeze(m: DuelMatch, local_slot: int = 1) -> void:
	if not is_instance_valid(m.court) or local_slot < 0 or local_slot >= m.court.wizards.size():
		return
	_local_slot = local_slot
	m.set_physics_process(false)
	var c := m.court
	for n: Node in [c, c.rules, c.hits, c.knock, c.matter, c.solid, c.physics, c.cloth, c.structure, Combat.current, m.bot]:
		if is_instance_valid(n):
			n.set_physics_process(false)
	c.set_process_unhandled_input(false)
	for node in c.find_children("*", "RigidBody3D", true, false):
		var body := node as RigidBody3D
		body.freeze = true
		body.set_physics_process(false)
	var spells := c.get_node_or_null("DuelSpells") as DuelSpells
	for s in c.wizards.size():
		var w := m.wizard(s)
		# A new binding or body must wait for its own first accepted pose.
		if w.f.has_meta(&"ord_remote_vitality"):
			w.f.remove_meta(&"ord_remote_vitality")
		var ci: CasterInput = m.inputs[s]
		var cs: Caster = m.casters[s]
		for n: Node in [w, w.f, w.hat, w.conduct, ci, cs, DuelDodge.of(w), DuelWard.of(w)]:
			if is_instance_valid(n):
				n.set_physics_process(false)
		# The connection forwards commands and previews the pen on the local
		# crosshair. Ordinary input must never spend or execute a second cast.
		ci.human = false
		ci.set_process_input(false)
		ci.set_process(false)
		cs.set_process(false)
		if spells != null and cs.cast.is_connected(spells.execute):
			cs.cast.disconnect(spells.execute)
	m.cams[_local_slot].current = true


func capture(m: DuelMatch, recipient: int = 1, batch: BodyBatch = null) -> Dictionary:
	if not is_instance_valid(m.court):
		return {}
	var count := m.court.wizards.size()
	if not DuelMatch.Arenas.valid_room(count, m.opts.teams, m.opts.open_arena, m.opts.coop) or count != m.score.size() or recipient < 0 or recipient >= count:
		return {}
	var fighters := []
	for s in count:
		if not is_instance_valid(m.wizard(s)):
			return {}
		fighters.append(_fighter(m, s, recipient, batch))
	var frame := {"round": m.round_i, "step": m.step_n, "clock": m.clock, "phase_t": m.phase_t,
		"bowed": m.bowed.duplicate(), "score": m.score.duplicate(), "fighters": fighters}
	if m.open_rules != null:
		# Include an empty list after a kill. Lost spawn and removal frames
		# both recover without replaying an attack or relying on an event.
		frame.beasts = m.open_rules.beasts.capture()
		frame.arrival = m.open_rules.beasts.upcoming().duplicate()
		if m.opts.coop:
			frame.coop = m.coop_rules.capture()
	if m.court.relics != null:
		frame.relics = m.court.relics.capture()
	if m.court.things != null:
		frame.things = m.court.things.capture()
	return frame


func _fighter(m: DuelMatch, s: int, recipient: int, batch: BodyBatch) -> Dictionary:
	var w := m.wizard(s)
	var f := w.f
	var ci: CasterInput = m.inputs[s]
	var cs: Caster = m.casters[s]
	var wd := DuelWard.of(w)
	var dash := DuelDodge.of(w)
	var fresh := batch == null or s >= batch.bodies.size()
	var body := PackedFloat32Array() if fresh else batch.bodies[s]
	if fresh:
		body.resize(f.parts.size() * STRIDE)
	var scars := PackedInt32Array()
	var page := Vector2i(recipient, s)
	var offset := int(_offset.get(page, 0))
	var total := 0
	for i in f.parts.size():
		var p: VoxelPart = f.parts[i]
		if not is_instance_valid(p):
			if fresh:
				body[i * STRIDE + 7] = 8
			continue
		if fresh:
			var j := i * STRIDE
			var pos := p.global_position
			var q := p.global_basis.get_rotation_quaternion()
			body[j] = pos.x
			body[j + 1] = pos.y
			body[j + 2] = pos.z
			body[j + 3] = q.x
			body[j + 4] = q.y
			body[j + 5] = q.z
			body[j + 6] = q.w
			body[j + 7] = int(p.severed) | int(p.missing) << 1 | int(p.fractured) << 2 | int(not p.visible) << 3 | _bent(p)
			body[j + 8] = p.alive_count
			body[j + 9] = p.hp
		if p.alive_count < p.alive.size():
			var dead := p.dead_voxels()
			var start := maxi(0, offset - total)
			for k in range(start, mini(dead.size(), start + WOUNDS - scars.size())):
				scars.append((i << 24) | dead[k])
			total += dead.size()
	_offset[page] = 0 if offset + scars.size() >= total else offset + scars.size()
	var lost := m.court.rules.voxels_lost(w) if fresh else batch.losses[s]
	if fresh and batch != null:
		batch.bodies.append(body)
		batch.losses.append(lost)
	var data := {"body": body, "scars": scars, "state": f.state, "blood": f.blood, "ground": f.on_ground,
		"lost": lost, "yaw": ci.cam.yaw, "pitch": ci.cam.pitch, "face": f.yaw,
		"wand": w.wand_side() if w.held_wand() != null else "", "drawing": ci.drawing and m.court.can_read_trace(m.wizard(recipient), w),
		"mana": cs.pool.mana, "focus": cs.pool.focus, "charged": cs.charge != null, "time": cs.clock,
		"spent": cs.pool.last_cast_time,
		"up": wd.up, "hp": wd.hp, "ward_strikes": wd.strikes.size(), "sealed": wd.sealed, "broken": maxf(0, wd.broken_until - wd.clock),
		"dash": dash.charges, "refill": dash.refill.duplicate()}
	# Private like the ink estimate. The body cache is shared between
	# recipients, and wound pages cannot reconstruct a failing heart.
	if s == recipient:
		data.vitality = f.vitality()
		var share := ci.look_share()
		if share != 1.0:
			data.share = share   # (mud on his arm, poppy: his own camera and ink are slowed alike, DuelCommands.input)
	if m.court.wizards.size() > 2 or m.opts.coop:
		# Includes players who left the room with their body still intact.
		data.out = m.court.rules.out.has(w.get_instance_id())
	if m.open_rules != null:
		# Every snapshot is self-sufficient, even if the client missed a KO.
		data.life = m.life[s]
		data.return_at = float(m.return_at[s])
		data.protected_until = float(m.protected_until[s])
		var center: Vector3 = f.torso.global_position if is_instance_valid(f.torso) else m.court.spawns[s].global_position
		data.at = Vector3(center.x, m.court.rules.floor_y, center.z)
	# The remote player gets only their own quill estimate. Missing on the
	# next frame means the drawing ended or no spell is currently legible.
	if s == recipient and ci.drawing and not cs.preview.is_empty():
		data.ink = Vector3(cs.preview.cost, cs.preview.debt, 1.0 if cs.preview.perfect else 0.0)
	if dash.dashing():
		data.dir = dash.dash_dir
	if not wd.strikes.is_empty() and (wd.up or wd.clock < wd.broken_until):
		var strike: Dictionary = wd.strikes.back()
		data.impact = [strike.at, strike.school]
	if is_instance_valid(w._wand):
		data.rod = w._wand.global_transform
		data.cells = w._wand.alive.duplicate()
	if is_instance_valid(w.hat) and is_instance_valid(w.hat.body_):
		data.hat = w.hat.body_.global_transform
	elif is_instance_valid(w.hat) and w.hat.tilt != Vector2.ZERO:
		data.sit = w.hat.tilt
	if m.court.knock != null and m.court.knock.gripped(f):
		var held := m.court.knock.held_by(f)
		if not held.is_empty():
			data.held = held
	# (GrowingWizard: how many times its built size each part of him is, and a hand made large. Nothing of it while he is as he was born.)
	var sizes := Growing.told(w)
	if not sizes.is_empty():
		data.sizes = sizes
	if f.has_meta(DuelMatch.HatHand.CUFF):
		data.cuff = f.get_meta(DuelMatch.HatHand.CUFF).cuff()
	if cs.charge != null:
		var ch := cs.charge
		var spec := ch.ev.spec
		data.orb = [ch.t0, ch.hand, ch.school, ch.form, spec.payload, spec.size_class, spec.radius_m,
			spec.speed_mps, spec.arc, spec.color, spec.charge, spec.polarity, spec.copies]
	if data.drawing and ci.stroke != null and is_instance_valid(ci.trace):
		var tr := ci.trace
		var samples := PackedVector2Array()
		var count := mini(POINTS, tr.pts.size())
		for k in count:
			samples.append(tr.pts[roundi(float(k * (tr.pts.size() - 1)) / maxi(1, count - 1))])
		data.line = [ci.strokes_begun, ci.lock_point, ci.stroke.screen_size, samples, tr.part_color(0),
			tr.line_color(tr.pts.size() - 1), ci.stroke.hand, ci.stroke.duration(), ci.hold_k]
		if s == recipient:
			data.normal = ci.lock_normal
	return data


func valid_beasts(m: DuelMatch, snap: Dictionary) -> bool:
	if not is_instance_valid(m.court):
		return false
	if m.court.relics != null:
		if not m.court.relics.valid(snap.get("relics")):
			return false
	elif snap.has("relics"):
		return false
	if m.court.things != null:
		if not m.court.things.valid(snap.get("things")):
			return false
	elif snap.has("things"):
		return false
	if not m.opts.coop and snap.has("coop"):
		return false
	if m.open_rules == null:
		return not snap.has("beasts") and not snap.has("arrival")
	return m.open_rules.beasts.valid_snapshot(snap.get("beasts")) \
		and m.open_rules.beasts.valid_arrival(snap.get("arrival")) \
		and (not m.opts.coop or m.coop_rules.valid(snap))


func apply(m: DuelMatch, snap: Dictionary) -> bool:
	if not is_instance_valid(m.court) or int(snap.get("round", -1)) != m.round_i:
		return false
	if not valid_beasts(m, snap):
		return false
	var count := m.court.wizards.size()
	if not DuelMatch.Arenas.valid_room(count, m.opts.teams, m.opts.open_arena, m.opts.coop) or count != m.score.size() or _local_slot < 0 or _local_slot >= count:
		return false
	for key in ["fighters", "score", "bowed"]:
		if not snap.get(key) is Array or snap[key].size() != count:
			return false
	var fighters: Array = snap.fighters
	var fresh: Array[int] = []
	for s in count:
		var w := m.wizard(s)
		if not is_instance_valid(w) or not fighters[s] is Dictionary or not fighters[s].get("body") is PackedFloat32Array:
			return false
		if fighters[s].body.size() != w.f.parts.size() * STRIDE:
			return false
		if (count > 2 or m.opts.coop) and not fighters[s].get("out") is bool:
			return false
		if m.open_rules != null:
			var state: Dictionary = fighters[s]
			if not state.get("life") is int or state.life < m.life[s] \
					or not state.get("return_at") is float or not is_finite(state.return_at) \
					or not state.get("protected_until") is float or not is_finite(state.protected_until) \
					or not state.get("at") is Vector3 or not state.at.is_finite() \
					or not state.get("yaw") is float or not is_finite(state.yaw) \
					or not snap.score[s] is int or snap.score[s] < 0 or snap.score[s] > (DuelMatch.Arenas.COOP_WAVES if m.opts.coop else Tuning.i("open.score_target") + 1) \
					or (m.opts.coop and (state.life > snap.coop.cleared or state.return_at != 0.0)):
				return false
			if state.life > m.life[s]:
				fresh.append(s)
	m.step_n = snap.step
	m.clock = snap.clock
	m.phase_t = snap.phase_t
	m.bowed = snap.bowed.duplicate()
	m.score = snap.score.duplicate()
	# All seats have passed validation before replacing any body. Rebuild
	# only once for a newer life even if several updates arrived together.
	for s in fresh:
		var next: Dictionary = fighters[s]
		m.respawn(s, next.at, next.yaw)
		m.life[s] = next.life
		m.cams[s].pitch = next.pitch
	if not fresh.is_empty():
		# New limbs, hat and wand must be frozen before the next physics step.
		# Retain the spectator camera when somebody else has returned.
		var previous := m.get_viewport().get_camera_3d()
		freeze(m, _local_slot)
		if not fresh.has(_local_slot) and is_instance_valid(previous):
			previous.current = true
	# Restore all opponents before the local HUD reads their positions.
	for s in count:
		if m.open_rules != null:
			m.return_at[s] = fighters[s].return_at
			m.protected_until[s] = fighters[s].protected_until
			m.wizard(s).f.untouchable = m.protected_until[s] > m.clock
		if count > 2 or m.opts.coop:
			var id := m.wizard(s).get_instance_id()
			if fighters[s].out:
				m.court.rules.out[id] = "out"
			else:
				m.court.rules.out.erase(id)
		if s != _local_slot:
			_restore(m, s, fighters[s])
	_restore(m, _local_slot, fighters[_local_slot])
	if m.court.relics != null:
		m.court.relics.restore(snap.relics)
	if m.court.things != null:
		m.court.things.restore(snap.things)
	if m.open_rules != null:
		if m.opts.coop:
			m.coop_rules.sync(snap.coop)
		m.open_rules.beasts.restore(snap.beasts)
		m.open_rules.beasts.arrival = snap.arrival.duplicate()
	return true


func _restore(m: DuelMatch, s: int, data: Dictionary) -> void:
	var w := m.wizard(s)
	var f := w.f
	var ci: CasterInput = m.inputs[s]
	var cs: Caster = m.casters[s]
	var wd := DuelWard.of(w)
	var dash := DuelDodge.of(w)
	if s != _local_slot:
		ci.cam.yaw = data.yaw
		ci.cam.pitch = data.pitch
	w.face_yaw = data.yaw
	f.yaw = data.face
	f.state = data.state
	f.blood = data.blood
	# Presentation only. Never copy this value into blood, Ward or parts.
	# Missing or invalid samples on accepted frames clear any prior value.
	if s == _local_slot:
		var sample: Variant = data.get("vitality")
		if sample is float and is_finite(sample) and sample >= 0.0 and sample <= 1.0:
			f.set_meta(&"ord_remote_vitality", sample)
		elif f.has_meta(&"ord_remote_vitality"):
			f.remove_meta(&"ord_remote_vitality")
		var share: Variant = data.get("share")
		ci.told_share = clampf(share, -1.0, 1.0) if share is float and is_finite(share) else 1.0
	f.on_ground = data.ground
	var hurt := m.court.rules.voxels_lost(w) < int(data.lost)
	_parts(f, data.body, data.scars)
	Growing.hear(w, data.get("sizes"))
	if hurt and is_instance_valid(m.court.hud) and m.court.hud.slot == s:
		m.court.hud._on_hit(f, {})
	if is_instance_valid(w._wand):
		w._wand.visible = data.has("rod")
		if data.has("rod"):
			w._wand.global_transform = data.rod
			if data.cells.size() == w._wand.alive.size():
				w._wand.alive = data.cells.duplicate()
		f.weapons.R = w._wand if data.wand == "R" else null
		f.weapons.L = w._wand if data.wand == "L" else null
	if data.has("hat") and is_instance_valid(w.hat) and is_instance_valid(w.hat.mi):
		w.hat.flown = true
		f.head.draw_with.erase(w.hat.mi)
		w.hat.mi.global_transform = data.hat
	if is_instance_valid(w.hat):
		var sit: Variant = data.get("sit")
		w.hat.tilt = (sit as Vector2).limit_length(0.6) if sit is Vector2 and sit.is_finite() else Vector2.ZERO
	# Drawing only: by what he is held and whose wand holds him, and the sleeve of a raised hand.
	var held: Variant = data.get("held")
	if held is Array and held.size() == 2 and held[0] is int and held[1] is int and held[0] >= 0 and held[0] < f.parts.size() \
			and held[1] >= 0 and held[1] < m.court.wizards.size():
		Knockback.GripFx.hold(f.parts[held[0]], m.wizard(held[1]))
	var cuff: Variant = data.get("cuff")
	WizardLook.sleeves_back(w, clampf(cuff, -1.0, 1.0) if cuff is float and is_finite(cuff) else 0.0)
	cs.clock = data.time
	cs.pool.time = data.time
	cs.pool.last_cast_time = data.spent
	cs.pool.mana = data.mana
	cs.pool.focus = data.focus
	cs.pool.drawing = data.drawing
	cs.pool.final_test = data.sealed or (m.phase == "final_test" and not m.wards_seal())
	cs.preview = {}
	if s == _local_slot and data.drawing and data.get("ink") is Vector3 and data.ink.is_finite():
		# A hatched segment is drawn per few screen pixels. Always bound the
		# visual length, even if a malformed estimate comes over the wire.
		var cost := clampf(data.ink.x, 0.0, 2.0 * Tuning.f("mana.max"))
		cs.preview = {"cost": cost, "debt": clampf(data.ink.y, 0.0, cost), "perfect": data.ink.z == 1.0}
	w.set_mana_glow(cs.pool.mana / maxf(Tuning.f("mana.max"), 1e-6))
	dash.clock = cs.clock
	if dash.charges > data.dash and data.has("dir"):
		dash._cue("dash")
		DuelDodge.DashFx.dust(w, data.dir)
	dash.charges = data.dash
	dash.refill = data.refill.duplicate()
	var dt := maxf(0.0, cs.clock - wd.clock)
	wd.clock = cs.clock
	if wd.up and wd.hp > data.hp and data.has("impact"):
		if is_instance_valid(wd.fx):
			var school := String(data.impact[1])
			wd.fx.hit(data.impact[0], Caster.school_color(school) if school != "" else Color.WHITE, wd.hp - data.hp)
		if data.hp <= 0.0:
			wd._cue("ward_break")
	wd.hp = data.hp
	wd.sealed = data.sealed
	wd.broken_until = wd.clock + float(data.broken)
	if data.up and not wd.up:
		wd._raise()
	elif not data.up and wd.up:
		wd._lower()
	cs.pool.ward_up = wd.up
	if is_instance_valid(wd.fx):
		wd.fx.durability = wd.hp
		wd._place_fx()
		wd.fx.step(dt)
	wd._restage(wd.up)
	_trace(ci, data.get("line", []))
	if is_instance_valid(ci.rune):
		ci.rune.visible = s == _local_slot and ci.drawing
		if ci.rune.visible:
			ci.lock_normal = data.get("normal", -ci.cam.look_dir())
			ci.rune.global_position = ci.lock_point + ci.lock_normal * 0.03
	_charge(cs, data.get("orb", []))


## How a broken bone is bent, over the four flags of the same number (a float carries whole numbers to 2^24 exactly): whether it came out
## through the skin (1 bit), how far it is bent (5), which way (8), and where along the bone (6).
static func _bent(p: VoxelPart) -> int:
	if not p.fractured or p.kink.is_empty():
		return 0
	var half := maxf(1e-4, p.half_ext[int(p.kink[0])])
	return int(p.fracture >= 3) << 4 | clampi(roundi(float(p.kink[5]) / 1.4 * 31.0), 1, 31) << 5 | (int(p.kink[4]) & 255) << 10 \
		| clampi(roundi((float(p.kink[1]) / half * 0.5 + 0.5) * 63.0), 0, 63) << 18


## The host says that this bone is broken, or whole again: bent where it is bent there, and the first time it is seen and heard to go.
func _bone(f: Fighter, p: VoxelPart, flags: int) -> void:
	var is_ := (flags & 4) != 0
	var bend := (flags >> 5) & 31
	var level := (3 if flags & 16 else 2) if is_ and bend > 0 else (2 if is_ else mini(p.fracture, 1))
	if is_ == p.fractured and (not is_ or level <= p.fracture):
		return
	var fresh := is_ and not p.fractured
	p.fractured = is_
	p.fracture = level
	if not is_:
		p.set_kink(Vector3.ZERO, 0.0, 0)
		p.remove_meta("open_break")
		return
	if bend == 0 or p.severed or p.missing:
		return
	var at := Vector3.ZERO
	var ax: int = p._root_axis()[0]
	at[ax] = (float((flags >> 18) & 63) / 63.0 - 0.5) * 2.0 * p.half_ext[ax]
	p.set_kink(at, float(bend) / 31.0 * 1.4, (flags >> 10) & 255)
	if level == 3 and f.can_break_open(p):
		p.set_meta("open_break", true)
		p.show_bone(at)
	if fresh and (String(p.part_name).begins_with("shin") or String(p.part_name).begins_with("thigh")):
		BrokenLeg.show(f, p)


func _parts(f: Fighter, a: PackedFloat32Array, scars: PackedInt32Array) -> void:
	var cuts := {}
	for code in scars:
		var i := code >> 24
		if not cuts.has(i):
			cuts[i] = []
		cuts[i].append(code & 0xffffff)
	for i in f.parts.size():
		var p: VoxelPart = f.parts[i]
		if not is_instance_valid(p):
			continue
		var j := i * STRIDE
		var flags := int(a[j + 7])
		p.visible = (flags & 8) == 0
		var q := Quaternion(a[j + 3], a[j + 4], a[j + 5], a[j + 6])
		if q.length_squared() < 0.001:
			continue
		p.global_transform = Transform3D(Basis(q.normalized()), Vector3(a[j], a[j + 1], a[j + 2]))
		p.severed = (flags & 1) != 0
		p.missing = (flags & 2) != 0
		_bone(f, p, flags)
		p.hp = a[j + 9]
		if cuts.has(i):
			# A previous count may include wounds not yet painted. Restore the
			# actual mesh count before remove_voxels updates the collision shape.
			p.alive_count = p.alive.size() - p.dead_voxels().size()
			var fresh := PackedInt32Array(cuts[i].filter(func(v: int) -> bool: return v < p.alive.size() and p.alive[v]))
			p.remove_voxels(cuts[i], true, false)
			ClothLayer.open_over(f, p, fresh)
		# A large wound can take several packets to paint. The verdict and
		# HUD use the exact count immediately, even after a lost packet.
		p.alive_count = int(a[j + 8])


func _trace(ci: CasterInput, line: Array) -> void:
	if ci.drawing and (line.is_empty() or ci.strokes_begun != line[0]):
		if is_instance_valid(ci.trace):
			ci.trace.release()
		ci.cut_hold(ci.hold_k, ci.pen)
		ci.set_hold(-1.0)
		ci.drawing = false
		ci.trace = null
		ci.stroke = null
	if line.is_empty():
		return
	if not ci.drawing:
		ci.drawing = true
		ci.strokes_begun = line[0]
		ci.lock_point = line[1]
		ci.stroke = Stroke.new()
		ci.stroke.screen_size = line[2]
		ci.stroke.crosshair = ci.stroke.screen_size * 0.5
		ci.stroke.hand = line[6]
		ci.trace = WandTrace.start(ci.wizard, ci.lock_point, ci.stroke)
		ci.last_trace = ci.trace
	# This stroke is presentation only. Keep its arrays paired so a round
	# transition can still use CasterInput.cancel("round") safely.
	ci.stroke.points = line[3]
	ci.stroke.times.resize(ci.stroke.size())
	for i in ci.stroke.size():
		ci.stroke.times[i] = float(line[7]) * i / maxi(1, ci.stroke.size() - 1)
	ci.trace.replace_samples(ci.stroke.points)
	ci.trace.set_part_gradient(0, line[4], line[5])
	ci.set_hold(line[8])


func _charge(cs: Caster, orb: Array) -> void:
	if cs.charge != null:
		if not orb.is_empty() and is_equal_approx(cs.charge.t0, float(orb[0])):
			return
		cs._end_charge()
	if orb.is_empty():
		return
	var ev := CastEvent.new()
	ev.caster = cs.wizard
	ev.slot = cs.wizard.slot
	var spec := SpellSpec.new()
	ev.spec = spec
	ev.hand = orb[1]
	spec.subject = orb[2]
	spec.form = orb[3]
	spec.payload = orb[4]
	spec.size_class = orb[5]
	spec.radius_m = orb[6]
	spec.speed_mps = orb[7]
	spec.arc = orb[8]
	spec.color = orb[9]
	spec.charge = orb[10]
	spec.polarity = orb[11]
	spec.copies = orb[12]
	cs._charge(ev)
	cs.charge.t0 = orb[0]
	ev.charged_at = orb[0]
