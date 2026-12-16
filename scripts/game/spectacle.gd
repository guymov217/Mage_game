class_name Spectacle
extends RefCounted
## The crowd and the man with the scroll (crowd.js, drops.js): how much the spectators love each
## fighter (and their boredom), the Emperor's verdict, the crowd's cheer for a streak, and the
## weapons the crowd throws down into the sand mid-fight. (The announcer's captions, a line in the
## feed on every big moment, are gone: user.)

const FAVOR_GIFTS := [40, 70, 100]
const DROPS := [
	["fish", "Someone in row 9 threw a FISH!", 3], ["chicken", "A rubber chicken lands on the sand. The crowd giggles.", 3],
	["chair", "A folding chair! Classic.", 3], ["plank", "A plank falls from the scaffolding.", 3],
	["goldenSpork", "The Emperor drops his golden spork.", 1], ["swordfish", "A swordfish! Still wet.", 2],
	["goose", "A goose on a stick. It is furious.", 2], ["fishStick", "An angry fish on a stick slaps the ground.", 2],
	["hammer", "A hammer clatters down from the stands.", 2],
	["boing", "A spring sword! BOING!", 2], ["sticky", "A glue mace. Everything sticks to it.", 2],
	["tickler", "A feather duster. Deadly to the dignified.", 1], ["magnet", "A magnet club: pulls iron out of hands.", 2],
	["icicle", "An icicle blade. Chills and shatters.", 2], ["badIdea", "A barrel of Bad Ideas. It is explosive.", 1],
	["bow", "A bow. Hold the left button to draw, release to loose.", 2],
	["javelin", "A javelin. F throws it point first.", 3], ["telescopicSpear", "A telescopic spear. C extends it.", 1],
	["zweihander", "A greatsword falls from the Emperor's box.", 1], ["trident", "A trident. Very Neptune.", 2],
	["flamePole", "A flame pole! C breathes fire.", 1], ["twoPersonSword", "A two-person sword. Grab a friend.", 1],
]
const DROP_INTERVAL := [110.0, 190.0]
var m: Node
var favor := {}          # fighter -> 0..100
var gifted := {}
var time := 0.0
var last_action := 0.0
var events: Array = []   # {f, amount, reason} for the HUD
var last_blow := -99.0   # the last real blow by anyone
var lively_t := 0.0      # the fight's seconds spent within a few of a blow
var fight_t := 0.0
# The streaks the crowd chants for.
var kill_times := {}
# Drops.
var drop_t := 6.0
var recent_drops: Array = []
var drops_on := false

func _init(match_: Node) -> void:
	m = match_

func reset() -> void:
	favor.clear()
	gifted.clear()
	time = 0.0
	last_action = 0.0
	last_blow = -99.0
	lively_t = 0.0
	fight_t = 0.0
	events.clear()
	kill_times.clear()

# ---------- Crowd favour ----------

func get_favor(f) -> float:
	return favor.get(f, 20.0)

func add(f, amount: float, reason := "") -> void:
	if f == null or not is_instance_valid(f):
		return
	if amount > 0.0:
		amount *= float(f.mods.get("favorMult", 1.0))
	favor[f] = clampf(get_favor(f) + amount, 0.0, 100.0)
	if amount >= 5.0:
		last_action = time
	if reason != "":
		events.append({"f": f, "amount": roundi(amount), "reason": reason})

## How much of the fight was fighting, 0..1: the share of its time within five seconds of a
## real blow (by anyone), and how far above indifference the crowd's favour for the party ended.
## The campaign pays a little more for a lively bout (Match.CROWD_BONUS).
func heat(party: Array) -> float:
	var fav := 0.0
	for e in party:
		if e.get("f") != null and is_instance_valid(e.f):
			fav += clampf((get_favor(e.f) - 20.0) / 80.0, 0.0, 1.0)
	fav /= maxf(1.0, float(party.size()))
	var live := lively_t / maxf(10.0, fight_t)
	return clampf(0.6 * live + 0.4 * fav, 0.0, 1.0)

## 0 while the fight is lively, rising to 1 after about 20 s without real action.
func boredom() -> float:
	return clampf((time - last_action - 7.0) / 14.0, 0.0, 1.0)

## The Emperor's thumb at the end of a fight.
func verdict(winner) -> Dictionary:
	var f := get_favor(winner) if winner else 0.0
	if f >= 55.0:
		return {"thumb": "up", "text": "The Emperor is pleased!", "bonus": roundi(f)}
	if f >= 25.0:
		return {"thumb": "side", "text": "The Emperor nods, unimpressed", "bonus": roundi(f / 3.0)}
	return {"thumb": "down", "text": "The Emperor yawns. Next time: lions.", "bonus": 0}

