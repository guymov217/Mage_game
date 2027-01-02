extends "res://tests/duel_a_kit.gd"
## The lake's hanging block of ice and the people round it (scripts/ordan/maps/things/ice_block.gd): ice pushes, it never puts
## anybody anywhere. Bystanders stand and walk where they like, some are blown over by something else, the round ends in the
## middle: nobody jumps, nobody stays in it, nobody is without control for longer than the one limit, whatever felled him; what is
## left of it stops who walks against it, and it is solid to everybody again. At the start it hides nobody.
##   PLAYS=n: so many in each room; SEATS=n: only that room; SEED=n: other places.
const Kit := preload("res://tests/duel_c_kit.gd")
const Ices := preload("res://tests/ice_block_kit.gd")
const Look := preload("res://tests/thing_kit.gd")
const Things := preload("res://scripts/ordan/maps/map_things.gd")
const Ice := preload("res://scripts/ordan/maps/things/ice_block.gd")
const Many := preload("res://tests/test_thing_ice_block_many.gd")
const JUMP_M := 0.3
const INSIDE_S := 0.9
const LIMIT_S := 3.41


func _env(key: String, or_: int) -> int:
	return int(OS.get_environment(key)) if OS.get_environment(key) != "" else or_


## Everybody, step by step, by the suite's own clock: how far he moved in one, how long he was not on his feet, how long the inner
## half of a part of him was in something that stood. (A standing man's legs meet nothing in this game, a table no more than ice.)
class Watch:
	var m: DuelMatch
	var b: Ice
	var was := {}
	var down := {}
	var up := {}
	var in_ := {}
	var falls := []
	var jumps := []
	var stays := []
	var longest_in := 0.0
	var fastest := 0.0
	var clock := 0.0

	func step() -> void:
		clock += 1.0 / Engine.physics_ticks_per_second
		var tick := Engine.get_physics_frames()
		for w: Wizard in m.court.wizards:
			var f := w.f
			if not f.alive or f.torso == null:
				down.erase(w.slot)
				continue
			var at := f.torso.global_position
			if was.has(w.slot):
				var far := (at - (was[w.slot] as Vector3)).length()
				fastest = maxf(fastest, far * Engine.physics_ticks_per_second if not m.court.things.held(f) and b.state != Ice.READY else 0.0)
				if far > JUMP_M:
					jumps.append([w.slot, snappedf(far, 0.01), f.state, snappedf(m.court.things.age_of(b), 0.01)])
			was[w.slot] = at
			if f.state == "stand":
				if down.has(w.slot):
					up[w.slot] = up.get(w.slot, 0.0) + 1.0 / Engine.physics_ticks_per_second
					if float(up[w.slot]) >= 0.25:
						falls.append([w.slot, snappedf(clock - 0.25 - float(down[w.slot][0]), 0.01), down[w.slot][1]])
						down.erase(w.slot)
			else:
				up.erase(w.slot)
				down.get_or_add(w.slot, [clock, snappedf(m.court.things.age_of(b), 0.01)])
			if (tick + w.slot) % 6 == 0:
				var i := in_solid(f)
				if i < 0:
					in_.erase(w.slot)
				else:
					in_[w.slot] = float(in_.get(w.slot, 0.0)) + 0.05
					longest_in = maxf(longest_in, in_[w.slot])
					if absf(float(in_[w.slot]) - INSIDE_S) < 0.02:
						stays.append([w.slot, i, f.state, snappedf(m.court.things.age_of(b), 0.01)])

	func in_solid(f: Fighter) -> int:
		if m.court.things.held(f):
			return -1
		var ask := PhysicsShapeQueryParameters3D.new()
		ask.collision_mask = VoxelPart.LAYER_WORLD
		for q: VoxelPart in f.parts:
			if not is_instance_valid(q) or q.severed or (f.state == "stand" and bool(q.def.get("leg", false))):
				continue
			ask.shape = Ice.box(q.half_ext)
			ask.transform = q.global_transform.orthonormalized()
			for h: Dictionary in b.get_world_3d().direct_space_state.intersect_shape(ask, 8):
				var i := b.shells.find(h.collider)
				if i >= 0:
					return i
		return -1

	func still_down() -> Array:
		return down.keys().filter(func(s: int) -> bool: return m.wizard(s).f.can_stand())


