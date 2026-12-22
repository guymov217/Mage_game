extends RefCounted
## Chapter 1. Release snapshots freeze the point of attack, never the victim.
## All timers are physics time. Actor order and serial choose partners and jinks.

const Fold = preload("res://scripts/creatures/fold_map.gd")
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
		if key == INK:
			_specs[key].look.palette = raw.look.palette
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
		m.load_kg = 0.0
		m.grit = 0
		m.held_until = 0.0
		m.throw = false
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
		m.fold_start = 0.0
		m.fold_steps = 0
		m.creases = {}
		m.burning = {}
		m.charred = {}
		m.load_kg = 0.0
		m.fallen = false
		m.pinned = 0.0
		m.grip_start = 0.0
		m.grip_end = 0.0
		m.crumpled = 0.0
		m.open_until = 0.0
		m.scorched = {}
		m.roll = 0.0
		m.beat = 0.0
		m.hold = a.age + s.motion.box_hold_s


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


static func _ink_size(a: Creature, units: int, available_kg := -1.0) -> void:
	a.memory.units = units
	var desired: String = "ink_drop" if units == 1 else "great_ink_drop"
	if a.model_id != desired:
		a.change_model(desired)
	a.resize_ink(units,available_kg)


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


# Test the path at dome height. A drop thrown against a wall leaves a
# stain at the actual contact, while a walking drop climbs the obstruction.
static func _wall(a: Creature, toward: Vector3, dt: float) -> bool:
	var m := a.memory
	var speed := a.torso.linear_velocity
	var attack: bool = m.state == "leap" or m.throw or speed.length() > float(m.spec.damage.wall_splat_mps)
	var dir := speed.normalized() if attack else toward.normalized()
	if dir.is_zero_approx():
		return false
	var reach := a.torso.half_ext.x + speed.length()*dt + 0.04
	var query := PhysicsRayQueryParameters3D.create(a.pos(), a.pos()+dir*reach, VoxelPart.LAYER_WORLD)
	var hit := a.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty() or (absf(hit.normal.y) > 0.6 and not m.throw):
		return false
	if attack:
		a.visual.stain(hit.position, hit.normal, reach*2.0)
		a.director.cue(a, "splash_other")
		if speed.length() > float(m.spec.damage.wall_splat_mps):
			_splat(a, m.spec.damage.wall_splat_share)
		m.throw = false
		_regather(a)
	else:
		# Continuous adhesion against the surface, with lift countering gravity.
		a.torso.gravity_scale = 0.0
		var up := Vector3.UP * float(m.spec.motion.climb_mps)
		var dv: Vector3 = up - hit.normal * 0.12 - speed
		a.kick(dv.limit_length(Creature.MAX_ACCELERATION*dt)*a.torso.mass)
	return true


static func _splat(a: Creature, share: float) -> void:
	var count := roundi(a._whole_cells * share)
	var lost := []
	# The splashed material comes off the outer skin first.
	for k: Vector3i in a.visual.cells:
		lost.append(k)
	lost.sort_custom(func(x: Vector3i, y: Vector3i):
		var center := (Vector3(a._grid) - Vector3.ONE) * 0.5
		return Vector3(x).distance_squared_to(center) > Vector3(y).distance_squared_to(center))
	a.erase_cells(lost.slice(0,count))
	if a.lost_fraction() > 1.0 - float(a.memory.spec.body.alive_min_share):
		a.director.defeat(a)


## Master rear rank only. Split on approach and hold the same fixed
## flank while a nearby Nova is live. A moving wizard can run the wave
## into them. Nobody dodges a hit already resolved by the field sweep.
static func banking(a: Creature) -> bool:
	if not a.memory.has("master_post") or a.model_id not in ["ink_drop",CRANE]:
		return false
	if a.age < a.memory.bank_until:
		return true
	for field: Dictionary in a.director.projectiles._fields:
		if not field.enemy and field.spec.form == "nova" and a.pos().distance_to(field.center) <= field.reach + FIRE_M:
			return true
	return false


