extends Node
## A man getting up held down by the dead (the owner's video: "my man was stuck sitting and did not try to stand up, sitting by the giant"). A dead giant's leg across his shins held him in "rising"
## for ever: the rise over (rise_t 1) and the trunk never upright enough to stand (tilt < 0.5), nothing in the game to try again. Now a rise that is over and not up lets go of the dead
## (Fighter._pass_the_dead) and, held three times as long, begins again.

var t

## A bout with a giant dead on the sand and a man down beside him; with `across`, the giant's leg is put across the man's shins.
func _scene(across: bool) -> Dictionary:
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "training", "training": {"enemy": "foe:troll", "immortal": false, "respawn": false, "difficulty": 0.5}, "headless": true, "seed": 5, "decrees": [], "hazards": [], "loadout": {"main": "gladius", "off": "", "armor": []}})
	var me: Fighter = m.me.f
	var g: Fighter = m.enemies()[0].f
	for i in 60:
		await get_tree().physics_frame
	g.die("test")
	for i in 420:
		await get_tree().physics_frame
	var leg: VoxelPart = g.by_name["shinR"]
	me.teleport(Vector3(leg.global_position.x + 2.0, 0.0, leg.global_position.z))
	me.blood = 100.0
	me.fall(1.0, true)
	for i in 120:
		await get_tree().physics_frame
	if across:
		var sl: VoxelPart = me.by_name["shinL"]
		var sr: VoxelPart = me.by_name["shinR"]
		var off := (sl.global_position + sr.global_position) * 0.5 + Vector3(0.0, g.S * 0.25, 0.0) - leg.global_position
		for p in g.parts:
			if not p.severed:
				p.global_position += off
				p.linear_velocity = Vector3.ZERO
				p.angular_velocity = Vector3.ZERO
	return {"m": m, "me": me, "g": g}

## Seconds until he stands (up to `limit`): -1 if he never did.
func _until_up(sc: Dictionary, limit: float) -> float:
	var me: Fighter = sc.me
	var t0: float = sc.m.time
	for i in int(limit * 120.0):
		await get_tree().physics_frame
		me.blood = maxf(me.blood, 60.0)
		if me.state == "stand":
			return float(sc.m.time) - t0
	return -1.0

func test_a_man_down_by_a_dead_giant_gets_up_as_ever() -> void:
	var sc: Dictionary = await _scene(false)
	var up: float = await _until_up(sc, 5.0)
	t.check(up > 0.0 and up < 3.0, "nothing across him: he is on his feet in %.1f s" % up)
	t.check(sc.me.rise_stall == 0.0, "and the rise never stalled")
	sc.m.queue_free()

func test_a_dead_giants_leg_across_a_man_does_not_hold_him_down_for_ever() -> void:
	var sc: Dictionary = await _scene(true)
	var me: Fighter = sc.me
	var up: float = await _until_up(sc, 8.0)
	t.check(up > 0.0 and up < 7.0, "the giant's leg across his shins: he is on his feet in %.1f s (state %s, trunk %.2f upright)" % [up, me.state, (PD.quat_of(me.torso) * Vector3.UP).y])
	sc.m.queue_free()

func test_the_dead_are_let_go_of_by_a_rise_and_met_again_lying() -> void:
	var sc: Dictionary = await _scene(false)
	var me: Fighter = sc.me
	me.fall(5.0, true)
	await get_tree().physics_frame
	var meets := 0
	for p in me.parts:
		if not p.severed and p.collision_layer == VoxelPart.LAYER_BODY and (p.collision_mask & VoxelPart.LAYER_CORPSE) != 0:
			meets += 1
	t.check(meets >= 8, "lying down he meets the dead (%d of his parts do)" % meets)
	me._pass_the_dead()
	var still := 0
	for p in me.parts:
		if not p.severed and p.collision_layer == VoxelPart.LAYER_BODY and (p.collision_mask & VoxelPart.LAYER_CORPSE) != 0:
			still += 1
	t.eq(still, 0, "let go of the dead, none of his parts meets them")
	me.fall(5.0, true)
	var again := 0
	for p in me.parts:
		if not p.severed and p.collision_layer == VoxelPart.LAYER_BODY and (p.collision_mask & VoxelPart.LAYER_CORPSE) != 0:
			again += 1
	t.eq(again, meets, "down again he meets them as before")
	sc.m.queue_free()
