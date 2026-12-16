extends Node
## Turned to stone (Stone, VoxelPart.stone, Fighter.petrified): a limb of stone is grey and no use, bleeds nothing and takes no wound but
## chips (a heavy blunt blow snaps it off, bloodless); a man whose trunk goes is a statue, held still and out of the bout; what turned
## him lets go of him when it dies; the physician (or the Elixir) wakes a limb left stone; a guest follows the host's "stone" message.

var t

func _match(extra := {}):
	await get_tree().physics_frame
	await get_tree().physics_frame
	var m := Match.new()
	add_child(m)
	var opts := {"mode": "training", "training": {"enemy": "none"}, "headless": true, "seed": 5, "loadout": {"main": "gladius", "off": ""}}
	opts.merge(extra, true)
	if extra.get("mode") == "campaign":
		opts.erase("training")
	m.setup(opts)
	m.me.f.teleport(Vector3(0, 0, 0))
	return m

func _foe(m, at := Vector3(0, 0.1, 3.0)):
	return m.spawn_fighter({"kind": "bot", "name": "Foe", "loadout": {"main": "gladius", "off": ""}, "team": Match.ENEMY_TEAM, "pos": at, "yaw": PI, "diff": 0.8})

func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _grey(p: VoxelPart, i: int) -> bool:
	var c: Color = p.colors[i]
	return absf(c.r - c.g) < 0.1 and absf(c.g - c.b) < 0.12

# ---------- A limb of stone ----------

func test_a_limb_turns_to_stone_goes_grey_and_is_no_use_and_goes_back() -> void:
	var m = await _match()
	var f: Fighter = m.me.f
	var arm: VoxelPart = f.by_name.upperArmL
	var fore: VoxelPart = f.by_name.forearmL
	var before_fn := f.arm_func("L")
	var live := -1
	for i in fore.fx.size():
		if fore.alive[i] == 1:
			live = i
			break
	var orig: Color = fore.colors[live]
	t.check(before_fn > 0.8, "a whole arm works (%.2f)" % before_fn)
	t.check(Stone.petrify(f, "armL", 77, f.head.global_position), "the arm turns")
	t.eq(f.stone_n, 2, "both its parts are stone (the upper arm and the forearm)")
	t.check(arm.stone and fore.stone and arm.stone_src == 77, "and know what turned them")
	t.check(f.arm_func("L") < 0.1, "it is no use at once (%.2f)" % f.arm_func("L"))
	t.check(f.arm_func("R") > 0.8, "the other arm still is")
	await _steps(40)   # (the stone spreads a few thousand voxels a step)
	t.check(_grey(fore, live), "and it has gone grey: %s" % str(fore.colors[live]))
	t.check(fore.stone_k >= Stone.SHELLS, "the stone has reached the last of it")
	t.eq(Stone.state_of(f), {"armL": 77}, "the man says which of him is stone, and what turned it")
	t.check(Stone.release_all(f), "it lets go")
	t.eq(f.stone_n, 0, "none of him is stone")
	t.check(not arm.stone and not fore.stone, "the parts are flesh again")
	t.check(fore.colors[live].is_equal_approx(orig), "the colour is the one it had: %s" % str(fore.colors[live]))
	t.check(f.arm_func("L") > 0.8, "and the arm works again (%.2f)" % f.arm_func("L"))
	m.queue_free()

func test_a_leg_of_stone_leaves_him_on_one_leg_two_leave_him_down() -> void:
	var m = await _match()
	var f: Fighter = m.me.f
	await _steps(120)
	t.check(f.can_stand(), "he stands")
	Stone.petrify(f, "legL", -1, null, true)
	t.check(f.leg_func("L") < 0.1 and f.leg_func("R") > 0.8, "one leg is stone: it carries nothing, the other is whole")
	t.check(f.can_stand(), "he can still stand on the one (as a man on one good leg does)")
	Stone.petrify(f, "legR", -1, null, true)
	t.check(not f.can_stand(), "with both legs stone he cannot")
	Stone.release_all(f, true)
	t.check(f.can_stand(), "and can again when they are flesh")
	m.queue_free()

