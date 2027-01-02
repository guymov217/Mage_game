extends "res://tests/party_furniture_kit.gd"
## WHO CRASHES THROUGH A THING IS HURT WHERE HE HIT IT (CrashWounds). The throws are the game's own: a Telekinesis Bolt, an
## aim packet in the grip, the flight. Nothing in a throw test sets a contact, a speed or a wound.
const Crash := preload("res://scripts/spells/crash_wounds.gd")
const PartySmash := preload("res://scripts/duel/party_smash.gd")

var _seen := []        # [part, the spot on it (its own frame)]: every real contact with something solid but the floor
var _who: Fighter = null


func _watch() -> void:
	if not is_instance_valid(_who):
		return
	for body: VoxelPart in _who.parts:
		if not is_instance_valid(body) or not body.is_inside_tree():
			continue
		var state := PhysicsServer3D.body_get_direct_state(body.get_rid())
		for i in state.get_contact_count():
			var other := state.get_contact_collider_object(i) as CollisionObject3D
			if is_instance_valid(other) and other.collision_layer & (VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE):
				var host := body.host_part(state.get_contact_local_shape(i))
				_seen.append([String(host.part_name), host.global_transform.affine_inverse() * state.get_contact_local_position(i)])


static func _voxels(f: Fighter) -> int:
	var n := 0
	for p: VoxelPart in f.parts:
		n += 0 if p.severed or p.missing else p.alive_count
	return n


static func _torn(f: Fighter) -> int:
	var n := 0
	for c: ClothSurface in ClothLayer.surfaces_of(f):
		for i in c.n:
			n += int(c.px[i * 4] & ClothSurface.GONE)
	return n


## A real throw at the wall of the court (x = 10), watched.
func _at_wall(m: DuelMatch) -> void:
	var f := m.wizard(1).f
	f.teleport(Vector3(8.1, 0, -4.8))
	await Kit.steps(self, 32)
	var at := f.torso.global_position
	SpellPhysics.bolt({"school": "telekinesis", "caster": m.wizard(0).f, "from": at + Vector3.LEFT * 1.6, "to": at, "size": 2, "charge": 2.5, "J": 110.4, "speed": 18.0, "cast": 820001})
	for i in 60:
		await Kit.steps(self, 1)
		if not m.court.knock.grips.is_empty():
			break
	t.check(not m.court.knock.grips.is_empty(), "gripped")
	await Kit.steps(self, 8)
	var client := Commands.new()
	client.aim(PI / 2.0, 0.1)
	Commands.new().apply(m, client.sample(m.round_i), 0)
	for i in 200:
		await Kit.steps(self, 1)
		if m.court.knock.hits.any(func(h): return h.get("slam", false)):
			break
	await Kit.steps(self, 60)


func test_each_wound_is_where_he_really_met_it() -> void:
	for what: String in ["party_tea", "party_study", "wall"]:
		var m := await _room()
		var f := m.wizard(1).f
		_seen.clear()
		_who = f
		get_tree().physics_frame.connect(_watch)
		if what == "wall":
			await _at_wall(m)
		else:
			await _throw(m, _find(m, what), Vector3(5.5, 0, Z if what == "party_tea" else -Z), PI / 2.0)
		get_tree().physics_frame.disconnect(_watch)
		var knock: Knockback = m.court.knock
		t.check(knock.crash.log.size() > 0, what + ": he is hurt")
		t.check(knock.crash.log.any(func(w): return w.kind == ("stone" if what == "wall" else "wood")), "by what the thing is made of")
		var took := 0
		for w: Dictionary in knock.crash.log:
			var part: VoxelPart = f.by_name[w.part]
			var near := INF
			for s: Array in _seen:
				if s[0] == w.part:
					near = minf(near, (s[1] as Vector3).distance_to(w.on))
			t.check(near < 0.002, "%s: %s has a contact of its own right there (%.3f m)" % [what, w.part, near])
			t.check(int(w.severed) == 0 and not part.severed, "nothing comes off")
			took += int(w.took)
		t.check(took > 10 and took < 800, "%s: voxels go: %d" % [what, took])
		t.check(f.alive, "and it does not kill a healthy man")
		print("   ", what, " ", knock.crash.log.map(func(w): return [w.kind, w.part, snappedf(w.speed, 0.01), snappedf(w.J, 0.1), w.took, w.opened]))
		await Kit.close(self, m)


