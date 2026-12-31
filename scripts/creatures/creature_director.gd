class_name CreatureDirector
extends Node3D
## A single-player academy trial in an isolated Courtyard.  All attacks, statuses, and
## steering decisions use the project's fixed 120 Hz step, including held beams.
const Chapter = preload("res://scripts/creatures/chapter_ai.gd")
const Ordinary = preload("res://scripts/creatures/creature_ai.gd")
const Boss = preload("res://scripts/creatures/boss_ai.gd")
const Spells = preload("res://scripts/creatures/creature_spells.gd")
const Presentation = preload("res://scripts/creatures/trial_view.gd")
const Guide = preload("res://scripts/creatures/trial_guide.gd")
const Clue = preload("res://scripts/creatures/boss_clue.gd")
const TABLE := "res://data/creatures/encounters.json"

## Bestiary groups whose `wire(a, difficulty)` gives a creature its framework brain (docs/bestiary/FRAMEWORK.md). Append only.
const BRAIN_WIRES := ["res://scripts/creatures/bestiary/small_a_brain.gd"]
## The creatures' difficulty tier (CreatureDef.TIERS): trials by default.
var difficulty := "trials"
var yard: Courtyard
var wizard: Wizard
var caster: Caster
var projectiles
var challenge: Variant
var _vault_hunt: Variant
var visitors: Variant
var mystery: Variant
var course: Variant              # what an ordinary fight of the story becomes after the first good answer (courses/course.gd)
var _course_asked := false
var activity := ""
var active: Array[Creature] = []
var fallen: Array[Creature] = []
var last_cast: CastEvent
var last_unavailable: CastEvent
var history: Array[String] = []
var clock := 0.0
var room := 0
var mixed := false
signal resolved(won: bool)
## Story hits resolve directly. Notify observers without submitting the
## impact to HitQueue a second time or changing the director's reactions.
signal impact_landed(h: HitEvent, target: Creature, part: VoxelPart, result: Dictionary, trial: int)
var finished := false
var victory := false
var status := ""
var status_until := 0.0
var status_answer := false       # the note answers something the player just did (a form that cannot be cast here)
var ward_strength := 0.0
var broken_until := 0.0
var guard_button := 0
var held: Creature
var squeezing := false
var _toss := false
var _view
var clue                         # BossClue: the one true next step, and everything that shows it (docs/tech/boss_fights.md)
var guide                        # TrialGuide: who explains, when, and for how long the room waits (docs/tech/campaign_readability.md)
var _audio
var _score: OrdanScore
var _effects := {}
var _pending: Array[CastEvent] = []
var _next_id := 1
var _started := false
var _rewards := {}
## What the ending may say about this fight (docs/tech/stage_ending.md): blows that landed on the wizard, the last creature
## that fell {id, at}, the spell that felled it (null: no spell did) and how long before it had struck, and whether the bestiary did not know it.
var tally := {"hits": 0, "last": {}, "spec": null, "ago": 0.0, "first": false}
var _blow := {}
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


static func open(parent: Node, index: int, headless: bool, mixed_chapter := false, student := {}, assignment := "") -> CreatureDirector:
	const College = preload("res://scripts/ordan/maps/college_arena.gd")
	const LibraryDuel = preload("res://scripts/ordan/maps/library_duel.gd")
	var room_index := wrapi(index, 0, encounters().size())
	var chapter := 0 if student.is_empty() else int(encounters()[room_index].stats.chapter.value)
	var c: Courtyard
	match chapter:
		1: c = LibraryDuel.new()
		2:
			c = College.new()
			(c as College).theme = "greenhouse"
		3: c = load("res://scripts/ordan/maps/observatory.gd").new()
		4: c = load("res://scripts/ordan/maps/atlas_hall.gd").new()
		5: c = load("res://scripts/ordan/maps/ink_vault.gd").new()
		6: c = load("res://scripts/ordan/maps/moth_hall.gd").new()
		7: c = load("res://scripts/ordan/maps/mirror_hall.gd").new()
		8: c = load("res://scripts/ordan/maps/lecture_hall.gd").new()
		_: c = Courtyard.new()
	c.trial_room = true
	parent.add_child(c)
	c.build(headless)
	var start: Vector3 = c.spawns[0].position
	c.wizards.append(Wizard.spawn(c, start, c.spawns[1].position, Color.hex(Tuning.i("look.robe_a_hex") << 8 | 0xff), 0, "ice", "Wizard A", "adept", student))
	c.play()
	var d := CreatureDirector.new()
	d.name = "CreatureDirector"
	d.room = room_index
	d.activity = assignment
	if assignment == "expert":
		d.difficulty = "hard"
	d.mixed = mixed_chapter and encounters()[d.room].id == "foldling_crane"
	d.yard = c
	d.wizard = c.wizards[0]
	d.caster = c.casting
	d.caster.unavailable_forms = Grammar.DESIGNED_FORMS.duplicate()
	d.caster.refused.connect(d._refused)
	d.caster.symbols = GlyphBank.launch_symbols() + GlyphBank.academy_symbols()
	c.add_child(d)
	DuelDodge.attach(d.wizard, c.caster)   # (Shift dashes and Space jumps in the academy's rooms as in a duel)
	if not headless:
		if chapter == 1:
			(c as LibraryDuel).hall.light_duelists(c.wizards)
		d._score = OrdanScore.attach(c, "library" if chapter in [1,4,5,6,7,8] else "courtyard", c.wizards, c.columns)
		d._score.begin()
	d._begin(start)
	return d