func test_stone_bleeds_nothing_burns_nothing_and_a_prosthetic_is_not_flesh() -> void:
	var m = await _match()
	var f: Fighter = m.me.f
	var fore: VoxelPart = f.by_name.forearmR
	fore.bleed = 3.0
	fore.artery = 2.0
	Fire.add_spot(fore, "fire", 5.0, fore.global_position)
	t.check(not fore.spots.is_empty(), "the arm is alight")
	Stone.petrify(f, "armR", -1, null, true)
	t.check(fore.spots.is_empty() and fore.bleed == 0.0 and fore.artery == 0.0, "turned, nothing burns on it and it bleeds no more")
	t.check(Fire.add_spot(fore, "fire", 5.0, fore.global_position).is_empty() and Fire.add_spot(fore, "acid", 5.0, fore.global_position).is_empty(), "and neither fire nor acid takes hold of it")
	Stone.release_all(f, true)
	var peg: VoxelPart = f.by_name.shinL
	peg.prosthetic = "peg"
	t.check(not Stone.petrify(f, "legL", -1, null, true) or not peg.stone, "a peg is wood, and is not turned")
	m.queue_free()

func test_a_blow_on_stone_chips_it_and_a_heavy_blunt_one_snaps_a_limb_off_bloodless() -> void:
	var m = await _match()
	var f: Fighter = m.me.f
	var fore: VoxelPart = f.by_name.forearmL
	Stone.petrify(f, "armL", -1, null, true)
	var n0 := fore.alive_count
	var at: Vector3 = fore.global_position
	var res: Dictionary = f.apply_hit(fore, {"impulse": 40.0, "type": "edge", "hardness": 0.9, "sharpness": 0.9, "point": at, "dir": Vector3.DOWN, "axis": Vector3.RIGHT, "edge": Vector3.RIGHT, "heavy": 0.5})
	t.check(res.get("blocked", false) and res.get("stone", false), "a blade rings off it: %s" % str(res.keys()))
	t.check(not fore.severed and (res.severed as Array).is_empty(), "and does not cut it")
	t.check(fore.alive_count < n0 and fore.alive_count > n0 - 60, "it only chips a few voxels (%d gone)" % (n0 - fore.alive_count))
	t.check(fore.bleed == 0.0 and f.blood > 99.0, "and nothing bleeds")
	var arm: VoxelPart = f.by_name.upperArmL
	var res2: Dictionary = f.apply_hit(arm, {"impulse": 90.0, "type": "blunt", "hardness": 0.9, "sharpness": 0.0, "point": arm.global_position, "dir": Vector3.DOWN, "axis": Vector3.DOWN, "edge": Vector3.DOWN, "heavy": 0.9})
	t.check(arm.severed and fore.severed, "a hammer snaps the whole limb off at the shoulder")
	t.check(not f.torso.stump, "with no stump to bleed from")
	t.check(f.blood > 99.0 and f.alive, "and he is whole in his blood")
	m.queue_free()

# ---------- A statue ----------

