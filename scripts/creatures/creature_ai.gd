extends RefCounted
## The ten ordinary encounters after chapter one. The director owns the fixed step,
## hit queue, warnings and spawn limits. Each actor owns its own encounter state.
## See docs/DESIGN.md, "הבסטיארי הקסום" and data/creatures/creature_ai.json.

const TUNING_PATH := "res://data/creatures/creature_ai.json"
# In the order of the actual stones in rune_snake.glb, starting just behind the jaw.
const LINKS := ["fire", "water", "telekinesis", "earth", "psychic", "ice", "lightning", "necromancy", "metal", "air"]
const LINK_TINT := ["ff8533", "439aff", "d775ff", "ffd079", "ff7ccf", "60eeff", "fff24a", "64ff9a", "ade7ff", "b6ffdf"]
static var _t: Dictionary = {}


static func enter(a: Creature) -> void:
	if _t.is_empty():
		var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TUNING_PATH))
		for key: String in raw:
			if not key.begins_with("_"):
				_t[key] = raw[key].value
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
			s.split = false
		"alchemy_toad":
			s.meals = []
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
	a.telegraph = 0.0
	a.stagger = maxf(a.stagger, duration)
	a.next_attack = a.age + duration + float(a.cfg.interval)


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
			goal += _orbit(t * 0.58, 3.8)
			height += 0.36 * sin(2.2 * t)
		"mana_leech":
			_leech(a, dt)
			return
		"rune_snake":
			goal += offset.normalized() * 3.0 + Vector3.UP.cross(offset.normalized()) * sin(2.0 * t)
			if ready and distance <= reach:
				d.warn(a)
				d.flash(a.pos() + Vector3.UP * 0.6, Color(LINK_TINT[int(s.link)]))
		"alchemy_toad", "mirror_shard":
			# Separate hops, with a stationary landing that opens an aiming window.
			var shard: bool = a.cid == "mirror_shard"
			var beat: float = fposmod(t, 1.0 if shard else 1.7)
			if a.telegraph > 0.0 or beat > 0.62:
				goal = a.pos()
			else:
				goal += _orbit(t * (1.4 if shard else 0.6), 3.0)
				if float(s.get("hop_after", 0.0)) <= a.age:
					a.kick(Vector3.UP * float(a.cfg.mass) * (2.8 if shard else 2.25))
					s.hop_after = a.age + 0.85
			if shard and ready and distance < 1.7:
				d.warn(a)
		"root_lurker":
			if a.age < float(s.snared_until):
				_drag(a, offset, dt)
				goal = a.pos()
			elif a.telegraph > 0.0:
				goal = a.pos()
			elif ready and distance <= reach:
				d.warn(a)
		"living_bell":
			# Remain suspended from the same point and swing as the clapper rises.
			goal = a.home
			if a.telegraph > 0.0:
				goal += Vector3.RIGHT * sin(12.0 * a.telegraph) * 0.45
			speed = 1.7
			if ready:
				d.warn(a)
		"lantern_eater":
			goal += _orbit(t * 0.76, 3.6)
			height += sin(t * 3.0) * 0.18
			if ready and distance <= reach:
				d.warn(a)
		"star_grain":
			if s.thrown:
				d.defeat(a)
				return
			goal += _orbit(t * 1.4, 3.2)
			height += sin(t * 2.8) * 0.48
			if ready and distance <= reach:
				d.warn(a)
	goal.y = height
	a.seek(goal, speed, dt)


static func _moth(a: Creature, dt: float, t: float) -> void:
	var d = a.director
	var s: Dictionary = a.memory
	var drawing: bool = d.drawing()
	var hand: Vector3 = d.hand()
	var goal: Vector3 = hand + _orbit(t * 3.0, 1.35, 0.25 + sin(5.0 * t) * 0.23)
	if a.age < float(s.lured):
		goal = s.lure
		drawing = false
	elif drawing:
		goal = hand + Vector3.UP * 0.2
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
			d.note("Leech! Swap hands or raise Ward.")
		if s.attached:
			if d.warded():
				d.defeat(a)
				return
			if side != s.side or gap > 1.5 or not CastBody.hand_there(d.wizard, side):
				s.attached = false
				s.leap_until = -1.0
				a.kick(((a.pos() - p).normalized() * 3.0 + Vector3.UP) * float(a.cfg.mass))
				_break_attack(a, 1.4)
				return
			d.drain(float(_t.leech_drain) * dt)
			d.disrupt("leech", 0.14, float(_t.leech_penalty))
		a.seek(arm, speed * 2.5, dt)
		return
	p.y = 0.0
	a.seek(p, speed, dt)
	if _ready_to_warn(a) and gap <= float(a.cfg.reach):
		d.warn(a)


static func _drag(a: Creature, toward: Vector3, dt: float) -> void:
	var d = a.director
	if d.warded() or CastBody.stance(d.wizard) == CastContext.AIRBORNE:
		a.memory.snared_until = -1.0
		d.disrupt("root", 0.0)
		return
	d.disrupt("root", 0.14)
	toward.y = 0.0
	if toward.length() > float(a.cfg.radius) and d.wizard.f != null:
		var body: VoxelPart = d.wizard.f.torso
		if is_instance_valid(body):
			body.apply_central_impulse(toward.normalized() * body.mass * float(_t.root_pull) * dt)