## Every hit the host deals out (after the damage).
func on_hit(h: Dictionary) -> void:
	var a = h.get("attacker")
	var v = h.get("char")
	if a == null or a == v or not is_instance_valid(a) or v == null:
		return
	var J: float = h.get("J", 0.0)
	var res: Dictionary = h.get("res", {})
	var severed: Array = res.get("severed", [])
	if J > 4.0:
		last_blow = time
	# The crowd.
	if J > 8.0:
		add(a, minf(6.0, J * 0.25), "Mighty blow" if J > 30.0 else "")
	if h.get("thrown", false) and J > 5.0:
		add(a, 30.0 if h.get("killed", false) else 10.0, "Deadly throw!" if h.get("killed", false) else "Thrown hit!")
	for p in severed:
		if p.part_name == "head":
			add(a, 45, "Decapitation!")
		elif p.part_name.begins_with("forearm") or p.part_name.begins_with("upperArm"):
			add(a, 22, "Disarmed!")
		else:
			add(a, 20, "Dismembered!")
	if h.get("killed", false):
		add(a, 45 if v.kind == "beast" else 25, "Beast slayer!" if v.kind == "beast" else "Kill!")
	var organs: Array = res.get("organs", [])
	for o in organs:
		match o:
			"heart": add(a, 30, "Heart strike!")
			"spine": add(a, 25, "Spine cut!")
			"brain": add(a, 30, "Brain strike!")
			_: add(a, 8, "")
	if res.get("fractured") is VoxelPart or res.get("broke", "") != "":
		add(a, 12, "Bone breaker!")

func on_death(c) -> void:
	var a = c.last_attacker
	if a == null or a == c or not is_instance_valid(a):
		return
	var list: Array = kill_times.get(a, [])
	list.append(time)
	kill_times[a] = list
	var recent := list.filter(func(t): return time - t < 10.0).size()
	# The crowd chants for a streak: three kills in ten seconds, and the fifth and the tenth of a fight (a beast's death is no part of it).
	if c.kind != "beast" and (recent >= 3 or list.size() == 5 or list.size() == 10):
		chant(a)

func chant(a) -> void:
	m.sfx("cheer", a.torso.global_position if is_instance_valid(a) else Vector3.ZERO)

# ---------- Each step ----------

func update(dt: float) -> void:
	if m.over:
		return
	time += dt
	fight_t += dt
	if time - last_blow < 5.0:
		lively_t += dt
	for e in m.entities:
		var f = e.f
		if not f.alive:
			continue
		var val := get_favor(f)
		var given: int = gifted.get(f, 0)
		for level in FAVOR_GIFTS:
			if val >= level and given < level:
				gifted[f] = level
				given = level
		if val >= 100.0:
			favor[f] = 65.0
			gifted[f] = 40
			if m.me != null and f == m.me.f and not m.headless:
				Achievements.unlock("darling")
		# Passive gladiators slowly lose the crowd.
		if time - last_action > 6.0:
			favor[f] = maxf(0.0, get_favor(f) - dt * 1.2)
	if drops_on:
		drop_t -= dt
		if drop_t <= 0.0:
			drop_t = randf_range(DROP_INTERVAL[0], DROP_INTERVAL[1])
			arena_drop()

## A weapon from the stands lands on a clear patch of sand, for anyone to grab.
func arena_drop() -> void:
	var pool := DROPS.filter(func(d): return not recent_drops.has(d[0]) and not Data.preset(d[0]).is_empty())
	if pool.is_empty():
		return
	var total := 0
	for d in pool:
		total += d[2]
	var r := randf() * total
	var pick: Array = pool[-1]
	for d in pool:
		r -= d[2]
		if r <= 0.0:
			pick = d
			break
	recent_drops = recent_drops.slice(-4) + [pick[0]]
	var lim := 15.0 - 1.5
	for tries in 12:
		var a := randf() * TAU
		var rr := sqrt(randf()) * (lim - 1.0)
		var cand := Vector3(sin(a) * rr, 7.0, cos(a) * rr)
		cand = m.fit_place(cand, 1.0)   # (a map: on the court's own ground, off its cover)
		var clear := true
		for e in m.entities:
			if e.f.alive and Vector2(e.f.torso.global_position.x - cand.x, e.f.torso.global_position.z - cand.z).length() < 2.2 * e.f.S:
				clear = false
		if clear:
			m.spawn_loose_weapon(Data.preset(pick[0]), cand)
			m.feed.emit(pick[1])
			if m.role == "host":
				Net.send_all("feed", pick[1])
			m.sfx("cheer", cand, 0.4)
			return
