class_name SmallABrain
extends CreatureBrain
## The shared side of group A's brains (ink drops, foldling, root lurker, mirror shard, rune snake, star grain; docs/bestiary/
## <id>.md on docs/bestiary/FRAMEWORK.md). Each creature's brain extends this and adds only its own states, moves and rules:
##   wire       SmallABrain.wire(a, difficulty): its design file (CreatureDef), its moves with the design's own numbers (refine:
##              the blow's J from `push.J_Ns`, its kind, its range and the great form's tell), its animator with the design's poses
##              renamed onto the rig's real bodies (alias), its tier's moves (the design's `ai.tiers.notes.moves`)
##   knocks     every push it takes (c.last_knock, CreatureKnock) reaches on_knock(info) once, whatever path the spell came by
##              (the trial's impact, the duel's HitQueue, a rune): the school's own rule on its matter is there
##   statuses   timed states (`until(key)`, `hold(key, s)`) on its own clock: frozen, fed, wet, heavy, bound...
##   legacy     a tell its trial puzzle set (CreatureDirector's impact -> Ordinary / Chapter `hit` sets c.telegraph: the shard's
##              reflection) counts down here and fires the puzzle's own `fire` (the trial's AI is not ticked for a brain)
##   view       the off-camera rule (docs/bestiary/ch1to4_shared.md): an "in view only" attack starts only inside the target's view
##   blows      blow() and blast() send a creature's contact through the game's path (HitQueue -> SpellHits -> Knockback, HitChips,
##              Fighter.apply_hit); missiles() throws solid matter (SolidPieces: burrs, splinters, moons) that lodges or bounces
## Data: data/creatures/small_a.json (impl numbers the design leaves to the build), the design files for everything else.

const DATA := "res://data/creatures/small_a.json"
const Chapter = preload("res://scripts/creatures/chapter_ai.gd")
const Ordinary = preload("res://scripts/creatures/creature_ai.gd")
const BRAINS := {
	"ink_drops": "res://scripts/creatures/bestiary/ink_drops_brain.gd",
	"foldling_crane": "res://scripts/creatures/bestiary/foldling_brain.gd",
	"root_lurker": "res://scripts/creatures/bestiary/root_lurker_brain.gd",
	"mirror_shard": "res://scripts/creatures/bestiary/mirror_shard_brain.gd",
	"rune_snake": "res://scripts/creatures/bestiary/rune_snake_brain.gd",
	"star_grain": "res://scripts/creatures/bestiary/star_grain_brain.gd",
}
static var _data: Dictionary = {}

var d                                  # its CreatureDirector (null in a bare test world)
var raw: Dictionary = {}               # its design file, numbers unwrapped (CreatureDef "raw")
var seen_knock: Dictionary = {}
var knocks: Array = []                 # every push it answered: {school, tier, dv, part, at} (tests)
var statuses: Dictionary = {}          # key -> until (its own clock)
var events: Array = []                 # what its rules did: {what, at} (tests and the shots' captions)
var allowed_ids: Array = []            # its tier's moves (design names -> move ids)
var _seen: Fighter = null


## Gives `a` its brain when group A has one for its cid (CreatureDirector.spawn; tests). Returns null for any other creature.
static func wire(a: Creature, difficulty := "trials") -> CreatureBrain:
	var path: String = BRAINS.get(a.cid, "")
	if path == "" or not is_instance_valid(a):
		return null
	var script: GDScript = load(path)
	var def_id: String = script.get("DEF_ID") if script.get("DEF_ID") != null else a.cid
	a.def = CreatureDef.load_def(def_id)
	a.moves = CreatureMoves.new(a, a.def, difficulty)
	a.moves.list = (a.def.get("moves", {}) as Dictionary).duplicate(true)   # (refined per creature: never the cached def)
	a.brain = script.new(a, a.def, difficulty)
	return a.brain


static func data() -> Dictionary:
	if _data.is_empty():
		_data = CreatureDef.unwrap(JSON.parse_string(FileAccess.get_file_as_string(DATA)))
	return _data


## A number from data/creatures/small_a.json ("<creature>.<key>" or a shared "<key>").
static func num(key: String, fallback := 0.0) -> float:
	var v: Variant = data()
	for k in key.split("."):
		if not v is Dictionary or not (v as Dictionary).has(k):
			return fallback
		v = v[k]
	return float(v) if (v is float or v is int) else fallback