func test_bystanders_slide_and_never_jump() -> void:
	var n := _env("PLAYS", 5)
	var all := []
	var slow := []
	var bad := []
	var worst_in := 0.0
	var fast := 0.0
	var broken := 0
	var slabs := 0
	var slid := 0
	for seats: int in ([2, 4, 6] if OS.get_environment("SEATS") == "" else [_env("SEATS", 4)]):
		var rng := RandomNumberGenerator.new()
		rng.seed = 7100 + seats + 1000 * _env("SEED", 0)
		for i in n:
			var m := Ices.room(self, {"players": seats, "round_s": 1800.0, "final_test_at_s": 1799.0, "max_rounds": 1, "between_s": 30.0})
			for w: Wizard in m.court.wizards:
				w.f.untouchable = false
			await Kit.steps(self, 40)
			var b := Ices.of(m)
			var th: Variant = m.court.things
			for s in seats:
				for turn in 20:
					var at := Ice.dir(TAU * rng.randf()) * rng.randf_range(1.0, 4.6)
					if Ices.open(m, at.length(), atan2(at.x, at.z)) and m.court.wizards.all(func(w: Wizard) -> bool: return w.slot >= s or (w.f.torso.global_position - b.position - at).slide(Vector3.UP).length() > 0.7):
						m.wizard(s).f.teleport(b.position + at, true)
						break
				m.cams[s].yaw = TAU * rng.randf()
				if rng.randf() < 0.5:
					m.inputs[s].move_axis = Vector2.UP.rotated(TAU * rng.randf()) * rng.randf_range(0.3, 1.0)
			await Kit.steps(self, 3)
			var w_ := Watch.new()
			w_.m = m
			w_.b = b
			# (Every third: the bell rings in the middle of it. Every other: somebody is blown over by something else meanwhile.)
			var bell := rng.randf_range(0.5, 5.5) if i % 3 == 2 else INF
			var gust := rng.randf_range(0.6, 5.0) if i % 2 == 1 else INF
			Ices.off(b, Ice.dir(TAU * rng.randf()))
			while th.age_of(b) < 9.5 or not w_.still_down().is_empty():
				await Kit.steps(self, 1)
				w_.step()
				var age: float = th.age_of(b)
				if age >= bell:
					bell = INF
					m.court.rules.time_up()
				if age >= gust and m.phase == "fight":
					gust = INF
					var v := Ice.dir(TAU * rng.randf()) * 5.0 + Vector3.UP * 2.0
					var who := m.wizard(rng.randi() % seats).f
					if not th.held(who):
						Knockback._throw(m.court.knock, who, v, {"P": 0.0, "dv": 5.4, "tier": Knockback.DOWN, "dir": v.normalized(), "at": who.torso.global_position,
							"blast": false, "tk": false, "school": "air", "thrower": -1})
				if w_.clock > 20.0:
					bad.append([seats, i, "still down: %s" % [w_.still_down()]])
					break
			fast = maxf(fast, w_.fastest)
			worst_in = maxf(worst_in, w_.longest_in)
			slid += th.log_.filter(func(e: Dictionary) -> bool: return e.what == "in_ice").size()
			slabs += b.slabs.size()
			broken += range(b.slabs.size()).filter(func(k: int) -> bool: return b.broken(k)).size()
			for f: Array in w_.falls:
				all.append(f[1])
				if float(f[1]) > LIMIT_S:
					slow.append([seats, i] + f)
			for j: Array in w_.jumps:
				bad.append([seats, i, "jump"] + j)
			for j: Array in w_.stays:
				bad.append([seats, i, "stays in it"] + j)
			for w: Wizard in m.court.wizards:
				if Many._whole(w.f) != "":
					bad.append([seats, i, w.slot, Many._whole(w.f)])
			if not Look.let_through(m).is_empty() or not b._under.is_empty():
				bad.append([seats, i, "it still lets through %s, %d on their way" % [Look.let_through(m), b._under.size()]])
			await Kit.close(self, m)
	all.sort()
	print("   %d falls: median %.2f s, the longest %s; longest in it %.2f s; fastest %.1f m/s; %d slid out; %d of %d slabs went to pieces" % [all.size(), all[all.size() / 2], all.slice(-5), worst_in, fast, slid, broken, slabs])
	t.check(slow.is_empty(), "whatever felled him, he is up inside the limit: %s" % [slow])
	t.check(bad.is_empty(), "%d: nobody jumps, stays in it, is hurt or passes through it afterwards: %s" % [bad.size(), bad.slice(0, 8)])
	t.check(broken <= slabs * 0.25, "most slabs stand: %d of %d went to pieces" % [broken, slabs])


