extends RefCounted
## The ten ordinary encounters after chapter one. The director owns the fixed step,
## hit queue, warnings and spawn limits. Each actor owns its own encounter state.
## See docs/DESIGN.md, "הבסטיארי הקסום" and data/creatures/creature_ai.json.

const TUNING_PATH := "res://data/creatures/creature_ai.json"
# In the order of the actual stones in rune_snake.glb, starting just behind the jaw.
const LINKS := ["fire", "water", "telekinesis", "earth", "psychic", "ice", "lightning", "necromancy", "metal", "air"]
const LINK_TINT := ["ff8533", "439aff", "d775ff", "ffd079", "ff7ccf", "60eeff", "fff24a", "64ff9a", "ade7ff", "b6ffdf"]
const FACETS := ["west", "east", "blue", "rear_spike", "lower", "crown", "violet"]
const AMBER := Color("ff9c13")
const PULSED_FORMS := ["beam", "nova", "imbue", "wall", "raise"]
static var _t: Dictionary = {}
static var _meshes: Dictionary = {}


static func enter(a: Creature) -> void:
	if _t.is_empty():
		var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TUNING_PATH))
		for key: String in raw:
			if not key.begins_with("_"):
				_t[key] = raw[key].value
		for art: Dictionary in JSON.parse_string(FileAccess.get_file_as_string(Creature.CATALOG)):
			_meshes[art.id] = art.parts
	var s: Dictionary = a.memory
	match a.cid:
		"glyph_moth":
			s.line = 0.0
			s.lured = 0.0
			s.short = false
			a.next_attack = a.age
		"wandering_echo":
			s.last_cancel = a.director.caster.last_cancel if a.director.caster != null else {}
		"mana_leech":
			s.attached = false
			s.leap_until = -1.0
		"rune_snake":
			s.link = 0
			s.first = 0
			s.head = "head"
		"alchemy_toad":
			s.meals = []
			s.mixture = []
			s.potion_tint = AMBER
		"root_lurker":
			s.snared_until = -1.0
		"living_bell":
			a.next_attack = a.age + float(_t.bell_interval) - float(a.cfg.windup)
		"lantern_eater":
			s.exposed_until = -1.0
		"star_grain":
			s.thrown = false


static func _orbit(t: float, r: float, y: float = 0.0) -> Vector3:
	return Vector3(cos(t) * r, y, sin(t) * r)


static func _ready_to_warn(a: Creature) -> bool:
	return a.telegraph <= 0.0 and a.age >= a.next_attack


static func _break_attack(a: Creature, duration: float) -> void:
	a.director.cue(a, "weakness")
	a.telegraph = 0.0
	a.stagger = maxf(a.stagger, duration)
	a.next_attack = a.age + duration + float(a.cfg.interval)


# Take aim at the beginning of the tell. Sidestepping a visible warning works
# even against return fire and a charge already headed for the wand.
static func _aim(a: Creature, at: Vector3, duration: float = 0.0) -> void:
	a.memory.target = at
	a.director.warn(a, duration)


static func _once(a: Creature, form: String) -> bool:
	var s: Dictionary = a.memory
	if a.last_spell_id > 0:
		var ids: Dictionary = s.get("counted", {})
		if ids.has(a.last_spell_id):
			return false
		ids[a.last_spell_id] = true
		s.counted = ids
	elif form in PULSED_FORMS:
		# Direct contacts (physics probes, traps) need not have an event id.
		if s.has("pulse_counted"):
			return false
		s.pulse_counted = true
	return true


