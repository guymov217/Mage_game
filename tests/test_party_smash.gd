extends "res://tests/party_furniture_kit.gd"
## An aimed throw of the social rooms SMASHES (party.smash, PartySmash; Guy, 31 Dec). Every throw here is a real solid Bolt, an
## ordinary aim packet in the grip and the game's own flight; nothing sets a speed, a contact or a break.
const Smash := preload("res://scripts/duel/party_smash.gd")
const NEVER_S := 3.4   # from the grip to standing


## The engine's complaints of a body that is no more.
class Gone extends Logger:
	var n := 0
	func _log_error(_function: String, _file: String, _line: int, code: String, rationale: String, _notify: bool, _type: int, _traces: Array[ScriptBacktrace]) -> void:
		if (code + rationale).contains("\"body\" is null"):
			n += 1


## A throw from `stand` along `yaw` with a Bolt of `J`. What came of it.
func _fly(m: DuelMatch, stand: Vector3, yaw: float, J := 110.4, ticks := 700) -> Dictionary:
	var knock: Knockback = m.court.knock
	var f := m.wizard(1).f
	f.teleport(stand)
	await Kit.steps(self, 32)
	var axis := Vector3(sin(yaw), 0, cos(yaw))
	var at := f.torso.global_position
	SpellPhysics.bolt({"school": "telekinesis", "caster": m.wizard(0).f, "from": at - axis * 1.5, "to": at, "size": 2, "charge": 2.5, "J": J, "speed": 18.0, "cast": 860000 + knock.record.size()})
	var out := {"gripped": false, "mps": 0.0, "seen": [], "s": 0.0, "through": 0}
	for i in 60:
		await Kit.steps(self, 1)
		if not knock.grips.is_empty():
			break
	if knock.grips.is_empty() or not knock.grips[0].has("thrower"):
		return out
	out.gripped = true
	var see := func(what: String, p: Vector3, d: Vector3, v: float) -> void: out.seen.append([what, p, d, v])
	knock.smashed.connect(see)
	await Kit.steps(self, 8)
	var client := Commands.new()
	client.aim(yaw, 0.05)
	Commands.new().apply(m, client.sample(m.round_i), 0)
	var last := Knockback.com(f)
	for i in ticks:
		await Kit.steps(self, 1)
		out.mps = maxf(out.mps, Knockback.com_velocity(f).length() if knock.grips.is_empty() else 0.0)
		var c := Knockback.com(f)
		var ray := f.torso.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(last, c, VoxelPart.LAYER_WORLD)) if c.distance_to(last) > 0.001 else {}
		out.through += int(not ray.is_empty())
		last = c
		if knock.grips.is_empty() and i > 100 and f.state == "stand":
			out.s = (i + 9) / 120.0
			break
	knock.smashed.disconnect(see)
	out.hits = knock.hits.filter(func(h): return h.get("f") == f)
	out.alive = f.alive
	return out


func test_a_strong_throw_is_a_smash_and_a_light_toss_stays_one() -> void:
	t.check(Smash.speed(0.42) <= 5.5, "a small slow Bolt tosses: %.2f" % Smash.speed(0.42))
	t.check(Smash.speed(1.2) >= 7.2 and Smash.speed(1.2) <= 9.0, "a drawn one of middle size throws: %.2f" % Smash.speed(1.2))
	t.check(Smash.speed(2.4) >= 10.0 and Smash.speed(7.0) <= 11.01, "a large one hurls, and no harder than the most: %.2f, %.2f" % [Smash.speed(2.4), Smash.speed(7.0)])
	var m := await _room({"arena": "courtyard"})
	m.court.get_node("PartyRules").set_physics_process(false)
	var strong := await _fly(m, Vector3(-3.0, 0, -4.7), PI / 2.0)
	print("   strong ", strong.mps, " s ", strong.s, " seen ", strong.seen.map(func(e): return [e[0], snappedf(e[3], 0.1)]))
	t.check(strong.gripped and strong.mps > 9.0, "away at %.2f m/s" % strong.mps)
	t.check(strong.alive and strong.s > 0.0 and strong.s <= NEVER_S, "on his feet %.2f s after the grip" % strong.s)
	t.check(strong.seen.any(func(e): return e[0] == "snap") and strong.seen.any(func(e): return e[0] in ["wood", "stone", "floor"]), "the snap and what stopped him are shown")
	await Kit.close(self, m)