static func _avoid(a: Creature, goal: Vector3) -> Vector3:
	var distance: float = a.memory.spec.ai.avoid_m
	for field in a.director.projectiles._fields:
		if field.spec.subject not in ["water","fire"] or field.spec.form not in ["wall","raise","rune"]:
			continue
		var delta: Vector3 = a.pos() - field.center
		delta.y = 0.0
		if field.spec.form in ["wall","raise"]:
			var right := Vector3.UP.cross(field.axis)
			delta -= right * clampf(right.dot(delta),-field.reach,field.reach)
		if delta.length() < distance:
			return a.pos()+delta.normalized()*distance
	if banking(a):
		return a.memory.master_post
	return goal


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
	if m.state not in ["held","frozen","dried"] and (m.throw or a.torso.linear_velocity.length() > float(s.damage.wall_splat_mps)):
		if _wall(a, goal-at, dt):
			return
	match m.state:
		"held":
			if _grip_step(a, dt):
				return
			_regather(a)
			return
		"pooled":
			if not pulled and dist > s.ai.wake_m:
				return
			m.state = "seek"
		"dried", "frozen", "regather":
			if a.age < m.resume:
				if m.state in ["dried","frozen"] and a.pos().y <= a.torso.half_ext.y+0.025:
					a.torso.freeze = true
				return
			a.torso.freeze = false
			if m.state == "dried":
				d.cue(a, "crumble")
				d.defeat(a)
				return
			m.state = "seek"
		"gather", "merge":
			if m.state == "gather" and a.age >= m.resume - s.ai.merge_s:
				m.state = "merge"
				if a.serial < m.partner:
					d.cue(a, "merge")
			var mate: Creature = _near(a, false)
			if mate == null or mate.pos().distance_to(at) > s.ai.merge_seek_m:
				_regather(a)
			elif a.age >= m.resume and a.serial < mate.serial:
				var avg := (a.torso.linear_velocity*a.torso.mass+mate.torso.linear_velocity*mate.torso.mass)/(a.torso.mass+mate.torso.mass)
				var kg := (a.torso as Creature.Core).material_kg + (mate.torso as Creature.Core).material_kg
				_ink_size(a, m.units + mate.memory.units,kg)
				d.projectiles.transfer_load(mate, a)
				a.torso.linear_velocity = avg
				m.state = "seek"
				m.partner = -1
				d.defeat(mate, false)
				d.flash(at, GOLD)
			else:
				var draw_to: Vector3 = mate.pos()
				draw_to.y = 0.0
				a.face(draw_to, dt)
				if m.state == "merge":
					a.seek(draw_to, a.cfg.speed, dt)
			return
		"coil":
			a.face(m.target, dt)
			return
		"leap":
			var side: String = d.wizard.wand_side()
			if d.wizard.f.arm.has(side):
				var fore: VoxelPart = d.wizard.f.arm[side].fore
				if is_instance_valid(fore) and not fore.severed:
					dist = minf(dist, at.distance_to(Geometry3D.get_closest_point_to_segment(at,fore.global_position,d.hand())))
			var wet: bool = dist <= float(spec.splash_radius_m[big]) + a.torso.half_ext.x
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
				d.cue(a,"splash_wand")
				d.flash(at, DARK, spec.splash_radius_m[big])
				if m.units == 1:
					d.defeat(a)
					return
				_ink_size(a, m.units - int(spec.great_spend_units))
				_regather(a)
			elif a.age >= m.flying_until:
				if at.distance_to(d.player()) < REACH:
					d.strike(a, "water", float(spec.strike_power))
				m.misses += 1
				a.visual.stain(Vector3(at.x,0.0,at.z), Vector3.UP, spec.splash_radius_m[big])
				d.cue(a,"splash_other")
				_splat(a, spec.miss_splat_share)
				if a.alive:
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
		d.cue(a,"coil")
		return
	goal = _avoid(a, goal)
	goal.y = 0.0
	if _wall(a, Vector3(goal.x-at.x,0.0,goal.z-at.z),dt):
		return
	a.face(goal,dt)
	var speed: float = move.hop_len_m[big] / move.hop_period_s[big]
	speed *= maxf(0.5,1.0-0.1*m.grit)
	a.seek(goal, speed * m.dilution * (float(move.light_pull_mult) if pulled else 1.0), dt)
	if a.age >= m.hop:
		d.cue(a,"hop")
		m.hop = a.age + move.hop_period_s[big]
		a.kick(Vector3.UP * sqrt(2.0 * GRAVITY * move.hop_height_m[big]) * a.torso.mass)


static func _scatter(a: Creature) -> void:
	var s: Dictionary = a.memory.spec
	var ratio := (a.torso as Creature.Core).material_kg / float(a.memory.units)
	var pieces: int = mini(a.memory.units, int(s.schools.earth.split_pieces[1]))
	for i in range(1,pieces):
		var ray: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, TAU*i/pieces)
		var b: Creature = a.director.spawn(INK, a.pos()+ray*a.extent.x, "ink_drop")
		if b != null:
			_ink_size(b,1,ratio)
			_regather(b)
			b.kick((ray * float(s.schools.earth.fling_m[1]) + Vector3.UP) * b.torso.mass)
			a.memory.units -= 1
	_ink_size(a, a.memory.units,ratio*a.memory.units)
	_regather(a)


