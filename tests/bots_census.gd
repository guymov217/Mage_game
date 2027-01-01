extends Node
## What bots of the social rooms do to each other (a probe, not a gate suite): one JSON line a round, `BOTS {...}`.
##   -- --probe bots_census        MAPS=lake,library (all seven)  ROUNDS=3 (the ranks 2, 3, 4 in turn; FROM=1: not the first)  SEED=1  SEATS=4
##   off_*: gripped or off his feet, the suites' own measure of "without control" (worst_s and lost_s follow a flight to its end)
##   long: who was without control over 3.4 s: [seat, till, s, steps of each why]; STUCK lines say, every 3.4 s, how he lies and what touches him
##   PARTY=0: an ordinary duel for two instead, and only what its bots did, as one number: the same with BOTS=1 and BOTS=0
##   BOTS=0: as it was before (bots throw only by chance, and the lake has nothing near its middle)
const SOCIAL := preload("res://scripts/duel/duel_arenas.gd").SOCIAL
var row := {}
var m: DuelMatch
var seats: Array = []


func _env(k: String, d: String) -> String:
	var v := OS.get_environment(k)
	return v if v != "" else d


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	Tuning.value("party.bots_throw").on = _env("BOTS", "1") == "1"
	for map: String in _env("MAPS", ",".join(SOCIAL)).split(","):
		for i in range(int(_env("FROM", "0")), int(_env("ROUNDS", "3"))):
			await _round(map, 2 + i % 3, int(_env("SEED", "1")) * 100 + i)
	get_tree().quit()


## Why his body is not his own right now, "" when it is. (hurt: his wounds do not let him stand, he fights on from the floor.)
static func lost(f: Fighter, knock: Knockback) -> String:
	if knock.gripped(f):
		return "gripped"
	var fl: Dictionary = knock.flights.get(f.get_instance_id(), {})
	if not fl.is_empty() and not fl.has("landed"):
		return "thrown"
	if f.state != "stand":
		return "rising" if f.state == "rising" else ("down" if f.can_stand() else "hurt")
	return ""


## What lies against his body or presses on it.
static func _touch(f: Fighter) -> Array:
	var out := {}
	var ball := SphereShape3D.new()
	ball.radius = 0.16
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = ball
	q.exclude = f.parts.filter(func(p: Variant) -> bool: return is_instance_valid(p)).map(func(p: VoxelPart) -> RID: return p.get_rid())
	for p: Variant in f.parts:
		if is_instance_valid(p) and not p.severed:
			q.transform.origin = p.global_position
			for hit: Dictionary in f.get_world_3d().direct_space_state.intersect_shape(q, 6):
				if is_instance_valid(hit.collider):
					var of: String = str(hit.collider.get_parent().name) + "/" + str(hit.collider.name)
					out[of] = str(out.get(of, "")) + " " + str(p.part_name)
	return out.keys().map(func(k: String) -> String: return k + ":" + out[k])


func _plain(map: String, tier: int, sd: int) -> void:
	seed(sd)
	m = DuelMatch.start(self, {"headless": true, "probe": true, "mode": "bot", "foe": "bot", "bot_tier": tier, "seed": sd, "arena": map, "rounds_to_win": 2, "max_rounds": 1, "between_s": 0.1, "first_matches": false})
	while m._building or not is_instance_valid(m.court):
		await get_tree().physics_frame
	var other := DuelBot.drive(m.court, m.casters[0], tier, DuelMatch.round_seed(sd, 1))
	var n := 0
	while not m.phase in ["over", "match_over"]:
		await get_tree().physics_frame
		n += 1
	var did := [m.bot, other].map(func(b: DuelBot) -> Array: return b.history.map(func(e: Dictionary) -> Array: return [e.t, e.what]))
	print("PLAIN ", map, " rank ", tier, " seed ", sd, " steps ", n, " acts ", did[0].size() + did[1].size(), " throws in the book ", m.bot._throws != null, " hash ",
		hash([did, m.wizard(0).f.torso.global_transform, m.wizard(1).f.torso.global_transform, m.court.rules.losses(), m.last]))
	m.queue_free()
	Engine.time_scale = 1.0
	for i in 4:
		await get_tree().physics_frame


