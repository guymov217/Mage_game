extends "res://tests/pair_kit.gd"
## Every unique pair, drawn by the rival at the seat a person plays. What it does must reach the player's own body: his voxels, his
## speed, his arms or his eyes. A flag that only a bot reads is not an effect.
const BOOK := {"wildfire": ["Y", "M"], "firewild": ["M", "Y"], "lifeline": ["heart", "C"], "bonesetter": ["C", "heart"],
	"prism": ["plus", "triangle"], "snowblind": ["triangle", "plus"], "brand": ["horseshoe", "M"], "splinter": ["three_arcs", "triangle"]}


func _voxels(f: Fighter) -> int:
	var n := 0
	for p: VoxelPart in f.parts:
		if is_instance_valid(p) and not p.severed:
			n += p.alive_count
	return n


func test_the_rival_casts_no_pair_unless_the_match_allows_it() -> void:
	var m := await lab_match(BOOK.brand)
	await lane(m, 7.0)
	t.check(await rival_casts(m, BOOK.brand) == null, "the lab's trials belong to the player's seat")
	await Kit.close(self, m)


func test_every_pair_reaches_the_player() -> void:
	for id: String in BOOK:
		var m := await lab_match(BOOK[id], {"pairs_both_seats": true})
		await lane(m, 7.0)
		var me := m.wizard(0).f
		var whole := _voxels(me)
		var c := await rival_casts(m, BOOK[id])
		if not t.check(c != null and c.source == m.wizard(1).f, "%s: the rival's drawing becomes the pair" % id):
			await Kit.close(self, m)
			continue
		m.inputs[0].move_axis = Vector2(1, 0)     # (the player keeps walking)
		var fastest := 0.0
		var slow_s := 0.0
		var hauled := false
		var veil := false
		var from := me.torso.global_position
		var told := {}
		for k in roundi(2.5 * HZ):
			await get_tree().physics_frame
			if is_instance_valid(c):
				told = c.told     # (what it did; the cast itself may be over before we look)
			if not me.alive:
				break
			var v := me.torso.linear_velocity
			fastest = maxf(fastest, v.dot((me.torso.global_position - m.wizard(1).f.torso.global_position).slide(UP).normalized() * (-1.0 if id in ["lifeline", "bonesetter"] else 1.0)))
			if me.slow_timer > 0.0:
				slow_s += 1.0 / HZ
			hauled = hauled or not m.wizard(0).hauled.is_empty()
			veil = veil or pairs_of(m).has_node("SnowVeil")
		print("HUMAN %-10s push/pull %.1f m/s, slowed %.2f s, voxels %d, arm hauled %s, veil %s, moved %.1f m, told %s" % [id, fastest, slow_s, whole - _voxels(me), hauled, veil, from.distance_to(me.torso.global_position), told.keys()])
		t.check(fastest > 0.7, "%s: it moves him: %.1f m/s" % [id, fastest])
		t.check(slow_s > 0.2 or hauled or told.has("gripped") or told.has("held"), "%s: and holds or slows him, keys or no keys: %.2f s, %s" % [id, slow_s, told.keys()])
		t.check(whole - _voxels(me) > 0, "%s: and costs him voxels" % id)
		if id == "snowblind":
			t.check(veil, "his own view is veiled")
		# His keys and his wand are his own again.
		m.inputs[0].move_axis = Vector2.ZERO
		await Kit.steps(self, 3 * HZ)
		if me.alive:
			from = me.torso.global_position
			m.inputs[0].move_axis = Vector2(-1, 0)
			await Kit.steps(self, HZ)
			m.inputs[0].move_axis = Vector2.ZERO
			t.check(from.distance_to(me.torso.global_position) > 0.8, "%s: afterwards he walks: %.2f m" % [id, from.distance_to(me.torso.global_position)])
			t.check(m.wizard(0).hauled.is_empty(), "%s: with his own arms" % id)
			m.casters[0].pool.mana = Tuning.f("mana.max")
			await draw(m.court, pair_stroke(m, BOOK[id], "bolt"), m.court.caster.wand_hand())
			t.check(m.court.caster.charged(), "%s: and draws an answer" % id)
		else:
			t.check(false, "%s: one Bolt must not end him" % id)
		await Kit.close(self, m)


## His answer: a raised Ward that faces the rival takes every one of them, from this seat too.
func test_the_players_ward_answers_every_pair() -> void:
	for id: String in BOOK:
		var m := await lab_match(BOOK[id], {"pairs_both_seats": true})
		await lane(m, 7.0)
		var me := m.wizard(0).f
		m.court.caster.press(1 - m.court.caster.wand_hand())
		await Kit.steps(self, 20)
		var c := await rival_casts(m, BOOK[id])
		var cast := c != null     # (a stopped cast may be gone before we look)
		var told := {}
		var slow := false
		for k in roundi(1.5 * HZ):
			if is_instance_valid(c):
				told = c.told
			slow = slow or me.slow_timer > 0.0 or not m.wizard(0).hauled.is_empty()
			await Kit.steps(self, 1)
		print("HUMAN warded %-10s told %s slowed %s" % [id, told.keys(), slow])
		t.check(cast and not slow and not ["gripped", "locked", "blinded", "lodged", "held", "dragged"].any(func(k): return told.has(k)), "%s stops at his Ward: %s" % [id, told.keys()])
		await Kit.close(self, m)