func test_a_push_that_is_no_aimed_throw_keeps_its_old_cap() -> void:
	var m := await _room({"arena": "courtyard"})
	var f := m.wizard(1).f
	var most := float(Tuning.arr("knockback.dv_soft")[2])
	var v := Knockback._cap(f, Vector3.RIGHT * 20.0)
	t.check(v.length() <= most + 0.01, "no push past %.1f: %.2f" % [most, v.length()])
	await Kit.close(self, m)
	m = Kit.start(self, {"mode": "net", "ranked": true})
	await Kit.fight(self, m)
	await Kit.steps(self, 40)
	f = m.wizard(1).f
	var at := f.torso.global_position
	SpellPhysics.bolt({"school": "telekinesis", "caster": m.wizard(0).f, "from": at + Vector3.LEFT * 1.5, "to": at, "size": 2, "charge": 2.5, "J": 110.4, "speed": 18.0, "cast": 861000})
	var fast := 0.0
	for i in 240:
		await Kit.steps(self, 1)
		fast = maxf(fast, Vector2(Knockback.com_velocity(f).x, Knockback.com_velocity(f).z).length())
	t.check(not m.court.knock.flights.values().any(func(fl): return fl.has("smash")), "no smash in a ranked duel")
	t.check(fast <= most + 0.6, "nor its speed: %.2f" % fast)
	await Kit.close(self, m)


func test_the_wall_answers_and_holds() -> void:
	var m := await _room({"arena": "courtyard"})
	m.court.get_node("PartyRules").set_physics_process(false)
	var walls := Breakable.all.filter(func(b): return m.court.is_ancestor_of(b) and b.masonry and not b.broken)
	var whole := {}
	for b: Breakable in walls:
		whole[b] = b.hp
	var r := await _fly(m, Vector3(7.6, 0, -4.8), PI / 2.0)
	var cracked := walls.filter(func(b): return is_instance_valid(b) and not b.broken and b.hp < whole[b])
	var gone := walls.filter(func(b): return (not is_instance_valid(b) or b.broken))
	print("   wall ", r.mps, " cracked ", cracked.size(), " gone ", gone.size(), " s ", r.s, " seen ", r.seen.map(func(e): return [e[0], snappedf(e[3], 0.1)]))
	t.check(r.seen.any(func(e): return e[0] == "stone" and e[3] > 6.0), "a crash on stone")
	t.check(cracked.size() >= 2, "the struck stone and its neighbours are marked: %d" % cracked.size())
	t.check(m.wizard(1).f.torso.global_position.x < 10.1 and r.through == 0, "he is on this side of it")
	t.check(r.alive and r.s <= NEVER_S, "alive, up after %.2f s" % r.s)
	await Kit.close(self, m)


func test_the_guest_draws_the_same_and_refuses_nonsense() -> void:
	var wire := World.new()
	var m := Kit.start(self, {"mode": "net", "party": true})
	wire.bind(m, true)
	m.court.knock.smashed.emit("stone", Vector3(1, 1, 1), Vector3.RIGHT * 3.0, 9.0)
	var cue := wire.drain()
	if cue.is_empty():
		cue = wire.drain()
	t.eq(cue, [["smash", 0, "stone", Vector3(1, 1, 1), Vector3.RIGHT, 9.0]], "one cue for the guests")
	await Kit.close(self, m)
	m = Kit.start(self, {"mode": "net", "party": true, "replica": true, "local_slot": 1})
	Pose.new().freeze(m, 1)
	wire.bind(m, false)
	t.check(wire.apply(cue), "a guest takes it")
	for bad: Array in [["smash", 0, "kiss", Vector3.ONE, Vector3.RIGHT, 9.0], ["smash", 0, "wood", Vector3.ONE, Vector3.RIGHT * 2.0, 9.0],
			["smash", 0, "wood", Vector3.INF, Vector3.RIGHT, 9.0], ["smash", 0, "wood", Vector3.ONE, Vector3.RIGHT, 41.0], ["smash", 1, "wood", Vector3.ONE, Vector3.RIGHT, 9.0]]:
		t.check(not wire.apply([bad]), "refused: %s" % [bad])
	await Kit.close(self, m)


