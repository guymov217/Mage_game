extends Node
## Fifty throws at each bare shape of the size of a special thing (map_things.gd), by the real aimed throw: the solid telekinetic
## bolt, the grip, the player's look at the moment it lets go, the flight. How often does he hit, where, how high, how fast, and
## how long is he without control? Two throwers: one who has understood that a man flies the way she looks (she looks along the
## line from him to the thing, a little off), and one who simply looks at the thing. Not a suite.
##   N=50   SHAPES=boiler,tomb   AIMS=line,naive     Run: --headless --fixed-fps 120 -- --probe map_things_throws
const Kit := preload("res://tests/duel_c_kit.gd")
const Bells := preload("res://tests/bell_throw_kit.gd")
const Things := preload("res://scripts/ordan/maps/map_things.gd")
const Block := preload("res://tests/map_thing_block.gd")
const SHAPES := {
	"boiler": [["drum", Vector3(0.93, 2.0, 0), Vector3(0, 1.2, 0), "bronze"]],
	"tomb": [["drum", Vector3(1.1, 1.3, 0), Vector3(0, 0.65, 0), "stone"], ["drum", Vector3(0.38, 3.7, 0), Vector3(0, 3.15, 0), "stone"]],
}


func _ready() -> void:
	_run.call_deferred()


static func _env(key: String, or_: String) -> String:
	return OS.get_environment(key) if OS.get_environment(key) != "" else or_


func _run() -> void:
	for shape: String in _env("SHAPES", "boiler,tomb").split(","):
		for how: String in _env("AIMS", "line,naive").split(","):
			await _fifty(shape, how, int(_env("N", "50")))
	get_tree().quit()


func _fifty(shape: String, how: String, n: int) -> void:
	Block.solids = SHAPES[shape]
	Block.lasts = 1.0
	Block.rides = false
	Block.back = false
	Block.ring = 0.0
	Things.trial = [["block", Block, Vector3.ZERO]]
	var rng := RandomNumberGenerator.new()
	rng.seed = 5150
	var m := Kit.start(self, {"mode": "net", "arena": "alchemy_lab", "party": true, "open_arena": true, "players": 4, "round_s": 480.0,
		"final_test_at_s": 479.0, "dedicated": true, "local_slot": 1})
	m._fight()
	var pulses := m.court.get_node_or_null("PartyRules")
	if pulses != null:
		pulses.set_physics_process(false)
	var th: Variant = m.court.things
	var b: Block = th.things[0]
	var hits := 0
	var tried := 0
	var rows := []
	var misses := []
	for i in n:
		var a := TAU * rng.randf()
		var out := Vector3(sin(a), 0, cos(a))
		var far := rng.randf_range(1.8, 4.6)       # him to the thing's middle
		var side := rng.randf_range(-70.0, 70.0)   # where she stands, round him, from straight behind him
		var off := rng.randfn(0.0, 5.0)            # what she is wrong by, degrees
		var pitch := deg_to_rad(rng.randf_range(-12.0, 6.0))
		var gap := rng.randf_range(1.8, 4.5)
		var at := out * far
		var her := at + out.rotated(Vector3.UP, deg_to_rad(side)) * gap
		for s in 2:
			m.respawn(s, her if s == 0 else at, atan2(-her.x, -her.z) if s == 0 else atan2(her.x - at.x, her.z - at.z))
			m.protected_until[s] = 0.0
			m.wizard(s).f.untouchable = false
		th._stage(b, Things.READY, 0.0)
		th.spans.clear()
		await Kit.steps(self, 30)
		_look(m, how, off, pitch)
		if not await Bells.lift(self, m, 0, 1, 700000 + i):
			continue
		tried += 1
		var f := m.wizard(1).f
		var hit := {}
		var near := INF
		var over := 0.0
		var hits0 := m.court.knock.hits.size()
		for tick in 260:
			_look(m, how, off, pitch)
			await Kit.steps(self, 1)
			var c := Knockback.com(f)
			var d := c.slide(Vector3.UP).length()
			if d < near:
				near = d
				over = c.y
			if b.state == Things.ACTIVE:
				hit = m.court.knock.hits.slice(hits0).filter(func(h): return h.has("thing")).back()
				break
			if f.state == "down" and tick > 150 and Knockback.com_velocity(f).length() < 0.4:
				break
		if hit.is_empty():
			misses.append([snappedf(far, 0.1), roundi(side), snappedf(near, 0.01), snappedf(over, 0.01), "wall" if m.court.knock.hits.slice(hits0).any(func(h): return h.get("slam", false)) else ""])
			continue
		hits += 1
		var c0 := Knockback.com(f)
		var into := (Vector3.ZERO - c0).slide(Vector3.UP).normalized()
		var v: Vector3 = b.blow
		var beside := absf(c0.slide(Vector3.UP).cross(v.normalized()).y)
		for tick in 620:
			await Kit.steps(self, 1)
			if not th.spans.is_empty():
				break
		rows.append({"part": String(hit.part.part_name), "y": hit.at.y, "com": c0.y, "mps": v.length(), "beside": beside, "square": rad_to_deg(v.angle_to(into)),
			"up": th.spans[0].s if not th.spans.is_empty() else INF, "far": far})
	print("THROWS %s, %s: %d of %d hit it (%d gripped)" % [shape, how, hits, n, tried])
	if not rows.is_empty():
		print("   first touch at height m: %s | his middle then: %s | speed m/s: %s" % [_spread(rows, "y"), _spread(rows, "com"), _spread(rows, "mps")])
		print("   his line passes beside its middle by m: %s | touch to standing s: %s" % [_spread(rows, "beside"), _spread(rows, "up")])
		var parts := {}
		for r: Dictionary in rows:
			parts[r.part] = int(parts.get(r.part, 0)) + 1
		print("   first part: %s" % [parts])
		print("   his middle under 1.15 m: %d, 1.15 to 1.5: %d, over: %d" % [rows.filter(func(r): return r.com < 1.15).size(), rows.filter(func(r): return r.com >= 1.15 and r.com < 1.5).size(), rows.filter(func(r): return r.com >= 1.5).size()])
		for lim: Array in [[1.8, 2.7], [2.7, 3.7], [3.7, 4.7]]:
			var here := rows.filter(func(r): return r.far >= lim[0] and r.far < lim[1]).size()
			var lost := misses.filter(func(r): return r[0] >= lim[0] and r[0] < lim[1]).size()
			print("   from %.1f to %.1f m: %d of %d" % [lim[0], lim[1], here, here + lost])
		print("   not up inside 3.4 s: %s" % [rows.filter(func(r): return r.up > 3.4).map(func(r): return snappedf(r.up, 0.01))])
	print("   misses [from m, she stood at deg, nearest m, height there, a wall]: %s" % [misses])
	await Kit.close(self, m)
	Things.trial = []


func _look(m: DuelMatch, how: String, off: float, pitch: float) -> void:
	var from: Vector3 = m.wizard(1 if how == "line" else 0).f.torso.global_position
	m.cams[0].yaw = Bells.yaw_to(from, Vector3.ZERO) + deg_to_rad(off)
	m.cams[0].pitch = pitch


static func _spread(rows: Array, key: String) -> String:
	var v := rows.map(func(r): return float(r[key]))
	v.sort()
	return "%.2f / %.2f / %.2f" % [v[0], v[v.size() / 2], v[-1]]