func _begin(start: Vector3) -> void:
	ward_strength = Tuning.f("defense.ward_durability")
	projectiles = Spells.new()
	projectiles.director = self
	add_child(projectiles)
	load("res://scripts/duel/pairs/unique_pairs.gd").enter(self)   # (the ordered pairs that own their whole spell)
	yard.magister.creature_ray = projectiles.raycast
	yard.hits.landed.connect(func(_ev: HitEvent, f: Fighter, _part: VoxelPart, _res: Dictionary) -> void:
		if f == wizard.f and not finished:
			tally.hits += 1)
	caster.cast.connect(_cast)
	if not yard.headless:
		_audio = preload("res://scripts/creatures/trial_audio.gd").new()
		add_child(_audio)
		_view = Presentation.new()
		_view.d = self
		add_child(_view)
	guide = Guide.new(self)
	add_child(guide)
	clue = Clue.create(self)
	add_child(clue)
	var row: Dictionary = _encounters[room]
	var key: String = row.id
	var cfg: Dictionary = _profiles[key]
	var first := start + Vector3.RIGHT * float(cfg.distance)
	if activity in ["wind_harp","koi_pool","night_river","night_wing"]:
		var instrument := "sky_instruments"
		if activity=="koi_pool":
			instrument = "koi_route"
		elif activity in ["night_river","night_wing"]:
			instrument = "night_bindery"
		mystery = load("res://scripts/ordan/hub/%s.gd" % instrument).new()
		add_child(mystery)
		mystery.start(self)
		first = mystery.focus()
	elif activity == "visitors":
		visitors = load("res://scripts/creatures/garden_visitors.gd").new()
		add_child(visitors)
		visitors.start(self)
		first = player() + Vector3(6.4,0.1,0)
	elif activity in ["scribe","canal","frost","prism","lift","seal","bones","sluice","eyes","loom","pulse","chimes","pipes","quill"]:
		mystery = load("res://scripts/creatures/puzzles/%s.gd" % activity).new()
		add_child(mystery)
		mystery.start(self)
		first = mystery.focus()
	elif key == "ink_drops" or mixed:
		var ink: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/creatures/ink_drops.json"))
		var drops := int(ink.trial.room_count.value[int(mixed)])
		for i in drops:
			spawn("ink_drops", first + Vector3((i % 2) * 0.55, 0.09, (i - (drops - 1) * 0.5) * 0.67))
		if mixed:
			var paper: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/creatures/folding.json"))
			for i in int(paper.trial.room_count.value[1]):
				spawn(key, first + Vector3(0.0, cfg.lift, 2.8 * (i * 2 - 1)))
	elif key == "mirror_shard" and yard.name == "Observatory":
		first.y = maxf(float(cfg.lift), (_art[key] as Vector3).y * 0.5 + 0.02)
		# Stagger the pair. The far mirror pivots while its partner attacks.
		spawn(key, first + Vector3(-0.4,0,-1.65))
		var far := spawn(key, first + Vector3(1.3,0,1.65))
		far.stagger = 1.1 if difficulty == "hard" else 2.05
	elif key=="glyph_moth" and activity=="expert" and yard.name=="MothHall":
		# The low end of the hard flock. Its wings arrive a beat apart.
		spawn(key,first+Vector3.UP*float(cfg.lift))
		for side: float in [-1.0,1.0]:
			spawn(key,first+Vector3(0.40,cfg.lift+0.34,side*1.27))
			spawn(key,first+Vector3(1.46,cfg.lift+0.67,side*2.75))
	elif key=="wandering_echo" and activity=="expert" and yard.name=="MirrorHall":
		# Both can hear the opening spell. Only the near ribbon is
		# inside the deliberate cancel's seven metres at the start.
		first.y = float(cfg.lift)
		spawn(key,first+Vector3(0.0,0,-1.56))
		spawn(key,first+Vector3(2.4,0.34,2.2))
	elif key=="alchemy_toad" and activity=="expert" and yard.name=="MirrorHall":
		first.y = maxf(float(cfg.lift),(_art[key] as Vector3).y*0.5+0.02)
		spawn(key,first+Vector3(-0.44,0,-1.18))
		spawn(key,first+Vector3(1.35,0,1.87))
	elif key=="living_bell" and activity=="expert" and yard.name=="LectureHall":
		first.y = maxf(float(cfg.lift),(_art[key] as Vector3).y*0.5+0.02)
		spawn(key,first+Vector3(0,0,-1.94))
		spawn(key,first+Vector3(0.78,0,2.08))
	elif key == "glyph_moth":
		for i in 3:
			spawn(key, first + Vector3(i * 0.3, cfg.lift + i * 0.24, (i - 1) * 1.3))
	else:
		first.y = maxf(float(cfg.lift), (_art[key] as Vector3).y * 0.5 + 0.02)
		spawn(key, first)
	# Point the camera toward the encounter (never snap the aim during the fight).
	var target := first if key != "ink_drops" or activity=="night_river" else first + Vector3.UP * 0.15
	if key == "ink_whale" and yard.name=="InkVault":
		# Begin at the waterline with both nearby pools in the frame.
		target = Vector3(1.35,0.45,0.0)
	elif key == "glyph_moth" and not mystery:
		target.y = cfg.lift
	elif key == "moth_mother" and not mystery and yard.name == "MothHall" and not active.is_empty():
		target = Boss.Mother.aim(active[0])
	elif key == "mirror_double" and not active.is_empty() and active[0].memory.has("double"):
		target = Boss.Prism.aim(active[0])
	elif key == "forgotten_lecturer" and not active.is_empty() and active[0].memory.has("lecture"):
		target = Boss.Lecturer.aim(active[0])
	elif mixed:
		target.y = 0.25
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
	if activity == "expert":
		challenge = load("res://scripts/creatures/trial_challenge.gd").new()
		add_child(challenge)
		challenge.start(self)
		if yard.name=="InkVault" and key in ["mana_leech","lantern_eater"]:
			_vault_hunt = load("res://scripts/creatures/paired_hunt.gd").open_master(self)
	_started = true


