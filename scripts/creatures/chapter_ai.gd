extends RefCounted
## Chapter 1. Release snapshots freeze the point of attack, never the victim.
## All timers are physics time. Actor order and serial choose partners and jinks.

const INK := "ink_drops"
const CRANE := "foldling_crane"
const FROG := "foldling_frog"
const BOX := "foldling_box"
const SHEET := "foldling_sheet"
const GOLD := Color("ead9a0")
const DARK := Color("2c3a78")
const GRAVITY := 9.81 # project.godot
const REACH := 0.6 # combined contact allowance for wing/foreleg and wizard
const ROLL_M := 1.2 # DESIGN: קיפולית, קריאת הסמל
const FIRE_M := 4.0 # DESIGN: קיפולית, טווח החרוט
static var _specs: Dictionary = {}

# Strip documentation once, leaving the game's authored values and array order.
static func _read(table: Dictionary) -> Dictionary:
	var values: Dictionary = {}
	for k in table:
		var v: Variant = table[k]
		if v is Dictionary:
			values[k] = v.value if v.has("value") else _read(v)
	return values


static func enter(a: Creature) -> void:
	var key: String = INK if a.cid == INK else "folding"
	if not _specs.has(key):
		var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/creatures/%s.json" % key))
		_specs[key] = _read(raw)
	var s: Dictionary = _specs[key]
	var m: Dictionary = a.memory
	m.spec = s
	m.hop = 0.0
	m.target = Vector3.ZERO
	m.flying_until = 0.0
	if a.cid == INK:
		m.state = "pooled"
		m.partner = -1
		m.units = int(s.body.max_units) if a.model_id == "great_ink_drop" else 1
		m.merge_ready = 0.0
		m.resume = 0.0
		m.dilution = 1.0
		m.misses = 0
	else:
		m.state = a.model_id
		m.fold_target = ""
		m.fold_at = 0.0
		m.ready = 0.0
		m.wet = 0.0
		m.locked = 0.0
		m.burn_until = 0.0
		m.burn_step = 0.0
		m.reading = ""
		m.read_at = INF
		m.dodging = 0.0
		m.dives = 0
		m.hops = 0
		m.changes = 0
		m.knots = 0
		m.tear = 0.0
		m.hold = a.age + s.motion.box_hold_s
		m.previous_loss = a.lost_fraction()


static func tick(a: Creature, dt: float) -> void:
	if a.cid == INK:
		_ink(a, dt)
	else:
		_paper(a, dt)


static func _near(a: Creature, ready: bool) -> Creature:
	var m: Dictionary = a.memory
	var best: Creature = null
	var distance: float = m.spec.ai.merge_seek_m
	for b: Creature in a.director.active:
		if not is_instance_valid(b) or not b.alive or b == a or b.cid != INK:
			continue
		if not ready:
			if b.serial == m.partner and b.memory.partner == a.serial:
				return b
			continue
		if b.memory.state != "seek" or b.stagger > 0 or b.age < b.memory.merge_ready:
			continue
		if m.units + b.memory.units > m.spec.body.max_units:
			continue
		var gap: float = a.pos().distance_to(b.pos())
		if gap < distance:
			distance = gap
			best = b
	return best


static func _ink_size(a: Creature, units: int) -> void:
	a.memory.units = units
	var desired: String = "ink_drop" if units == 1 else "great_ink_drop"
	if a.model_id != desired:
		a.change_model(desired)
	a.torso.mass = units * a.memory.spec.body.unit_mass_kg


static func _regather(a: Creature) -> void:
	var m: Dictionary = a.memory
	m.state = "regather"
	m.partner = -1
	m.flying_until = 0.0
	m.resume = a.age + m.spec.attacks.leap_splash.regather_s[int(m.units > 1)]
	m.merge_ready = a.age + m.spec.ai.merge_cooldown_s
	a.telegraph = 0.0
	a.next_attack = maxf(a.next_attack, m.resume)


static func _gather(a: Creature, b: Creature) -> void:
	var s: Dictionary = a.memory.spec
	for item: Creature in [a, b]:
		item.memory.state = "gather"
		item.memory.partner = b.serial if item == a else a.serial
		item.memory.resume = item.age + s.ai.merge_telegraph_s + s.ai.merge_s
	a.director.flash((a.pos()+b.pos())*0.5, DARK, s.ai.merge_touch_m)


