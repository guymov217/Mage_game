extends RefCounted
## The seven academy puzzles (DESIGN.md, "The magical bestiary"). A chip
## always removes real matter, but the school, order and timing win the duel.
## No timers outside the director's simulation. All temporary props belong to
## the creature and leave the tree with it, including a shattered screen.

const Lecturer := preload("res://scripts/creatures/lecturer_boss.gd")
const Prism := preload("res://scripts/creatures/mirror_boss.gd")
const Mother := preload("res://scripts/creatures/moth_boss.gd")
const Whale := preload("res://scripts/creatures/ink_whale_boss.gd")
const Atlas := preload("res://scripts/creatures/atlas_boss.gd")
const Green := preload("res://scripts/creatures/greenheart.gd")
const Storm := preload("res://scripts/creatures/storm_boss.gd")
const PAGES := ["earth", "fire", "water"]
const LESSON := ["fire", "earth", "ice", "water"]
const INK := Color("3535a7")
const GOLD := Color("ffcc68")
const COOL := Color("89e9ff")
const LEAF := Color("8fd451")
const VIOLET := Color("d092ff")
static var _rules: Dictionary = {}
static var _counters: Dictionary = {}
static var _symbols: Dictionary = {}


static func _load_rules() -> void:
	if not _rules.is_empty():
		return
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/creatures/boss_ai.json"))
	for k in raw:
		if not String(k).begins_with("_"):
			_rules[k] = raw[k].value
	var schools: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/schools.json"))
	for school in schools.schools:
		_counters[school.id] = school.counter
		_symbols[school.id] = school.symbol


static func enter(a: Creature) -> void:
	_load_rules()
	var d = a.director
	var m := a.memory
	a.died.connect(_cleanup, CONNECT_ONE_SHOT)
	m.merge({"stage": 0, "resolved": [], "turn": 0, "marks": [], "target": d.player()}, true)
	match a.cid:
		"open_tome":
			if d.yard.trial_room and d.yard.name == "AtlasHall":
				Atlas.enter(a)
				return
			d.note("Burn the red bookmark with Fire, then strike the cover.")
		"forgotten_lecturer":
			if d.yard.trial_room and d.yard.name == "LectureHall":
				_replace_still(a,"proof")
				Lecturer.enter(a)
				return
			m.lesson = ""
			m.wrong_spell = null
			if d.activity == "expert":
				m.paper = _exam(a)
			_replace_still(a, "proof")
			a.next_attack = minf(a.next_attack, 1.0)
			d.note("Copy the glowing glyph before the lecturer finishes it.")
		"ink_whale":
			if d.yard.trial_room and d.yard.name == "InkVault":
				Whale.enter(a)
				return
			# The static display includes an ink stain. The three interactive
			# pools replace it here so it cannot follow a swimming whale.
			_replace_still(a, "ink_pool")
			_spawn_pools(a)
			d.note("Seal the ink pools with Ice or Fire. Leave one open.")
		"moth_mother":
			if d.yard.trial_room and d.yard.name == "MothHall":
				Mother.enter(a)
				return
			m.drawing_time = 0.0
			d.note("Short strokes evade the swarm. Douse the lantern with Water.")
		"mirror_double":
			if d.yard.trial_room and d.yard.name == "MirrorHall":
				Prism.enter(a,_counters)
				return
			m.copied = "fire"
			m.queue = []
			m.pattern = []
			m.echo = null
			_counter_hint(a)
		"pot_heart":
			m.seeds = []
			if d.yard.trial_room and d.yard.name == "Greenhouse":
				Green.enter(a)
			else:
				d.note("Lift a root with Telekinesis, then shatter the glass.")
		"devouring_cloud":
			if d.yard.trial_room and d.yard.name == "Observatory":
				Storm.enter(a)
				return
			m.fed = a.age
			m.charges = 0
			m.hungry = false
			if d.activity == "expert":
				# The ordinary first attack is later than the hunger threshold.
				# Leave a windup's grace and a full tell before the first bolt.
				a.next_attack = a.age + float(a.cfg.windup)
			d.note("Stop feeding the storm. Wait for its core to cool.")


## Each attempt at the same course gets a new paper. Use a private,
## reproducible permutation so a retry never perturbs spell or hit RNG.
static func _exam(a: Creature) -> Array:
	var session: Node = a.director.yard.get_parent()
	var attempt := int(session.get_meta(&"lecturer_attempt",0))
	session.set_meta(&"lecturer_attempt",attempt+1)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([a.cid,a.serial,attempt])
	var pool := LESSON.duplicate()
	# Rotate the opener on every retry. Shuffle the other pages once,
	# retaining the same glyph on a failed copy until the student solves it.
	var paper := [pool.pop_at((attempt+1)%LESSON.size())]
	while not pool.is_empty():
		paper.append(pool.pop_at(rng.randi_range(0,pool.size()-1)))
	return paper


static func _chalk_goal(a: Creature) -> int:
	return a.memory.paper.size() if a.memory.has("paper") else int(_rules.chalk_rounds)