static func _has_heart(a: Creature) -> bool:
	var center := Color(a.memory.spec.look.palette.heart)
	for key: Vector3i in a.visual.cells:
		var color: Color = a.visual.cells[key]
		if color.is_equal_approx(center):
			return true
	return false


static func _ink_hit(a: Creature, school: String, power: float, form: String) -> void:
	var m: Dictionary = a.memory
	var s: Dictionary = m.spec
	if m.state == "dried" or (m.state == "frozen" and school in ["earth","telekinesis"]):
		a.torso.freeze = false
		a.director.cue(a, "shatter" if m.state == "frozen" else "crumble")
		a.director.defeat(a)
		return
	a.torso.freeze = false
	if m.state in ["gather","merge"]:
		var mate: Creature = _near(a, false)
		if mate != null:
			_regather(mate)
	_regather(a)
	var cast: CastEvent = a.director.projectiles.event_for(a.last_spell_id)
	var tiers: Array = s.attacks.leap_splash.tier_power
	var tier: int = 2 if power >= float(tiers[1]) else 1 if power >= float(tiers[0]) else 0
	var charge := 1.0
	if cast and cast.spec != null:
		tier = clampi(cast.spec.size_class,0,2)
		charge = cast.spec.charge
	var remove: int = 1
	if school not in ["fire","ice","earth","air"] and not _has_heart(a):
		a.director.defeat(a)
		return
	match school:
		"air":
			a.director.cue(a, "splash_other")
			return
		"telekinesis":
			if a.director.grip(a):
				m.state = "held"
				m.held_until = a.age + a.director._balance.hold_s
			return
		"ice":
			a.director.cue(a,"freeze")
			m.state = "frozen"
			m.resume = a.age + s.schools.ice.thaw_s
			return
		"fire":
			a.director.cue(a,"dry")
			# Each sustained pulse is a third of a second of contact.
			remove = 1 if form == "beam" else roundi(s.schools.fire.units[tier]*charge)
			if m.units <= remove:
				m.state = "dried"
				m.resume = a.age + s.schools.fire.crumble_s
				return
		"earth":
			if form == "burst":
				m.grit += 1
				if a.lost_fraction() > 1.0-float(s.body.alive_min_share):
					a.director.defeat(a)
				return
			if m.units > 1:
				_scatter(a)
				return
		"water":
			a.director.cue(a,"wash")
			var fraction: float = s.schools.water.units[tier] / m.units
			m.dilution = maxf(0.5, float(m.dilution)-0.5*fraction)
			_splat(a,fraction)
			return
	if m.units <= remove or a.lost_fraction() > 1.0-float(s.body.alive_min_share):
		a.director.defeat(a)
	else:
		_ink_size(a, m.units-remove)


static func gripping(a: Creature) -> bool:
	var m := a.memory
	if a.cid == INK:
		return m.state == "held" and m.held_until > a.age
	return a.cid == CRANE and a.age < m.crumpled and m.fold_target == ""


static func _grip_step(a: Creature, dt: float) -> bool:
	var d = a.director
	if d.held != a or not gripping(a):
		return false
	var m := a.memory
	var ink := a.cid == INK
	var cfg: Dictionary = d._balance
	var aim: Vector3 = d.aim()
	a.seek(d.hand() + aim * float(cfg.hold_distance), float(cfg.throw_mps), dt)
	if not ink and a.age < m.grip_end:
		return true
	if d._toss:
		d.release_grip()
		if ink:
			m.throw = true
			_regather(a)
		for body: Creature.Core in a.parts:
			body.gravity_scale = 1.0
			body.speed_limit = float(cfg.throw_mps)
			body.apply_central_impulse((aim*body.speed_limit-body.linear_velocity)*body.mass)
		return true
	if d.squeezing and a.age >= m.next_squeeze:
		m.next_squeeze = a.age + cfg.squeeze_tick
		if ink:
			var fraction: float = cfg.squeeze_tick*m.spec.schools.telekinesis.squeeze_units_per_s/m.units
			d.cue(a,"splash_other")
			a.visual.stain(Vector3(a.pos().x,0,a.pos().z), Vector3.UP, a.torso.half_ext.x)
			_splat(a, fraction)
		else:
			# Tear the original page by material coordinates. The tears
			# survive release and the next four-step fold.
			var tear: Array = []
			var count := roundi(cfg.squeeze_tick*cfg.squeeze_paper_rate)
			for id in Fold.COUNT:
				var cell: Vector3i = a.visual.paper_key(id)
				if a.visual.cells.has(cell):
					tear.append(cell)
					if tear.size() >= count:
						break
			d.cue(a,"tear")
			a.erase_cells(tear, true, Vector3.DOWN)
			_paper_dead(a)
	return true


