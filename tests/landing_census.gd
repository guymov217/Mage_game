extends Node
## How seeded knockouts end in an offline party room (a probe, not a gate suite: main.gd -- --probe landing_census). One
## JSON line each: was the loser on the floor when the live picture was cut off before (the end of the half-second beat)
## and when it is now, how he settled, how much longer that took, and whether the player's own eyes had him in the picture.
##   KIND=bots    two of the game's bots fight it out   |   KIND=thrown  a lethal telekinetic bolt, or a death in mid-flight,
##                from a seeded place in a seeded direction   |   KIND=group  three bots, the library
##   SEEDS=1-20   ARENA=courtyard   TIER=4   WAIT=1 (0: nobody waits and the camera is left alone; same fight)
const Kit := preload("res://tests/duel_c_kit.gd")
const Beat := preload("res://scripts/duel/landing_beat.gd")
var m: DuelMatch
var kind := _env("KIND", "bots")


func _ready() -> void:
	_run.call_deferred()


func _env(k: String, d: String) -> String:
	var v := OS.get_environment(k)
	return v if v != "" else d


func _run() -> void:
	var span := _env("SEEDS", "1-20").split("-")
	for sd in range(int(span[0]), int(span[-1]) + 1):
		await _round(sd)
	get_tree().quit()


func _round(sd: int) -> void:
	var tier := int(_env("TIER", "4"))
	var o := {"seed": sd, "party": true, "mode": "bot", "foe": "bot", "bot_tier": tier, "headless": true, "drive_time_scale": true, "land_wait": _env("WAIT", "1") == "1",
		"arena": _env("ARENA", "library" if kind == "group" else "courtyard"), "first_matches": false, "probe": true}
	match kind:
		"thrown":
			o.merge({"foe": "dummy", "clear_lane": true}, true)
		"group":
			o.merge({"training": true, "players": 3}, true)
	m = DuelMatch.start(self, o)
	if kind == "thrown":
		await Kit.fight(self, m)
		await _throw(sd)
	else:
		DuelBot.drive(m.court, m.casters[0], tier, DuelMatch.round_seed(sd, 1), {})
	while m.phase != "over":
		await get_tree().physics_frame
	var row := {"seed": sd, "kind": kind, "arena": m.opts.arena, "cause": m.last.cause, "t": m.last.time_s, "loser": m.last.loser_slot}
	if int(m.last.loser_slot) >= 0 and m.last.cause != "time":
		await _landing(row)
	print("CENSUS ", JSON.stringify(row))
	m.queue_free()
	Engine.time_scale = 1.0
	await Kit.steps(self, 3)


func _throw(sd: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var f := m.wizard(1).f
	var near := sd % 2 == 0           # (every second one within reach of the outer wall at x = 10)
	f.teleport(Vector3(rng.randf_range(7.6, 8.4) if near else rng.randf_range(-1.0, 2.5), 0.0, rng.randf_range(-5.4, -4.2)))
	await Kit.steps(self, 32)
	var yaw := PI / 2 + (rng.randf_range(-0.5, 0.5) if near else rng.randf_range(-PI, PI))
	m.cams[0].yaw = yaw
	m.cams[0].pitch = 0.0
	var way := Vector3(sin(yaw), 0.0, cos(yaw))
	var chest := f.torso.global_position
	m.wizard(0).f.teleport(Vector3(chest.x, 0.0, chest.z) - way * 3.2)     # (the thrower stands behind his throw)
	await Kit.steps(self, 6)
	chest = f.torso.global_position
	var at_once := (sd / 2) % 2 == 0
	if at_once:
		f.hit_taken.connect(func(_f: Fighter, _res: Dictionary) -> void: f.die("heart"), CONNECT_ONE_SHOT)
	var from := chest - way * 1.8
	SpellPhysics.bolt({"school": "telekinesis", "caster": m.wizard(0).f, "from": from, "to": chest, "size": 2, "charge": 2.5, "J": 110.4, "speed": 18.0, "cast": 800007})
	var grabbed := false
	for i in 250:
		await Kit.steps(self, 1)
		if m.phase == "over":
			return
		grabbed = grabbed or not m.court.knock.grips.is_empty()
		if grabbed and m.court.knock.grips.is_empty():
			break
	await Kit.steps(self, rng.randi_range(2, 30))
	f.die("heart")


func _landing(row: Dictionary) -> void:
	var f: Fighter = m.wizard(m.last.loser_slot).f
	var beat := roundi(Tuning.f("duel.round_end_slowmo_s") * 120.0)
	var eyes: MagisterCam = m.cams[0]
	var own: bool = int(m.last.loser_slot) == 0
	var n := 0
	var seen_n := 0
	var worst := 0.0
	var most := 200 if not m.beat.waits() else 400
	while n < most and (n < beat or not m._beat_over or not m.beat.waits()):
		await get_tree().physics_frame
		n += 1
		if n == beat:
			row.before = Beat.on_floor(f)
			row.before_h = snappedf(f.torso.global_position.y - f.ground_level, 0.01)
			row.before_v = snappedf(f.torso.linear_velocity.length(), 0.01)
		if not own:
			var to := eyes.global_transform.affine_inverse() * f.torso.global_position
			var off := maxf(absf(to.x / to.z) / (tan(deg_to_rad(eyes.fov * 0.5)) * 16.0 / 9.0), absf(to.y / to.z) / tan(deg_to_rad(eyes.fov * 0.5))) if to.z < 0.0 else 9.0
			seen_n += int(off < 1.0)
			worst = maxf(worst, off)
	var e: Dictionary = m.beat.falls[int(m.last.loser_slot)]
	row.now = Beat.on_floor(f)
	row.now_v = snappedf(f.torso.linear_velocity.length(), 0.01)
	row.how = e.how
	row.fell_s = snappedf(e.t, 0.01)
	row.more_s = snappedf((n - beat) / 120.0, 0.01)
	row.thrown = e.thrown
	row.slam = e.slam
	row.walls = m.beat.slams.size()
	row.hat = is_instance_valid(m.wizard(m.last.loser_slot).hat) and m.wizard(m.last.loser_slot).hat.flown
	row.now_h = snappedf(f.torso.global_position.y - f.ground_level, 0.01)
	var from := f.torso.global_position
	await Kit.steps(self, 96)
	row.later_h = snappedf(f.torso.global_position.y - f.ground_level, 0.01)
	row.later_m = snappedf(from.distance_to(f.torso.global_position), 0.01)     # (how far he still went in the next 0.8 s)
	if not own:
		row.in_view = snappedf(float(seen_n) / n, 0.01)
		row.off = snappedf(worst, 0.01)