# The display assets have baked chalk and ink. Remove them before the
# first frame without scattering debris. Gameplay supplies moving versions.
static func _replace_still(a: Creature, section: String) -> void:
	var cells := []
	for k: Vector3i in a.visual.cells:
		if a.visual.part_name_at(k) == section:
			cells.append(k)
	a.erase_cells(cells)


static func _cleanup(a: Creature, _cause: String) -> void:
	# Props must stop blocking casts as soon as the boss falls. The fallen
	# creature itself stays in the arena for a few more seconds.
	_clear_marks(a)
	if a.memory.has("anchors"):
		Green.cleanup(a)
	if a.memory.has("storm"):
		Storm.CloudArt.cleanup(a)
	if a.memory.has("atlas"):
		Atlas.cleanup(a)
	if a.memory.has("vault"):
		Whale.cleanup(a)
	if a.memory.has("mother"):
		Mother.cleanup(a)
	if a.memory.has("double"):
		Prism.cleanup(a)
	if a.memory.has("lecture"):
		Lecturer.cleanup(a)
	for pool in a.memory.get("pools", []):
		if is_instance_valid(pool):
			pool.collision_layer = 0
			pool.queue_free()
	for screen in a.memory.get("seeds", []):
		if is_instance_valid(screen):
			screen.away()
			screen.queue_free()
	var wake = a.memory.get("wake")
	if is_instance_valid(wake):
		wake.queue_free()


static func tick(a: Creature, dt: float) -> void:
	var d = a.director
	var m := a.memory
	var goal := a.home
	if float(a.cfg.lift) <= 0.0:
		goal.y = 0.0
	var player: Vector3 = d.player()
	var speed := float(a.cfg.speed)
	if m.has("atlas"):
		Atlas.tick(a,dt)
		return
	if m.has("vault"):
		Whale.tick(a,dt)
		return
	if m.has("mother"):
		Mother.tick(a,dt)
		return
	if m.has("double"):
		Prism.tick(a,dt)
		return
	if m.has("lecture"):
		Lecturer.tick(a,dt)
		return
	# A burned book turns around and offers its leather covers.
	if a.cid == "open_tome" and int(m.stage) > 0:
		a.face(2.0*a.pos() - player, dt)
	elif m.has("anchors"):
		Green.turn(a, dt)
	else:
		a.face(player, dt)
	match a.cid:
		"open_tome":
			if int(m.stage) == 0:
				goal.y += 0.24 * sin(1.6 * a.age)
				if a.telegraph > 0.0 and is_instance_valid(m.get("symbol")):
					m.symbol.global_transform = _board(a)
				elif m.has("floor_until"):
					_floor_tick(a)
		"pot_heart":
			if m.has("anchors"):
				Green.tick(a, dt)
			if a.telegraph > 0.0 and is_instance_valid(m.get("sprout")):
				var t := 1.0 - a.telegraph / float(a.cfg.windup)
				var arc := float(_rules.seed_arc) * 4.0 * t * (1.0 - t)
				m.sprout.global_position = a.pos().lerp(m.seed,t) + Vector3.UP * arc
				m.sprout.rotation.z = TAU*t
		"forgotten_lecturer":
			if a.telegraph > 0.0 and m.lesson != "":
				var strokes: Array = m.marks
				if not strokes.is_empty():
					var board: Node3D = strokes[0]
					board.global_transform = _board(a)
					var progress := 1.0 - a.telegraph / float(_rules.chalk_seconds)
					for i in board.get_child_count():
						board.get_child(i).visible = i <= progress * board.get_child_count()
			elif m.has("paper") and m.lesson != "":
				# A physical stagger can interrupt a tell without calling fire().
				# Remove the old chalk before the same question is attempted again.
				_clear_marks(a)
				m.wrong_spell = null
				m.lesson = ""
				d.status_until = d.clock
		"ink_whale":
			if _swimming(a):
				return
			goal = _breach(a, m.current)
			if a.telegraph > 0.0:
				goal.y += float(_rules.whale_breach_lift_m)
		"moth_mother":
			goal.z += float(_rules.moth_sway_m[0]) * sin(a.age)
			goal.y += float(_rules.moth_sway_m[1]) * cos(2.0 * a.age)
			var line: Stroke = d.yard.caster.stroke
			var pause: bool = line != null and not line.times.is_empty() and d.yard.caster.stroke_time() - line.times[-1] >= Tuning.f("casting.comma_pause_s")
			m.drawing_time = float(m.drawing_time) + dt if d.drawing() and not pause else 0.0
			var flutter := float(_rules.line_time) * 0.5
			if float(m.drawing_time) >= flutter and float(m.drawing_time) - dt < flutter:
				d.flash(d.hand(), GOLD, 0.15)
			if float(m.drawing_time) >= float(_rules.line_time):
				d.flash(d.hand(), GOLD)
				d.cancel()
				d.note("Moths ate the line. Cast a quick Water spell.")
				m.drawing_time = 0.0
		"mirror_double":
			goal.z = clampf(2.0 * a.home.z - player.z, -float(_rules.double_lane_m), float(_rules.double_lane_m))
		"devouring_cloud":
			if m.has("storm"):
				Storm.tick(a, dt)
				return
			_cloud(a)
			goal.y += float(_rules.cloud_bob_m) * sin(a.age)
	a.seek(goal, speed, dt)
	if a.telegraph > 0.0 or a.age < a.next_attack:
		return
	# The Master greenhouse alternates the floor lanes and the pot's
	# own attacks. Already committed seeds and waves still finish.
	if m.has("anchors") and d.challenge and d.challenge.phase in ["tell","fire"]:
		return
	if a.cid == "open_tome" and int(m.stage) > 0:
		return
	if a.cid == "devouring_cloud" and m.hungry:
		return
	m.target = player
	var seconds := float(a.cfg.windup)
	match a.cid:
		"open_tome":
			_page(a, player)
		"forgotten_lecturer":
			seconds = float(_rules.chalk_seconds)
			var paper: Array = m.get("paper", LESSON)
			m.lesson = paper[int(m.stage) % paper.size()]
			_trace(a, String(m.lesson))
			d.note("Copy %s before the chalk stops!  %d/%d", [d.glyph(m.lesson), int(m.stage), _chalk_goal(a)])
			if m.has("paper"):
				d.status_until = d.clock + seconds
		"devouring_cloud":
			if d.activity == "expert":
				_storm_tell(a, player)
		"mirror_double":
			if m.queue.is_empty():
				m.queue = m.pattern.duplicate()
			m.echo = null if m.queue.is_empty() else m.queue.pop_front()
			if m.echo != null:
				m.copied = m.echo.spec.subject
			_counter_hint(a)
		"pot_heart":
			if m.has("anchors") and Green.warn_attack(a):
				return
			var toward := (a.pos() - player) * Vector3(1,0,1)
			var side := Vector3.UP.cross(toward.normalized())
			var seed := player + toward.normalized() * float(_rules.seed_range) + side * float(_rules.seed_side_m) * (1.0 if int(m.turn) % 2 == 0 else -1.0)
			seed.y = 0.06
			m.seed = seed
			m.sprout = _group(a, a.pos())
			m.marks.append(m.sprout)
			_box(m.sprout, Vector3.ZERO, Vector3(0.22,0.32,0.22), GOLD)
			_box(m.sprout, Vector3(0.1,0.20,0), Vector3(0.23,0.07,0.10), LEAF)
			d.flash(seed, LEAF, 0.6)
	d.warn(a, seconds)


