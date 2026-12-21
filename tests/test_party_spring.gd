extends "res://tests/duel_a_kit.gd"
const Kit := preload("res://tests/duel_c_kit.gd")
const Spring := preload("res://scripts/duel/party_spring.gd")
const World := preload("res://scripts/duel/duel_world.gd")
const Pose := preload("res://scripts/duel/duel_pose.gd")
const Raise := preload("res://scripts/spells/duel_raise.gd")
const OPTS := {"mode": "net", "party": true, "dedicated": true, "probe": true, "clear_lane": true}
const MID := Vector3(6.0, 0.0, -1.5)


func _block(c: Courtyard, at: Vector3, extent: Vector3) -> StaticBody3D:
	var wall := StaticBody3D.new()
	var solid := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = extent
	solid.shape = box
	wall.collision_layer = VoxelPart.LAYER_WORLD
	wall.add_child(solid)
	c.add_child(wall)
	wall.global_position = at
	return wall


func test_drawn_square_vaults_a_low_wall_and_replicates_only_the_cover() -> void:
	var m := Kit.start(self, OPTS)
	t.check(await Kit.fight(self, m), "party fight")
	var wire := World.new()
	wire.bind(m, true)
	var f := m.wizard(1).f
	f.teleport(MID, true)
	await Kit.steps(self, 40)
	await draw(m.court, stroke("square", "raise", 0.25, 0.12))
	var pos := f.torso.global_position
	var wall := _block(m.court, Vector3(pos.x, 0.55, pos.z - 1.1), Vector3(2.2, 1.1, 0.12))
	var cs := m.court.casting
	if not t.check(cs.charge != null and Spring.direct(cs.charge.ev.spec), "normal square plus upward ending charged"):
		await Kit.close(self, m)
		return
	t.check(cs.fire({"point": f.torso.global_position}), "grounded spell leaves the wand")
	var live := m.court.get_node_or_null("Rising") as Raise
	var batch := wire.drain().filter(func(a): return a[0] == "cast" and a[3] == "raise")
	if not t.check(is_instance_valid(live) and batch.size() == 1, "one live Raise and one world event"):
		await Kit.close(self, m)
		return
	var top := live.fx.top_f
	var end := live.fx.hold_end_f
	var apex := 0.0
	var travel := 0.0
	var crossing := 0.0
	var launched := false
	var jumps := 0
	var jumping := false
	for i in 278:
		await Kit.steps(self, 1)
		apex = maxf(apex, f.torso.global_position.y - pos.y)
		travel = maxf(travel, pos.z - f.torso.global_position.z)
		if crossing == 0.0 and f.torso.global_position.z <= wall.global_position.z:
			crossing = f.torso.global_position.y
		if not is_instance_valid(live):
			break
		if live.lifted.has(f.get_instance_id()) and not launched:
			launched = true
			t.check(Knockback.guarded(f) and not RuneTrap.claim_control(f, 0.1), "both immunity ledgers cover the arc")
			t.check(not Spring.launch(m, f, Vector3.FORWARD), "a second slab cannot juggle the rider")
		if f.jump_t > 0.0 and not jumping:
			jumps += 1
		jumping = f.jump_t > 0.0
	print("   spring apex=", apex, " travel=", travel, " lifted=", launched, " state=", f.state)
	t.check(launched and jumps == 1, "cap contact caused a single jump")
	t.check(apex > 1.5 and apex < 4.0, "bounded flight clears the low wall")
	t.check(crossing > 1.1 + f.torso_y and travel > pos.z - wall.global_position.z + 0.12, "rider crossed the actual wall")
	t.check(is_instance_valid(live) and is_instance_valid(live.column) and not live.column.broken, "stone remains usable")
	await Kit.close(self, m)
	m = Kit.start(self, {"mode":"net", "party":true, "replica":true, "local_slot":1})
	Pose.new().freeze(m, 1)
	wire.bind(m, false)
	t.check(wire.apply(bytes_to_var(var_to_bytes(batch))), "guest receives the real cast")
	var remote := wire._live.get(batch[0][1]) as RaiseFx
	t.check(remote != null and remote.draw_only and remote.top_f == top and remote.hold_end_f == end, "same visible rise and hold")
	t.check(m.court.get_node_or_null("Rising") == null, "guest never spawns a second solid")
	for field in [[4, "air"], [5, "fire"], [12, "backfire"]]:
		var bad := batch.duplicate(true)
		bad[0][field[0]] = field[1]
		t.check(not wire.apply(bad), "reject a different Raise")
	await Kit.close(self, m)
	m = Kit.start(self, {"mode":"net", "replica":true})
	wire.bind(m, false)
	t.check(not wire.apply(batch), "regular duel guests reject the extra form")
	await Kit.close(self, m)