## One spot of a fresh man, one speed, one matter, through the wound's own door.
func _one(kind: String, speed: float, part := "torso") -> Dictionary:
	var m := await _room()
	var f := m.wizard(1).f
	var p: VoxelPart = f.by_name[part]
	var log_: Array = m.court.knock.crash.log
	var before := _voxels(f)
	var hp := p.hp
	var fl := {"budget": 60.0}
	var t0 := Time.get_ticks_usec()
	m.court.knock.crash._wound(f, p, {"speed": speed, "kind": kind, "thing": 1, "at": Vector3(0.0, p.half_ext.y * 0.2, -p.half_ext.z), "n": Vector3.BACK}, fl)
	var us := Time.get_ticks_usec() - t0
	var out: Dictionary = log_.back().duplicate()
	out.lost = before - _voxels(f)
	out.hp = hp - p.hp
	out.spent = fl.spent
	t.eq(out.severed, 0, "never off")
	var m_ops: Dictionary = m.court.cloth.op_us.duplicate()
	await Kit.close(self, m)
	print("   ", kind, " ", speed, " ", part, " J ", snappedf(out.J, 0.1), " hp ", snappedf(out.hp, 0.1), " voxels ", out.lost, " cloth ", out.opened, " in ", snappedf(us / 1000.0, 0.1), " ms, cloth ", m_ops)
	return out


func test_faster_is_worse_and_stone_is_worse_than_wood_than_glass() -> void:
	var last := {"J": -1.0, "lost": -1, "opened": -1}
	for speed: float in [1.8, 3.0, 4.5, 6.5]:
		var w := await _one("wood", speed)
		t.check(w.J >= last.J and w.lost >= last.lost and w.opened >= last.opened, "more at %.1f m/s" % speed)
		if speed < 2.0:
			t.check(w.lost == 0 and w.hp == 0.0 and w.opened > 0, "slow: only the robe tears")
		else:
			t.check(w.lost > last.lost and w.J > last.J, "and really more")
		last = w
	var glass := await _one("glass", 5.0)
	var wood := await _one("wood", 5.0)
	var stone := await _one("stone", 5.0)
	t.check(glass.lost > 0 and glass.lost < wood.lost and wood.lost < stone.lost, "voxels: glass %d < wood %d < stone %d" % [glass.lost, wood.lost, stone.lost])
	t.check(glass.hp < wood.hp and wood.hp < stone.hp, "hit points: glass %.1f < wood %.1f < stone %.1f" % [glass.hp, wood.hp, stone.hp])
	for matter: String in Breakable.KINDS:
		t.check((Tuning.value("knockback.crash").of as Dictionary).has(matter), "every matter of the maps has its answer: " + matter)


func test_no_part_comes_off_however_often_he_is_thrown() -> void:
	var m := await _room()
	var f := m.wizard(1).f
	for nm: String in f.by_name:
		var p: VoxelPart = f.by_name[nm]
		for i in 6:
			if f.alive and not p.severed and not p.missing:
				m.court.knock.crash._wound(f, p, {"speed": 9.0, "kind": "metal", "thing": 1, "at": Vector3(0, 0, p.half_ext.z), "n": Vector3.FORWARD}, {"budget": 60.0})
	t.eq(f.parts.filter(func(p): return is_instance_valid(p) and p.severed).size(), 0, "all of him is still on him")
	await Kit.close(self, m)


