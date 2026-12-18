class_name CreatureDirector
extends Node3D
## A single-player academy trial in an isolated Courtyard.  All attacks, statuses, and
## steering decisions use the project's fixed 120 Hz step, including held beams.
const Chapter = preload("res://scripts/creatures/chapter_ai.gd")
const Ordinary = preload("res://scripts/creatures/creature_ai.gd")
const Boss = preload("res://scripts/creatures/boss_ai.gd")
const Spells = preload("res://scripts/creatures/creature_spells.gd")
const Presentation = preload("res://scripts/creatures/trial_view.gd")
const TABLE := "res://data/creatures/encounters.json"

var yard: Courtyard
var wizard: Wizard
var caster: Caster
var projectiles
var active: Array[Creature] = []
var history: Array[String] = []
var clock := 0.0
var room := 0
var finished := false
var victory := false
var status := ""
var status_until := 0.0
var ward_strength := 0.0
var broken_until := 0.0
var guard_button := 0
var _view
var _effects := {}
var _pending: Array[CastEvent] = []
var _next_id := 1
var _started := false
var _rewards := {}
static var _encounters: Array = []
static var _profiles := {}
static var _names := {}
static var _art := {}
static var _balance := {}

static func encounters() -> Array:
	if _encounters.is_empty():
		var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TABLE))
		_encounters = raw.encounters
		for key in raw.balance:
			_balance[key] = float(raw.balance[key].value)
		for row: Dictionary in _encounters:
			var cfg := {"boss": row.boss}
			for k in row.stats:
				cfg[k] = float(row.stats[k].value)
			_profiles[row.id] = cfg
		var models: Array = JSON.parse_string(FileAccess.get_file_as_string("res://art/creatures/catalog.json"))
		for item: Dictionary in models:
			_art[item.id] = Vector3(item.size_m[0], item.size_m[1], item.size_m[2])
			_names[item.id] = item.en
		_names["foldling_crane"] = "Foldling"
	return _encounters


static func index_of(id: String) -> int:
	for i in encounters().size():
		if _encounters[i].id == id:
			return i
	return -1


static func open(parent: Node, index: int, headless: bool) -> CreatureDirector:
	var c := Courtyard.new()
	c.trial_room = true
	parent.add_child(c)
	c.build(headless)
	var start: Vector3 = c.spawns[0].position
	c.wizards.append(Wizard.spawn(c, start, c.spawns[1].position, Color.hex(Tuning.i("look.robe_a_hex") << 8 | 0xff), 0, "ice", "Wizard A", "adept"))
	c.play()
	var d := CreatureDirector.new()
	d.name = "CreatureDirector"
	d.room = wrapi(index, 0, encounters().size())
	d.yard = c
	d.wizard = c.wizards[0]
	d.caster = c.casting
	d.caster.symbols = GlyphBank.launch_symbols() + GlyphBank.academy_symbols()
	c.add_child(d)
	d._begin(start)
	return d


func _begin(start: Vector3) -> void:
	ward_strength = Tuning.f("defense.ward_durability")
	projectiles = Spells.new()
	projectiles.director = self
	add_child(projectiles)
	caster.cast.connect(_cast)
	if not yard.headless:
		_view = Presentation.new()
		_view.d = self
		add_child(_view)
	var row: Dictionary = _encounters[room]
	var key: String = row.id
	var cfg: Dictionary = _profiles[key]
	var first := start + Vector3.RIGHT * float(cfg.distance)
	if key == "ink_drops":
		for i in Tuning.i("creature.cap_per_wizard"):
			spawn(key, first + Vector3((i % 2) * 0.55, 0.09, (i - 2.5) * 0.67))
	elif key == "glyph_moth":
		for i in 3:
			spawn(key, first + Vector3(i * 0.3, cfg.lift + i * 0.24, (i - 1) * 1.3))
	else:
		first.y = maxf(float(cfg.lift), (_art[key] as Vector3).y * 0.5 + 0.02)
		spawn(key, first)
	# Point the camera toward the encounter (never snap the aim during the fight).
	var target := first if key != "ink_drops" else first + Vector3.UP * 0.15
	if key == "glyph_moth":
		target.y = cfg.lift
	# Account for the camera shoulder offset and the height above the pivot.
	# Dolly distance cancels out because it runs along the sight line.
	var cam := yard.magister
	var sight := target - cam.pivot() - Vector3.UP * Tuning.f("camera.height_m")
	var side := Tuning.f("camera.side_m") * (-1.0 if wizard.wand_side() == "L" else 1.0)
	var horizontal := Vector2(sight.x, sight.z).length()
	cam.yaw = atan2(sight.x, sight.z) + asin(clampf(side / maxf(horizontal, 0.001), -1.0, 1.0))
	var pitch := atan2(sight.y, sqrt(maxf(0.0, horizontal * horizontal - side * side)))
	cam.pitch = clampf(pitch, deg_to_rad(Tuning.f("camera.pitch_min_deg")), deg_to_rad(Tuning.f("camera.pitch_max_deg")))
	cam.place(0.0)
	_started = true