static func list(key: String) -> Array:
	var v: Variant = data()
	for k in key.split("."):
		if not v is Dictionary or not (v as Dictionary).has(k):
			return []
		v = v[k]
	return v if v is Array else []


func _init(owner: Creature, def: Dictionary, difficulty_ := "normal") -> void:
	super(owner, def, difficulty_)
	d = owner.director
	raw = def.get("raw", {})
	tier = tier.duplicate(true)
	speed = float(owner.cfg.get("speed", 1.5))
	owner.next_attack = INF   # (the brain owns its attacks: the trial AI's own timer never starts one)
	owner.moves.phase.connect(_on_phase)
	_tier_moves()
	setup()


## The creature's own setup (moves refined, animator, layers). Override.
func setup() -> void:
	pass


## Design file value by path ("attacks.leap_splash.push.J_Ns"), unwrapped.
func spec(path: String, fallback: Variant = null) -> Variant:
	var v: Variant = raw
	for k in path.split("."):
		if not v is Dictionary or not (v as Dictionary).has(k):
			return fallback
		v = v[k]
		if v is Dictionary and (v as Dictionary).has("value") and not (v as Dictionary).has(k):
			v = v.value   # (a number with extra notes, "same_as" ...: CreatureDef.unwrap keeps those whole)
	return v


func specf(path: String, fallback := 0.0, index := 0) -> float:
	var v: Variant = spec(path, fallback)
	if v is Array and not (v as Array).is_empty():
		v = (v as Array)[mini(index, (v as Array).size() - 1)]
	return float(v) if (v is float or v is int) else fallback


## The move `id` with the design's own numbers: its blow's J (push.J_Ns), kind (damage.kind), the form's tell and recover
## (index 1 for a great drop...), its range [lo, hi], radius, school, sever.
func refine(id: String, index := 0, extra := {}) -> void:
	if not c.moves.list.has(id):
		return
	var m: Dictionary = c.moves.list[id]
	var a := "attacks." + id
	m.telegraph_s = specf(a + ".telegraph_s", float(m.telegraph_s), index)
	m.recover_s = specf(a + ".recover_s", float(m.recover_s), index)
	m.active_s = specf(a + ".active_s", float(m.active_s), index)
	var r: Variant = spec(a + ".range_m")
	if r is Array and (r as Array).size() >= 2:
		m.range_m = [float(r[0]), float(r[1])]
	var J := specf(a + ".push.J_Ns", 0.0)
	if J > 0.0:
		m.hit.J_Ns = J
		m.hit.mass_kg = specf(a + ".push.mass_kg", 0.0)
		m.hit.speed_mps = specf(a + ".push.speed_mps", 0.0)
	var kind := String(spec(a + ".damage.kind", ""))
	m.hit.kind = "cut" if kind.begins_with("cut") else ("stab" if kind.begins_with("stab") else ("push" if kind in ["splash"] else "blunt"))
	for k in extra:
		if k in ["J_Ns", "kind", "radius_m", "can_sever", "mass_kg", "speed_mps"]:
			m.hit[k] = extra[k]
		else:
			m[k] = extra[k]


## The tier's moves from the design (ai.tiers.notes.moves: one entry per tier, design names); `names` maps a design word to ids.
func _tier_moves() -> void:
	var notes: Variant = spec("ai.tiers.notes.moves")
	var row := ""
	if notes is Array and (notes as Array).size() == 4:
		row = String(notes[CreatureDef.TIERS.find(difficulty)])
	allowed_ids = moves_for(row)
	tier.moves = allowed_ids if not allowed_ids.is_empty() else ["all"]


## A tier's design text ("leap, drip", "all but erupt", "+ kick") read into move ids. Override `words()` for its names.
func moves_for(row: String) -> Array:
	var all_ids: Array = c.moves.list.keys()
	all_ids.sort()
	if row == "" or row.begins_with("all") and not "but" in row:
		return all_ids
	var out := []
	var w := words()
	if row.begins_with("all but"):
		for id in all_ids:
			if not (row.substr(7).strip_edges() in [id, w.find_key(id)]):
				out.append(id)
		return out
	if row.begins_with("+"):
		var base: Array = moves_for(String((spec("ai.tiers.notes.moves") as Array)[0]))
		out = base.duplicate()
	for word in row.replace("+", "").split(","):
		var k := word.strip_edges()
		var id: String = w.get(k, k)
		if c.moves.list.has(id) and not out.has(id):
			out.append(id)
	out.sort()
	return out


