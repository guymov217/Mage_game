extends "res://tests/duel_a_kit.gd"
const Kit := preload("res://tests/duel_c_kit.gd")
const Pose := preload("res://scripts/duel/duel_pose.gd")
const Frames := preload("res://scripts/duel/duel_frames.gd")
const Arenas := DuelMatch.Arenas
const GLYPHS := {"fire": "M", "earth": "square", "water": "wave", "air": "spiral"}


func _start(id: String, count := 2, guest := false) -> DuelMatch:
	var m := Kit.start(self, {"arena": id, "mode": "net", "party": count > 2, "players": count,
		"replica": guest, "dedicated": not guest, "round_s": 85.0, "final_test_at_s": 80.0,
		"open_arena": count == 8, "teams": count == 6, "local_slot": 1})
	m._fight()
	return m


## Social rooms have the graves of tests/test_thing_grave.gd in place of the old guard's stones: these stand with that switch off.
func _old_stones(on: bool) -> void:
	Tuning.value("party.fun").grave = not on


func _find(m: DuelMatch, kind: String) -> Dictionary:
	for p: Dictionary in m.court.relics.props:
		if p.kind == kind:
			return p
	return {}


func _cast(m: DuelMatch, school: String, origin: Vector3, target: Vector3) -> void:
	var ev := CastEvent.new()
	ev.tip = origin
	ev.aim_dir = origin.direction_to(target)
	ev.lock_point = target
	ev.caster = m.wizard(0)
	var ctx := CastContext.new()
	ctx.mana = Tuning.f("mana.max")
	ctx.focus = Tuning.f("focus.max")
	ctx.aim_dir = ev.aim_dir
	var rec := Recognizer.new()
	for salt in 60:
		var path := stroke(GLYPHS[school], "bolt", 0.25, 0.12, hash(school + "bolt") % 100000 + salt, {"screen": Vector2(1600, 900)})
		var spec := Grammar.compose(rec.recognize(path, {"symbols": Caster.mvp_symbols()}), ctx)
		if spec != null and spec.subject == school and spec.form == "bolt" and not spec.backfire:
			ev.spec = spec
			break
	if t.check(ev.spec != null, "recognized " + school):
		t.check(m.court.get_node("DuelSpells").execute(ev) != null, "spell executed")
		await Kit.steps(self, 70)


func test_six_maps_open_groups_and_two_ranked_maps() -> void:
	t.eq(Arenas.CASUAL.size(), 6, "six selectable maps")
	_old_stones(true)
	for id: String in ["alchemy_lab", "greenhouse", "graveyard"]:
		t.check(Arenas.from_args(["--duel-map", id]) == id and id in Arenas.GROUP and not Arenas.valid(id, true), "group and casual")
		var m := _start(id, 8)
		await Kit.steps(self, 4)
		t.eq(m.court.spawns.size(), 8, "eight lanes")
		for a: Marker3D in m.court.spawns:
			t.check(m.court.safe_return(a.position), "clear opening " + id)
			for b: Marker3D in m.court.spawns:
				if a != b:
					t.check(a.position.distance_to(b.position) >= Tuning.f("open.return_m"), "starting spacing")
		var r: Variant = m.court.relics
		var p: Dictionary = r.props[0]
		var school := "water" if p.kind == "seed" else "fire"
		t.check(r.contact(p.body, school, 1), "active fixture " + id)
		if p.kind == "seed":
			r.contact(p.body, "fire", 1)
		m.clock = 2.0
		await Kit.steps(self, 4)
		t.check(p.state == r.SPENT and p.body.collision_layer == 0, "cleared lane")
		var plug := FloorLayer.build(m.court, Rect2(p.foot.x - 0.2, p.foot.z - 0.2, 0.4, 0.4), 0.6, false)
		await Kit.steps(self, 2)
		m.clock = 23.0
		await Kit.steps(self, 3)
		t.eq(p.state, r.SPENT, "never recreate cover inside a block")
		plug.queue_free()
		await Kit.steps(self, 3)
		m.clock = 25.0
		await Kit.steps(self, 2)
		t.check(p.state == r.READY and p.body.collision_layer != 0, "empty lane restores the fixture")
		for n in [1, 2]:
			m.clock = n * 60.0 + 0.05
			await Kit.steps(self, 3)
			t.eq(m.open_rules.beasts.active.size(), n, "visitors on " + id)
		var frame := Pose.new().capture(m, 7)
		frame.seq = 1
		t.check(not Frames.split(frame).is_empty(), "room and creature fit the wire")
		await Kit.close(self, m)
	_old_stones(false)