static func creature_name(key: String) -> String:
	encounters()
	return _names.get(key,key)


func label_for(key: String) -> String:
	return creature_name(key)


func _ai(a: Creature) -> Variant:
	if a.brain != null and a.brain.has_method("hit") and a.brain.has_method("cast"):
		return a.brain   # (a framework creature answers the trial's casts and hits itself: docs/bestiary/FRAMEWORK.md step 4)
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
	var profile: Dictionary = _profiles[cid].duplicate()
	if cid == "open_tome" and yard.trial_room and yard.name == "AtlasHall":
		profile.mass = Boss.Atlas.mass_kg()
	if cid == "ink_whale" and yard.trial_room and yard.name == "InkVault":
		profile.mass = Boss.Whale.mass_kg()
	a.setup(self, cid, _next_id, profile, center, key)
	var facing := player() - center
	a.set_pose(Transform3D(Basis(Vector3.UP, atan2(facing.x, facing.z)), center))
	_next_id += 1
	active.append(a)
	_ai(a).enter(a)
	for w in BRAIN_WIRES:   # (bestiary brains: each group's wire gives a framework brain to its own creatures; append only)
		if load(w).wire(a, difficulty) != null:
			return a
	# A creature with its own file under scripts/creatures/bestiary/ wires its design, moves, animator and brain there
	# (docs/bestiary/FRAMEWORK.md step 4); the trials play its "trials" tier.
	var wire := "res://scripts/creatures/bestiary/%s.gd" % cid
	if ResourceLoader.exists(wire):
		load(wire).wire(a, difficulty)
	return a


func defeat(a: Creature, reward: bool = true) -> void:
	if not is_instance_valid(a) or not active.has(a):
		return
	if reward and course != null and course.falls(a):
		return   # (not the end of this fight: courses/course.gd)
	active.erase(a)
	if a == held:
		release_grip()
	if reward:
		cue(a, "death")
		_rewards[a.cid] = true
		var struck: bool = _blow.get("id", 0) == a.get_instance_id()
		tally.last = {"id": a.cid, "at": a.pos()}
		tally.spec = _blow.spec if struck else null
		tally.ago = clock - float(_blow.at) if struck else 0.0
		if _view:
			_view.collect(a.pos(), a.cid, a.cfg.boss)
		a.collapse()
		fallen.append(a)
	else:
		a.alive = false
		a.queue_free()