## What he brings down comes down on him: sixteen blocks of the wall fall on his legs and his back as he lies there, and he has both legs
## to stand on and gets up; the same stone is whole for one who was not thrown.
func test_the_stone_that_falls_on_him_leaves_him_his_legs() -> void:
	var m := await _room({"arena": "courtyard"})
	m.court.get_node("PartyRules").set_physics_process(false)
	var f := m.wizard(1).f
	var r := await _fly(m, Vector3(7.6, 0, -4.8), PI / 2.0, 110.4, 150)
	var fl: Dictionary = m.court.knock.flights.get(f.get_instance_id(), {})
	t.check(r.gripped and fl.has("smash") and f.state != "stand", "he lies where the throw left him")
	var other := HitEvent.new()
	t.check(Smash.under(other, m.wizard(0).f, m.wizard(0).f.by_name.shinL, 50.0) == 50.0 and not other.has_meta("bone_safe"), "the thrower takes a falling stone whole")
	var blocks := Breakable.all.filter(func(b): return m.court.is_ancestor_of(b) and b.masonry and not b.broken and b.model != "" and b.litres_total > 15.0 and b.litres_total < 80.0)
	var struck := 0
	var limbs := ["thighL", "shinL", "thighR", "shinR", "torso", "thighL", "thighR", "shinL"]
	for i in mini(16, blocks.size()):
		var fb := FallingBlock.make(blocks[i], 0)
		fb.global_position = (f.by_name[limbs[i % 8]] as VoxelPart).global_position + Vector3.UP * 0.9
		fb.linear_velocity = Vector3.DOWN * 7.0
		for k in 14:
			await Kit.steps(self, 1)
			if is_instance_valid(fb) and not fb.crushed.is_empty():
				struck += 1
				break
		if is_instance_valid(fb):
			fb.queue_free()
	for i in 360:
		await Kit.steps(self, 1)
		if f.state == "stand":
			break
	print("   ", struck, " stones struck him, legs ", snappedf(f.leg_func("L"), 0.01), " ", snappedf(f.leg_func("R"), 0.01), " cord ", f.cord_legs, " hp ", snappedf(f.torso.hp + f.head.hp, 0.1), " ", f.state)
	t.check(struck >= 10, "they fell on him: %d" % struck)
	t.check(f.alive and f.can_stand() and f.cord_legs == 1.0, "alive, on two legs that carry him")
	t.check(f.parts.filter(func(p): return is_instance_valid(p) and p.severed).is_empty(), "all of him is still on him")
	t.eq(f.state, "stand", "and he stands")
	await Kit.close(self, m)


static func _excepted(f: Fighter) -> Array:
	var out := []
	for p: VoxelPart in f.parts:
		for o: Object in p.get_collision_exceptions():
			out.append("%s-%s" % [p.part_name, o.part_name if o is VoxelPart else (o.model if o is Breakable else o.get_class())])
	return out


## One man thrown four times in one room, whatever lies about him by then: he stands up in time each time, whole, on both legs, and the
## wreck he passed through on the way leaves nothing in his parts' lists. (His hit points and his blood are filled up in between: this is
## not about those.)
func test_thrown_again_and_again_he_stands_up_each_time() -> void:
	var m := await _room({"arena": "library"})
	m.court.get_node("PartyRules").set_physics_process(false)
	var f := m.wizard(1).f
	var knock: Knockback = m.court.knock
	var hp := Vector2(f.torso.hp, f.head.hp)
	var home := f.torso.global_position
	var gone := Gone.new()
	OS.add_logger(gone)
	var first := _excepted(f)
	var thrown := 0
	var late := []
	for i in 4:
		f.torso.hp = hp.x
		f.head.hp = hp.y
		f.blood = 100.0
		for p: VoxelPart in f.parts:
			p.bleed = 0.0
			p.artery = 0.0
		var r := await _fly(m, Vector3(6.3, 0, -2.0 + 0.5 * i), PI / 2.0 if i % 2 == 0 else -PI / 2.0)
		if not is_instance_valid(f) or not f.alive:
			t.check(false, "throw %d killed him" % i)
			break
		thrown += int(r.gripped)
		if r.gripped and (r.s <= 0.0 or r.s > NEVER_S):
			late.append([i, r.s])
		print("   throw ", i, " up after ", snappedf(r.s, 0.01), " legs ", snappedf(f.leg_func("L"), 0.01), " ", snappedf(f.leg_func("R"), 0.01), " pelvis ", f.pelvis_f, " blood ", roundi(f.blood))
		t.check(f.can_stand() and f.cord_legs == 1.0, "throw %d: on legs that carry him (cord %.1f)" % [i, f.cord_legs])
		for p: VoxelPart in f.parts:
			p.bleed = 0.0
			p.artery = 0.0
		for k in 900:   # (nobody is gripped again so soon)
			if i == 3 or float(knock.grip_guard.get(f.get_instance_id(), -1.0)) <= knock.clock and not Knockback.guarded(f):
				break
			await Kit.steps(self, 1)
	if is_instance_valid(f) and f.alive:
		for k in 240:   # (he is followed half a second more, then his arms meet his body again)
			await Kit.steps(self, 1)
			if not knock.flights.has(f.get_instance_id()):
				break
		f.teleport(Vector3(home.x, 0, home.z))
		await Kit.steps(self, 90)   # (and the wreck him, once he is away from it)
		print("   thrown ", thrown, " late ", late, " exceptions ", first.size(), " -> ", _excepted(f).size(), " complaints ", gone.n)
		t.eq(thrown, 4, "thrown four times")
		t.check(late.is_empty(), "up in time each time: %s" % [late])
		t.check(f.parts.filter(func(p): return is_instance_valid(p) and p.severed).is_empty(), "all of him is still on him")
		var more := _excepted(f)
		for x: String in first:
			more.erase(x)
		t.check(more.is_empty(), "nothing of the wreck is left in his lists, and his arms meet his body again: %s" % [more])
	OS.remove_logger(gone)
	t.eq(gone.n, 0, "and the engine has nothing to complain of")
	await Kit.close(self, m)