static func _free_to_move(a: Creature) -> bool:
	var m: Dictionary = a.memory
	return a.age >= m.locked and a.age >= m.pinned and a.age >= m.crumpled


static func _can_fold(a: Creature) -> bool:
	var m: Dictionary = a.memory
	if m.fold_target != "" or a.age < m.ready or a.age < m.wet or not _free_to_move(a):
		return false
	if a.model_id == SHEET and a.age < m.hold:
		return false
	if a.model_id == CRANE and m.load_kg > m.spec.motion.crane_stone_max_kg:
		return false
	return m.burning.size()+m.charred.size() <= Fold.COUNT*float(m.spec.schools.fire.crane_fall_share)


static func _cancel_action(a: Creature) -> void:
	var m: Dictionary = a.memory
	m.fold_target = ""
	m.fold_steps = 0
	m.flying_until = 0.0
	m.dodging = 0.0
	a.telegraph = 0.0


static func _shape(a: Creature, target: String) -> void:
	var m: Dictionary = a.memory
	var s: Dictionary = m.spec
	_cancel_action(a)
	m.fallen = false
	m.state = target
	m.grip_start = 0.0
	m.grip_end = 0.0
	m.open_until = 0.0
	m.fold_steps = int(s.folding.fold_steps)
	m.ready = a.age + s.folding.refold_cooldown_s
	m.dives = 0
	m.hops = 0
	m.hop = a.age
	m.changes += 1
	m.hold = a.age + (s.folding.sheet_refold_s if target == SHEET else s.motion.box_hold_s)
	if target == SHEET:
		a.director.cue(a,"unfold")
	if target == BOX:
		m.burn_until = minf(m.burn_until,a.age+s.schools.fire.box_choke_s)
	if a.model_id != target:
		a.change_model(target)
	for p: VoxelPart in a.parts:
		p.gravity_scale = 0.0 if target == CRANE else 1.0
	a.director.flash(a.pos(), GOLD, a.extent.length()*0.5)


static func _fold(a: Creature, target: String, forced := false) -> void:
	var m: Dictionary = a.memory
	if forced and m.fold_target == target:
		return
	if forced and target != SHEET and Fold.locked(target,a.visual.paper_holes()):
		target = SHEET
	if not forced:
		if not _can_fold(a):
			return
		# A damaged part locks that particular fold, not the whole page.
		var holes: Dictionary = a.visual.paper_holes()
		var candidates := [target,CRANE,FROG,BOX]
		target = ""
		for option: String in candidates:
			if option == a.model_id or Fold.locked(option,holes):
				continue
			if option == CRANE and m.load_kg > m.spec.motion.crane_stone_max_kg:
				continue
			target = option
			break
		if target == "":
			return
	_cancel_action(a)
	if target == a.model_id and m.open_until == 0.0:
		if target == SHEET:
			m.hold = a.age+m.spec.folding.sheet_refold_s
		return
	if a.model_id == BOX and not is_zero_approx(m.roll):
		# Return the block to the upright frame shared by the crease maps.
		a.set_pose(Transform3D(Basis(Vector3.UP,a.yaw),a.pos()))
		m.roll = 0.0
	m.fold_target = target
	m.fold_start = a.age + (0.0 if forced else float(m.spec.folding.fold_telegraph_s))
	var extra: float = float(m.creases.size()) * m.spec.damage.crumple_fold_slow_s
	m.fold_at = m.fold_start + m.spec.folding.fold_s + (0.0 if forced else extra)
	a.director.flash(a.pos(), GOLD)


static func _step_fold(a: Creature) -> void:
	var m: Dictionary = a.memory
	var count := int(m.spec.folding.fold_steps)
	var step_s: float = (m.fold_at-m.fold_start)/count
	var stage := clampi(1+floori((a.age-m.fold_start)/step_s),0,count)
	if a.age >= m.fold_at:
		var target: String = m.fold_target
		if target != SHEET and Fold.locked(target,a.visual.paper_holes()):
			_cancel_action(a)
		else:
			_shape(a,target)
	elif stage != m.fold_steps:
		m.fold_steps = stage
		a.director.cue(a,"fold")
		a.director.flash(a.pos(),GOLD,a.extent.y/count)