func _finish(won: bool) -> void:
	finished = true
	victory = won
	if challenge:
		challenge.stop()
	if _score != null:
		_score.finish(0 if won else 1, false)
	release_grip()
	guard_button = 0
	cancel()
	yard.caster.can_cast = won
	projectiles.clear()
	_effects.clear()
	_statuses(0.0)
	if won:
		var known: Dictionary = Save.get_value("ordan_bestiary", {})
		for cid in _rewards:
			tally.first = tally.first or not known.has(cid)
	# The test runner has a private save. Exercise the same persistence there
	# while leaving the user's campaign untouched in unattended headless runs.
	if won and (not yard.headless or OS.get_cmdline_user_args().has("--test")):
		var book: Dictionary = Save.get_value("ordan_bestiary", {}).duplicate()
		for cid in _rewards:
			book[cid] = {"core": bool(_profiles[cid].boss), "chapter": int(_profiles[cid].chapter)}
		Save.set_value("ordan_bestiary", book)
	resolved.emit(won)


func _physics_process(dt: float) -> void:
	if not _started:
		return
	for dead: Creature in fallen.duplicate():
		Chapter.remains(dead, dt)
		if dead.death_age >= Creature.PIECE_SECONDS or dead.visual.cell_count() == 0 or not dead.visual.visible:
			fallen.erase(dead)
			dead.queue_free()
	if finished:
		if victory:
			projectiles.advance(dt)
		return
	if wizard.f.alive and guide.step(dt):
		_stand_still(dt)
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
	if not _course_asked:
		_course_asked = true
		course = preload("res://scripts/creatures/courses/course.gd").open(self)
	if course != null:
		course.step(dt)
	for a: Creature in active.duplicate():
		if not a.alive:
			continue
		a.age += dt
		a.stagger = maxf(0.0, a.stagger - dt)
		if course != null and course.drives(a, dt):
			pass   # (its course moves this body now)
		elif a.brain != null:
			if a.stagger <= 0.0:
				a.brain.tick(dt)   # (a framework creature: its own state machine and moves, docs/bestiary/FRAMEWORK.md)
		elif a.stagger <= 0.0:
			var ai = _ai(a)
			if a.telegraph > 0.0:
				a.telegraph = maxf(0.0, a.telegraph - dt)
				if a.telegraph == 0.0:
					ai.fire(a)
			if a.alive:
				ai.tick(a, dt)
		if a.cid == "mirror_shard" and yard.trial_room and yard.name == "Observatory":
			_land_mirror(a, dt)
		if held == a and not Chapter.gripping(a):
			release_grip()
		if a.alive and is_instance_valid(a.visual):
			a.visual.animate(a, dt)
	clue.advance(dt)
	if challenge and not active.is_empty():
		if _vault_hunt:
			_vault_hunt.reserve_floor()
		challenge.tick(dt)
	if visitors:
		visitors.tick(dt)
		if visitors.alive_count() > 0:
			return
	elif mystery:
		if not mystery.tick(dt):
			return
	if active.is_empty():
		_finish(wizard.f.alive)


## The room waits for a reader: no clock, no decision, no shot. The creatures breathe, the player looks, walks and guards.
func _stand_still(dt: float) -> void:
	_statuses(0.0)
	for a: Creature in active:
		if a.alive and is_instance_valid(a.visual):
			a.idle_s += dt
			a.visual.animate(a, dt)


## These mirrors hover. Catch the pivot's physical kick at their starting height
## and brake between steps, including during a tell. Frost gives a steady shot.
func _land_mirror(a: Creature, dt: float) -> void:
	var brain := a.brain as MirrorShardBrain
	if not a.alive or brain == null or held == a:
		return
	if a.moves.busy() and a.moves.cur.id == "edge_rake" and a.moves.cur.phase == "active":
		return  # The lunge has its own steering.
	var goal := a.pos()
	goal.y = a.home.y
	if brain.step_t >= 0.0 and a.age >= float(a.memory.get("facet_frost_until", -1.0)):
		var flight := brain.specf("motion.hop_period_s") * 0.5
		var elapsed := brain.step_t - brain.specf("motion.gather_s")
		if elapsed >= 0.0 and elapsed < flight:
			goal += brain.step_dir * brain.specf("motion.hop_m")
			goal.y += sin(PI * elapsed / flight) * brain.specf("motion.hop_up_mps") * flight / 4.0
	var floor_point := Vector2(goal.x, goal.z).limit_length(11.0)
	a.seek(Vector3(floor_point.x, goal.y, floor_point.y), float(a.cfg.speed), dt)