static func _ink(a: Creature, dt: float) -> void:
	var d = a.director
	var m: Dictionary = a.memory
	var s: Dictionary = m.spec
	var at: Vector3 = a.pos()
	var goal: Vector3 = d.hand()
	var dist: float = at.distance_to(goal)
	var pulled: bool = d.drawing() and dist < s.motion.light_pull_m
	var big: int = int(m.units > 1)
	var move: Dictionary = s.motion
	var spec: Dictionary = s.attacks.leap_splash
	match m.state:
		"pooled":
			if not pulled and dist > s.ai.wake_m:
				return
			m.state = "seek"
		"dried", "frozen", "regather":
			if a.age < m.resume:
				return
			if m.state == "dried":
				d.defeat(a)
				return
			m.state = "seek"
		"gather":
			var mate: Creature = _near(a, false)
			if mate == null or mate.pos().distance_to(at) > s.ai.merge_seek_m:
				_regather(a)
			elif a.age >= m.resume and a.serial < mate.serial:
				_ink_size(a, m.units + mate.memory.units)
				m.state = "seek"
				m.partner = -1
				d.defeat(mate, false)
				d.flash(at, GOLD)
			else:
				var draw_to: Vector3 = mate.pos()
				draw_to.y = 0.0
				a.seek(draw_to, a.cfg.speed, dt)
			return
		"coil":
			a.face(m.target, dt)
			return
		"leap":
			var wet: bool = dist <= float(spec.splash_radius_m[big]) + a.extent.x * 0.5
			if wet:
				# The wand itself can be in front of the shield even when the
				# drop came from behind. Keep the origin of the leap for facing.
				var origin: Vector3 = m.get("leap_from", at)
				var toward: Vector3 = origin.direction_to(d.player())
				if d.warded() and toward.dot(d.aim()) < 0.0:
					# The director owns Ward break, chip cost, push and recovery.
					var unit_cost: float = Tuning.arr("defense.ward_bolt_damage")[0]
					d.strike_at(origin, "water", float(spec.ward_cost[big])/unit_cost)
				else:
					d.disrupt("ink", Tuning.f("creature.ink.accuracy_s"), Tuning.f("creature.ink.accuracy_minus"))
				d.flash(at, DARK, spec.splash_radius_m[big])
				if m.units == 1:
					d.defeat(a)
					return
				_ink_size(a, m.units - int(spec.great_spend_units))
				_regather(a)
			elif a.age >= m.flying_until:
				if at.distance_to(d.player()) < REACH:
					d.strike(a, "water", 0.3)
				m.misses += 1
				if m.misses * spec.miss_splat_share > 1.0 - float(s.body.alive_min_share):
					d.defeat(a)
				else:
					_regather(a)
			return
	if a.age >= m.merge_ready:
		var other: Creature = _near(a, true)
		if other != null:
			if at.distance_to(other.pos()) <= s.ai.merge_touch_m:
				_gather(a, other)
				return
			goal = other.pos()
	if a.age >= a.next_attack and dist <= spec.range_m[big]:
		m.target = d.hand()
		m.state = "coil"
		d.warn(a, spec.telegraph_s[big])
		return
	goal.y = 0.0
	a.face(goal,dt)
	var speed: float = move.hop_len_m[big] / move.hop_period_s[big]
	a.seek(goal, speed * m.dilution * (float(move.light_pull_mult) if pulled else 1.0), dt)
	if a.age >= m.hop:
		m.hop = a.age + move.hop_period_s[big]
		a.kick(Vector3.UP * sqrt(2.0 * GRAVITY * move.hop_height_m[big]) * a.torso.mass)


static func _scatter(a: Creature) -> void:
	var s: Dictionary = a.memory.spec
	var pieces: int = mini(a.memory.units, int(s.schools.earth.split_pieces[1]))
	for i in range(1,pieces):
		var ray: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, TAU*i/pieces)
		var b: Creature = a.director.spawn(INK, a.pos()+ray*a.extent.x, "ink_drop")
		if b != null:
			_regather(b)
			b.kick((ray * float(s.schools.earth.fling_m[1]) + Vector3.UP) * b.torso.mass)
			a.memory.units -= 1
	_ink_size(a, a.memory.units)
	_regather(a)


