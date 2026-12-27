extends RefCounted
## Chapter 3 in the Observatory. Every cooldown, lock and phase transition
## follows the encounter's simulation clock. The older Courtyard trial and
## its Master variant keep their own single-break puzzle in boss_ai.gd.
const TABLE := "res://data/creatures/bestiary/devouring_cloud.json"
const Ground := preload("res://scripts/creatures/boss_ground.gd")
const Beats := preload("res://scripts/creatures/boss_beats.gd")
const Life := preload("res://scripts/creatures/boss_life.gd")
const Acts := preload("res://scripts/creatures/storm_acts.gd")
const CloudArt := preload("res://scripts/creatures/storm_sky.gd")
const THUNDER_CADENCE := 0.85 # boss.phases.thunderhead
const VAPOUR_LEFT := 0.60 # anim.states.phase_change
const HAIL := ["earth", "metal", "blades", "nature", "life", "necromancy"]
const COOL := Color("c8e0f0")
const FLIGHT_GRACE := 0.6 # allow the last aimed Bolt to cross the arena
# docs/bestiary/devouring_cloud.md §5, Gravity and Levitation.
const HEAVY_HEIGHT := 2.5
const LIFT := 2.0
const HEAVY_FORCE := 1.3
static var _cfg := {}


static func _read(row: Dictionary) -> Dictionary:
	var out := {}
	for key in row:
		var item: Variant = row[key]
		if item is Dictionary:
			out[key] = item.value if item.has("value") else _read(item)
	return out


static func enter(a: Creature) -> void:
	if _cfg.is_empty():
		_cfg = _read(JSON.parse_string(FileAccess.get_file_as_string(TABLE)))
	var hard: bool = a.director.activity == "expert"
	var m := a.memory
	m.merge({"storm": true, "hard": hard, "breaks": 0, "break_goal": int(_cfg.boss.breaks[3 if hard else 2]),
		"stage": 0, "fast_s": float(_cfg.mechanic.fast_s), "fed": a.age, "charges": 0,
		"hungry": false, "cool_until": 0.0, "recover_until": 0.0, "storm_move": "",
		"inhale_until": 0.0, "seen_orb": -1.0, "bent": Vector3.ZERO,
		"sparks": [], "hail": [], "wind": 0.0, "last_move": "", "ready": {},
		"phase_s": float(_cfg.anim.states.phase_change.dur_s), "frozen_until": 0.0,
		"chain_left": 0, "chain_next": 0.0, "chain_until": 0.0,
		"altitude":"","altitude_until":0.0,"heavy_rain":false,
		"base": a.home, "storm_scale": 1.0, "cell": 0, "released_at": -1.0}, true)
	a.next_attack = a.age + float(_cfg.attacks.storm_bolt.telegraph_s)
	Beats.start(a)
	m.fast_s = float(Ground.cfg("devouring_cloud").fast_s[0])
	if not a.director.yard.headless:
		CloudArt.enter(a)


static func _lane_busy(a: Creature) -> bool:
	var d = a.director
	return d.challenge != null and d.challenge.phase in ["tell", "fire"]


static func _cells(a: Creature) -> Array[Creature]:
	var group: Array[Creature] = []
	for other: Creature in a.director.active:
		if other.alive and other.memory.has("storm"):
			group.append(other)
	return group


static func _clear_charges(m: Dictionary) -> void:
	m.sparks.clear()
	m.charges = 0


static func _interrupt(a: Creature) -> void:
	a.telegraph = 0.0
	a.memory.storm_move = ""
	a.memory.inhale_until = 0.0
	a.memory.seen_orb = -1.0
	a.memory.bent = Vector3.ZERO
	a.memory.chain_left = 0
	a.memory.chain_until = 0.0
	a.memory.heavy_rain = false