func _refused(ev: CastEvent) -> void:
	if finished or not ev.has_meta(&"unavailable_form"):
		return
	last_unavailable = ev
	var form := Loc.t(String(ev.get_meta(&"unavailable_form")).capitalize())
	note(form + "   ·   " + Loc.t("Practice only. No mana spent."))
	status_answer = true


func _cast(ev: CastEvent) -> void:
	if finished and victory and ev.spec != null:
		projectiles.launch(ev)
	elif not finished and ev.spec != null:
		_pending.append(ev)


func _dispatch(ev: CastEvent) -> void:
	var s := ev.spec
	if not s.backfire and s.quality != RecognitionResult.Quality.CRUMBLE:
		last_unavailable = null
		last_cast = ev
		if course != null:
			course.sent(ev)
		history.append(s.subject)
		if history.size() > 3:
			history.pop_front()
		for a: Creature in active.duplicate():
			if a.alive:
				_ai(a).cast(a, s.subject, s.form, s.power, ev.lock_point, s.payload)
	var shot: CastEvent = Boss.Lecturer.judged(self,ev)
	if shot != null:
		projectiles.launch(shot)


# The contact has already been swept against the exact voxel. Use the same
# HitEvent and weapon blow as a wizard, then resolve the puzzle in this step
# before a projectile can hit a part that the first strike just tore off.
func impact(a: Creature, school: String, form: String, power: float, at: Vector3, direction: Vector3,
		payload: String = "", part: String = "", spell_id: int = 0, spell: SpellSpec = null, speed := 0.0,
		impact_share := 1.0) -> void:
	if not is_instance_valid(a) or not (active.has(a) or fallen.has(a)):
		return
	# A Lightning hop draws from this contact, never the shared cast
	# specification. Other copies and the player's history stay intact.
	impact_share = clampf(impact_share, 0.0, 1.0)
	power *= impact_share
	a.last_part = part if part != "" else a.part_at(at)
	a.last_spell_id = spell_id
	_blow = {"id": a.get_instance_id(), "at": clock, "spec": spell}
	var body := a.body_for(a.last_part)
	var ev := HitEvent.new()
	ev.point = at
	ev.school = school
	ev.part = a.last_part
	ev.normal = -direction.normalized()
	ev.time = clock
	ev.mass_kg = 1.0
	ev.velocity = -ev.normal * float(_balance.spell_impulse) * power
	if spell:
		ev.kind = spell.damage_kind
		if spell.has_meta(&"pair_contact"):
			var original: HitEvent = spell.get_meta(&"pair_contact")
			ev.can_sever = original.can_sever
			if original.has_meta(&"tailor_owner"):
				ev.set_meta(&"tailor_owner", original.get_meta(&"tailor_owner"))
				ev.set_meta(&"tailor_contact", original)
			if original.has_meta(&"gauge_body") and original.has_meta(&"forge_arrival"):
				# The surface proxy and the section that actually took the
				# crater can differ. Bind the receiver to THIS trial only.
				var stamp: Dictionary = original.get_meta(&"forge_arrival")
				if stamp.get("target") == a.get_instance_id() and stamp.get("trial") == spell_id:
					stamp["receiver"] = body
			# In these orders the hand grips the ammunition, never
			# the receiver. Preserve the school's true material response.
			if original.get_meta(&"pair", "") in ["telekinesis+size", "size+telekinesis"] and original.has_meta(&"mark_motion"):
				ev.set_meta(&"mark_motion", original.get_meta(&"mark_motion"))
			# This is the material of this one contact, never the shared
			# spell or another hand's hit at the same instant.
			if original.get_meta(&"pair", "") == "telekinesis+size" and original.has_meta(&"depth_k") and original.has_meta(&"crush"):
				ev.set_meta(&"pair", "telekinesis+size")
				ev.set_meta(&"depth_k", original.get_meta(&"depth_k"))
				ev.set_meta(&"crush", original.get_meta(&"crush"))
			# Boomerang holds its stone. Preserve the impact school for
			# creature reactions, but never start a grip on the victim.
			if original.get_meta(&"pair", "") == "telekinesis+time" and original.has_meta(&"mark_motion"):
				ev.set_meta(&"mark_motion", original.get_meta(&"mark_motion"))
			elif original.get_meta(&"pair", "") == "telekinesis+alchemy" and original.has_meta(&"gluing_cast"):
				# Birdlime's object strikes the beast. Rebuilding the event
				# must not spend another grip on the creature itself.
				ev.set_meta(&"mark_motion", "alchemy")
			for key: StringName in [&"bone_safe", &"no_auto_ignite"]:
				if original.has_meta(key):
					ev.set_meta(key, original.get_meta(key))
		# A story contact rebuilds the HitEvent from the pair's spec.
		# Preserve the shallow rake even on a limb already close to severing.
		if spell.subject == "telekinesis" and spell.payload == "blades":
			ev.can_sever = false
			if ev.kind == "cut":
				var claw: Dictionary = Tuning.value("lab.talons")
				ev.set_meta("depth_k", float(claw.depth_k))
				ev.set_meta("wsz", float(claw.tine_k))
				ev.set_meta("bone_safe", true)
		ev.heat = spell.heat * impact_share
		ev.wet = spell.wet * impact_share
		ev.charge_e = spell.charge_e * impact_share
		if speed > 0.0 and spell.mass_kg > 0.0:
			ev.mass_kg = spell.mass_kg * impact_share
			ev.velocity = -ev.normal * speed
	elif school == "blades":
		ev.kind = "cut"
	if school == "blades" or ev.kind == "cut":
		SpellHits.set_edge(ev, Vector3.UP.cross(direction))
	# The spell's blow goes the wizard's way (docs/bestiary/REACTIONS.md 2.0): SpellHits.apply -> Knockback.on_hit (the push, by
	# the spell's own momentum and its school's factor: CreatureKnock on the creature's mount, ladder and phase) -> HitChips (the
	# element's voxels at the point) -> Creature.apply_hit (the crater, sever by damage) -> the element's side (heat, cold, wet,
	# charge on its matter) -> CreatureReact (flinch, cry, interrupt, the school's first frame). The old flat push_multiplier and
	# the director's own kick retire: air and water push harder by their school factor, as on a wizard.
	var j := ev.momentum()
	var bounce: bool = school == "earth" and a.model_id == "foldling_box" and a.memory.get("chunk_hit", false)
	var previous := int(a.memory.get("stage", 0)) if a.boss else 0
	var result := {}
	if a.alive and bounce:
		# A great stone rebounds off the box: it pushes, it takes nothing (the box's own rule).
		Knockback.on_hit(ev, a, body, j, at)
		a.last_cells.clear()
	elif a.alive and (Boss.protects(a, school, at, payload) if a.boss else course != null and course.guards(a)):
		# A puzzle part the wrong answer strikes still loses surface voxels where it was hit (every hit takes voxels), at a share
		# of the blow, never below its guarded floor and never detached: only the puzzle's own solution breaks it open
		# (Creature.quest_floor). The push and the reaction are whole: a boss resists by phase, never by ignoring a spell.
		a.pending_hit = {"section": a.last_part, "guarded": true, "chip_share": float(_balance.guarded_chip_share), "spell": spell_id}
		result = SpellHits.apply(ev, a, body, j)
	else:
		a.pending_hit = {"section": a.last_part, "spell": spell_id, "solution": a.boss}
		if ev.kind == "cut":
			a.pending_hit.axis = Vector3.UP.cross(direction)
		if school == "sound" and (a.memory.get("tuned", {}) as Dictionary).has(a.last_part):
			# (Sound makes that limb ring and only chips it, wave after wave; what breaks it is the answer to the ringing.)
			a.pending_hit.nosever = true
			a.pending_hit.chip_share = float(_balance.guarded_chip_share)
			a.pending_hit.impulse = j * float(_balance.guarded_chip_share)
		result = SpellHits.apply(ev, a, body, j)
	a.pending_hit = {}
	if not a.alive:
		return
	if not result.is_empty() and not a.untouchable and is_instance_valid(body):
		# PairCast may already have sounded this target. Use its original
		# caster and payload for audio only. AI needs the rebuilt impact.
		if is_instance_valid(yard) and is_instance_valid(yard.sound):
			var contact: HitEvent = spell.get_meta(&"pair_contact", ev) if spell != null else ev
			yard.sound._spell_hit(contact, a, body, result)
		impact_landed.emit(ev, a, body, result, spell_id)
	var had: Array = clue.before()
	if course == null or not course.took(a, school, payload, form, at):
		_ai(a).hit(a, school, form, power, at, direction, payload)
	clue.judge(had, at, spell_id)
	if a.alive and a.cid not in ["ink_drops","foldling_crane"] and a.boss and previous != int(a.memory.get("stage", 0)):
		cue(a, "weakness")   # (its hurt cry is CreatureReact's, once a window: cry)
	if a.alive and not a.boss and a.visual.cell_count() == 0:
		defeat(a)