static func _ink_hit(a: Creature, school: String, power: float) -> void:
	var m: Dictionary = a.memory
	var s: Dictionary = m.spec
	if m.state == "dried" or (m.state == "frozen" and school in ["earth","telekinesis"]):
		a.director.defeat(a)
		return
	if m.state == "gather":
		var mate: Creature = _near(a, false)
		if mate != null:
			_regather(mate)
	_regather(a)
	var tier: int = 2 if power >= 2.0 else 1 if power >= 1.4 else 0
	var remove: int = 1
	match school:
		"air":
			return
		"ice":
			m.state = "frozen"
			m.resume = a.age + s.schools.ice.thaw_s
			return
		"fire":
			remove = int(s.schools.fire.units[tier])
			if m.units <= remove:
				m.state = "dried"
				m.resume = a.age + s.schools.fire.crumble_s
				return
		"earth":
			if m.units > 1:
				_scatter(a)
				return
		"water":
			remove = roundi(s.schools.water.units[tier])
			m.dilution = maxf(0.5, float(m.dilution)-0.1)
	if m.units <= remove or a.lost_fraction() > 1.0-float(s.body.alive_min_share):
		a.director.defeat(a)
	else:
		_ink_size(a, m.units-remove)


static func _can_fold(a: Creature) -> bool:
	var m: Dictionary = a.memory
	return m.fold_target == "" and a.age >= m.ready and a.age >= m.wet and a.age >= m.locked


static func _shape(a: Creature, target: String) -> void:
	var m: Dictionary = a.memory
	var s: Dictionary = m.spec
	m.state = target
	m.fold_target = ""
	m.flying_until = 0.0
	a.telegraph = 0.0
	m.ready = a.age + s.folding.refold_cooldown_s
	m.dives = 0
	m.hops = 0
	m.hop = a.age
	m.changes += 1
	m.hold = a.age + (s.folding.sheet_refold_s if target == SHEET else s.motion.box_hold_s)
	if target == BOX:
		m.burn_until = minf(m.burn_until,a.age+s.schools.fire.box_choke_s)
	if a.model_id != target:
		a.change_model(target)
		m.previous_loss = a.lost_fraction()
	a.torso.gravity_scale = 0.0 if target == CRANE else 1.0
	a.director.flash(a.pos(), GOLD, a.extent.length()*0.5)


static func _fold(a: Creature, target: String) -> void:
	if target == a.model_id or not _can_fold(a):
		return
	var m: Dictionary = a.memory
	m.fold_target = target
	m.fold_at = a.age + m.spec.folding.fold_telegraph_s + m.spec.folding.fold_s
	a.telegraph = 0.0
	m.flying_until = 0.0
	a.director.flash(a.pos(), GOLD)


