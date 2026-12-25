extends "res://tests/pair_kit.gd"
## Life and Telekinesis, both orders, drawn. Lifeline: a friend is hauled home, a foe is reeled on a line that snaps and
## lashes. The Bonesetter: one broken bone a cast, spoiled by a blow; a foe's joint is gripped.
const LT := ["heart", "C"]
const TL := ["C", "heart"]
const Setter := preload("res://scripts/duel/pairs/bonesetter.gd")


func _voxels(f: Fighter) -> int:
	var n := 0
	for p: VoxelPart in f.parts:
		if is_instance_valid(p):
			n += p.alive_count
	return n


## The lab seats two rivals. The referee's own mark of a side (SpellHits.teammate) makes the second one a friend here.
func _befriend(f: Fighter) -> void:
	f.set_meta(&"duel_side", 0)
	f.set_meta(&"duel_players", 4)


func test_a_foe_is_reeled_slowly_and_snaps_the_line_by_bolting() -> void:
	var m := await lab_match(LT)
	await lane(m)
	var f := m.wizard(1).f
	var c := await cast_pair(m, LT, "bolt", f.torso.global_position)
	if t.check(c != null, "a drawn heart then C Bolt is Lifeline"):
		t.check(await until(2 * HZ, func(): return c.told.has("held")), "the hand takes him")
		var x := f.torso.global_position.x
		await Kit.steps(self, 90)
		t.check(f.torso.global_position.x < x - 0.25, "he is drawn in: %.2f m" % (x - f.torso.global_position.x))
		t.check(not c.told.has("snapped"), "and a man who stands does not snap it")
		var vox := _voxels(f)
		# He bolts: a real shove away, faster than the vine can grow.
		for p: VoxelPart in f.parts:
			if is_instance_valid(p) and not p.freeze:
				p.linear_velocity = Vector3(6.5, 0, 0)
		t.check(await until(30, func(): return c.told.has("snapped")), "faster than the vine grows, it snaps")
		await Kit.steps(self, 20)
		t.check(_voxels(f) < vox, "and the loose end lashes him: %d voxels" % (vox - _voxels(f)))
	await Kit.close(self, m)


## A rescue runs over whatever stands in the way: he goes over it, round it or breaks it, and never through it. His hat stays on.
func test_a_rescue_never_drags_him_through_a_flower_bed() -> void:
	var m := await lab_match(LT, {"arena": "greenhouse"})
	var bed: Dictionary = {}
	for p: Dictionary in m.court.relics.props:
		if p.kind == "seed":
			bed = p
	if not t.check(not bed.is_empty(), "the greenhouse has its flower beds"):
		return
	var size: Vector3 = (bed.shape.shape as BoxShape3D).size
	var body: StaticBody3D = bed.body
	var out: Vector3 = body.global_basis.z.normalized()
	var f := m.wizard(1).f
	var foot: Vector3 = bed.foot
	m.wizard(0).f.teleport(foot - out * 4.0, true)
	f.teleport(foot + out * (size.z * 0.5 + 0.7), true)
	_befriend(f)
	await Kit.steps(self, 40)
	aim_at(m, m.wizard(0).f.torso.global_position, 1)
	var hat: WizardHat = m.wizard(1).hat
	var c := await cast_pair(m, LT, "bolt", f.torso.global_position)
	if t.check(c != null and await until(2 * HZ, func(): return c.told.has("held")), "the hand takes him over the bed"):
		var deep := 0
		var worst := ""
		for k in 3 * HZ:
			await get_tree().physics_frame
			if not is_instance_valid(c):
				break
			for part: VoxelPart in f.parts:
				if not is_instance_valid(part) or part.severed:
					continue
				var q: Vector3 = (body.global_transform.affine_inverse() * part.global_position - (bed.shape as Node3D).position).abs()
				if q.x < size.x * 0.5 - 0.06 and q.y < size.y * 0.5 - 0.06 and q.z < size.z * 0.5 - 0.06:
					deep += 1
					worst = String(part.part_name)
		t.eq(deep, 0, "no part of him is ever inside the bed (%s)" % worst)
		t.check(body.to_local(f.torso.global_position).z < -size.z * 0.5, "he jumped it and is on the caster's side")
		t.check(not hat.flown, "and his hat is on his head")
	await Kit.close(self, m)