## A creature answers a spell's blow as a wizard does (CLAUDE.md "CREATURES REACT TO EVERY SPELL"): the knockback model's
## push (KnockbackModel.hit_P on the spell's own momentum and its school's factor, soft-capped and tiered as a wizard's:
## docs/tech/knockback.md 2), of which the contact's own shove (Creature.chip's kick of `j_contact`) is a part: what the
## model asks past that shove is added along the floor, and a knockdown or a throw lifts it (knockback.tier_lift: light
## ones fly). The tier delays its next attack by react.flinch_s (never a warned one) and leans its body away from the blow
## (memory.recoil, CreatureVisual.animate). A boss takes react.boss_k of the push and boss_flinch_k of the flinch: it
## resists, never ignores. Returns the tier (KnockbackModel: ROCK, STAGGER, DOWN, FLY).
func react(a: Creature, ev: HitEvent, school: String, direction: Vector3, j_contact: float) -> int:
	# (Kept for the trials' callers and tests: the push and the answer are CreatureKnock's and CreatureReact's, by the same
	# Knockback model a wizard is pushed by. `j_contact` is the blow's J.)
	if not is_instance_valid(a) or not a.alive or not is_instance_valid(a.torso):
		return -1
	if ev.school == "":
		ev.school = school
	var way := direction.normalized() if direction.length() > 0.001 else -ev.normal
	var at := ev.point if ev.point != Vector3.ZERO else a.pos()
	var info := CreatureKnock.receive(Knockback.current, ev, a, null, absf(Knockback.hit_P(j_contact, Knockback.event_k(ev))), way, at, false, at)
	return int(info.get("tier", -1))