static func fire(a: Creature) -> void:
	var d = a.director
	var s: Dictionary = a.memory
	var target: Vector3 = d.player()
	var distance: float = a.pos().distance_to(target)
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
				d.shoot(a, s.stored, target, s.strength)
			s.erase("stored")
		"mana_leech":
			if nearby:
				s.leap_until = a.age + float(_t.leech_leap)
				a.kick(((d.hand() - a.pos()).normalized() * 3.0 + Vector3.UP * 3.0) * float(a.cfg.mass))
		"rune_snake":
			if nearby:
				d.shoot(a, LINKS[int(s.link)], target)
				s.link = (int(s.link) + 1) % LINKS.size()
		"alchemy_toad":
			if nearby and s.has("stored"):
				# The amber flask adds a second, fiery payload.
				d.shoot(a, s.stored, target, s.strength)
				d.shoot(a, "fire", target + Vector3.UP * 0.22, 0.5)
			s.erase("stored")
		"mirror_shard":
			if s.has("stored"):
				if nearby:
					d.shoot(a, s.stored, target, s.strength)
					if int(s.facets) > 1:
						d.shoot(a, s.stored, target + Vector3.RIGHT * 0.45, 0.5)
				s.erase("stored")
			elif distance < 1.7:
				d.strike(a, "ice", 0.65)
		"root_lurker":
			if nearby and not d.warded() and CastBody.stance(d.wizard) != CastContext.AIRBORNE:
				s.snared_until = a.age + float(_t.root_duration)
				d.flash(target - Vector3.UP * 0.8, Color("8ed73d"))
				d.strike(a, "nature", 0.5)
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
				d.shoot(a, "shadow", target, 0.75)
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
				s.lured = a.age + float(_t.moth_lure)
				s.lure = a.pos().move_toward(aim, 4.0)
				d.flash(s.lure, Color("fff6e0"))
		"wandering_echo":
			if a.pos().distance_to(d.player()) <= float(a.cfg.reach):
				s.stored = school
				s.strength = power
				a.telegraph = 0.0 # The new stroke supersedes a pending replay.
				d.warn(a, float(_t.echo_delay))
		"root_lurker":
			if "levitation" in [school, payload] and float(s.snared_until) > a.age:
				d.disrupt("root", 0.0)
				s.snared_until = -1.0
				_break_attack(a, 1.2)


static func hit(a: Creature, school: String, form: String, power: float, at: Vector3, _direction: Vector3, payload: String) -> void:
	var d = a.director
	var s: Dictionary = a.memory
	var pair: Array = [school, payload]
	if a.cid in ["alchemy_toad", "living_bell", "lantern_eater"] and form in ["beam", "nova", "imbue", "wall", "raise"]:
		if s.has("pulse_counted"):
			return
		s.pulse_counted = true
	match a.cid:
		"glyph_moth":
			if "air" in pair or s.short or a.age < float(s.lured) or a.lost_fraction() > 0.35:
				d.defeat(a)
			else:
				d.note("Disperse with Air or use a short glyph.")
		"wandering_echo":
			if "sound" in pair:
				d.defeat(a)
			else:
				d.note("Silence it with Sound or cancel a nearby stroke.")
		"mana_leech":
			if "fire" in pair or (s.attached and d.warded()) or a.lost_fraction() > 0.4:
				d.defeat(a)
			else:
				s.attached = false
				s.leap_until = -1.0
				_break_attack(a, 1.0)
		"rune_snake":
			# The first engraved stone is Fire. Deliberately aim for the raised head.
			var height: float = (at.y - a.pos().y) / maxf(a.extent.y, 0.01)
			if height >= float(_t.snake_head) and "water" in pair:
				d.defeat(a)
			elif absf(height) < float(_t.snake_head) and not s.split:
				var across: Vector3 = a.torso.global_basis.x
				var other: Creature = d.spawn("rune_snake", a.pos() + across * a.extent.x)
				if other != null:
					other.memory.split = true
					other.memory.link = LINKS.size() / 2
					s.split = true
					a.kick(-across * float(a.cfg.mass))
					other.kick(across * float(other.cfg.mass))
				d.note("Aim high! Water counters the first Fire rune.")
			else:
				d.note("Water to the head.")
		"alchemy_toad":
			var meals: Array = s.meals
			while not meals.is_empty() and a.age - float(meals.front()) > float(_t.toad_window):
				meals.pop_front()
			meals.append(a.age)
			if meals.size() >= int(_t.toad_capacity):
				d.flash(a.pos(), Color("ffb637"), 1.2)
				d.defeat(a)
			else:
				s.stored = school
				s.strength = power
				if a.telegraph <= 0.0:
					d.warn(a)
				d.note("Flask %d/%d. Keep casting!", [meals.size(), int(_t.toad_capacity)])
		"mirror_shard":
			if "earth" in pair or "sound" in pair:
				d.defeat(a)
			elif form == "beam" or "light" in pair:
				s.stored = school
				s.strength = power
				s.facets = int(s.get("facets", 0)) + 1
				if a.telegraph <= 0.0:
					d.warn(a)
					d.note("Reflection! Shatter with Earth or Sound.")
			else:
				d.note("Break the mirror with Earth or Sound.")
		"root_lurker":
			if "fire" in pair or form == "bolt":
				s.snared_until = -1.0
				d.disrupt("root", 0.0)
				d.defeat(a)
			else:
				d.note("Use Fire or sever the stalk with a Bolt.")
		"living_bell":
			if a.age < float(s.get("frozen_until", -1.0)):
				d.defeat(a)
			elif "ice" in pair:
				s.frozen_until = a.age + float(_t.bell_frozen)
				_break_attack(a, float(_t.bell_frozen))
				d.note("Clapper frozen. Strike again!")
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
				a.kick(((a.pos() - d.player()).normalized() * 6.0 + Vector3.UP * 2.0) * float(a.cfg.mass))
				s.thrown = true
				_break_attack(a, 0.65)
			else:
				d.note("Throw with Telekinesis or unravel with Arcane.")
