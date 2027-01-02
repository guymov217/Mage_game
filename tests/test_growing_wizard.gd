extends "res://tests/air_kit.gd"
## A living wizard truly made larger and smaller (scripts/ordan/growing_wizard.gd): all of him at any size from 0.9 to 2.9 m, on his feet,
## walking, drawing, thrown and lying; whole, on the floor, with his wounds; and as he was when it is over.
const Growing := preload("res://scripts/ordan/growing_wizard.gd")
const Pose := preload("res://scripts/duel/duel_pose.gd")
const HERE := Vector3(-2.0, 0, 3.2)
const OPEN_JOINT := 0.004        # no joint of his stands open more than this by his size (m, of his own)


func _open(o := {}) -> void:
	var opts := {"headless": true}
	opts.merge(o, true)
	await open(opts)
	await put(HERE, PI * 0.5)


func _shut() -> void:
	await Kit.close(self, m)


func sole() -> float:
	return minf((f.by_name.shinL as VoxelPart).low_y(), (f.by_name.shinR as VoxelPart).low_y())


func lowest() -> float:
	return f.parts.reduce(func(a: float, p: VoxelPart) -> float: return a if p.severed or p.missing else minf(a, p.low_y()), INF)


func crown() -> float:
	return (f.head.global_transform * Vector3(0, f.head.half_ext.y, 0)).y


## The widest any joint of his stands open (m, of his own size).
func gap() -> float:
	var most := 0.0
	for p: VoxelPart in f.parts:
		if not p.severed and not p.missing and p.parent_part != null:
			most = maxf(most, (p.global_transform * p.ca).distance_to(p.parent_part.global_transform * p.pa) / f.grown)
	return most


## Every part of him, his wand and what it is drawn with at one size: nothing floats, nothing is left behind.
func all_of(k: float) -> bool:
	var bodies: Array = f.parts.filter(func(p: VoxelPart) -> bool: return not p.severed and not p.missing)
	if is_instance_valid(who._wand):
		bodies.append(who._wand)
	return bodies.all(func(b: Node3D) -> bool: return absf(b.global_basis.x.length() - k) < 0.002 * k)


func record() -> Array:
	var out := [f.S, f.MS, f.torso_y, f.arm_reach, f.shoulder.duplicate(), f.hand_point, who._wand.mass, who._wand.inertia, who._wand.center_of_mass]
	for p: VoxelPart in f.parts:
		out.append([p.mass, p.nominal_mass, p.inertia, p.center_of_mass, p.alive_count, p.part_scale, p.half_ext, p.pa, p.ca])
	return out


## `n` steps, each looked at: {gap, low, high (his soles), least (any of him)}.
func watch(n: int, each := Callable()) -> Dictionary:
	var out := {"gap": 0.0, "low": INF, "high": -INF, "least": INF}
	for i in n:
		if each.is_valid():
			each.call(i)
		await get_tree().physics_frame
		out.gap = maxf(out.gap, gap())
		out.low = minf(out.low, sole())
		out.high = maxf(out.high, sole())
		out.least = minf(out.least, lowest())
	return out


