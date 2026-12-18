extends RefCounted
## The seven academy puzzles (DESIGN.md, "The magical bestiary"). A chip
## always removes real matter, but the school, order and timing win the duel.
## No timers outside the director's simulation. All temporary props belong to
## the creature and leave the tree with it, including a shattered screen.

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
	m.merge({"stage": 0, "cast_id": 0, "pending_spells": {}, "resolved": {}, "turn": 0, "marks": [], "target": d.player()}, true)
	match a.cid:
		"open_tome":
			d.note("Burn the red bookmark with Fire, then strike the cover.")
		"forgotten_lecturer":
			m.lesson = ""
			a.next_attack = minf(a.next_attack, 1.0)
			d.note("Copy the glowing glyph before the lecturer finishes it.")
		"ink_whale":
			m.pools = []
			m.pool = 1
			for i in [-1, 0, 1]:
				var p := a.home
				p.y = 0.04
				p.z = clampf(p.z + float(i) * float(_rules.blot_spacing), -Tuning.f("court.size_z_m") * 0.39, Tuning.f("court.size_z_m") * 0.39)
				var blot := _group(a, p)
				for j in 3:
					var plate := _box(blot, Vector3.ZERO, Vector3(2.6, 0.04, 2.6), INK)
					plate.rotation.y = j * PI / 6.0
				m.pools.append(blot)
			d.note("Hit with Ice or Fire at each breach. Seal all but one ink pool.")
		"moth_mother":
			m.drawing_time = 0.0
			d.note("Short strokes evade the swarm. Douse the lantern with Water.")
		"mirror_double":
			m.copied = "fire"
			m.queue = []
			m.pattern = []
			_counter_hint(a)
		"pot_heart":
			m.seeds = []
			d.note("Lift a root with Telekinesis, then shatter the glass.")
		"devouring_cloud":
			m.fed = a.age
			m.charges = 0
			m.first = ""
			m.hungry = false
			m.paired_by = 0.0
			d.note("Stop feeding the storm. Wait for its core to cool.")


static func tick(a: Creature, dt: float) -> void:
	var d = a.director
	var m := a.memory
	var goal := a.home
	if float(a.cfg.lift) <= 0.0:
		goal.y = 0.0
	var player: Vector3 = d.player()
	var speed := float(a.cfg.speed)
	a.face(player, dt)
	match a.cid:
		"open_tome":
			if int(m.stage) == 0:
				goal.y += 0.24 * sin(1.6 * a.age)
		"forgotten_lecturer":
			if a.telegraph > 0.0 and m.lesson != "":
				var strokes: Array = m.marks
				if not strokes.is_empty():
					var board: Node3D = strokes[0]
					board.global_position = a.pos() + Vector3.UP * (a.extent.y * 0.5 + 0.95)
					var progress := 1.0 - a.telegraph / float(_rules.chalk_seconds)
					for i in board.get_child_count():
						board.get_child(i).visible = i <= progress * board.get_child_count()
		"ink_whale":
			var exit: Node3D = m.pools[m.pool]
			goal = exit.global_position
			goal.y = maxf(float(a.cfg.lift), a.extent.y * 0.5)
			if a.telegraph > 0.0:
				goal.y += 0.8
		"moth_mother":
			goal.z += 1.45 * sin(a.age)
			goal.y += 0.32 * cos(2.0 * a.age)
			m.drawing_time = float(m.drawing_time) + dt if d.drawing() else 0.0
			var flutter := float(_rules.line_time) * 0.5
			if float(m.drawing_time) >= flutter and float(m.drawing_time) - dt < flutter:
				d.flash(d.hand(), GOLD, 0.15)
			if float(m.drawing_time) >= float(_rules.line_time):
				d.flash(d.hand(), GOLD)
				d.cancel()
				d.note("Moths ate the line. Cast a quick Water spell.")
				m.drawing_time = 0.0
		"mirror_double":
			goal.z = clampf(2.0 * a.home.z - player.z, -4.5, 4.5)
		"devouring_cloud":
			_cloud(a)
			goal.y += 0.32 * sin(a.age)
	a.seek(goal, speed, dt)
	if a.telegraph > 0.0 or a.age < a.next_attack:
		return
	if a.cid == "open_tome" and int(m.stage) > 0:
		return
	m.target = player
	var seconds := float(a.cfg.windup)
	match a.cid:
		"open_tome":
			_page(a, player)
		"forgotten_lecturer":
			seconds = float(_rules.chalk_seconds)
			m.lesson = LESSON[int(m.stage) % LESSON.size()]
			_trace(a, String(m.lesson))
			d.note("Copy %s before the chalk stops!  %d/%d", [d.glyph(m.lesson), int(m.stage), int(_rules.chalk_rounds)])
		"mirror_double":
			if m.queue.is_empty():
				m.queue = m.pattern.duplicate()
				if m.queue.is_empty():
					m.queue.append(m.copied)
			m.copied = m.queue.pop_front()
			_counter_hint(a)
		"pot_heart":
			var toward := (a.pos() - player) * Vector3(1,0,1)
			var side := Vector3.UP.cross(toward.normalized())
			var seed := player + toward.normalized() * float(_rules.seed_range) + side * (1.6 if int(m.turn) % 2 == 0 else -1.6)
			seed.y = 0.06
			m.seed = seed
			d.flash(seed, LEAF, 0.6)
	d.warn(a, seconds)