## Design words -> move ids (e.g. {"leap": "leap_splash"}). Override.
func words() -> Dictionary:
	return {}


## The design's poses with their channels renamed onto the rig: `map` design section -> [[rig section, channel, gain], ...]
## (several design sections onto one body add up; a section the map leaves out keeps its name).
static func alias_poses(poses: Dictionary, map: Dictionary) -> Dictionary:
	var out := {}
	for name in poses:
		var q := {}
		for ch: String in poses[name]:
			var dot := ch.find(".")
			var sec := ch.substr(0, dot)
			var axis := ch.substr(dot + 1)
			var to: Array = map.get(sec, [[sec, axis, 1.0]])
			for t: Array in to:
				var key := "%s.%s" % [t[0], t[1] if String(t[1]) != "" else axis]
				q[key] = float(q.get(key, 0.0)) + float(poses[name][ch]) * float(t[2])
		out[name] = q
	return out


func make_anim(poses: Dictionary, phase_poses: Dictionary) -> CreatureAnimator:
	var p := poses.duplicate(true)
	for k in phase_poses:
		if p.has(phase_poses[k]):
			p[k] = p[phase_poses[k]]
	c.anim = CreatureAnimator.new(c, {"poses": p, "states": def_states()})
	return c.anim


func def_states() -> Dictionary:
	return (c.def.get("states", {}) as Dictionary)


# ------------------------------------------------------------------------------------------------------------------------- tick

## The shared head of every tick: knocks and statuses. Returns false when it is dead (nothing else to do).
func head(dt: float) -> bool:
	clock += dt
	since += dt
	if not c.alive:
		go("dead")
		return false
	if not is_same(c.last_knock, seen_knock) and not c.last_knock.is_empty():
		seen_knock = c.last_knock
		var info := c.last_knock
		knocks.append({"school": String(info.get("school", "")), "tier": int(info.get("tier", 0)), "dv": float(info.get("dv", 0.0)),
			"part": String(info.get("part", "")), "at": clock})
		on_knock(info)
	return c.alive


## Its own rule for a push it took (school, tier, part, dv, cut, tk, blast). Override.
func on_knock(_info: Dictionary) -> void:
	pass


func hold(key: String, seconds: float) -> void:
	statuses[key] = maxf(float(statuses.get(key, -INF)), clock + seconds)
	note(key)


func until(key: String) -> bool:
	return clock < float(statuses.get(key, -INF))


func note(what: String) -> void:
	events.append({"what": what, "at": snappedf(clock, 0.001)})
	if events.size() > 64:
		events.pop_front()


## A tell the trial's puzzle set (c.telegraph with no move of ours running) counts down and fires the puzzle's own `fire`.
func legacy(dt: float, ai: Script) -> bool:
	if c.moves.busy() or c.telegraph <= 0.0:
		return false
	c.telegraph = maxf(0.0, c.telegraph - dt)
	if c.telegraph <= 0.0 and ai != null:
		c.next_attack = INF
		ai.call("fire", c)
		c.next_attack = INF
		note("legacy_fire")
	return true


## The state machine's usual body (CreatureBrain.tick without its head): hurt and down, a move running, the target and its read
## delay, then pick a move or approach / strafe. `move_step(id, phase, dt)` runs every step of a move of ours.
func body(dt: float) -> void:
	var rx := c.rx
	if rx != null and rx.lying():
		go("down")
		return
	if rx != null and rx.busy():
		go("hurt")
		return
	if c.moves.busy():
		go("attack")
		move_step(String(c.moves.cur.id), String(c.moves.cur.phase), dt)
		return
	if target == null or not is_instance_valid(target) or not target.alive:
		target = find_target()
		seen_at = clock if target != null else -1.0
	if target == null or clock - seen_at < float(tier.get("read_delay_s", 0.0)):
		go("idle")
		idle(dt)
		return
	var id := pick_move()
	if id != "" and start(id):
		go("attack")
		return
	roam(dt)


func start(id: String) -> bool:
	if not c.moves.start(id, target):
		return false
	note("start:" + id)
	begin(id)
	return true


## A move begins (its tell). Override.
func begin(_id: String) -> void:
	pass


## Every step of a running move. Override.
func move_step(_id: String, _phase: String, _dt: float) -> void:
	pass