func test_a_statue_is_held_still_out_of_the_bout_and_comes_to_himself() -> void:
	var m = await _match()
	var f: Fighter = m.me.f
	await _steps(60)
	var at: Vector3 = f.torso.global_position
	Stone.petrify(f, "torso", -1, null, true)
	t.check(f.petrified, "the stone in his heart turns all of him")
	t.eq(f.stone_n, f.parts.size(), "every part of him")
	t.check(f.is_beaten() and f.alive, "he is out of the bout, and alive")
	t.check(f.torso.freeze and f.head.freeze, "held still")
	await _steps(60)
	t.check(f.torso.global_position.distance_to(at) < 0.01, "and stays where he stood (%.3f)" % f.torso.global_position.distance_to(at))
	var res: Dictionary = f.apply_hit(f.torso, {"impulse": 14.0, "type": "edge", "hardness": 0.9, "sharpness": 0.9, "point": at, "dir": Vector3.DOWN, "axis": Vector3.RIGHT, "edge": Vector3.RIGHT, "heavy": 0.3})
	t.check(res.get("blocked", false) and res.get("stone", false) and not f.torso.severed and f.alive, "a light blow only rings on him and chips him")
	var chipped := f.torso.fx.size() - f.torso.alive_count
	t.check(chipped > 0, "(%d voxels of grit)" % chipped)
	t.check(Stone.release_all(f), "it lets go")
	t.eq(f.torso.alive_count, f.torso.fx.size(), "and the grit is flesh again: he is whole")
	t.check(not f.petrified and not f.torso.freeze and f.stone_n == 0, "he is a man again, free of it")
	t.check(not f.is_beaten(), "and in the bout")
	t.eq(f.state, "down", "on his knees first")
	var up := 0
	while f.state != "stand" and up < 900:
		await get_tree().physics_frame
		up += 1
	t.check(f.state == "stand" and f.alive, "then on his feet (%s after %d steps)" % [f.state, up])
	m.queue_free()

func test_when_every_man_is_stone_the_party_falls() -> void:
	var m = await _match({"mode": "campaign", "stage": 5})
	await _steps(5)
	var me = m.me
	var foe = _foe(m)
	Stone.petrify(me.f, "torso", foe.id, null, true)
	await _steps(120)
	t.check(m.over, "the only man of the party is stone: the bout is lost")
	m.queue_free()

# ---------- What turned him dies ----------

func test_those_it_turned_are_let_go_when_it_dies_and_only_those() -> void:
	var m = await _match()
	var foe = _foe(m)
	var other = _foe(m, Vector3(2, 0.1, 3))
	var me = m.me
	var f: Fighter = me.f
	Stone.petrify(f, "armL", foe.id, null, true)
	Stone.petrify(f, "legR", other.id, null, true)
	Stone.petrify(f, "armR", -1, null, true)
	t.eq(f.stone_n, 6, "three limbs of stone")
	foe.f.die("test")
	await _steps(4)
	t.check(not Stone.has(f, "armL"), "the one it turned is flesh")
	t.check(Stone.has(f, "legR") and Stone.has(f, "armR"), "the others it did not turn are still stone")
	other.f.die("test")
	await _steps(4)
	t.check(not Stone.has(f, "legR") and Stone.has(f, "armR"), "the second's goes with it; one that nothing turned (the Basilisk's) stays")
	m.queue_free()

func test_a_statue_is_freed_when_its_maker_dies_and_fights_on() -> void:
	var m = await _match()
	var foe = _foe(m)
	var f: Fighter = m.me.f
	await _steps(60)
	Stone.petrify(f, "torso", foe.id, null, true)
	t.check(f.petrified, "a statue")
	foe.f.die("test")
	await _steps(4)
	t.check(not f.petrified and f.stone_n == 0 and not f.is_beaten(), "freed with her death")
	m.queue_free()

# ---------- The campaign's body: the physician ----------