static func fire(a: Creature) -> void:
	if a.memory.has("lecture"):
		Lecturer.fire(a)
		return
	if a.memory.has("double"):
		Prism.fire(a)
		return
	if a.memory.has("mother"):
		Mother.fire(a)
		return
	if a.memory.has("vault"):
		Whale.fire(a)
		return
	if a.memory.has("atlas"):
		Atlas.fire(a)
		return
	if a.memory.has("storm"):
		Storm.fire(a)
		return
	var d = a.director
	var m := a.memory
	a.next_attack = a.age + float(a.cfg.interval)
	var target: Vector3 = m.target
	match a.cid:
		"open_tome":
			if int(m.stage) == 0:
				var page: String = PAGES[int(m.turn) % PAGES.size()]
				d.shoot_from(a, _board(a).origin, page, target)
				_clear_marks(a)
				_floor(a, page)
				m.turn = int(m.turn) + 1
				return
		"forgotten_lecturer":
			if m.wrong_spell != null:
				d.projectiles.replay(a, m.wrong_spell, target)
				m.wrong_spell = null
			elif m.lesson != "":
				d.shoot_from(a, _board(a).origin, m.lesson, target)
			m.lesson = ""
			if m.has("paper"):
				a.next_attack = a.age + float(_rules.lecturer_rest_s)
		"ink_whale":
			d.shoot(a, "water", target, float(_rules.whale_shot_power))
			if m.pools.size() > 1:
				_dive(a)
		"moth_mother":
			d.shoot(a, "fire", target)
		"mirror_double":
			if m.echo != null:
				d.projectiles.replay(a, m.echo, target)
			else:
				d.shoot(a, m.copied, target)
			if not m.queue.is_empty():
				a.next_attack = a.age + float(_rules.double_chain_s)
		"pot_heart":
			if m.get("heart_hits", 0) > 0:
				a.next_attack = a.age + float(a.cfg.interval) * Green.BARE_CADENCE
			if m.get("phase_move", "") != "":
				Green.fire_attack(a)
			elif m.get("snare", false):
				Green.fire_snare(a)
			else:
				_grow(a)
				d.shoot(a, "earth", target)
		"devouring_cloud":
			d.shoot(a, "lightning", target, 1.0 + float(m.charges) * float(_rules.per_charge))
	m.turn = int(m.turn) + 1
	_clear_marks(a)