static func tick(a: Creature, dt: float) -> void:
	var d = a.director
	var s: Dictionary = a.memory
	var p: Vector3 = d.player()
	var offset: Vector3 = a.pos() - p
	var distance: float = offset.length()
	var speed: float = a.cfg.speed
	var t: float = a.age + a.serial * 1.7
	var goal: Vector3 = p
	var height: float = a.cfg.lift
	var reach: float = a.cfg.reach
	var ready: bool = _ready_to_warn(a)
	a.face(p, dt)
	match a.cid:
		"glyph_moth":
			_moth(a, dt, t)
			return
		"wandering_echo":
			# A deliberate cancel unravels the echo. Forced interruptions do not.
			if d.caster != null and not is_same(s.last_cancel, d.caster.last_cancel):
				s.last_cancel = d.caster.last_cancel
				if s.last_cancel.get("reason", "") in ["button", "esc"] and distance <= float(_t.echo_cancel_radius):
					d.defeat(a)
					return
			var o: Array = _t.circling.wandering_echo
			goal += _orbit(t * float(o[0]), float(o[1]))
			height += float(o[2]) * sin(float(o[3]) * t)
		"mana_leech":
			_leech(a, dt)
			return
		"rune_snake":
			goal += offset.normalized() * float(_t.snake_keep_m) + Vector3.UP.cross(offset.normalized()) * sin(2.0 * t)
			if ready and distance <= reach:
				s.link = _next_link(a, int(s.link))
				if int(s.link) < 0:
					d.defeat(a)
					return
				_aim(a, p)
				d.flash(a.part_target("stone_" + LINKS[int(s.link)]), Color(LINK_TINT[int(s.link)]))
		"alchemy_toad", "mirror_shard":
			# Separate hops, with a stationary landing that opens an aiming window.
			var shard: bool = a.cid == "mirror_shard"
			if not shard:
				_digest(a)
			var hop: Dictionary = _t.hops[a.cid]
			var beat: float = fposmod(t, float(hop.beat_s))
			if a.telegraph > 0.0 or beat > float(_t.hop_rest_after_s):
				goal = a.pos()
			else:
				goal += _orbit(t * float(hop.circle_rate), float(_t.hop_circle_m))
				if float(s.get("hop_after", 0.0)) <= a.age:
					a.kick(Vector3.UP * a.total_mass() * float(hop.lift_mps))
					s.hop_after = a.age + float(_t.hop_gap_s)
			if shard and ready and distance < float(_t.mirror_lunge):
				_aim(a, p)
		"root_lurker":
			if not a.active_part("snare"):
				_release(a)
				d.defeat(a)
				return
			if a.age < float(s.snared_until):
				_drag(a, dt)
				goal = a.pos()
			elif s.has("mount"):
				_release(a)
			elif a.telegraph > 0.0:
				goal = a.pos()
			elif ready and distance <= reach:
				var limb := _ankle(a)
				if limb != null:
					s.ankle = limb
					_aim(a, limb.global_position)
					d.flash(limb.global_position, Color("8ed73d"))
		"living_bell":
			# Remain suspended from the same point and swing as the clapper rises.
			goal = a.home
			if a.telegraph > 0.0:
				goal += Vector3.RIGHT * sin(12.0 * a.telegraph) * float(_t.bell_swing_m)
			speed = float(_t.bell_speed_mps)
			if ready:
				d.warn(a)
		"lantern_eater":
			var o: Array = _t.circling.lantern_eater
			goal += _orbit(t * float(o[0]), float(o[1]))
			height += float(o[2]) * sin(float(o[3]) * t)
			if ready and distance <= reach:
				_aim(a, p)
		"star_grain":
			if s.thrown:
				d.defeat(a)
				return
			var o: Array = _t.circling.star_grain
			goal += _orbit(t * float(o[0]), float(o[1]))
			height += float(o[2]) * sin(float(o[3]) * t)
			if ready and distance <= reach:
				d.warn(a)
	goal.y = height
	a.seek(goal, speed, dt)


static func _moth(a: Creature, dt: float, t: float) -> void:
	var d = a.director
	var s: Dictionary = a.memory
	var drawing: bool = d.drawing()
	var hand: Vector3 = d.hand()
	var o: Array = _t.circling.glyph_moth
	var goal: Vector3 = hand + _orbit(t * float(o[0]), float(o[1]), float(_t.moth_hover_m[0]) + float(o[2]) * sin(float(o[3]) * t))
	if a.age < float(s.lured):
		goal = s.lure
		drawing = false
	elif drawing:
		goal = hand + Vector3.UP * float(_t.moth_hover_m[1])
	s.line = float(s.line) + dt if drawing else 0.0
	if not drawing:
		a.telegraph = 0.0
	elif _ready_to_warn(a) and float(s.line) >= float(_t.moth_line) - float(a.cfg.windup):
		d.warn(a)
	a.seek(goal, float(a.cfg.speed), dt)


