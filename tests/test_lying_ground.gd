extends Node
## A man on his feet gets over the men lying on the sand (the owner's video: the player did not get over what lay in his way and went over). A man down and alive, lying still, is ground to a foot as a dead
## one is (Fighter._is_dead_ground), and while he is near a man who walks, that man's thighs and shins pass through his parts (Match._pass_lying): a kick or a stamp meets him as ever. Measured in
## twenty walks at one or two men down: before, 8 got over, 11 stood against them and 2 went down; now 20 got over and none went down.

var t

func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

## A man walking straight at one or two men put down on the sand 2.4 m off, for `secs`: {over: he was a metre past them, down: not on his feet or his hips low for half a second, along, span}.
func _walk(sd: int, n: int, secs: float) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = 700 + sd
	seed(700 + sd)
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "training", "training": {"enemy": "none", "respawn": false}, "headless": true, "seed": 5, "decrees": [], "hazards": [], "loadout": {"main": "gladius", "off": ""}})
	var a = m.me
	var ang := rng.randf_range(-0.7, 0.7)
	a.f.teleport(Vector3(sin(ang) * -2.4, 0, cos(ang) * -2.4))
	a.f.yaw = ang
	var lying := []
	for i in n:
		var v = m.spawn_fighter({"kind": "bot", "name": "V%d" % i, "loadout": {}, "team": 1, "pos": Vector3(0.25 * i, 0.1 + 0.2 * i, 0.3 * i), "yaw": rng.randf_range(0.0, TAU)})
		v.erase("bot")
		v.drive = func(_e): return {}
		lying.append(v)
	var pace := rng.randf_range(0.5, 1.0)
	a.drive = func(_e): return {"main": {"x": 0.1, "y": 0.1}, "off": {"x": -0.35, "y": 0.1}, "look": {"yaw": ang, "pitch": 0.0}, "mz": pace}
	await _steps(60)
	for v in lying:
		v.f.fall(60.0, true)
	await _steps(120)
	var p0: Vector3 = a.f.torso.global_position
	var low_t := 0.0
	var down := false
	var along := -9.0
	for i in int(secs * 120.0):
		await get_tree().physics_frame
		a.f.stamina = 100.0
		for v in lying:
			v.f.down_timer = 60.0
			if v.f.state != "down" and v.f.state != "dead":
				v.f.fall(60.0, true)
		var p: Vector3 = a.f.torso.global_position
		along = maxf(along, (p - p0).dot(Vector3(sin(ang), 0, cos(ang))))
		low_t = low_t + 1.0 / 120.0 if p.y < 0.55 * p0.y else 0.0
		if low_t >= 0.5 or a.f.state != "stand":
			down = true
	var span := 2.4 + 0.3 * n
	m.queue_free()
	await _steps(4)
	return {"over": along > span + 1.0, "down": down, "along": along, "span": span}

func test_a_man_walking_on_gets_over_men_down_on_the_sand() -> void:
	var over := 0
	var down := 0
	for sd in 4:
		var r := await _walk(sd, 1 + sd % 2, 7.0)
		over += 1 if r.over else 0
		down += 1 if r.down else 0
	t.check(over == 4, "he is past them in all four walks (%d of 4)" % over)
	t.check(down == 0, "and never goes over on them (%d of 4 went down)" % down)

func test_without_the_rule_he_is_stopped_or_goes_down() -> void:
	Fighter.lying_ground_on = false
	var bad := 0
	for sd in 4:
		var r := await _walk(sd, 1 + sd % 2, 7.0)
		bad += 1 if (not r.over or r.down) else 0
	Fighter.lying_ground_on = true
	t.check(bad >= 1, "(the walks hold the rule to account: with it off, %d of 4 are stopped or go down)" % bad)

func test_the_legs_pass_through_a_man_down_while_he_is_near_and_meet_him_in_a_kick() -> void:
	seed(5)
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "training", "training": {"enemy": "none", "respawn": false}, "headless": true, "seed": 5, "decrees": [], "hazards": [], "loadout": {"main": "gladius", "off": ""}})
	var a = m.me
	a.f.teleport(Vector3(0, 0, -1.0))
	var v = m.spawn_fighter({"kind": "bot", "name": "V", "loadout": {}, "team": 1, "pos": Vector3(0, 0.1, 0), "yaw": PI})
	v.erase("bot")
	v.drive = func(_e): return {}
	await _steps(60)
	v.f.fall(60.0, true)
	await _steps(120)
	var leg: VoxelPart = a.f.by_name.thighR
	var shin: VoxelPart = a.f.by_name.shinL
	var vp: VoxelPart = v.f.torso
	t.check(String(v.f.state) == "down", "the man is down (%s)" % v.f.state)
	t.check(leg.get_collision_exceptions().has(vp) and shin.get_collision_exceptions().has(vp), "while he lies near, the walker's thigh and shin pass through him")
	a.f.kick_timer = 0.4
	await _steps(12)
	t.check(not leg.get_collision_exceptions().has(vp) and not shin.get_collision_exceptions().has(vp), "in a kick they meet him as they always did")
	a.f.kick_timer = 0.0
	await _steps(12)
	t.check(leg.get_collision_exceptions().has(vp), "and pass again once the kick is over")
	a.f.teleport(Vector3(0, 0, -5.0))
	await _steps(16)
	t.check(not leg.get_collision_exceptions().has(vp) and not m._passing.has(a.f), "away from him they meet him again, and nothing is kept of the pair")
	m.queue_free()
	await _steps(4)