static func _paper(a: Creature, dt: float) -> void:
	var m: Dictionary = a.memory
	var s: Dictionary = m.spec
	var d = a.director
	var at: Vector3 = a.pos()
	var wizard: Vector3 = d.player()
	var dist: float = at.distance_to(wizard)
	if m.burn_until > a.age and a.age >= m.burn_step:
		var idx: int = [SHEET,CRANE,FROG,BOX].find(a.model_id)
		var spread: float = s.schools.fire.spread_mps[idx]
		# Each spreading front crosses one voxel of paper per step.
		m.burn_step = a.age + s.look.voxel_m / spread
		m.tear += s.look.voxel_m
		d.flash(at,Color("ff9a2e"),a.extent.y)
		a.chip(at, Vector3.UP, s.look.voxel_m, "fire")
		if m.tear >= 1.0 - float(s.body.alive_min_cells) or a.lost_fraction() >= 1.0 - float(s.body.alive_min_cells):
			d.defeat(a)
			return
	if m.locked > a.age:
		a.torso.gravity_scale = 1.0
		return
	if m.fold_target != "":
		if a.age >= m.fold_at:
			_shape(a,m.fold_target)
		return
	if m.flying_until > 0.0:
		var target: Vector3 = d.hand() if a.model_id == CRANE else wizard
		var touched: bool = at.distance_to(target) < REACH
		if touched and not d.warded():
			d.strike(a, "air", 0.45)
		if touched or a.age >= m.flying_until:
			m.flying_until = 0.0
			if a.model_id == CRANE and m.dives >= 2:
				_fold(a,FROG)
			elif a.model_id == FROG:
				_fold(a,BOX)
		else:
			a.seek(m.target, m.attack_speed, dt)
		return
	if a.telegraph > 0.0:
		a.face(m.target,dt)
		if a.model_id == CRANE:
			a.seek(Vector3(at.x,s.motion.crane_alt_m[1],at.z),s.motion.crane_mps,dt)
		return
	if m.dodging > a.age:
		return
	var school: String = d.live_school() if d.drawing() and dist <= s.folding.read_range_m else ""
	if m.reading != school:
		m.reading = school
		m.read_at = a.age + s.folding.read_delay_s if school != "" else INF
	var reading: bool = a.age >= m.read_at and _can_fold(a)
	var away: Vector3 = (at-wizard).slide(Vector3.UP).normalized()
	if reading and school == "fire" and dist < FIRE_M and a.model_id in [CRANE,FROG]:
		a.seek(at+away*FIRE_M, s.motion.crane_mps,dt)
		return
	var aim: Vector3 = d.aim()
	if reading and a.model_id == FROG and aim.dot((at-d.hand()).normalized()) > cos(deg_to_rad(s.folding.read_aim_deg)):
		_fold(a,BOX)
		return
	a.face(wizard,dt)
	match a.model_id:
		SHEET:
			if a.age >= m.hold:
				_fold(a,CRANE)
			a.seek(Vector3(at.x,a.extent.y*0.5,at.z),s.motion.sheet_fall_mps,dt)
		BOX:
			if a.age >= m.hold:
				_fold(a,CRANE)
			elif a.age >= m.wet:
				var snap: Dictionary = s.attacks.box_snap
				if dist < snap.range_m and a.age >= a.next_attack:
					m.target = wizard
					d.warn(a,snap.telegraph_s)
				else:
					a.seek(Vector3(wizard.x,0.0,wizard.z),a.extent.x/s.motion.box_tumble_s,dt)
		FROG:
			var leap: Dictionary = s.attacks.frog_pounce
			if m.hops >= 3 and a.age >= a.next_attack and dist <= leap.range_m:
				m.target = wizard
				d.warn(a,leap.telegraph_s)
			elif a.age >= m.hop:
				var jink: float = deg_to_rad(s.motion.frog_jink_deg) * sin(a.serial+m.hops)
				m.hop = a.age + s.motion.frog_hop_s
				m.hops += 1
				var step: float = s.motion.frog_hop_m[0] / s.motion.frog_hop_s
				if a.age < m.wet:
					step *= 0.5
				var velocity: Vector3 = -away.rotated(Vector3.UP,jink)*step + Vector3.UP*sqrt(2.0*GRAVITY*s.motion.frog_hop_m[1])
				a.kick((velocity-a.torso.linear_velocity)*a.torso.mass)
		CRANE:
			if a.age >= a.next_attack and dist <= float(s.ai.crane_circle_m[1]) + REACH:
				m.target = d.hand()
				d.warn(a,s.attacks.crane_dive.telegraph_s)
			else:
				var radius: float = s.ai.crane_circle_m[0]
				var target: Vector3 = wizard + away*radius + away.cross(Vector3.UP)*s.motion.crane_mps
				target.y = lerpf(s.motion.crane_alt_m[0],s.motion.crane_alt_m[1],0.5+0.5*sin(a.age))
				a.seek(target,s.motion.crane_mps,dt)