## What is left is ordinary ice: who walks at a piece of it, as long as he likes, is never moved by it and never gets into it.
func test_its_ruin_stops_who_walks_against_it() -> void:
	var bad := []
	var walks := 0
	for seats: int in [2, 4]:
		var m := Ices.room(self, {"players": seats, "round_s": 1800.0, "final_test_at_s": 1799.0})
		for w: Wizard in m.court.wizards:
			w.f.untouchable = false
		var b := Ices.of(m)
		var th: Variant = m.court.things
		Ices.clear_of(m, [], 5.2)
		Ices.off(b, Vector3.BACK)
		while th.age_of(b) < b.play_s() + 0.5:
			await Kit.steps(self, 1)
		t.check(Look.let_through(m).is_empty(), "%d seats: solid to everybody" % seats)
		var goals := range(1, b.shells.size()).filter(func(k: int) -> bool: return b.shells[k].standing())
		for g in range(0, goals.size(), seats):
			th.log_.clear()
			var w_ := Watch.new()
			w_.m = m
			w_.b = b
			var from := {}
			for s in seats:
				if g + s >= goals.size():
					continue
				var to: Vector3 = b.shells[goals[g + s]].global_position * Vector3(1, 0, 1)
				for k in 16:
					var at := to + Ice.dir(TAU * (k + s * 0.3) / 16.0) * (1.25 + 0.2 * (k / 8))
					m.wizard(s).f.teleport(at, true)
					await Kit.steps(self, 1)
					if b._caught(m.wizard(s).f, 1.0) < 0:
						break
				from[s] = to
				walks += 1
			await Kit.steps(self, 4)
			for tick in 300:
				for s: int in from:
					var d: Vector3 = (from[s] as Vector3) - m.wizard(s).f.torso.global_position
					m.cams[s].yaw = atan2(d.x, d.z)
					m.inputs[s].move_axis = Vector2(0, 1)
				await Kit.steps(self, 1)
				w_.step()
			for s: int in from:
				m.inputs[s].move_axis = Vector2.ZERO
			for j: Array in w_.jumps + w_.stays:
				bad.append([seats, goals.slice(g, g + seats)] + j)
			if th.log_.any(func(e: Dictionary) -> bool: return e.what == "in_ice"):
				bad.append([seats, goals.slice(g, g + seats), "it moved somebody"])
		await Kit.close(self, m)
	t.check(walks > 25 and bad.is_empty(), "%d walks: %s" % [walks, bad.slice(0, 6)])


## From every seat's own eye and camera at least half of everybody else is seen past it (the clear ice counted as a wall), and it
## still stands among them.
func test_it_hides_nobody_at_the_start() -> void:
	for seats in range(2, 9):
		var m := Ices.room(self, {"players": seats})
		var b := Ices.of(m)
		await Kit.steps(self, 30)
		Look.mark(b)
		await Kit.steps(self, 2)
		var rows := Look.views(m)
		print("   %d seats: it stands %.2f m off the middle; of who is seen least, %.2f" % [seats, b.position.length(), Look.least(rows)])
		t.check(Look.least(rows) >= 0.5, "%d seats: hidden %s" % [seats, rows.filter(func(r: Array) -> bool: return minf(r[2], r[3]) < 0.5)])
		await Kit.close(self, m)


## The water over who stands on a rising slab is spread: never more than one part of one man in a step (a whole man took 8 to 25 ms),
## and all of him is wet in the end.
func test_the_water_runs_over_them_bit_by_bit() -> void:
	var m := Ices.room(self, {"players": 4})
	var b := Ices.of(m)
	await Kit.steps(self, 30)
	Ices.clear_of(m, [], 5.2)
	Ices.off(b, Vector3.BACK)
	await Ices.until(self, m, b.num("rear_s") - 0.1)
	for s in 4:
		var q: Dictionary = b.slabs[s * 2]
		m.wizard(s).f.untouchable = false
		m.wizard(s).f.teleport(b.global_transform * ((q.at as Transform3D) * Vector3(float(q.wide) * 0.5, 0, 0)), true)
	var most := 0
	var left := 0
	var seen := 0
	while th_age(m, b) < 5.0:
		await Kit.steps(self, 1)
		seen = maxi(seen, b._drip.size())
		most = maxi(most, left - b._drip.size())
		left = b._drip.size()
	t.check(seen > 20 and most == 1, "%d to soak, %d at most in a step" % [seen, most])
	t.check(b._drip.is_empty(), "all of it done")
	# (What the search for the way out costs, from the worst places of the ruin. Said, not judged: the machine is shared.)
	while b.state == Things.ACTIVE:
		await Kit.steps(self, 1)
	var took := []
	for i in 30:
		var f := m.wizard(i % 4).f
		f.teleport(b.position + Ice.dir(TAU * i / 30.0) * (0.1 + 0.11 * i), true)
		await Kit.steps(self, 1)
		if i % 2 == 0:
			f.fall(1.0, true)
		var t0 := Time.get_ticks_usec()
		b._way_clear(f, Vector3.ZERO, b._near(f, 1.0e6, false, 4.6), 1.0e6, [])
		took.append((Time.get_ticks_usec() - t0) / 1000.0)
	took.sort()
	print("   the way out is found in %.2f ms (median), %.2f at most" % [took[15], took[-1]])
	await Kit.close(self, m)


func th_age(m: DuelMatch, b: Ice) -> float:
	return m.court.things.age_of(b)
