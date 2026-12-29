extends Node
## A practice match has no form filter. The player still draws through
## CasterInput, pays via Caster and delegates contact to DuelSpells.
var t
const HERE := Vector3(6, 0, -7.5)
const THERE := Vector3(6, 0, 4.5)
const MID := Vector3(6, 0, -1.5)
const SYMBOL := {"earth":"square", "water":"wave", "air":"spiral", "ice":"triangle",
		"telekinesis":"C", "fire":"M", "blades":"barb"}


func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _yard() -> Courtyard:
	var c := Courtyard.new()
	add_child(c)
	c.build(true)
	c.wizards.append(Wizard.spawn(c, HERE, THERE, Color.STEEL_BLUE, 0, "ice", "Caster", "adept"))
	c.wizards.append(Wizard.spawn(c, THERE, HERE, Color.INDIAN_RED, 1, "fire", "Target", "adept"))
	c.play()
	c.caster.frame_clock = true
	DuelSpells.attach(c)
	await _steps(36)
	return c


func _cast(c: Courtyard, school: String, point: Vector3, reverse := false) -> Node3D:
	var ci := c.caster
	var glyph := String(SYMBOL[school])
	for attempt in 4:
		c.casting.pool.mana = Tuning.f("mana.max")
		c.casting.pool.focus = Tuning.f("focus.max")
		var sampler := StrokeSynth.new(hash(glyph + "raise" + ("" if attempt == 0 else str(attempt))) & 0xffff)
		var drawn := sampler.draw({"symbol":glyph, "ending":"raise", "noise":0.12, "size":0.25,
				"polarity":"reversed" if reverse else "normal", "events":true, "hz":120,
				"screen":get_viewport().get_visible_rect().size})
		var before := c.casting.events.size()
		ci.begin(ci.wand_hand())
		ci.lock_point = point
		for i in range(1, drawn.size()):
			while ci.stroke_time() < drawn.times[i]:
				await _steps(1)
			ci.pen_to(ci.stroke.crosshair + drawn.points[i] - drawn.points[0])
		while ci.stroke_time() < drawn.released_at:
			await _steps(1)
		ci.release()
		await _steps(3)
		if c.casting.events.size() <= before:
			continue
		var ev := c.casting.events.back() as CastEvent
		if ev.spec.form != "raise" or ev.spec.subject != school:
			print("RAISE draw ", school, " read ", ev.spec.subject, "/", ev.spec.form)
			continue
		t.eq(ev.spec.polarity != RecognitionResult.Polarity.NORMAL, reverse, school + " polarity")
		for child in c.get_children():
			if child.has_meta("raised_by") and not child.is_queued_for_deletion() and child.get("spec") == ev.spec:
				return child as Node3D
		break
	t.check(false, school + " drawn Raise created live controller")
	return null


func _ray(c: Courtyard, a: Vector3, b: Vector3) -> Dictionary:
	return c.get_world_3d().direct_space_state.intersect_ray(
			PhysicsRayQueryParameters3D.create(a, b, VoxelPart.LAYER_WORLD))


func _end(c: Courtyard) -> void:
	c.queue_free()
	await _steps(4)


func test_stone_stands_as_cover_until_hit() -> void:
	var c := await _yard()
	var live: Variant = await _cast(c, "earth", MID)
	if live:
		var a := HERE + Vector3.UP
		var b := THERE + Vector3.UP
		t.check(_ray(c, a, b).is_empty(), "no wall during glyph warning")
		await _steps(112)
		if t.check(is_instance_valid(live.column), "stone solid"):
			var found := _ray(c, a, b)
			t.check(found.get("collider") == live.column, "live pillar blocks line of fire")
			t.check(live.fx.top_y >= 1.0, "same height as rendered cover")
			var before := float(live.column.hp)
			var fire := SpellPhysics.bolt({"school":"fire", "cast":841, "from":a + Vector3.BACK, "to":b, "size":1})
			await _steps(72)
			t.check(fire.state != SolidPieces.FLY and fire.pos.z < MID.z + 0.1, "the approaching fire bolt stopped on the pillar")
			t.check(is_instance_valid(live) and live.column.hp < before, "the pillar absorbed the hit")
			if is_instance_valid(live):
				live.column.struck(MID + Vector3.UP, 200.0, Vector3.FORWARD)
			await _steps(5)
			t.check(_ray(c, a, b).is_empty(), "the broken column leaves a line of fire")
			t.check(not is_instance_valid(live), "no invisible collision after destruction")
	await _end(c)


func test_upward_impact_carries_the_target() -> void:
	var c := await _yard()
	var f: Fighter = c.wizards[1].f
	var at := f.torso.global_position
	var live: Variant = await _cast(c, "earth", at)
	if live:
		var apex := 0.0
		for i in 143:
			await _steps(1)
			apex = maxf(apex, f.torso.global_position.y - at.y)
		print("RAISE ride ", apex)
		t.check(apex > 0.75, "rise carried the target")
		t.check(live.lifted.has(f.get_instance_id()), "one rider ledger")
	await _end(c)