## The living root thrown by the rival: it is his, not the player's (his second tap, his camera), and it draws the player in.
func test_the_rivals_root_holds_the_player() -> void:
	var m := await lab_match(["Y"], {"pairs_both_seats": true})
	await lane(m, 7.0)
	var me := m.wizard(0).f
	var c := await rival_casts(m, ["Y"], "tether")
	if t.check(c != null and await until(2 * HZ, func(): return c.told.has("tied")), "it bites the player and takes root"):
		t.check(not m.casters[0].has_meta(&"tether_tap"), "the player's own wand is left alone")
		var foot: Vector3 = c.base.at()
		var gap := (me.torso.global_position - foot).slide(UP).length()
		await Kit.steps(self, HZ)
		var now := (me.torso.global_position - foot).slide(UP).length()
		print("HUMAN tether draws the player from %.2f to %.2f m" % [gap, now])
		t.check(now < gap - 0.15, "it draws him in: %.2f to %.2f m" % [gap, now])
	await Kit.close(self, m)


## The Bonesetter's hand on the player's own arm, the one with the wand and the other. For as long as it holds, the arm is not his;
## his pen is: he can draw his way out. When it lets go he has his arm, his feet and his wand again.
func test_the_player_gets_his_arm_back() -> void:
	for wand: bool in [true, false]:
		var what := "wand arm" if wand else "other arm"
		var m := await lab_match(BOOK.bonesetter, {"pairs_both_seats": true})
		await lane(m, 7.0)
		var w := m.wizard(0)
		var me := w.f
		var side := w.wand_side() if wand else ("L" if w.wand_side() == "R" else "R")
		var c := await rival_casts(m, BOOK.bonesetter, "bolt", "forearm" + side)
		if not t.check(c != null and await until(2 * HZ, func(): return w.hauled.has(side)), "%s: the hand takes it: %s" % [what, w.hauled.keys()]):
			await Kit.close(self, m)
			continue
		var from := me.torso.global_position
		var clock := [0]
		var tick := func(): clock[0] += 1
		get_tree().physics_frame.connect(tick)
		# He draws while he is dragged.
		m.casters[0].pool.mana = Tuning.f("mana.max")
		await draw(m.court, pair_stroke(m, BOOK.bonesetter, "bolt"), m.court.caster.wand_hand())
		var drawn := m.court.caster.charged()
		var still := w.hauled.has(side)
		var drawn_s := float(clock[0]) / HZ
		if drawn:
			aim_at(m, m.wizard(1).f.torso.global_position)
			await tap(m.court, m.court.caster.wand_hand())
		await until(4 * HZ, func(): return w.hauled.is_empty())
		get_tree().physics_frame.disconnect(tick)
		print("HUMAN %s held %.2f s, dragged %.2f m; drew while held: %s (ready after %.2f s, still held: %s)" % [what, float(clock[0]) / HZ, from.distance_to(me.torso.global_position), drawn, drawn_s, still])
		t.check(drawn, "%s: he can still draw" % what)
		t.check(w.hauled.is_empty() and float(clock[0]) / HZ <= Tuning.f("defense.cc_immunity_s"), "%s: held no longer than the common control: %.2f s" % [what, float(clock[0]) / HZ])
		await Kit.steps(self, HZ)
		# His own arm: he points his wand where he looks, and it goes there.
		from = me.torso.global_position
		m.inputs[0].move_axis = Vector2(1, 0)
		await Kit.steps(self, HZ)
		m.inputs[0].move_axis = Vector2.ZERO
		t.check(from.distance_to(me.torso.global_position) > 0.8, "%s: he walks: %.2f m" % [what, from.distance_to(me.torso.global_position)])
		m.casters[0].pool.mana = Tuning.f("mana.max")
		aim_at(m, m.wizard(1).f.torso.global_position)
		await draw(m.court, pair_stroke(m, BOOK.bonesetter, "bolt"), m.court.caster.wand_hand())
		t.check(m.court.caster.charged(), "%s: and draws with his own arm" % what)
		var ahead := (w.tip() - me.torso.global_position).slide(UP).normalized().dot(Vector3(sin(w.face_yaw), 0, cos(w.face_yaw)))
		t.check(ahead > 0.3, "%s: his wand points where he looks: %.2f" % [what, ahead])
		await Kit.close(self, m)