func test_the_vine_never_stands_in_a_body() -> void:
	var m := await lab_match(LT, {"arena": "bell_market"})     # (open paving on every side)
	for i in 2:
		m.wizard(i).f.teleport(Vector3((i - 0.5) * 7.0, 0.0, 0.0), true)
	await Kit.steps(self, 40)
	var f := m.wizard(1).f
	var at := f.torso.global_position
	# The hand is thrown well past his shoulder. While it still flies he stands in the line behind it.
	var c := await cast_pair(m, LT, "bolt", at + Vector3(0, 0.05, -1.15), 0.23, 1)
	if t.check(c != null, "drawn"):
		await until(HZ, func(): return c.pod == null or not c.pod.in_flight() or c.pod.pos.x > 1.5)
		t.check(not c.told.has("held"), "the hand itself has missed him")
		var cord: Variant = c.hauls[0].cord
		var spot: Vector3 = cord.pos[13]
		f.teleport(Vector3(spot.x, 0.0, spot.z), true)
		t.check(await until(12, func(): return c.told.has("snagged")), "the vine winds round the body in its way: %s" % [c.told.keys()])
		t.check(c.told.has("held") and c.hauls[0].end != null and c.hauls[0].end.fighter == f, "and holds him")
		await Kit.steps(self, 4)
		t.check(cord.pos[-1].distance_to(c.hauls[0].end.at()) < 0.05, "it ends on him, not beyond him")
	await Kit.close(self, m)


func test_the_mantle_hauls_its_caster_to_matter() -> void:
	var m := await lab_match(LT)
	await lane(m)
	var me := m.wizard(0).f
	var from := me.torso.global_position
	var post := m.court.add_wood_screen(Vector3(2.4, 0.0, 3.6), PI * 0.5)
	await Kit.steps(self, 10)
	aim_at(m, post.global_position + Vector3(0, 1.0, 0))
	await draw(m.court, pair_stroke(m, LT, "imbue"), m.court.caster.wand_hand())
	await Kit.steps(self, 1)
	var c: Node = pairs_of(m).last
	if t.check(c != null and c.spec.form == "imbue", "a drawn Mantle"):
		t.check(await until(2 * HZ, func(): return c.told.has("home")), "the vine brings him there: %s" % [c.told.keys()])
		var went := (me.torso.global_position - from).slide(UP).length()
		t.check(went > 3.0, "across the yard: %.2f m" % went)
	await Kit.close(self, m)


func test_a_friend_is_hauled_home_and_his_cut_closes() -> void:
	var m := await lab_match(LT)
	await lane(m)
	var f := m.wizard(1).f
	_befriend(f)
	f.torso.bleed = 2.0
	var vox := _voxels(f)
	f.slow(3.0, 0.0)
	var c := await cast_pair(m, LT, "bolt", f.torso.global_position)
	if t.check(c != null and await until(2 * HZ, func(): return c.told.has("held")), "the hand takes a friend"):
		t.check(f.slow_timer <= 0.0 and f.torso.bleed <= 0.0, "out of what held him, and one cut closed")
		t.eq(_voxels(f), vox, "no harm to a friend")
		m.inputs[1].move_axis = Vector2(0, -1)     # he is still walking his own way
		var x := f.torso.global_position.x
		await Kit.steps(self, HZ)
		t.check(f.torso.global_position.x < x - 4.0, "yanked, not led: %.2f m in a second" % (x - f.torso.global_position.x))
		m.inputs[1].move_axis = Vector2.ZERO
		t.check(await until(3 * HZ, func(): return c.told.has("home")), "he is brought home")
		t.check(f.torso.global_position.distance_to(m.wizard(0).f.torso.global_position) < 4.5, "to the caster's side: %.2f m" % f.torso.global_position.distance_to(m.wizard(0).f.torso.global_position))
	await Kit.close(self, m)