func test_he_grows_and_shrinks_on_his_feet_and_is_as_he_was() -> void:
	await _open()
	var was := record()
	var kg := Knockback.body_mass(f)
	var idle := await watch(60)
	print("IDLE ", idle, " built ", Growing.built(f))
	t.check(absf(Growing.metres(f) - 1.8) < 0.05, "he is built about 1.8 m (%.2f)" % Growing.metres(f))
	for to: float in [0.9, 2.9, 1.3, 2.2]:
		t.check(Growing.grow(who, to, {"by": self}) != null, "to %.1f m: not refused (%s)" % [to, Growing.why])
		var got := await watch(80)
		var k := f.grown
		print("SIZE ", to, " ", got, " crown ", crown(), " kg ", Knockback.body_mass(f), " up ", (PD.quat_of(f.torso) * UP).y)
		t.check(absf(Growing.metres(f) - to) < 0.01, "he is %.2f m" % Growing.metres(f))
		t.check(absf(crown() - to) < 0.1 * to, "and his crown is there (%.2f)" % crown())
		t.check(all_of(k), "%.1f m: every part of him and his wand is of the one size" % to)
		t.check(got.gap < OPEN_JOINT, "%.1f m: no joint opens (%.4f m)" % [to, got.gap])
		t.check(got.low > -0.05 * maxf(1.0, k) and got.high < 0.05 * maxf(1.0, k), "%.1f m: his soles stay on the floor (%.3f to %.3f)" % [to, got.low, got.high])
		t.check(f.state == "stand" and (PD.quat_of(f.torso) * UP).y > 0.95, "%.1f m: on his feet" % to)
		t.check(absf(Knockback.body_mass(f) / kg - pow(k, 2.5)) < 0.01 * pow(k, 2.5), "%.1f m: his weight goes with it (%.1f kg)" % [to, Knockback.body_mass(f)])
	Growing.let_go(who, self)
	await watch(90)
	t.check(f.growing == null and f.grown == 1.0, "it is over")
	t.check(str(record()) == str(was), "all of him is what it was, to the last digit")
	t.check(all_of(1.0) and f.parts.all(func(p: VoxelPart) -> bool: return p.global_basis.is_conformal()), "and every body of his own size")
	await _shut()


func test_he_walks_and_draws_at_any_size() -> void:
	await _open()
	var went := {}
	for to: float in [0.9, 1.8, 2.9]:
		await put(HERE + Vector3(-1.2, 0, 1.0), PI * 0.5)
		if absf(to - 1.8) > 0.05:
			Growing.grow(who, to, {"by": self})
		await steps(80)
		var at := f.torso.global_position
		m.inputs[1].move_axis = Vector2(0, 1)
		# (He grows and shrinks a little as he goes, too.)
		var got := await watch(110, func(i: int) -> void:
			if i == 45 and to != 1.8:
				Growing.grow(who, to * (1.1 if to < 1.8 else 0.9), {"by": self}))
		m.inputs[1].move_axis = Vector2.ZERO
		went[to] = f.torso.global_position.x - at.x
		print("WALK ", to, " ", went[to], " ", got)
		t.check(f.state == "stand" and got.gap < 0.02, "%.1f m: he walks, whole (%.4f m)" % [to, got.gap])
		t.check(got.least > -0.13 * maxf(1.0, f.grown), "%.1f m: his feet do not sink (%.3f)" % [to, got.least])
		await steps(60)
		# The wand on a point, and its tip where his hand is.
		who.aim_point = f.torso.global_position + Vector3(6.0, 0.4, 0.5)
		await watch(200)
		var hand := f.hand_world(who.wand_side())
		var way := (who.tip() - hand).normalized()
		print("AIM ", to, " at ", hand - f.torso.global_position, " way ", way, " want ", who.aim_point - who.tip(), " yaw ", f.yaw, " ", f.state, " up ", (PD.quat_of(f.torso) * UP))
		t.check(way.angle_to((who.aim_point - who.tip()).normalized()) < 0.35, "%.1f m: his wand points where he aims (%.2f rad)" % [to, way.angle_to((who.aim_point - who.tip()).normalized())])
		t.check(absf(who.tip().distance_to(hand) / f.grown - 0.25) < 0.2 and hand.distance_to(f.torso.global_position) < 0.95 * f.grown, "%.1f m: the wand in his hand (%.2f m)" % [to, who.tip().distance_to(hand)])
		who.aim_point = null
		Growing.let_go(who, self)
		await steps(90)
	t.check(went[0.9] < went[1.8] and went[1.8] < went[2.9], "a dwarf's strides are short, a giant's long (%s)" % str(went))
	await _shut()