static func _leech(a: Creature, dt: float) -> void:
	var d = a.director
	var s: Dictionary = a.memory
	var p: Vector3 = d.player()
	var side: String = d.wizard.wand_side()
	var arm: Vector3 = d.hand()
	if CastBody.hand_there(d.wizard, side):
		arm = d.wizard.f.hand_world(side)
	var gap: float = a.pos().distance_to(arm)
	var speed: float = a.cfg.speed
	if s.attached or a.age < float(s.leap_until):
		if not s.attached and gap < float(_t.leech_latch_radius):
			s.attached = true
			s.side = side
			if CastBody.hand_there(d.wizard, side):
				var forearm: VoxelPart = d.wizard.f.arm[side].fore
				var latch := PinJoint3D.new()
				a.add_child(latch)
				latch.global_position = arm
				latch.node_a = latch.get_path_to(a.body_for("sucker"))
				latch.node_b = latch.get_path_to(forearm)
				s.latch = latch
			d.note("Leech! Swap hands or raise Ward.")
		if s.attached:
			if d.warded():
				_unlatch(a)
				d.defeat(a)
				return
			if side != s.side or gap > float(_t.leech_break_distance) or not CastBody.hand_there(d.wizard, side):
				_unlatch(a)
				a.kick(((a.pos() - p).normalized() * float(_t.leech_impulse) + Vector3.UP) * a.total_mass())
				_break_attack(a, float(_t.leech_shake_stun))
				return
			d.drain(float(_t.leech_drain) * dt)
			d.disrupt("leech", float(_t.leech_cling), float(_t.leech_penalty))
		if not s.attached:
			a.seek(s.get("target", arm), speed * float(_t.leech_approach_mult), dt)
		return
	p.y = 0.0
	a.seek(p, speed, dt)
	if _ready_to_warn(a) and gap <= float(a.cfg.reach):
		_aim(a, arm)


static func _unlatch(a: Creature) -> void:
	var s: Dictionary = a.memory
	if is_instance_valid(s.get("latch")):
		s.latch.queue_free()
		s.erase("latch")
	if s.attached:
		a.director.disrupt("leech", 0.0)
	s.attached = false
	s.leap_until = -1.0


static func _ankle(a: Creature) -> VoxelPart:
	var f: Fighter = a.director.wizard.f
	var limb: VoxelPart = null
	for side in ["L", "R"]:
		var shin: VoxelPart = f.by_name.get("shin" + side)
		if not is_instance_valid(shin) or shin.severed or shin.hanging or shin.missing:
			continue
		if limb == null or shin.global_position.distance_to(a.pos()) < limb.global_position.distance_to(a.pos()):
			limb = shin
	return limb


static func _release(a: Creature) -> void:
	var s: Dictionary = a.memory
	if s.has("root_lesson") and s.has("mount"):
		s.root_lesson.released()
	s.snared_until = -1.0
	a.director.disrupt("root", 0.0)
	if is_instance_valid(s.get("vine")):
		s.vine.queue_free()
	s.erase("vine")
	s.erase("ankle")
	s.erase("mount")


static func _drag(a: Creature, dt: float) -> void:
	var d = a.director
	var s: Dictionary = a.memory
	var limb: VoxelPart = s.get("ankle")
	if not is_instance_valid(limb) or limb.severed or limb.hanging or limb.missing or d.warded() or CastBody.stance(d.wizard) == CastContext.AIRBORNE:
		_release(a)
		return
	var start := a.torso.to_global(s.mount)
	var end := limb.global_position - limb.global_basis.y * limb.half_ext.y * 0.64
	if start.distance_to(end) > float(a.cfg.reach) or not _clear(a, start, end):
		_release(a)
		return
	d.disrupt("root", float(_t.root_grip))
	var toward := start - end
	toward.y = 0.0
	if toward.length() > float(a.cfg.radius):
		var pull := toward.normalized() * limb.mass * float(_t.root_pull) * dt
		limb.apply_impulse(pull, end - limb.global_position)
		a.kick(-pull)
	# The binding follows the two live anchors, and breaks behind solid cover.
	if not d.yard.headless and start.distance_squared_to(end) > 0.0001:
		var vine: MeshInstance3D = s.get("vine")
		if vine == null:
			vine = MeshInstance3D.new()
			var box := BoxMesh.new()
			var bark := StandardMaterial3D.new()
			bark.albedo_color = Color("6e9737")
			box.material = bark
			vine.mesh = box
			a.add_child(vine)
			s.vine = vine
		vine.global_position = start.lerp(end, 0.5)
		vine.look_at(end, Vector3.RIGHT if absf(start.direction_to(end).y) > 0.99 else Vector3.UP)
		vine.scale = Vector3(0.065, 0.065, start.distance_to(end))