static func _phase(a: Creature, count: int, stage: int, slot: int, at: Vector3) -> void:
	var m := a.memory
	_interrupt(a)
	_clear_charges(m)
	m.hail.clear()
	m.ready.clear()
	m.breaks = count
	m.stage = stage
	m.cell = slot
	m.hungry = false
	m.altitude = ""
	m.altitude_until = 0.0
	m.frozen_until = 0.0
	m.cool_until = 0.0
	m.fast_s = float(Ground.cfg("devouring_cloud").fast_s[1])
	Ground.of(a).end("hail_wall")
	m.recover_until = a.age + float(m.phase_s)
	m.fed = m.recover_until
	m.last_move = ""
	m.turn = 0
	a.next_attack = m.recover_until + (float(a.cfg.interval) * THUNDER_CADENCE * 0.5 if slot > 0 else 0.0)
	a.home = at
	if stage == 2:
		# Split the remaining mass, not just the artwork. Each cell is
		# independently traced and pushed. Their meals are shared.
		a.set_pose(Transform3D(a.torso.global_basis, at))
		for part: Creature.Core in a.parts:
			part.mass *= 0.5
			part.material_kg *= 0.5
			part.linear_velocity = Vector3.ZERO
		a.body_mass = a.total_mass()
		a.cfg.mass = a.body_mass
	a.director.flash(a.pos(), COOL, 1.25)


static func _break(a: Creature, at: Vector3) -> void:
	var d = a.director
	var m := a.memory
	var count := int(m.breaks) + 1
	d.flash(at, Color.WHITE, 1.3)
	if not d.yard.headless:
		CloudArt.burst(a)
	if count >= m.break_goal:
		m.breaks = count
		d.defeat(a)
		return
	if count == 1:
		var low := a.home
		low.y = float(_cfg.boss.thunderhead_lift_m)
		# The lower thunderhead crosses the floor while it re-forms.
		_phase(a, count, 1, 0, low)
	elif count == 2:
		# Split across the shooting lane. Neither half screens the other.
		var center: Vector3 = m.base
		center.y = float(_cfg.boss.thunderhead_lift_m)
		var wing := Vector3.BACK * float(a.cfg.radius)
		var twin: Creature = d.spawn(a.cid, center + wing)
		if twin == null:
			# No actor slot: keep the advertised number of openings.
			_phase(a, count, 1, 0, center)
			return
		twin.age = a.age
		twin.memory.resolved = m.resolved.duplicate()
		twin.memory.break_goal = m.break_goal
		twin.memory.beat = m.beat
		twin.memory.plain = m.get("plain",false)
		_phase(a, count, 2, -1, center - wing)
		_phase(twin, count, 2, 1, center + wing)
	else:
		# The defeated twin leaves no extra reward, and a single spell
		# cannot finish two cells or two phases.
		for cell: Creature in _cells(a):
			if cell != a:
				cell.memory.breaks = count
				cell.memory.resolved.append(a.last_spell_id)
				d.defeat(a, false)
				if Acts.on(cell):
					_phase(cell,count,1,0,cell.home)   # (in the story what is left gathers itself once more)
				return
		_phase(a, count, 1, 0, a.home)


## The eye of the storm. While it starves, hail falls all round it and leaves a calm place under its heart: the only place
## the hail does not reach, and the only one a spell gets out of.
static func _open_eye(a: Creature) -> void:
	if not is_finite(a.next_attack) or a.memory.stage == 2 or a.director.activity not in ["","expert"]:   # (no hail in a lesson)
		return
	var row: Dictionary = Ground.cfg("devouring_cloud").eye
	Ground.of(a).cancel()
	a.memory.eye = Ground._flat(a.pos())
	# The farther he stands from the calm, the longer the hail holds off: a walk reaches it.
	var gap: float = maxf(0.0,Ground._flat(a.director.player()).distance_to(a.memory.eye)-float(row.r0)*0.6)
	var wait: float = maxf(0.0,Ground.walk_s(a.director,gap)+0.3-float(row.tell))
	var h: Dictionary = Ground.of(a).open(row,{"at":a.memory.eye,"cue":"weakness","wait":minf(wait,float(Ground.cfg("devouring_cloud").eye_wait_s))})
	Life.of(a).now("eye",float(h.tell))


static func _walled(a: Creature) -> bool:
	var wall: Dictionary = Ground.of(a).find("hail_wall")
	if wall.is_empty():
		return false
	var ev: CastEvent = a.director.projectiles.event_for(a.last_spell_id)
	var from: Vector3 = ev.tip if ev != null else a.director.player()
	return Ground._flat(from).distance_to(wall.at) > float(wall.r0)+float(Ground.cfg("devouring_cloud").eye_edge_m)