static func fire(a: Creature) -> void:
	var d = a.director
	var m := a.memory
	a.next_attack = a.age + float(a.cfg.interval)
	var target: Vector3 = m.target
	match a.cid:
		"open_tome":
			if int(m.stage) == 0:
				var page: String = PAGES[int(m.turn) % PAGES.size()]
				var p: Vector3 = d.player()
				var inside := absf(p.z - target.z) <= float(_rules.floor_half_width)
				var nearby := absf(p.x - target.x) <= float(_rules.floor_length) * 0.5 and p.y < 2.1
				if nearby and (inside != (page == "earth")):
					if page == "water":
						d.disrupt("slow", float(_rules.floor_slow), 0.6)
					else:
						d.strike(a, page, 0.7)
				d.shoot(a, page, target)
		"forgotten_lecturer":
			if m.lesson != "":
				d.shoot(a, m.lesson, target)
				m.lesson = ""
		"ink_whale":
			d.shoot(a, "water", target, 1.25)
			if m.pools.size() > 1:
				m.pool = (int(m.pool) + 1) % m.pools.size()
				d.flash(m.pools[m.pool].global_position, INK, 0.8)
		"moth_mother":
			d.shoot(a, "fire", target)
		"mirror_double":
			d.shoot(a, m.copied, target)
			if not m.queue.is_empty():
				a.next_attack = a.age + 0.3
		"pot_heart":
			_grow(a)
			d.shoot(a, "earth", target)
		"devouring_cloud":
			d.shoot(a, "lightning", target, 1.0 + float(m.charges) * float(_rules.per_charge))
	m.turn = int(m.turn) + 1
	_clear_marks(a)


static func cast(a: Creature, school: String, form: String, _power: float, _aim: Vector3, _payload: String) -> void:
	var d = a.director
	var m := a.memory
	m.cast_id = int(m.cast_id) + 1
	m.pending_spells[school + "/" + form] = m.cast_id
	if a.cid == "mirror_double":
		var start := maxi(0, d.history.size() - int(_rules.replays))
		m.pattern = d.history.slice(start)
	if a.cid != "forgotten_lecturer" or m.lesson == "" or a.telegraph <= 0.0:
		return
	if school != m.lesson:
		d.note("Wrong glyph. Dodge the returning spell!")
		a.telegraph = minf(a.telegraph, 0.45)
		return
	m.lesson = ""
	m.stage = int(m.stage) + 1
	d.flash(a.pos(), COOL, 0.85)
	a.telegraph = 0.0
	a.next_attack = a.age + 1.15
	_clear_marks(a)
	if int(m.stage) >= int(_rules.chalk_rounds):
		d.defeat(a)
	else:
		d.note("Spell stolen! Watch the next glyph.")


static func hit(a: Creature, school: String, form: String, _power: float, at: Vector3, _direction: Vector3, payload: String) -> void:
	var d = a.director
	var m := a.memory
	# Multiple shards of the same cast cannot advance two puzzle steps.
	# Guard each spell independently so overlapping Water and Fire shots
	# resolve even if both left the wand before the first made contact.
	var key := school + "/" + form
	if m.pending_spells.has(key):
		if m.resolved.get(key, -1) == m.pending_spells[key]:
			return
		m.resolved[key] = m.pending_spells[key]
	var elements := [school, payload]
	match a.cid:
		"open_tome":
			if int(m.stage) > 0:
				d.defeat(a)
			elif "fire" in elements:
				a.telegraph = 0.0
				m.stage = 1
				_clear_marks(a)
				d.flash(a.pos() - Vector3.UP * a.extent.y * 0.33, Color("ff7733"), 0.65)
				_hide(a, "bookmark")
				d.note("Bookmark burned. Strike the exposed cover!")
			else:
				d.note("Fire burns the bookmark.")
		"ink_whale":
			if m.pools.size() == 1:
				d.defeat(a)
			elif "fire" in elements or "ice" in elements:
				var pool: Node3D = m.pools.pop_at(m.pool)
				d.flash(pool.global_position, COOL if "ice" in elements else GOLD, 1.1)
				pool.queue_free()
				m.pool = int(m.pool) % m.pools.size()
				a.stagger = 0.32
				d.note("One exit left. Strike the whale!" if m.pools.size() == 1 else "Seal one more pool with Ice or Fire.")
			else:
				d.note("Ice or Fire seals the pool under the whale.")
		"moth_mother":
			if "water" in elements:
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
				if "telekinesis" in elements or "levitation" in elements:
					m.stage = 1
					_hide(a, "roots")
					d.flash(at, VIOLET, 0.6)
					d.note("Root lifted. Break the glass with Earth or Ice.")
				else:
					d.note("Lift a root with Telekinesis first.")
			elif int(m.stage) == 1:
				if "earth" in elements or "ice" in elements or "sound" in elements:
					m.stage = 2
					_hide(a, "glass_pot")
					d.flash(at, COOL, 0.6)
					d.note("Glass shattered. Strike the exposed heart!")
				else:
					d.note("Break the glass with Earth or Ice.")
			else:
				d.defeat(a)
		"devouring_cloud":
			_absorb(a, elements, at)