## A C and a bolt drawn with his own hand as a player draws it, and let fly: his line fits his arm whatever he is, and he grows while he draws.
func test_he_casts_at_any_size() -> void:
	await _open()
	var ci: CasterInput = m.inputs[1]
	var wide := {}
	for row: Array in [["himself", 1.8, 0], ["dwarf", 0.9, 0], ["giant", 2.9, 0], ["growing", 2.9, 12]]:
		await put(HERE, PI * 0.5)
		if row[1] != 1.8 and row[2] == 0:
			Growing.grow(who, row[1], {"by": self})
			await steps(90)
		ci.caster.pool.mana = ci.caster.pool.mana_max() if ci.caster.pool.has_method("mana_max") else 100.0
		var st := StrokeSynth.new(hash("Cbolt") & 0xffff).draw({"symbol": "C", "ending": "bolt", "noise": 0.3, "size": 0.42, "events": true, "hz": 120, "screen": get_viewport().get_visible_rect().size})
		var h := ci.wand_hand()
		var box := AABB()
		ci.press(h)
		var i := 1
		for k in range(1, 600):
			if k == row[2]:
				Growing.grow(who, row[1], {"by": self})
			while i < st.size() and st.times[i] <= k / 120.0:
				ci.look(st.points[i] - st.points[i - 1])
				i += 1
			await get_tree().physics_frame
			var at := who.tip() - f.torso.global_position
			box = AABB(at, Vector3.ZERO) if k == 1 else box.expand(at)
			if i >= st.size() and k / 120.0 >= maxf(st.released_at, st.times[st.size() - 1]):
				break
		ci.unpress(h)
		await steps(30)
		var got = ci.charged()
		wide[row[0]] = box.size.length()
		print("CAST ", row[0], " line ", box.size, " charged ", got, " state ", f.state, " ", Growing.metres(f))
		t.check(bool(got), "%s: what he drew is a spell in his wand" % row[0])
		var shots := [0]
		var note_ := func(_a = null, _b = null, _c = null) -> void: shots[0] += 1
		if ci.caster.has_signal("cast_fired"):
			ci.caster.connect("cast_fired", note_)
		ci.press(h)
		ci.unpress(h)
		await steps(60)
		t.check(not bool(ci.charged()), "%s: and it flies" % row[0])
		Growing.let_go(who, self)
		await steps(120)
	t.check(wide.dwarf < wide.himself * 0.75 and wide.giant > wide.himself * 1.25, "his line in the air is as large as he is (%s)" % str(wide))
	await _shut()


func test_he_grows_in_the_air_and_on_the_floor() -> void:
	await _open()
	for to: float in [0.9, 2.9]:
		Growing.let_go(who)
		await steps(60)
		await put(HERE, PI * 0.5)
		# Thrown, and it catches him in the air.
		var open_ := [0.0, INF]
		await throw("toss", Vector3(1.6, 5.4, 0), 260, func(i: int) -> void:
			if i == 45:
				Growing.grow(who, to, {"by": self})
			open_[0] = maxf(open_[0], gap())
			open_[1] = minf(open_[1], lowest()))
		print("AIR ", to, " gap ", open_[0], " least ", open_[1], " state ", f.state, " size ", Growing.metres(f))
		t.check(open_[0] < 0.05, "thrown to %.1f m: whole (%.3f m)" % [to, open_[0]])
		t.check(open_[1] > -0.25 * maxf(1.0, f.grown), "%.1f m: never through the floor (%.3f)" % [to, open_[1]])
		await steps(240)
		t.check(all_of(f.grown) and absf(Growing.metres(f) - to) < 0.01, "%.1f m all over" % to)
		# Lying: down he goes, and back to himself there.
		f.fall(1.6, true)
		await steps(70)
		t.check(f.state == "down", "he lies")
		Growing.let_go(who, self)
		var lay := await watch(80)
		print("LIES ", to, " ", lay)
		t.check(lay.gap < 0.03 and lay.least > -0.12, "from %.1f m, lying: whole and on the floor (%.3f, %.3f)" % [to, lay.gap, lay.least])
		await steps(420)
		t.check(f.state == "stand" and f.growing == null and (PD.quat_of(f.torso) * UP).y > 0.9, "and up again (%s)" % f.state)
	await _shut()