func test_throws_alone_never_leave_him_unable_to_stand() -> void:
	var m := await _room()
	var f := m.wizard(1).f
	for i in 12:
		for nm: String in ["shinL", "shinR", "thighL", "thighR"]:
			var p: VoxelPart = f.by_name[nm]
			m.court.knock.crash._wound(f, p, {"speed": 9.0, "kind": "metal", "thing": 1, "at": Vector3(0, 0, p.half_ext.z), "n": Vector3.FORWARD}, {"budget": 60.0})
	print("   legs after twelve crashes ", snappedf(f.leg_func("L"), 0.01), " ", snappedf(f.leg_func("R"), 0.01))
	t.check(f.leg_func("L") < 0.9, "they are hurt")
	t.check(f.can_stand(), "and they still carry him")
	await Kit.close(self, m)


## The deepest crash wound square on his spine leaves him his legs: thrown into a thing he always gets up again.
func test_no_crash_cuts_his_cord() -> void:
	var m := await _room()
	var f := m.wizard(1).f
	for up: float in [-0.12, 0.0, 0.12]:
		for way: float in [1.0, -1.0]:
			m.court.knock.crash._wound(f, f.torso, {"speed": 10.0, "kind": "metal", "thing": 0, "at": Vector3(0, up, -0.1 * way), "n": Vector3(0, 0, way)}, {"budget": 200.0, "smash": {}})
	var cord := 0
	for i in f.torso.alive.size():
		cord += int(not f.torso.alive[i] and f.torso.organ[i] == Anatomy.SPINE)
	print("   ", cord, " voxels of the cord gone, legs by the cord ", snappedf(f.cord_legs, 0.01))
	t.check(cord > 0 and f.cord_legs == 1.0 and f.cord_arms == 1.0, "deep in his back and belly, and he has his legs")
	await Kit.close(self, m)


## A broken pelvis halves what his legs carry: with it broken a throw takes nothing more from them, and with bad legs no throw breaks it.
func test_a_broken_pelvis_counts() -> void:
	var m := await _room()
	var f := m.wizard(1).f
	var knock: Knockback = m.court.knock
	var legs := func() -> void:
		for i in 12:
			for nm: String in ["shinL", "shinR", "thighL", "thighR"]:
				var p: VoxelPart = f.by_name[nm]
				knock.crash._wound(f, p, {"speed": 10.0, "kind": "metal", "thing": 1, "at": Vector3(0, 0, p.half_ext.z), "n": Vector3.FORWARD}, {"budget": 200.0, "smash": {}})
	var kept := PartySmash.mark(f)
	f.pelvis_f = 0.5
	PartySmash.spare(f, kept)
	t.eq(f.pelvis_f, 0.5, "on sound legs it breaks")
	legs.call()
	print("   legs with a broken pelvis ", snappedf(f.leg_func("L"), 0.01), " ", snappedf(f.leg_func("R"), 0.01))
	t.check(f.can_stand(), "and they carry him after twelve more crashes")
	f.pelvis_f = 1.0
	legs.call()
	kept = PartySmash.mark(f)
	f.pelvis_f = 0.5
	PartySmash.spare(f, kept)
	print("   bad legs ", snappedf(f.leg_func("L"), 0.01), " ", snappedf(f.leg_func("R"), 0.01), " pelvis ", f.pelvis_f)
	t.check(f.pelvis_f == 1.0 and f.can_stand(), "on bad ones it holds, and he stands")
	await Kit.close(self, m)


static func _cord_gone(f: Fighter) -> int:
	var n := 0
	for i in f.torso.alive.size():
		n += int(not f.torso.alive[i] and f.torso.organ[i] == Anatomy.SPINE)
	return n