static func cast(a: Creature, school: String, _form: String, _power: float, _aim: Vector3, _payload: String) -> void:
	var d = a.director
	var m := a.memory
	if m.has("anchors"):
		Green.release(a, school, _form, _aim)
	if m.has("storm"):
		Storm.on_release(a, d.last_cast)
	if m.has("atlas"):
		Atlas.release(a,d.last_cast)
	if m.has("vault"):
		if "water" in [school,_payload]:
			Whale.wash(a)
		elif school=="air" and _form=="burst":
			Whale.fan(a,d.last_cast)
	if m.has("mother"):
		Mother.release(a,school,_form,_aim,_payload)
	if m.has("lecture"):
		# The course marks the actual release in Lecturer.judged().
		return
	if m.has("double"):
		Prism.release(a,d.last_cast)
		return
	if a.cid == "mirror_double" and d.last_cast != null:
		m.pattern.append(d.last_cast)
		if m.pattern.size() > int(_rules.replays):
			m.pattern.pop_front()
	if a.cid != "forgotten_lecturer" or m.lesson == "" or a.telegraph <= 0.0:
		return
	if m.wrong_spell != null:
		return
	if school != m.lesson:
		m.wrong_spell = d.last_cast
		d.note("Wrong glyph. Dodge the returning spell!")
		var warning := float(_rules.lecturer_wrong_telegraph_s)
		a.telegraph = warning if m.has("paper") else minf(a.telegraph, warning)
		return
	# The copy leaves the player's wand paid for by the lecturer. A wrong
	# copy instead travels back with its original form and payload.
	if d.last_cast != null:
		var paid: float = d.last_cast.mana_before - d.last_cast.mana_after
		d.caster.pool.mana = minf(Tuning.f("mana.max"), d.caster.pool.mana + maxf(0.0, paid))
	m.lesson = ""
	m.stage = int(m.stage) + 1
	d.flash(a.pos(), COOL, float(_rules.lecturer_flash_m))
	a.telegraph = 0.0
	a.next_attack = a.age + float(_rules.lecturer_rest_s)
	_clear_marks(a)
	if int(m.stage) >= _chalk_goal(a):
		d.defeat(a)
	else:
		d.note("Spell stolen! Watch the next glyph.")


## A false solution can still dislodge ordinary cells. The interactive
## material itself stays intact until its own puzzle step has been met.
static func protects(a: Creature, school: String, _at: Vector3, payload: String) -> bool:
	var part: String = a.last_part
	var stage := int(a.memory.stage)
	var elements := [school, payload]
	match a.cid:
		# Preserve a hittable target even after repeated failed solutions.
		"devouring_cloud":
			return part == "vortex"
		"mirror_double":
			if a.memory.has("double"):
				return part in ["prism","mantle","collar","clasp"]
			return part == "prism"
		"forgotten_lecturer":
			if a.memory.has("lecture"):
				return part in ["slate","mantle","easel","head"]
			return part == "slate"
		"open_tome":
			if a.memory.has("atlas"):
				return part == "bookmark" or part in Atlas.BINDINGS
			return part == "bookmark" or (stage == 0 and part in ["right_binding", "left_binding", "spine"])
		"pot_heart":
			if a.memory.has("anchors"):
				return part in ["roots", "glass_pot", "heart", "bough", "hanging_chain"]
			return part in ["roots", "glass_pot"] or (stage < 2 and part == "heart")
		"moth_mother":
			if a.memory.has("mother"):
				return part in Mother.FRAME
			return part == "lantern" and "water" not in elements
		"ink_whale":
			if a.memory.has("vault"):
				return part == "whale" or (a.memory.pools.size() > 1 and not a.memory.exhausted)
			return part == "whale" and (a.memory.mode != "breach" or a.memory.pools.size() > 1)
	return false