func test_a_limb_left_stone_is_carried_to_the_next_bout_and_the_physician_wakes_it() -> void:
	var m = await _match()
	var f: Fighter = m.me.f
	Stone.petrify(f, "armL", -1, null, true)
	var snap := Body.snapshot(f)
	t.eq(snap.stone, ["armL"], "the fight leaves the arm in the snapshot")
	var r := Body.merge(Body.empty(), snap)
	t.eq(r.body.stone, {"armL": 1}, "and in the body")
	t.check(r.doctor, "he is sent to the physician")
	t.check(r.news.any(func(s): return String(s).contains("stone")), "told so: %s" % str(r.news))
	t.check(Body.summary(r.body).contains("stone"), "and the summary says it: %s" % Body.summary(r.body))
	var offers := Body.offers(r.body, 9)
	var ids: Array = offers.map(func(o): return o.id)
	t.check(ids.has("unstone:armL"), "the physician offers to wake it: %s" % str(ids))
	t.check(ids.has("elixir:all"), "and the Elixir is on offer for it")
	var price := Body.price_of("unstone:armL", r.body, 9)
	t.check(price >= Body.STONE_MIN, "for a price (%d)" % price)
	var woke := Body.apply(r.body, "unstone:armL")
	t.eq(woke.stone, {}, "paid, the arm is flesh")
	t.eq(Body.apply(r.body, "elixir:all").stone, {}, "the Elixir wakes it too")
	t.eq(Body.apply(r.body, "heal:all").stone, {}, "so does Treat everything")
	t.check(Body.treat_all_count(r.body) == 1 and Body.treat_all_price(r.body, 9) > 0, "which counts it, and prices it")
	# Built into the next bout, he comes with his arm stone; woken, without.
	var g = await _match({"mode": "campaign", "stage": 5, "body": r.body})
	var man: Fighter = g.me.f
	t.check(Stone.has(man, "armL") and man.arm_func("L") < 0.1, "the next bout he is built with the arm stone")
	g.queue_free()
	var h = await _match({"mode": "campaign", "stage": 5, "body": woke})
	t.check(not Stone.has(h.me.f, "armL") and h.me.f.arm_func("L") > 0.8, "woken, he comes with a whole arm")
	h.queue_free()
	m.queue_free()

func test_a_body_from_a_save_or_the_wire_keeps_only_real_stone() -> void:
	var junk := {"stone": {"armL": 1, "torso": 1, "head": 1, "wing": 1, "legR": "x", 7: 1}}
	t.eq(Body.sanitize(junk).stone, {"armL": 1, "legR": 1}, "only limbs, by their names, and never the trunk or the head")
	t.eq(Body.sanitize({"stone": 5}).stone, {}, "a stone that is not a table is none")
	t.eq(Body.sanitize({"stone": {"armL": 1}, "missing": ["upperArmL", "forearmL"]}).stone, {}, "an arm that is gone is no arm of stone")
	t.eq(Body.sanitize({"stone": {"legL": 1}, "prosthetics": {"shinL": "peg"}, "missing": ["thighL"]}).stone.size(), 0, "nor one a thigh gone and a peg fitted")
	t.eq(Body.sanitize({}).stone, {}, "an old save has none")
	t.eq(Body.empty().stone, {}, "a new body none")

# ---------- A guest's copy ----------

func test_a_guest_follows_the_hosts_message_and_ignores_what_is_not_one() -> void:
	var m = await _match()
	m.role = "guest"
	var e = m.me
	var f: Fighter = e.f
	f.stone_freeze = false
	m.guest_message("stone", {"id": e.id, "g": {"armR": 5, "legL": -1}, "p": [0.0, 1.0, 0.0]})
	await _steps(30)
	t.check(Stone.has(f, "armR") and Stone.has(f, "legL") and not Stone.has(f, "armL"), "the groups he is told of are stone on his copy")
	t.eq(Stone.state_of(f), {"armR": 5, "legL": -1}, "with what turned them")
	m.guest_message("stone", {"id": e.id, "g": {"armR": 5}})
	t.check(Stone.has(f, "armR") and not Stone.has(f, "legL"), "told again, the one that is not named is flesh")
	m.guest_message("stone", {"id": e.id, "g": {"bogus": 1, "wing": 2}})
	t.check(f.stone_n == 0, "told of groups that are none, none stays stone")
	m.guest_message("stone", {"id": e.id, "g": {"armL": "x"}})
	t.check(Stone.state_of(f) == {"armL": -1}, "a source that is no number is none: %s" % str(Stone.state_of(f)))
	m.guest_message("stone", {"id": e.id, "g": {}})
	m.guest_message("stone", {"id": e.id, "g": {"armL": 99999999999}})
	t.check(Stone.state_of(f) == {"armL": 100000}, "and one too big is held to the most: %s" % str(Stone.state_of(f)))
	m.guest_message("stone", {"id": e.id, "g": {}})
	t.check(f.stone_n == 0, "told of none, he is flesh")
	for junk in ["x", 5, null, [], {"id": e.id}, {"id": e.id, "g": 5}, {"id": 99999, "g": {"armL": 1}}, {"id": "q", "g": {}}]:
		m.guest_message("stone", junk)
	t.check(f.stone_n >= 0 and f.alive, "and messages that are no use do no harm")
	m.guest_message("stone", {"id": e.id, "g": {"torso": 3}})
	t.check(f.petrified and not f.torso.freeze, "a statue told of is stone, and not held on a guest's copy (the host's snapshots hold him)")
	m.queue_free()