## A move's phase changed (CreatureMoves.phase: tell, active, recover, done, interrupted). Override.
func _on_phase(_id: String, _name: String) -> void:
	pass


## No move now: its movement (approach / strafe by default). Override.
func roam(dt: float) -> void:
	var in_any := false
	for m: String in allowed():
		if c.moves.in_range(m, target.torso.global_position):
			in_any = true
			break
	if in_any:
		go("strafe")
		_strafe(dt)
	else:
		go("approach")
		c.seek(target.torso.global_position, speed, dt)
		_face(dt)


func idle(_dt: float) -> void:
	pass


# ------------------------------------------------------------------------------------------------------------- the world it reads

## Its read delay (the tier's read_delay_s): a target it has just noticed is not attacked before that (it moves, it turns).
func acquired() -> bool:
	var w := wiz()
	if w != _seen:
		_seen = w
		seen_at = clock
	return w != null and clock - seen_at >= float(tier.get("read_delay_s", 0.0))


func wiz() -> Fighter:
	if target != null and is_instance_valid(target):
		return target
	return find_target()


func hand() -> Vector3:
	if d != null and is_instance_valid(d) and d.wizard != null:
		return d.hand()
	var w := wiz()
	return w.hand_world("R") if w != null else c.pos()


func drawing() -> bool:
	return d != null and is_instance_valid(d) and d.drawing()


## Its target's view (the off-camera rule): inside the camera's half angle of the way he looks, or he is not drawing.
func in_view() -> bool:
	var w := wiz()
	if w == null:
		return false
	var look := Vector3.FORWARD
	if d != null and is_instance_valid(d) and d.yard != null and is_instance_valid(d.yard.magister):
		look = d.aim()
	else:
		look = w.torso.global_basis.z
	var to := c.pos() - w.torso.global_position
	to.y = 0.0
	look.y = 0.0
	if to.length() < 0.5 or look.length() < 0.01:
		return true
	return to.normalized().dot(look.normalized()) >= cos(deg_to_rad(num("view_half_deg", 50.0)))


## Distance on the floor to its target.
func flat_to(p: Vector3) -> float:
	return Vector2(p.x - c.pos().x, p.z - c.pos().z).length()


func target_still() -> bool:
	var w := wiz()
	return w != null and Vector2(w.torso.linear_velocity.x, w.torso.linear_velocity.z).length() < num("still_mps", 0.6)


## The wizard's part nearest `at` among `names` (shinL, foreR, ...); null when none is live.
func part_of(f: Fighter, names: Array, at: Vector3) -> VoxelPart:
	var best: VoxelPart = null
	for n in names:
		var p: VoxelPart = f.by_name.get(n)
		if p == null or not is_instance_valid(p) or p.severed or p.missing:
			continue
		if best == null or p.global_position.distance_to(at) < best.global_position.distance_to(at):
			best = p
	return best


func wand_fore(f: Fighter) -> VoxelPart:
	var side := "R"
	if d != null and is_instance_valid(d) and d.wizard != null:
		side = d.wizard.wand_side()
	if f.arm.has(side) and is_instance_valid(f.arm[side].fore):
		return f.arm[side].fore
	return null


# ------------------------------------------------------------------------------------------------------------- its blows on him

## One blow of `J` N s on `part` of `f` through the game's hit path (as CreatureMoves._land; the tier's damage_k applied).
func blow(f: Fighter, part: VoxelPart, J: float, kind := "blunt", school := "beasts", from := Vector3.INF, can_sever := false) -> HitEvent:
	if not is_instance_valid(f) or not f.alive or not is_instance_valid(part) or part.fighter != f or part.severed or part.missing:
		return null
	J *= float(tier.get("damage_k", 1.0))
	var origin := c.pos() if from == Vector3.INF else from
	var dir := part.global_position - origin
	dir = dir.normalized() if dir.length() > 0.001 else Vector3.FORWARD
	var speed_ := maxf(1.0, num("blow_speed_mps", 5.0))
	var ev := HitEvent.new()
	ev.set_meta(&"attacking_creature", c.get_instance_id())
	ev.school = school
	ev.kind = kind if kind in ["cut", "stab", "blunt", "burn", "push"] else "blunt"
	ev.point = CreatureMoves.surface_point(part, part.global_position, dir)
	ev.part = String(part.part_name)
	ev.normal = -dir
	ev.mass_kg = J / speed_
	ev.velocity = dir * speed_
	ev.can_sever = can_sever
	ev.time = clock
	if HitQueue.current != null and is_instance_valid(HitQueue.current):
		HitQueue.current.push(ev, f, part, J)
	else:
		SpellHits.apply(ev, f, part, J)
	note("blow:%.1f" % J)
	return ev


