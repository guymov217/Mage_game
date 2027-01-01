extends "res://tests/duel_a_kit.gd"
## He straightens his hat (docs/plans/fun_plan_he.md N4; scripts/duel/hat_gesture.gd, party.fun straight_hat): on the key
## alone, with the empty hand; it gives nothing, stops nothing and ends the step he does anything else.
const Grip := preload("res://tests/grip_part_kit.gd")
const Kit := Grip.Kit
const Commands := preload("res://scripts/duel/duel_commands.gd")
const Pose := preload("res://scripts/duel/duel_pose.gd")


func _hand(m: DuelMatch, slot := 1) -> Node:
	return m.wizard(slot).get_node_or_null("HatGesture_" + m.wizard(slot).name)


func _whole() -> float:
	var at: Dictionary = Tuning.value("party.hat_hand")
	return at.reach_s + at.set_s + at.still_s


func test_hat_and_no_hat() -> void:
	for hat_on: bool in [true, false]:
		var m := await Grip.open(self)
		var w := m.wizard(1)
		var g := _hand(m)
		if not t.check(g != null, "a social room has it"):
			await Kit.close(self, m)
			return
		if hat_on:
			w.hat.tilt = Vector2(0.1, 0.2)
		else:
			w.hat.fly()
		await Kit.steps(self, 60)
		var wand := w.f.hand_world(w.wand_side())
		var hp := w.f.torso.hp
		m.inputs[1].hat()
		t.check(g.t >= 0.0, "he is at it")
		var near := INF
		var up := -INF
		var brim := Vector3.ZERO
		var skull := INF
		var face := -INF
		var kept := true
		var n := 0
		while g.t >= 0.0 and n < 400:
			await Kit.steps(self, 1)
			n += 1
			var b: Array = Tuning.value("party.hat_hand").brim_m
			brim = g._head() * (Vector3(g._out() * float(b[0]), float(b[1]), float(b[2])) * w.f.S)
			near = minf(near, w.f.hand_world(g.side).distance_to(brim))
			if not hat_on and g.pats > 0 and g.t >= 0.0:
				# From the pat on: how far his wrist is from its place on the crown, and how far back his head goes under it.
				skull = maxf(skull, WizardLook.wrist_world(w.f, g.side).distance_to(g.wrist_to)) if skull < INF else 0.0
				face = maxf(face, w.f.head.global_basis.orthonormalized().z.y)
			up = maxf(up, w.f.hand_world(g.side).y - w.f.head.global_position.y)
		print("   hat %s: %.2f s, the hand %.2f m from the brim, %.2f over his head's middle, wand hand moved %.2f" % [hat_on, n / 120.0, near, up, w.f.hand_world(w.wand_side()).distance_to(wand)])
		t.check(g.last == "done" and absf(n / 120.0 - _whole()) < 0.03, "all of it")
		var moved := w.f.hand_world(w.wand_side()).distance_to(wand)
		while w.f.has_meta(g.CUFF) and n < 600:
			# After it the sleeve stays down until the hand is no longer beside his head.
			kept = kept and (g.bare == 1.0 or w.f.hand_world(g.side).y < w.f.head.global_position.y - 0.1)
			await Kit.steps(self, 1)
			n += 1
		t.check(kept and not w.f.has_meta(g.CUFF) and g.bare == 0.0, "the sleeve goes up again once the hand is down, and is up in the end")
		if hat_on:
			t.check(near < 0.09, "the hand reaches the brim")
		else:
			print("   wand hand moved %.3f by the time the sleeve is up" % w.f.hand_world(w.wand_side()).distance_to(wand))
			print("   bare head: the wrist stays within %.3f m of its place on the crown, his face goes up to %.2f" % [skull, face])
			t.check(skull < 0.06, "the hand lies on the bare crown until the end")
			t.check(face > 0.25, "and he looks up for the hat")
		t.check(g.side != w.wand_side() and moved < 0.06, "the empty hand, the wand stays")
		t.check(not hat_on or w.hat.tilt.length() < 0.001, "and it sits straight")
		t.eq(g.pats, 0 if hat_on else 1, "one pat, on a bare head only")
		t.eq(w.f.torso.hp, hp, "nothing gained")
		t.check(not w.f.has_meta(g.META), "and nothing left behind")
		await Kit.close(self, m)