static func _counter(school: String) -> String:
	return String(_counters.get(school, "water"))


static func _counter_hint(a: Creature) -> void:
	var d = a.director
	var school: String = a.memory.copied
	d.note("Mirror: %s. Counter with %s.  %d/%d", [d.glyph(school), d.glyph(_counter(school)), int(a.memory.stage), int(_rules.mirrors)])


static func _cloud(a: Creature) -> void:
	var m := a.memory
	if m.first != "" and a.age > float(m.paired_by):
		m.first = ""
		m.fed = a.age
		m.hungry = false
		a.director.note("Too late. Let the storm cool again.")
	if not m.hungry and a.age - float(m.fed) >= float(_rules.fast):
		m.hungry = true
		m.charges = 0
		a.director.flash(a.pos(), COOL, 1.0)
		a.director.note("Storm starved! Hit it with Water and Fire in quick succession.")


static func _absorb(a: Creature, elements: Array, at: Vector3) -> void:
	var m := a.memory
	var d = a.director
	if m.hungry:
		if ("fire" in elements and "water" in elements) or (m.first == "water" and "fire" in elements) or (m.first == "fire" and "water" in elements):
			d.flash(at, Color.WHITE, 1.3)
			d.defeat(a)
			return
		if m.first == "" and ("fire" in elements or "water" in elements):
			m.first = "water" if "water" in elements else "fire"
			m.paired_by = a.age + float(_rules.steam_window)
			d.note("Now Fire!" if m.first == "water" else "Now Water!")
			return
	m.first = ""
	m.hungry = false
	m.fed = a.age
	m.charges = mini(int(m.charges) + 1, int(_rules.charge_cap))
	d.flash(at, VIOLET, 0.6)
	d.note("It fed on your spell. Stop casting until the storm cools.")


static func _grow(a: Creature) -> void:
	var m := a.memory
	if not m.has("seed"):
		return
	var seed: Vector3 = m.seed
	var p: Vector3 = a.director.player()
	if p.distance_to(seed) < 1.8 or a.pos().distance_to(seed) < 2.0:
		return
	for old in m.seeds:
		if is_instance_valid(old) and not old.broken and old.global_position.distance_to(seed) < 1.2:
			return
	var box := BoxShape3D.new()
	box.size = Vector3(2.4, 1.82, 0.16)
	var yaw := atan2(p.x - seed.x, p.z - seed.z)
	var wall := Breakable.make(a, "ac_wood_screen", "wood", a.to_local(seed), yaw, box, Vector3(0,0.91,0), [], {}, not a.director.yard.headless)
	wall.solid_rubble = true
	m.seeds.append(wall)
	if m.seeds.size() > int(_rules.screens):
		var old: Breakable = m.seeds.pop_front()
		if is_instance_valid(old):
			old.queue_free()
	a.director.flash(seed, LEAF, 0.6)


static func _hide(a: Creature, part: String) -> void:
	if is_instance_valid(a.visual):
		var item := a.visual.get_node_or_null(NodePath(part)) as Node3D
		if item != null:
			item.hide()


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


static func _page(a: Creature, p: Vector3) -> void:
	var page: String = PAGES[int(a.memory.turn) % PAGES.size()]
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


static func _trace(a: Creature, school: String) -> void:
	var p := a.pos() + Vector3.UP * (a.extent.y * 0.5 + 0.95)
	var board := _group(a, p)
	a.memory.marks.append(board)
	var to_player: Vector3 = a.director.player() - p
	board.rotation.y = atan2(to_player.x, to_player.z)
	# Use the recognizer's canonical stroke in its own drawing order. Reveal
	# its small, square-section chalk segments as the telegraph counts down.
	var glyph := GlyphShapes.build(String(_symbols[school]))
	var bounds := Rect2(glyph[0], Vector2.ZERO)
	for point in glyph:
		bounds = bounds.expand(point)
	var factor := 1.7 / maxf(bounds.size.x, bounds.size.y)
	var last := glyph[0]
	for i in range(1, glyph.size()):
		if last.distance_to(glyph[i]) < 0.075 and i+1 < glyph.size():
			continue
		var step := glyph[i] - last
		var center := ((glyph[i] + last) * 0.5 - bounds.get_center()) * factor
		var segment := _box(board, Vector3(center.x,-center.y,0), Vector3(step.length() * factor + 0.04,0.085,0.07), COOL)
		segment.rotation.z = -step.angle()
		segment.visible = false
		last = glyph[i]