## A blast of `J` N s and radius `r` from `centre` on every fighter but itself (Knockback.on_blast + the parts it reaches).
func blast(centre: Vector3, J: float, r: float, school := "beasts", kind := "blunt") -> int:
	var ev := HitEvent.new()
	ev.set_meta(&"attacking_creature", c.get_instance_id())
	ev.school = school
	ev.kind = kind
	ev.point = centre
	ev.normal = Vector3.UP
	var speed_ := maxf(1.0, num("blow_speed_mps", 5.0))
	ev.mass_kg = J * float(tier.get("damage_k", 1.0)) / speed_
	ev.velocity = Vector3.DOWN * speed_
	ev.radius_m = r
	ev.can_sever = false
	ev.time = clock
	var n := 0
	var pool: Array = []
	if Combat.current != null and is_instance_valid(Combat.current):
		pool = Combat.current.fighters
	if pool.is_empty() and d != null and is_instance_valid(d) and d.wizard != null:
		pool = [d.wizard.f]
	for f in pool:
		if f == null or not is_instance_valid(f) or f == c or not (f as Fighter).alive:
			continue
		if HitQueue.current != null and is_instance_valid(HitQueue.current):
			n += HitQueue.current.push_area(ev, f)
		else:
			Knockback.on_blast(ev, f)
			n += 1
	note("blast:%.1f" % J)
	return n


## Solid matter thrown at `at` (SolidPieces: it flies, meets the first thing, pushes, chips and lodges or bounces by its material).
## `count` pieces in a fan of `fan_deg`, at `mps`, ballistic (aimed up for the drop over the distance).
func missiles(from: Vector3, at: Vector3, mat: String, count: int, fan_deg: float, mps: float, mass: float, size_m: float, kind := "stab") -> Array:
	var out := []
	if SolidPieces.current == null or not is_instance_valid(SolidPieces.current):
		return out
	var g := SolidPieces.rf("fly.gravity")
	var to := at - from
	var flat := Vector3(to.x, 0.0, to.z)
	var t := flat.length() / maxf(mps, 0.1)
	var aim := (to + Vector3.UP * 0.5 * absf(g) * t * t).normalized()
	var side := aim.cross(Vector3.UP).normalized()
	for i in count:
		var k := 0.0 if count <= 1 else (float(i) / float(count - 1) - 0.5)
		var dir := aim.rotated(Vector3.UP, deg_to_rad(fan_deg) * k)
		if side.length() < 0.01:
			dir = aim
		var p: Variant = SolidPieces.current.spawn({"mat": mat, "school": "beasts", "form": "bolt", "pos": from + dir * 0.05, "vel": dir * mps,
			"size_m": size_m, "mass_kg": mass, "caster": c, "kind": kind, "can_sever": false, "owner_id": c.get_instance_id()})
		out.append(p)
	note("missiles:%d" % count)
	return out


## A trial stroke disruption (tremor, accuracy, root...) when there is a trial director; recorded either way.
func disrupt(key: String, seconds: float, amount: float) -> void:
	note("disrupt:" + key)
	if d != null and is_instance_valid(d) and d.has_method("disrupt"):
		d.disrupt(key, seconds, amount)


func flash(at: Vector3, color: Color, size := 0.3) -> void:
	if d != null and is_instance_valid(d):
		d.flash(at, color, size)


func cue(key: String) -> void:
	if d != null and is_instance_valid(d):
		d.cue(c, key)


## Drawn deformation on top of the bodies (CreatureVisual reads memory.shape_k: stretch, rot, rise; render only).
func shape(stretch: Vector3, rot := Vector3.ZERO, rise := 0.0) -> void:
	c.memory.shape_k = {"stretch": stretch, "rot": rot, "rise": rise}


func unshape() -> void:
	c.memory.erase("shape_k")


## Cells left in GLB part `name` as a share of its first count (1 when it has none).
func part_share(name: String) -> float:
	var stock := float(c._stock.get(name, 0))
	return float(c.part_left(name)) / stock if stock > 0.0 else 1.0