# ---------- It breaks ----------

func _hit(f: Fighter, part: VoxelPart, J: float, type := "blunt") -> Dictionary:
	return f.apply_hit(part, {"impulse": J, "type": type, "hardness": 0.9, "sharpness": 0.9 if type != "blunt" else 0.0, "point": part.global_position, "dir": Vector3.DOWN, "axis": Vector3.RIGHT, "edge": Vector3.RIGHT, "heavy": 0.5})

func test_a_limb_of_stone_snaps_off_at_one_heavy_blow_and_crumbles_to_nothing_on_the_sand() -> void:
	var m = await _match()
	var f: Fighter = m.me.f
	Stone.petrify(f, "armL", -1, null, true)
	var fore: VoxelPart = f.by_name.forearmL
	var arm: VoxelPart = f.by_name.upperArmL
	var broke := []
	f.stone_broke.connect(func(_f, idx, _at, _dir): broke.append(idx))
	var res := _hit(f, arm, 90.0)
	t.check(res.get("stone_broke", false) and arm.severed and fore.severed, "one blow of a hammer breaks the whole arm off")
	t.check(arm.alive_count == 0 and fore.alive_count == 0, "and it is gone: nothing of it left to pick up (%d, %d voxels)" % [arm.alive_count, fore.alive_count])
	t.eq(broke.size(), 1, "told once (for the guests)")
	t.check((broke[0] as Array).size() == 2, "of both its parts: %s" % str(broke))
	t.check(f.blood > 99.0 and not f.torso.stump, "no blood")
	t.check(f.alive and not f.petrified, "and he is alive, an arm short")
	var snap := Body.snapshot(f)
	t.check(snap.lost.has("upperArmL"), "the fight takes the arm from him for good: %s" % str(snap.lost))
	m.queue_free()

func test_edges_wear_stone_down_and_break_it_in_the_end() -> void:
	var m = await _match()
	var f: Fighter = m.me.f
	Stone.petrify(f, "legR", -1, null, true)
	var shin: VoxelPart = f.by_name.shinR
	var hits := 0
	while not shin.severed and hits < 60:
		_hit(f, shin, 30.0, "edge")
		hits += 1
	t.check(shin.severed, "a sword breaks it in the end (%d blows)" % hits)
	t.check(hits >= 4 and hits <= 25, "not at the first, not never (%d)" % hits)
	m.queue_free()

func test_a_statue_breaks_to_pieces_and_the_man_in_it_is_dead() -> void:
	var m = await _match()
	var f: Fighter = m.me.f
	await _steps(30)
	var cause := []
	f.died.connect(func(_f, c): cause.append(c))
	Stone.petrify(f, "torso", -1, null, true)
	t.check(f.petrified, "a statue")
	var hits := 0
	while f.alive and hits < 80:
		_hit(f, f.torso, 28.0, "edge")
		hits += 1
	t.check(not f.alive and f.state == "dead", "struck again and again he breaks, and he is dead (%d blows)" % hits)
	t.eq(cause, ["shattered"], "of being shattered")
	t.check(f.parts.all(func(p): return p.alive_count == 0), "nothing whole is left of him: %s" % str(f.parts.map(func(p): return p.alive_count)))
	t.check(not f.petrified, "and he is no statue")
	m.queue_free()

func test_a_heavy_blow_breaks_a_statues_trunk_at_once() -> void:
	var m = await _match()
	var f: Fighter = m.me.f
	Stone.petrify(f, "torso", -1, null, true)
	var res := _hit(f, f.torso, 110.0)
	t.check(res.get("stone_broke", false) and not f.alive, "a giant's blow breaks him to pieces")
	m.queue_free()