## Thrown again and again: on a back that earlier throws have hollowed the floor reaches his spine. He keeps his legs, at the next
## nick there too. A blow that is no throw's still takes them.
func test_the_floor_after_many_throws_leaves_him_his_legs() -> void:
	var m := await _room()
	var f := m.wizard(1).f
	var knock: Knockback = m.court.knock
	knock.crash._wound(f, f.torso, {"speed": 10.0, "kind": "metal", "thing": 0, "at": Vector3(0, 0.0, 0.1), "n": Vector3(0, 0, -1.0)}, {"budget": 200.0, "smash": {}})
	var before := _cord_gone(f)
	var hp := Vector2(f.torso.hp, f.head.hp)
	knock.flights[f.get_instance_id()] = {"f": f, "smash": {}}   # (an aimed throw's: every other landing is as it was)
	for i in 12:
		var back := f.torso.global_basis.z * (1.0 if i % 2 == 0 else -1.0)
		PartySmash.new_toll(f)   # (each a throw of its own, with its own bill)
		knock._land(f, 9.0, (back + f.torso.global_basis.y * (0.2 * (i % 5) - 0.4)) * 9.0)
		f.torso.hp = hp.x
		f.head.hp = hp.y
		if _cord_gone(f) >= before + 8:
			break
	knock.flights.erase(f.get_instance_id())
	var after := _cord_gone(f)
	f._read_cord()
	print("   voxels of the cord gone: ", before, " by the crashes, ", after, " after the floor; legs by the cord ", f.cord_legs, " alive ", f.alive, " stands ", f.can_stand())
	t.check(after > before, "the floor reached it")
	t.check(f.alive and f.cord_legs == 1.0 and f.cord_arms == 1.0 and f.can_stand(), "and he has his legs, at the next wound there as well")
	var left := []
	for i in f.torso.alive.size():
		if f.torso.alive[i] and f.torso.organ[i] == Anatomy.SPINE:
			left.append(i)
	f.torso.remove_voxels(left)
	t.check(f.cord_legs == 0.0, "what no throw did cuts it as ever")
	await Kit.close(self, m)


func test_the_crash_and_the_floor_are_one_bill() -> void:
	var m := await _room()
	var row := await _throw(m, _find(m, "party_tea"), Vector3(5.5, 0, Z), PI / 2.0)
	var knock: Knockback = m.court.knock
	var spent := 0.0
	var met := {}
	for w: Dictionary in knock.crash.log:
		spent += w.J
		t.check(not met.has(w.part) or w.speed > met[w.part], "a second wound only for a harder blow: " + w.part)
		met[w.part] = w.speed
	var land := 0.0
	for h: Dictionary in knock.hits:
		if not h.has("prop") and not h.has("slam") and not h.has("part"):   # (Knockback._land)
			land += h.J * (1.0 + Knockback.HEAD_SHARE)
	var full := Crash.full_bill(row.flight_hits[0].speed)
	var cfg: Dictionary = Tuning.value("knockback.crash")
	t.check(spent > 0.0 and spent <= full * cfg.crash_share * 1.2, "the crash keeps to its share: %.1f of %.1f" % [spent, full])
	t.check(spent + land <= full * 1.3, "crash %.1f and floor %.1f are about one landing, %.1f" % [spent, land, full])
	t.check(land == 0.0 or land < Social.landing_blow(3.0) * (1.0 + Knockback.HEAD_SHARE), "the floor takes less after it")
	# The same thing twice in one flight, and a thing that is soft, cost nothing more.
	var f := m.wizard(1).f
	var fl := {}
	var tea := _find(m, "party_study")
	knock.crash.crash(f, fl, tea, tea.global_position + Vector3.UP * 0.5, 6.0)
	fl.erase("crash")
	knock.crash.crash(f, fl, tea, tea.global_position + Vector3.UP * 0.5, 6.0)
	t.check(not fl.has("crash"), "one thing, one crash a flight")
	t.check(is_equal_approx(Crash.floor_share({}), 1.0), "and who met nothing pays the floor in full")
	await Kit.close(self, m)