# Paper burns along the material, so a crease, tear or spark follows its
# sheet ID through a change of pose. A charred row falls away behind the rim.
static func _border(a: Creature, source: Array) -> Dictionary:
	var next := {}
	for cell: int in source:
		for v in range(maxi(0,cell/40-1),mini(30,cell/40+2)):
			for u in range(maxi(0,cell%40-1),mini(40,cell%40+2)):
				var id := u + v*40
				if a.visual.paper_key(id).x >= 0:
					next[id] = true
	return next


static func _quench(a: Creature) -> void:
	var m: Dictionary = a.memory
	m.burn_until = 0.0
	m.burning.clear()
	m.charred.clear()
	a.visual.clear_embers()
	_burn_fx(a, [])


static func _ignite(a: Creature, touched: Array) -> void:
	var m: Dictionary = a.memory
	var flame: Dictionary = m.spec.schools.fire
	if a.age < m.wet:
		m.wet = 0.0
		a.director.flash(a.pos(),Color("efe8d6"))
		return
	var edge := _border(a,touched)
	for id: int in m.charred:
		edge.erase(id)
	if edge.is_empty():
		return
	var catches: float = a.age + flame.burn_catch_s
	if m.burning.is_empty():
		a.director.cue(a,"burn")
		m.burn_step = catches
	for id: int in edge:
		m.burning[id] = minf(catches,float(m.burning.get(id,INF)))
	m.burn_step = minf(m.burn_step,catches)
	m.burn_until = a.age + flame.box_choke_s if a.model_id == BOX else INF
	a.visual.mark_paper(edge.keys(),"ember")
	_scorch(a, edge.keys())
	if a.model_id not in [BOX,SHEET]:
		_fold(a,BOX)


static func _row_time(a: Creature, id: int) -> float:
	var s: Dictionary = a.memory.spec
	var idx := 2
	if a.model_id == SHEET:
		idx = 0
	elif a.model_id == BOX:
		idx = 3
	elif Fold.part(a.model_id,id).begins_with("wing"):
		idx = 1
	return float(s.look.voxel_m)/float(s.schools.fire.spread_mps[idx])


static func _burn(a: Creature) -> void:
	var m: Dictionary = a.memory
	if m.burn_until <= a.age:
		if not m.burning.is_empty() or not m.charred.is_empty():
			_quench(a)
		return
	if a.age < m.burn_step:
		return
	# A single wound can light the wing and the much denser body. Schedule
	# each cell independently, grouping simultaneous changes into one erase.
	var scraps := []
	for id: int in m.charred.keys():
		if m.charred[id] > a.age:
			continue
		m.charred.erase(id)
		var key: Vector3i = a.visual.paper_key(id)
		if key.x>=0:
			scraps.append(key)
	if not scraps.is_empty():
		a.erase_cells(scraps,true,Vector3.DOWN,"fire")
	var front := []
	for id: int in m.burning.keys():
		if m.burning[id] > a.age:
			continue
		m.burning.erase(id)
		if a.visual.paper_key(id).x < 0:
			continue
		front.append(id)
		m.charred[id] = a.age+_row_time(a,id)
		var section: String = Fold.part(a.model_id,id)
		if section.begins_with("wing"):
			m.scorched[id] = section
	if not front.is_empty():
		var new_embers := []
		for id: int in _border(a,front):
			if not m.burning.has(id) and not m.charred.has(id):
				m.burning[id] = a.age+_row_time(a,id)
				new_embers.append(id)
		a.visual.mark_paper(front,"burn")
		a.visual.mark_paper(new_embers,"ember")
		_scorch(a, new_embers)
	m.burn_step = INF
	for deadlines: Dictionary in [m.burning,m.charred]:
		for time: float in deadlines.values():
			m.burn_step = minf(m.burn_step,time)
	if m.burn_step == INF:
		m.burn_until = 0.0
	_burn_fx(a, m.burning.keys())
	if a.model_id == CRANE:
		for side: String in ["wing_l","wing_r"]:
			var lost: int = m.scorched.values().count(side)
			if lost >= float(m.spec.forms.crane.parts[0].cells)*m.spec.schools.fire.crane_fall_share:
				m.fallen = true