static func _clear(a: Creature, start: Vector3, end: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(start, end, VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE)
	return a.get_world_3d().direct_space_state.intersect_ray(query).is_empty()


static func fire(a: Creature) -> void:
	var d = a.director
	var s: Dictionary = a.memory
	var target: Vector3 = s.get("target", d.player())
	var distance: float = a.pos().distance_to(d.player())
	var nearby: bool = distance <= float(a.cfg.reach)
	a.next_attack = a.age + float(a.cfg.interval)
	match a.cid:
		"glyph_moth":
			if d.drawing() and float(s.line) >= float(_t.moth_line) - 0.01 and a.pos().distance_to(d.hand()) <= float(a.cfg.reach):
				d.cancel()
				d.flash(d.hand(), Color("f8d0ae"))
				d.note("Moth bite! Draw a shorter glyph.")
			a.next_attack = a.age
		"wandering_echo":
			if nearby and s.has("stored"):
				if s.echo != null:
					d.projectiles.replay(a, s.echo, target)
				else:
					d.shoot_from(a, a.part_target("arc"), s.stored, target, s.strength, s.payload)
			s.erase("stored")
			s.erase("echo")
		"mana_leech":
			if nearby:
				s.leap_until = a.age + float(_t.leech_leap)
				a.kick(((target - a.pos()).normalized() + Vector3.UP) * a.total_mass() * float(_t.leech_impulse))
		"rune_snake":
			var index: int = s.link
			var stone: String = "stone_" + LINKS[index]
			if nearby and a.active_part(stone):
				d.shoot_from(a, a.part_target(stone), LINKS[index], target)
			s.link = _next_link(a, index + 1)
		"alchemy_toad":
			_digest(a)
			if nearby and s.has("stored") and not s.meals.is_empty() and a.active_part("head"):
				d.shoot_from(a, a.part_target("head"), s.stored, target, s.strength, s.payload)
			s.erase("stored")
		"mirror_shard":
			if s.has("stored"):
				if nearby:
					var source := a.part_target(s.facet)
					if s.reflection != null:
						d.projectiles.replay(a, s.reflection, target, source)
					else:
						d.shoot_from(a, source, s.stored, target, s.strength, s.payload)
				s.erase("stored")
				s.erase("reflection")
			elif distance < float(_t.mirror_lunge):
				d.strike(a, "ice", float(_t.mirror_impact))
		"root_lurker":
			var limb: VoxelPart = s.get("ankle")
			if not is_instance_valid(limb) or not nearby or not a.active_part("snare"):
				return
			if target.distance_to(limb.global_position) > float(_t.root_dodge):
				return
			s.snared_until = a.age + float(_t.root_duration)
			s.mount = a.torso.to_local(a.part_target("root_fan"))
			_drag(a, 0.0)
			if float(s.snared_until) > a.age:
				d.flash(limb.global_position, Color("8ed73d"))
		"living_bell":
			a.next_attack = a.age + float(_t.bell_interval) - float(a.cfg.windup)
			d.flash(a.pos(), Color("ffe09d"), 1.25)
			if distance <= float(_t.bell_radius):
				if d.drawing():
					d.cancel()
					d.note("Ring! Cast between chimes.")
				d.flash(target, Color("ffe09d"))
		"lantern_eater":
			if nearby:
				d.disrupt("dark", float(_t.blackout))
				d.shoot_from(a, a.part_target("cowl"), "shadow", target, float(_t.eater_strength))
		"star_grain":
			if nearby:
				d.disrupt("gravity", float(_t.gravity_pulse))
				d.flash(a.pos(), Color("c098ff"), 0.55)


static func cast(a: Creature, school: String, _form: String, power: float, aim: Vector3, payload: String) -> void:
	var d = a.director
	var s: Dictionary = a.memory
	# A sustained field can chip matter on every pulse, but is still one spell
	# for the flask, frozen clapper and exposed shadow.
	s.erase("pulse_counted")
	match a.cid:
		"glyph_moth":
			s.short = float(s.line) <= float(_t.moth_line)
			s.line = 0.0
			a.telegraph = 0.0
			if "light" in [school, payload]:
				d.cue(a, "weakness")
				s.lured = a.age + float(_t.moth_lure)
				s.lure = a.pos().move_toward(aim, float(_t.moth_lure_step_m))
				d.flash(s.lure, Color("fff6e0"))
		"wandering_echo":
			if a.pos().distance_to(d.player()) <= float(a.cfg.reach):
				s.stored = school
				s.echo = d.last_cast
				s.strength = power
				a.telegraph = 0.0 # The new stroke supersedes a pending replay.
				s.payload = payload
				_aim(a, d.player(), float(_t.echo_delay))
		"mana_leech":
			# Fire is born in the wand hand the leech clings to: the cast scorches it there before
			# the spell leaves the tip (DESIGN עלוקת מאנה: אש מבריחה אותה). A bolt from the tip
			# would fly away from it and never touch it.
			if s.attached and "fire" in [school, payload]:
				d.impact(a, "fire", _form, power, a.pos(), (a.pos() - d.player()).normalized(), payload)
		"root_lurker":
			if "levitation" in [school, payload] and float(s.snared_until) > a.age:
				_release(a)
				_break_attack(a, float(_t.root_release))


static func hit(a: Creature, school: String, form: String, power: float, at: Vector3, _direction: Vector3, payload: String) -> void:
	var d = a.director
	var s: Dictionary = a.memory
	var pair: Array = [school, payload]
	var part: String = a.last_part if a.last_part != "" else a.part_at(at)
	if a.cid in ["alchemy_toad", "living_bell", "lantern_eater"] and not _once(a, form):
		return
	match a.cid:
		"glyph_moth":
			if "air" in pair or s.short or a.age < float(s.lured) or a.lost_fraction() > float(_t.moth_breakage):
				d.defeat(a)
			else:
				d.note("Disperse with Air or use a short glyph.")
		"wandering_echo":
			if "sound" in pair:
				d.defeat(a)
			else:
				d.note("Silence it with Sound or cancel a nearby stroke.")
		"mana_leech":
			var crushed: bool = s.attached and d.warded()
			_unlatch(a)
			if "fire" in pair or crushed or a.lost_fraction() > float(_t.leech_breakage):
				d.defeat(a)
			else:
				_break_attack(a, float(_t.leech_shake_stun))
		"rune_snake":
			_snake_hit(a, part, pair)
		"alchemy_toad":
			_swallow(a, school, power)
		"mirror_shard":
			_mirror_hit(a, part, form, school, payload, power)
		"root_lurker":
			if s.has("root_lesson"):
				s.root_lesson.contact(pair,form,part,at,power)
			elif "fire" in pair or (form == "bolt" and part == "snare"):
				_release(a)
				a.sever_piece("snare")
				d.defeat(a)
			else:
				d.note("Use Fire or sever the stalk with a Bolt.")
		"living_bell":
			if a.age < float(s.get("frozen_until", -1.0)):
				d.defeat(a)
			elif "ice" in pair and part == "clapper":
				s.frozen_until = a.age + float(_t.bell_frozen)
				_break_attack(a, float(_t.bell_frozen))
				d.flash(a.part_target("clapper"), Caster.school_color("ice"))
				d.note("Clapper frozen. Strike again!")
			elif not a.active_part("clapper"):
				d.defeat(a)
			else:
				d.note("Freeze the clapper with Ice.")
		"lantern_eater":
			if a.age < float(s.exposed_until):
				d.defeat(a)
			elif "light" in pair:
				s.exposed_until = a.age + float(_t.exposure)
				d.disrupt("dark", 0.0)
				_break_attack(a, float(_t.exposure))
				d.flash(a.pos(), Color("fff7c8"), 0.9)
				d.note("Exposed! Strike before the light fades.")
			else:
				d.note("Expose the shadow with Light.")
		"star_grain":
			if s.thrown:
				return
			if "arcane" in pair:
				d.disrupt("gravity", 0.0)
				d.defeat(a)
			elif "telekinesis" in pair:
				d.disrupt("gravity", 0.0)
				a.kick(((a.pos() - d.player()).normalized() * float(_t.grain_throw) + Vector3.UP * float(_t.grain_throw_lift)) * a.total_mass())
				s.thrown = true
				_break_attack(a, float(_t.grain_flight))
			else:
				d.note("Throw with Telekinesis or unravel with Arcane.")


## Both actors start in the same pose and keep disjoint subsets of the damaged
## cells. Empty or previously torn cells are never supplied by the new mesh.
static func _divide(a: Creature, moving: Array, axis: Vector3) -> Creature:
	var d = a.director
	if d.active.size() >= Tuning.i("creature.cap_arena"):
		return null
	var retained: Array = []
	var released: Array = []
	for part: String in _meshes[a.model_id]:
		if part in moving:
			released.append(part)
		else:
			retained.append(part)
	var other: Creature = d.spawn(a.cid, a.pos())
	if not is_instance_valid(other):
		return null
	other.set_pose(a.torso.global_transform)
	other.erase_cells(a.missing_keys())
	other.keep_only(released)
	if other.visual.cell_count() <= 0:
		d.defeat(other, false)
		return null
	var drift := a.torso.linear_velocity
	a.keep_only(retained)
	for b: VoxelPart in other.parts:
		if is_instance_valid(b):
			b.linear_velocity = drift
	# Equal and opposite impulses, including unequal pieces.
	var m1 := a.total_mass()
	var m2 := other.total_mass()
	var impulse := axis.normalized() * (m1 * m2 / maxf(m1 + m2, 0.001)) * float(_t.split_speed)
	a.kick(-impulse)
	other.kick(impulse)
	_break_attack(a, float(_t.split_delay))
	_break_attack(other, float(_t.split_delay))
	return other


static func _next_link(a: Creature, start: int) -> int:
	for n in LINKS.size():
		var i := posmod(start + n, LINKS.size())
		if a.active_part("stone_" + LINKS[i]):
			return i
	return -1


static func _snake_head(a: Creature) -> bool:
	var s: Dictionary = a.memory
	s.first = _next_link(a, 0)
	if int(s.first) < 0:
		a.director.defeat(a)
		return false
	# A severed tail leads with its first surviving rune, not a second jaw.
	s.head = "head" if a.active_part("head") else "stone_" + LINKS[int(s.first)]
	s.link = _next_link(a, int(s.link))
	return true


static func _counter(index: int) -> String:
	return str(Grammar.school(LINKS[index]).counter)


static func _snake_hit(a: Creature, part: String, pair: Array) -> void:
	var d = a.director
	var s: Dictionary = a.memory
	var hit_head: bool = part == s.head or (s.head == "head" and part == "jaw")
	if hit_head and _counter(int(s.first)) in pair:
		d.defeat(a)
		return
	if not _snake_head(a):
		return
	# A connector belongs to the gap just before its numbered stone. Striking
	# a stone cuts immediately behind it, preserving the damaged stone itself.
	var cut := -1
	if part.begins_with("joint_"):
		cut = int(part.right(2))
	elif part.begins_with("stone_"):
		cut = LINKS.find(part.trim_prefix("stone_")) + 1
	if not hit_head and cut > 0:
		var left := 0
		var right := 0
		var tail: Array = ["rattle"]
		for i in LINKS.size():
			var stone: String = "stone_" + LINKS[i]
			if i >= cut:
				tail.append(stone)
				tail.append("joint_%02d" % i)
			if a.active_part(stone):
				if i < cut:
					left += 1
				else:
					right += 1
		if mini(left, right) >= int(_t.snake_min_links):
			var other := _divide(a, tail, a.torso.global_basis.x)
			if other != null:
				if not _snake_head(a):
					return
				if _snake_head(other):
					s = other.memory
					d.flash(other.part_target(s.head), Color(LINK_TINT[int(s.first)]))
	# Reveal the actual first stone and its counter after the cut.
	d.note("Head: %s. Counter with %s.", [d.glyph(LINKS[int(s.first)]), d.glyph(_counter(int(s.first)))])


static func _mirror_hit(a: Creature, part: String, form: String, school: String, payload: String, power: float) -> void:
	var d = a.director
	var s: Dictionary = a.memory
	if d.yard.trial_room and d.yard.name == "Observatory":
		if not _once(a,form):
			return
		var pair := [school,payload]
		var cold := a.age < float(s.get("facet_frost_until",-1.0))
		# The Master pair shares the attack and reflection clock. End a
		# pending windup before resetting that clock, or Ice releases
		# the very volley it was meant to interrupt.
		if d.activity == "expert" and a.moves != null and a.moves.cur.get("phase","") == "tell":
			if "ice" in pair or "earth" in pair or (not cold and ("light" in pair or form == "beam")):
				a.moves.interrupt("facet")
		if "sound" in pair or "earth" in pair:
			# A direct stone to the core, or a second blow to a cracked
			# facet, shatters the whole mirror. Frost makes it brittle.
			if "sound" in pair or part=="violet" or cold or s.get("cracked",false):
				d.defeat(a)
			else:
				s.cracked = true
				d.flash(a.pos(),Color("f1cb9c"),0.36)
				_break_attack(a,0.38)
			return
		if "ice" in pair:
			s.facet_frost_until = a.age+4.0
			s.erase("stored")
			s.reflection = null
			a.telegraph = 0.0
			if a.brain is SmallABrain:
				a.brain.hold("frosted",4.0)
			d.flash(a.pos(),Color("a5e1ff"),0.4)
			return
		if cold or (form!="beam" and "light" not in pair):
			# Their surfaces can chip normally. A stray Bolt never creates
			# more live mirrors in this teaching room.
			return
	else:
		if "earth" in [school, payload] or "sound" in [school, payload]:
			d.defeat(a)
			return
		if not _once(a, form):
			return
	if form == "beam" or "light" in [school, payload]:
		s.stored = school
		s.payload = payload
		s.strength = power
		s.facet = part
		s.reflection = a.director.projectiles.event_for(a.last_spell_id) if a.last_spell_id > 0 else null
		_aim(a, d.player())
		d.note("Reflection! Shatter with Earth or Sound.")
		return
	# Kinetic impacts detach the struck facet. Each large fragment can now
	# redirect incoming light from its own position, even after the core falls.
	if not s.get("fragment", false) and a.active_part("violet"):
		var piece := part if part in FACETS and part != "violet" and a.active_part(part) else ""
		if piece.is_empty():
			for candidate: String in FACETS:
				if candidate != "violet" and a.active_part(candidate):
					piece = candidate
					break
		if not piece.is_empty():
			var outward := a.part_target(piece) - a.part_target("violet")
			var fragment := _divide(a, [piece], outward)
			if fragment != null:
				fragment.memory.fragment = true
				fragment.memory.facet = piece
	d.note("Break the mirror with Earth or Sound.")


static func _digest(a: Creature) -> void:
	var s: Dictionary = a.memory
	while not s.meals.is_empty() and a.age - float(s.meals.front()) > float(_t.toad_window):
		s.meals.pop_front()
		s.mixture.pop_front()
	if s.meals.is_empty():
		s.potion_tint = AMBER


static func _swallow(a: Creature, school: String, power: float) -> void:
	_digest(a)
	var d = a.director
	var s: Dictionary = a.memory
	s.meals.append(a.age)
	# The amber base starts fiery. Each subsequent spell mixes with the last
	# school still in the jar. A single aimed shot carries the resulting pair.
	s.payload = "fire" if s.mixture.is_empty() else s.mixture.back()
	s.mixture.append(school)
	s.potion_tint = Caster.school_color(school).lerp(Caster.school_color(s.payload), 0.4)
	var jar := a.part_target("jar")
	d.flash(jar, s.potion_tint, 0.4)
	if s.meals.size() >= int(_t.toad_capacity):
		a.telegraph = 0.0
		d.flash(jar, AMBER, float(_t.toad_burst_radius))
		if a.active_part("jar"):
			a.sever_piece("jar")
		for body: VoxelPart in d.wizard.f.parts:
			if not is_instance_valid(body) or body.missing:
				continue
			var delta := body.global_position - jar
			var force := 1.0 - delta.length() / float(_t.toad_burst_radius)
			if force > 0.0 and _clear(a, jar, body.global_position):
				body.apply_central_impulse(delta.normalized() * force * float(_t.toad_burst_speed) * body.mass)
		d.defeat(a)
		return
	if s.meals.size() == int(_t.toad_capacity) - 1:
		d.cue(a, "weakness")
	s.stored = school
	s.strength = power * float(_t.toad_mixture_gain)
	_aim(a, d.player())
	d.note("Flask %d/%d. Keep casting!", [s.meals.size(), int(_t.toad_capacity)])