func test_fire_eats_the_vine_and_the_ward_refuses_the_hand() -> void:
	var m := await lab_match(LT)
	await lane(m)
	var f := m.wizard(1).f
	var c := await cast_pair(m, LT, "bolt", f.torso.global_position)
	if t.check(c != null and await until(2 * HZ, func(): return c.told.has("held")), "held"):
		await Kit.steps(self, 10)
		var mid: Vector3 = c.hauls[0].cord.pos[13]
		SpellPhysics.bolt({"school": "fire", "from": mid + Vector3(0, 0.1, 1.2), "to": mid, "caster": f, "cast": 93, "speed": 20.0})
		t.check(await until(60, func(): return c.told.has("burnt")), "a fire bolt across it burns it through")
	await Kit.close(self, m)
	m = await lab_match(LT)
	await lane(m)
	m.inputs[1].press(1 - m.inputs[1].wand_hand())
	await Kit.steps(self, 20)
	c = await cast_pair(m, LT, "bolt", m.wizard(1).f.torso.global_position)
	t.check(c != null and await until(2 * HZ, func(): return c.told.has("ward")) and not c.told.has("held"), "a facing Ward refuses the hand")
	await Kit.close(self, m)


func test_a_broken_bone_is_set_one_step_and_a_blow_spoils_it() -> void:
	for blow in [false, true]:
		var m := await lab_match(TL)
		await lane(m)
		var me := m.wizard(0).f
		var f := m.wizard(1).f
		_befriend(f)
		var arm: VoxelPart = f.by_name["forearmL"]
		arm.fracture = 2
		arm.fractured = true
		var c := await cast_pair(m, TL, "bolt", f.torso.global_position)
		if t.check(c != null and await until(2 * HZ, func(): return c.told.has("setting")), "the hand takes the broken limb"):
			t.eq(c.told.setting, "forearmL", "the most broken bone")
			await Kit.steps(self, 30)
			if blow:
				SpellPhysics.bolt({"school": "earth", "from": f.torso.global_position + Vector3(0, 0.1, 1.4), "to": f.torso.global_position, "caster": null, "cast": 94, "speed": 14.0})
				t.check(await until(HZ, func(): return c.told.has("spoiled")), "a blow on him spoils the setting")
				t.eq(arm.fracture, 2, "and the bone stays broken")
			else:
				t.check(await until(2 * HZ, func(): return c.told.has("mended")), "a moment of stillness sets it")
				t.check(arm.fracture == 1 and not arm.fractured, "broken to cracked, one step a cast")
		t.check(me.alive, "the caster stands")
		await Kit.close(self, m)


func test_the_hand_on_a_foe_grips_the_joint_it_touched() -> void:
	var m := await lab_match(TL)
	await lane(m)
	var f := m.wizard(1).f
	var vox := _voxels(f)
	var c := await cast_pair(m, TL, "bolt", f.torso.global_position)
	if t.check(c != null and await until(2 * HZ, func(): return c.told.has("gripped")), "it closes on him"):
		await Kit.steps(self, 12)
		t.check(f.slow_timer > 0.0 and f.slow_factor > 0.2 and f.slow_factor < 0.8, "a drag, not a root")
		t.check(_voxels(f) < vox, "and the grip has weight")
		var x := f.torso.global_position.x
		var part: VoxelPart = c.jobs[0].part
		var rest := part.global_position - f.torso.global_position
		var far := 0.0
		for k in 130:
			await Kit.steps(self, 1)
			if is_instance_valid(part):
				far = maxf(far, (part.global_position - f.torso.global_position - rest).length())
		t.check(far > 0.15, "the limb is hauled out of his pose: %.2f m" % far)
		t.check(x - f.torso.global_position.x > 0.8, "and the man comes after it: %.2f m" % (x - f.torso.global_position.x))
		t.check(await until(HZ, func(): return m.wizard(1).hauled.is_empty()), "the arm is his own again")
	await Kit.close(self, m)