func test_a_man_down_and_alive_is_ground_a_man_on_his_feet_or_a_beast_down_is_not() -> void:
	seed(6)
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "training", "training": {"enemy": "none", "respawn": false}, "headless": true, "seed": 5, "decrees": [], "hazards": [], "loadout": {"main": "gladius", "off": ""}})
	var v = m.spawn_fighter({"kind": "bot", "name": "V", "loadout": {}, "team": 1, "pos": Vector3(3, 0.1, 0), "yaw": 0.0})
	v.erase("bot")
	v.drive = func(_e): return {}
	var b = m.spawn_beast({"beast": "lion", "team": 1, "pos": Vector3(-3, 0.1, 0), "yaw": 0.0})
	b.f.state = "down"
	await _steps(90)
	var walker = m.me.f
	t.check(not walker._is_dead_ground(v.f.torso), "a man on his feet is no ground")
	v.f.fall(60.0, true)
	for k in 360:   # (held down while he settles on the sand: a man down who is let be gets up in a few seconds)
		await get_tree().physics_frame
		v.f.down_timer = 60.0
		if v.f.state != "down" and v.f.state != "dead":
			v.f.fall(60.0, true)
	t.check(String(v.f.state) == "down" and walker._is_dead_ground(v.f.torso), "a man down and alive, lying still, is (%s, rule %s, torso %.2f m/s, alive %s)" % [v.f.state, str(Fighter.lying_ground_on), v.f.torso.linear_velocity.length(), str(v.f.alive)])
	t.check(not walker._is_dead_ground(b.f.torso), "a beast down is not: it is up in a moment, and charging")
	m.queue_free()
	await _steps(4)

## The ground is a man's, over a man: a minotaur given the man down as ground was drawn down to the sand at three metres a second ("both soles in the air": his soles were over the man's body), and went in it
## to the knee (the giant legs' test, 351 samples of 2000 over 12 cm in a seed in three). The man down is no ground to a giant, whose legs pass through him as a man's do (walking on over a man down, a giant's
## soles were held up by his body, the trunk was drawn down, four walks in ten, as it has always been), and a giant down is no ground to a man.
func test_the_ground_is_a_mans_over_a_man_and_a_giants_legs_pass_through_him() -> void:
	seed(7)
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "training", "training": {"enemy": "foe:minotaur", "immortal": true, "respawn": false}, "headless": true, "seed": 5, "decrees": [], "hazards": [], "loadout": {"main": "gladius", "off": ""}})
	var g = m.enemies()[0]
	g.erase("bot")
	g.drive = func(_e): return {}
	g.f.teleport(Vector3(6, 0, 4))
	m.me.f.teleport(Vector3(-6, 0, -4))
	var v = m.spawn_fighter({"kind": "bot", "name": "V", "loadout": {}, "team": 1, "pos": Vector3(6, 0.1, 5.2), "yaw": 0.0})
	v.erase("bot")
	v.drive = func(_e): return {}
	await _steps(60)
	v.f.fall(60.0, true)
	for k in 240:
		await get_tree().physics_frame
		v.f.down_timer = 60.0
		if v.f.state != "down" and v.f.state != "dead":
			v.f.fall(60.0, true)
	var man = m.me.f
	t.check(String(v.f.state) == "down" and man._is_dead_ground(v.f.torso) and not g.f._is_dead_ground(v.f.torso), "the man down is ground to a man and none to the minotaur (down %s, to a man %s, to the giant %s)" % [v.f.state, str(man._is_dead_ground(v.f.torso)), str(g.f._is_dead_ground(v.f.torso))])
	var thigh: VoxelPart = g.f.by_name.thighL
	var shin: VoxelPart = g.f.by_name.shinR
	t.check(float(g.f.S) >= Fighter.LYING_GROUND_S and thigh.get_collision_exceptions().has(v.f.torso) and shin.get_collision_exceptions().has(v.f.torso), "but the giant's legs pass through him, standing by him as he is")
	m.me.f.teleport(Vector3(-6, 0, -4))
	g.f.fall(60.0, true)
	for k in 240:
		await get_tree().physics_frame
		g.f.down_timer = 60.0
		if g.f.state != "down" and g.f.state != "dead":
			g.f.fall(60.0, true)
	t.check(String(g.f.state) == "down" and not man._is_dead_ground(g.f.torso), "a giant down is none to a man (down %s)" % g.f.state)
	m.queue_free()
	await _steps(4)