## The eye drifts once the storm has been broken: he has to walk with it while he draws.
static func _drift(a: Creature, dt: float) -> void:
	var wall: Dictionary = Ground.of(a).find("hail_wall")
	if wall.is_empty():
		return
	if a.memory.stage > 0 and wall.phase == "live":
		var row: Dictionary = Ground.cfg("devouring_cloud")
		var goal := Vector3(-signf(a.memory.eye.x+0.01)*0.1,0.0,0.0) if wall.has("turned") else Vector3(-float(row.drift_to_m),0.0,float(row.drift_to_m)*(1.0 if a.serial%2 else -1.0))
		if a.memory.eye.distance_to(goal) < 0.3:
			wall.turned = true
		a.memory.eye = (a.memory.eye as Vector3).move_toward(goal,float(row.drift_mps)*dt)
	wall.at = a.memory.eye


static func _capture(a: Creature, school: String, form: String) -> void:
	var m := a.memory
	if form != "bolt" or school not in HAIL or m.hail.size() >= int(_cfg.attacks.storm_bolt.charge_cap):
		return
	var ev: CastEvent = a.director.projectiles.event_for(a.last_spell_id)
	var spec: SpellSpec = ev.spec if ev != null else null
	var tier := spec.size_class if spec else RecognitionResult.Size.MEDIUM
	var kg := spec.mass_kg if spec and spec.mass_kg > 0.0 else float(Tuning.arr("spell.size_mass")[tier])
	m.hail.append({"school":school, "kg":kg, "size":tier, "ready":a.age + float(_cfg.attacks.hail_return.orbit_s)})


static func altitude(a: Creature) -> String:
	return a.memory.altitude if a.age<a.memory.altitude_until else ""


static func steers(spec: SpellSpec) -> bool:
	return spec!=null and spec.subject in ["gravity","levitation"] and spec.form=="bolt" \
		and spec.payload=="" and spec.copies==1 and not spec.backfire and spec.quality==RecognitionResult.Quality.CLEAN


## Meals are shared. The weight belongs only to the body actually hit.
## A second identical shot still feeds the cloud but cannot stack time.
static func _weigh(a: Creature, school: String) -> void:
	var m := a.memory
	if altitude(a)==school:
		return
	var ev: CastEvent = a.director.projectiles.event_for(a.last_spell_id)
	if ev==null or ev.caster!=a.director.wizard or ev.mana_before<=ev.mana_after \
			or not steers(ev.spec) or ev.spec.subject!=school:
		return
	m.altitude = school
	m.altitude_until = a.age+float(_cfg.schools.gravity.heavy_s if school=="gravity" else _cfg.schools.levitation.lift_s)
	if school=="levitation" and m.storm_move=="downdraft":
		# A rising curtain breaks up. Spend the move's normal recovery
		# and cooldown instead of exchanging it for instant lightning.
		var gust: Dictionary = _cfg.attacks.downdraft
		_interrupt(a)
		m.last_move = "downdraft"
		m.turn += 1
		m.ready.downdraft = a.age+float(gust.cooldown_s)
		m.released_at = a.age
		a.next_attack = maxf(a.next_attack,a.age+float(gust.recover_s))
		a.director.flash(a.pos(),CloudArt.LILAC,0.74)


static func hit(a: Creature, school: String, form: String, at: Vector3, payload: String) -> void:
	var m := a.memory
	var d = a.director
	if a.age < m.recover_until:
		return
	var steam := ("fire" == school and "water" == payload) or ("water" == school and "fire" == payload)
	if Acts.hit(a,school,payload,steam,m.hungry and _walled(a),at):
		return
	if steam and m.hungry:
		if _walled(a):
			# The hail takes it: only he who stands in the eye of the storm can reach its heart.
			d.flash(at,COOL,0.9)
			d.cue(a,"hit")
			return
		_break(a, at)
		return
	var ice := school == "ice" or payload == "ice"
	var extra := steam or "lightning" in [school,payload]
	for cell: Creature in _cells(a):
		var state := cell.memory
		if cell != a and a.last_spell_id > 0:
			# A wide impact on both is still one meal.
			state.resolved.append(a.last_spell_id)
			if state.resolved.size() > 32:
				state.resolved.pop_front()
		if ice:
			if not state.sparks.is_empty():
				state.sparks.pop_back()
			state.charges = state.sparks.size()
			state.frozen_until = cell.age + float(_cfg.schools.ice.freeze_s)
			if state.storm_move == "chain_storm":
				# Remove a node before discharge to ground all three arcs.
				_interrupt(cell)
				cell.next_attack = cell.age + float(_cfg.attacks.chain_storm.recover_s)
			continue
		state.hungry = false
		state.fed = cell.age
		for i in (int(_cfg.mechanic.lightning_feed) if extra else 1):
			if state.sparks.size() < int(_cfg.attacks.storm_bolt.charge_cap):
				state.sparks.append(school if i == 0 or payload == "" else payload)
		state.charges = state.sparks.size()
		# Two quick Lightning hits can fill the last node during a
		# single-bolt tell. Always restart the longer warning in full.
		if state.storm_move == "storm_bolt" and _chain_ready(cell):
			_warn(cell,"chain_storm")
		# Feeding can start a ready attack, never bypass its cooldown.
		var ready := float(state.ready.get("storm_bolt", cell.age))
		cell.next_attack = minf(cell.next_attack, maxf(cell.age,ready))
	if not ice:
		_capture(a, school, form)
		if school in ["gravity","levitation"] and form=="bolt" and payload=="":
			_weigh(a,school)
	d.flash(at, COOL if ice else Wizard.school_color(school), 0.65)