## An arm in the hand's grip is not its owner's. It is again the moment the grip ends, however it ends.
func test_a_hauled_arm_is_given_back() -> void:
	for how: String in ["let go", "severed", "foe dies", "caster dies"]:
		var m := await lab_match(TL)
		await lane(m)
		var w := m.wizard(1)
		var f := w.f
		var c := await cast_pair(m, TL, "bolt", f.torso.global_position)
		if not t.check(c != null and await until(2 * HZ, func(): return not w.hauled.is_empty()), "%s: his arm is hauled" % how):
			await Kit.close(self, m)
			continue
		await Kit.steps(self, 30)
		match how:
			"severed":
				var arm: VoxelPart = f.by_name["forearm" + String(w.hauled.keys()[0])]
				f.sever(arm, {"removed": [], "severed": []}, PackedInt32Array())
				t.check(arm.severed, "the forearm is off")
			"foe dies": f.die("test")
			"caster dies": m.wizard(0).f.die("test")
		var wait := 3 * HZ if how == "let go" else 6
		t.check(await until(wait, func(): return not is_instance_valid(w) or w.hauled.is_empty()), "%s: the arm is let go" % how)
		if how == "let go":
			await Kit.steps(self, 40)
			var at := f.torso.global_position
			m.inputs[1].move_axis = Vector2(1, 0)
			await Kit.steps(self, HZ)
			m.inputs[1].move_axis = Vector2.ZERO
			t.check(f.torso.global_position.distance_to(at) > 0.8, "and he walks: %.2f m" % f.torso.global_position.distance_to(at))
			var ci: CasterInput = m.inputs[1]
			m.casters[1].pool.mana = Tuning.f("mana.max")
			var st := pair_stroke(m, TL, "bolt")
			ci.press(ci.wand_hand())
			var i := 1
			for fr in ceili(maxf(st.released_at, st.times[-1]) * 120.0) + 1:
				while i < st.size() and st.times[i] <= (fr + 1) / 120.0:
					ci.look(st.points[i] - st.points[i - 1])
					i += 1
				await frames(1)
			ci.unpress(ci.wand_hand())
			await frames(1)
			t.check(ci.charged(), "and he draws and charges a spell of his own")
		await Kit.close(self, m)


## Nor does the hand drag a foe through what stands in his way.
func test_a_hauled_foe_stops_at_a_flower_bed() -> void:
	var m := await lab_match(TL, {"arena": "greenhouse"})
	var bed: Dictionary = m.court.relics.props.filter(func(p): return p.kind == "seed")[-1]
	var size: Vector3 = (bed.shape.shape as BoxShape3D).size
	var body: StaticBody3D = bed.body
	var out: Vector3 = body.global_basis.z.normalized()
	var f := m.wizard(1).f
	m.wizard(0).f.teleport(bed.foot - out * 4.0, true)
	f.teleport(bed.foot + out * (size.z * 0.5 + 0.9), true)
	await Kit.steps(self, 40)
	aim_at(m, m.wizard(0).f.torso.global_position, 1)
	var c := await cast_pair(m, TL, "bolt", f.torso.global_position + Vector3.UP * 0.1)
	if t.check(c != null and await until(2 * HZ, func(): return c.told.has("dragged")), "he is dragged at the bed"):
		var deep := 0
		for k in 2 * HZ:
			await get_tree().physics_frame
			for part: VoxelPart in [f.torso, f.by_name["shinL"], f.by_name["shinR"], f.by_name["thighL"], f.by_name["thighR"]]:
				var q: Vector3 = (body.global_transform.affine_inverse() * part.global_position - (bed.shape as Node3D).position).abs()
				if q.x < size.x * 0.5 - 0.06 and q.y < size.y * 0.5 - 0.06 and q.z < size.z * 0.5 - 0.06:
					deep += 1
		t.eq(deep, 0, "no part of him goes into it")
		t.check(body.to_local(f.torso.global_position).z > 0.0, "and he is still on his own side: %.2f" % body.to_local(f.torso.global_position).z)
	await Kit.close(self, m)


func test_every_designed_form_is_drawn_and_lives() -> void:
	for order in [LT, TL]:
		for form: String in Pairs.forms_of(order):
			var m := await lab_match(order)
			await lane(m, 4.6 if form == "burst" else 6.0)
			var me := m.wizard(0).f
			(me.by_name["forearmL"] as VoxelPart).fracture = 1
			var f := m.wizard(1).f
			var foot := f.torso.global_position
			foot.y = 0.0
			var c := await cast_pair(m, order, form, f.torso.global_position if form in ["bolt", "beam", "burst"] else foot)
			if t.check(c != null and c.spec.form == form, "%s %s is a live pair cast" % [order, form]):
				var told: Dictionary = c.told
				var done_: bool = await until(2 * HZ, func(): return not told.is_empty())
				t.check(done_, "%s %s does its work: %s" % [order, form, told.keys()])
			await Kit.close(self, m)