func test_anything_else_ends_it_in_the_same_step() -> void:
	var m := await Grip.open(self)
	var w := m.wizard(1)
	var ci: CasterInput = m.inputs[1]
	var g := _hand(m)
	var ward := DuelWard.of(w)
	# The Ward, on the step it would rise anyway.
	var took := []
	for with: bool in [false, true]:
		if with:
			ci.hat()
			await Kit.steps(self, 40)
			t.check(g.t > 0.0 and not ward.up, "his Ward is down by his own choice")
		var n := 0
		ci.press(CastBody.hand_of(CastBody.other(w.wand_side())))
		while not ward.up and n < 30:
			await Kit.steps(self, 1)
			n += 1
		took.append(n)
		t.check(g.t < 0.0, "the Ward's button ended it")
		ci.hat()
		t.check(g.t < 0.0, "no hat with the Ward up")
		ci.unpress(CastBody.hand_of(CastBody.other(w.wand_side())))
		await Kit.steps(self, 30)
	t.eq(took[0], took[1], "the Ward rises as soon with it as without")
	t.eq(g.last, "ward", "")
	for what: String in ["step", "wand", "jump", "dash", "blow", "push"]:
		await Kit.steps(self, 200)
		ci.hat()
		await Kit.steps(self, 30)
		if not t.check(g.t > 0.0, "at it again before the " + what):
			print("   busy: ", g.busy(), " ", w.f.state, " alive ", w.f.alive, " ground ", w.f.on_ground, " air ", w.airborne(), " due ", w._jump_due, " jump ", w.f.jump_t, " at ", w.f.torso.global_position, " last ", g.last)
		match what:
			"step": ci.move_axis = Vector2(0, 1)
			"wand": ci.press(ci.wand_hand())
			"jump": ci.jump()
			"dash": ci.dodge()
			"blow": Kit.cut(w.f, "L", 8.0)
			"push": Knockback.push_only(w.f, 60.0, Vector3.RIGHT, w.f.torso.global_position)
		await Kit.steps(self, 2)
		t.check(g.t < 0.0, "%s: over at once (%s)" % [what, g.last])
		if what == "wand":
			t.check(ci.drawing, "and the stroke began")
			ci.cancel("button")
			ci.unpress(ci.wand_hand())
		ci.move_axis = Vector2.ZERO
	await Kit.close(self, m)


func test_no_hand_and_nobody_else() -> void:
	var m := await Grip.open(self)
	var w := m.wizard(1)
	var g := _hand(m)
	var empty := CastBody.other(w.wand_side())
	var fo: VoxelPart = w.f.by_name["forearm" + empty]
	var keep := PackedInt32Array()
	for i in fo.fx.size():
		if fo.alive[i] and fo.fy[i] <= 3:
			keep.append(i)
	w.f.sever(fo, {"removed": [], "severed": []}, keep, true)
	await Kit.steps(self, 200)
	if w.f.alive and w.f.state == "stand":
		var before := w.f.head.global_basis.z.y
		m.inputs[1].hat()
		await Kit.steps(self, 70)
		t.check(g.side == "" and w.f.gaze != null, "no hand: he looks up")
		t.check(w.f.head.global_basis.z.y > before + 0.1, "his face goes up (%.2f to %.2f)" % [before, w.f.head.global_basis.z.y])
		await Kit.steps(self, 200)
		t.check(w.f.gaze == null and g.last == "done", "and down again")
	else:
		print("   he did not stand with one hand: ", w.f.state)
	await Kit.close(self, m)
	for o: Dictionary in [{"party": false}, {"party": false, "ranked": true}, {"teams": true, "players": 4, "arena": "library"}]:
		if o.has("teams"):
			m = Kit.start(self, Grip.OPTS.merged(o, true))
			await Kit.steps(self, 60)
			t.check(m.opts.teams, "a team room")
		else:
			m = await Grip.open(self, o)
		t.check(_hand(m) == null and not m.wizard(1).hat.slips, "not here: %s" % str(o))
		m.inputs[1].hat()
		await Kit.steps(self, 10)
		await Kit.close(self, m)


func test_the_log_is_the_same_with_and_without() -> void:
	var got := []
	for with: bool in [false, true]:
		var m := await Grip.open(self, {"seed": 17})
		if with:
			m.inputs[1].hat()
		await Kit.steps(self, 260)
		got.append([var_to_str(m.round_log), m.court.rules.losses(), m.casters[1].pool.mana, m.casters[1].pool.focus])
		await Kit.close(self, m)
	t.eq(got[0], got[1], "log, voxels, mana and focus")


## A guest asks with one more letter in his ordinary packet, and sees another man's crooked hat with his pose.
func test_the_wire() -> void:
	var m := await Grip.open(self)
	var client := Commands.new()
	var host := Commands.new()
	client.hat()
	var packet := client.sample(m.round_i)
	t.check(Commands._valid(packet), "a valid packet")
	t.check(host.apply(m, packet, 1) and _hand(m).t >= 0.0, "the guest's key reaches his own wizard")
	var bad := packet.duplicate(true)
	bad.ops = PackedVector3Array([Vector3(Commands.HAT, 1.0, 0.0)])
	t.check(not Commands._valid(bad), "a key with something on it is refused")
	bad.ops = PackedVector3Array([Vector3(Commands.HAT + 1, 0.0, 0.0)])
	t.check(not Commands._valid(bad), "and an unknown one")
	_hand(m).stop("test")
	m.wizard(1).hat.tilt = Vector2(0.1, -0.2)
	var pose := Pose.new()
	var snap := pose.capture(m, 0)
	t.eq(snap.fighters[1].get("sit"), Vector2(0.1, -0.2), "it is in the pose")
	t.check(not snap.fighters[0].has("sit"), "a straight one costs nothing")
	m.wizard(1).hat.tilt = Vector2.ZERO
	t.check(pose.apply(m, snap) and m.wizard(1).hat.tilt == Vector2(0.1, -0.2), "and the other side wears it so")
	snap.fighters[1].sit = "no"
	snap.step += 1
	pose.apply(m, snap)
	t.eq(m.wizard(1).hat.tilt, Vector2.ZERO, "anything else is no tilt")
	await Kit.close(self, m)