static func _move(a: Creature, dt: float) -> void:
	var m := a.memory
	var goal := a.home
	var player: Vector3 = a.director.player()
	var speed := float(_cfg.motion.drift_mps if m.stage == 0 else _cfg.motion.thunderhead_mps)
	var away := (a.pos() - player).slide(Vector3.UP)
	var keep := float(_cfg.mechanic.hungry_keep_m)
	if m.hungry:
		# Stop drifting sideways while a student draws the chain.
		goal = a.pos()
		if not Ground.of(a).find("hail_wall").is_empty():
			goal = m.eye
		elif away.length() < keep:
			goal = player + (away.normalized() if away.length() > 0.01 else Vector3.RIGHT) * keep
		goal.y = float(_cfg.motion.hungry_lift_m)
	elif m.storm_move == "downdraft":
		goal = m.target
		goal.y = float(_cfg.motion.stoop_m)
	elif m.stage == 1:
		goal = player + away.normalized() * keep
		goal.y = float(_cfg.boss.thunderhead_lift_m)
	else:
		goal.y += float(_cfg.motion.bob_m) * sin(a.age)
	goal = Acts.place(a,goal)
	if Acts.sunk(a):
		speed = float(Acts.cfg().sink_mps)
	var mode := altitude(a)
	if mode!="":
		# Let the normal force-limited drive lower or lift the entire rig.
		# A distant lateral target must not swallow the vertical command.
		var height := HEAVY_HEIGHT if mode=="gravity" else a.home.y+LIFT
		var travel := (goal-a.pos()).slide(Vector3.UP).limit_length(0.48)
		goal = a.pos()+travel
		goal.y = height
	a.seek(goal, speed, dt)


static func _open(a: Creature) -> void:
	var m := a.memory
	_interrupt(a)
	m.hungry = true
	m.open_at = a.age
	m.half = false
	m.cool_until = a.age + float(a.cfg.interval) * (1.0 if m.hard else 2.0)
	m.cool_cap = m.cool_until + float(a.cfg.interval)
	_clear_charges(m)
	m.hail.clear()
	a.director.flash(a.pos(), COOL, 1.0)
	Acts.opened(a)
	_open_eye(a)


static func on_release(a: Creature, shot: CastEvent) -> void:
	var m := a.memory
	if not m.hungry or shot == null or shot.spec == null:
		return
	var spec := shot.spec
	if spec.form == "bolt" and spec.subject in ["fire", "water"] and spec.payload in ["fire", "water"] and spec.subject != spec.payload:
		var flight := shot.tip.distance_to(a.pos()) / maxf(1.0, spec.speed_mps)
		m.cool_until = maxf(m.cool_until, minf(m.cool_cap + FLIGHT_GRACE, a.age + maxf(FLIGHT_GRACE, flight)))


static func _warn(a: Creature, move: String) -> void:
	var m := a.memory
	var attack: Dictionary = _cfg.attacks[move]
	var factor := float(_cfg.ai.tiers.hard.telegraph_k if m.hard else _cfg.ai.tiers.trials.telegraph_k)
	m.storm_move = move
	m.wind = float(attack.telegraph_s) * factor
	# Commit the force along with the area. A late X never strengthens
	# rain already in flight, and the full warning must fit the effect.
	var gust_time := maxf(0.7,float(m.wind))
	m.heavy_rain = move=="downdraft" and altitude(a)=="gravity" and a.age+gust_time<m.altitude_until
	if m.heavy_rain:
		m.wind = gust_time
	if move == "chain_storm":
		m.wind = maxf(float(m.wind),float(attack.aim.lock_s))
	m.target = a.director.player()
	a.director.warn(a, m.wind)