## Paper browns and blackens just ahead of the flame: the ring beyond the ember edge is scorched.
static func _scorch(a: Creature, embers: Array) -> void:
	var m: Dictionary = a.memory
	var ahead := []
	for id: int in _border(a, embers):
		if not m.burning.has(id) and not m.charred.has(id):
			ahead.append(id)
	a.visual.mark_paper(ahead, "scorch")


## A defeated page keeps burning where it lies until the fire has eaten it (DESIGN: a burnt page
## on the floor that can still burn): its remains are stepped here by the director.
static func remains(a: Creature, dt: float) -> void:
	if a.cid != CRANE or not a.memory.has("burning"):
		return
	a.age += dt
	_burn(a)


## Flames lick up from the ember edge and smoke rises over the burn (char and ash are the marks).
## World-space particles, so the smoke stays where it rose as the page moves.
static func _burn_fx(a: Creature, embers: Array) -> void:
	var d = a.director
	if d == null or d.yard.headless or not is_instance_valid(a.visual):
		return
	var m: Dictionary = a.memory
	var fx: Array = m.get("burn_fx", [])
	if fx.is_empty():
		if embers.is_empty():
			return
		var fire: Dictionary = m.spec.schools.fire
		var root := Node3D.new()
		root.name = "BurnFX"
		a.add_child(root)
		root.top_level = true
		root.global_transform = Transform3D.IDENTITY
		fx = [_particles(root, fire.flame, true), _particles(root, fire.smoke, false)]
		m.burn_fx = fx
	var points := PackedVector3Array()
	if not embers.is_empty():
		var cap := int(m.spec.schools.fire.fx_points)
		var stride := maxi(1, ceili(float(embers.size()) / cap))
		var frames := a._frames()
		for i in range(0, embers.size(), stride):
			var key: Vector3i = a.visual.paper_key(int(embers[i]))
			if key.x >= 0:
				points.append(a.cell_world(key, frames))
	for p: CPUParticles3D in fx:
		if not is_instance_valid(p):
			continue
		if points.is_empty():
			p.emitting = false
		else:
			p.emission_points = points
			p.emitting = true


static func _particles(root: Node3D, c: Dictionary, flame: bool) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "Flames" if flame else "Smoke"
	root.add_child(p)
	p.local_coords = false
	p.amount = int(c.amount)
	p.lifetime = float(c.life_s)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_POINTS
	p.emission_points = PackedVector3Array([Vector3.ZERO])
	p.direction = Vector3.UP
	p.spread = 18.0 if flame else 30.0
	p.initial_velocity_min = float(c.speed_mps[0])
	p.initial_velocity_max = float(c.speed_mps[1])
	p.gravity = Vector3.UP * float(c.rise_mps2)
	p.scale_amount_min = float(c.size_m[0])
	p.scale_amount_max = float(c.size_m[1])
	var grow := Curve.new()
	if flame:
		grow.add_point(Vector2(0.0, 0.7))
		grow.add_point(Vector2(0.3, 1.0))
		grow.add_point(Vector2(1.0, 0.1))
	else:
		grow.add_point(Vector2(0.0, 0.4))
		grow.add_point(Vector2(1.0, 1.0))
	p.scale_amount_curve = grow
	var ramp := Gradient.new()
	var colors: Array = c.colors
	var offsets := PackedFloat32Array()
	var tints := PackedColorArray()
	for i in colors.size():
		offsets.append(float(i) / (colors.size() - 1))
		tints.append(Color(colors[i]))
	ramp.offsets = offsets
	ramp.colors = tints
	p.color_ramp = ramp
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	# Without this the billboard drops the particle scale and every puff is a metre wide.
	mat.billboard_keep_scale = true
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true  # the ramp is the DESIGN palette (sRGB): soot stays soot
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	# Mixed, not added: a pile of overlapping flames stays the colour of flame instead of
	# stacking past the glow threshold into a white bloom that hides the page.
	mat.albedo_texture = _puff()
	quad.material = mat
	p.mesh = quad
	p.emitting = false
	return p


## A soft round puff (radial falloff), shared by the flames and the smoke.
static var _puff_tex: Texture2D
static func _puff() -> Texture2D:
	if _puff_tex == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(0.5, 0.0)
		t.width = 32
		t.height = 32
		_puff_tex = t
	return _puff_tex


static func _paper_dead(a: Creature) -> bool:
	var body: Dictionary = a.memory.spec.body
	if a.visual.cell_count() < Fold.COUNT*float(body.alive_min_cells) or 1.0-float(a.visual.knot_loss()) < body.alive_min_knot:
		a.visual.fade_knot()
		a.director.defeat(a)
		return true
	return false