## The Bolt that grips him to throw him is part of the throw: on a back that earlier throws hollowed it reaches his spine, and he has his
## legs; nothing comes off him. A Bolt that does not grip for a throw is a blow like any other.
func test_the_bolt_that_grips_him_is_one_blow_with_the_throw() -> void:
	var m := await _room({"arena": "courtyard"})
	m.court.get_node("PartyRules").set_physics_process(false)
	var f := m.wizard(1).f
	var knock: Knockback = m.court.knock
	knock.crash._wound(f, f.torso, {"speed": 10.0, "kind": "metal", "thing": 0, "at": Vector3(0, 0.0, 0.1), "n": Vector3(0, 0, -1.0)}, {"budget": 200.0, "smash": {}})
	var torn := f.cord_torn.size()
	var at := f.torso.global_position
	var axis := f.torso.global_basis.z
	SpellPhysics.bolt({"school": "telekinesis", "caster": m.wizard(0).f, "from": at - axis * 1.5, "to": at, "size": 2, "charge": 2.5, "J": 110.4, "speed": 18.0, "cast": 862000})
	for i in 60:
		await Kit.steps(self, 1)
		if not knock.grips.is_empty():
			break
	t.check(not knock.grips.is_empty() and knock.grips[0].has("thrower"), "gripped")
	var ev := HitEvent.new()
	ev.school = "telekinesis"
	ev.caster_id = m.wizard(0).f.slot
	t.check(Smash.grips(ev, f), "his Bolt")
	ev.caster_id = f.slot
	t.check(not Smash.grips(ev, f), "nobody else's")
	ev.caster_id = m.wizard(0).f.slot
	ev.school = "earth"
	t.check(not Smash.grips(ev, f), "no other school's")
	ev = HitEvent.new()
	ev.school = "telekinesis"
	ev.kind = "blunt"
	ev.caster_id = m.wizard(0).f.slot
	ev.mass_kg = 6.13
	ev.velocity = axis * 18.0
	ev.point = f.torso.global_position
	for i in 6:   # (its later pieces, far more of them than there ever are)
		f.torso.hp = 100.0
		SpellHits.apply(ev, f, f.torso)
	print("   voxels of his spine torn: ", torn, " -> ", f.cord_torn.size(), ", legs by the cord ", f.cord_legs)
	t.check(f.cord_torn.size() > torn, "it reached his spine")
	t.check(f.cord_legs == 1.0 and f.can_stand(), "and he has his legs")
	await Kit.close(self, m)


## The pieces of a hall's blocks are read while the two still bow: no break in the fight waits for a file.
func test_the_halls_pieces_are_read_before_the_fight() -> void:
	var m := await _room({"arena": "library"})
	var not_read := {}
	for b: Breakable in Breakable.all:
		if b.masonry and m.court.is_ancestor_of(b) and b.model.contains(":") and not VoxelArt.has_read(b.model + "_chunks"):
			not_read[VoxelArt.path_of(b.model + "_chunks")] = true
	t.check(not_read.is_empty(), "every file is in: %s" % [not_read.keys()])
	t.check(m.court.get_node_or_null(^"PiecesReader") == null, "and the reader is gone")
	await Kit.close(self, m)


## Without a screen the engine's tables of meshes have no lock: a file with meshes in it is read here and now, never on a thread. And the
## sound's thread is waited for once a frame (docs/tech/engine_crash.md; tools/loop_threads.sh works both hard).
func test_what_killed_the_process_stays_mended() -> void:
	t.check(Sfx.settles and get_tree().process_frame.is_connected(Sfx.settle_mixer), "the mixer is waited for once a frame")
	if DisplayServer.get_name() != "headless":
		return
	var model := ""
	for f in DirAccess.get_files_at("res://art/voxel"):
		var nm := f.trim_suffix(".import")
		if nm.ends_with("_chunks.glb") and not VoxelArt.has_read(nm.trim_suffix(".glb")):
			model = nm.trim_suffix("_chunks.glb")
			break
	if t.check(model != "", "there is a file nobody has read yet"):
		t.check(Smash._read_in(model) and VoxelArt.has_read(model + "_chunks"), "%s is in at the first asking" % model)
		t.check(Smash._asked.is_empty(), "and no thread was asked for it: %s" % [Smash._asked.keys()])