static func hit(a: Creature, school: String, _form: String, _power: float, at: Vector3, _direction: Vector3, payload: String) -> void:
	var d = a.director
	var m := a.memory
	if m.has("mother"):
		# Beam pulses need to contact the wick continuously for a douse.
		Mother.hit(a,school,_form,_power,at,payload)
		return
	# Several shots of the same school may arrive out of order. A single
	# spell never completes two successive steps, even in a sustained beam.
	var part: String = a.last_part
	if a.last_spell_id > 0:
		if m.resolved.has(a.last_spell_id):
			return
		m.resolved.append(a.last_spell_id)
		if m.resolved.size() > 32:
			m.resolved.pop_front()
	var elements := [school, payload]
	if m.has("atlas"):
		Atlas.hit(a,school,_form,_power,at,payload)
		return
	if m.has("vault"):
		Whale.hit(a,school,payload,at)
		return
	if m.has("double"):
		Prism.hit(a,school,_form,_power,at,_direction,payload)
		return
	if m.has("lecture"):
		Lecturer.hit(a,school,at,payload)
		return
	if m.has("anchors"):
		var before := int(m.heart_hits)
		Green.hit(a, school, _form, at, payload)
		if a.alive and before != m.heart_hits:
			_clear_marks(a)
			m.erase("sprout")
		return
	match a.cid:
		"open_tome":
			if int(m.stage) > 0:
				if part in ["left_binding", "right_binding", "spine"]:
					d.defeat(a)
				else:
					d.note("Bookmark burned. Strike the exposed cover!")
			elif "fire" in elements and part == "bookmark":
				a.telegraph = 0.0
				m.stage = 1
				_clear_marks(a)
				d.flash(at, Color("ff7733"), 0.65)
				a.sever_piece("bookmark")
				d.note("Bookmark burned. Strike the exposed cover!")
			else:
				d.note("Fire burns the bookmark.")
		"ink_whale":
			if m.mode == "breach" and m.pools.size() == 1 and part in ["whale", "dorsal", "eye_near", "eye_far", "fin_near", "fin_far"]:
				d.defeat(a)
			else:
				d.note("One exit left. Strike the whale!" if m.pools.size() == 1 else "Seal the ink pools with Ice or Fire. Leave one open.")
		"moth_mother":
			# The front panes have a gold lattice. A bolt wider than the pane
			# can contact the lattice first. Both are part of the lit lamp.
			if part in ["lantern", "filigree"] and "water" in elements:
				d.flash(at, COOL, 0.9)
				d.defeat(a)
			else:
				d.note("Douse the flame with Water.")
		"mirror_double":
			if _counter(String(m.copied)) in elements:
				m.stage = int(m.stage) + 1
				d.flash(at, VIOLET, 0.7)
				if int(m.stage) >= int(_rules.mirrors):
					d.defeat(a)
					return
				m.queue.clear()
				m.copied = school
				a.telegraph = 0.0
				a.next_attack = a.age + float(a.cfg.interval)
			_counter_hint(a)
		"pot_heart":
			if int(m.stage) == 0:
				if part == "roots" and ("telekinesis" in elements or "levitation" in elements):
					m.stage = 1
					a.sever_piece("roots")
					d.flash(at, VIOLET, 0.6)
					d.note("Root lifted. Break the glass with Earth or Ice.")
				else:
					d.note("Lift a root with Telekinesis first.")
			elif int(m.stage) == 1:
				if part == "glass_pot" and ("earth" in elements or "ice" in elements or "sound" in elements):
					m.stage = 2
					a.sever_piece("glass_pot")
					d.flash(at, COOL, 0.6)
					d.note("Glass shattered. Strike the exposed heart!")
				else:
					d.note("Break the glass with Earth or Ice.")
			elif part == "heart":
				d.defeat(a)
			else:
				d.note("Glass shattered. Strike the exposed heart!")
		"devouring_cloud":
			if m.has("storm"):
				Storm.hit(a, school, _form, at, payload)
			else:
				_absorb(a, elements, at)


static func _counter(school: String) -> String:
	return String(_counters.get(school, "water"))


static func _counter_hint(a: Creature) -> void:
	var d = a.director
	var school: String = a.memory.copied
	d.note("Mirror: %s. Counter with %s.  %d/%d", [d.glyph(school), d.glyph(_counter(school)), int(a.memory.stage), int(_rules.mirrors)])


## Forked amber bolts point at the original aim. The shot is an ordinary
## moving projectile, so a sidestep, a Ward or fresh cover can still stop it.
static func _storm_tell(a: Creature, aim: Vector3) -> void:
	var mark := _group(a, Vector3(aim.x,0.036,aim.z))
	a.memory.marks.append(mark)
	var axis := a.pos()-aim
	mark.rotation.y = atan2(axis.x,axis.z)
	for s: float in [-1.0, 1.0]:
		var last := Vector3(s*0.84,0,1.28)
		for point: Vector3 in [Vector3(s*0.33,0,0.66),Vector3(s*0.61,0,0.65),Vector3(s*0.16,0,0.06)]:
			var step := point-last
			var edge := _box(mark,(point+last)*0.5,Vector3(0.069,0.031,step.length()+0.022),GOLD)
			edge.rotation.y = atan2(step.x,step.z)
			last = point


static func _cloud(a: Creature) -> void:
	var m := a.memory
	var d = a.director
	if d.activity == "expert":
		if m.hungry:
			# Never close the solution while a lane is crossing the floor.
			if a.age < float(m.cool_until) or (d.challenge and d.challenge.phase in ["tell","fire"]):
				return
			m.hungry = false
			m.fed = a.age
			a.next_attack = a.age
			d.note("Stop feeding the storm. Wait for its core to cool.")
		elif a.telegraph > 0.0:
			return
		elif not m.marks.is_empty():
			_clear_marks(a)  # the windup was physically interrupted
	if not m.hungry and a.age - float(m.fed) >= float(_rules.fast):
		if d.activity == "expert":
			m.cool_until = a.age + float(a.cfg.interval)
		m.hungry = true
		m.charges = 0
		a.telegraph = 0.0
		a.director.flash(a.pos(), COOL, 1.0)
		a.director.note("Storm starved! Chain Water and Fire in one spell.")
		if d.activity == "expert":
			d.status_until = d.clock + float(a.cfg.interval)