static func _contact(a: Creature, cut: bool) -> void:
	var d = a.director
	var dive: Dictionary = a.memory.spec.attacks.crane_dive
	if cut:
		d.paper_cut(a,float(dive.strike_power))
	else:
		d.strike(a,"air",float(dive.strike_power))
	if d.drawing() and not d.warded():
		d.disrupt("tremor",dive.flinch_s,dive.flinch_tremor)


static func _fall(a: Creature, dt: float) -> void:
	a.torso.gravity_scale = 1.0
	# Arrest rebound in the hinged wings after touching down. Keep the
	# horizontal impulse, including any push from a projectile.
	if a.pos().y <= a.extent.y:
		for p: VoxelPart in a.parts:
			var upward := maxf(0.0,p.linear_velocity.y)
			p.apply_central_impulse(Vector3.DOWN*upward*p.mass*minf(1.0,48.0*dt))


static func _tumble(a: Creature, wizard: Vector3, dt: float) -> void:
	var m: Dictionary = a.memory
	var duration: float = m.spec.motion.box_tumble_s
	var heading: Vector3 = wizard-a.pos()
	a.yaw = atan2(heading.x,heading.z)
	a.torso.angular_velocity = Vector3.ZERO
	var previous: float = m.roll
	m.roll += dt/duration
	if floori(m.roll) != floori(previous):
		a.director.cue(a,"tumble")
	var pose := Basis(Vector3.UP,a.yaw)*Basis(Vector3.RIGHT,m.roll*PI*0.5)
	a.set_pose(Transform3D(pose,a.pos()))
	a.seek(Vector3(wizard.x,0.0,wizard.z),a.extent.x/duration,dt)


static func _paper(a: Creature, dt: float) -> void:
	var m: Dictionary = a.memory
	var s: Dictionary = m.spec
	var d = a.director
	var at: Vector3 = a.pos()
	var wizard: Vector3 = d.player()
	var dist: float = at.distance_to(wizard)
	_burn(a)
	if _paper_dead(a):
		return
	if m.fold_target != "":
		_step_fold(a)
		return
	if _grip_step(a, dt):
		return
	if not _free_to_move(a):
		_fall(a,dt)
		return
	if m.crumpled > 0.0:
		m.crumpled = 0.0
		m.open_until = a.age+s.schools.telekinesis.open_s
		_fold(a,SHEET,true)
		m.fold_at = m.open_until
		return
	if a.model_id == CRANE and (m.fallen or m.load_kg > s.motion.crane_stone_max_kg):
		_fall(a,dt)
		_cancel_action(a)
		if at.y <= a.extent.y:
			m.fallen = false
			_fold(a,FROG,true)
		return
	if m.flying_until > 0.0:
		var target: Vector3 = d.hand() if a.model_id == CRANE else wizard
		var touched: bool = at.distance_to(target) < REACH
		if touched:
			_contact(a,a.model_id == CRANE)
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
	if a.model_id != BOX:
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
					_tumble(a,wizard,dt)
		FROG:
			var leap: Dictionary = s.attacks.frog_pounce
			if m.hops >= 3 and a.age >= a.next_attack and dist <= leap.range_m:
				m.target = wizard
				d.warn(a,leap.telegraph_s)
			elif a.age >= m.hop:
				var jink: float = deg_to_rad(s.motion.frog_jink_deg) * sin(a.serial+m.hops)
				m.hop = a.age + s.motion.frog_hop_s
				m.hops += 1
				d.cue(a,"hop")
				var step: float = s.motion.frog_hop_m[0] / s.motion.frog_hop_s
				if a.age < m.wet:
					step *= 0.5
				step *= float(s.body.mass_kg[0])/(float(s.body.mass_kg[0])+m.load_kg)
				var velocity: Vector3 = -away.rotated(Vector3.UP,jink)*step + Vector3.UP*sqrt(2.0*GRAVITY*s.motion.frog_hop_m[1])
				a.kick((velocity-a.torso.linear_velocity)*a.total_mass())
		CRANE:
			if a.age >= m.beat:
				d.cue(a,"wing")
				m.beat = a.age + 1.0/s.motion.crane_beat_hz
			if banking(a):
				a.seek(m.master_post,s.motion.crane_mps,dt)
			elif a.age >= a.next_attack and dist <= float(s.ai.crane_circle_m[1]) + REACH:
				m.target = d.hand()
				d.warn(a,s.attacks.crane_dive.telegraph_s)
				d.cue(a,"dive")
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
		d.cue(a,"snap")
		if a.pos().distance_to(d.player()) <= s.attacks.box_snap.range_m:
			_contact(a,false)
		_fold(a,FROG,true)
	elif a.model_id in [CRANE,FROG]:
		if a.model_id == CRANE:
			m.dives += 1
			m.attack_speed = s.attacks.crane_dive.dive_mps
			a.next_attack = a.age + s.attacks.crane_dive.cooldown_s
		else:
			m.attack_speed = s.attacks.frog_pounce.leap_mps
			a.next_attack = a.age + s.attacks.frog_pounce.cooldown_s
		m.flying_until = a.age + (delta.length()+REACH)/m.attack_speed
		a.kick((delta.normalized()*m.attack_speed-a.torso.linear_velocity)*a.total_mass())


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
		a.kick(Vector3.UP*sqrt(2.0*GRAVITY*m.spec.motion.frog_hop_m[1])*a.total_mass())
		_fold(a,CRANE)
	elif form in ["bolt","beam"] and a.model_id in [CRANE,FROG]:
		if direction.dot(start.direction_to(a.pos())) > cos(deg_to_rad(m.spec.folding.read_aim_deg)):
			var side: float = 1.0 if a.serial%2 else -1.0
			var t: float = m.spec.folding.fold_s
			m.dodging = a.age+t
			m.ready = a.age+m.spec.folding.refold_cooldown_s
			a.kick(direction.cross(Vector3.UP).normalized()*side*ROLL_M/t*a.total_mass())