func _round(map: String, tier: int, sd: int) -> void:
	if _env("PARTY", "1") == "0":
		await _plain(map, tier, sd)
		return
	seed(sd)
	var n := 2 if map == "courtyard" else int(_env("SEATS", "4"))
	var wall := Time.get_ticks_msec()
	m = DuelMatch.start(self, {"headless": true, "probe": true, "mode": "bot", "foe": "bot", "bot_tier": tier, "seed": sd, "arena": map, "party": true,
		"players": n, "training": n > 2, "rounds_to_win": 2, "max_rounds": 1, "between_s": 0.1, "first_matches": false, "land_wait": true})
	while m._building or not is_instance_valid(m.court):
		await get_tree().physics_frame
	if _env("BOTS", "1") != "1":
		for b: Breakable in Breakable.all.duplicate():
			if is_instance_valid(b) and b.model in ["party_sled", "party_bench"]:
				b.free()
	var bot := DuelBot.drive(m.court, m.casters[0], tier, DuelMatch.round_seed(sd, 1))
	row = {"map": map, "seats": n, "tier": tier, "seed": sd, "tk": 0, "grips": 0, "broken": {}, "walls": 0, "order": [], "twice": 0, "thrown_s": [], "long": [], "off_thrown_s": []}
	seats = []
	for s in n:
		seats.append({"out": 0, "run": 0, "worst": 0, "hurt": 0, "grip": false, "why": {}, "off": 0, "off_worst": 0, "off_grip": false})
		m.casters[s].cast.connect(func(ev: CastEvent) -> void:
			if ev.spec != null and ev.spec.form == "bolt" and ev.spec.subject == "telekinesis":
				row.tk += 1)
	m.court.knock.pushed.connect(func(f: Fighter, info: Dictionary) -> void:
		if info.get("grip", false) and info.has("thrower"):
			row.grips += 1
			row.twice += int(not row.order.is_empty() and row.order[-1][1] == f.slot)
			row.order.append([int(info.thrower), f.slot, snappedf(m.clock, 0.1)]))
	m.court.knock.impact.connect(func(_f: Fighter, what: Object, _J: float) -> void:
		if what is Breakable and what.broken and what.structure == null and what.model != "":
			row.broken[what.model] = int(row.broken.get(what.model, 0)) + 1)
	m.court.knock.wall_slam.connect(func(_a: Vector3, _n: Vector3, _s: float) -> void: row.walls += 1)
	var steps := 0
	while not m.phase in ["over", "match_over"]:
		await get_tree().physics_frame
		if not m.phase in ["fight", "final_test"]:
			continue
		steps += 1
		for s in n:
			var w := m.wizard(s)
			if m.is_out(s) or not is_instance_valid(w) or not w.f.alive:
				continue
			var why := lost(w.f, m.court.knock)
			var seat: Dictionary = seats[s]
			# (A smash's flight is followed half a second past the moment he stands again: whether he can act, his state tells.)
			if m.court.knock.gripped(w.f) or w.f.state != "stand" and w.f.can_stand():
				seat.off += 1
				seat.off_grip = seat.off_grip or why == "gripped"
				seat.off_worst = maxi(seat.off_worst, seat.off)
				if seat.off % 408 == 0:
					print("STUCK ", map, " ", sd, " seat ", s, " for ", seat.off, " ", w.f.state, " rise ", snappedf(w.f.rise_t, 0.01), " stall ", snappedf(w.f.rise_stall, 0.01), " timer ", snappedf(w.f.down_timer, 0.1), " up ",
						snappedf(w.f.torso.global_basis.y.y, 0.01), " at ", w.f.torso.global_position.snappedf(0.01), " speed ", snappedf(w.f.torso.linear_velocity.length(), 0.01), " on him ", _touch(w.f))
			else:
				if seat.off_grip:
					row.off_thrown_s.append(snappedf(seat.off / 120.0, 0.01))
				seat.off = 0
				seat.off_grip = false
			if why == "hurt":
				seat.hurt += 1
			if why in ["", "hurt"]:
				if seat.grip:
					row.thrown_s.append(snappedf(seat.run / 120.0, 0.01))
				if seat.run > 408:
					row.long.append([s, snappedf(m.clock, 0.01), snappedf(seat.run / 120.0, 0.01), seat.why])
				seat.run = 0
				seat.grip = false
				seat.why = {}
			else:
				seat.out += 1
				seat.grip = seat.grip or why == "gripped"
				seat.run += 1
				seat.why[why] = int(seat.why.get(why, 0)) + 1
				seat.worst = maxi(seat.worst, seat.run)
	for s in n:      # (somebody the end of the round found without control)
		if seats[s].run > 408 or seats[s].off > 408:
			row.long.append([s, snappedf(m.clock, 0.01), snappedf(maxi(seats[s].run, seats[s].off) / 120.0, 0.01), seats[s].why])
	row.length_s = snappedf(steps / 120.0, 0.1)
	row.cause = m.last.get("cause", "")
	row.deaths = range(n).filter(func(s: int) -> bool: return m.is_out(s) or not m.wizard(s).f.alive).size()
	row.lost_s = seats.map(func(x: Dictionary) -> float: return snappedf(x.out / 120.0, 0.1))
	row.worst_s = seats.map(func(x: Dictionary) -> float: return snappedf(x.worst / 120.0, 0.01))
	row.off_worst_s = seats.map(func(x: Dictionary) -> float: return snappedf(x.off_worst / 120.0, 0.01))
	row.hurt_s = seats.map(func(x: Dictionary) -> float: return snappedf(x.hurt / 120.0, 0.1))
	row.bots = []
	for b in m.court.get_children():
		if b is DuelBot and b._throws != null:
			for e: Dictionary in b._throws.log_:
				row.bots.append([b.wizard.slot, e.victim, e.kind, e.result, snappedf(e.t, 0.1)] + ([snappedf(e.shot.far, 0.1), snappedf(e.shot.near, 0.01), snappedf(e.shot.v, 0.1), e.shot.ward, e.shot.other] if e.has("shot") and not e.shot.is_empty() else []))
	row.asides = 0
	for b in m.court.get_children():
		if b is DuelBot:
			row.asides += b.history.filter(func(e: Dictionary) -> bool: return e.what == "step_aside").size()
	row.driven = is_instance_valid(bot)
	row.wall_s = snappedf((Time.get_ticks_msec() - wall) / 1000.0, 0.1)
	print("BOTS ", JSON.stringify(row))
	m.queue_free()
	Engine.time_scale = 1.0
	for i in 4:
		await get_tree().physics_frame