static func _absorb(a: Creature, elements: Array, at: Vector3) -> void:
	var m := a.memory
	var d = a.director
	if m.hungry and "fire" in elements and "water" in elements:
		d.flash(at, Color.WHITE, 1.3)
		d.defeat(a)
		return
	m.hungry = false
	m.fed = a.age
	# Wind up a lightning discharge immediately. Waiting for the ordinary
	# attack interval would let the cloud go hungry before it could retaliate.
	a.next_attack = a.age
	m.charges = mini(int(m.charges) + 1, int(_rules.charge_cap))
	d.flash(at, VIOLET, 0.6)
	d.note("It fed on your spell. Stop casting until the storm cools.")


static func root_hit(area: Area3D, spec: SpellSpec, at: Vector3, serial := 0) -> void:
	Green.root_hit(area, spec, at, serial)


static func updraft(actors: Array, spec: SpellSpec, at: Vector3) -> void:
	Green.updraft(actors, spec, at)


static func _grow(a: Creature) -> void:
	var m := a.memory
	if not m.has("seed"):
		return
	var seed: Vector3 = m.seed
	var p: Vector3 = a.director.player()
	if p.distance_to(seed) < float(_rules.seed_clear_m[0]) or a.pos().distance_to(seed) < float(_rules.seed_clear_m[1]):
		return
	for old in m.seeds:
		if is_instance_valid(old) and not old.broken and old.global_position.distance_to(seed) < float(_rules.seed_clear_m[2]):
			return
	var box := BoxShape3D.new()
	var size: Array = _rules.screen_size_m
	box.size = Vector3(size[0], size[1], size[2])
	var yaw := atan2(p.x - seed.x, p.z - seed.z)
	var wall := Breakable.make(a, "ac_wood_screen", "wood", a.to_local(seed), yaw, box, Vector3(0, 0.5 * box.size.y, 0), [], {}, not a.director.yard.headless)
	preload("res://scripts/creatures/pot_trellis.gd").dress(wall)
	wall.solid_rubble = true
	m.seeds.append(wall)
	if m.seeds.size() > int(_rules.screens):
		var old = m.seeds.pop_front() # (it may have been broken and swept away already)
		if is_instance_valid(old):
			old.queue_free()
	a.director.flash(seed, LEAF, 0.6)


static func _group(a: Creature, at: Vector3) -> Node3D:
	var group := Node3D.new()
	a.add_child(group)
	group.top_level = true
	group.global_position = at
	return group


static func _box(group: Node3D, at: Vector3, size: Vector3, tint: Color) -> MeshInstance3D:
	var box := BoxMesh.new()
	box.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.emission_enabled = true
	mat.emission = tint
	mat.emission_energy_multiplier = 1.6
	box.material = mat
	var mesh := MeshInstance3D.new()
	group.add_child(mesh)
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh.position = at
	mesh.mesh = box
	return mesh


static func _clear_marks(a: Creature) -> void:
	for mark in a.memory.marks:
		if is_instance_valid(mark):
			mark.queue_free()
	a.memory.marks.clear()
	a.memory.erase("floor_until")


static func _page(a: Creature, p: Vector3) -> void:
	_clear_marks(a)
	var page: String = PAGES[int(a.memory.turn) % PAGES.size()]
	_trace(a, page)
	var group := _group(a, Vector3(p.x, 0.035, p.z))
	a.memory.marks.append(group)
	var half := float(_rules.floor_half_width)
	var length := float(_rules.floor_length)
	var color := Color("ff5521") if page == "fire" else COOL
	if page == "earth":
		color = GOLD
		a.director.note("Bridge page! Stay between the gold lines.")
	else:
		a.director.note("Lava page! Step aside." if page == "fire" else "Flood page! Step aside.")
	for signum in [-1, 1]:
		_box(group, Vector3(0,0,half * signum), Vector3(length,0.025,0.06), color)
	for i in 11:
		var x := length * (i / 10.0 - 0.5)
		_box(group, Vector3(x,0,0), Vector3(0.1,0.02,half * 1.92), color)


# The page remains dangerous for the full interval, even to a wizard who
# walked in after the cast. The gold planks are a solid, raised crossing.
static func _floor(a: Creature, page: String) -> void:
	var m := a.memory
	m.floor_until = a.age + float(_rules.floor_seconds)
	m.page = page
	m.struck = false
	var center: Vector3 = m.target
	center.y = 0.0
	var floor_ := _group(a, center)
	m.marks.append(floor_)
	var width := 2.0 * float(_rules.floor_half_width)
	var length := float(_rules.floor_length)
	var tile := Vector3(length/12.0 - 0.018, 0.065, width)
	var tint := Color("b13413") if page == "fire" else Color("155da4")
	if page == "earth":
		var bridge := StaticBody3D.new()
		bridge.collision_layer = VoxelPart.LAYER_WORLD
		var collider := CollisionShape3D.new()
		var deck := BoxShape3D.new()
		deck.size = Vector3(length, tile.y, width)
		collider.shape = deck
		collider.position.y = 0.5*tile.y
		bridge.add_child(collider)
		floor_.add_child(bridge)
		tint = Color("936436")
	for i in 12:
		var center_x := length * ((i+0.5)/12.0-0.5)
		_box(floor_, Vector3(center_x,0.5*tile.y,0), tile, tint.lightened(0.07*(i%2)))
	var edge := GOLD if page == "earth" else (COOL if page == "water" else Color("ff6d1f"))
	for side in [-1, 1]:
		_box(floor_, Vector3(0,tile.y,side*width*0.5), Vector3(length,0.025,0.06), edge)
	_floor_tick(a)


