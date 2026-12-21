extends "res://tests/duel_a_kit.gd"
## Build the actual ranked scene, through DuelMatch, for both players.
const Map := preload("res://scripts/ordan/maps/library_duel.gd")
const Kit := preload("res://tests/duel_c_kit.gd")
const World := preload("res://scripts/duel/duel_world.gd")
const NET := {"arena": "library", "seed": 12, "probe": true, "mode": "net", "ranked": true,
	"round_s": 90.0, "final_test_at_s": 60.0, "bans": ["water", "earth"]}


func test_ranked_library_holds_both_players_and_rebuilds_its_own_cover() -> void:
	var looks := [LookData.clean({}), LookData.clean({})]
	var opts := NET.duplicate()
	opts.merge({"dedicated": true, "room_looks": looks})
	var m := Kit.start(self, opts)
	var room := m.court as Map
	if not t.check(room != null, "the real hall selected in ranked play"):
		await Kit.close(self, m)
		return
	var layout := DuelMatch.Arenas.layout(room)
	print("LIBRARY seed 12 round 1 layout ", layout)
	t.check(layout == DuelMatch.Arenas.layout(room), "stable wire order")
	t.check(room.hall.ward == room.ward and room.hall.structure == room.structure, "one playable structure")
	t.check(room.water.is_in_group("water_source") and room.water == room.hall.water, "cistern is active")
	t.eq(room.hall.books.size(), 24, "all books before damage")
	t.check(room.columns.size() == 4 and room.low_walls.size() == 2, "bookcases and tables for score cues")
	t.check(not room.hall.debug_click and not room.debug_click, "no extra hand on a network hit")
	t.check(room.spawns[0].global_position.distance_to(room.spawns[1].global_position) == 12.0, "12 metres")
	for s in 2:
		t.check(room.hall.wizards[s] == m.wizard(s) and m.wizard(s).look == looks[s], "the connected wizard under the key light")
		t.check(m.casters[s].ctx.ranked and m.casters[s].schools_banned == NET.bans, "competitive rules in both seats")
	t.check(await Kit.fight(self, m), "two bows start combat")
	var lane := PhysicsRayQueryParameters3D.create(room.spawns[0].global_position + Vector3.UP,
		room.spawns[1].global_position + Vector3.UP, VoxelPart.LAYER_WORLD)
	t.check(room.get_world_3d().direct_space_state.intersect_ray(lane).is_empty(), "clear lane at torso height")
	var desk: Breakable = room.low_walls[0]
	desk.struck(desk.global_position + Vector3.UP, 800.0, Vector3.DOWN)
	t.check(desk.broken and room.hall.books[0].get_meta("on") == "floor", "books drop from a broken desk")
	await m._next_round()
	t.check(m.court is Map and m.round_i == 2, "same room next round")
	t.check(not m.court.low_walls[0].broken and (m.court as Map).hall.books[0].get_meta("on") == "table", "new intact room")
	await Kit.close(self, m)


func test_library_paper_burns_before_plain_wood_and_water_stops_it() -> void:
	var m := Kit.start(self, NET)
	var room := m.court as Map
	if not t.check(room != null, "library selected"):
		await Kit.close(self, m)
		return
	var paper: Breakable = room.columns[1]
	var wood: Breakable = room.screens.filter(func(b: Breakable) -> bool: return b.model == "lib_balustrade")[0]
	var at := paper.global_position + Vector3.UP
	room.matter.contact_prop(paper, at, "fire")
	room.matter.contact_prop(wood, wood.global_position, "fire")
	await Kit.steps(self, 52)
	t.check(room.matter.prop_state(paper)["char"] >= 1.0, "paper has already lost wood")
	t.eq(room.matter.prop_state(wood)["char"], 0.0, "same fire on bare wood needs longer")
	room.matter.contact_prop(paper, at, "water")
	t.check(not room.matter.prop_state(paper).burning and room.matter.clouds.size() == 1, "hiss and rising steam")
	var hp := paper.hp
	await Kit.steps(self, 55)
	t.check(paper.hp == hp and room.matter.prop_state(wood)["char"] >= 1.0, "quenched case stops while the railing chars")
	await Kit.close(self, m)