func label_for(key: String) -> String:
	return _names.get(key, key)


func _ai(a: Creature) -> Script:
	if a.cid in ["foldling_crane", "ink_drops"]:
		return Chapter
	return Boss if a.cfg.boss else Ordinary


func spawn(cid: String, center: Vector3, model_key: String = "") -> Creature:
	if not _profiles.has(cid) or finished:
		return null
	if active.size() >= Tuning.i("creature.cap_arena"):
		defeat(active[0], false)
	var key := model_key if not model_key.is_empty() else ("ink_drop" if cid == "ink_drops" else cid)
	if not _art.has(key):
		return null
	var a := Creature.new()
	a.name = "%s_%d" % [cid, _next_id]
	add_child(a)
	a.setup(self, cid, _next_id, _profiles[cid].duplicate(), center, key)
	var facing := player() - center
	a.torso.global_rotation.y = atan2(facing.x, facing.z)
	a.torso.reset_physics_interpolation()
	_next_id += 1
	active.append(a)
	_ai(a).enter(a)
	return a


func defeat(a: Creature, reward: bool = true) -> void:
	if not is_instance_valid(a) or not active.has(a):
		return
	active.erase(a)
	if reward:
		_rewards[a.cid] = true
		if _view:
			_view.collect(a.pos(), a.cid, a.cfg.boss)
		a.collapse()
	a.alive = false
	a.queue_free()


func _finish(won: bool) -> void:
	finished = true
	victory = won
	guard_button = 0
	cancel()
	yard.caster.can_cast = false
	projectiles.clear()
	_effects.clear()
	_statuses(0.0)
	# The test runner has a private save. Exercise the same persistence there
	# while leaving the user's campaign untouched in unattended headless runs.
	if won and (not yard.headless or OS.get_cmdline_user_args().has("--test")):
		var book: Dictionary = Save.get_value("ordan_bestiary", {}).duplicate()
		for cid in _rewards:
			book[cid] = {"core": bool(_profiles[cid].boss), "chapter": int(_profiles[cid].chapter)}
		Save.set_value("ordan_bestiary", book)


func _physics_process(dt: float) -> void:
	if not _started or finished:
		return
	clock += dt
	if not wizard.f.alive or yard.lost_slot == 0 or player().y < -3.0:
		_finish(false)
		return
	_statuses(dt)
	# Input may arrive between steps. Commit in the order the wand released it.
	for ev in _pending:
		_dispatch(ev)
	_pending.clear()
	projectiles.advance(dt)
	for a: Creature in active.duplicate():
		if not a.alive:
			continue
		a.age += dt
		a.stagger = maxf(0.0, a.stagger - dt)
		if a.stagger <= 0.0:
			var ai = _ai(a)
			if a.telegraph > 0.0:
				a.telegraph = maxf(0.0, a.telegraph - dt)
				if a.telegraph == 0.0:
					ai.fire(a)
			if a.alive:
				ai.tick(a, dt)
		if a.alive and is_instance_valid(a.visual):
			a.visual.animate(a, dt)
	if active.is_empty():
		_finish(true)


func _cast(ev: CastEvent) -> void:
	if not finished and ev.spec != null:
		_pending.append(ev)


func _dispatch(ev: CastEvent) -> void:
	var s := ev.spec
	if not s.backfire and s.quality != RecognitionResult.Quality.CRUMBLE:
		history.append(s.subject)
		if history.size() > 3:
			history.pop_front()
		for a: Creature in active.duplicate():
			if a.alive:
				_ai(a).cast(a, s.subject, s.form, s.power, ev.lock_point, s.payload)
	projectiles.launch(ev)


func impact(a: Creature, school: String, form: String, power: float, at: Vector3, direction: Vector3, payload: String = "") -> void:
	if not is_instance_valid(a) or not a.alive or not active.has(a):
		return
	var j := float(_balance.spell_impulse) * power
	if school in ["air", "water", "telekinesis"]:
		j *= float(_balance.push_multiplier)
	a.chip(at, direction.normalized(), j, school)
	if a.alive:
		_ai(a).hit(a, school, form, power, at, direction, payload)
	if a.alive and a.visual.cell_count() == 0:
		defeat(a)


