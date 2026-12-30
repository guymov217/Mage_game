class_name CreatureBrain
extends RefCounted
## The state machine every new creature's AI extends (docs/bestiary/FRAMEWORK.md "brain"). CreatureDirector ticks a creature's
## brain in place of the trial's own AI when it has one (Creature.brain). States, each a method a creature file may override:
##   idle      no target, or waiting out its read delay (the difficulty's read_delay_s after it first sees one)
##   approach  out of every ready move's range: seek toward it (Creature.seek at `speed`)
##   strafe    in range, its moves cooling: circle the target at `strafe_m`, facing it
##   attack    a move started (CreatureMoves.start: tell -> active -> recover); the brain waits for it
##   hurt      CreatureReact holds it (staggered, gripped): nothing is decided until it lets go
##   down      knocked down or rising (CreatureReact.lying)
##   dead
## Difficulty (CreatureDef tiers: trials, easy, normal, hard): telegraph_k and cooldown_k reach CreatureMoves; aggression is the
## share of chances it takes to attack when a move is ready (seeded per creature: deterministic); `moves` limits which moves the
## tier allows (["all"] or ids); read_delay_s is how long it watches before its first move. Bosses resist by phase in
## CreatureReact, never here. Override pick_move() to choose, enter_<state>() / <state>(dt) to add behaviour.

const STATES := ["idle", "approach", "strafe", "attack", "hurt", "down", "dead"]

var c: Creature
var state := "idle"
var since := 0.0
var target: Fighter = null
var difficulty := "normal"
var tier: Dictionary = {}
var speed := 1.5
var strafe_m := 2.0
var seen_at := -1.0
var rng := RandomNumberGenerator.new()
var history: Array = []   # {from, to, at} (tests)
var clock := 0.0


func _init(owner: Creature, def: Dictionary, difficulty_ := "normal") -> void:
	c = owner
	difficulty = difficulty_ if difficulty_ in CreatureDef.TIERS else "normal"
	tier = (def.get("tiers", {}) as Dictionary).get(difficulty, {})
	rng.seed = hash([owner.cid, owner.serial, difficulty])
	if owner.moves == null:
		owner.moves = CreatureMoves.new(owner, def, difficulty)


func go(to: String) -> void:
	if to == state:
		return
	history.append({"from": state, "to": to, "at": clock})
	if history.size() > 64:
		history.pop_front()
	state = to
	since = 0.0
	if has_method("enter_" + to):
		call("enter_" + to)


## The fighter it goes after: the nearest live one of another team (Combat's fighters, else the director's wizard).
func find_target() -> Fighter:
	var best: Fighter = null
	var bd := INF
	var pool: Array = []
	if Combat.current != null and is_instance_valid(Combat.current):
		pool = Combat.current.fighters
	if pool.is_empty() and c.director != null and is_instance_valid(c.director) and "wizard" in c.director and c.director.wizard != null:
		pool = [c.director.wizard.f]
	for f in pool:
		if f == null or not is_instance_valid(f) or f == c or not (f as Fighter).alive or (f as Fighter).team == c.team:
			continue
		# Blind Spot only removes the one wizard from new target choices.
		if c.get_meta(&"blind_spot_from", 0) == f.get_instance_id():
			continue
		var d := (f as Fighter).torso.global_position.distance_to(c.pos())
		if c.has_meta(&"tear_range_m") and d > float(c.get_meta(&"tear_range_m")):
			continue
		if preload("res://scripts/duel/pairs/scent_hunt.gd").prefer(f, null, best, d, bd, int(c.memory.get("summoner", -1))):
			bd = d
			best = f
	return best


## The moves its difficulty allows.
func allowed() -> Array:
	var ms: Array = tier.get("moves", ["all"])
	var out := []
	for id: String in c.moves.list:
		if ms.has("all") or ms.has(id):
			out.append(id)
	out.sort()
	return out


## Which move to start now (a ready one in range, by aggression); "" for none. Override for a creature's own choice.
func pick_move() -> String:
	if target == null:
		return ""
	for id: String in allowed():
		if c.moves.ready(id) and c.moves.in_range(id, target.torso.global_position):
			if rng.randf() <= float(tier.get("aggression", 0.75)):
				return id
	return ""


func tick(dt: float) -> void:
	clock += dt
	since += dt
	if not c.alive:
		go("dead")
		return
	var rx := c.rx
	if rx != null and rx.lying():
		go("down")
		return
	if rx != null and rx.busy():
		go("hurt")
		return
	if c.moves.busy():
		go("attack")
		_face(dt)
		return
	if c.has_meta(&"blind_ribbon"):
		return
	if target == null or not is_instance_valid(target) or not target.alive:
		target = find_target()
		seen_at = clock if target != null else -1.0
	if target == null or clock - seen_at < float(tier.get("read_delay_s", 0.0)):
		go("idle")
		if has_method("idle"):
			call("idle", dt)
		return
	var id := pick_move()
	if id != "" and c.moves.start(id, target):
		go("attack")
		return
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
		c.seek(_stale_point(), speed, dt)
		_face(dt)


## Horizontal bearing for gaze-sensitive spells. Read the visible pose,
## not a target reference that may already have changed or disappeared.
func gaze_axis() -> Vector3:
	var yaw := c.torso.global_rotation.y
	return Vector3(sin(yaw), 0.0, cos(yaw))


func _stale_point() -> Vector3:
	if c.has_meta(&"stale_viewer") and is_instance_valid(c.get_meta(&"stale_viewer")):
		return c.get_meta(&"stale_viewer").old_point(c,target)
	return target.torso.global_position


func _face(dt: float) -> void:
	if target != null and is_instance_valid(target):
		c.face(_stale_point(), dt)


func _strafe(dt: float) -> void:
	var to := c.pos() - _stale_point()
	to.y = 0.0
	var r := to.length()
	if r < 0.001:
		return
	var side := to.normalized().rotated(Vector3.UP, 0.5 * dt * speed / maxf(strafe_m, 0.5))
	c.seek(_stale_point() + side * strafe_m + Vector3(0.0, c.home.y, 0.0), speed * 0.6, dt)
	_face(dt)