func test_lab_impact_fuse_cover_return_and_recovery() -> void:
	var m := _start("alchemy_lab")
	await Kit.steps(self, 10)
	var r: Variant = m.court.relics
	var p := _find(m, "flask")
	var at: Vector3 = p.foot + Vector3.UP * 0.8
	var barrier := FloorLayer.build(m.court, Rect2(at.x - 0.8, at.z - 0.8, 1.6, 1.6), 2.75, false)
	await Kit.steps(self, 3)
	await _cast(m, "fire", at + Vector3.UP * 3.0, at)
	t.eq(p.state, r.READY, "cover intercepts a real bolt")
	barrier.queue_free()
	await Kit.steps(self, 4)
	await _cast(m, "fire", at + Vector3.UP * 3.0, at)
	t.eq(p.state, r.ACTIVE, "actual swept contact lights a fuse")
	t.check(not r.safe(p.foot + Vector3.LEFT * 2.0), "returns avoid the fuse")
	t.check(r.contact(p.body, "water", 1) and p.state == r.READY, "douse a fuse")
	r.contact(p.body, "earth", 1)
	await Kit.steps(self, 125)
	t.check(p.state == r.SPENT and p.body.collision_layer == 0, "spent glass is no longer cover")
	var hazards := m.round_log.filter(func(e): return e.what == "hazard" and e.kind == "flask")
	t.check(hazards.size() == 1 and hazards[0].victims.has(0), "one blast reaches the nearest seat")
	var oil := _find(m, "oil")
	var acid := _find(m, "acid")
	t.check(not r.contact(oil.body, "fire", 0, -1.0) and not r.contact(oil.body, "fire", 0, 0.0), "inversion and cold mixtures do not ignite oil")
	t.check(not r.contact(oil.body, "water", 0) and r.contact(oil.body, "fire", 0), "ignite oil")
	t.check(r.contact(acid.body, "earth", 0) and not r.safe(acid.foot), "acid spill blocks returns")
	r._touch(m.court.floor_body, acid.foot, "water", 0)
	t.check(acid.state == r.SPENT and oil.state == r.ACTIVE, "water washes only the touched pool")
	await Kit.close(self, m)


func test_greenhouse_water_grows_solid_cover_fire_opens_lane_and_glass_falls() -> void:
	var m := _start("greenhouse")
	await Kit.steps(self, 8)
	var r: Variant = m.court.relics
	var plant := _find(m, "seed")
	var at: Vector3 = plant.foot + Vector3.UP * 0.46
	await _cast(m, "water", at + Vector3.UP * 2.9, at)
	await Kit.steps(self, 66)
	t.check(plant.state == r.GROWN and plant.shape.shape.size.y > 2.0, "water raised a real hedge")
	var ray := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 3.0, at + Vector3.UP, VoxelPart.LAYER_WORLD)
	t.check(m.court.get_world_3d().direct_space_state.intersect_ray(ray).get("collider") == plant.body, "blocks overhead shot")
	await _cast(m, "fire", at + Vector3.UP * 3.0, at)
	t.check(plant.state == r.SPENT and m.court.get_world_3d().direct_space_state.intersect_ray(ray).is_empty(), "burnt hedge no longer blocks")
	var pane := _find(m, "glass")
	var glass: Vector3 = pane.body.position
	await _cast(m, "earth", glass + Vector3.DOWN * 3, glass)
	t.check(pane.state == r.ACTIVE and pane.body.collision_layer == 0, "panel removed, shard warning visible")
	await Kit.steps(self, 146)
	t.eq(pane.state, r.SPENT, "fall resolves once")
	await Kit.close(self, m)


func test_grave_fog_checks_each_recipient_and_guard_can_be_countered() -> void:
	_old_stones(true)
	var m := _start("graveyard", 4)
	await Kit.steps(self, 14)
	var r: Variant = m.court.relics
	var ci: CasterInput = m.inputs[0]
	ci.press(ci.wand_hand())
	ci.look(Vector2(8, 5))
	var pose := Pose.new()
	var far: Dictionary = pose.capture(m, 1).fighters[0]
	var near: Dictionary = pose.capture(m, 2).fighters[0]
	t.check(not far.drawing and not far.has("line"), "opposite player beyond 15 m receives no ink")
	t.check(near.drawing and near.has("line") and pose.capture(m, 0).fighters[0].has("line"), "other views still see a full stroke")
	var p := _find(m, "tomb")
	t.check(r.contact(p.body, "earth", 0), "awaken guard")
	t.check(not r.contact(p.body, "earth", 0), "caster's own volley cannot undo the guard")
	t.check(r.contact(p.body, "earth", 1) and p.state == r.SPENT, "opponent disperses the guard")
	var second: Dictionary = r.props[1]
	r.contact(second.body, "air", 1)
	await Kit.steps(self, 165)
	var hits := m.round_log.filter(func(e): return e.what == "hazard" and e.kind == "tomb")
	t.check(hits.size() == 1 and hits[0].victims.has(0) and not hits[0].victims.has(1), "guard fires once at the other wizard")
	await Kit.close(self, m)
	_old_stones(false)


func test_hedge_and_hazard_frame_is_authoritative_bounded_and_recoverable() -> void:
	var m := _start("greenhouse", 6)
	var r: Variant = m.court.relics
	var hash_before := Arenas.layout(m.court)
	var pose := Pose.new()
	await Kit.steps(self, 6)
	var plant := _find(m, "seed")
	r.contact(plant.body, "water", 1)
	await Kit.steps(self, 85)
	t.eq(plant.state, r.GROWN, "trios can grow cover")
	r.contact(_find(m, "glass").body, "earth", 2)
	var snap := pose.capture(m)
	t.eq(Arenas.layout(m.court), hash_before, "layout hash describes initial state")
	await Kit.close(self, m)
	m = _start("greenhouse", 6, true)
	pose.freeze(m, 1)
	await Kit.steps(self, 5)
	r = m.court.relics
	t.eq(Arenas.layout(m.court), hash_before, "remote map identical")
	var other := _find(m, "seed")
	t.check(not r.contact(other.body, "water", 1), "guest cannot activate")
	var bad := snap.duplicate(true)
	bad.relics[1] = NAN
	t.check(not pose.apply(m, bad) and other.state == r.READY, "bad deadline rejects whole frame")
	bad.relics = PackedFloat32Array()
	t.check(not pose.apply(m, bad), "missing props rejected")
	t.check(pose.apply(m, snap) and pose.apply(m, snap), "lost transition recovered with identical pose")
	t.check(other.shape.shape.size.y > 2 and _find(m, "glass").body.collision_layer == 0, "replica updated collision")
	await Kit.close(self, m)