# The spell still belongs to the wizard. This function only changes the
# travelling Bolt's initial direction and the preview of that direction.
# Never compound the bend for two cells or interfere with any open eye.
static func bend(actors: Array, tip: Vector3, aim: Vector3) -> Vector3:
	if aim.is_zero_approx():
		return aim
	var closest: Creature = null
	var best := INF
	for a: Creature in actors:
		if not is_instance_valid(a) or not a.alive or not a.memory.has("storm"):
			continue
		if a.memory.hungry:
			return aim
		if not _inhaling(a):
			continue
		var gap := tip.distance_to(a.pos())
		if gap < best and gap <= float(_cfg.attacks.inhale.range_m[1]) and _clear(a, tip):
			closest = a
			best = gap
	if closest == null or best <= 0.001:
		return aim
	var toward := tip.direction_to(closest.pos())
	var normal := aim.cross(toward)
	var angle := minf(aim.angle_to(toward), deg_to_rad(float(_cfg.attacks.inhale.bend_deg)))
	if normal.is_zero_approx():
		normal = aim.cross(Vector3.RIGHT if absf(aim.normalized().y) > 0.95 else Vector3.UP)
	return aim.rotated(normal.normalized(), angle)


static func _clear(a: Creature, point: Vector3) -> bool:
	var center := a.pos()
	center.y = point.y
	return a.director.projectiles._ray(point, center).is_empty()


static func _inhaling(a: Creature) -> bool:
	var m := a.memory
	return not m.hungry and a.age < m.inhale_until and a.age >= m.recover_until and a.age < float(m.fed) + float(m.fast_s)


static func _wind(a: Creature, dt: float) -> void:
	var m := a.memory
	var d = a.director
	m.bent = Vector3.ZERO
	var charged: bool = d.yard.caster.charged()
	if not charged or m.hungry or a.age < m.recover_until:
		m.seen_orb = -1.0
	elif m.seen_orb < 0.0:
		m.seen_orb = a.age
	if not _inhaling(a):
		return
	for other in _cells(a):
		if other.memory.hungry:
			m.inhale_until = 0.0
			return
	var move: Dictionary = _cfg.attacks.inhale
	var reach := float(move.range_m[1])
	var player: Vector3 = d.player()
	var delta := (a.pos() - player).slide(Vector3.UP)
	if delta.length() <= reach and _clear(a,player):
		var change := delta.normalized() * float(move.pull_mps2) * dt
		for part: VoxelPart in d.wizard.f.parts:
			if is_instance_valid(part) and not part.freeze and not part.severed and not part.missing:
				part.apply_central_impulse(change * part.mass)
		if charged and not d.yard.headless and a.age >= m.next_sky:
			var tip: Vector3 = d.hand()
			var direction := tip.direction_to(d.caster.aim_at().point)
			m.bent = bend(d.active,tip,direction)
	for piece in Breakable.pieces:
		if not is_instance_valid(piece) or piece.freeze or not d.yard.is_ancestor_of(piece):
			continue
		var offset: Vector3 = a.pos() - piece.global_position
		if offset.length() <= reach:
			piece.apply_central_impulse(offset.normalized() * float(move.pull_mps2) * piece.mass * dt)


static func _can_inhale(a: Creature, distance: float) -> bool:
	var m := a.memory
	var attack: Dictionary = _cfg.attacks.inhale
	if m.charges > 0 or m.seen_orb < 0.0 or a.age < float(m.ready.get("inhale", 0.0)):
		return false
	if distance > float(attack.range_m[1]) or a.pos().distance_to(a.director.hand()) > float(attack.range_m[1]):
		return false
	var delay := float(_cfg.ai.tiers.hard.read_delay_s if m.hard else _cfg.ai.tiers.normal.read_delay_s)
	if a.age - float(m.seen_orb) < delay or not _clear(a,a.director.player()):
		return false
	var factor := float(_cfg.ai.tiers.hard.telegraph_k if m.hard else _cfg.ai.tiers.trials.telegraph_k)
	return a.age + float(attack.telegraph_s) * factor < float(m.fed) + float(m.fast_s)