static func _floor_tick(a: Creature) -> void:
	var m := a.memory
	if a.age >= float(m.floor_until):
		_clear_marks(a)
		return
	var p: Vector3 = a.director.player()
	var inside := absf(p.z - m.target.z) <= float(_rules.floor_half_width)
	if absf(p.x - m.target.x) > float(_rules.floor_length)*0.5 or p.y >= float(_rules.floor_reach_m):
		return
	if inside == (m.page == "earth"):
		return
	if m.page == "water":
		a.director.disrupt("slow", float(_rules.floor_slow), float(_rules.floor_slow_amount))
	elif not m.struck:
		m.struck = true
		a.director.strike_at(Vector3(p.x,0,p.z), m.page, float(_rules.floor_power))


static func _board(a: Creature) -> Transform3D:
	if a.cid == "open_tome":
		var leaf: Node3D = a.visual.get_node("left_pages")
		return leaf.global_transform.translated_local(Vector3(0,0.44,0.75)).rotated_local(Vector3.RIGHT,-0.55)
	# Anchor the stroke to the upper right of the physical chalkboard.
	return a.visual.global_transform.translated_local(Vector3(0.84, 0.32, 0.035))


static func _trace(a: Creature, school: String) -> void:
	var board := _group(a, a.pos())
	board.global_transform = _board(a)
	a.memory.marks.append(board)
	var page := a.cid == "open_tome"
	if page:
		a.memory.symbol = board
	var color := Caster.school_color(school) if page else COOL
	# Use the recognizer's canonical stroke in its own drawing order. Reveal
	# its small, square-section chalk segments as the telegraph counts down.
	var glyph := GlyphShapes.build(String(_symbols[school]))
	var bounds := Rect2(glyph[0], Vector2.ZERO)
	for point in glyph:
		bounds = bounds.expand(point)
	var factor := 1.20 / maxf(bounds.size.x, bounds.size.y)
	var last := glyph[0]
	for i in range(1, glyph.size()):
		if last.distance_to(glyph[i]) < 0.075 and i+1 < glyph.size():
			continue
		var step := glyph[i] - last
		var center := ((glyph[i] + last) * 0.5 - bounds.get_center()) * factor
		var segment := _box(board, Vector3(center.x,-center.y,0), Vector3(step.length() * factor + 0.04,0.085,0.07), color)
		segment.rotation.z = -step.angle()
		segment.visible = page
		last = glyph[i]


## Portals are spell targets, not decorations. Their normals point out into
## the room. Sealing a portal never requires hitting the whale's body.
static func _spawn_pools(a: Creature) -> void:
	var m := a.memory
	var r := float(_rules.blot_radius)
	var depth := float(_rules.pool_depth)
	var edge := Tuning.f("court.size_z_m") * 0.5
	var h := Tuning.f("court.wall_h_m") * 0.5
	var positions := [
		Vector3(a.home.x, 0.04, a.home.z),
		Vector3(float(_rules.wall_blot_x), h, edge-0.09),
		Vector3(float(_rules.ground_blot_x), 0.04, -float(_rules.blot_spacing))
	]
	m.pools = []
	m.mode = "breach"
	for i in positions.size():
		var pool := Area3D.new()
		var volume := CollisionShape3D.new()
		var disk := CylinderShape3D.new()
		disk.radius = r
		disk.height = depth
		volume.shape = disk
		pool.add_child(volume)
		pool.name = "InkGate%d" % i
		pool.set_meta("pool_owner", a)
		pool.collision_layer = SpellLayers.LAYER_SPELL
		pool.collision_mask = 0
		pool.monitoring = false
		a.add_child(pool)
		pool.top_level = true
		pool.global_position = positions[i]
		if i == 1:
			pool.rotation.x = -PI * 0.5
		for j in 4:
			var plate := _box(pool, Vector3.ZERO, Vector3(1.46*r, 0.05, 1.46*r), INK)
			plate.rotation.y = j * PI / 8.0
		for j in 14:
			var theta := TAU * j / 14.0
			var point := Vector3(cos(theta) * r, 0.04, sin(theta) * r)
			var spark := _box(pool, point, Vector3(0.07,0.05,0.27), COOL)
			spark.rotation.y = -theta
		m.pools.append(pool)
	m.current = m.pools[0]