func test_a_mere_touch_costs_nothing() -> void:
	var m := await _room()
	var f := m.wizard(1).f
	var tea := _find(m, "party_tea")
	f.teleport(tea.global_position + Vector3(-0.85, 0, 0))
	await Kit.steps(self, 30)
	var before := _voxels(f)
	var hp := f.total_hp()
	m.court.knock._note(f, {"dv": 1.0, "v": Vector3.RIGHT, "tier": 3}, true)   # (followed as a thrown man is)
	for i in 90:
		for p: VoxelPart in f.parts:
			p.linear_velocity = Vector3(1.1, p.linear_velocity.y, 0)
		await Kit.steps(self, 1)
	t.eq(_voxels(f), before, "no voxel")
	t.check(is_equal_approx(f.total_hp(), hp), "no hit point")
	t.eq(m.court.knock.crash.log, [], "no wound")
	t.check(not tea.broken, "and the table stands")
	await Kit.close(self, m)


func test_ranked_stays_as_it_was() -> void:
	var m := Kit.start(self, {"mode": "net", "ranked": true, "dedicated": true, "probe": true})
	t.check(not Crash.live(), "off in ranked until its balance is decided")
	await Kit.close(self, m)
	m = await _room()
	t.check(Crash.live(), "on in a social room")
	await Kit.close(self, m)


func test_a_guest_sees_the_same_body_and_the_same_torn_robe() -> void:
	var m := await _room()
	var wire := World.new()
	wire.bind(m, true)
	var f := m.wizard(1).f
	var cues := []
	var pull := func() -> void:
		for a: Array in wire.drain():
			if a[0] == "crash":
				cues.append(a)
	get_tree().physics_frame.connect(pull)
	await _throw(m, _find(m, "party_study"), Vector3(5.5, 0, -Z), PI / 2.0)
	get_tree().physics_frame.disconnect(pull)
	var log_: Array = m.court.knock.crash.log
	t.check(log_.size() > 0, "hurt")
	t.eq(cues.map(func(a): return a[2]), log_.map(func(w): return f.parts.find(f.by_name[w.part])), "one cue a wound, in order, each on its part")
	t.check(cues.all(func(a): return a[1] == 1), "and all of the man who was thrown")
	var torn := _torn(f)
	var holes := _holes(m)
	t.check(torn > 0 and not holes.is_empty(), "his robe is torn")
	var dead := {}
	for i in f.parts.size():
		dead[i] = Array(f.parts[i].dead_voxels())
	var pose := Pose.new()
	var frames := []
	for i in 12:
		frames.append(bytes_to_var(var_to_bytes(pose.capture(m, 1))))
		await Kit.steps(self, 4)
	await Kit.close(self, m)
	m = Kit.start(self, {"mode": "net", "party": true, "replica": true, "local_slot": 1})
	var view := Pose.new()
	view.freeze(m, 1)
	wire = World.new()
	wire.bind(m, false)
	var g := m.wizard(1).f
	var good: Array = bytes_to_var(var_to_bytes(cues[0]))
	for k: Array in [[1, 9], [2, -1], [2, 900], [2, 1.0], [3, Vector3(3, 0, 0)], [4, Vector3.ZERO], [5, "cheese"], [6, NAN], [7, 21.0]]:
		var bad := good.duplicate()
		bad[k[0]] = k[1]
		t.check(not wire.apply([bad]), "a broken cue is refused: %s" % [k])
	t.eq(_torn(g), 0, "and tears nothing")
	for a: Array in cues:
		t.check(wire.apply([bytes_to_var(var_to_bytes(a))]), "the guest takes the cue")
	for fr in frames:
		view.apply(m, fr)
		await Kit.steps(self, 1)
	for i in g.parts.size():
		t.eq(Array(g.parts[i].dead_voxels()), dead[i], "the same holes in " + String(g.parts[i].part_name))
	t.eq(_holes(m), holes, "the same tears in the same cloth")
	print("   cells of cloth gone, host ", torn, ", guest ", _torn(g))
	t.check(absi(_torn(g) - torn) <= torn / 10, "and his robe is as torn there as here: host %d, guest %d" % [torn, _torn(g)])
	t.eq(m.court.knock.crash.log, [], "and it worked none of them out itself")
	await Kit.close(self, m)