static func _chain_ready(a: Creature) -> bool:
	var m := a.memory
	if not m.hard or m.stage < 1 or m.charges < int(_cfg.attacks.storm_bolt.charge_cap):
		return false
	return a.age >= float(m.ready.get("chain_storm",0.0)) and \
			a.pos().distance_to(a.director.player()) <= float(_cfg.attacks.chain_storm.range_m[1])


static func _chain_shot(a: Creature) -> void:
	var m := a.memory
	var move: Dictionary = _cfg.attacks.chain_storm
	var belly := a.pos() - Vector3.UP * float(m.storm_scale)
	a.director.shoot_from(a,belly,"lightning",m.target,float(move.power))
	m.chain_left -= 1
	m.chain_next += float(move.gap_s)


static func _choose(a: Creature) -> void:
	var m := a.memory
	var d = a.director
	if _lane_busy(a) or _inhaling(a):
		return
	if m.stage == 2:
		# A shared meal never gives two simultaneous volleys. Even the
		# second cell's earliest warning waits for the first to recover.
		for twin in _cells(a):
			if twin == a:
				continue
			if twin.telegraph > 0.0 or _inhaling(twin) or twin.memory.hungry or twin.age - float(twin.memory.released_at) < float(_cfg.attacks.storm_bolt.recover_s):
				return
	var player: Vector3 = d.player()
	var distance := (player - a.pos()).slide(Vector3.UP).length()
	if _chain_ready(a):
		_warn(a,"chain_storm")
		return
	if not m.hail.is_empty() and a.age >= float(m.hail[0].ready) and a.age >= float(m.ready.get("hail_return", 0.0)):
		_warn(a, "hail_return")
		return
	if a.age < a.next_attack:
		return
	if _can_inhale(a, distance):
		_warn(a, "inhale")
		return
	var mode := altitude(a)
	var heavy: bool = mode=="gravity" and m.stage!=2 and a.age+0.80<m.altitude_until
	var ordinary: bool = m.stage == 1 and m.turn % 2 == 0 and m.charges == 0
	# (In the parts of the story fight its water comes down in marked lanes: the unmarked fall of it breaks his legs.)
	if not Acts.on(a) and (heavy or ordinary) and mode!="levitation" and a.age >= float(m.ready.get("downdraft",0.0)):
		var span := float(_cfg.attacks.downdraft.range_m[1])
		if distance <= span:
			_warn(a, "downdraft")
			return
		if ordinary and a.age - float(m.fed) < float(_cfg.attacks.downdraft.telegraph_s):
			return
	if a.age >= float(m.ready.get("storm_bolt", 0.0)):
		_warn(a, "storm_bolt")


static func tick(a: Creature, dt: float) -> void:
	var d = a.director
	var m := a.memory
	var factor := (float(_cfg.look.hungry_scale) if m.hungry else 1.0 + float(_cfg.look.scale_per_charge) * int(m.charges))
	if m.stage != 0:
		factor *= pow(VAPOUR_LEFT * (0.5 if m.stage == 2 else 1.0), 1.0 / 3.0)
	Acts.step(a,dt)
	m.storm_scale = factor*Acts.swell(a)
	_drift(a, dt)
	_move(a, dt)
	_wind(a, dt)
	if not m.hungry and a.age >= m.recover_until and m.storm_move == "" and not _inhaling(a) and (m.stage < 2 or Acts.on(a) and m.cell == -1):
		Beats.press(a,Acts.act(a) if Acts.on(a) else int(m.stage),false,[],Ground._flat(a.pos()))
	if not d.yard.headless:
		CloudArt.draw(a)
	if a.age < m.recover_until:
		return
	if a.age < m.chain_until:
		if m.chain_left > 0 and a.age + 0.00001 >= m.chain_next:
			_chain_shot(a)
		return
	if m.hungry:
		# Do not shut the eye on the pen or the charged orb. A student
		# holding forever cannot keep a whole encounter on pause.
		if d.drawing() or d.yard.caster.charged():
			m.cool_until = maxf(m.cool_until, minf(m.cool_cap, a.age + FLIGHT_GRACE))
		if a.age < m.cool_until or _lane_busy(a):
			return
		m.hungry = false
		m.fed = a.age
		Acts.shut(a)
		a.next_attack = a.age
		Ground.of(a).end("hail_wall")
	if a.telegraph > 0.0:
		var move: Dictionary = _cfg.attacks[m.storm_move]
		var lock := float(move.aim.get("lock_s", 0.0))
		if m.storm_move == "storm_bolt" and d.has_effect("storm_wet"):
			lock = float(move.aim.lock_wet_s)
		if m.storm_move not in ["downdraft","chain_storm"] and a.telegraph > lock:
			m.target = d.player()
		return
	if m.storm_move != "":
		_interrupt(a)
	if a.age - float(m.fed) >= float(m.fast_s):
		_open(a)
		return
	_choose(a)