func test_pit_removes_tile_not_bedrock() -> void:
	var c := await _yard()
	var tile := _ray(c, MID + Vector3.UP, MID + Vector3.DOWN)
	var at := (tile.collider as Breakable).global_position
	at.y = 0.0
	var live: Variant = await _cast(c, "earth", at, true)
	if live:
		t.check(live.fx.reversed, "reverse is a real pit")
		await _steps(120)
		var below := _ray(c, at + Vector3.UP, at + Vector3.DOWN)
		t.check(below.get("collider") is FloorLayer, "crater exposes the intact bedrock")
		t.check(live.fx.pit_depth <= Tuning.f("floor.crater_depth_m"), "depth bounded to the actual stage")
	await _end(c)


func test_live_raise_shapes() -> void:
	for sc in ["ice", "telekinesis", "air", "water", "fire", "blades"]:
		var c := await _yard()
		var live: Variant = await _cast(c, sc, MID)
		if live:
			await _steps(112)
			t.check(live.fx.school == sc and live.fx.top_y > 0.0, sc + " native rise")
			t.eq(is_instance_valid(live.column), sc in ["ice", "telekinesis"], sc + " appropriate solidity")
		await _end(c)


func test_cap_clears_the_first_cover_only() -> void:
	var c := await _yard()
	var first := await _cast(c, "earth", MID)
	var second := await _cast(c, "ice", MID + Vector3.BACK * 2.0)
	var third := await _cast(c, "water", MID - Vector3.BACK * 2.0)
	await _steps(4)
	t.check(not is_instance_valid(first), "third summon retires first")
	t.check(is_instance_valid(second) and is_instance_valid(third), "two newest remain")
	t.check(_ray(c, MID + Vector3.UP + Vector3.LEFT, MID + Vector3.UP + Vector3.RIGHT).is_empty(), "old cover released too")
	await _end(c)


func test_blade_pursues_and_leaves_after_three_cuts() -> void:
	var c := await _yard()
	var target: Fighter = c.wizards[1].f
	var blows := [0]
	var contacts := []
	c.hits.landed.connect(func(ev: HitEvent, body: Fighter, part: VoxelPart, _res: Dictionary):
		if body == target and ev.school == "blades" and ev.spell_name == "raise":
			contacts.append([ev.part == String(part.part_name), ev.point.distance_to(part.global_position)]))
	target.hit_taken.connect(func(_f: Fighter, _res: Dictionary): blows[0] += 1)
	var live := await _cast(c, "blades", MID)
	await _steps(425)
	t.eq(blows[0], Tuning.i("blades.raise_cuts"), "a summoned blade follows the enemy for three cuts")
	t.check(contacts.size() == blows[0] and contacts.all(func(hit: Array): return hit[0] and hit[1] > 0.005),
		"each blade cut reports the point of contact on the skin")
	t.check(not is_instance_valid(live), "spent blade retires")
	await _end(c)


func test_reverse_blade_catches_one_soft_missile() -> void:
	var c := await _yard()
	var live: Variant = await _cast(c, "blades", MID, true)
	if live:
		await _steps(113)
		if t.check(is_instance_valid(live) and live.guarding, "reversed blade orbits"):
			var at: Vector3 = live.blade_at
			var incoming := SpellPhysics.bolt({"school":"fire", "cast":842, "from":at + Vector3.UP * 0.25,
				"to":at, "size":1, "caster":c.wizards[1].f})
			await _steps(4)
			t.eq(incoming.outcome, "intercept", "a fire projectile at the moving guard was caught")
			t.check(not is_instance_valid(live), "the blade is spent on one soft missile")
	await _end(c)


func test_ice_rises_into_the_lower_body_at_its_actual_point() -> void:
	var c := await _yard()
	var f: Fighter = c.wizards[1].f
	var hits := []
	c.hits.landed.connect(func(ev: HitEvent, body: Fighter, part: VoxelPart, _res: Dictionary):
		if body == f and ev.school == "ice" and ev.spell_name == "raise":
			hits.append([ev.point, part, ev.part, f.torso.global_position]))
	var live := await _cast(c, "ice", f.torso.global_position)
	if live:
		await _steps(140)
		if t.check(hits.size() == 1, "one ice impact for one entrant"):
			var hit: Array = hits[0]
			t.check(hit[1] != f.torso and hit[2] == String(hit[1].part_name) and hit[0].y < hit[3].y - 0.27,
				"ice cuts the leg it reaches from below, ahead of the chest")
	await _end(c)


func test_orbiting_blades_can_hit_the_arm_or_swing_clear() -> void:
	var c := await _yard()
	var f: Fighter = c.wizards[1].f
	var arm: VoxelPart = f.by_name.upperArmL
	var mix := preload("res://scripts/spells/spell_mix.gd").new()
	c.add_child(mix)
	mix.set_physics_process(false)
	# At age zero the outermost tip is radius + 0.15 along +X.
	var start := arm.global_position - Vector3.RIGHT * 0.44
	var field := {"at":start, "to":start + Vector3.BACK, "radius":0.29, "born":0.0}
	var hit := mix._orbit_hit(field, f)
	t.check(not hit.is_empty() and hit.part == arm and hit.at.distance_to(arm.global_position) < 0.09,
		"a visible tooth of the rotating arc is inside the actual upper arm")
	field.at += Vector3.UP * 3.0
	field.to += Vector3.UP * 3.0
	t.check(mix._orbit_hit(field, f).is_empty(), "no rotating tooth touches the wizard overhead")
	await _end(c)