func test_wounds_stay_and_a_limb_cut_off_large_stays_large() -> void:
	await _open()
	Kit.cut(f, "L")
	await steps(30)
	var fore: VoxelPart = f.by_name["forearmL"]
	var lost := fore.dead_voxels()
	t.check(not lost.is_empty(), "he is wounded")
	var at := fore.part_scale
	Growing.grow(who, 2.9, {"by": self})
	await steps(90)
	t.check(fore.dead_voxels() == lost and fore.part_scale == at, "the wound is the same voxels at 2.9 m")
	# Cut off at the elbow.
	var k := f.grown
	var kg := fore.mass
	f.sever(fore, {"removed": [], "severed": []}, PackedInt32Array(range(fore.fx.size()).filter(func(i: int) -> bool: return fore.alive[i] != 0)))
	await steps(60)
	t.check(fore.severed, "the forearm is off")
	Growing.let_go(who, self)
	await steps(200)
	t.check(f.growing == null and f.parts.all(func(p: VoxelPart) -> bool: return p.severed or absf(p.global_basis.x.length() - 1.0) < 1e-4), "he is himself again")
	t.check(absf(fore.size_now() - k) < 0.01 and absf(fore.mass - kg) < 0.01, "the arm on the floor is a giant's still (%.2f times, %.1f kg)" % [fore.size_now(), fore.mass])
	t.check(fore.low_y() > -0.06 and fore.global_position.y < 0.4, "and it lies on the floor (%.2f)" % fore.low_y())
	await _shut()


func _slab(at: Vector3, size: Vector3) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.collision_layer = VoxelPart.LAYER_WORLD
	var cs := CollisionShape3D.new()
	cs.shape = BoxShape3D.new()
	cs.shape.size = size
	b.add_child(cs)
	m.court.add_child(b)
	b.global_position = at
	return b


func test_a_ceiling_and_a_wall_hold_him() -> void:
	await _open()
	var here := f.torso.global_position
	var roof := _slab(Vector3(here.x, 2.4, here.z), Vector3(3, 0.2, 3))
	await steps(2)
	var man := Growing.grow(who, 2.9, {"by": self})
	await steps(120)
	print("ROOF ", Growing.metres(f), " crown ", crown(), " ", man.stuck)
	t.check(man.stuck == "ceiling" and crown() < 2.34 and Growing.metres(f) > 2.0, "a ceiling stops him under it (%.2f m)" % crown())
	roof.queue_free()
	await steps(100)
	t.check(man.stuck == "" and absf(Growing.metres(f) - 2.9) < 0.01, "and once it is gone he grows on (%.2f)" % Growing.metres(f))
	# Small under a low slab, the spell is over: he stays so until he is out from under it.
	Growing.grow(who, 0.9, {"by": self})
	await steps(90)
	here = f.torso.global_position
	_slab(Vector3(here.x, 1.25, here.z), Vector3(1.6, 0.2, 1.6))
	await steps(2)
	Growing.let_go(who, self)
	await steps(150)
	t.check(Growing.metres(f) < 1.25 and f.growing != null, "under a low slab he cannot be himself yet (%.2f m)" % Growing.metres(f))
	m.inputs[1].move_axis = Vector2(0, 1)
	await steps(260)
	m.inputs[1].move_axis = Vector2.ZERO
	await steps(80)
	print("OUT ", f.torso.global_position.x - here.x, " ", Growing.metres(f))
	t.check(f.growing == null and Growing.metres(f) > 1.7, "out from under it he is (%.2f m)" % Growing.metres(f))
	# Close to a wall: beside it at the end, not in it.
	here = f.torso.global_position
	var wall := _slab(Vector3(here.x + 0.5, 1.5, here.z), Vector3(0.4, 3.0, 4.0))
	await steps(2)
	Growing.grow(who, 2.9, {"by": self})
	await steps(140)
	var deep := 0.0
	for p: VoxelPart in [f.torso, f.head]:
		var b := p.global_basis
		deep = maxf(deep, p.global_position.x + absf(b.x.x) * p.half_ext.x + absf(b.y.x) * p.half_ext.y + absf(b.z.x) * p.half_ext.z - (wall.global_position.x - 0.2))
	print("WALL ", Growing.metres(f), " deep ", deep, " moved ", f.torso.global_position.x - here.x)
	t.check(Growing.metres(f) > 2.8 and deep < 0.05, "beside a wall he is moved over, never into it (%.3f m)" % deep)
	await _shut()