func test_a_self_cast_uses_release_direction_and_only_a_single_normal_square() -> void:
	var m := Kit.start(self, OPTS)
	t.check(await Kit.fight(self, m), "party fight")
	await Kit.steps(self, 40)
	await draw(m.court, stroke("square", "raise", 0.25, 0.12))
	var cs := m.court.casting
	var f := m.wizard(0).f
	var pos := f.torso.global_position
	var axis := Spring.Rules.facing(m, 0)
	t.check(cs.fire({"point":pos}), "direct cast at own feet")
	m.cams[0].yaw += PI * 0.5
	await Kit.steps(self, 240)
	var d := f.torso.global_position - pos
	print("   self-vault ", d, " axis ", axis)
	t.check(d.dot(axis) > 0.75, "self-vault follows release aim even while turning")
	var r := RecognitionResult.new()
	r.ending = "raise"
	r.quality = RecognitionResult.Quality.CLEAN
	var square := RecognitionResult.Glyph.new()
	square.school = "earth"
	square.symbol = "square"
	square.confidence = 1.0
	r.glyphs.append(square)
	t.check(cs.form_allowed("raise", r), "social exception")
	square.polarity = RecognitionResult.Polarity.REVERSED
	t.check(not cs.form_allowed("raise", r), "no pit")
	square.polarity = RecognitionResult.Polarity.NORMAL
	r.quality = RecognitionResult.Quality.MIXTURE
	t.check(not cs.form_allowed("raise", r), "no accidental mixture")
	r.quality = RecognitionResult.Quality.CLEAN
	r.glyphs.append(square)
	t.check(not cs.form_allowed("raise", r), "no double")
	r.glyphs.pop_back()
	square.school = "fire"
	square.symbol = "M"
	t.check(not cs.form_allowed("raise", r), "no other school")
	await Kit.close(self, m)


func test_low_ceiling_shields_and_room_boundaries() -> void:
	var m := Kit.start(self, OPTS)
	t.check(await Kit.fight(self, m), "party fight")
	var w := m.wizard(1)
	var f := w.f
	f.teleport(MID, true)
	await Kit.steps(self, 42)
	t.check(Spring.ready(m, f), "standing normally")
	var fx := RaiseFx.new()
	fx.at = f.torso.global_position
	fx.at.y = 0.0
	t.check(Spring.can_rise(m, fx), "clear ground")
	f.untouchable = true
	t.check(not Spring.can_rise(m, fx), "no lift through spawn protection")
	f.untouchable = false
	m.opts.open_arena = true
	m.protected_until = [0.0, m.clock + 0.3]
	t.check(not Spring.can_rise(m, fx), "no lift during an open-arena return shield")
	m.opts.open_arena = false
	var ward := DuelWard.of(w)
	ward.up = true
	t.check(not Spring.can_rise(m, fx), "raised Ward blocks the slab")
	ward.up = false
	f.jump_t = 0.1
	t.check(not Spring.can_rise(m, fx), "leave the existing jump alone")
	f.jump_t = 0.0
	_block(m.court, fx.at + Vector3(0.5, 2.6, 0.0), Vector3(0.4, 0.2, 1.0))
	await Kit.steps(self, 2)
	t.check(not Spring.can_rise(m, fx), "overhanging lip clear of centre ray blocks the rise")
	fx.free()
	for flag in ["replica", "ranked", "cup", "teams", "coop"]:
		m.opts[flag] = true
		t.check(not Spring.authority(m, m.court, m.wizard(0).f), "no authority in " + flag)
		m.opts[flag] = false
	m.opts.party = false
	t.check(not Spring.authority(m, m.court, m.wizard(0).f), "no authority in regular duels")
	await Kit.close(self, m)


func test_wide_slab_takes_two_riders_and_stops_when_broken() -> void:
	var m := Kit.start(self, OPTS)
	t.check(await Kit.fight(self, m), "party fight")
	# Two live seats, shoulder-to-shoulder, facing opposite directions.
	var a := m.wizard(0).f
	var b := m.wizard(1).f
	a.teleport(MID + Vector3.LEFT * 0.45 + Vector3.FORWARD * 0.6, true)
	b.teleport(MID + Vector3.RIGHT * 0.45 + Vector3.BACK * 0.6, true)
	await Kit.steps(self, 150)
	var s := SpellSpec.new()
	s.subject = "earth"
	s.form = "raise"
	s.size_class = RecognitionResult.Size.LARGE
	s.charge = Tuning.f("casting.charge_power_max")
	s.duration_s = 5.0
	var near := (a.torso.global_position + b.torso.global_position) * 0.5
	var fx := Raise.spawn(m.court, s, m.wizard(0).tip(), near, SpellPresenter.director(m.court), {"caster_fighter":a})
	var live := m.court.get_node_or_null("Rising") as Raise
	if not t.check(is_instance_valid(live) and is_instance_valid(fx), "wide spring deployed"):
		await Kit.close(self, m)
		return
	await Kit.steps(self, 210)
	if t.check(is_instance_valid(live) and is_instance_valid(live.column), "slab still solid"):
		t.check(live.lifted.size() == 2 and live.lifted.has(a.get_instance_id()) and live.lifted.has(b.get_instance_id()),
			"one contact per rider on the same cap")
		live.column.struck(near, 350.0, Vector3.FORWARD)
		await Kit.steps(self, 5)
		t.check(not is_instance_valid(live), "breaking the slab retires its behaviour")
	await Kit.close(self, m)