func test_authoritative_shelf_warning_burn_and_steam_reach_the_other_seat() -> void:
	var wire := World.new()
	var host := Kit.start(self, NET)
	wire.bind(host, true)
	var shelf: Breakable = host.court.columns[2]
	var at := shelf.global_position + Vector3.UP * 1.6
	var impact := Tuning.f("cover.strong_hit_J")
	shelf.struck(at, impact, Vector3.FORWARD)
	var tilted := shelf.transform
	t.check(shelf._assembled and shelf._alive_count() < shelf._chunks.size(), "dedicated host chips the same cover as a rendered game")
	t.check(shelf.is_in_group("hazard") and not shelf.broken, "first hit tilts the shelf")
	host.court.matter.contact_prop(shelf, at, "fire")
	await Kit.steps(self, 50)
	var start := wire.drain()
	var hp := shelf.hp
	var left := shelf._alive_count()
	t.check(start.any(func(e): return e[0] == "char" and e[3] >= 0), "host removes a specific piece")
	host.court.matter.contact_prop(shelf, at, "water")
	var stop := wire.drain()
	t.check(stop.any(func(e): return e[0] == "steam"), "quenching steam crosses the wire")
	shelf.struck(at, impact, Vector3.FORWARD)
	var down := wire.drain()
	t.check(shelf.broken, "second hit destroys it")
	await Kit.close(self, host)
	var opts := NET.duplicate()
	opts.merge({"replica": true, "local_slot": 1})
	var guest := Kit.start(self, opts)
	guest.court.matter.set_physics_process(false)
	wire.bind(guest, false)
	shelf = guest.court.columns[2]
	var n: int = wire._props.find(shelf)
	var baseline := shelf.hp
	t.check(not wire.apply([["light", n, at], ["char", n, at, -2, 0.0]]) and shelf.hp == baseline and wire._surfaces == null,
		"a bad piece rejects the entire batch before mutation")
	t.check(not wire.apply([["char", n, at, 9999, 0.0]]), "piece must fit this model")
	t.check(not wire.apply([["light", n, Vector3.INF]]) and not wire.apply([["steam", 0, at]]), "no malformed effects or steam on stone")
	t.check(wire.apply(bytes_to_var(var_to_bytes(start))), "shelf changes applied by stable slot")
	t.check(shelf.transform.is_equal_approx(tilted) and shelf.is_in_group("hazard"), "identical hazard and collider")
	t.check(shelf._alive_count() == left and is_equal_approx(shelf.hp, hp), "same missing pieces and HP")
	if t.check(is_instance_valid(wire._surfaces), "guest has a presentation layer"):
		t.check(wire._surfaces.paint.fires.has(shelf.pid), "the same shelf is burning")
		var rubble := false
		for p in (guest.court as Map).hall.get_children():
			if p is Breakable.Piece:
				rubble = true
				t.check(p.collision_layer == 0 and p.collision_mask == VoxelPart.LAYER_WORLD, "debris is visual only")
		t.check(rubble, "real debris from the guest shelf")
		await Kit.steps(self, 45)
		t.check(is_equal_approx(shelf.hp, hp) and guest.court.matter.surface.fires.is_empty(), "client never advances damage")
		t.check(wire.apply(bytes_to_var(var_to_bytes(stop))), "douse and steam accepted")
		t.check(wire._surfaces.paint.fires.is_empty() and wire._surfaces.clouds.size() == 1, "douse removes fire and shows one cloud")
		t.check(guest.court.matter.clouds.is_empty(), "cloud is presentation only")
		t.check(wire.apply(bytes_to_var(var_to_bytes(down))) and shelf.broken, "fall replicated")
		await Kit.steps(self, 220)
		t.check(wire._surfaces.clouds.is_empty() and wire.drain().is_empty(), "steam dissipates without echo")
	await Kit.close(self, guest)