## Where a man can stand under what hangs out from `b`: the middle of such places, or INF.
func under(b: Breakable) -> Vector3:
	var space := Match.dss(f.torso)
	var sum := Vector3.ZERO
	var n := 0
	for ix in range(-16, 17):
		for iz in range(-16, 17):
			var at := b.global_position * Vector3(1, 0, 1) + Vector3(ix * 0.1, 1.5, iz * 0.1)
			var down := space.intersect_ray(PhysicsRayQueryParameters3D.create(at, at - UP * 1.6, VoxelPart.LAYER_WORLD))
			var up_ := space.intersect_ray(PhysicsRayQueryParameters3D.create(at, at + UP * 1.2, VoxelPart.LAYER_WORLD))
			if not down.is_empty() and down.position.y < 0.1 and not up_.is_empty() and up_.collider == b:
				sum += at
				n += 1
	return Vector3(sum.x / n, 0, sum.z / n) if n > 0 else Vector3.INF


func test_his_head_goes_through_the_market_stall() -> void:
	await _open({"party": true, "arena": "bell_market"})
	var stall: Breakable = null
	for b: Breakable in Breakable.all:
		if is_instance_valid(b) and m.court.is_ancestor_of(b) and b.model == "party_stall" and b.global_position.x > 0.0:
			stall = b
	t.check(stall != null and under(stall).is_finite(), "the stall stands, its roof over who buys there")
	if stall != null and under(stall).is_finite():
		await put(under(stall), PI)
		var man := Growing.grow(who, 2.9, {"by": self})
		await steps(200)
		var gone := not is_instance_valid(stall) or stall.broken
		print("SHELF ", man.knocks, " ", Growing.metres(f), " broken ", gone)
		t.check(man.knocks.any(func(n: Dictionary) -> bool: return n.what == "head"), "his head strikes it")
		t.check(gone and absf(Growing.metres(f) - 2.9) < 0.01, "and goes through it")
	await _shut()


func test_one_hand_grows_and_knocks_things_over() -> void:
	await _open({"party": true})
	var was := record()
	var side := CastBody.other(who.wand_side())
	var man := Growing.hand(who, side, 5.0, {"by": self})
	t.check(man != null, "a hand is not refused (%s)" % Growing.why)
	await steps(120)
	t.check(absf(man.hands[side].k - 5.0) < 0.01 and f.grown == 1.0 and all_of(1.0), "one hand five times its size, the rest his own")
	t.check(f.state == "stand" and gap() < OPEN_JOINT, "he stands under its weight")
	# A man beside him.
	var rival := m.wizard(0).f
	rival.teleport(f.torso.global_position + Vector3(0.95, 0, 0.1))
	m.wizard(0).face_yaw = -PI * 0.5
	await steps(60)
	var before := rival.torso.global_position
	t.check(Growing.swat(who, side), "he swings it")
	var far := 0.0
	var felled := false
	for i in 150:
		await get_tree().physics_frame
		far = maxf(far, rival.torso.global_position.distance_to(before))
		felled = felled or rival.state != "stand"
	print("SWAT ", man.knocks, " far ", far, " felled ", felled, " me ", f.state)
	t.check(felled and far > 0.6, "and the other goes over (%.2f m)" % far)
	t.check(f.state == "stand", "and he who swung it stands")
	# The next one, by a finger.
	m.wizard(0).f.recover() if m.wizard(0).f.has_method("recover") else null
	await steps(500)
	await put(HERE, PI * 0.5)
	rival.teleport(f.torso.global_position + Vector3(1.35, 0, 0.1))
	await steps(60)
	before = rival.torso.global_position
	far = 0.0
	t.check(Growing.flick(who, side), "a finger is drawn back")
	t.check(not Growing.flick(who, side) and not Growing.swat(who, side), "one thing at a time")
	for i in 200:
		await get_tree().physics_frame
		far = maxf(far, rival.torso.global_position.distance_to(before))
	print("FLICK ", man.knocks.slice(-1), " far ", far, " me ", f.state)
	t.check(far > 0.6 and f.state == "stand", "let go, he before it flies (%.2f m), and he who flicked stands" % far)
	# His fingers close, and the shape things meet closes with them.
	var long: float = man.hands[side].box.size.y
	Growing.pose(who, side, "fist")
	await steps(90)
	t.check(man.hands[side].box.size.y < long * 0.75, "a fist is shorter than a hand (%.3f, %.3f m)" % [man.hands[side].box.size.y, long])
	Growing.pose(who, side, "rest")
	# The tea table.
	var tea: Breakable = null
	for b: Breakable in Breakable.all:
		if is_instance_valid(b) and m.court.is_ancestor_of(b) and b.model == "party_tea" and b.global_position.x > 0.0:
			tea = b
	if tea != null:
		await put(tea.global_position * Vector3(1, 0, 1) + Vector3(-1.45, 0, 0), PI * 0.5)
		await steps(60)
		t.check(Growing.swat(who, side, -1.0), "he swings it low")
		await steps(150)
		var gone := not is_instance_valid(tea) or tea.broken
		print("TEA ", man.knocks.slice(-2), " broken ", gone)
		t.check(gone, "the table breaks under it")
	Growing.hand_go(who, side, self)
	await steps(90)
	t.check(f.growing == null and str(record()) == str(was), "his own hand again, and his own weight")
	await _shut()