func test_a_statues_limb_breaks_off_alone_and_he_comes_back_a_limb_short() -> void:
	var m = await _match()
	var foe = _foe(m)
	var f: Fighter = m.me.f
	await _steps(30)
	Stone.petrify(f, "torso", foe.id, null, true)
	var fore: VoxelPart = f.by_name.forearmR
	_hit(f, f.by_name.upperArmR, 70.0)
	t.check(f.by_name.upperArmR.severed and fore.severed and f.alive and f.petrified, "the arm breaks off the statue; the statue stands, and he lives")
	foe.f.die("test")
	await _steps(6)
	t.check(not f.petrified and f.alive and f.stone_n == 0, "the stone lets go of him")
	t.check(f.by_name.upperArmR.severed and f.arm_func("R") == 0.0, "but his arm is gone, as it broke (%.2f)" % f.arm_func("R"))
	t.check(f.torso.alive_count == f.torso.fx.size() and f.head.alive_count == f.head.fx.size(), "the rest of him whole")
	m.queue_free()

func test_chips_of_stone_are_not_wounds_they_come_back_with_the_flesh() -> void:
	var m = await _match({"mode": "campaign", "stage": 5})
	var f: Fighter = m.me.f
	Stone.petrify(f, "armL", -1, null, true)
	var fore: VoxelPart = f.by_name.forearmL
	var n0 := fore.alive_count
	for i in 4:
		_hit(f, fore, 9.0, "edge")
	t.check(fore.alive_count < n0 and not fore.severed, "some grit is off the arm (%d voxels)" % (n0 - fore.alive_count))
	var snap := Body.snapshot(f)
	t.check(not snap.holes.has("forearmL"), "and the fight does not count it as a wound of his")
	Stone.release_all(f, true)
	t.eq(fore.alive_count, n0, "woken, the arm is whole")
	m.queue_free()

func test_a_guest_crumbles_what_the_host_says_broke() -> void:
	var m = await _match()
	m.role = "guest"
	var e = m.me
	var f: Fighter = e.f
	f.stone_freeze = false
	Stone.petrify(f, "armL", -1, null, true)
	var ia := f.parts.find(f.by_name.upperArmL)
	var ib := f.parts.find(f.by_name.forearmL)
	m.guest_message("shatter", {"id": e.id, "parts": [ia, ib], "p": [0.0, 1.0, 0.0], "d": [0.0, -1.0, 0.0]})
	t.check(f.by_name.upperArmL.alive_count == 0 and f.by_name.forearmL.alive_count == 0, "the arm crumbles on his screen")
	for junk in ["x", 5, null, [], {"id": e.id}, {"id": e.id, "parts": "x", "p": [0, 0, 0]}, {"id": e.id, "parts": [1e9, -5, "x", null], "p": [0, 0, 0], "d": [0, 0, 0]}, {"id": 9999, "parts": [1], "p": [0, 0, 0]}, {"id": e.id, "parts": [1], "p": [1e9, 0, 0]}, {"id": e.id, "parts": range(100), "p": [0, 0, 0]}]:
		m.guest_message("shatter", junk)
	t.check(f.alive, "and what is no word of it does no harm")
	m.queue_free()

func test_foes_look_to_the_living_before_the_stone_and_smash_it_when_there_is_nothing_else() -> void:
	var m = await _match()
	var foe = _foe(m)
	var friend = m.spawn_fighter({"kind": "npc", "name": "Friend", "loadout": {"main": "gladius", "off": ""}, "team": 0, "pos": Vector3(1.5, 0.1, 0.5), "yaw": 0.0})
	friend.drive = func(_e): return {}
	Stone.petrify(m.me.f, "torso", -1, null, true)
	t.check(m.nearest_enemy(foe) == friend, "a foe goes for the living one, though the statue is nearer")
	Stone.petrify(friend.f, "torso", -1, null, true)
	t.check(m.nearest_enemy(foe) != null, "and with none left he goes for the statues")
	m.queue_free()