## A creature's hurt cry (CreatureReact._cry): `<cid>_<key>` when its bank has it, else `<cid>_<fallback>`.
func cry(a: Creature, key: String, fallback: String) -> void:
	if _audio and is_instance_valid(a):
		_audio.play(a, key if _audio.has(a, key) else fallback)


func pool_hit(a: Creature, pool: Area3D, school: String, payload: String, at: Vector3) -> void:
	if is_instance_valid(a) and active.has(a) and a.alive:
		Boss.pool_hit(a, pool, school, payload, at)


func shoot_from(a: Creature, origin: Vector3, school: String, at: Vector3, power := 1.0, payload := "") -> void:
	projectiles.hostile_from(a, origin, school, at, power, payload)


func shoot(a: Creature, school: String, at: Vector3, power: float = 1.0) -> void:
	projectiles.hostile(a, school, at, power)


func strike(a: Creature, school: String, power: float = 1.0) -> void:
	strike_at(a.pos(), school, power, "", null, {}, Vector3.ZERO, null, a.get_instance_id())


func paper_cut(a: Creature, power: float) -> void:
	var side := wizard.wand_side()
	if not wizard.f.arm.has(side):
		return
	var target: VoxelPart = wizard.f.arm[side].fore
	if not is_instance_valid(target) or target.severed:
		return
	strike_at(a.pos(), "air", power, "", target, {}, Vector3.ZERO, null, a.get_instance_id())


## A creature's attack reaches the wizard. `hit` is the swept contact (collider, position, shape)
## when the attack arrived as matter; otherwise the first of his parts on the line from `origin`
## (only `target`, when one is given) is found here, so the blow lands, takes voxels and pushes
## where it touched him. `velocity` and `spec` give the momentum of a real spell (mass x speed).
func strike_at(origin: Vector3, school: String, power: float, payload := "", target: VoxelPart = null,
		hit := {}, velocity := Vector3.ZERO, spec: SpellSpec = null, beast_id := 0, shove := 0.0) -> bool:
	if finished or not wizard.f.alive:
		return false
	var contact := _contact_on_wizard(origin, target, hit)
	var part: VoxelPart = contact.part
	var at: Vector3 = contact.point
	var travel := velocity if not velocity.is_zero_approx() else at - origin
	var incoming := travel.normalized() if travel.length() > 0.001 else -aim()
	var force := float(_balance.enemy_impulse) * power
	if warded() and incoming.dot(aim()) < 0.0:
		ward_strength = maxf(0.0, ward_strength - float(Tuning.arr("defense.ward_bolt_damage")[0]) * power)
		if ward_strength <= 0.0:
			broken_until = clock + Tuning.f("defense.ward_broken_s")
		wizard.f.torso.apply_central_impulse(incoming * force * Tuning.f("defense.ward_push"))
		flash(player() - incoming, Color("83e8ff"))
		return false
	var ev := HitEvent.new()
	ev.point = at
	if beast_id != 0:
		ev.set_meta(&"attacking_creature", beast_id)
	ev.part = String(part.part_name)
	ev.velocity = incoming * force
	ev.normal = -incoming
	ev.mass_kg = float(_balance.hostile_mass_kg)
	if spec != null and spec.mass_kg > 0.0 and velocity.length() > 0.0:
		ev.mass_kg = spec.mass_kg
		ev.velocity = velocity
	ev.school = school
	ev.kind = "push" if school in ["water","air","telekinesis"] else "blunt"
	if spec != null and not spec.damage_kind.is_empty():
		ev.kind = spec.damage_kind
	if target != null:
		ev.kind = "cut"
	if shove > 0.0:
		KnockbackModel.set_push(ev,shove)   # (what comes up under him pushes him harder than it wounds)
	# A creature's blow may sever like any spell (two stages, one part a spell; HitQueue keeps the guards).
	ev.can_sever = true
	ev.heat = float(_balance.hostile_heat) if "fire" in [school, payload] else (float(_balance.hostile_cold) if "ice" in [school, payload] else 0.0)
	ev.charge_e = float(_balance.hostile_charge) if "lightning" in [school, payload] else 0.0
	ev.wet = float(_balance.hostile_wet) if "water" in [school, payload] else 0.0
	if spec != null:
		ev.heat = spec.heat if not is_zero_approx(spec.heat) else ev.heat
		ev.wet = maxf(ev.wet, spec.wet)
		ev.charge_e = maxf(ev.charge_e, spec.charge_e)
	ev.time = clock
	yard.hits.push(ev, wizard.f, part)
	flash(ev.point, Wizard.school_color(school))
	return true