func test_two_at_once_who_may_ask_and_what_it_costs() -> void:
	await _open()
	var a := m.wizard(0)
	var other := RefCounted.new()
	t.check(Growing.grow(who, 2.9, {"by": self}) != null and Growing.grow(a, 0.9, {"by": self}) != null, "both at once")
	t.check(Growing.grow(who, 1.2, {"by": other}) == null and Growing.why != "", "another spell may not take him over (%s)" % Growing.why)
	Growing.let_go(who, other)
	Growing.spent_usec = 0
	await steps(60)
	var grows := Growing.spent_usec / 60.0
	Growing.spent_usec = 0
	await steps(60)
	var holds := Growing.spent_usec / 60.0
	print("COST two growing %.0f us a step, two held %.0f us a step" % [grows, holds])
	t.check(absf(Growing.metres(f) - 2.9) < 0.01 and absf(Growing.metres(a.f) - 0.9) < 0.01, "each his own size")
	t.check(grows < 2000.0 and holds < 600.0, "cheap enough (%.0f, %.0f us a step)" % [grows, holds])
	Growing.grow(who, 2.9, {"by": self, "hold_s": 0.2})
	Growing.let_go(a, self)
	await steps(160)
	t.check(f.growing == null and a.f.growing == null, "both over, one by its own clock")
	t.check(Growing.grow(who, 9.0, {"by": self}) != null, "asked for too much")
	await steps(100)
	t.check(Growing.metres(f) < 2.91, "he is as tall as may be (%.2f)" % Growing.metres(f))
	await _shut()


func test_a_guest_sees_the_same() -> void:
	await _open({"mode": "net"})
	var pose := Pose.new()
	var side := CastBody.other(who.wand_side())
	Growing.grow(who, 2.6, {"by": self})
	Growing.hand(who, side, 4.0, {"by": self})
	Growing.pose(who, side, "grab")
	await steps(100)
	var said: Dictionary = bytes_to_var(var_to_bytes(pose.capture(m, 0)))
	var tall := Growing.metres(f)
	var head := f.head.global_transform
	Growing.let_go(who, self)
	Growing.hand_go(who, side, self)
	await steps(100)
	var plain: Dictionary = pose.capture(m, 0)
	t.check(not plain.fighters[1].has("sizes") and said.fighters[1].has("sizes"), "sizes are told only while there are any")
	pose.freeze(m, 0)
	t.check(pose.apply(m, said), "a guest takes it")
	t.check(absf(Growing.metres(f) - tall) < 0.01 and f.head.global_transform.is_equal_approx(head), "and has him as tall, his head where it was")
	var drawn: Variant = who.hands.get(side)      # (nothing is drawn without a screen)
	t.check(said.fighters[1].sizes[3 + int(side == "L")] == 3.0 and (drawn == null or drawn.get_meta("large_pose", "") == "grab"), "and what its fingers do")
	t.check(pose.apply(m, plain) and f.grown == 1.0 and absf(f.head.global_basis.x.length() - 1.0) < 1e-4, "and his own size after it")
	await _shut()