static func _hail(a: Creature, source: Vector3) -> void:
	var m := a.memory
	if m.hail.is_empty():
		return
	var item: Dictionary = m.hail.pop_front()
	var spec := SpellSpec.new()
	spec.subject = item.school
	spec.payload = "ice"
	spec.form = "bolt"
	spec.speed_mps = float(_cfg.attacks.hail_return.return_mps)
	spec.size_class = int(item.size)
	spec.mass_kg = float(item.kg) * float(_cfg.attacks.hail_return.hail_k)
	spec.damage_kind = "cut" if item.school == "blades" else "blunt"
	spec.power = spec.speed_mps * spec.mass_kg / float(a.director._balance.enemy_impulse)
	spec.radius_m = float(Tuning.f("spell.radius_m.bolt"))
	spec.heat = -0.5
	var returning := CastEvent.new()
	returning.spec = spec
	a.director.projectiles.replay(a, returning, m.target, source)


static func _rain(a: Creature) -> void:
	var d = a.director
	var target: Vector3 = a.memory.target
	var p: Vector3 = d.player()
	var gust: Dictionary = _cfg.attacks.downdraft
	var radius := float(gust.push.radius_m)
	var center := Vector3(target.x, 0.0, target.z)
	d.flash(center, COOL, radius)
	if (p - target).slide(Vector3.UP).length() >= radius:
		return
	var overhead := Vector3(p.x, float(_cfg.motion.lift_m), p.z)
	if not d.projectiles._ray(overhead, p).is_empty():
		return
	var force := float(gust.push.J_Ns)
	if a.memory.heavy_rain:
		force *= HEAVY_FORCE
	if d.warded():
		force *= 0.5
	else:
		d.disrupt("storm_wet", float(gust.wet_s))
	var hit := HitEvent.new()
	hit.set_meta(&"attacking_creature", a.get_instance_id())
	hit.kind = "push"
	hit.school = "water"
	hit.point = center
	hit.normal = Vector3.UP
	hit.radius_m = radius
	hit.mass_kg = 1.0
	hit.velocity = Vector3.DOWN * force
	hit.wet = 1.0
	hit.time = d.clock
	hit.can_sever = false
	d.yard.hits.push_area(hit, d.wizard.f)


static func fire(a: Creature) -> void:
	var m := a.memory
	var d = a.director
	var move: String = m.storm_move
	if move == "":
		return
	var shot: Dictionary = _cfg.attacks[move]
	var belly := a.pos() - Vector3.UP * float(m.storm_scale)
	match move:
		"inhale":
			# Starvation always wins, even on the last frame of the tell.
			if not m.hungry and a.age < float(m.fed) + float(m.fast_s):
				m.inhale_until = minf(a.age + float(shot.active_s), float(m.fed) + float(m.fast_s))
		"hail_return":
			_hail(a, belly)
		"downdraft":
			_rain(a)
		"chain_storm":
			# The two cells share a charge pool. One volley consumes it
			# once and leaves both cells quiet for the same recovery.
			for cell: Creature in _cells(a):
				_clear_charges(cell.memory)
				cell.memory.chain_until = cell.age + float(shot.active_s) + float(shot.recover_s)
				cell.memory.ready.chain_storm = cell.age + float(shot.cooldown_s)
			m.chain_left = int(shot.bolts)
			m.chain_next = a.age
			_chain_shot(a)
		"storm_bolt":
			var power := 1.0 + int(m.charges) * float(shot.per_charge)
			if d.has_effect("storm_wet"):
				power *= float(_cfg.attacks.downdraft.wet_lightning_k)
			d.shoot_from(a, belly, "lightning", m.target, power)
			_clear_charges(m)
	m.last_move = move
	m.ready[move] = a.age + float(shot.cooldown_s)
	m.released_at = a.age
	m.turn += 1
	m.heavy_rain = false
	a.next_attack = a.age + float(a.cfg.interval) * (THUNDER_CADENCE if m.stage > 0 else 1.0)
	m.storm_move = ""