## The wizard's part an attack from `origin` touches first, and the point on it.
func _contact_on_wizard(origin: Vector3, target: VoxelPart, hit: Dictionary) -> Dictionary:
	var collider = hit.get("collider")
	if target == null and collider is VoxelPart and collider.fighter == wizard.f and hit.has("position"):
		return {"part": _host_of(collider, int(hit.get("shape", -1))), "point": hit.position}
	var goal: VoxelPart = target if target != null else wizard.f.torso
	var space := get_world_3d().direct_space_state
	var skip: Array[RID] = []
	for a: Creature in active:
		if is_instance_valid(a):
			for p in a.parts:
				if is_instance_valid(p) and p is CollisionObject3D:
					skip.append(p.get_rid())
	var start := origin
	var finish := goal.global_position
	if start.distance_to(finish) > 0.001:
		for i in int(_balance.strike_ray_tries):
			var query := PhysicsRayQueryParameters3D.create(start, finish, VoxelPart.LAYER_BODY, skip)
			var found := space.intersect_ray(query)
			if found.is_empty():
				break
			var body = found.collider
			if body is VoxelPart and body.fighter == wizard.f:
				var part := _host_of(body, int(found.get("shape", -1)))
				if target == null or part == target:
					return {"part": part, "point": found.position}
			skip.append(found.rid)
	# The attack began inside him (a backfire at the wand, a bite from within reach): the near face of the goal.
	var into := start.direction_to(finish) if start.distance_to(finish) > 0.001 else -aim()
	var point := CreatureMoves.surface_point(goal, finish, into)
	return {"part": goal, "point": point}


func _host_of(part: VoxelPart, shape: int) -> VoxelPart:
	if shape >= 0 and not part.skin_shapes.is_empty():
		return part.host_part(shape)
	return part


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
	status_answer = false
	status = message if args.is_empty() else message % args
	status_until = clock + float(_balance.notice_s)


func cue(a: Creature, key: String) -> void:
	if _audio:
		_audio.play(a, key)


func warn(a: Creature, seconds: float = 0.0) -> void:
	a.telegraph = maxf(float(_balance.telegraph_min_s), seconds if seconds > 0.0 else float(a.cfg.windup))
	if a.cid not in ["ink_drops","foldling_crane"]:
		cue(a, "windup")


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
	yard.caster.trial_tremor = _amount("tremor")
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


func grip(a: Creature) -> bool:
	if hand().distance_to(a.pos()) > float(_balance.grip_range):
		return false
	release_grip()
	held = a
	a.memory.next_squeeze = a.age
	return true


func release_grip() -> void:
	if is_instance_valid(held):
		held.torso.gravity_scale = 1.0
	held = null
	squeezing = false
	_toss = false


func _input(event: InputEvent) -> void:
	if finished or not _started:
		return
	if event is InputEventKey and event.keycode == KEY_ESCAPE:
		guard_button = 0
		squeezing = false
	if event is InputEventKey and is_instance_valid(held) and not event.echo:
		match event.keycode:
			KEY_Q: squeezing = event.pressed
			KEY_E: _toss = event.pressed or _toss
	if event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
		# Follow CasterInput's capture rule. Headless input replays have no OS cursor.
		var listening := not yard.caster.capture_mouse or Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
		if event.pressed and not drawing() and yard.caster.swap_t < 0.0 and listening:
			if yard.caster.hand_of_button(event.button_index) != yard.caster.wand_hand():
				guard_button = event.button_index
		elif not event.pressed and event.button_index == guard_button:
			guard_button = 0
		_statuses(0.0)