## The tears a crash made in the robes of this court: [part, where, how wide].
static func _holes(m: DuelMatch) -> Array:
	return m.court.cloth.ops.filter(func(o): return o.op == "hole" and o.w == 1 and o.has("crash")).map(func(o): return [o.s, o.c, o.r])


func test_a_thrown_creature_is_hurt_too() -> void:
	var d := CreatureDirector.open(self, CreatureDirector.index_of("alchemy_toad"), true)
	d.yard.caster.frame_clock = true
	d.caster.show_placeholder = false
	var a: Creature = d.active.front()
	a.stagger = 600.0
	await Kit.steps(self, 30)
	var knock := Knockback.current
	t.check(knock != null, "a court with knockback")
	var wall := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = BoxShape3D.new()
	(cs.shape as BoxShape3D).size = Vector3(4, 4, 0.4)
	wall.add_child(cs)
	d.add_child(wall)
	var away := (a.pos() - d.player()).slide(Vector3.UP).normalized()
	wall.global_position = a.pos() + away * (a.extent.z * 0.5 + 0.9)
	wall.look_at(wall.global_position + away)
	wall.collision_layer = VoxelPart.LAYER_WORLD
	var cells: int = a.visual.cell_count()
	CreatureKnock.receive(knock, null, a, a.torso, a.react_mass() * 14.0, away, a.pos(), false, a.pos())
	var tier := int(a.last_knock.tier)
	await Kit.steps(self, 120)
	print("   toad tier ", tier, " dv ", a.last_knock.dv, " wounds ", knock.crash.log.map(func(w): return [w.part, snappedf(w.speed, 0.01), snappedf(w.J, 0.1), w.took]), " cells ", cells, " -> ", a.visual.cell_count())
	t.check(tier >= Knockback.DOWN, "thrown")
	t.check(knock.crash.log.any(func(w): return w.f == a), "it is hurt where it met the wall")
	t.check(a.visual.cell_count() < cells, "and voxels go")
	d.yard.queue_free()
	await Kit.steps(self, 3)


## The search by blocks finds the very cells the plain one does (every cell against every voxel), for wounds of every size and place.
func test_the_ring_round_a_wound_is_the_one_it_was() -> void:
	var m := await _room()
	var f := m.wizard(1).f
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var n := 0
	var bad := 0
	var cells := 0
	for surf: ClothSurface in ClothLayer.surfaces_of(f):
		var p := surf.p
		var L := surf.lay
		var lps := p.local_positions()
		var r := L.fsz * Tuning.f("cloth.wound_frame_cells") + p.vf * p.part_scale * 0.5
		for k in 12:
			var c := lps[rng.randi() % lps.size()]
			var wide := rng.randf_range(0.01, 0.1)
			var v := PackedInt32Array()
			for i in lps.size():
				if lps[i].distance_to(c) < wide and rng.randf() < 0.8:
					v.append(i)
			var near := {}
			var seen := {}
			for i in v:
				var key := Vector3i(p.fx[i] / 2, p.fy[i] / 2, p.fz[i] / 2)
				if not seen.has(key):
					seen[key] = true
					for s in L.near(p.local_of(i), r + p.vf * p.part_scale):
						near[s] = true
				for s in L.cells_over(i):
					near[s] = true
			var old := PackedInt32Array()
			var arr := PackedInt32Array(near.keys())
			arr.sort()
			for s in arr:
				if L.par[s] >= 0 and v.has(L.par[s]):
					old.append(s)
					continue
				for i in v:
					if L.pos[s].distance_squared_to(lps[i]) <= r * r:
						old.append(s)
						break
			n += 1
			cells += old.size()
			bad += int(ClothLayer.ring_cells(surf, v) != old)
	print("   ", n, " wounds, ", cells, " cells, ", bad, " differ")
	t.check(n > 50 and cells > 1000 and bad == 0, "the same cells: %d of %d differ" % [bad, n])
	await Kit.close(self, m)