func shoot(a: Creature, school: String, at: Vector3, power: float = 1.0) -> void:
	projectiles.hostile(a, school, at, power)


func strike(a: Creature, school: String, power: float = 1.0) -> void:
	strike_at(a.pos(), school, power)


func strike_at(origin: Vector3, school: String, power: float) -> void:
	if finished or not wizard.f.alive:
		return
	var delta := player() - origin
	var incoming := delta.normalized() if delta.length() > 0.001 else -aim()
	var force := float(_balance.enemy_impulse) * power
	if warded() and incoming.dot(aim()) < 0.0:
		ward_strength = maxf(0.0, ward_strength - float(Tuning.arr("defense.ward_bolt_damage")[0]) * power)
		if ward_strength <= 0.0:
			broken_until = clock + Tuning.f("defense.ward_broken_s")
		wizard.f.torso.apply_central_impulse(incoming * force * Tuning.f("defense.ward_push"))
		flash(player() - incoming, Color("83e8ff"))
		return
	var ev := HitEvent.new()
	ev.point = player() - incoming * 0.12
	ev.velocity = incoming * force
	ev.normal = -incoming
	ev.mass_kg = 1.0
	ev.school = school
	ev.kind = "push" if school in ["water","air","telekinesis"] else "blunt"
	ev.can_sever = false
	ev.heat = 0.6 if school == "fire" else (-0.45 if school == "ice" else 0.0)
	ev.charge_e = 0.5 if school == "lightning" else 0.0
	ev.wet = 0.8 if school == "water" else 0.0
	ev.time = clock
	yard.hits.push(ev, wizard.f, wizard.f.torso)
	flash(ev.point, Wizard.school_color(school))


func player() -> Vector3:
	return wizard.f.torso.global_position


func hand() -> Vector3:
	return wizard.tip()


func aim() -> Vector3:
	return yard.magister.look_dir()


func drawing() -> bool:
	return yard.caster.drawing


func live_school() -> String:
	return str(caster.last_reading.get("school","")) if drawing() else ""


func glyph(school: String) -> String:
	return str(Grammar.school(school).get("symbol",""))


func note(text: String, args: Array = []) -> void:
	var message: String = _view.word(text) if _view else text
	status = message if args.is_empty() else message % args
	status_until = clock + float(_balance.notice_s)


func warn(a: Creature, seconds: float = 0.0) -> void:
	a.telegraph = maxf(0.3, seconds if seconds > 0.0 else float(a.cfg.windup))
	if _view:
		_view.signal_attack(a)


func flash(at: Vector3, color: Color, size: float = 0.3) -> void:
	if _view:
		_view.spark(at, color, size)


func cancel() -> void:
	if drawing():
		yard.caster.cancel("creature")


func drain(amount: float) -> void:
	caster.pool.drain(amount)


func disrupt(key: String, seconds: float, amount: float = 1.0) -> void:
	if seconds <= 0.0:
		_effects.erase(key)
	else:
		_effects[key] = {"until": clock + seconds, "amount": amount}
	_statuses(0.0)


func has_effect(key: String) -> bool:
	return _effects.has(key) and clock < float(_effects[key].until)


func effect_left(key: String) -> float:
	return maxf(0.0, float(_effects[key].until) - clock) if _effects.has(key) else 0.0


func _amount(key: String) -> float:
	return float(_effects[key].amount) if has_effect(key) else 0.0


func warded() -> bool:
	return guard_button != 0 and not finished and clock >= broken_until and ward_strength > 0.0 and not drawing()


func _statuses(dt: float) -> void:
	caster.ink_penalty = _amount("ink")
	caster.leech_penalty = _amount("leech")
	if not warded() and clock >= broken_until:
		ward_strength = minf(Tuning.f("defense.ward_durability"), ward_strength + Tuning.f("defense.ward_regen_per_s") * dt)
	caster.pool.ward_up = warded()
	yard.caster.trial_guard = warded() or has_effect("silence")
	var pace := Tuning.f("defense.ward_walk") if warded() else 1.0
	yard.caster.trial_walk = 0.0 if has_effect("root") else pace * (1.0 - clampf(_amount("slow"),0.0,1.0))
	if has_effect("silence"):
		cancel()


func _input(event: InputEvent) -> void:
	if finished or not _started:
		return
	if event is InputEventKey and event.keycode == KEY_ESCAPE:
		guard_button = 0
	if event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
		if event.pressed and not drawing() and yard.caster.swap_t < 0.0 and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			if yard.caster.hand_of_button(event.button_index) != yard.caster.wand_hand():
				guard_button = event.button_index
		elif not event.pressed and event.button_index == guard_button:
			guard_button = 0
		_statuses(0.0)