static func fire(a: Creature) -> void:
	var m: Dictionary = a.memory
	var s: Dictionary = m.spec
	var d = a.director
	a.next_attack = a.age+float(a.cfg.interval)
	var delta: Vector3 = m.target-a.pos()
	if a.cid == INK:
		var spec: Dictionary = s.attacks.leap_splash
		m.state = "leap"
		m.leap_from = a.pos()
		var t: float = maxf(0.1,delta.length()/spec.leap_mps)
		m.flying_until = a.age+t+spec.splash_radius_m[int(m.units>1)]/spec.leap_mps
		var velocity: Vector3 = delta/t + Vector3.UP*(GRAVITY*t*0.5)
		a.kick((velocity-a.torso.linear_velocity)*a.torso.mass)
	elif a.model_id == BOX:
		if a.pos().distance_to(d.player()) <= s.attacks.box_snap.range_m and not d.warded():
			d.strike(a,"air",0.45)
		_shape(a,FROG)
	elif a.model_id in [CRANE,FROG]:
		if a.model_id == CRANE:
			m.dives += 1
			m.attack_speed = s.attacks.crane_dive.dive_mps
			a.next_attack = a.age + s.attacks.crane_dive.cooldown_s
		else:
			m.attack_speed = s.attacks.frog_pounce.leap_mps
			a.next_attack = a.age + s.attacks.frog_pounce.cooldown_s
		m.flying_until = a.age + (delta.length()+REACH)/m.attack_speed
		a.kick((delta.normalized()*m.attack_speed-a.torso.linear_velocity)*a.torso.mass)


static func cast(a: Creature, school: String, form: String, _power: float, aim: Vector3, payload: String) -> void:
	var m: Dictionary = a.memory
	# A successful water cast passes over the wand tip. Clearing the effect
	# once also handles a swarm, whose actors all observe the same release.
	if (school == "water" or payload == "water") and a.director.has_effect("ink"):
		a.director.disrupt("ink", 0.0)
	if a.cid == INK:
		if m.state == "pooled":
			m.state = "seek"
		return
	if not _can_fold(a) or a.age < m.read_at or a.telegraph > 0.0 or m.flying_until > 0.0:
		return
	var start: Vector3 = a.director.hand()
	var direction: Vector3 = start.direction_to(aim)
	if form == "burst" and a.model_id == FROG and start.distance_to(a.pos()) <= 3.0:
		_fold(a,CRANE)
	elif form in ["bolt","beam"] and a.model_id in [CRANE,FROG]:
		if direction.dot(start.direction_to(a.pos())) > cos(deg_to_rad(m.spec.folding.read_aim_deg)):
			var side: float = 1.0 if a.serial%2 else -1.0
			var t: float = m.spec.folding.fold_s
			m.dodging = a.age+t
			m.ready = a.age+m.spec.folding.refold_cooldown_s
			a.kick(direction.cross(Vector3.UP).normalized()*side*ROLL_M/t*a.torso.mass)


static func hit(a: Creature, school: String, form: String, power: float, at: Vector3, _direction: Vector3, payload: String) -> void:
	if a.cid == INK:
		_ink_hit(a,school,power)
		return
	var m: Dictionary = a.memory
	var s: Dictionary = m.spec
	var lost: float = a.lost_fraction()
	# Track torn paper across model swaps, not a separate health bar.
	m.tear += maxf(lost-m.previous_loss,0.0) * (float(s.damage.wet_tear_mult) if a.age < m.wet else 1.0)
	m.previous_loss = lost
	if form == "bolt" and at.distance_to(a.pos()) <= float(s.look.voxel_m)*s.look.knot_vox[0]*0.5:
		m.knots += 1
	if m.knots >= 2 or m.tear >= 1.0 - float(s.body.alive_min_cells):
		a.director.defeat(a)
		return
	if school == "air" or payload == "air" or (school == "water" and a.model_id == CRANE):
		_shape(a,SHEET)
	if school == "water":
		m.wet = a.age + s.schools.water.soak_s
		m.burn_until = 0.0
		m.fold_target = ""
	elif school == "fire" or payload == "fire":
		if m.wet > a.age:
			m.wet = 0.0
		else:
			m.burn_step = a.age+s.schools.fire.burn_catch_s
			m.burn_until = a.age+s.schools.fire.box_choke_s if a.model_id == BOX else INF
			_fold(a,BOX)
	elif school in ["ice","telekinesis"] or (school == "earth" and a.model_id != BOX):
		m.fold_target = ""
		m.flying_until = 0.0
		a.telegraph = 0.0
		if school == "telekinesis":
			_shape(a,SHEET)
			m.locked = a.age+s.schools.telekinesis.crumpled_s
		elif school == "ice":
			m.locked = a.age+s.schools.ice.lock_s
		else:
			m.locked = a.age+s.schools.earth.pin_s
	elif lost >= s.damage.box_reflex_cells:
		_fold(a,BOX)