static func pool_hit(a: Creature, pool: Area3D, school: String, payload: String, at: Vector3) -> void:
	var m := a.memory
	if m.has("vault"):
		var spec := SpellSpec.new()
		spec.subject = school
		spec.payload = payload
		spec.form = "bolt"
		Whale.seal(a,pool,spec,at)
		return
	if a.cid != "ink_whale" or not m.pools.has(pool) or m.pools.size() <= 1:
		return
	var elements := [school, payload]
	if "fire" not in elements and "ice" not in elements:
		a.director.note("Seal the ink pools with Ice or Fire. Leave one open.")
		return
	if m.current == pool and m.mode == "breach":
		_dive(a)
	m.pools.erase(pool)
	if m.current == pool:
		# The destination closed in transit. Finish the dive if it has
		# started. A half-emerged whale retreats through the same opening
		# before swimming, so it never cuts across the room in midair.
		m.current = m.pools[0]
		if m.mode == "surface":
			m.mode = "dive"
			m.since = a.age
			m.from = a.pos()
			m.mouth = pool.global_position
			m.to = _under(a, pool)
		elif m.mode == "swim":
			m.since = a.age
			m.from = a.pos()
			m.mouth = m.wake.global_position
	pool.collision_layer = 0
	pool.queue_free()
	a.director.flash(at, COOL if "ice" in elements else GOLD, 1.1)
	a.director.note("One exit left. Strike the whale!" if m.pools.size() == 1 else "Seal one more pool with Ice or Fire.")


static func _breach(a: Creature, pool: Area3D) -> Vector3:
	var normal := pool.global_basis.y
	var p := pool.global_position
	if normal.y < 0.5:
		p += normal * (a.extent.z * 0.5 + 1.0)
	p.y = maxf(float(a.cfg.lift), a.extent.y * 0.5)
	return p


static func _under(a: Creature, pool: Area3D) -> Vector3:
	var p := pool.global_position - pool.global_basis.y * (maxf(a.extent.x, a.extent.y) * 0.6)
	if pool.global_basis.y.y < 0.5:
		p.y -= a.extent.y * 0.35
	return p


static func _dive(a: Creature) -> void:
	var m := a.memory
	a.telegraph = 0.0
	m.mode = "dive"
	m.since = a.age
	m.from = a.pos()
	m.mouth = m.current.global_position
	m.to = _under(a, m.current)
	m.current = m.pools[(m.pools.find(m.current) + 1) % m.pools.size()]
	m.bodies = []
	for body: VoxelPart in a.parts:
		if body.severed or body.alive_count <= 0:
			continue
		m.bodies.append([body, body.collision_layer, body.collision_mask])
		body.collision_layer = 0
		body.collision_mask = 0
		body.freeze = true
		body.linear_velocity = Vector3.ZERO
		body.angular_velocity = Vector3.ZERO
	# A ripple travels over the stone along the submerged path.
	m.wake = _group(a, m.mouth)
	for i in 5:
		var radius := 0.18 - 0.023*i
		_box(m.wake, Vector3(0,0,0.22*i), Vector3.ONE * radius, COOL if i == 0 else INK)


static func _swimming(a: Creature) -> bool:
	var m := a.memory
	if m.mode == "breach":
		return false
	var pool: Area3D = m.current
	var phase := clampf((a.age - float(m.since)) / float(_rules["submerge" if m.mode == "dive" else m.mode]), 0.0, 1.0)
	var u := smoothstep(0.0,1.0,phase)
	var goal := _under(a, pool)
	var p: Vector3 = m.from
	var wake: Node3D = m.wake
	match m.mode:
		"dive":
			p = p.lerp(m.to, u)
			if phase >= 1.0:
				a.visual.hide()
				m.mode = "swim"
		"swim":
			p = p.lerp(goal, u)
			var from: Vector3 = m.mouth
			var to := pool.global_position
			var foot := Vector3(from.x, 0.08, from.z)
			var end := Vector3(to.x, 0.08, to.z)
			if phase < 0.18:
				wake.global_position = from.lerp(foot, phase / 0.18)
			elif phase > 0.82:
				wake.global_position = end.lerp(to, (phase-0.82) / 0.18)
			else:
				wake.global_position = foot.lerp(end, (phase-0.18)/0.64)
			if phase >= 1.0:
				a.director.flash(to, INK, 0.82)
				a.visual.show()
				m.mode = "surface"
		"surface":
			p = p.lerp(_breach(a, pool), u)
			if phase >= 1.0:
				m.mode = "breach"
				wake.queue_free()
				for entry in m.bodies:
					var body: VoxelPart = entry[0]
					body.collision_layer = entry[1]
					body.collision_mask = entry[2]
					body.freeze = false
				m.bodies.clear()
				a.next_attack = a.age + float(a.cfg.interval)
	a.set_pose(Transform3D(a.torso.global_basis, p))
	if phase >= 1.0:
		m.from = p
		m.since = a.age
	return true