static func hit(a: Creature, school: String, form: String, power: float, at: Vector3, direction: Vector3, payload: String) -> void:
	if a.cid == INK:
		_ink_hit(a,school,power,form)
		return
	var m: Dictionary = a.memory
	var s: Dictionary = m.spec
	if school == "earth" and a.model_id == BOX and m.get("chunk_hit",false):
		return
	if a.last_part == "knot":
		a.paper_knot_damage(a.torso.to_local(at),0.096 if form == "bolt" else s.look.voxel_m)
	if _paper_dead(a):
		return
	# Record where this blow actually cut. A previous tear elsewhere cannot
	# trigger another reflex or cause a distant part to catch fire.
	var touched := []
	for p: Vector3i in a.last_cells:
		var id: int = a.visual.paper_id(p)
		if id >= 0:
			touched.append(id)
	var rim := _border(a,touched)
	var blunt := form == "burst" or school in ["telekinesis","earth"]
	if blunt and a.age < m.locked:
		var shards := []
		for id: int in rim:
			shards.append(a.visual.paper_key(id))
		a.erase_cells(shards,true,direction,"ice")
		if _paper_dead(a):
			return
	elif blunt and not rim.is_empty():
		m.creases[a.last_part] = true
		a.visual.mark_paper(rim.keys(),"crease")
	elif not rim.is_empty():
		if form == "bolt":
			a.director.cue(a,"tear")
		a.visual.mark_paper(rim.keys(),"tear")
	if a.model_id == CRANE and form == "bolt" and not touched.is_empty():
		if a.last_part.begins_with("wing"):
			m.fallen = true
	if school == "water" or payload == "water":
		m.wet = a.age + s.schools.water.soak_s
		_quench(a)
		_cancel_action(a)
		if a.model_id == CRANE:
			_fold(a,SHEET,true)
	elif school == "ice" or payload == "ice":
		_cancel_action(a)
		m.locked = a.age + s.schools.ice.lock_s
	elif school == "telekinesis":
		if a.age >= m.crumpled and a.director.grip(a):
			_cancel_action(a)
			a.director.cue(a,"crumple")
			m.grip_start = a.age
			m.grip_end = a.age + s.schools.telekinesis.grip_s[int(a.model_id == BOX)]
			m.crumpled = m.grip_end + s.schools.telekinesis.crumpled_s
	elif school == "earth" and a.model_id != BOX and form == "bolt" and m.get("chunk_hit",false):
		_cancel_action(a)
		m.pinned = a.age + s.schools.earth.pin_s
		a.kick(Vector3.DOWN*GRAVITY*a.total_mass())
	if school == "air" or payload == "air":
		_fold(a,SHEET,true)
	if school == "fire" or payload == "fire":
		_ignite(a,touched)
	elif touched.size() >= Fold.COUNT*float(s.damage.box_reflex_cells) and a.model_id != BOX:
		_fold(a,BOX)
